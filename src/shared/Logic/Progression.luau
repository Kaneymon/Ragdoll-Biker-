-- Pure upgrade/economy maths shared by server (authoritative) and client (menus).
local Config = script.Parent.Parent.Config
local Bike = require(Config.Bike)
local BikeUpgrades = require(Config.BikeUpgrades)
local BikerItems = require(Config.BikerItems)
local Ramp = require(Config.Ramp)
local Boosters = require(Config.Boosters)
local Exploders = require(Config.Exploders)
local Economy = require(Config.Economy)
local Maps = require(Config.Maps)
local Store = require(Config.Store)
local Cosmetics = require(Config.Cosmetics)
local ServerBuffs = require(script.Parent.ServerBuffs)
local Lanes = require(script.Parent.Lanes)

local Progression = {}

-- Upgrade sets: profile[set][id] = level
local SETS = {
	bike = { list = BikeUpgrades, base = Bike.Base },
}
local GEAR = { boosters = Boosters, exploders = Exploders }

local function find(list, id)
	for _, def in list do
		if def.id == id then
			return def
		end
	end
	return nil
end
Progression.find = find

-- Stat upgrades (bike parts) ---------------------------------------------------
function Progression.upgradeSet(set)
	return SETS[set]
end

function Progression.upgrade(set, id)
	return SETS[set] and find(SETS[set].list, id)
end

function Progression.upgradeCost(def, level)
	if level >= def.maxLevel then
		return nil
	end
	return math.floor(def.baseCost * def.growth ^ level)
end

-- A part's stat at a level: its listed value (def.values, from level 0) or base + perLevel x level.
function Progression.statValue(set, def, level)
	level = math.clamp(level, 0, def.maxLevel)
	if def.values then
		return def.values[level + 1]
	end
	return SETS[set].base[def.stat] + def.perLevel * level
end

-- Biker items (Config/BikerItems): profile.items = { owned = { id -> level }, equipped = { id -> true } }
function Progression.items()
	return BikerItems.list
end

function Progression.item(id)
	return find(BikerItems.list, id)
end

-- level == nil means not owned yet (the price), nil once owned (items are bought once and level up
-- from bones broken, Progression.itemBonesLevel).
function Progression.itemCost(def, level)
	return if level == nil then def.price else nil
end

-- The level bones broken while wearing an item make it (1 to MaxLevel), and the bones the next level
-- needs (nil at the top).
function Progression.itemBonesLevel(bones: number?): (number, number?)
	local level = 1
	for _, need in BikerItems.LevelBones do
		if (bones or 0) < need or level >= BikerItems.MaxLevel then
			return level, if level < BikerItems.MaxLevel then need else nil
		end
		level += 1
	end
	return level, nil
end

-- Bones broken while wearing an item so far.
function Progression.itemBones(profile, id): number
	local bones = profile.items and profile.items.bones
	local n = type(bones) == "table" and bones[id]
	return if type(n) == "number" then n else 0
end

-- The item's stat at a level (0 = what you have without it).
-- With def.first set, level 1 starts there and each level after adds perLevel (Cardboard Wings).
local function itemGain(def, level)
	if def.first and level >= 1 then
		return def.first - BikerItems.Base[def.stat] + def.perLevel * (level - 1)
	end
	return def.perLevel * level
end

function Progression.itemStat(def, level)
	return BikerItems.Base[def.stat] + itemGain(def, level)
end

-- Level owned (nil = not bought) and whether it's being worn.
function Progression.itemState(profile, id)
	local items = profile.items
	local level = items and items.owned[id]
	return level, level ~= nil and items.equipped[id] == true
end

-- Worn items: { { def, level } } in menu order.
function Progression.wornItems(profile)
	local worn = {}
	for _, def in BikerItems.list do
		local level, wearing = Progression.itemState(profile, def.id)
		if wearing then
			table.insert(worn, { def = def, level = level })
		end
	end
	return worn
end

-- Rewards that grow with level: spec = { base, perLevel } (AFK corner, obby finish).
function Progression.levelReward(spec, profile)
	return spec.base + spec.perLevel * Progression.level(profile.totalEarned)
end

