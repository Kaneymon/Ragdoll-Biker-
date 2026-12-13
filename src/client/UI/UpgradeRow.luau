-- One upgrade row in the Upgrades window, the Biker tab's look used by the Ramp, Bike and Biker
-- tabs (UI/UpgradesWindow, UI/RampLaneCards, UI/BikerItemsTab): a picture on a soft tile in the
-- upgrade's colour, the name, what it does, any extra lines, level pips (one per level, lit up to the
-- current one), the stat now > next, and flag buttons poking out of the right end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local UiKit = require(script.Parent.UiKit)
local Pointer = require(script.Parent.Pointer)

local UpgradeRow = {}

local MIN_HEIGHT = 160
local PAD = 12
local THUMB = 132
local BUTTON_WIDTH = 200
local BUTTON_OVERHANG = 14 -- flags stick out past the row's right end, like UI/Card
local FLAG_HEIGHT = 84 -- a single flag
local STACK_FLAG_HEIGHT = 58 -- each flag when there are two or more
local TITLE_HEIGHT = 36
local TITLE_SIZE = 32
local LINE_HEIGHT = 24
local LINE_SIZE = 20
local PIP = 18
local PIP_GAP = 5
local GAP = 2 -- between the text lines

local function pips(parent, color, level, maxLevel, order)
	local holder = Instance.new("Frame")
	holder.Name = "Pips"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 0, PIP + 6)
	holder.LayoutOrder = order
	holder.Parent = parent
	local layout = UiKit.listLayout(holder, Enum.FillDirection.Horizontal, PIP_GAP, Enum.HorizontalAlignment.Left)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	for i = 1, maxLevel do
		local lit = i <= level
		UiKit.shape({
			Size = UDim2.fromOffset(PIP, PIP),
			BackgroundColor3 = if lit then color else P.KitTrack,
			BackgroundTransparency = if lit then 0 else 0.82,
			corner = UDim.new(0, 5),
			strokeColor = P.KitEdge,
			strokeThickness = 1.5,
			LayoutOrder = i,
			Parent = holder,
		})
	end
	local text = UiKit.label({ key = "ITEM_LEVEL", args = { level, maxLevel }, style = "Small", color = P.KitSubText, Size = UDim2.new(0, 96, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = maxLevel + 1, Parent = holder })
	UiKit.fit(text, LINE_SIZE)
end

local function line(parent, spec, color, order)
	local label = UiKit.label({ key = spec[1], args = spec[2], text = spec.text, style = "Small", color = color, Size = UDim2.new(1, 0, 0, LINE_HEIGHT), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, Parent = parent })
	UiKit.fit(label, LINE_SIZE)
	return label
end

-- spec = {
--   color = the row's colour (strip and tile), order = LayoutOrder,
--   thumb = a GuiObject for the picture (UI/UpgradeThumb, an ImageLabel...), or icon = a UiKit icon name,
--   dim = true greys the picture (not bought yet), lit = true highlights the tile (worn),
--   title = { key, args }, desc = { key, args },
--   lines = { { key, args } or { text = ... } } extra lines under the description,
--   level, maxLevel = the pips (no pips without maxLevel),
--   stat = { key, args } the stat line (now > next),
--   buttons = { { key, args, color, onClick, disabled, pointer } } (pointer: the tutorial's name for it, UI/Pointer),
--   onClick(tile, flags) = clicking the rest of the row (optional)
-- }
-- Returns the row, its tile and its flag buttons.
function UpgradeRow.new(parent, spec)
	local lines = spec.lines or {}
	local textHeight = TITLE_HEIGHT + LINE_HEIGHT + #lines * LINE_HEIGHT
		+ (if spec.maxLevel then PIP + 6 else 0) + (if spec.stat then LINE_HEIGHT else 0)
	local lineCount = 2 + #lines + (if spec.maxLevel then 1 else 0) + (if spec.stat then 1 else 0)
	local height = math.max(MIN_HEIGHT, textHeight + (lineCount - 1) * GAP + 2 * PAD)
	local color = spec.color or P.Sky
	local row = UiKit.row({ Size = UDim2.new(1, -BUTTON_OVERHANG, 0, height), accent = color, LayoutOrder = spec.order or 0, Parent = parent })

	-- the picture, on a soft tile in the row's colour
	local left = UiKit.ROW_TEXT_X * 0.5
	local tile = UiKit.shape({
		Name = "Tile",
		Size = UDim2.fromOffset(THUMB, THUMB),
		Position = UDim2.new(0, left, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = color,
		BackgroundTransparency = if spec.lit then 0.45 else 0.75,
		corner = UDim.new(0, 18),
		strokeColor = color,
		strokeThickness = if spec.lit then 3 else 0,
		Parent = row,
	})
	local picture = spec.thumb or UiKit.icon(spec.icon or "arrow", {})
	local fill = if spec.thumb then 0.94 else 0.6
	if picture:IsA("ImageLabel") then
		picture.ScaleType = Enum.ScaleType.Fit
		picture.ImageColor3 = if spec.dim then P.Disabled else P.White
	elseif picture:IsA("ViewportFrame") then
		picture.ImageColor3 = if spec.dim then P.Disabled else P.White
	end
	picture.Size = UDim2.fromScale(fill, fill)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Parent = tile

	-- name, what it does, extra lines, level pips, the stat now > next
	local textLeft = left + THUMB + PAD
	local column = Instance.new("Frame")
	column.Name = "Text"
	column.BackgroundTransparency = 1
	column.Size = UDim2.new(1, -(textLeft + BUTTON_WIDTH - BUTTON_OVERHANG + 8), 1, -2 * PAD)
	column.Position = UDim2.fromOffset(textLeft, PAD)
	column.Parent = row
	local layout = UiKit.listLayout(column, nil, GAP, Enum.HorizontalAlignment.Left)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	local title = UiKit.label({ key = spec.title[1], args = spec.title[2], style = "Heading", color = P.KitText, Size = UDim2.new(1, 0, 0, TITLE_HEIGHT), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Parent = column })
	UiKit.fit(title, TITLE_SIZE)
	if spec.desc then
		line(column, spec.desc, P.KitSubText, 2)
	end
	for i, extra in lines do
		line(column, extra, P.KitSubText, 2 + i)
	end
	local order = 3 + #lines
	if spec.maxLevel then
		pips(column, color, spec.level or 0, spec.maxLevel, order)
	end
	if spec.stat then
		line(column, spec.stat, P.KitText, order + 1)
	end

	-- flags
	local buttons = spec.buttons or {}
	local stack = Instance.new("Frame")
	stack.Name = "Flags"
	stack.BackgroundTransparency = 1
	stack.Size = UDim2.new(0, BUTTON_WIDTH, 1, 0)
	stack.Position = UDim2.new(1, BUTTON_OVERHANG, 0, 0)
	stack.AnchorPoint = Vector2.new(1, 0)
	stack.Parent = row
	local stackLayout = UiKit.listLayout(stack, nil, 4)
	stackLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	local flagHeight = if #buttons > 1 then STACK_FLAG_HEIGHT else FLAG_HEIGHT
	local flags = {}
	for i, b in buttons do
		local button = UiKit.button({ key = b[1], args = b[2], color = b.color, style = "Heading", Size = UDim2.new(1, 0, 0, flagHeight), LayoutOrder = i, Parent = stack, onClick = b.onClick })
		button:SetAttribute("Disabled", b.disabled == true)
		if b.pointer then
			Pointer.register(b.pointer, button)
		end
		flags[i] = button
	end

	-- the rest of the row as one big button
	if spec.onClick then
		local hit = Instance.new("TextButton")
		hit.Name = "Hit"
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.Size = UDim2.new(1, -(BUTTON_WIDTH - BUTTON_OVERHANG), 1, 0)
		hit.ZIndex = 2
		hit.Parent = row
		hit.Activated:Connect(function()
			spec.onClick(tile, flags)
		end)
	end
	return row, tile, flags
end

return UpgradeRow
