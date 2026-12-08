-- Biker tab of the Upgrades window (workstream 6): one row per biker item (Config/BikerItems, drawn
-- by UI/UpgradeRow) with its picture, level pips, its stat now and next, the bones broken toward the
-- next level, and a flag: the price until it's bought, then a wear toggle. Items are bought once and
-- level up from bones broken while worn. Only one is worn at a time: wearing one takes off the
-- other. Clicking the row does the same as its flag (or nudges the price flag).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local BikerItems = require(Shared.Config.BikerItems)
local Progression = require(Shared.Logic.Progression)
local Format = require(Shared.Util.Format)
local Net = require(Shared.Net)
local Sfx = require(Shared.Services.Sfx)
local State = require(script.Parent.Parent.State)
local UiKit = require(script.Parent.UiKit)
local Shop = require(script.Parent.Shop)
local UpgradeRow = require(script.Parent.UpgradeRow)

local BikerItemsTab = {}

local function statText(def, value)
	if def.format == "mult" then
		return "x" .. Format.mult(value)
	end
	return math.floor(value * 100 + 0.5) .. "%"
end

local function statLine(def, level)
	if level == nil then
		return { "UPG_STAT", { statText(def, Progression.itemStat(def, 0)), statText(def, Progression.itemStat(def, 1)) } }
	elseif level >= BikerItems.MaxLevel then
		return { "ITEM_STAT_MAX", { statText(def, Progression.itemStat(def, level)) } }
	end
	return { "UPG_STAT", { statText(def, Progression.itemStat(def, level)), statText(def, Progression.itemStat(def, level + 1)) } }
end

-- Bones broken wearing it, toward the next level.
local function bonesLine(def, level)
	local bones = Progression.itemBones(State.profile, def.id)
	local _, need = Progression.itemBonesLevel(bones)
	if need == nil or level >= BikerItems.MaxLevel then
		return { "ITEM_BONES_MAX", { Format.number(bones) } }
	end
	return { "ITEM_BONES", { Format.number(bones), Format.number(need) } }
end

local function wear(def, wearing)
	if Net.func("Equip"):InvokeServer("items", def.id) then
		Sfx.play(if wearing then "ItemOff" else "ItemWear")
	end
end

local function itemRow(parent, def, order)
	local level, wearing = Progression.itemState(State.profile, def.id)
	-- the flag: the price until it's yours, then wear / wearing
	local buttons = if level == nil
		then { Shop.priceButton(Progression.itemCost(def, level), function()
			Shop.buy("items", def.id)
		end, "BTN_BUY") }
		else { { if wearing then "ITEM_WEARING" else "ITEM_WEAR", color = if wearing then P.Grape else P.Sky, onClick = function()
			wear(def, wearing)
		end } }
	return UpgradeRow.new(parent, {
		color = def.color,
		order = order,
		-- the picture (the shirt icon until the thumbnail is uploaded), greyed until it's yours
		thumb = if def.thumb ~= "" then UiKit.image(def.thumb, {}) else nil,
		icon = "shirt",
		dim = level == nil,
		lit = wearing,
		title = { def.nameKey },
		desc = { def.descKey },
		lines = if level then { bonesLine(def, level) } else { { "ITEM_BONES_HOW" } },
		level = level or 0,
		maxLevel = BikerItems.MaxLevel,
		stat = statLine(def, level),
		buttons = buttons,
		-- the rest of the row: wear toggle, or a nudge at the price
		onClick = function(tile, flags)
			UiKit.pop(tile)
			if level then
				wear(def, wearing)
			else
				UiKit.pop(flags[1])
			end
		end,
	})
end

-- Renders the tab into the Upgrades window's list (UI/UpgradesWindow: renderers.biker).
function BikerItemsTab.render(window)
	for i, def in Progression.items() do
		itemRow(window.body, def, i)
	end
end

return BikerItemsTab