-- Paints & trails (Config/Cosmetics) ------------------------------------------
function Progression.cosmetics(kind)
	return Cosmetics[kind]
end

function Progression.cosmetic(kind, id)
	local list = Cosmetics[kind]
	return list and find(list, id)
end

-- The equipped paint / trail def of a profile (trail: nil when none).
function Progression.equippedCosmetic(profile, kind)
	return Progression.cosmetic(kind, profile[kind].equipped)
end

-- Robux items ------------------------------------------------------------------
local storeItems = {}
for _, tab in Store.tabs do
	for _, item in tab.items do
		storeItems[item.id] = item
	end
end
for _, item in Store.rewards or {} do -- reward-only power-ups (daily event prizes)
	storeItems[item.id] = item
end

function Progression.storeItem(id)
	return storeItems[id]
end

-- Seconds left on a power-up (0 = not running). now = os.time() on the server,
-- workspace:GetServerTimeNow() on the client.
function Progression.powerupLeft(profile, id, now)
	return math.max(0, (profile.powerups[id] or 0) - now)
end

-- Everything the player's switched-on passes and running power-ups do (see Config/Store), plus the
-- server buffs everyone in the server gets (Logic/ServerBuffs; buffs = id -> end time, nil = the
-- ones running now).
function Progression.effects(profile, now, buffs)
	local effects = { payoutMult = 1, gravityMult = 1, speedMult = 1, trickSpeedMult = 1, trickBonusMult = 1 }
	local function add(item)
		for key, value in item.effects do
			effects[key] = if type(value) == "number" then effects[key] * value else value
		end
	end
	for id, on in profile.passes do
		local item = storeItems[id]
		if on and item and item.effects then
			add(item)
		end
	end
	for id in profile.powerups do
		local item = storeItems[id]
		if item and item.effects and Progression.powerupLeft(profile, id, now) > 0 then
			add(item)
		end
	end
	for id in buffs or ServerBuffs.running(now) do
		local item = storeItems[id]
		if item and item.effects then
			for key, value in item.effects do
				effects[key] = if type(value) == "number" then ServerBuffs.combine(effects[key], value) else value
			end
		end
	end
	return effects
end

-- Gravity multiplier: the Gravity Controller slider (if on) times any gravity power-up.
function Progression.gravity(profile, effects)
	local range = Store.GravityRange
	local slider = if effects.gravityControl then math.clamp(profile.settings.gravity, range.min, range.max) else 1
	return slider * effects.gravityMult
end

-- Every upgradable stat (bike parts and worn biker items) for a profile, in one table, with the
-- Robux effects folded in (now: see powerupLeft).
function Progression.stats(profile, now)
	local stats = {}
	for set, info in SETS do
		for stat, value in info.base do
			stats[stat] = value
		end
		for _, def in info.list do
			if def.stat then -- (the Wheels have none: they only fix wobble, Logic/StarterHandling)
				stats[def.stat] = Progression.statValue(set, def, profile[set][def.id] or 0)
			end
		end
	end
	for stat, value in BikerItems.Base do
		stats[stat] = value
	end
	stats.glide = 0 -- Cardboard Wings level while worn (Config/BikerItems Glide)
	for _, worn in Progression.wornItems(profile) do
		stats[worn.def.stat] += itemGain(worn.def, worn.level)
		if worn.def.glide then
			stats.glide = math.max(stats.glide, worn.level)
		end
	end
	local effects = Progression.effects(profile, now)
	stats.trickSpeed *= effects.trickSpeedMult
	stats.trickBonusMult = effects.trickBonusMult -- each trick's bonus x this (Logic/TrickScore)
	stats.cycleSpeed *= effects.speedMult
	stats.speedMult = effects.speedMult
	stats.payoutMult = effects.payoutMult
	stats.endlessBones = effects.endlessBones == true
	stats.endlessBoost = effects.endlessBoost == true
	stats.gravityControl = effects.gravityControl == true
	stats.freeShopping = effects.freeShopping == true
	stats.gravity = Progression.gravity(profile, effects)
	return stats
end

