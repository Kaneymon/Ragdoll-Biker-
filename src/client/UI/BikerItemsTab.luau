-- Biker tab of the Upgrades window (workstream 6): one row per biker item (Config/BikerItems) with
-- its picture, level pips, its stat now and next, a price flag (buy / upgrade / MAX) and a wear
-- toggle. Clicking the row puts an owned item on or takes it off (or nudges the price flag when it
-- isn't bought yet). Every item can be worn at the same time; stats only count while worn.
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

local BikerItemsTab = {}

local HEIGHT = 160
local PAD = 12
local THUMB = 132
local BUTTON_WIDTH = 200
local BUTTON_OVERHANG = 14 -- flags stick out past the row's right end, like UI/Card
local FLAG_HEIGHT = 84 -- a single flag
local STACK_FLAG_HEIGHT = 58 -- each flag when there are two
local TITLE_HEIGHT = 36
local TITLE_SIZE = 32
local LINE_HEIGHT = 24
local LINE_SIZE = 20
local PIP = 18
local PIP_GAP = 5

local function statText(def, value)
	if def.format == "mult" then
		return "x" .. Format.mult(value)
	end
	return math.floor(value * 100 + 0.5) .. "%"
end

local function statLine(def, level)
	if level == nil then
		return "UPG_STAT", { statText(def, Progression.itemStat(def, 0)), statText(def, Progression.itemStat(def, 1)) }
	elseif level >= BikerItems.MaxLevel then
		return "ITEM_STAT_MAX", { statText(def, Progression.itemStat(def, level)) }
	end
	return "UPG_STAT", { statText(def, Progression.itemStat(def, level)), statText(def, Progression.itemStat(def, level + 1)) }
end

local function wear(def, wearing)
	if Net.func("Equip"):InvokeServer("items", def.id) then
		Sfx.play(if wearing then "ItemOff" else "ItemWear")
	end
end

local function pips(parent, def, level, order)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 0, PIP + 6)
	holder.LayoutOrder = order
	holder.Parent = parent
	local layout = UiKit.listLayout(holder, Enum.FillDirection.Horizontal, PIP_GAP, Enum.HorizontalAlignment.Left)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	for i = 1, BikerItems.MaxLevel do
		local lit = i <= level
		UiKit.shape({
			Size = UDim2.fromOffset(PIP, PIP),
			BackgroundColor3 = if lit then def.color else P.KitTrack,
			BackgroundTransparency = if lit then 0 else 0.82,
			corner = UDim.new(0, 5),
			strokeColor = P.KitEdge,
			strokeThickness = 1.5,
			LayoutOrder = i,
			Parent = holder,
		})
	end
	local text = UiKit.label({ key = "ITEM_LEVEL", args = { level, BikerItems.MaxLevel }, style = "Small", color = P.KitSubText, Size = UDim2.new(0, 96, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = BikerItems.MaxLevel + 1, Parent = holder })
	UiKit.fit(text, LINE_SIZE)
end

local function itemRow(parent, def, order)
	local level, wearing = Progression.itemState(State.profile, def.id)
	local row = UiKit.row({ Size = UDim2.new(1, -BUTTON_OVERHANG, 0, HEIGHT), accent = def.color, LayoutOrder = order, Parent = parent })

	-- the picture, on a soft tile in the item's colour (the shirt icon until the thumbnail is uploaded)
	local left = UiKit.ROW_TEXT_X * 0.5
	local tile = UiKit.shape({
		Size = UDim2.fromOffset(THUMB, THUMB),
		Position = UDim2.new(0, left, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = def.color,
		BackgroundTransparency = if wearing then 0.45 else 0.75,
		corner = UDim.new(0, 18),
		strokeColor = def.color,
		strokeThickness = if wearing then 3 else 0,
		Parent = row,
	})
	local hasThumb = def.thumb ~= ""
	local picture = if hasThumb then UiKit.image(def.thumb, {}) else UiKit.icon("shirt", {})
	local fill = if hasThumb then 0.94 else 0.6
	picture.ScaleType = Enum.ScaleType.Fit
	picture.Size = UDim2.fromScale(fill, fill)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.ImageColor3 = if level then P.White else P.Disabled -- greyed until it's yours
	picture.Parent = tile

	-- name, what it does, level pips, the stat now > next
	local textLeft = left + THUMB + PAD
	local column = Instance.new("Frame")
	column.BackgroundTransparency = 1
	column.Size = UDim2.new(1, -(textLeft + BUTTON_WIDTH - BUTTON_OVERHANG + 8), 1, -2 * PAD)
	column.Position = UDim2.fromOffset(textLeft, PAD)
	column.Parent = row
	local layout = UiKit.listLayout(column, nil, 2, Enum.HorizontalAlignment.Left)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	local title = UiKit.label({ key = def.nameKey, style = "Heading", color = P.KitText, Size = UDim2.new(1, 0, 0, TITLE_HEIGHT), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Parent = column })
	UiKit.fit(title, TITLE_SIZE)
	local desc = UiKit.label({ key = def.descKey, style = "Small", color = P.KitSubText, Size = UDim2.new(1, 0, 0, LINE_HEIGHT), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2, Parent = column })
	UiKit.fit(desc, LINE_SIZE)
	pips(column, def, level or 0, 3)
	local statKey, statArgs = statLine(def, level)
	local stat = UiKit.label({ key = statKey, args = statArgs, style = "Small", color = P.KitText, Size = UDim2.new(1, 0, 0, LINE_HEIGHT), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 4, Parent = column })
	UiKit.fit(stat, LINE_SIZE)

	-- flags: price (buy / upgrade / MAX), then wear / wearing once it's yours
	local specs = { Shop.priceButton(Progression.itemCost(def, level), function()
		Shop.buy("items", def.id)
	end, if level == nil then "BTN_BUY" else "BTN_UPGRADE") }
	if level then
		table.insert(specs, { if wearing then "ITEM_WEARING" else "ITEM_WEAR", color = if wearing then P.Grape else P.Sky, onClick = function()
			wear(def, wearing)
		end })
	end
	local stack = Instance.new("Frame")
	stack.BackgroundTransparency = 1
	stack.Size = UDim2.new(0, BUTTON_WIDTH, 1, 0)
	stack.Position = UDim2.new(1, BUTTON_OVERHANG, 0, 0)
	stack.AnchorPoint = Vector2.new(1, 0)
	stack.Parent = row
	local stackLayout = UiKit.listLayout(stack, nil, 4)
	stackLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	local flagHeight = if #specs > 1 then STACK_FLAG_HEIGHT else FLAG_HEIGHT
	local flags = {}
	for i, spec in specs do
		local button = UiKit.button({ key = spec[1], args = spec[2], color = spec.color, style = "Heading", Size = UDim2.new(1, 0, 0, flagHeight), LayoutOrder = i, Parent = stack, onClick = spec.onClick })
		button:SetAttribute("Disabled", spec.disabled == true)
		flags[i] = button
	end

	-- the rest of the row is one big button: wear toggle, or a nudge at the price
	local hit = Instance.new("TextButton")
	hit.Name = "Hit"
	hit.Text = ""
	hit.BackgroundTransparency = 1
	hit.Size = UDim2.new(1, -(BUTTON_WIDTH - BUTTON_OVERHANG), 1, 0)
	hit.ZIndex = 2
	hit.Parent = row
	hit.Activated:Connect(function()
		UiKit.pop(tile)
		if level then
			wear(def, wearing)
		else
			UiKit.pop(flags[1])
		end
	end)
	return row
end

-- Renders the tab into the Upgrades window's list (UI/UpgradesWindow: renderers.biker).
function BikerItemsTab.render(window)
	for i, def in Progression.items() do
		itemRow(window.body, def, i)
	end
end

return BikerItemsTab
