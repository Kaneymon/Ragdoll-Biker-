-- UPGRADES: maps, ramp, bike parts, biker gear, boosters, exploders. Prices from Logic/Progression.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Maps = require(Shared.Config.Maps)
local Ramp = require(Shared.Config.Ramp)
local Progression = require(Shared.Logic.Progression)
local GearGate = require(Shared.Logic.GearGate)
local StarterHandling = require(Shared.Logic.StarterHandling)
local MapGeometry = require(Shared.Logic.MapGeometry)
local Format = require(Shared.Util.Format)
local Net = require(Shared.Net)
local State = require(script.Parent.Parent.State)
local Window = require(script.Parent.Window)
local Card = require(script.Parent.Card)
local GearThumb = require(script.Parent.GearThumb)
local Shop = require(script.Parent.Shop)
local RampLaneCards = require(script.Parent.RampLaneCards) -- workstream 5: ramp lane upgrades

local UpgradesWindow = {}

local TABS = {
	{ id = "maps", key = "TAB_MAPS" },
	{ id = "ramp", key = "TAB_RAMP" },
	{ id = "bike", key = "TAB_BIKE" },
	{ id = "biker", key = "TAB_BIKER" },
	{ id = "boosters", key = "TAB_BOOSTERS" },
	{ id = "exploders", key = "TAB_EXPLODERS" },
}

local buy, equip, moneyButton = Shop.buy, Shop.equip, Shop.priceButton

-- Hidden gear's description: dark bars like blacked-out words (share of the text width each).
local REDACTED = { 0.3, 0.18, 0.34 }

local renderers = {}

function renderers.maps(window)
	local profile = State.profile
	local level = Progression.level(profile.totalEarned)
	for i, def in Maps.list do
		local owned = profile.maps.owned[def.id]
		local button
		if def.comingSoon then
			button = { "BTN_SOON", color = P.Disabled, disabled = true }
		elseif owned then
			local selected = profile.maps.selected == def.id
			button = { if selected then "BTN_SELECTED" else "BTN_SELECT", color = if selected then P.Grape else P.Sky, disabled = selected, onClick = function()
				Net.func("SelectMap"):InvokeServer(def.id)
			end }
		elseif level < def.level and not Progression.testMode(profile) then
			button = { "BTN_LOCKED", { def.level }, color = P.Disabled, disabled = true }
		else
			button = moneyButton(def.price, function()
				buy("map", def.id)
			end)
		end
		Card.new(window.body, { title = { def.nameKey }, lines = { { "MAP_DESC", { def.payoutMult } } }, buttons = { button }, order = i })
	end
end

function renderers.ramp(window)
	local level = State.profile.rampLevel
	local nextLevel = math.min(level + 1, Ramp.maxLevel)
	local map = MapGeometry.def(State.profile.maps.selected)
	Card.new(window.body, {
		title = { "RAMP_NAME" },
		lines = {
			{ "RAMP_DESC" },
			{ "UPG_LEVEL", { level, Ramp.maxLevel } },
			{ "UPG_STAT", { Format.number(MapGeometry.startDistance(map, level)), Format.number(MapGeometry.startDistance(map, nextLevel)) } },
		},
		buttons = { moneyButton(Progression.rampCost(level), function()
			buy("ramp")
		end) },
	})
	RampLaneCards.render(window.body, 1)
end

-- Bike repairs: one card per upgrade with a short description and its level.
-- A bike repair that still has fixing to do on the busted starter bike says what it fixes
-- (Logic/StarterHandling); after that it shows what more levels do.
local function renderUpgrades(set)
	return function(window)
		local levels = State.profile[set]
		for i, def in Progression.upgradeSet(set).list do
			local level = levels[def.id] or 0
			local descKey = if set == "bike" and StarterHandling.fixing(levels, def.id) then StarterHandling.fixKey(def.id) else def.descKey
			Card.new(window.body, {
				title = { def.nameKey },
				desc = { descKey },
				lines = {
					{ "UPG_LEVEL", { level, def.maxLevel } },
				},
				buttons = { moneyButton(Progression.upgradeCost(def, level), function()
					buy(set, def.id)
				end) },
				order = i,
			})
		end
	end
end
renderers.bike = renderUpgrades("bike")
renderers.biker = require(script.Parent.BikerItemsTab).render -- workstream 6: biker items

local function gearDesc(kind, def, level)
	local shown = level or 0
	if kind == "boosters" then
		local stats = Progression.boosterStats(def, shown)
		return { "BOOST_DESC", { Format.number(stats.thrust), string.format("%.1f", stats.fuel) } }
	end
	return { "EXP_DESC", { Format.number(Progression.exploderForce(def, shown)) } }
end

-- Gear the player hasn't reached the level for (Logic/GearGate): black silhouette, "???",
-- redacted description and the level that unlocks it.
local function hiddenGearCard(window, kind, def, order)
	Card.new(window.body, {
		title = { "GEAR_HIDDEN" },
		desc = { redacted = REDACTED },
		thumb = GearThumb.new(kind, def.id, true),
		buttons = { { "BTN_LOCKED", { GearGate.level(def) }, color = P.Disabled, disabled = true } },
		order = order,
	})
end

local function renderGear(kind)
	return function(window)
		local gear = Progression.gear(kind)
		local profile = State.profile
		local slot = profile[kind]
		for i, def in gear.list do
			if GearGate.hidden(profile, kind, def, Progression.testMode(profile)) then
				hiddenGearCard(window, kind, def, i)
				continue
			end
			local level = slot.owned[def.id]
			local lines = {}
			local buttons = { moneyButton(Progression.gearCost(kind, def, level), function()
				buy(kind, def.id)
			end, if level == nil then "BTN_BUY" else "BTN_UPGRADE") }
			if level ~= nil then
				table.insert(lines, { "UPG_LEVEL", { level, gear.maxLevel } })
				if kind == "exploders" then
					local charges = Progression.charges(State.profile, def.id)
					table.insert(lines, { "EXP_CHARGES", { charges, gear.maxCharges } })
					table.insert(buttons, moneyButton(Progression.chargeCost(def, charges), function()
						buy("charge", def.id)
					end, "BTN_EXTRA_BOMB"))
				end
				local using = slot.equipped == def.id
				table.insert(buttons, { if using then "BTN_EQUIPPED" else "BTN_EQUIP", color = if using then P.Grape else P.Sky, onClick = function()
					equip(kind, def.id)
				end })
			end
			Card.new(window.body, { title = { def.nameKey }, desc = gearDesc(kind, def, level), thumb = GearThumb.new(kind, def.id, false), lines = lines, buttons = buttons, order = i })
		end
	end
end
renderers.boosters = renderGear("boosters")
renderers.exploders = renderGear("exploders")

function UpgradesWindow.create()
	local window = Window.new({
		titleKey = "WIN_UPGRADES",
		tabs = TABS,
		render = function(window, tab)
			renderers[tab](window)
		end,
	})
	State.ProfileChanged:Connect(function()
		window:refresh()
	end)
	return window
end

return UpgradesWindow
