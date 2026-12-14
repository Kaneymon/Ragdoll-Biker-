-- Glide/ragdoll mode: bail off the bike, steer the tumble a little, and end the run at rest.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ground = require(Shared.Logic.Ground)
local Bike = require(Shared.Config.Bike)
local BikerItems = require(Shared.Config.BikerItems)
local Ragdoll = require(Shared.Logic.Ragdoll)
local BikeWreck = require(Shared.Logic.BikeWreck)
local MapGeometry = require(Shared.Logic.MapGeometry)
local EventRules = require(Shared.Logic.EventRules)
local RiderPose = require(Shared.Logic.RiderPose)
local SpeedCurve = require(Shared.Logic.SpeedCurve)
local Net = require(Shared.Net)
local State = require(script.Parent.Parent.State)
local Input = require(script.Parent.Input)
local BikeController = require(script.Parent.BikeController)
local TrickBucket = require(script.Parent.TrickBucket)

local RagdollController = {}

local active = nil -- { character, core, rest, time, floorY }
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include

local function flat(v)
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.zero
end

-- The body's velocity as it leaves the bike: the bike's, plus the Seat's push off it and any blast
-- (extra). The pushes are capped past the speed knee (Logic/SpeedCurve). In slow motion (bailing
-- from the air during the slow-mo button) it comes out in slow-motion units like every velocity.
-- Looping out of a wheelie (Controllers/Wheelie) falls off the back: no Seat push.
local function bailVelocity(ride, extra, reason)
	local scale = State.timeScale
	local velocity, push = Vector3.zero, extra or Vector3.zero
	if ride then
		local force = if reason == "loopout" then 0 else State.stats.bailForce
		local look = ride.chassis.CFrame.LookVector
		local travel = if ride.reverse then -look else look -- riding backwards (BikeController)
		-- Hitting something stops the bike, not the rider: keep the speed the bike had before the hit.
		velocity = ride.chassis.AssemblyLinearVelocity / scale
		local rolling = SpeedCurve.toActual(ride.speed)
		if State.phase == "Riding" and rolling > velocity.Magnitude then
			velocity = travel * rolling
		end
		push += Vector3.yAxis * force + look * force * 0.5
	end
	local result = SpeedCurve.capVelocity(velocity, velocity + push)
	-- every bail has some pop: at least BasePop up on top of the bike's own vertical speed
	local minUp = velocity.Y + Bike.Bail.BasePop
	if result.Y < minUp then
		result = Vector3.new(result.X, minUp, result.Z)
	end
	return result * scale
end

-- For a moment the body and the empty bike don't touch, so the bike can't cushion the impact or
-- carry the body with it (Config/Bike Bail). Only this client simulates both (Services/BikeService
-- keepOwned), so local NoCollisionConstraints are enough.
local function separate(character, bike)
	if not bike then
		return
	end
	local bodyParts, bikeParts = {}, {}
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(bodyParts, part)
		end
	end
	for _, part in bike:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide then
			table.insert(bikeParts, part)
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "BailNoCollide"
	for _, a in bodyParts do
		for _, b in bikeParts do
			local c = Instance.new("NoCollisionConstraint")
			c.Part0, c.Part1 = a, b
			c.Parent = folder
		end
	end
	folder.Parent = bike
	task.delay(Bike.Bail.NoCollide / math.max(State.timeScale, 0.05), function()
		folder:Destroy()
	end)
end

