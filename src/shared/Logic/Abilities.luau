-- Ability slot rules (Config/Abilities), shared so the server checks exactly what the menus show.
-- profile.abilities = { owned = { id -> true }, bike = { id, id, id }, ragdoll = { id, id, id } },
-- "" = an empty slot.
local Config = script.Parent.Parent.Config
local AbilitiesConfig = require(Config.Abilities)
local Progression = require(script.Parent.Progression)

local Abilities = {
	Slots = AbilitiesConfig.Slots,
	SETS = { "bike", "ragdoll" },
}

local byId = {}
local bySet = { bike = {}, ragdoll = {} }
for _, def in AbilitiesConfig.list do
	byId[def.id] = def
	table.insert(bySet[def.set], def)
end

function Abilities.def(id)
	return if type(id) == "string" then byId[id] else nil
end

-- The abilities of a set, in menu order.
function Abilities.list(set)
	return bySet[set] or {}
end

-- The player's level unlocks it (no price).
function Abilities.levelReached(profile, def)
	return Progression.level(profile.totalEarned) >= def.level
end

-- Owned: the free starters always, the rest from their level on (or in test mode). Ones bought
-- before tricks unlocked by level stay owned (profile.abilities.owned).
function Abilities.owns(profile, id)
	local def = Abilities.def(id)
	if not def then
		return false
	end
	if def.free then
		return true
	end
	if type(profile) ~= "table" then
		return false
	end
	local testMode = type(profile.settings) == "table" and Progression.testMode(profile)
	if (type(profile.totalEarned) == "number" and Abilities.levelReached(profile, def)) or testMode then
		return true
	end
	local saved = profile.abilities
	return type(saved) == "table" and type(saved.owned) == "table" and saved.owned[id] == true
end

-- The slots of a set as saved, cleaned up: unknown, unowned, other-set and repeated abilities are
-- empty. Without a profile yet, the defaults.
function Abilities.slots(profile, set)
	local saved = profile and profile.abilities and profile.abilities[set]
	local source = if type(saved) == "table" then saved else AbilitiesConfig.Defaults[set] or {}
	local slots, seen = {}, {}
	for i = 1, Abilities.Slots do
		local id = source[i]
		local def = Abilities.def(id)
		if def and def.set == set and (profile == nil or Abilities.owns(profile, id)) and not seen[id] then
			slots[i] = id
			seen[id] = true
		else
			slots[i] = ""
		end
	end
	return slots
end

local function validSlot(slot)
	return type(slot) == "number" and slot % 1 == 0 and slot >= 1 and slot <= Abilities.Slots
end

-- `slots` with `id` put in `slot` (taken out of any other slot first); id "" empties the slot.
-- nil when it can't go there: unknown set or slot, not owned, or an ability of the other set.
function Abilities.place(profile, set, slots, slot, id)
	if not bySet[set] or not validSlot(slot) or type(id) ~= "string" then
		return nil
	end
	if id ~= "" then
		local def = Abilities.def(id)
		if not def or def.set ~= set or not Abilities.owns(profile, id) then
			return nil
		end
	end
	local result = table.clone(slots)
	if id ~= "" then
		for i, other in result do
			if other == id then
				result[i] = ""
			end
		end
	end
	result[slot] = id
	return result
end

-- What a swap key puts in a slot next: the next owned ability of the set that isn't in another
-- slot, then empty, then round again.
function Abilities.cycle(profile, set, slots, slot)
	local current = slots[slot] or ""
	local options = {}
	for _, def in Abilities.list(set) do
		if Abilities.owns(profile, def.id) and (def.id == current or not table.find(slots, def.id)) then
			table.insert(options, def.id)
		end
	end
	table.insert(options, "")
	local at = table.find(options, current) or #options
	return options[at % #options + 1]
end

-- A newly unlocked ability goes in the first empty slot of its set, if there is one (in place).
function Abilities.autoEquip(profile, def)
	local slots = Abilities.slots(profile, def.set)
	local free = table.find(slots, "")
	if free and not table.find(slots, def.id) then
		slots[free] = def.id
		profile.abilities[def.set] = slots
	end
end

return Abilities
