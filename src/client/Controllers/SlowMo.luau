-- Slow motion (Config/ImpactFx). Four kinds; when two would overlap the stronger one wins:
--   big    (SlowMo)       once per run, when the ragdoll beats your top speed, it looks one moment
--                         down your flight path; if that ends in a hard hit, time slows until the
--                         hit and for a few seconds after it, then speeds back up.
--   button (SlowMoButton) the slow-mo pass (UI/SlowMoButton, key "SlowMo"): a few seconds of slow
--                         motion in the air or ragdolling, then a cooldown.
--   cut    (SlowMoCut)    every hit of the body or the empty bike on the world cuts to half a
--                         second of slow motion; after one, the next waits for more air time.
--   bullet (BulletTime)    the bullet time power-up: the world at half speed whenever you're in the
--                         air or flying limp, tricks and spins only 10% slower (State.trickScale).
--   tutorial (Config/Tutorial slowMo) the tutorial's kicker jump, from Controllers/Tutorial; ends
--                         when the bike lands.
-- Roblox has no time scale, so this slows the rider's own physics (simulated on this client):
-- every assembly's velocity is scaled by the change and gravity by the scale squared
-- (Controllers/RobuxEffects). Code that reads speeds divides by State.timeScale for real speeds.
-- Landing on the bike ends slow motion at once (ground riding sets the bike's speed directly).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ImpactFx = require(Shared.Config.ImpactFx)
local Ground = require(Shared.Logic.Ground)
local Location = require(Shared.Logic.Location)
local Ragdoll = require(Shared.Logic.Ragdoll)
local ImpactRules = require(Shared.Logic.ImpactRules)
local Progression = require(Shared.Logic.Progression)
local SpeedCurve = require(Shared.Logic.SpeedCurve)
local State = require(script.Parent.Parent.State)
local Input = require(script.Parent.Input)
local BikeController = require(script.Parent.BikeController)
local RagdollController = require(script.Parent.RagdollController)

local SlowMo = {}

local S = ImpactFx.SlowMo
local CUT = ImpactFx.SlowMoCut
local BUTTON = ImpactFx.SlowMoButton
local BULLET = ImpactFx.BulletTime
local TUTORIAL = require(Shared.Config.Tutorial).slowMo
-- spec = its tuning, rank = which wins (higher), phases = where it can run, limit = safety stop (s)
local KINDS = {
	big = { spec = S, rank = 3, phases = { Ragdoll = true }, limit = S.MaxTime },
	bullet = { spec = BULLET, rank = 0, phases = { Air = true, Ragdoll = true }, limit = math.huge },
	button = { spec = BUTTON, rank = 2, phases = { Air = true, Ragdoll = true }, limit = BUTTON.Duration + 0.5 },
	cut = { spec = CUT, rank = 1, phases = { Ragdoll = true }, limit = CUT.Duration + 0.5 },
	tutorial = { spec = TUTORIAL, rank = 4, phases = { Air = true }, limit = TUTORIAL.Duration + 0.5 },
}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local used = false -- the big one: once per run
local record = 0 -- top speed to beat this run (recorded best or the bike's top speed, whichever is higher)
local event = nil -- { kind, started, target } (+ hitBy, hitAt for the big one)
local cutReady = true -- no cut yet this run, or enough air time since the last one
local cutAir = 0 -- seconds in the air (game time) since the last cut
local buttonReadyAt = 0 -- os.clock() when the button can be pressed again
local hasButton = false -- the slow-mo pass is owned and switched on
local bulletUntil = 0 -- server time the bullet time power-up runs out (0 = none)

-- Everything of this rider that moves on its own: body parts, popped limbs, the wrecked bike, and
-- the bike while riding in the air (it carries the rider).
local function assemblies()
	local roots, seen = {}, {}
	local function addPart(part)
		local root = part:IsA("BasePart") and part.AssemblyRootPart
		if root and not seen[root] and not root.Anchored then
			seen[root] = true
			table.insert(roots, root)
		end
	end
	local function add(model)
		for _, part in model:GetDescendants() do
			addPart(part)
		end
	end
	local character = State.character
	if character then
		add(character)
		local link = character:FindFirstChild("Bike")
		local bike = link and link:IsA("ObjectValue") and link.Value
		if bike and bike:GetAttribute("Wrecked") then
			add(bike)
		end
	end
	local chassis = BikeController.chassis()
	if chassis and chassis.Parent then
		addPart(chassis)
	end
	return roots
end

local function setScale(scale)
	local previous = State.timeScale
	if math.abs(scale - previous) < 1e-4 then
		return
	end
	local ratio = scale / previous
	for _, root in assemblies() do
		root.AssemblyLinearVelocity *= ratio
		root.AssemblyAngularVelocity *= ratio
	end
	State.timeScale = scale
	-- bullet time slows tricks and spins far less: 1 -> TrickScale while the world goes 1 -> Scale
	State.trickScale = if event and event.kind == "bullet"
		then 1 - (1 - scale) * (1 - BULLET.TrickScale) / (1 - BULLET.Scale)
		else scale
	State.TimeScaleChanged:Fire(scale, previous)
end

-- Seconds (game time) until the flight path hits something hard, or nil.
local function predictHit(position, velocity)
	rayParams.FilterDescendantsInstances = Ground.instances()
	local gravity = Vector3.new(0, -State.gravity, 0)
	local step = S.Lookahead / S.Steps
	local from = position
	for i = 1, S.Steps do
		local t = i * step
		local to = position + velocity * t + gravity * (0.5 * t * t)
		local hit = workspace:Raycast(from, to - from, rayParams)
		if hit then
			local hitVelocity = velocity + gravity * t
			if -hitVelocity:Dot(hit.Normal) >= S.MinImpactSpeed then
				return t
			end
			return nil -- a glancing slide, not an impact
		end
		from = to
	end
	return nil
end

-- Ends the running slow motion. handover = a stronger kind takes over, so time stays slowed.
local function finish(handover: boolean?)
	local old = event
	if not old then
		return
	end
	event = nil
	if old.kind == "button" then
		buttonReadyAt = os.clock() + BUTTON.Cooldown
	end
	if not handover then
		setScale(1)
	end
	State.SlowMo:Fire(false, old.kind, handover == true)
end

-- Starts slow motion of this kind unless a kind as strong or stronger is running; a weaker one
-- hands over to it. seconds = (big only) game seconds until the predicted hit.
local function start(kind: string, seconds: number?): boolean
	local info = KINDS[kind]
	if event then
		if KINDS[event.kind].rank >= info.rank then
			return false
		end
		finish(true)
	end
	local now = os.clock()
	event = { kind = kind, started = now, target = info.spec.Scale }
	if kind == "big" then
		used = true
		event.hitBy = now + S.EaseIn + (seconds or 0) / S.Scale + S.MissGrace
	elseif kind == "cut" then
		cutReady, cutAir = false, 0
	end
	State.SlowMo:Fire(true, kind)
	return true
end

-- Bullet time should run now: the power-up is on and we're in the air or flying limp off the lobby.
local function bulletWanted(): boolean
	return KINDS.bullet.phases[State.phase] == true and workspace:GetServerTimeNow() < bulletUntil
		and State.location() ~= Location.LOBBY -- (not on lobby bunnyhops)
end

-- Is it time to speed back up? Bullet time runs until it runs out; the big one waits for its hit (or the time limit); the others run
-- for their Duration, the last EaseOut of it speeding back up.
local function ending(now)
	if event.kind == "bullet" then
		return not bulletWanted()
	end
	if event.kind == "big" then
		local hitAt = event.hitAt or (if now >= event.hitBy then now else nil)
		event.hitAt = hitAt
		return now - event.started >= S.MaxTime - S.EaseOut or (hitAt ~= nil and now - hitAt >= S.After)
	end
	local spec = KINDS[event.kind].spec
	return now - event.started >= spec.Duration - spec.EaseOut
end

-- Ease the time scale towards the event's target.
local function ease(dt)
	local spec = KINDS[event.kind].spec
	local done = ending(os.clock())
	-- a stronger slow-down that ends while bullet time is on eases back to bullet time, not full speed
	local rest = if event.kind ~= "bullet" and bulletWanted() then BULLET.Scale else 1
	event.target = if done then rest else spec.Scale
	local current = State.timeScale
	local scale
	if event.target < current then
		scale = math.max(event.target, current - (1 - spec.Scale) / spec.EaseIn * dt)
	else
		scale = math.min(event.target, current + (1 - spec.Scale) / spec.EaseOut * dt)
	end
	setScale(scale)
	if done and scale >= rest then
		if rest < 1 then
			finish(true)
			start("bullet")
			State.trickScale = BULLET.TrickScale -- (already at bullet time's speed: setScale has nothing to change)
		else
			finish()
		end
	end
end

-- Air time since the last cut: on the bike in the air, or flying limp.
local function trackAir(dt)
	if cutReady then
		return
	end
	if State.phase == "Air" or (State.phase == "Ragdoll" and RagdollController.inAir()) then
		cutAir += dt * State.timeScale
		cutReady = cutAir >= CUT.AirTime
	end
end

-- A hit of the body or the empty bike on the world: cut to slow motion if one is due.
local function tryCut(speed: number)
	if cutReady and speed >= CUT.MinSpeed and KINDS.cut.phases[State.phase] and ImpactRules.unlocked(State.profile, "SlowMoCut") then
		start("cut")
	end
end

-- The big one: the ragdoll beats your top speed and is about to hit something hard.
local function checkBig()
	if used or State.phase ~= "Ragdoll" or not State.character or not ImpactRules.unlocked(State.profile, "SlowMo") then
		return
	end
	if event and KINDS[event.kind].rank >= KINDS.big.rank then
		return
	end
	local core = Ragdoll.core(State.character)
	if not core then
		return
	end
	local velocity = core.AssemblyLinearVelocity / State.timeScale
	local speed = SpeedCurve.toVirtual(velocity.Magnitude) -- records are virtual speeds
	if speed < S.MinSpeed or speed <= record then
		return
	end
	local seconds = predictHit(core.Position, velocity)
	if seconds then
		start("big", seconds)
	end
end

local function heartbeat(dt)
	trackAir(dt)
	if event then
		local info = KINDS[event.kind]
		if not info.phases[State.phase] or os.clock() - event.started > info.limit then
			finish()
		else
			ease(dt)
		end
	end
	checkBig()
	if not event and bulletWanted() then
		start("bullet")
	end
end

local function refreshPass()
	hasButton = State.profile ~= nil and Progression.effects(State.profile, workspace:GetServerTimeNow()).slowMoButton == true
	local untilTime = State.profile and State.profile.powerups and State.profile.powerups.reward_bullet_time
	bulletUntil = if type(untilTime) == "number" then untilTime else 0
end

function SlowMo.active()
	return event ~= nil
end

-- The kind running now ("big", "button", "cut") or nil.
function SlowMo.kind(): string?
	return event and event.kind
end

-- The slow-mo pass is owned and switched on (Config/Store pass_slowmo).
function SlowMo.hasButton(): boolean
	return hasButton
end

-- The button's state for the HUD: ready (0..1, 1 = can be pressed; how far its cooldown is
-- through), left (0..1 of its slow motion still to run, 0 when it isn't running), usable (the
-- phase allows it and nothing stronger is running).
function SlowMo.buttonState(): (number, number, boolean)
	local now = os.clock()
	if event and event.kind == "button" then
		return 0, math.clamp(1 - (now - event.started) / BUTTON.Duration, 0, 1), false
	end
	local ready = math.clamp(1 - (buttonReadyAt - now) / BUTTON.Cooldown, 0, 1)
	local usable = KINDS.button.phases[State.phase] == true and not (event and KINDS[event.kind].rank >= KINDS.button.rank)
	return ready, 0, usable
end

-- The slow-mo button (HUD or key): a few seconds of slow motion. Returns whether it started.
function SlowMo.button(): boolean
	if not hasButton or not KINDS.button.phases[State.phase] or os.clock() < buttonReadyAt then
		return false
	end
	return start("button")
end

-- The tutorial's jump (Controllers/Tutorial): slow motion until the bike lands. Returns whether it started.
function SlowMo.tutorial(): boolean
	if not KINDS.tutorial.phases[State.phase] then
		return false
	end
	return start("tutorial")
end

function SlowMo.start()
	RunService.Heartbeat:Connect(heartbeat)
	State.RunReset:Connect(function()
		finish()
		used = false
		record = 0
		cutReady, cutAir = true, 0
	end)
	State.Bailed:Connect(function()
		record = math.max(State.recordSpeed(), State.run.maxSpeed)
	end)
	-- Leaving the phases a kind runs in ends it straight away (landing on the bike, coming to rest).
	State.PhaseChanged:Connect(function(phase)
		if event and not KINDS[event.kind].phases[phase] then
			finish()
		end
	end)
	-- The first real hit after the big slow-down started is the impact it was waiting for. Every
	-- real hit (not sliding, not a blast) can also cut.
	State.Impact:Connect(function(part, speed, _result, kind)
		if kind ~= nil then
			return
		end
		if event and event.kind == "big" and not event.hitAt then
			event.hitAt = os.clock()
			State.SlowMoHit:Fire(part)
		end
		tryCut(speed)
	end)
	State.BikeHit:Connect(function(_part, speed)
		tryCut(speed)
	end)
	State.StatsChanged:Connect(refreshPass)
	refreshPass()
	Input.Began:Connect(function(name)
		if name == "SlowMo" then
			SlowMo.button()
		end
	end)
end

return SlowMo
