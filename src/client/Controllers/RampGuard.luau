-- Keeps riders from climbing their own ramp: start height is something you buy (Config/Ramp), so
-- riding back up more than Ramp.guardDistance studs past your start (measured along the slope) puts
-- you straight back at your start, stopped, with a hint to buy a higher start. Only on the Ramp and
-- at the daily event, only on the bike, and only before the kicker. The server has a looser check
-- of its own (Services/BikeService) for clients that skip this one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bike = require(Shared.Config.Bike)
local Ramp = require(Shared.Config.Ramp)
local Location = require(Shared.Logic.Location)
local MapGeometry = require(Shared.Logic.MapGeometry)
local State = require(script.Parent.Parent.State)
local BikeController = require(script.Parent.BikeController)
local OwnRamp = require(script.Parent.OwnRamp)

local RampGuard = {}

local CHECK_EVERY = 0.1 -- seconds between checks
local GUARDED = { [Location.RAMP] = true, [Location.EVENT] = true }

local lane, def, rampLevel = nil, nil, nil -- the current ride (OwnRamp.current), nil off the ramps
local stale = true
local since = 0

local function check()
	if stale then
		stale = false
		lane, def, rampLevel = nil, nil, nil
		if GUARDED[State.location()] then
			lane, def, rampLevel = OwnRamp.current()
		end
	end
	local chassis = lane and State.phase == "Riding" and BikeController.chassis()
	if not chassis then
		return
	end
	local position = chassis.Position
	if position.Z > lane.kickStart.Z then
		return
	end
	if MapGeometry.upTheRamp(lane, position) > MapGeometry.startDistance(def, rampLevel) + Ramp.guardDistance then
		State.resetRun()
		BikeController.resetTo(MapGeometry.spawnCFrame(def, rampLevel, Bike.Hover, lane))
		State.Notify:Fire("NOTE_RAMP_GUARD")
	end
end

function RampGuard.start()
	local function markStale()
		stale = true
	end
	State.ProfileChanged:Connect(markStale)
	game:GetService("Players").LocalPlayer:GetAttributeChangedSignal(Location.ATTRIBUTE):Connect(markStale)
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= CHECK_EVERY then
			since = 0
			check()
		end
	end)
end

return RampGuard
