-- Bike riding loops (tuning in Config/BikeAudio): the pedalling loop while you pedal, and the
-- freewheel ticking while you roll along without pedalling. Both sit on the bike (3D) and follow
-- its speed. Jump and landing one-shots are in Feedback.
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
local coasting = false

local function clear()
	if pedal then
		pedal:destroy()
	end
	if coast then
		coast:destroy()
	end
	pedal, coast, chassis, coasting = nil, nil, nil, false
end

local function lerp(a, b, t)
	return a + (b - a) * math.clamp(t, 0, 1)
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
	end
	if not chassis then
		return
	end
	local speed = BikeController.groundSpeed()
	local onGround = State.phase == "Riding"
	local pedalling = BikeController.pedalling()

	local cycle = State.stats and State.stats.cycleSpeed or C.RefSpeed
	pedal:set(pedalling, lerp(P.MinPitch, P.MaxPitch, speed / cycle))

	local rolling = onGround and not pedalling and speed >= C.MinSpeed
	if rolling and not coasting then
		-- a fresh pick of the ticking options each time you start coasting
		if coast then
			coast:destroy()
		end
		coast = Sfx.loop("Coast", chassis)
	end
	coasting = rolling
	if coast then
		local pitch = math.clamp(speed / C.RefSpeed, C.MinPitch, C.MaxPitch)
		coast:set(rolling, pitch, math.clamp(speed / C.FullVolumeSpeed, 0.3, 1))
	end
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