function RagdollController.bail(reason: string, extraVelocity: Vector3?)
	if not State.isRiding() then
		return
	end
	local character = State.character
	local ride = BikeController.release()
	local weld = ride and ride.chassis:FindFirstChild("RiderWeld")
	if weld then
		weld:Destroy()
	end
	if ride then -- the empty bike tumbles on its own from here
		BikeWreck.loosen(ride.bike)
		separate(character, ride.bike)
	end
	RiderPose.release(character)
	Ragdoll.enable(character, Ragdoll.surface(State.stats))
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end
	Ragdoll.setVelocity(character, bailVelocity(ride, extraVelocity, reason))

	local floorY = MapGeometry.floorY(EventRules.mapFor(State.profile, State.location())) -- (the event arena at the event)
	active = { character = character, core = Ragdoll.core(character), rest = 0, time = 0, floorY = floorY }
	State.setPhase("Ragdoll")
	Players.LocalPlayer:SetAttribute("BailReason", reason)
	State.Bailed:Fire(reason)
	-- the bike tricks secured so far (ones still in the trick bucket follow at RunFinished)
	Net.event("Bail"):FireServer(State.run.tricks, State.run.maxSpeed)
end

function RagdollController.character()
	return active and active.character
end

local function finish()
	active = nil
	-- the trick bucket, if the body never touched the floor (Controllers/TrickController settles it
	-- there): secured, unless a ragdoll trick is still held
	TrickBucket.settle(State.run.posed)
	State.setPhase("Resting")
	Net.event("RunFinished"):FireServer(State.run.ragdollTricks, State.run.tricks)
end

local function onGround()
	groundParams.FilterDescendantsInstances = Ground.instances()
	return workspace:Raycast(active.core.Position, Vector3.new(0, -Bike.Glide.GroundReach, 0), groundParams) ~= nil
end

-- True while the limp body is off the ground (ragdoll poses start in the air, Controllers/TrickController).
function RagdollController.inAir()
	return active ~= nil and State.phase == "Ragdoll" and not onGround()
end

-- Ground steering: Baby Oil (slide) takes it from GroundShare up to full and beyond.
local function groundControl(stats)
	local g = Bike.Glide
	return g.GroundShare + (1 - g.GroundShare) * stats.slide / g.FullGroundSlide
end

-- Air steering: Cardboard Wings airControl, topped up towards full control as speed builds.
local function airControl(stats)
	if stats.airControl >= 1 then
		return stats.airControl
	end
	local speedShare = math.clamp(active.core.AssemblyLinearVelocity.Magnitude / State.timeScale / Bike.Glide.FullSpeed, 0, 1)
	return stats.airControl + (1 - stats.airControl) * speedShare
end

-- How much steering you get right now (see Config/Bike Glide).
local function control()
	return if onGround() then groundControl(State.stats) else airControl(State.stats)
end

-- Camera-relative steering: WASD pushes the body and makes it tumble/flail in that direction
-- (W/S flips forwards/backwards, A/D cartwheels). Strength scales with Cardboard Wings and Baby Oil.
local function glide(dt)
	local move = Input.move()
	if move.Magnitude < 0.1 then
		return
	end
	local camera = workspace.CurrentCamera.CFrame
	local look, right = flat(camera.LookVector), flat(camera.RightVector)
	local strength = control()
	local direction = look * -move.Z + right * move.X
	if direction.Magnitude > 0 then
		local push = direction.Unit * Bike.Glide.Accel * strength * dt
		Ragdoll.addVelocity(active.character, SpeedCurve.capDelta(active.core.AssemblyLinearVelocity, push, State.timeScale))
	end
	local spinAxis = right * move.Z + look * -move.X
	local spin = active.core.AssemblyAngularVelocity + spinAxis * Bike.Glide.Spin * strength * dt
	local maxSpin = Bike.Glide.MaxSpin * strength * State.timeScale
	active.core.AssemblyAngularVelocity = if spin.Magnitude > maxSpin then spin.Unit * maxSpin else spin
end

