-- Bike mode: pedal, brake, steer and bunnyhop on the ground; spin in the air; land or crash.
-- Landing tail first (spun round in the air) rides away backwards: the controls, camera and speed
-- follow the way the bike goes and only the bike faces the other way, until the next landing.
-- Ground riding sets the chassis velocity directly (arcade feel); air time is real physics.
-- Speed soft cap (Logic/SpeedCurve): ride.speed is the virtual speed (what the HUD shows; pedalling,
-- slopes, drag and top speed work in it as before) and the bike really moves at toActual of it.
-- Launch pops and air boosts have their gains capped. Slow motion (State.timeScale) in the air
-- slows spins, boosts and air time with it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ground = require(Shared.Logic.Ground)
local StarterHandling = require(Shared.Logic.StarterHandling)
local TutorialRules = require(Shared.Logic.TutorialRules)
local Bike = require(Shared.Config.Bike)
local SpeedCurve = require(Shared.Logic.SpeedCurve)
local State = require(script.Parent.Parent.State)
local Input = require(script.Parent.Input)
local TrickBucket = require(script.Parent.TrickBucket)

local BikeController = {
	boostAccel = 0, -- set by GearController while boosting
}

local UP = Vector3.yAxis
local LEAVE_MARGIN = 1.4
local CRASH_SPEED_RATIO = 0.35
local CRASH_MIN_SPEED = 70
local TRUE_SPEED_RESPONSE = 12 -- how fast the measured speed follows (higher = jumpier)

local ride = nil -- current bike context
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, 1)
end

local function cast(direction: Vector3, length: number)
	return workspace:Raycast(ride.chassis.Position, direction * length, rayParams)
end

function BikeController.chassis()
	return ride and ride.chassis
end

function BikeController.joint(name: string)
	return ride and ride.joints[name]
end

function BikeController.speed()
	return ride and ride.chassis.AssemblyLinearVelocity.Magnitude or 0
end

-- How fast the bike really moves (studs/s, slow motion taken out), measured from how far it went
-- each frame. Differs from groundSpeed() when something holds the bike back, e.g. riding into a wall.
function BikeController.trueSpeed(): number
	return ride and ride.trueSpeed or 0
end

-- Riding backwards right now (landed tail first; it lasts until the next landing).
function BikeController.reversed(): boolean
	return ride ~= nil and ride.reverse == true
end

-- Riding speed along the ground (virtual studs/s, Logic/SpeedCurve), 0 off the bike.
function BikeController.groundSpeed(): number
	return ride and ride.speed or 0
end

-- Pedalling on the ground right now (the cranks turn; Feedback/BikeAudio plays the pedal loop).
function BikeController.pedalling(): boolean
	return ride ~= nil and State.phase == "Riding" and Input.move().Z < -0.1
end

-- Stopped on the bike: waiting at the top of the ramp, or barely moving and not pedalling or
-- crouching for a hop. The rider puts a foot down (Config/Poses Stand).
function BikeController.standing(): boolean
	if not ride or ride.charge or State.run.groundPose then -- groundPose: the wheelie (Controllers/Wheelie)
		return false
	end
	if State.phase == "Ready" then
		return Input.move().Z > -0.3
	end
	return State.phase == "Riding" and ride.speed < Bike.Stand.Speed and Input.move().Z > -0.1
end

-- Leaning onto the foot that's down when stopped (blends back upright when riding off).
local function stepLean(dt)
	local goal = if BikeController.standing() then Bike.Stand.Lean else 0
	ride.lean += (goal - ride.lean) * (1 - math.exp(-dt * Bike.Stand.LeanRate))
	-- the busted starter bike rocks with its wobble (Logic/StarterHandling)
	return CFrame.Angles(0, 0, math.rad(ride.lean + StarterHandling.lean(ride.handling)))
end

