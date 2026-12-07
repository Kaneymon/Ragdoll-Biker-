-- In-game money purchases: bike parts, ramp, boosters, exploders, maps, abilities. Also
-- equip/select/settings and the ability slots.
-- Every price comes from Logic/Progression so the menus and the server always agree.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Progression = require(Shared.Logic.Progression)
local GearGate = require(Shared.Logic.GearGate)
local StarterHandling = require(Shared.Logic.StarterHandling)
local Template = require(Shared.Config.ProfileTemplate)
local Economy = require(Shared.Config.Economy)
local Injuries = require(Shared.Config.Injuries)
local Store = require(Shared.Config.Store)
local Lanes = require(Shared.Logic.Lanes)
local Abilities = require(Shared.Logic.Abilities)
local Net = require(Shared.Net)
local DataService = require(script.Parent.DataService)

local Signal = require(Shared.Util.Signal)

-- Fired when something that changes the bike/spawn was bought or picked (ramp, gear, map).
local ShopService = { LoadoutChanged = Signal.new() }
ShopService.ItemsChanged = Signal.new() -- (player) a biker item was bought or put on / taken off (workstream 6)
local LOADOUT_KINDS = { ramp = true, boosters = true, exploders = true, charge = true, paints = true, trails = true, lane = true, launcher = true }
local ALWAYS_EQUIPPED = { paints = true } -- slots that can't be emptied (a bike always has paint)
local TEST_MODE_ATTRIBUTE = "CanTestMode"

local spending = {} -- player -> { base = cash when spending started, spent = total spent since }
local buyer = nil -- the player whose purchase is being handled (set by onPurchase)

local function canTest(player)
	local rules = Economy.TestMode
	return (rules.inStudio and RunService:IsStudio())
		or (rules.owner and game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId)
		or table.find(rules.userIds, player.UserId) ~= nil
end

-- Test mode: everything free and unlocked, for players allowed to test (Economy.TestMode).
local function testing(player, profile)
	return Progression.testMode(profile) and canTest(player)
end

-- No money price: test mode, or the Endless Money pass.
local function isFree(profile)
	return buyer ~= nil and (testing(buyer, profile) or Progression.stats(profile, os.time()).freeShopping)
end

local function trackSpend(profile, cost)
	local record = spending[buyer] or { base = profile.money, spent = 0 }
	record.spent += cost
	spending[buyer] = record
end

-- Takes the money and applies the change, or returns an error text key.
local function charge(profile, cost, apply)
	if not cost then
		return "NOTE_MAX"
	end
	if isFree(profile) then
		cost = 0
	end
	if profile.money < cost then
		return "NOTE_NO_MONEY"
	end
	if cost > 0 then
		trackSpend(profile, cost)
	end
	profile.money -= cost
	apply()
	return nil
end

local function buyGear(kind)
	return function(profile, id)
		local def = Progression.gearDef(kind, id)
		if not def then
			return "NOTE_ERROR"
		end
		local slot = profile[kind]
		local level = slot.owned[id]
		-- hidden gear (Logic/GearGate) can't be bought before its unlock level
		if GearGate.hidden(profile, kind, def, testing(buyer, profile)) then
			return "NOTE_NEED_LEVEL"
		end
		return charge(profile, Progression.gearCost(kind, def, level), function()
			slot.owned[id] = if level == nil then 0 else level + 1
			if level == nil then
				slot.equipped = id
				if slot.charges then
					slot.charges[id] = 1 -- a new exploder comes with one bomb
				end
			end
		end)
	end
end

-- Bike parts ("bike") level up one step at a time.
local function buyUpgrade(set)
	return function(profile, id)
		local def = Progression.upgrade(set, id)
		if not def then
			return "NOTE_ERROR"
		end
		local level = profile[set][id] or 0
		return charge(profile, Progression.upgradeCost(def, level), function()
			profile[set][id] = level + 1
		end)
	end
end

