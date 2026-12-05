-- Sounds for the payout sheet's animations, from State.PayoutBeat: the replay's REC beep
-- (UI/ReplayWindow), a tick as bones drop onto the x-ray, typewriter clicks as the receipt types
-- out, and the money slam when the total lands, with a bass thump and a little camera shake
-- (UI/PayoutAnim). Config/PayoutFx Sounds says what each beat plays and how often at most.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared.Services.Sfx)
local PayoutFx = require(Shared.Config.PayoutFx)
local State = require(script.Parent.Parent.State)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)

local PayoutSounds = {}

local last = {} -- beat -> when it last played

local function onBeat(beat)
	local def = PayoutFx.Sounds[beat]
	if not def then
		return
	end
	local now = os.clock()
	if def.gap and last[beat] and now - last[beat] < def.gap then
		return -- a fast run of bones or letters ticks, it doesn't buzz
	end
	last[beat] = now
	Sfx.play(def.sound)
	if def.bass then
		Sfx.play("BassImpact", nil, { volume = def.bass })
	end
	if def.shake then
		CameraController.shake(def.shake)
	end
end

function PayoutSounds.start()
	State.PayoutBeat:Connect(onBeat)
end

return PayoutSounds
