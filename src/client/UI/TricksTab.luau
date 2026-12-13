-- The Upgrades window's TRICKS tab: everything the three ability slots can hold (Config/Abilities),
-- "On the bike" first, then "Ragdoll", each under a header. Owned abilities have a button per slot
-- (tap the slot it's in again to empty it) and their trick level (Logic/TrickLevels: uses so far,
-- what the next level needs, x score). Locked ones are hidden, a silhouette and ???, with the player
-- level that unlocks them (no price). The HUD ability bar's EDIT and slots open it (UI/AbilityBar).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Abilities = require(Shared.Logic.Abilities)
local TrickLevels = require(Shared.Logic.TrickLevels)
local Format = require(Shared.Util.Format)
local State = require(script.Parent.Parent.State)
local AbilityController = require(script.Parent.Parent.Controllers.AbilityController)
local Card = require(script.Parent.Card)
local UiKit = require(script.Parent.UiKit)

local TricksTab = {}

local SETS = {
	{ id = "bike", key = "TAB_ABL_BIKE" },
	{ id = "ragdoll", key = "TAB_ABL_RAGDOLL" },
}
local SET_ORDER = 100 -- LayoutOrder room per set: its header, then its cards
local HEADER_HEIGHT = 40
local STICKER = 34 -- the icon badge over a card's colour strip (text starts at ~41px)

-- The ability's icon as a sticker over the card's left end: the image, or its black silhouette while
-- locked; a "?" badge when there's no image yet.
local function sticker(card, def, owned)
	local holder = UiKit.shape({ Name = "Sticker", Size = UDim2.fromOffset(STICKER, STICKER), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0), BackgroundColor3 = P.KitEdge, strokeColor = P.KitLight, strokeThickness = 2, corner = UDim.new(0.5, 0), ZIndex = 3, Parent = card })
	if def.icon and def.icon ~= "" then
		holder.BackgroundTransparency = 1
		local image = UiKit.image(def.icon, { Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = holder })
		image.ScaleType = Enum.ScaleType.Fit
		image.ImageColor3 = if owned then P.White else Color3.new(0, 0, 0)
	elseif not owned then
		local mark = UiKit.label({ key = "ABL_LOCKED", style = "Small", font = "Title", color = P.KitLight, Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 3), ZIndex = 4, Parent = holder })
		UiKit.fit(mark, 18)
	else
		holder.Visible = false
	end
end

local function slotButtons(set, def)
	local slots = AbilityController.slots(set)
	local buttons = {}
	for slot = 1, Abilities.Slots do
		local here = slots[slot] == def.id
		table.insert(buttons, { if here then "ABL_IN_SLOT" else "ABL_SLOT", { slot }, color = if here then P.Grape else P.Sky, onClick = function()
			AbilityController.equip(set, slot, if here then "" else def.id)
		end })
	end
	return buttons
end

-- A set's header row ("On the bike" / "Ragdoll") in the list.
local function header(parent, key, order)
	local label = UiKit.label({ key = key, style = "Heading", font = "Title", color = P.KitText, Size = UDim2.new(1, -16, 0, HEADER_HEIGHT), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, Parent = parent })
	UiKit.fit(label, 30)
	return label
end

-- The trick's level, its score boost and the uses to the next level.
local function levelLine(profile, def)
	local uses = TrickLevels.uses(profile, def.id)
	local level, need = TrickLevels.level(uses)
	local mult = Format.mult(TrickLevels.mult(level))
	if need == nil then
		return { "ABL_TRICK_LEVEL_MAX", { level, mult } }
	end
	return { "ABL_TRICK_LEVEL", { level, mult, Format.number(uses), Format.number(need) } }
end

local function renderSet(window, set, base)
	local profile = State.profile
	for i, def in Abilities.list(set) do
		local owned = Abilities.owns(profile, def.id)
		local card
		if owned then
			card = Card.new(window.body, { title = { def.nameKey }, lines = { { def.descKey }, levelLine(profile, def) }, buttons = slotButtons(set, def), order = base + i })
		else
			local button = { "BTN_LOCKED", { def.level }, color = P.Disabled, disabled = true }
			card = Card.new(window.body, { title = { "ABL_LOCKED" }, lines = { { "ABL_LOCKED_DESC" }, { "ABL_NEED_LEVEL", { def.level } } }, buttons = { button }, order = base + i })
		end
		sticker(card, def, owned)
	end
end

-- Fills the Upgrades window's body (UI/UpgradesWindow renderers.tricks).
function TricksTab.render(window)
	if not State.profile then
		return
	end
	for i, set in SETS do
		local base = i * SET_ORDER
		header(window.body, set.key, base)
		renderSet(window, set.id, base)
	end
end

-- Keeps an open window on this tab up to date when slots change here (State.AbilitiesChanged).
function TricksTab.watch(window, tabId)
	State.AbilitiesChanged:Connect(function()
		if window.tab == tabId then
			window:refresh()
		end
	end)
end

return TricksTab