-- Paint jobs and trails: bought once, worn straight away.
local function buyCosmetic(kind)
	return function(profile, id)
		local def = Progression.cosmetic(kind, id)
		local slot = profile[kind]
		if not def or slot.owned[id] then
			return "NOTE_ERROR"
		end
		return charge(profile, def.price, function()
			slot.owned[id] = true
			slot.equipped = id
		end)
	end
end

-- Biker items (workstream 6): bought once at level 1 and worn straight away, then upgraded.
local function buyItem(profile, id)
	local def = Progression.item(id)
	if not def then
		return "NOTE_ERROR"
	end
	local items = profile.items
	local level = items.owned[id]
	return charge(profile, Progression.itemCost(def, level), function()
		items.owned[id] = if level == nil then 1 else level + 1
		if level == nil then
			items.equipped[id] = true
		end
	end)
end

-- Biker items can all be worn at once, so Equip puts this one on or takes it off.
local function wearItem(player, profile, id)
	if profile.items.owned[id] == nil then
		return false
	end
	local equipped = profile.items.equipped
	equipped[id] = if equipped[id] then nil else true
	DataService.push(player)
	ShopService.ItemsChanged:Fire(player)
	return true
end

-- Extra bombs for an owned exploder (1x, 5x, 25x the price).
local function buyCharge(profile, id)
	local def = Progression.gearDef("exploders", id)
	if not def or profile.exploders.owned[id] == nil then
		return "NOTE_ERROR"
	end
	local charges = Progression.charges(profile, id)
	return charge(profile, Progression.chargeCost(def, charges), function()
		profile.exploders.charges[id] = charges + 1
	end)
end

local purchases = {
	bike = buyUpgrade("bike"),
	items = buyItem, -- biker items (workstream 6)
	charge = buyCharge,

	ramp = function(profile)
		return charge(profile, Progression.rampCost(profile.rampLevel), function()
			profile.rampLevel += 1
		end)
	end,

	-- Ramp lane upgrades (workstream 5, Config/Lanes): the owner's client rebuilds its lane from the
	-- new profile (Controllers/OwnRamp) and LoadoutChanged respawns them on it.
	lane = function(profile, id)
		local def = id and Lanes.upgrade(id)
		if not def then
			return "NOTE_ERROR"
		end
		local level = Lanes.level(profile.lane, id)
		return charge(profile, Progression.upgradeCost(def, level), function()
			profile.lane[id] = level + 1
		end)
	end,
	launcher = function(profile, id)
		local def = id and Lanes.launcher(id)
		if not def or Lanes.owns(profile.lane, id) then
			return "NOTE_ERROR"
		end
		return charge(profile, def.price, function()
			profile.lane.launchers[id] = true
		end)
	end,

	paints = buyCosmetic("paints"),
	trails = buyCosmetic("trails"),
	boosters = buyGear("boosters"),
	exploders = buyGear("exploders"),

	map = function(profile, id)
		local def = Progression.map(id)
		if not def or profile.maps.owned[id] then
			return "NOTE_ERROR"
		end
		if def.comingSoon then
			return "NOTE_SOON"
		end
		if Progression.level(profile.totalEarned) < def.level and not testing(buyer, profile) then
			return "NOTE_NEED_LEVEL"
		end
		return charge(profile, Progression.mapPrice(def, profile), function()
			profile.maps.owned[id] = true
		end)
	end,

	-- Abilities (workstream 3, Config/Abilities): unlocked once at a level gate, then put in a slot
	-- (the first empty one of its set straight away).
	ability = function(profile, id)
		local def = Abilities.def(id)
		if not def or Abilities.owns(profile, id) then
			return "NOTE_ERROR"
		end
		if not Abilities.levelReached(profile, def) and not testing(buyer, profile) then
			return "NOTE_NEED_LEVEL"
		end
		return charge(profile, def.price, function()
			profile.abilities.owned[id] = true
			Abilities.autoEquip(profile, def)
		end)
	end,
}

