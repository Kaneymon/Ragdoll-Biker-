-- Slow-motion impacts (Config/ImpactFx SlowMo). Once per run, when the ragdoll beats your top
-- speed, it looks one second down your flight path; if that ends in a hard hit, time slows until
-- the hit and for a few seconds after it, then speeds back up.
-- Roblox has no time scale, so this slows the rider's own physics (simulated on this client):
-- every assembly's velocity is scaled by the change and gravity by the scale squared
-- (Controllers/RobuxEffects). Code that reads speeds divides by State.timeScale for real speeds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ImpactFx = require(Shared.Config.ImpactFx)
local Ground = require(Shared.Logic.Ground)
local Ragdoll = require(Shared.Logic.Ragdoll)
local ImpactRules = require(Shared.Logic.ImpactRules)
local State = require(script.Parent.Parent.State)

local SlowMo = {}

local S = ImpactFx.SlowMo
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local used = false -- once per run
local record = 0 -- top speed to beat this run (recorded best or the bike's top speed, whichever is higher)
local event = nil -- { started, hitBy, hitAt, target }

-- Everything of this rider that moves on its own: body parts, popped limbs, the wrecked bike.
local function assemblies()
	local roots, seen = {}, {}
	local function add(model)
		for _, part in model:GetDescendants() do
			local root = part:IsA("BasePart") and part.AssemblyRootPart
			if root and not seen[root] and not root.Anchored then
				seen[root] = true
				table.insert(roots, root)
			end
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

local function start(seconds)
	used = true
	local now = os.clock()
	event = { started = now, hitBy = now + S.EaseIn + seconds / S.Scale + S.MissGrace, hitAt = nil, target = S.Scale }
	State.SlowMo:Fire(true)
end

local function stop()
	if not event then
		return
	end
	event = nil
	setScale(1)
	State.SlowMo:Fire(false)
end

-- Ease the time scale towards the event's target.
local function ease(dt)
	local now = os.clock()
	local hitAt = event.hitAt or (if now >= event.hitBy then now else nil)
	event.hitAt = hitAt
	local ending = now - event.started >= S.MaxTime - S.EaseOut or (hitAt and now - hitAt >= S.After)
	event.target = if ending then 1 else S.Scale
	local current = State.timeScale
	local rate = if event.target < current then (1 - S.Scale) / S.EaseIn else (1 - S.Scale) / S.EaseOut
	local scale = if event.target < current then math.max(event.target, current - rate * dt) else math.min(event.target, current + rate * dt)
	setScale(scale)
	if ending and scale >= 1 then
		stop()
	end
end

local function heartbeat(dt)
	if event then
		if State.phase ~= "Ragdoll" or os.clock() - event.started > S.MaxTime then
			stop()
		else
			ease(dt)
		end
		return
	end
	if used or State.phase ~= "Ragdoll" or not State.character or not ImpactRules.unlocked(State.profile, "SlowMo") then
		return
	end
	local core = Ragdoll.core(State.character)
	if not core then
		return
	end
	local velocity = core.AssemblyLinearVelocity / State.timeScale
	local speed = velocity.Magnitude
	if speed < S.MinSpeed or speed <= record then
		return
	end
	local seconds = predictHit(core.Position, velocity)
	if seconds then
		start(seconds)
	end
end

function SlowMo.active()
	return event ~= nil
end

function SlowMo.start()
	RunService.Heartbeat:Connect(heartbeat)
	State.RunReset:Connect(function()
		stop()
		used = false
		record = 0
	end)
	State.Bailed:Connect(function()
		record = math.max(State.recordSpeed(), State.run.maxSpeed)
	end)
	-- The first real hit after the slow-down started is the impact it was waiting for.
	State.Impact:Connect(function(part, _speed, _result, kind)
		if event and not event.hitAt and kind == nil then
			event.hitAt = os.clock()
			State.SlowMoHit:Fire(part)
		end
	end)
end

return SlowMo
