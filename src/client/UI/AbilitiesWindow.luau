-- TRICKS: everything the three ability slots can hold (Config/Abilities), on the bike and for the
-- ragdoll. Owned abilities have a button per slot (tap the slot it's in again to empty it). Locked
-- ones are hidden, a silhouette and ???, until bought: grey with the level they unlock at, then a
-- price. Opened from the HUD ability bar (UI/AbilityBar). Prices are in-game money (ShopService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Abilities = require(Shared.Logic.Abilities)
local Progression = require(Shared.Logic.Progression)
local State = require(script.Parent.Parent.State)
local AbilityController = require(script.Parent.Parent.Controllers.AbilityController)
local Window = require(script.Parent.Window)
local Card = require(script.Parent.Card)
local Shop = require(script.Parent.Shop)
local UiKit = require(script.Parent.UiKit)

local AbilitiesWindow = {}

local TABS = {
	{ id = "bike", key = "TAB_ABL_BIKE" },
	{ id = "ragdoll", key = "TAB_ABL_RAGDOLL" },
}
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

local function render(window, set)
	local profile = State.profile
	if not profile then
		return
	end
	local testing = Progression.testMode(profile)
	for i, def in Abilities.list(set) do
		local owned = Abilities.owns(profile, def.id)
		local card
		if owned then
			card = Card.new(window.body, { title = { def.nameKey }, lines = { { def.descKey } }, buttons = slotButtons(set, def), order = i })
		else
			local button, line
			if not Abilities.levelReached(profile, def) and not testing then
				button = { "BTN_LOCKED", { def.level }, color = P.Disabled, disabled = true }
				line = { "ABL_NEED_LEVEL", { def.level } }
			else
				button = Shop.priceButton(def.price, function()
					Shop.buy("ability", def.id)
				end, "ABL_UNLOCK")
			end
			card = Card.new(window.body, { title = { "ABL_LOCKED" }, lines = { { "ABL_LOCKED_DESC" }, line }, buttons = { button }, order = i })
		end
		sticker(card, def, owned)
	end
end

function AbilitiesWindow.create()
	local window = Window.new({
		titleKey = "WIN_ABILITIES",
		tabs = TABS,
		render = render,
	})
	State.ProfileChanged:Connect(function()
		window:refresh()
	end)
	State.AbilitiesChanged:Connect(function()
		window:refresh()
	end)
	return window
end

return AbilitiesWindow
