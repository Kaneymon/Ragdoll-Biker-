-- Chase camera for bike and ragdoll: follows travel direction, widens with speed, can shake.
-- FOV overshoot (Config/ImpactFx Fov): sudden speed gains kick the FOV wider and impacts kick it
-- narrower, on a spring that overshoots and settles, harder and wobblier the faster you go
-- (Fov.Dramatic). It also sways while concussed (setWave) and zooms in a little during slow motion.
-- Hold right mouse button to look around (like the default Roblox camera); the view eases back
-- behind the rider shortly after letting go while moving.
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local UserGameSettings = UserSettings():GetService("UserGameSettings")

local State = require(script.Parent.Parent.State)
local BikeController = require(script.Parent.BikeController)
local RagdollController = require(script.Parent.RagdollController)
local Ragdoll = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Logic.Ragdoll)
local Ground = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Logic.Ground)
local ImpactFx = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.ImpactFx)

local CameraController = {}

local BASE = { distance = 18, height = 7, fov = 70 }
local PER_SPEED = { distance = 0.015, height = 0.006, fov = 0.04 } -- how much speed pulls the camera back
local MAX_FOV_BONUS = 24
local SHAKE_DECAY = 6
local CLEARANCE = 2
local MAX_PITCH = 0.6 -- keeps the camera from looking straight up or down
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
local wave = { weight = 0, time = 0 } -- concussion sway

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

-- Pull the camera in front of any hill or wall between it and the rider.
local function unblocked(focus, wanted)
	rayParams.FilterDescendantsInstances = Ground.instances()
	local hit = workspace:Raycast(focus, wanted - focus, rayParams)
	return if hit then hit.Position + hit.Normal * CLEARANCE else wanted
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

-- 0..1 strength of the concussion sway.
function CameraController.setWave(weight: number)
	wave.weight = weight
end

local function lerp(a, b, t)
	return a + (b - a) * t
end

-- FOV overshoot spring: kicked by sudden real speed changes, pulled back to 0. How dramatic it is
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
	if rate > F.AccelRate then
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
		camera.CameraType = Enum.CameraType.Custom
		lookYaw, lookPitch = 0, 0
		kick.offset, kick.velocity, kick.lastTarget, kick.drama = 0, 0, nil, 0
		realSpeed = 0
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable

	local velocity = target.AssemblyLinearVelocity
	local speed = velocity.Magnitude / State.timeScale -- slow motion keeps the camera where it was
	realSpeed = speed
	-- Follow the travel direction including slope, so the camera rides above ramps instead of inside them.
	if speed > 5 then
		direction = direction:Lerp(limitPitch(velocity.Unit), math.min(1, dt * 2)).Unit
	elseif State.phase == "Ready" then
		direction = limitPitch(target.CFrame.LookVector)
	end

	updateLook(dt, speed)
	local view = orbited(direction)

	local distance = BASE.distance + speed * PER_SPEED.distance
	local height = BASE.height + speed * PER_SPEED.height
	local focus = target.Position + Vector3.new(0, 2, 0)
	local goal = CFrame.lookAt(unblocked(focus, focus - view * distance + Vector3.new(0, height, 0)), focus)
	-- Position follows the rider exactly (no lag at high speed); only the direction is smoothed.
	local cf = goal
	if shake > 0.01 then
		cf *= CFrame.Angles((math.random() - 0.5) * shake * 0.05, (math.random() - 0.5) * shake * 0.05, 0)
		shake *= math.exp(-dt * SHAKE_DECAY)
	end
	local sway, swayFov = stepWave(dt)
	camera.CFrame = cf * sway
	local slow = (1 - State.timeScale) / (1 - ImpactFx.SlowMo.Scale) * ImpactFx.SlowMo.Fov
	local fov = BASE.fov + math.min(speed * PER_SPEED.fov, MAX_FOV_BONUS) + stepKick(dt, target, speed) + swayFov + slow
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
