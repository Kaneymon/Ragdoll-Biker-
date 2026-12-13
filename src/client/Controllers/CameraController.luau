-- Chase camera for bike and ragdoll: follows travel direction, widens with speed, can shake.
-- FOV overshoot (Config/ImpactFx Fov): sudden speed gains kick the FOV wider and impacts kick it
-- narrower, on a spring that overshoots and settles, harder and wobblier the faster you go
-- (Fov.Dramatic). It also sways while concussed (setWave) and zooms in a little during slow motion.
-- Hold right mouse button to look around (like the default Roblox camera); the view eases back
-- behind the rider shortly after letting go while moving.
-- Past the speed knee (Logic/SpeedCurve) the FOV kick and its drama follow the virtual speed (the
-- HUD's), and the FOV widens further with the speed feel (Config/ImpactFx SpeedFeel).
-- The camera never comes closer to the rider than ImpactFx.Camera.MinDistance: when a wall or hill
-- would pull it in, it swings up over the rider until it has room (see place).
-- Respawns and teleports cut cleanly: while the new character loads the view holds still (it is
-- never handed back to the default Roblox camera, which swooped and wobbled as it settled), and the
-- first frame on the new spot snaps straight behind the rider with every spring at rest (see fresh).
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local UserGameSettings = UserSettings():GetService("UserGameSettings")

local State = require(script.Parent.Parent.State)
local BikeController = require(script.Parent.BikeController)
local RagdollController = require(script.Parent.RagdollController)
local Ragdoll = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Logic.Ragdoll)
local Ground = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Logic.Ground)
local SpeedCurve = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Logic.SpeedCurve)
local ImpactFx = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.ImpactFx)

local CameraController = {}

