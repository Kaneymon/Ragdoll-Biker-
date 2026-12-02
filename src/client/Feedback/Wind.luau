-- Rushing wind loop: volume and pitch follow how fast you're really going (Config/ImpactFx Wind),
-- so it's silent standing still and roars at top speed. Slow motion lowers the pitch with time.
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

function Wind.start()
	loop = Sfx.loop("Wind")
	RunService.RenderStepped:Connect(step)
end

return Wind