-- Air step ------------------------------------------------------------------
local function land(hit)
	local chassis = ride.chassis
	local cf, velocity, n = chassis.CFrame, chassis.AssemblyLinearVelocity, hit.Normal
	local look = cf.LookVector - n * cf.LookVector:Dot(n)
	local planar = velocity - n * velocity:Dot(n)
	local upright = cf.UpVector:Dot(n) >= math.cos(math.rad(Bike.CrashAngle))
	-- lined up with the way it's going: nose first, or tail first (a backwards landing rides away
	-- backwards, ride.reverse)
	local along = if look.Magnitude > 0.1 and planar.Magnitude > 0 then look.Unit:Dot(planar.Unit) else 1
	local lined = math.cos(math.rad(Bike.SideslipAngle))
	local reverse = planar.Magnitude >= 20 and along <= -lined
	local straight = planar.Magnitude < 20 or along >= lined or reverse
	ride.hop = nil
	-- how hard it hit: the frame before touching down (contact may already have slowed the bike)
	-- or a share of the straight-down speed, so slope landings bounce too. Real speeds: slow motion
	-- ends with the landing (Controllers/SlowMo), which turns the velocity set here back to real.
	local scale = State.timeScale
	local before = ride.airVel or velocity
	local impact = math.max(-velocity:Dot(n), -before:Dot(n), -before.Y * Bike.LandBounce.fall, 0) / scale
	-- a landing harder than the Seat takes is a crash (on the maps; Config/BikeUpgrades seat)
	local tooHard = State.rules().hardLandings == true and impact > State.stats.landLimit
	if upright and straight and not State.run.trickBusy and not tooHard then
		local travel = if reverse then -look.Unit else look.Unit
		ride.reverse = reverse
		ride.heading = flat(travel)
		ride.speed = SpeedCurve.toVirtual(math.max(0, velocity:Dot(travel)) / scale)
		ride.align.CFrame = CFrame.lookAt(Vector3.zero, look.Unit, n)
		ride.align.Enabled = true
		-- sit the bike at ride height (a fast fall would otherwise sink into the deck this frame),
		-- then the suspension takes the hit and bounces back up
		chassis.CFrame += n * (Bike.Hover - (chassis.Position - hit.Position):Dot(n))
		chassis.AssemblyLinearVelocity = planar
		local spec = Bike.LandBounce
		ride.bounce = 0
		ride.bounceSpeed = math.min(impact * spec.share, spec.max)
		if ride.airTime >= spec.airTime then
			ride.bounceSpeed = math.max(ride.bounceSpeed, spec.min)
		end
		-- still holding Hop: crouch straight away for the next bunnyhop
		ride.charge = if State.rules().hop and Input.isDown("Hop") then 0 else nil
		ride.chargeMove = Input.move()
		State.setPhase("Riding")
		State.Landed:Fire(impact, hit.Instance, hit.Material)
	else
		local hard = tooHard and upright and straight
		if hard then
			State.Notify:Fire("NOTE_HARD_LANDING")
		end
		-- the trick bucket (Controllers/TrickBucket): square on the wheels but harder than the Seat
		-- takes still lands the tricks, so they're secured before the rider is thrown; any other
		-- crash landing (bad angle, sideslip, mid-move) throws them away
		if hard and not State.run.trickBusy then
			TrickBucket.bank()
		else
			TrickBucket.lose()
		end
		State.RequestBail:Fire("crash")
	end
end

-- With no flip input the leading end gently follows the flight path, so a clean jump lands clean:
-- the nose, or the tail when the bike flies backwards (launched riding backwards, or spun round).
local function noseFollow(cf, velocity)
	if velocity.Magnitude < 10 then
		return 0
	end
	local lead = if cf.LookVector:Dot(velocity) < 0 then -cf.LookVector else cf.LookVector
	return lead:Cross(velocity.Unit):Dot(cf.RightVector) * Bike.AirSpin.AutoLevel
end

-- Pitch with no flip input: after a bunnyhop the front lifts first then the bike levels out
-- (a hop straight up would otherwise point the nose at the sky); off a kicker it follows the flight.
local function noseAuto(cf, velocity, dt)
	local hop = ride.hop
	if not hop then
		return noseFollow(cf, velocity)
	elseif hop.nose > 0 then
		hop.nose -= dt * State.timeScale
		return Bike.Hop.NoseUp
	end
	return -cf.LookVector.Y * Bike.Hop.Level
