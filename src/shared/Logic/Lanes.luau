-- Ramp lane maths (Config/Lanes): how wide and steep a player's lane is and which kickers it ends
-- in. Every lane sits on its map's centre line. Shared so the server (BikeService spawns riders on
-- them, ShopService sells the upgrades) and the client (Controllers/OwnRamp builds your own lane,
-- the Upgrades window) agree. Pure.
-- `upgrades` everywhere = a profile's `lane` table ({ steepness, wideness, launchers = {id -> true} }),
-- or nil for a lane with no upgrades.
local Config = script.Parent.Parent.Config
local LaneConfig = require(Config.Lanes)
local MegaRamp = require(Config.MegaRamp)

local Lanes = {}

local NO_UPGRADES = { steepness = 0, wideness = 0, launchers = {} }

local function find(list, id)
	for _, def in list do
		if def.id == id then
			return def
		end
	end
	return nil
end

-- Levelled upgrade defs (steepness, wideness), in menu order. Priced with Progression.upgradeCost.
function Lanes.upgrades()
	return LaneConfig.upgrades
end

function Lanes.upgrade(id)
	return find(LaneConfig.upgrades, id)
end

function Lanes.launchers()
	return LaneConfig.launchers
end

function Lanes.launcher(id)
	return find(LaneConfig.launchers, id)
end

-- An upgrade's level, kept inside its range.
function Lanes.level(upgrades, id): number
	local def = Lanes.upgrade(id)
	return math.clamp(math.floor(((upgrades or NO_UPGRADES)[id] or 0)), 0, def.maxLevel)
end

function Lanes.owns(upgrades, launcherId): boolean
	local owned = (upgrades or NO_UPGRADES).launchers
	return owned ~= nil and owned[launcherId] == true
end

-- Half the width baked map dressing keeps clear round the centre line (Config/Lanes bankWidth).
function Lanes.bankHalf(): number
	return LaneConfig.bankWidth / 2
end

-- Lane shape -------------------------------------------------------------------
-- Degrees: the standard angle plus the Steepness upgrade.
function Lanes.angle(upgrades): number
	return MegaRamp.standard.ramp.angle + Lanes.upgrade("steepness").perLevel * Lanes.level(upgrades, "steepness")
end

-- The steepest a lane can be (the force field and hills are built to clear it).
function Lanes.maxAngle(): number
	local def = Lanes.upgrade("steepness")
	return MegaRamp.standard.ramp.angle + def.perLevel * def.maxLevel
end

-- Studs across the lane's riding surface (the Wideness upgrade).
function Lanes.width(upgrades): number
	local def = Lanes.upgrade("wideness")
	return LaneConfig.fullWidth * math.min(1, def.base + def.perLevel * Lanes.level(upgrades, "wideness"))
end

-- The kickers at the bottom of a lane `width` wide: the launchers its owner has (side by side), or
-- the standard kicker. Each = { id, x (studs across from the lane's centre), width, radius,
-- endAngle, segments }.
function Lanes.kickers(upgrades, width: number)
	local owned = {}
	for _, def in LaneConfig.launchers do
		if Lanes.owns(upgrades, def.id) then
			table.insert(owned, def)
		end
	end
	if #owned == 0 then
		local k = MegaRamp.standard.kicker
		return { { id = "standard", x = 0, width = width, radius = k.radius, endAngle = k.endAngle, segments = k.segments } }
	end
	local each = (width - LaneConfig.split * (#owned - 1)) / #owned
	local list = {}
	for i, def in owned do
		local x = -width / 2 + each / 2 + (i - 1) * (each + LaneConfig.split)
		table.insert(list, { id = def.id, x = x, width = each, radius = def.radius, endAngle = def.endAngle, segments = def.segments })
	end
	return list
end

-- How far past the kicker start the furthest kicker of any kind ends (studs along +Z).
function Lanes.furthestLip(): number
	local function reach(k)
		return k.radius * math.sin(math.rad(k.endAngle))
	end
	local best = reach(MegaRamp.standard.kicker)
	for _, def in LaneConfig.launchers do
		best = math.max(best, reach(def))
	end
	return best
end

-- A short string that changes whenever the lane's shape would: rebuild the lane when it does.
function Lanes.signature(upgrades): string
	local owned = {}
	for _, def in LaneConfig.launchers do
		if Lanes.owns(upgrades, def.id) then
			table.insert(owned, def.id)
		end
	end
	return string.format("%d/%d/%s", Lanes.level(upgrades, "steepness"), Lanes.level(upgrades, "wideness"), table.concat(owned, "+"))
end

return Lanes