-- Cardboard Wings glide (stats.glide = their level while worn, Config/BikerItems Glide): off the
-- ground the fall is slowed to MaxFall, and part of the fall speed taken off pushes the body forward
-- (the way it's going across the ground, or the camera's way when it's barely moving). Real speeds;
-- dt is game time (slow motion, State.timeScale).
local function wingGlide(dt)
	local level = State.stats.glide or 0
	if level <= 0 or onGround() then
		return
	end
	local g = BikerItems.Glide
	local scale = State.timeScale
	local velocity = active.core.AssemblyLinearVelocity / scale
	local maxFall = g.MaxFall - g.FallPerLevel * (level - 1)
	local excess = -velocity.Y - maxFall
	if excess <= 0 then
		return
	end
	-- what gravity adds this step comes straight off (so the fall holds at maxFall), and any faster
	-- fall eases down to it
	local cut = math.min(excess, State.gravity * dt + excess * (1 - math.exp(-g.Brake * dt)))
	local across = Vector3.new(velocity.X, 0, velocity.Z)
	local forward = if across.Magnitude > 5 then across.Unit else flat(workspace.CurrentCamera.CFrame.LookVector)
	local push = if across.Magnitude < g.MaxForward then forward * cut * g.Forward else Vector3.zero
	local delta = (Vector3.yAxis * cut + push) * scale
	Ragdoll.addVelocity(active.character, SpeedCurve.capDelta(active.core.AssemblyLinearVelocity, delta, scale))
end

-- The parts still joined to the core, following joints and sockets (a popped-off limb flies on
-- its own, so it isn't turned with the body).
local function attachedParts(character, core)
	local seen, queue = { [core] = true }, { core }
	local i = 1
	while queue[i] do
		local part = queue[i]
		i += 1
		for _, joint in part:GetJoints() do
			local a, b = nil, nil
			if joint:IsA("Constraint") then
				a = joint.Attachment0 and joint.Attachment0:FindFirstAncestorWhichIsA("BasePart")
				b = joint.Attachment1 and joint.Attachment1:FindFirstAncestorWhichIsA("BasePart")
			elseif joint:IsA("JointInstance") then
				a, b = joint.Part0, joint.Part1
			end
			for _, other in { a, b } do
				if other and not seen[other] and other:IsDescendantOf(character) then
					seen[other] = true
					table.insert(queue, other)
				end
			end
		end
	end
	return queue
end

-- Posed (a ragdoll pose held, Controllers/TrickController): the stick turns the body instead of
-- pushing it, round the body's own axes (the upper torso's), so W always rolls it forwards whichever
-- way it faces: W/S roll forwards/backwards, A/D spin it round its own up axis, at Glide.PosedSpin
-- of the bike's air flip speed (x the pose's Tricks spin). A tap turns it one full turn, faster
-- (Glide.PosedTapBoost); holding keeps it turning, and letting go finishes the turn it's on, then
-- it stops. Each turn starts with a whoosh (State.PosedTurn, Feedback). The stick is the only
-- thing turning the body while it's posed in the air: the body's own tumble is cancelled, so
-- between turns it holds still. Landing ends it.
local FULL_TURN = 2 * math.pi
local STICK = 0.5 -- how far the stick must be pushed to start a turn
local turns = {} -- pitch / yaw: { dir = 1 or -1, turned = radians, target = radians once let go, tap }

local function stickDir(value: number)
	return if value > STICK then 1 elseif value < -STICK then -1 else 0
end

-- One axis for one frame: held = -1/0/1, rate = full turning speed (radians/s), dt = game seconds.
-- Returns the signed speed to turn at this frame (0 = not turning).
local function turnAxis(name: string, held: number, rate: number, dt: number)
	local turn = turns[name]
	if held ~= 0 and (not turn or turn.dir ~= held) then
		turn = { dir = held, turned = 0 } -- pushed (or reversed): a fresh turn
		turns[name] = turn
		State.PosedTurn:Fire(name, active.core)
	end
	if not turn then
		return 0
	end
	if held ~= 0 then
		turn.target, turn.tap = nil, nil
	elseif not turn.target then
		turn.target = math.max(1, math.ceil(turn.turned / FULL_TURN)) * FULL_TURN -- finish this turn
		turn.tap = turn.turned < FULL_TURN -- let go during the first turn: a tap, which turns faster
	end
	local left = if turn.target then turn.target - turn.turned else math.huge
	if left <= 1e-4 then
		turns[name] = nil
		return 0
	end
	if turn.tap then
		rate *= Bike.Glide.PosedTapBoost
	end
	if dt <= 0 then
		return turn.dir * rate
	end
	local this = math.min(rate * dt, left) -- the last frame only turns what's left
	local before = turn.turned
	turn.turned += this
	if math.floor(turn.turned / FULL_TURN) > math.floor(before / FULL_TURN) and turn.turned < (turn.target or math.huge) then
		State.PosedTurn:Fire(name, active.core) -- held on into another turn
	end
	return turn.dir * this / dt
