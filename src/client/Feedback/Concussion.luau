-- Concussion status (Config/ImpactFx Concussion): blown-out exposure, black and white, a wavy
-- swaying camera with a pulsing blur and a high ringing tone. Full strength for Hold seconds,
-- then it fades out over Fade seconds. The ringing has its own timing (Ring): loud at once, then
-- it fades out. Another concussion starts it all again.
-- Also the slow-motion look (a cool tint) while State.timeScale is below 1.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ImpactFx = require(Shared.Config.ImpactFx)
local Sfx = require(Shared.Services.Sfx)
local Vfx = require(Shared.Services.Vfx)
local State = require(script.Parent.Parent.State)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)

local Concussion = {}

local C = ImpactFx.Concussion
local SLOW = ImpactFx.SlowMo
local startedAt = nil
local baseExposure = Lighting.ExposureCompensation
local color, blur, ring = nil, nil, nil

local function ensureEffects()
	if color then
		return
	end
	color = Instance.new("ColorCorrectionEffect")
	color.Name = "ImpactFxColor"
	color.Parent = Lighting
	blur = Instance.new("BlurEffect")
	blur.Name = "ImpactFxBlur"
	blur.Size = 0
	blur.Parent = Lighting
end

-- 0..1: full for hold seconds, then a smooth fade over fade seconds.
local function envelope(now, hold, fade)
	if not startedAt then
		return 0
	end
	local t = now - startedAt
	if t <= hold then
		return 1
	end
	local f = (t - hold) / fade
	if f >= 1 then
		return 0
	end
	return 1 - f * f * (3 - 2 * f)
end

local function weight(now)
	return envelope(now, C.Hold, C.Fade)
end

local function stopRing()
	if ring then
		ring:destroy()
		ring = nil
	end
end

local function step()
	local now = os.clock()
	local w = weight(now)
	if ring and ring.sound then -- the ringing fades on its own timing, even with visual effects off
		local loud = envelope(now, C.Ring.Hold, C.Ring.Fade)
		ring:set(loud > 0, nil, C.Ring.Volume * loud)
	end
	if startedAt and w == 0 then
		startedAt = nil
		stopRing()
	end
	local visual = if Vfx.enabled then w else 0
	local slow = (1 - State.timeScale) / (1 - SLOW.Scale) -- 0..1 slow-motion look
	CameraController.setWave(visual)
	if visual == 0 and slow <= 0 and not color then
		return
	end
	ensureEffects()
	local pulse = 0.5 + 0.5 * math.sin(now * C.Wave.Speed * math.pi * 2 * 1.5)
	Lighting.ExposureCompensation = baseExposure + C.Exposure * visual
	color.Saturation = -visual + SLOW.Saturation * slow * (1 - visual)
	color.Contrast = C.Contrast * visual
	color.Brightness = C.Brightness * visual
	color.TintColor = Color3.new(1, 1, 1):Lerp(SLOW.Tint, slow)
	blur.Size = C.Blur * visual * (0.5 + 0.5 * pulse)
end

local function start()
	if not startedAt then
		baseExposure = Lighting.ExposureCompensation
	end
	startedAt = os.clock()
	stopRing()
	ring = Sfx.loop("Ringing")
	ring:set(true)
end

function Concussion.start()
	RunService.RenderStepped:Connect(step)
	State.Status:Connect(function(id)
		if id == "concussion" then
			start()
		end
	end)
	-- A fresh life clears it straight away.
	State.PhaseChanged:Connect(function(phase)
		if phase == "Loading" and startedAt then
			startedAt = os.clock() - C.Hold - C.Fade
		end
	end)
end

return Concussion
