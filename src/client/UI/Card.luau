-- List card used by every menu: a cream row from the menu kit with the title and info lines on the
-- left and flag buttons poking out of its right end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local UiKit = require(script.Parent.UiKit)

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
local PAD = 12

-- spec = {
--   title = { key, args } , lines = { { key, args } or { text = "..." } },
--   buttons = { { key, args, color, onClick, disabled } }, color = strip colour, order = LayoutOrder
-- }
function Card.new(parent, spec)
	local buttonCount = spec.buttons and #spec.buttons or 0
	local flagHeight = if buttonCount > 1 then STACK_FLAG_HEIGHT else FLAG_HEIGHT
	local lines = spec.lines or {}
	local height = math.max(MIN_HEIGHT, 2 * PAD + TITLE_HEIGHT + #lines * LINE_HEIGHT, buttonCount * (flagHeight + 4) + 2 * PAD)
	local card = UiKit.row({ Size = UDim2.new(1, -BUTTON_OVERHANG, 0, height), accent = spec.color, LayoutOrder = spec.order or 0, Parent = parent })

	local textLeft = UiKit.ROW_TEXT_X * 0.5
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
	for i, line in lines do
		local label = UiKit.label({ key = line[1], args = line[2], text = line.text, style = "Small", color = P.KitSubText, Size = UDim2.new(1, 0, 0, LINE_HEIGHT), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = i, Parent = column })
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
		end
	end
	return card
end

return Card