end

-- Stick input in the air. Off a bunnyhop, a direction held since before the crouch (W to pedal,
-- A/D to steer) doesn't flip the bike until it's let go and pressed again.
local function airMove()
	local move = Input.move()
	local hop = ride.hop
	if hop then
		hop.lockPitch = hop.lockPitch and math.abs(move.Z) > 0.1
		hop.lockYaw = hop.lockYaw and math.abs(move.X) > 0.1
		move = Vector3.new(if hop.lockYaw then 0 else move.X, 0, if hop.lockPitch then 0 else move.Z)
	end
	return move
end

local function stepAir(dt)
	local chassis = ride.chassis
	local cf = chassis.CFrame
	local move = airMove()
	local scale = State.timeScale -- slow motion: turn, push and count air time in game time
	local spin = State.stats.spinSpeed * (if ride.hop then Bike.Hop.Spin else 1)
	local pitch = if math.abs(move.Z) > 0.1 then move.Z * Bike.AirSpin.Pitch * spin else noseAuto(cf, chassis.AssemblyLinearVelocity, dt)
	-- A/D spin the bike round flat (360s); it always levels its lean on its own
	local yaw = if math.abs(move.X) > 0.1 then -move.X * Bike.AirSpin.Yaw * spin else 0
	local roll = cf.RightVector.Y * Bike.AirSpin.AutoLevel
	-- spins turn at State.trickScale (the same as scale, except bullet time slows them far less)
	local target = (cf.RightVector * pitch + cf.LookVector * roll + cf.UpVector * yaw) * State.trickScale
	chassis.AssemblyAngularVelocity = chassis.AssemblyAngularVelocity:Lerp(target, math.min(1, dt * State.trickScale * Bike.AirSpin.Response))
	if BikeController.boostAccel > 0 then
		local velocity = chassis.AssemblyLinearVelocity
		local push = cf.LookVector * BikeController.boostAccel * dt * scale * scale
		chassis.AssemblyLinearVelocity = velocity + SpeedCurve.capDelta(velocity, push, scale)
	end
	ride.grace -= dt * scale
	ride.airTime += dt * scale
	if ride.grace <= 0 then
		local fallSpeed = math.max(0, -chassis.AssemblyLinearVelocity.Y)
		local hit = cast(-UP, Bike.Hover + 0.5 + fallSpeed * dt * 2)
		if hit then
			land(hit)
			return
		end
	end
	ride.airVel = chassis.AssemblyLinearVelocity
end

-- Ground step ---------------------------------------------------------------
-- popNormal = push off this way (ramps/kickers; bunnyhops are popHop). The launch is the Pedals
-- jumpHeight plus a share of entry speed, so faster runs and better pedals fly higher.
local function leaveGround(popNormal, fromKicker)
	ride.charge, ride.popQueued = nil, false
	ride.align.Enabled = false
	ride.grace = Bike.LeaveGroundGrace
	ride.airTime, ride.airVel = 0, nil
	if popNormal then
		local pop = State.stats.jumpHeight + (if fromKicker then ride.speed * Bike.LaunchPopPerSpeed else 0)
		local velocity = ride.chassis.AssemblyLinearVelocity
		ride.chassis.AssemblyLinearVelocity = velocity + SpeedCurve.capDelta(velocity, popNormal * pop)
	end
	State.setPhase("Air")
	State.Launched:Fire(if fromKicker then "kicker" else "edge")
end

local function checkBlocked(forward, dt)
	local actual = ride.chassis.AssemblyLinearVelocity:Dot(forward)
	if ride.speed > CRASH_MIN_SPEED and actual < SpeedCurve.toActual(ride.speed) * CRASH_SPEED_RATIO then
		ride.blocked += 1
	else
		ride.blocked = 0
	end
	return ride.blocked >= 2
end