-- Level caps ---------------------------------------------------------------
-- Brings every level in a loaded save down to its upgrade's maxLevel (caps were lowered to 5:
-- bike repairs, and whatever else Config caps): bike repairs, start height, ramp lane upgrades,
-- boosters and exploders. Changes the profile in place; returns true when anything changed.
function Progression.capLevels(profile): boolean
	local changed = false
	local function cap(holder, key, maxLevel)
		local level = holder[key]
		if type(level) == "number" and level > maxLevel then
			holder[key] = maxLevel
			changed = true
		end
	end
	for _, def in BikeUpgrades do
		cap(profile.bike, def.id, def.maxLevel)
	end
	cap(profile, "rampLevel", Ramp.maxLevel)
	for _, def in Lanes.upgrades() do
		cap(profile.lane, def.id, def.maxLevel)
	end
	for kind, gear in GEAR do
		for id in profile[kind].owned do
			cap(profile[kind].owned, id, gear.maxLevel)
		end
	end
	return changed
end

-- Ramp ---------------------------------------------------------------------
function Progression.rampCost(level)
	if level >= Ramp.maxLevel then
		return nil
	end
	return math.floor(Ramp.baseCost * Ramp.growth ^ level)
end

-- Boosters & exploders ("gear") -------------------------------------------
function Progression.gear(kind)
	return GEAR[kind]
end

function Progression.gearDef(kind, id)
	local gear = GEAR[kind]
	return gear and find(gear.list, id)
end

-- level == nil means not owned yet (price to buy), otherwise the next upgrade price.
function Progression.gearCost(kind, def, level)
	if level == nil then
		return def.price
	end
	local gear = GEAR[kind]
	if level >= gear.maxLevel then
		return nil
	end
	return math.floor(def.price * gear.upgradeCostScale * gear.upgradeGrowth ^ level)
end

function Progression.boosterStats(def, level)
	return {
		thrust = def.thrust * (1 + Boosters.thrustPerLevel * level),
		fuel = def.fuel * (1 + Boosters.fuelPerLevel * level),
	}
end

function Progression.exploderForce(def, level)
	return def.force * (1 + Exploders.forcePerLevel * level)
end

-- Bombs per run for an owned exploder (old saves without charges count as 1).
function Progression.charges(profile, id)
	if profile.exploders.owned[id] == nil then
		return 0
	end
	return profile.exploders.charges[id] or 1
end

-- Price of the next extra bomb: price x 1, 5, 25... or nil when full.
function Progression.chargeCost(def, charges)
	if charges >= Exploders.maxCharges then
		return nil
	end
	return math.floor(def.price * Exploders.chargeGrowth ^ charges)
end

local function equipped(profile, kind)
	local slot = profile[kind]
	local level = slot.owned[slot.equipped]
	if level == nil then
		return nil, nil
	end
	return Progression.gearDef(kind, slot.equipped), level
end

-- Returns stats (or nil) and the config def.
function Progression.equippedBooster(profile)
	local def, level = equipped(profile, "boosters")
	if not def then
		return nil, nil
	end
	return Progression.boosterStats(def, level), def
end

-- Returns blast force (or nil), the config def and bombs per run.
function Progression.equippedExploder(profile)
	local def, level = equipped(profile, "exploders")
	if not def then
		return nil, nil, 0
	end
	return Progression.exploderForce(def, level), def, Progression.charges(profile, def.id)
end

-- Levels & maps ------------------------------------------------------------
-- Returns level, money earned into this level, money needed for the next level.
function Progression.level(totalEarned)
	local level, need, left = 1, Economy.Level.base, totalEarned
	while left >= need do
		left -= need
		level += 1
		need *= Economy.Level.growth
	end
	return level, left, need
end

function Progression.map(id)
	return find(Maps.list, id)
end

-- What a map costs this player: its price, or for a map that costsEverything (Config/Maps: the
-- tutorial's second map) whatever money they have, even $0 (shown as FREE).
function Progression.mapPrice(def, profile): number
	if def.costsEverything then
		return math.max(0, profile.money)
	end
	return def.price
end

-- Testing mode: everything free (the server only lets allowed players turn it on).
function Progression.testMode(profile)
	return profile.settings.testMode == true
end

return Progression