local BASE = { distance = 18, height = 7, fov = 70 }
local PER_SPEED = { distance = 0.015, height = 0.006, fov = 0.04 } -- how much speed pulls the camera back
local MAX_FOV_BONUS = 24
local SHAKE_DECAY = 6
local MAX_PITCH = 0.6 -- keeps the camera from looking straight up or down
local MAX_ELEVATION = 85 -- degrees: lifting the camera over the rider stops short of straight above
local CAM = ImpactFx.Camera
local FEEL = ImpactFx.SpeedFeel
local LOOK = {
	sensitivity = 0.004, -- radians per pixel of mouse movement (scaled by the player's mouse sensitivity)
	maxPitch = 1.0, -- radians the camera can tilt from level while looking around
	returnDelay = 1.5, -- seconds after letting go before the view drifts back behind the rider
	returnSpeed = 2, -- how quickly it drifts back (only while moving)
}

local direction = Vector3.new(0, 0, 1)
local shake = 0
local looking = false -- right mouse button held
local lookYaw, lookPitch = 0, 0 -- extra rotation added on top of the chase direction
local sinceLook = math.huge
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
local F = ImpactFx.Fov
local D = F.Dramatic
local MAX_FOV = 120 -- Roblox's limit
local kick = { offset = 0, velocity = 0, lastSpeed = nil, lastTarget = nil, drama = 0 }
local realSpeed = 0 -- the followed part's speed, slow motion taken out
local virtualSpeed = 0 -- the same as the HUD shows it (Logic/SpeedCurve)
local wave = { weight = 0, time = 0 } -- concussion sway
local lift = 0 -- degrees the camera is swung up over the rider to keep its distance
local placed = false -- the camera has followed a rider at least once (so it holds while loading)
local fresh = true -- the next frame is a new spot (spawn, respawn, teleport): snap, don't settle
local lastFocus = nil -- the followed part's position last frame (spots teleports)
local TELEPORT = 40 -- studs further in one frame than the part's own speed explains = a teleport

-- What to follow: the bailed body, else the bike, else the character (never a part that's gone).
local function subject()
	local character = RagdollController.character()
	local core = character and character.Parent and Ragdoll.core(character)
	if core and core.Parent then
		return core
	end
	local chassis = BikeController.chassis()
	if chassis and chassis.Parent then
		return chassis
	end
	core = State.character and Ragdoll.core(State.character)
	return if core and core.Parent then core else nil
end

local function limitPitch(v)
	return Vector3.new(v.X, math.clamp(v.Y, -MAX_PITCH, MAX_PITCH), v.Z).Unit
end

-- How far the camera can go from the focus this way before a hill or wall (Clearance in front of it).
local function room(focus, direction, length)
	local hit = workspace:Raycast(focus, direction * length, rayParams)
	return if hit then hit.Distance - CAM.Clearance else length
end

-- offset swung up over the rider by `degrees` (about the level axis across the view).
local function lifted(offset, degrees)
	local axis = offset:Cross(Vector3.yAxis)
	if degrees <= 0 or axis.Magnitude < 1e-3 then
		return offset
	end
	return CFrame.fromAxisAngle(axis.Unit, math.rad(degrees)) * offset
end

-- Where the camera goes: `offset` from the focus (back and up), but never closer than MinDistance.
-- A hill or wall in the way pulls it in front of it; when that would bring it inside MinDistance it
-- swings up through the Lift angles to the first with room (or the roomiest), at once, and eases
-- back down at LiftReturn degrees a second when the way clears.
local function place(focus, offset, dt)
	rayParams.FilterDescendantsInstances = Ground.instances()
	local length = offset.Magnitude
	local minDistance = math.min(CAM.MinDistance, length)
	local elevation = math.deg(math.asin(math.clamp(offset.Unit.Y, -1, 1)))
	local maxLift = math.max(0, MAX_ELEVATION - elevation)
	local need = nil
	local bestRoom, bestLift = room(focus, offset.Unit, length), 0
	if bestRoom >= minDistance then
		need = 0
	else
		for _, degrees in CAM.Lift do
			local d = math.min(degrees, maxLift)
			local space = room(focus, lifted(offset, d).Unit, length)
			if space >= minDistance then
				need = d
				break
			elseif space > bestRoom then
				bestRoom, bestLift = space, d
			end
		end
	end
	lift = math.min(math.max(need or bestLift, lift - CAM.LiftReturn * dt), maxLift)
	local direction = lifted(offset, lift).Unit
	return focus + direction * math.clamp(room(focus, direction, length), minDistance, length)
end

-- Turn the chase direction by the player's look offset, keeping the tilt within limits.
local function orbited(dir)
	if lookYaw == 0 and lookPitch == 0 then
		return dir
	end
	local yaw = math.atan2(-dir.X, -dir.Z) + lookYaw
	local pitch = math.clamp(math.asin(math.clamp(dir.Y, -1, 1)) + lookPitch, -LOOK.maxPitch, LOOK.maxPitch)
	return (CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)).LookVector
end

local function updateLook(dt, speed)
	if looking then
		sinceLook = 0
		local delta = UserInputService:GetMouseDelta() * LOOK.sensitivity * UserGameSettings.MouseSensitivity
		lookYaw -= delta.X
		lookPitch = math.clamp(lookPitch - delta.Y, -LOOK.maxPitch * 2, LOOK.maxPitch * 2)
		return
	end
	sinceLook += dt
	if speed > 5 and sinceLook > LOOK.returnDelay then
		local keep = math.exp(-dt * LOOK.returnSpeed)
		lookYaw = math.atan2(math.sin(lookYaw), math.cos(lookYaw)) * keep
		lookPitch *= keep
		if math.abs(lookYaw) < 0.001 and math.abs(lookPitch) < 0.001 then
			lookYaw, lookPitch = 0, 0
		end
	end
end

local function setLooking(on)
	looking = on
	UserInputService.MouseBehavior = if on then Enum.MouseBehavior.LockCurrentPosition else Enum.MouseBehavior.Default
end

function CameraController.shake(amount: number)
	shake = math.max(shake, amount)
end

-- Real speed (studs/s) of whatever the camera follows.
function CameraController.speed(): number
	return realSpeed
end

-- The same speed as the HUD shows it: virtual past the speed knee (Logic/SpeedCurve).
function CameraController.virtualSpeed(): number
	return virtualSpeed
end

-- 0..1 strength of the concussion sway.
function CameraController.setWave(weight: number)
	wave.weight = weight
end

local function lerp(a, b, t)
	return a + (b - a) * t
end

-- FOV overshoot spring: kicked by sudden speed changes (virtual past the knee, as the HUD shows
-- them, so it feels like the speed you read), pulled back to 0. How dramatic it is
-- (0..1) follows the speed up at once and eases off over Dramatic.FadeTime.
local function stepKick(dt, target, speed)
	if kick.lastTarget ~= target then -- new subject (bail, respawn): no fake jump
		kick.lastTarget, kick.lastSpeed = target, speed
	end
	kick.drama = math.max(math.clamp(speed / D.FullAt, 0, 1), kick.drama - dt / D.FadeTime)
	local drama = kick.drama
	local gain = lerp(1, D.Gain, drama)
	local change = speed - kick.lastSpeed
	kick.lastSpeed = speed
	local rate = change / math.max(dt, 1e-3)
	if State.phase == "Ready" then
		-- waiting at the start: the bike being held on its spot isn't a speed change
	elseif rate > F.AccelRate then
		kick.velocity += change * F.UpGain * gain
	elseif rate < -F.DecelRate then
		kick.velocity += change * F.DownGain * gain
	end
	local stiffness = lerp(F.Stiffness, D.Stiffness, drama)
	local damping = 2 * math.sqrt(stiffness) * lerp(F.Damping, D.Damping, drama)
	kick.velocity += (-stiffness * kick.offset - damping * kick.velocity) * dt
	local narrower, wider = lerp(F.MaxNarrower, D.MaxNarrower, drama), lerp(F.MaxWider, D.MaxWider, drama)
	kick.offset = math.clamp(kick.offset + kick.velocity * dt, -narrower, wider)
	return kick.offset
end

-- Concussion sway: a slow roll, yaw and FOV wave.
local function stepWave(dt)
	if wave.weight <= 0 then
		wave.time = 0
		return CFrame.identity, 0
	end
	local W = ImpactFx.Concussion.Wave
	wave.time += dt
	local t = wave.time * W.Speed * math.pi * 2
	local w = wave.weight
	local roll = math.rad(W.Roll) * math.sin(t) * w
	local yaw = math.rad(W.Yaw) * math.sin(t * 0.63 + 1.3) * w
	return CFrame.Angles(0, yaw, roll), W.Fov * math.sin(t * 1.37) * w
end

local function step(dt)
	local camera = workspace.CurrentCamera
	local target = subject()
	if not target or State.phase == "Loading" then
		-- Respawning or travelling: hold the last view until the new bike is ready (handing it to the
		-- default camera for those moments made it swoop and wobble), then start afresh.
		camera.CameraType = if placed then Enum.CameraType.Scriptable else Enum.CameraType.Custom
		fresh = true
		realSpeed, virtualSpeed = 0, 0
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable

	local velocity = target.AssemblyLinearVelocity
	local speed = velocity.Magnitude / State.timeScale -- slow motion keeps the camera where it was
	-- Moved much further than its speed explains (a ramp reset, a teleport): treat it as a new spot.
	if lastFocus and (target.Position - lastFocus).Magnitude > speed * dt + TELEPORT then
		fresh = true
	end
	lastFocus = target.Position
	if fresh then
		-- A new spot: snap straight behind the rider with every spring at rest, so nothing has to
		-- settle (no FOV wobble, no swing round from the old heading, no lift easing down).
		fresh = false
		lookYaw, lookPitch, sinceLook = 0, 0, math.huge
		kick.offset, kick.velocity, kick.drama = 0, 0, 0
		kick.lastTarget, kick.lastSpeed = target, SpeedCurve.toVirtual(speed)
		lift, shake = 0, 0
		direction = limitPitch(if speed > 5 and State.phase ~= "Ready" then velocity.Unit else target.CFrame.LookVector)
	end
	placed = true
	realSpeed = speed
	virtualSpeed = SpeedCurve.toVirtual(speed)
	-- Follow the travel direction including slope, so the camera rides above ramps instead of inside them.
	-- Waiting at the start it looks along the bike (the hold on its spot moves it, but that isn't travel).
	if State.phase == "Ready" then
		direction = limitPitch(target.CFrame.LookVector)
	elseif speed > 5 then
		direction = direction:Lerp(limitPitch(velocity.Unit), math.min(1, dt * 2)).Unit
	end

	updateLook(dt, speed)
	local view = orbited(direction)

	-- (waiting at the start the bike is only held on its spot: no pull back or widening for that)
	local pace = if State.phase == "Ready" then 0 else speed
	local distance = BASE.distance + pace * PER_SPEED.distance
	local height = BASE.height + pace * PER_SPEED.height
	local focus = target.Position + Vector3.new(0, 2, 0)
	local goal = CFrame.lookAt(place(focus, -view * distance + Vector3.new(0, height, 0), dt), focus)
	-- Position follows the rider exactly (no lag at high speed); only the direction is smoothed.
	local cf = goal
	if shake > 0.01 then
		cf *= CFrame.Angles((math.random() - 0.5) * shake * 0.05, (math.random() - 0.5) * shake * 0.05, 0)
		shake *= math.exp(-dt * SHAKE_DECAY)
	end
	local sway, swayFov = stepWave(dt)
	camera.CFrame = cf * sway
	local slow = (1 - State.timeScale) / (1 - ImpactFx.SlowMo.Scale) * ImpactFx.SlowMo.Fov
	local feel = FEEL.Fov * SpeedCurve.feel(virtualSpeed) -- wider still past the speed knee
	local fov = BASE.fov + math.min(pace * PER_SPEED.fov, MAX_FOV_BONUS) + feel + stepKick(dt, target, virtualSpeed) + swayFov + slow
	camera.FieldOfView = math.clamp(fov, 20, MAX_FOV)
end

function CameraController.start()
	RunService:BindToRenderStep("RagdollBikerCamera", Enum.RenderPriority.Camera.Value + 1, step)
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.MouseButton2 and not processed then
			setLooking(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 and looking then
			setLooking(false)
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		if looking then
			setLooking(false)
		end
	end)
end

return CameraController