-- The suspension after a landing: a damped spring on the ride height.
local function stepBounce(dt)
	local spec = Bike.LandBounce
	ride.bounceSpeed += (-spec.stiffness * ride.bounce - spec.damping * ride.bounceSpeed) * dt
	ride.bounce += ride.bounceSpeed * dt
	if ride.bounce < -spec.sag then -- bottomed out: kick back up instead of sinking the wheels
		ride.bounce = -spec.sag
		ride.bounceSpeed = math.max(ride.bounceSpeed, -ride.bounceSpeed * spec.rebound)
	end
end

local function stepIdle(dt)
	if not State.rules().bail then
		return
	end
	if ride.speed < 2 then
		ride.idle += dt
	else
		ride.idle = 0
	end
	if ride.idle >= Bike.AutoBailIdle then
		State.RequestBail:Fire("idle")
	end
end

-- Bunnyhop: how far into the crouch (0..1) and the pop when Hop is let go.
local function hopCharge()
	return if ride.charge then math.min(1, ride.charge / Bike.Hop.ChargeTime) else 0
end

local function popHop(forward, n)
	local spec = Bike.Hop
	local pop = spec.Min + (spec.Max - spec.Min) * hopCharge() + State.stats.jumpHeight * spec.PedalShare
	-- directions held since the crouch began are riding (pedal, steer), not flip input
	local move, held = Input.move(), ride.chargeMove
	ride.charge, ride.popQueued = nil, false
	ride.align.Enabled = false
	ride.grace = Bike.LeaveGroundGrace
	ride.airTime, ride.airVel = 0, nil
	ride.hop = { nose = spec.NoseTime, lockPitch = move.Z * held.Z > 0.01, lockYaw = move.X * held.X > 0.01 }
	local rolling = forward * SpeedCurve.toActual(ride.speed)
	ride.chassis.AssemblyLinearVelocity = rolling + SpeedCurve.capDelta(rolling, n * pop)
	State.setPhase("Air")
	State.Launched:Fire("hop")
end

local function stepGround(dt)
	local hit = cast(-ride.chassis.CFrame.UpVector, Bike.RayLength)
	if not hit or hit.Distance > Bike.Hover + math.max(ride.bounce, 0) + LEAVE_MARGIN then
		local kicker = ride.groundPart and ride.groundPart:GetAttribute("Launch")
		leaveGround(if kicker then ride.normal else nil, kicker)
		return
	end
	local n = hit.Normal
	ride.normal, ride.groundPart = n, hit.Instance

	local move = Input.move()
	local falloff = Bike.TurnFalloff / (Bike.TurnFalloff + ride.speed)
	-- the busted starter bike: sluggish steering, wobble and pull (Logic/StarterHandling)
	-- (the Handlebars' steerSpeed turns it faster)
	local turn = StarterHandling.steer(ride.handling, -move.X * Bike.TurnRate * State.stats.steerSpeed * falloff, falloff, ride.speed, dt)
	ride.heading = CFrame.fromAxisAngle(UP, turn * dt) * ride.heading
	local forward = (ride.heading - n * ride.heading:Dot(n)).Unit
	if checkBlocked(forward, dt) then
		TrickBucket.lose() -- rode into something: a bike crash throws the trick bucket away
		State.RequestBail:Fire("crash")
		return
	end

	local accel = -State.gravity * Bike.GravityScale * forward.Y - Bike.RollingDrag - Bike.AirDrag * ride.speed ^ 2
	-- the busted starter bike's chain can slip: no push until it catches again
	local drive, slipped = StarterHandling.drive(ride.handling, move.Z < -0.1, dt)
	if slipped then
		State.ChainSlipped:Fire()
	end
	if move.Z < -0.1 and ride.speed < State.stats.cycleSpeed then
		accel += Bike.PedalAccel * State.stats.speedMult * -move.Z * drive
	elseif move.Z > 0.1 then
		accel -= Bike.BrakeDecel * move.Z
	end
	accel += BikeController.boostAccel
	ride.speed = math.clamp(ride.speed + accel * dt, 0, Bike.MaxSpeed * State.stats.speedMult)

	stepBounce(dt)
	-- riding backwards (landed tail first): the bike faces back up the way it's going
	ride.align.CFrame = CFrame.lookAt(Vector3.zero, if ride.reverse then -forward else forward, n) * stepLean(dt)
	if ride.popQueued then
		popHop(forward, n)
		return
	end
	if ride.charge then
		ride.charge += dt
	end
	local height = Bike.Hover + ride.bounce - Bike.Hop.Crouch * hopCharge()
	ride.chassis.AssemblyLinearVelocity = forward * SpeedCurve.toActual(ride.speed) + n * ((height - hit.Distance) * Bike.Spring + ride.bounceSpeed)
	stepIdle(dt)
end

local function stepReady(dt)
	local chassis = ride.chassis
	chassis.AssemblyLinearVelocity = (ride.hold.Position - chassis.Position) * 10
	chassis.AssemblyAngularVelocity = Vector3.zero
	ride.align.CFrame = ride.hold.Rotation * stepLean(dt)
	if Input.move().Z < -0.3 or ride.charge then
		State.setPhase("Riding")
	end
end

local STEPS = { Ready = stepReady, Riding = stepGround, Air = stepAir }

-- The bike's real speed from its change in position (the ground step sets its velocity to
-- ride.speed even while a wall holds it still). A jump of position faster than the bike can go is
-- a teleport and doesn't count.
local function measure(dt)
	local position = ride.chassis.Position
	local last = ride.lastPosition
	ride.lastPosition = position
	if not last or dt <= 0 then
		ride.trueSpeed = ride.trueSpeed or 0
		return
	end
	local measured = (position - last).Magnitude / dt / State.timeScale
	if measured <= Bike.MaxSpeed * 2 then
		ride.trueSpeed += (measured - ride.trueSpeed) * math.min(1, dt * TRUE_SPEED_RESPONSE)
	end
