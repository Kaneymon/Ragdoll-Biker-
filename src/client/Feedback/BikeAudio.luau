-- Bike riding loops (tuning in Config/BikeAudio Pedal and Coast): the pedalling loop while you pedal
-- on the ground, and the freewheel ticking whenever the bike moves without pedalling, in the air
-- too. Both sit on the bike (3D) and follow its speed. Jump, landing and trick one-shots are in
-- Feedback.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared.Services.Sfx)
local BikeAudio = require(Shared.Config.BikeAudio)
local State = require(script.Parent.Parent.State)
local BikeController = require(script.Parent.Parent.Controllers.BikeController)

local Audio = {}

local P, C = BikeAudio.Pedal, BikeAudio.Coast
local chassis = nil -- the bike the loops are on
local pedal, coast = nil, nil -- Sfx loop handles

local function clear()
	if pedal then
		pedal:destroy()
	end
	if coast then
		coast:destroy()
	end
	pedal, coast, chassis = nil, nil, nil
end

local function lerp(range, t)
	return range[1] + (range[2] - range[1]) * t
end

local function step()
	local current = BikeController.chassis()
	if current ~= chassis then
		clear()
		if not current then
			return
		end
		chassis = current
		pedal = Sfx.loop("Pedal", chassis)
		coast = Sfx.loop("Coast", chassis)
	end
	if not chassis then
		return
	end
	local airborne = State.phase == "Air"
	-- on the ground the bike's own speed; in the air how fast it's really flying
	local speed = if airborne then BikeController.speed() / State.timeScale else BikeController.groundSpeed()
	local pedalling = BikeController.pedalling()
	local moving = (State.phase == "Riding" or airborne) and speed >= C.MinSpeed

	-- 0 standing still, 1 at the bike's top pedalling speed and faster
	local top = State.stats and State.stats.cycleSpeed or BikeAudio.DefaultTopSpeed
	local share = math.clamp(speed / top, 0, 1)
	pedal:set(pedalling, P.MinPitch + (P.MaxPitch - P.MinPitch) * share)
	coast:set(moving and not pedalling, lerp(C.PlaybackSpeed, share), lerp(C.Volume, share), lerp(C.Pitch, share))
end

function Audio.start()
	RunService.RenderStepped:Connect(step)
	State.PhaseChanged:Connect(function(phase)
		if phase == "Ragdoll" or phase == "Loading" then
			clear()
		end
	end)
end

return Audio
