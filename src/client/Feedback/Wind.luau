-- Rushing wind loop: volume and pitch follow how fast you're really going (Config/ImpactFx Wind),
-- so it's silent standing still and roars at top speed. Slow motion lowers the pitch with time.
-- Also removes Roblox's default character sounds (RbxCharacterSounds): its footstep and falling-wind
-- loops follow the humanoid state, not real speed, so they played while sitting still on the bike.
-- An empty StarterPlayerScripts.RbxCharacterSounds (src/overrides) already replaces the default
-- script for every character; this is the backup if that override is ever missing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ImpactFx = require(Shared.Config.ImpactFx)
local Sfx = require(Shared.Services.Sfx)
local State = require(script.Parent.Parent.State)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)

local Wind = {}

local W = ImpactFx.Wind
local loop = nil
local volume = 0

local function moving()
	return State.isRiding() or State.phase == "Ragdoll"
end

local function step(dt)
	local share = 0
	if Sfx.enabled and moving() then
		share = math.clamp((CameraController.speed() - W.MinSpeed) / (W.FullSpeed - W.MinSpeed), 0, 1)
	end
	volume += (share * W.MaxVolume - volume) * math.min(1, dt * W.Response)
	local sound = loop and loop.sound
	if not sound then
		return
	end
	if volume < 0.005 then
		loop:set(false)
		return
	end
	loop:set(true, (W.Pitch[1] + (W.Pitch[2] - W.Pitch[1]) * share) * State.timeScale ^ 0.5)
	sound.Volume = volume
end

-- The sounds RbxCharacterSounds puts on the root part.
local DEFAULT_SOUNDS = { "Climbing", "Died", "FreeFalling", "GettingUp", "Jumping", "Landing", "Running", "Splash", "Swimming" }

local function removeDefaultSounds(character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	task.wait() -- the default script adds them a moment after the character spawns
	for _, name in DEFAULT_SOUNDS do
		local sound = root:FindFirstChild(name)
		if sound and sound:IsA("Sound") then
			sound:Destroy()
		end
	end
end

function Wind.start()
	local player = Players.LocalPlayer
	task.spawn(function()
		local defaults = player:WaitForChild("PlayerScripts"):WaitForChild("RbxCharacterSounds", 10)
		if defaults then
			defaults:Destroy()
		end
		if player.Character then
			removeDefaultSounds(player.Character)
		end
	end)
	player.CharacterAdded:Connect(removeDefaultSounds)
	loop = Sfx.loop("Wind")
	RunService.RenderStepped:Connect(step)
end

return Wind
