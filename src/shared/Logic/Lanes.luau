-- Ramp lane maths (Config/Lanes): where each player's lane sits across the top of a map, how wide
-- and steep it is, and which kickers it ends in. Shared so the server (LaneService builds the lanes,
-- BikeService spawns riders on them, ShopService sells the upgrades) and the client (Upgrades
-- window) agree. Pure apart from reading Players.MaxPlayers (the number of slots).
-- `upgrades` everywhere = a profile's `lane` table ({ steepness, wideness, launchers = {id -> true} }),
-- or nil for a lane with no upgrades.
local Players = game:GetService("Players")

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

-- Layout ---------------------------------------------------------------------
-- One slot per player the server can hold.
function Lanes.slots(): number
	return math.max(1, Players.MaxPlayers)
end

-- Width of one slot (the lane plus clearance either side) across the top of a map.
function Lanes.slotWidth(slots: number): number
	return math.min(LaneConfig.pitch, LaneConfig.bankWidth / slots)
end

-- Half the width of all the slots side by side (slots nil = the most it can be on any server:
-- what baked map dressing keeps clear).
function Lanes.bankHalf(slots: number?): number
	if not slots then
		return LaneConfig.bankWidth / 2
	end
	return slots * Lanes.slotWidth(slots) / 2
end

-- Studs across from the map's centre line to a slot's centre. Slots are numbered from the middle
-- out: 1 = the middle, then one to the right, one to the left, and so on.
function Lanes.offset(slot: number, slots: number): number
	local r = math.clamp(slot, 1, slots) - 1
	local units
	if slots % 2 == 1 then
		units = if r == 0 then 0 elseif r % 2 == 1 then (r + 1) / 2 else -r / 2
	else
		units = (r // 2 + 0.5) * (if r % 2 == 0 then 1 else -1)
	end
	return units * Lanes.slotWidth(slots)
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

-- Studs across the lane's riding surface: a share of its slot (the Wideness upgrade).
function Lanes.width(slots: number, upgrades): number
	local slot = Lanes.slotWidth(slots)
	local room = slot - math.min(LaneConfig.spacing, math.max(LaneConfig.minSpacing, slot * 0.25))
	local def = Lanes.upgrade("wideness")
	local share = math.min(1, def.base + def.perLevel * Lanes.level(upgrades, "wideness"))
	return math.max(math.min(LaneConfig.minWidth, room), room * share)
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
