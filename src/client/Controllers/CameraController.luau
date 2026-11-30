-- Chase camera for bike and ragdoll: follows travel direction, widens with speed, can shake.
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

local CameraController = {}

local BASE = { distance = 18, height = 7, fov = 70 }
local PER_SPEED = { distance = 0.015, height = 0.006, fov = 0.02 } -- how much speed pulls the camera back
local MAX_FOV_BONUS = 12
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

local function step(dt)
	local camera = workspace.CurrentCamera
	local target = subject()
	if not target or State.phase == "Loading" then
		camera.CameraType = Enum.CameraType.Custom
		lookYaw, lookPitch = 0, 0
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable

	local velocity = target.AssemblyLinearVelocity
	local speed = velocity.Magnitude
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
	camera.CFrame = cf
	camera.FieldOfView = BASE.fov + math.min(speed * PER_SPEED.fov, MAX_FOV_BONUS)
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
