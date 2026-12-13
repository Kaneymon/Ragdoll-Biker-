-- The stat line on a Ramp or Bike upgrade row (UI/UpgradeRow): what the upgrade gives now and at the
-- next level ("x1.2 flip speed  >  x1.4 flip speed"), or now and (MAX) at the top level. Each
-- upgrade's stat text is its statKey (Config/BikeUpgrades, Config/Lanes, Config/Ramp).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ramp = require(Shared.Config.Ramp)
local MegaRamp = require(Shared.Config.MegaRamp)
local Progression = require(Shared.Logic.Progression)
local StarterHandling = require(Shared.Logic.StarterHandling)
local Lanes = require(Shared.Logic.Lanes)
local MapGeometry = require(Shared.Logic.MapGeometry)
local Localize = require(Shared.Services.Localize)

local UpgradeStats = {}

-- { key, args } for UI/UpgradeRow: valueAt(level) = the stat's text at a level.
local function line(level, maxLevel, valueAt)
	if level >= maxLevel then
		return { "ITEM_STAT_MAX", { valueAt(level) } }
	end
	return { "UPG_STAT", { valueAt(level), valueAt(level + 1) } }
end

local function percent(share)
	return tostring(math.floor(share * 100 + 0.5))
end

-- Up to 2 decimals, no trailing zeros: 1 -> "1", 1.20 -> "1.2", 35.6 -> "35.6".
local function short(value)
	return (string.format("%.2f", value):gsub("%.?0+$", ""))
end

-- A bike repair (Config/BikeUpgrades). levels = profile.bike.
function UpgradeStats.bike(def, levels)
	local level = levels[def.id] or 0
	return line(level, def.maxLevel, function(at)
		if def.id == "wheels" then -- no stat: the starter bike's wobble left (Config/StarterHandling)
			local after = table.clone(levels)
			after.wheels = at
			return Localize.get(def.statKey, percent(StarterHandling.severity(after).Wobble))
		end
		local value = Progression.statValue("bike", def, at)
		if value == math.huge then
			return Localize.get(def.statMaxKey or def.statKey, "")
		end
		return Localize.get(def.statKey, short(value / Progression.statValue("bike", def, 0)))
	end)
end

-- Mega ramp start height (Config/Ramp): how far up the ramp you start.
function UpgradeStats.start(level)
	return line(level, Ramp.maxLevel, function(at)
		return Localize.get(Ramp.statKey, percent(MapGeometry.startDistance(nil, at) / MegaRamp.standard.ramp.length))
	end)
end

-- A levelled lane upgrade (Config/Lanes): the lane's angle or width. upgrades = profile.lane.
function UpgradeStats.lane(def, upgrades)
	local level = Lanes.level(upgrades, def.id)
	return line(level, def.maxLevel, function(at)
		local after = table.clone(upgrades or {})
		after[def.id] = at
		local value = if def.id == "steepness" then Lanes.angle(after) else Lanes.width(after)
		return Localize.get(def.statKey, short(value))
	end)
end

-- A launcher (Config/Lanes): bought once, so just its angle off the lip.
function UpgradeStats.launcher(def)
	return { def.statKey, { short(def.endAngle) } }
end

return UpgradeStats
