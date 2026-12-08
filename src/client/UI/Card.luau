-- List card used by every menu: a cream row from the menu kit with the title and info lines on the
-- left and flag buttons poking out of its right end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local UiKit = require(script.Parent.UiKit)
local Pointer = require(script.Parent.Pointer)

local Card = {}

local MIN_HEIGHT = 112
local BUTTON_WIDTH = 200
local BUTTON_OVERHANG = 14 -- flags stick out past the row's right end, like the kit
local FLAG_HEIGHT = 84 -- a single flag
local STACK_FLAG_HEIGHT = 58 -- each flag when there are several
local TITLE_HEIGHT = 38
local TITLE_SIZE = 34
local LINE_HEIGHT = 26
local LINE_SIZE = 22
local DESC_SCALE = 0.9 -- the description line is this share of the title's size
local DESC_HEIGHT = math.ceil(TITLE_HEIGHT * DESC_SCALE)
local DESC_SIZE = math.round(TITLE_SIZE * DESC_SCALE)
local REDACTED_HEIGHT = 0.62 -- redacted bars: share of the description line's height
local REDACTED_GAP = 6
local THUMB_GAP = 10 -- between the thumbnail and the text
local THUMB_MAX = 112 -- tall cards (several buttons) keep a normal-sized thumbnail
local PAD = 12

-- A description blacked out like a censored document: one dark bar per "word".
-- widths = each bar's share of the text column.
local function redacted(widths, props)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	for key, value in props do
		row[key] = value
	end
	local layout = UiKit.listLayout(row, Enum.FillDirection.Horizontal, REDACTED_GAP, Enum.HorizontalAlignment.Left)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	for i, width in widths do
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = P.KitEdge
		bar.Size = UDim2.new(width, -REDACTED_GAP, REDACTED_HEIGHT, 0)
		bar.LayoutOrder = i
		UiKit.corner(bar, UDim.new(0, 3))
		bar.Parent = row
	end
	return row
end

-- spec = {
--   title = { key, args } , lines = { { key, args } or { text = "..." } },
--   desc = { key, args } or { redacted = { bar widths } }: a description under the title, drawn at
--     DESC_SCALE of the title's size (upgrade and gear cards),
--   thumb = a GuiObject (e.g. UI/GearThumb) placed in a square to the left of the text,
--   buttons = { { key, args, color, onClick, disabled, pointer } }, color = strip colour, order = LayoutOrder
--     (pointer = the name the tutorial's arrow knows the button by, UI/Pointer)
-- }
function Card.new(parent, spec)
	local buttonCount = spec.buttons and #spec.buttons or 0
	local flagHeight = if buttonCount > 1 then STACK_FLAG_HEIGHT else FLAG_HEIGHT
	local lines = spec.lines or {}
	local desc = spec.desc
	local textHeight = TITLE_HEIGHT + (if desc then DESC_HEIGHT else 0) + #lines * LINE_HEIGHT
	local height = math.max(MIN_HEIGHT, 2 * PAD + textHeight, buttonCount * (flagHeight + 4) + 2 * PAD)
	local card = UiKit.row({ Size = UDim2.new(1, -BUTTON_OVERHANG, 0, height), accent = spec.color, LayoutOrder = spec.order or 0, Parent = parent })

	local textLeft = UiKit.ROW_TEXT_X * 0.5
	if spec.thumb then
		local size = math.min(height - 2 * PAD, THUMB_MAX)
		spec.thumb.AnchorPoint = Vector2.new(0, 0.5)
		spec.thumb.Position = UDim2.new(0, textLeft, 0.5, 0)
		spec.thumb.Size = UDim2.fromOffset(size, size)
		spec.thumb.Parent = card
		textLeft += size + THUMB_GAP
	end
	local textWidth = if buttonCount > 0 then -(textLeft + BUTTON_WIDTH - BUTTON_OVERHANG + 8) else -(textLeft + PAD)
	local column = Instance.new("Frame")
	column.BackgroundTransparency = 1
	column.Size = UDim2.new(1, textWidth, 1, -2 * PAD)
	column.Position = UDim2.fromOffset(textLeft, PAD)
	column.Parent = card
	local layout = UiKit.listLayout(column, nil, 0, Enum.HorizontalAlignment.Left)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center

	local title = UiKit.label({ key = spec.title[1], args = spec.title[2], style = "Heading", color = P.KitText, Size = UDim2.new(1, 0, 0, TITLE_HEIGHT), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 0, Parent = column })
	UiKit.fit(title, TITLE_SIZE)
	if desc and desc.redacted then
		redacted(desc.redacted, { Name = "Desc", Size = UDim2.new(1, 0, 0, DESC_HEIGHT), LayoutOrder = 1, Parent = column })
	elseif desc then
		local label = UiKit.label({ key = desc[1], args = desc[2], text = desc.text, style = "Body", color = P.KitSubText, Name = "Desc", Size = UDim2.new(1, 0, 0, DESC_HEIGHT), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Parent = column })
		UiKit.fit(label, DESC_SIZE)
	end
	for i, line in lines do
		local label = UiKit.label({ key = line[1], args = line[2], text = line.text, style = "Small", color = P.KitSubText, Size = UDim2.new(1, 0, 0, LINE_HEIGHT), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = i + 1, Parent = column })
		UiKit.fit(label, LINE_SIZE)
	end

	if buttonCount > 0 then
		local stack = Instance.new("Frame")
		stack.BackgroundTransparency = 1
		stack.Size = UDim2.new(0, BUTTON_WIDTH, 1, 0)
		stack.Position = UDim2.new(1, BUTTON_OVERHANG, 0, 0)
		stack.AnchorPoint = Vector2.new(1, 0)
		stack.Parent = card
		local stackLayout = UiKit.listLayout(stack, nil, 4)
		stackLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		for i, b in spec.buttons do
			local button = UiKit.button({ key = b[1], args = b[2], color = b.color, style = "Heading", Size = UDim2.new(1, 0, 0, flagHeight), LayoutOrder = i, Parent = stack, onClick = b.onClick })
			button:SetAttribute("Disabled", b.disabled == true)
			if b.pointer then
				Pointer.register(b.pointer, button)
			end
		end
	end
	return card
end

return Card
