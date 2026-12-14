-- The wheelie ability (Config/Abilities): hold the slot key on the ground to lift the front wheel.
-- A balance needle drifts (Config/Abilities Wheelie): holding lifts the nose (needle right),
-- letting go drops it (needle left). In the green it scores like a grab tick (TrickController.award);
-- past the right end it loops out (a bail on the ramps, a fall in the lobby); back at the left end
-- the front wheel is down and the wheelie ends. UI/BalanceBar draws State.run.wheelie.
-- The bike tips up round its back tyre through the bike's own joints (BikeController.joint: the
-- Whip and Bars motors carry everything you see) and the rider turns with it (RiderPose.tilt), so
-- the physics chassis stays level on the ground and riding works as usual.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Abilities = require(Shared.Config.Abilities)
local Bike = require(Shared.Config.Bike)
local Tricks = require(Shared.Config.Tricks)
local RiderPose = require(Shared.Logic.RiderPose)
local State = require(script.Parent.Parent.State)
local BikeController = require(script.Parent.BikeController)
local TrickController = require(script.Parent.TrickController)
local TrickBucket = require(script.Parent.TrickBucket)

local Wheelie = {}

local W = Abilities.Wheelie
local TILTED = { "Whip", "Bars" } -- the chassis motors carrying the frame and the bars
local SETTLED = 0.005 -- radians: close enough to level

local current = nil -- the wheelie in progress
local settle = nil -- { angle, pivot, chassis, character }: easing the bike level after a wheelie

-- Pitch the bike's visible parts (and the rider) nose-up by `angle` radians round `pivot`, the back
-- tyre's contact point in chassis space (-Z forward). 0 = level.
local function pitchBike(chassis, character, angle: number, pivot: Vector3)
	local tilt = if angle > SETTLED then CFrame.new(pivot) * CFrame.Angles(angle, 0, 0) * CFrame.new(-pivot) else nil
	for _, name in TILTED do
		local joint = BikeController.joint(name)
		if joint and joint.Part0 == chassis then
			-- Part1 = chassis * C0 * Transform * C1^-1, so this puts the tilt in chassis space
			joint.Transform = if tilt then joint.C0:Inverse() * tilt * joint.C0 else CFrame.identity
		end
	end
	if character then
		RiderPose.tilt(character, tilt)
	end
end

-- The back tyre's contact point in chassis space: under the rear axle, on the ground.
local function rearContact(chassis)
	local rear = BikeController.joint("RearSpin")
	if not (rear and rear.Part0) then
		return nil
	end
	local axle = chassis.CFrame:PointToObjectSpace((rear.Part0.CFrame * rear.C0).Position)
	return Vector3.new(0, -Bike.Hover, axle.Z)
end

local function finish(reason: string)
	local c = current
	if not c then
		return
	end
	current = nil
	State.run.groundPose = nil
	State.run.wheelie = nil
	local chassis = BikeController.chassis()
	if reason ~= "loopout" and chassis then
		settle = { angle = c.angle, pivot = c.pivot, chassis = chassis, character = State.character }
	elseif State.character then
		-- looping out: the bike's parts stay tipped up (the wreck tumbles as it is), the rider is let go
		RiderPose.tilt(State.character, nil)
	end
	State.WheelieEnded:Fire(reason)
end

local function loopOut()
	local chassis = BikeController.chassis()
	local look = if chassis then chassis.CFrame.LookVector else Vector3.zero
	finish("loopout")
	TrickBucket.lose() -- a bike crash: the wheelie's unsecured ticks are thrown away
	State.RequestBail:Fire("loopout", -look * W.LoopOutPush + Vector3.yAxis * W.LoopOutPop)
end

-- Ease the bike level after a wheelie ends (or ended in the air). A trick taking the joints over,
-- or a different bike or rider, stops it.
local function stepSettle(dt)
	local s = settle
	local chassis = BikeController.chassis()
	if chassis ~= s.chassis or State.character ~= s.character then
		settle = nil
		return
	end
	s.angle *= math.exp(-dt * W.SettleRate)
	if State.run.trickBusy or s.angle <= SETTLED then
		s.angle = 0
		settle = nil
	end
	pitchBike(chassis, s.character, s.angle, s.pivot)
end

local function step(dt)
	if settle and not current then
		stepSettle(dt)
	end
	local c = current
	if not c then
		return
	end
	local chassis = BikeController.chassis()
	if State.phase ~= "Riding" or not chassis then
		finish("cancel")
		return
	end
	-- the needle: lift or drop, tipping away from the balance point, a random wander, damping
	c.time += dt
	local drift = math.clamp(math.noise(c.time * W.DriftRate, c.seed) * 2, -1, 1) * W.Drift
	local accel = (if c.held then W.Lift else -W.Drop) + W.Tip * (c.needle - W.Balance) + drift - W.Damping * c.speed
	c.speed += accel * dt
	c.needle += c.speed * dt
	if c.needle >= 1 then
		loopOut()
		return
	elseif c.needle <= 0 and c.speed <= 0 then
		finish("down")
		return
	end
	local balanced = c.needle >= W.Green[1] and c.needle <= W.Green[2]
	local warning = c.needle >= W.Warn
	if warning and not c.warned then
		State.WheelieWarning:Fire()
	end
	c.warned = warning
	-- in the green it ticks the multiplier like a grab (faster with the Handles upgrade)
	if balanced then
		c.tick += dt * State.stats.trickSpeed
		local every = c.def.tick or Tricks.GrabTick
		while c.tick >= every do
			c.tick -= every
			TrickController.award(c.def)
		end
	end
	c.angle += (c.needle * math.rad(W.MaxAngle) - c.angle) * (1 - math.exp(-dt * W.VisualRate))
	pitchBike(chassis, State.character, c.angle, c.pivot)
	local view = c.view
	view.needle, view.balanced, view.warning = c.needle, balanced, warning
	State.run.wheelie = view
end

function Wheelie.active(): boolean
	return current ~= nil
end

-- Lift the front wheel (riding on the ground only). holder = the input action holding it.
-- Pressed again while the nose is still up: lift again.
function Wheelie.begin(def, holder: string): boolean
	if current then
		if current.def ~= def then
			return false
		end
		current.holder, current.held = holder, true
		current.view.holder = holder
		return true
	end
	if State.phase ~= "Riding" then
		return false
	end
	local chassis = BikeController.chassis()
	local carry = settle and settle.chassis == chassis and settle -- still levelling out from the last one
	local pivot = if carry then carry.pivot elseif chassis then rearContact(chassis) else nil
	if not pivot then
		return false
	end
	settle = nil
	current = {
		def = def,
		holder = holder,
		held = true,
		needle = W.Start,
		speed = W.StartSpeed,
		time = 0,
		tick = 0,
		warned = false,
		pivot = pivot,
		angle = if carry then carry.angle else 0,
		seed = math.random() * 1000 + 0.5,
		view = { needle = W.Start, balanced = false, warning = false, holder = holder },
	}
	State.run.groundPose = def.pose
	State.run.wheelie = current.view
	State.WheelieStarted:Fire()
	return true
end

-- The key was let go: the nose starts to drop (the wheelie goes on until the needle runs out).
function Wheelie.release(holder: string)
	if current and current.holder == holder then
		current.held = false
	end
end

function Wheelie.start()
	RunService.Heartbeat:Connect(step)
	State.PhaseChanged:Connect(function(phase)
		if phase ~= "Riding" then
			finish("cancel")
		end
	end)
end

return Wheelie