end

local function step(dt)
	if not ride or not ride.chassis.Parent then
		return
	end
	measure(dt)
	local stepFn = STEPS[State.phase]
	if stepFn then
		local chassis = ride.chassis -- a crash inside the step can release the ride
		stepFn(dt)
		State.run.maxSpeed = math.max(State.run.maxSpeed, SpeedCurve.toVirtual(chassis.AssemblyLinearVelocity.Magnitude / State.timeScale))
	end
end

local function spinWheels(dt)
	if not ride then
		return
	end
	local wheelSpin = SpeedCurve.toActual(ride.speed) * State.timeScale / ride.wheelRadius * (if ride.reverse then -1 else 1)
	ride.wheelAngle = (ride.wheelAngle + wheelSpin * dt) % (math.pi * 2)
	local roll = CFrame.Angles(-ride.wheelAngle, 0, 0)
	ride.joints.FrontSpin.Transform = roll
	ride.joints.RearSpin.Transform = roll
	-- pedals turn only while pedalling on the ground (BMX freewheel)
	if BikeController.pedalling() then
		local pedalSpin = math.min(math.max(wheelSpin, 4) / Bike.PedalGearRatio, Bike.PedalMaxSpin) * StarterHandling.crankSpin(ride.handling)
		ride.crankAngle = (ride.crankAngle + pedalSpin * dt) % (math.pi * 2)
	end
	ride.joints.Crank.Transform = CFrame.Angles(-ride.crankAngle, 0, 0)
end

-- Public --------------------------------------------------------------------
local PART_TIMEOUT = 10

