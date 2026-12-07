-- UPGRADES: ramp, bike parts, biker gear, boosters, exploders, tricks. Prices from Logic/Progression.
-- The Ramp, Bike and Biker tabs use UI/UpgradeRow (picture, level pips, stat now > next); the gear
-- tabs use UI/Card.
-- (Maps have their own window, UI/MapsWindow.) Tabs and the bike repairs' buy buttons are named for
-- the tutorial's arrow (UI/Pointer): "upgrades.tab.<id>", "upgrades.bike.<id>", and
-- "upgrades.bike.buy" = the first repair the player can afford right now.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Ramp = require(Shared.Config.Ramp)
local Progression = require(Shared.Logic.Progression)
local GearGate = require(Shared.Logic.GearGate)
local StarterHandling = require(Shared.Logic.StarterHandling)
local Format = require(Shared.Util.Format)
local State = require(script.Parent.Parent.State)
local Window = require(script.Parent.Window)
local Card = require(script.Parent.Card)
local UiKit = require(script.Parent.UiKit)
local UpgradeRow = require(script.Parent.UpgradeRow)
local UpgradeThumb = require(script.Parent.UpgradeThumb)
local UpgradeStats = require(script.Parent.UpgradeStats)
local GearThumb = require(script.Parent.GearThumb)
local Shop = require(script.Parent.Shop)
local RampLaneCards = require(script.Parent.RampLaneCards) -- workstream 5: ramp lane upgrades
local TricksTab = require(script.Parent.TricksTab) -- workstream 3: abilities
local Pointer = require(script.Parent.Pointer)

local UpgradesWindow = {}

local TABS = {
	{ id = "ramp", key = "TAB_RAMP" },
	{ id = "bike", key = "TAB_BIKE" },
	{ id = "biker", key = "TAB_BIKER" },
	{ id = "boosters", key = "TAB_BOOSTERS" },
	{ id = "exploders", key = "TAB_EXPLODERS" },
	{ id = "tricks", key = "TAB_TRICKS" },
}

local buy, equip, moneyButton = Shop.buy, Shop.equip, Shop.priceButton

-- Hidden gear's description: dark bars like blacked-out words (share of the text width each).
local REDACTED = { 0.3, 0.18, 0.34 }

local renderers = {}

local function nudge(tile, flags)
	UiKit.pop(tile)
	UiKit.pop(flags[1])
end

-- Mega ramp start height, then the lane upgrades (UI/RampLaneCards).
function renderers.ramp(window)
	local level = State.profile.rampLevel
	UpgradeRow.new(window.body, {
		color = UpgradeThumb.color("ramp", "ramp"),
		thumb = UpgradeThumb.new("ramp", "ramp"),
		title = { "RAMP_NAME" },
		desc = { "RAMP_DESC" },
		level = level,
		maxLevel = Ramp.maxLevel,
		stat = UpgradeStats.start(level),
		buttons = { moneyButton(Progression.rampCost(level), function()
			buy("ramp")
		end) },
		onClick = nudge,
		order = 0,
	})
	RampLaneCards.render(window.body, 1)
end

-- Bike repairs: one row per part with what it does, its level and its stat now > next. A repair
-- that still has fixing to do on the busted starter bike says what else it fixes
-- (Logic/StarterHandling).
function renderers.bike(window)
	local levels = State.profile.bike
	local affordable = nil -- the first repair the player can buy now (the tutorial points at it)
	for i, def in Progression.upgradeSet("bike").list do
		local level = levels[def.id] or 0
		local button = moneyButton(Progression.upgradeCost(def, level), function()
			buy("bike", def.id)
		end)
		button.pointer = "upgrades.bike." .. def.id
		if not affordable and not button.disabled then
			affordable = button.pointer
		end
		UpgradeRow.new(window.body, {
			color = UpgradeThumb.color("bike", def.id),
			thumb = UpgradeThumb.new("bike", def.id),
			icon = "gear", -- until the bike has been seen
			title = { def.nameKey },
			desc = { def.descKey },
			lines = if StarterHandling.fixing(levels, def.id) then { { StarterHandling.fixKey(def.id) } } else nil,
			level = level,
			maxLevel = def.maxLevel,
			stat = UpgradeStats.bike(def, levels),
			buttons = { button },
			onClick = nudge,
			order = i,
		})
	end
	Pointer.alias("upgrades.bike.buy", affordable)
end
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
renderers.tricks = TricksTab.render

function UpgradesWindow.create()
	local window = Window.new({
		titleKey = "WIN_UPGRADES",
		tabs = TABS,
		pointer = "upgrades",
		render = function(window, tab)
			renderers[tab](window)
		end,
	})
	State.ProfileChanged:Connect(function()
		window:refresh()
	end)
	TricksTab.watch(window, "tricks")
	return window
end

return UpgradesWindow