end

local function posedSpin(dt)
	if onGround() then
		table.clear(turns) -- landing ends a flip
		return
	end
	local move = Input.move()
	local rate = State.stats.spinSpeed * Bike.Glide.PosedSpin * State.run.posedSpin
	-- flips (the tuck flip, Config/Abilities flip) keep rolling their own way with no stick input
	local roll = stickDir(move.Z)
	if roll == 0 then
		roll = State.run.posedFlip or 0
	end
	local pitch = turnAxis("pitch", roll, Bike.AirSpin.Pitch * rate, dt)
	local yaw = turnAxis("yaw", stickDir(move.X), Bike.AirSpin.Yaw * rate, dt)
	-- W (move.Z < 0) turns round -right: the head goes the way the chest faces, a forward roll.
	-- With no turn going the spin is zero, so the body holds still.
	local body = active.core.CFrame
	local spin = (body.RightVector * pitch - body.UpVector * yaw) * State.trickScale -- (bullet time: barely slowed)
	local roots, mass, centre = {}, 0, Vector3.zero
	for _, part in attachedParts(active.character, active.core) do
		local root = part.AssemblyRootPart
		if root and not roots[root] then
			roots[root] = true
			local m = root.AssemblyMass
			mass += m
			centre += root.AssemblyCenterOfMass * m
		end
	end
	if mass <= 0 then
		return
	end
	centre /= mass
	-- Give the whole body the same extra turn, round its centre of mass, so the torso turns at
	-- exactly the stick's rate (its own tumble is gone) while the limbs keep moving into the pose.
	local delta = spin - active.core.AssemblyAngularVelocity
	for root in roots do
		root.AssemblyAngularVelocity += delta
		root.AssemblyLinearVelocity += delta:Cross(root.AssemblyCenterOfMass - centre)
	end
end

local function step(dt)
	if not active or State.phase ~= "Ragdoll" then
		return
	end
	-- Slow motion (State.timeScale): steering pushes scale with time squared, and rest and the
	-- time limit go by game time and real speed.
	local scale = State.timeScale
	if State.run.posed then
		posedSpin(dt * State.trickScale)
	else
		table.clear(turns) -- a new pose starts with no turn going
		glide(dt * scale * scale)
	end
	wingGlide(dt * scale)
	local speed = active.core.AssemblyLinearVelocity.Magnitude / scale
	State.run.maxSpeed = math.max(State.run.maxSpeed, SpeedCurve.toVirtual(speed)) -- records are virtual
	active.time += dt * scale
	active.rest = if speed < Bike.Rest.Speed then active.rest + dt * scale else 0
	if active.rest >= Bike.Rest.Time or active.time >= Bike.Rest.MaxTime or active.core.Position.Y < active.floorY - Bike.Rest.FallBelowMap then
		finish()
	end
end

function RagdollController.start()
	RunService.Heartbeat:Connect(step)
	State.RequestBail:Connect(RagdollController.bail)
	-- A new character (respawned before the old body came to rest, e.g. pulled back after falling
	-- off the lobby): forget the old body, or the camera keeps following it.
	State.PhaseChanged:Connect(function(phase)
		if phase == "Loading" then
			active = nil
		end
	end)
end

return RagdollController
