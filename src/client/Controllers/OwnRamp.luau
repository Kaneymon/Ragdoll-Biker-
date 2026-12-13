-- The player's own mega ramp lane (Config/Lanes): built here on their client only, on the map they
-- ride (their selected map on the Ramp and in the Lobby, the arena at the daily event), always on
-- the map's centre line. Nobody else sees it: other riders float down their own invisible lanes as
-- ghosts (Controllers/GhostRiders) until they pass their kicker. Rebuilt when they move or their
-- lane upgrades change (Steepness, Wideness, launchers: Logic/Lanes). It lives in workspace.World,
-- so the bike's, camera's and ragdoll's ground rays (Logic/Ground) see it. The server never has it:
-- it keeps the rider's parts owned by this client (Services/BikeService) so nothing it can't see
-- is ever simulated there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Location = require(Shared.Logic.Location)
local EventRules = require(Shared.Logic.EventRules)
local Lanes = require(Shared.Logic.Lanes)
local MapGeometry = require(Shared.Logic.MapGeometry)
local LaneBuilder = require(Shared.World.LaneBuilder)
local RampKit = require(Shared.World.RampKit)
local State = require(script.Parent.Parent.State)

local OwnRamp = {}

local MODEL_NAME = "OwnLane"
local ASSET_TIMEOUT = 20

local player = Players.LocalPlayer
local model = nil -- the built lane (or nil)
local builtKey = nil -- what it was built from (rideKey)
local assetsReady = false

-- Which ramp this player rides where they are now: def, upgrades, rampLevel (Logic/EventRules.ride),
-- or nil where there is no lane (the tutorial hill has its own ground).
local function ride()
	local location = State.location()
	if not State.profile or location == Location.TUTORIAL then
		return nil
	end
	return EventRules.ride(State.profile, location)
end

local function rideKey(def, upgrades)
	return string.format("%s@%s|%s", def.id, tostring(def.origin), Lanes.signature(upgrades))
end

local function clear()
	if model then
		model:Destroy()
	end
	model, builtKey = nil, nil
end

-- Builds (or rebuilds) the lane for where the player is now, if it is missing or out of date.
-- Yields only the first time, while the server's barrier mesh arrives (World/RampKit).
function OwnRamp.ensure()
	local def, upgrades = ride()
	if not def then
		clear()
		return
	end
	local key = rideKey(def, upgrades)
	if key == builtKey and model and model.Parent then
		return
	end
	if not assetsReady then
		assetsReady = RampKit.waitForAssets(ASSET_TIMEOUT)
		if not assetsReady then
			warn("[OwnRamp] ramp assets never arrived: building the lane without barriers")
			assetsReady = true
		end
		def, upgrades = ride() -- the wait can outlive a move
		if not def then
			clear()
			return
		end
		key = rideKey(def, upgrades)
	end
	local g = MapGeometry.get(def)
	local built = LaneBuilder.build(def, g, MapGeometry.lane(g, upgrades))
	built.Name = MODEL_NAME
	clear()
	built.Parent = workspace:WaitForChild("World")
	model, builtKey = built, key
end

-- This player's lane where they are now (Logic/MapGeometry.lane) with its map and start height:
-- lane, def, rampLevel. nil off the ramps.
function OwnRamp.current()
	local def, upgrades, rampLevel = ride()
	if not def then
		return nil
	end
	return MapGeometry.lane(MapGeometry.get(def), upgrades), def, rampLevel
end

function OwnRamp.start()
	local pending = false
	local function refresh()
		if pending then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			OwnRamp.ensure()
		end)
	end
	player:GetAttributeChangedSignal(Location.ATTRIBUTE):Connect(refresh)
	State.ProfileChanged:Connect(refresh)
	refresh()
end

return OwnRamp
