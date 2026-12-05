-- Speed feel past the speed knee (Config/ImpactFx SpeedFeel, Logic/SpeedCurve): the bike and body
-- really move slower than the HUD reads up there, so the feel follows the HUD's (virtual) speed
-- instead. It grows from nothing at the knee to full at SpeedFeel.FullAt: a camera rumble, a
-- darkening vignette (Feedback/Vignette) and a deep rushing rumble loop (Config/Sounds SpeedRumble).
-- The FOV (CameraController) and denser speed lines (Feedback/SpeedLines) follow the same feel.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ImpactFx = require(Shared.Config.ImpactFx)
local SpeedCurve = require(Shared.Logic.SpeedCurve)
local Sfx = require(Shared.Services.Sfx)
local Vfx = require(Shared.Services.Vfx)
local State = require(script.Parent.Parent.State)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local Vignette = require(script.Parent.Vignette)

local SpeedFeel = {}

local F = ImpactFx.SpeedFeel
local R = F.Rumble
local loop = nil
local volume = 0

-- 0..1 speed feel right now (0 outside a run).
function SpeedFeel.amount(): number
	if not (State.isRiding() or State.phase == "Ragdoll") then
		return 0
	end
	return SpeedCurve.feel(CameraController.virtualSpeed())
end

local function step(dt)
	local feel = SpeedFeel.amount()
	Vignette.set(if Vfx.enabled then feel * F.Vignette.Opacity else 0)
	if Vfx.enabled and feel > 0 then
		CameraController.shake(feel * F.Shake)
	end
	local goal = if Sfx.enabled then feel * R.Volume else 0
	volume += (goal - volume) * math.min(1, dt * R.Response)
	if not loop then
		return
	end
	if volume < 0.005 then
		loop:set(false)
		return
	end
	-- slow motion lowers it with time, like the wind
	loop:set(true, (R.Pitch[1] + (R.Pitch[2] - R.Pitch[1]) * feel) * State.timeScale ^ 0.5, volume)
end

function SpeedFeel.start()
	Vignette.start()
	loop = Sfx.loop("SpeedRumble")
	RunService.RenderStepped:Connect(step)
end

return SpeedFeel