-- Start driving a bike. isCurrent() says whether this bike still belongs to the live character:
-- quick respawns (several purchases in a row) replace bikes while older calls are still waiting.
-- Returns false when the bike went away or is no longer wanted.
function BikeController.attach(bike: Model, isCurrent: () -> boolean): boolean
	local chassis = bike:WaitForChild("Chassis", PART_TIMEOUT)
	local frameRoot = bike:WaitForChild("FrameRoot", PART_TIMEOUT)
	local barsRoot = bike:WaitForChild("BarsRoot", PART_TIMEOUT)
	if not (chassis and frameRoot and barsRoot and bike.Parent and isCurrent()) then
		return false
	end
	rayParams.FilterDescendantsInstances = Ground.instances()
	ride = {
		bounce = 0, -- landing suspension (stepBounce)
		bounceSpeed = 0,
		bike = bike,
		chassis = chassis,
		align = chassis:WaitForChild("Upright"),
		joints = {
			Whip = chassis:WaitForChild("Whip"),
			Bars = chassis:WaitForChild("Bars"),
			-- the mesh bike's front wheel turns with the forks (BikeBuilder)
			FrontSpin = (if bike:GetAttribute("FrontOnBars") then barsRoot else frameRoot):WaitForChild("FrontSpin"),
			RearSpin = frameRoot:WaitForChild("RearSpin"),
			Crank = frameRoot:WaitForChild("Crank"),
		},
		-- where the server placed the bike (BikeService sets Start), so a bike that dropped before
		-- this ran is pulled back up to its spot on the player's own ramp
		hold = bike:GetAttribute("Start") or chassis.CFrame,
		heading = flat(chassis.CFrame.LookVector), -- the way it's going along the ground
		reverse = false, -- riding backwards: landed tail first, the bike faces back against heading
		normal = chassis.CFrame.UpVector,
		groundPart = nil,
		speed = 0,
		charge = nil, -- seconds Hop has been held on the ground (crouching for a bunnyhop)
		chargeMove = Vector3.zero, -- the move stick when the crouch began
		popQueued = false, -- Hop let go: pop on the next ground step
		hop = nil, -- in the air off a bunnyhop (see noseAuto, airMove)
		grace = 0,
		airTime = 0, -- seconds in the air this jump
		airVel = nil, -- chassis velocity last air step (the landing bounce reads it)
		lean = 0, -- degrees leaned onto the foot that's down (stepLean)
		idle = 0,
		blocked = 0,
		wheelRadius = bike:GetAttribute("WheelRadius") or Bike.WheelRadius,
		wheelAngle = 0,
		crankAngle = 0,
		-- the busted starter bike's handling, from the repairs bought (Logic/StarterHandling; the
		-- tutorial lends a repaired bike, Logic/TutorialRules)
		handling = StarterHandling.new(TutorialRules.bikeLevels(State.profile, State.location())),
	}
	ride.align.CFrame = ride.hold.Rotation
	ride.align.Enabled = true
	State.setPhase("Ready")
	return true
end

-- Put the bike back at a start spot, stopped and waiting (Ready). The ramp guard
-- (Controllers/RampGuard) uses it when a rider rides back up past their start.
function BikeController.resetTo(cframe: CFrame)
	if not ride then
		return
	end
	local chassis = ride.chassis
	chassis.CFrame = cframe
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.AssemblyAngularVelocity = Vector3.zero
	ride.hold = cframe
	ride.heading = flat(cframe.LookVector)
	ride.reverse = false
	ride.normal = cframe.UpVector
	ride.speed = 0
	ride.charge, ride.popQueued, ride.hop = nil, false, nil
	ride.bounce, ride.bounceSpeed = 0, 0
	ride.lastPosition = nil
	ride.align.CFrame = cframe.Rotation
	State.setPhase("Ready")
end

-- Stop driving the bike (bail). Returns the old context so the rider can inherit its motion.
function BikeController.release()
	local old = ride
	ride = nil
	if old then
		old.align.Enabled = false
	end
	return old
end

local function onHopBegan(name)
	if name == "Hop" and ride and State.rules().hop and (State.phase == "Ready" or State.phase == "Riding") then
		if not ride.charge then
			ride.charge, ride.chargeMove = 0, Input.move()
		end
	end
end

local function onHopEnded(name)
	if name == "Hop" and ride and ride.charge then
		ride.popQueued = true
	end
end

function BikeController.start()
	Input.Began:Connect(onHopBegan)
	Input.Ended:Connect(onHopEnded)
	RunService.Heartbeat:Connect(step)
	RunService.RenderStepped:Connect(spinWheels)
	-- a repair bought mid-ride (lobby) fixes the bike straight away
	State.ProfileChanged:Connect(function(profile)
		if ride then
			StarterHandling.refresh(ride.handling, TutorialRules.bikeLevels(profile, State.location()))
		end
	end)
end

return BikeController