local function onPurchase(player, kind, id)
	local profile = DataService.get(player)
	local handler = purchases[kind]
	if not (profile and handler) or (id ~= nil and type(id) ~= "string") then
		return false, "NOTE_ERROR"
	end
	-- a repair that changes which bike model is used (busted starter -> repaired) respawns it like gear
	local look = if kind == "bike" then StarterHandling.template(profile.bike) else nil
	buyer = player
	local ok, err = pcall(handler, profile, id)
	buyer = nil
	err = if ok then err else "NOTE_ERROR"
	if err then
		return false, err
	end
	DataService.push(player)
	if LOADOUT_KINDS[kind] or (look and look ~= StarterHandling.template(profile.bike)) then
		ShopService.LoadoutChanged:Fire(player)
	end
	if kind == "items" then
		ShopService.ItemsChanged:Fire(player)
	end
	return true, "NOTE_BOUGHT"
end

local function onEquip(player, kind, id)
	local profile = DataService.get(player)
	if profile and kind == "items" and type(id) == "string" then
		return wearItem(player, profile, id)
	end
	if not profile or not (Progression.gear(kind) or Progression.cosmetics(kind)) or type(id) ~= "string" then
		return false
	end
	local slot = profile[kind]
	if not slot.owned[id] then
		return false
	end
	slot.equipped = if slot.equipped == id and not ALWAYS_EQUIPPED[kind] then "" else id
	DataService.push(player)
	ShopService.LoadoutChanged:Fire(player)
	return true
end

local function onSelectMap(player, id)
	local profile = DataService.get(player)
	if not profile or type(id) ~= "string" or not profile.maps.owned[id] then
		return false
	end
	profile.maps.selected = id
	DataService.push(player)
	ShopService.LoadoutChanged:Fire(player)
	return true
end

-- Put an owned ability in one of a set's slots ("" empties it); it leaves any other slot it was in.
-- Abilities swap at any time, so this never respawns the rider (workstream 3).
local function onEquipAbility(player, set, slot, id)
	local profile = DataService.get(player)
	if not profile or type(set) ~= "string" then
		return false
	end
	local slots = Abilities.place(profile, set, Abilities.slots(profile, set), slot, id)
	if not slots then
		return false
	end
	profile.abilities[set] = slots
	DataService.push(player)
	return true
end

local SETTING_RANGES = { gravity = Store.GravityRange } -- number settings are clamped to these

local function onSetSetting(player, settingKey, value)
	local profile = DataService.get(player)
	if not profile or type(settingKey) ~= "string" or type(Template.settings[settingKey]) ~= type(value) or value ~= value then
		return false
	end
	if settingKey == "testMode" and value and not canTest(player) then
		return false
	end
	local range = SETTING_RANGES[settingKey]
	if range then
		value = math.clamp(value, range.min, range.max)
	end
	profile.settings[settingKey] = value
	DataService.push(player)
	return true
end

-- True when the player spent Lucky.SpendShare of their cash since their last payout.
function ShopService.spentEnough(player)
	local record = spending[player]
	return record ~= nil and record.base > 0 and record.spent >= record.base * Injuries.Lucky.SpendShare
end

-- True when the player is in test mode and allowed to be (Robux items are free then too).
function ShopService.testing(player)
	local profile = DataService.get(player)
	return profile ~= nil and testing(player, profile)
end

-- A payout starts a fresh spending count.
function ShopService.resetSpending(player)
	spending[player] = nil
end

function ShopService.start()
	local function onPlayer(player)
		player:SetAttribute(TEST_MODE_ATTRIBUTE, canTest(player))
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(ShopService.resetSpending)
	Net.func("Purchase").OnServerInvoke = onPurchase
	Net.func("Equip").OnServerInvoke = onEquip
	Net.func("SelectMap").OnServerInvoke = onSelectMap
	Net.func("SetSetting").OnServerInvoke = onSetSetting
	Net.func("EquipAbility").OnServerInvoke = onEquipAbility
end

return ShopService
