-- Bike riding loops (tuning in Config/BikeAudio Loops): the pedalling loop while you pedal, and the
-- freewheel ticking while you roll along without pedalling. Both sit on the bike (3D), and their
-- volume, pitch and playback speed rise with speed. Jump, landing and trick one-shots are in Feedback.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared.Services.Sfx)
local BikeAudio = require(Shared.Config.BikeAudio)
local State = require(script.Parent.Parent.State)
local BikeController = require(script.Parent.Parent.Controllers.BikeController)

local Audio = {}

local L = BikeAudio.Loops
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
	local speed = BikeController.groundSpeed()
	local pedalling = BikeController.pedalling()
	local rolling = State.phase == "Riding" and not pedalling and speed >= L.MinCoastSpeed

	-- 0 standing still, 1 at the bike's top pedalling speed and faster
	local top = State.stats and State.stats.cycleSpeed or L.DefaultTopSpeed
	local share = math.clamp(speed / top, 0, 1)
	local playback, volume, pitch = lerp(L.PlaybackSpeed, share), lerp(L.Volume, share), lerp(L.Pitch, share)
	pedal:set(pedalling, playback, volume, pitch)
	coast:set(rolling, playback, volume, pitch)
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
