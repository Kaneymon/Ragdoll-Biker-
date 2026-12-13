-- Reusable UI building blocks. Every screen is made from these so shapes, fonts and colours match.
-- Two image kits (Config/UiAssets): the menu kit (V3: cream panels, dark plates, flag buttons, hex
-- tabs, red ribbon) for menus and the HUD, and the clipboard kit (Clip) for the insurance payout.
-- Text always comes from a Localize key ("key" + "args") unless "text" is given for numbers.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Config.Theme)
local Assets = require(Shared.Config.UiAssets)
local P = require(Shared.Config.Palette)
local Localize = require(Shared.Services.Localize)
local Sfx = require(Shared.Services.Sfx)

local UiKit = {}

local Kit = Assets.V3
local Clip = Assets.Clip

local PRESS_TWEEN = TweenInfo.new(0.08)
local POP_TWEEN = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- Decorators -----------------------------------------------------------------
function UiKit.corner(instance, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or Theme.Corner
	corner.Parent = instance
	return corner
end

function UiKit.stroke(instance, color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or P.Ink
	stroke.Thickness = thickness or Theme.Stroke
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = instance
	return stroke
end

function UiKit.padding(instance, pixels)
	local padding = Instance.new("UIPadding")
	local p = UDim.new(0, pixels or Theme.Padding)
	padding.PaddingTop, padding.PaddingBottom, padding.PaddingLeft, padding.PaddingRight = p, p, p, p
	padding.Parent = instance
	return padding
end

function UiKit.listLayout(instance, direction, gap, align)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = direction or Enum.FillDirection.Vertical
	layout.Padding = UDim.new(0, gap or Theme.Padding)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = align or Enum.HorizontalAlignment.Center
	layout.Parent = instance
	return layout
end

local function apply(instance, props)
	for key, value in props do
		instance[key] = value
	end
	return instance
end

-- Scales a whole screen with the window height so pixel sizes look the same on phones and PCs.
function UiKit.autoScale(gui)
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function update()
		local height = workspace.CurrentCamera.ViewportSize.Y
		scale.Scale = math.clamp(height / Theme.DesignHeight, Theme.MinScale, Theme.MaxScale)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	update()
	return scale
end

-- Elements -------------------------------------------------------------------
function UiKit.screen(name: string, order: number?)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- never under Roblox's own buttons
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = order or 0
	UiKit.autoScale(gui)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

-- Plain image (no stretching). class = "ImageLabel" (default) or "ImageButton".
function UiKit.image(asset, props, class)
	local image = Instance.new(class or "ImageLabel")
	image.BackgroundTransparency = 1
	image.Image = asset
	image.ScaleType = Enum.ScaleType.Stretch
	if image:IsA("ImageButton") then
		image.AutoButtonColor = false
	end
	return apply(image, props)
end

-- 9-slice image. asset = { image, slice }; sliceScale = screen pixels per image pixel at the corners.
function UiKit.sliced(asset, sliceScale, props, class)
	local image = UiKit.image(asset.image, {}, class)
	image.ScaleType = Enum.ScaleType.Slice
	image.SliceCenter = asset.slice
	image.SliceScale = sliceScale
	return apply(image, props)
end

-- Text -----------------------------------------------------------------------
local FACE_FOR_STYLE = { Huge = "Title", Title = "Title", Heading = "Heading", Body = "Body", Small = "Small" }

local function styleText(label, style, color, font)
	label.BackgroundTransparency = 1
	label.FontFace = Theme.Face[font or FACE_FOR_STYLE[style or "Body"]]
	label.TextSize = Theme.TextSize[style or "Body"]
	label.TextColor3 = color or P.KitText
	label.TextWrapped = true
	label.TextScaled = false
end

-- Text label. props.key/args or props.text, props.style (Huge/Title/Heading/Body/Small),
-- props.font (a Theme.Face name, e.g. "Caption" or "Mono"), props.color,
-- props.outline (true = dark edge for text on the game world, or a Color3), props.outlineThickness.
function UiKit.label(props)
	local label = Instance.new("TextLabel")
	styleText(label, props.style, props.color, props.font)
	label.Text = if props.key then Localize.get(props.key, table.unpack(props.args or {})) else (props.text or "")
	if props.outline then
		local stroke = Instance.new("UIStroke")
		stroke.Color = if typeof(props.outline) == "Color3" then props.outline else P.KitEdge
		stroke.Thickness = props.outlineThickness or 2
		stroke.LineJoinMode = Enum.LineJoinMode.Miter
		stroke.Parent = label
	end
	props.key, props.args, props.text, props.style, props.font, props.color, props.outline, props.outlineThickness = nil, nil, nil, nil, nil, nil, nil, nil
	return apply(label, props)
end

-- Shrinks text to fit its box, never above maxSize.
function UiKit.fit(label, maxSize)
	label.TextScaled = true
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = math.max(1, math.floor(maxSize))
	limit.Parent = label
	return label
end

-- Big italic caption ("Press W to ride!", trick names, multiplier).
function UiKit.caption(props)
	props.font = "Caption"
	props.color = props.color or P.KitLight
	props.outline = P.KitCaptionEdge
	props.outlineThickness = props.outlineThickness or 3
	return UiKit.label(props)
end

function UiKit.setText(label, key, ...)
	local target = if label:IsA("GuiButton") then label:FindFirstChild("Label") else label
	target.Text = Localize.get(key, ...)
end

-- Kit pieces -------------------------------------------------------------------
-- Cream octagon menu panel (window background).
function UiKit.panel(props)
	local sliceScale = props.sliceScale or Theme.KitScale
	props.sliceScale, props.BackgroundColor3 = nil, nil
	return UiKit.sliced(Kit.panel, sliceScale, props)
end

-- Dark slanted plate (HUD boxes: speed, prompts, toasts).
function UiKit.plate(props)
	local sliceScale = props.sliceScale or 0.5
	props.sliceScale = nil
	return UiKit.sliced(Kit.plate, sliceScale, props)
end

-- Cream list row with the coloured strip down its left edge. props.accent recolours the strip.
-- Content should start ROW_TEXT_X * sliceScale from the left.
local ROW_STRIP = { x = 10, y = 10, w = 31, bottom = 14 } -- strip position in image pixels
UiKit.ROW_TEXT_X = 82
function UiKit.row(props)
	local sliceScale = props.sliceScale or 0.5
	local accent = props.accent
	props.sliceScale, props.accent = nil, nil
	local row = UiKit.sliced(Kit.row, sliceScale, props)
	if accent then
		local strip = Instance.new("Frame")
		strip.Name = "Strip"
		strip.BorderSizePixel = 0
		strip.BackgroundColor3 = accent
		strip.Position = UDim2.fromOffset(ROW_STRIP.x * sliceScale, ROW_STRIP.y * sliceScale)
		strip.Size = UDim2.new(0, ROW_STRIP.w * sliceScale, 1, -(ROW_STRIP.y + ROW_STRIP.bottom) * sliceScale)
		strip.Parent = row
	end
	return row
end

-- Plain rounded, outlined shape (for drawings such as the skeleton and bars).
function UiKit.shape(props)
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = P.Panel
	frame.BorderSizePixel = 0
	UiKit.corner(frame, props.corner)
	if props.stroke ~= false then
		UiKit.stroke(frame, props.strokeColor, props.strokeThickness)
	end
	props.corner, props.stroke, props.strokeThickness, props.strokeColor = nil, nil, nil, nil
	return apply(frame, props)
end

-- An icon: the menu kit's glyphs (arrow, cash, gear, cart, shirt, play, home, clock) or the older pack's
-- (coin, star, lock, cross, ...).
function UiKit.icon(name, props)
	local icon = UiKit.image(Kit.icons[name] or Assets.Icons[name] or "", {}) -- "" = not uploaded yet
	icon.ScaleType = Enum.ScaleType.Fit
	return apply(icon, props)
end

-- Buttons ----------------------------------------------------------------------
-- Click sound, press squash, Disabled attribute (plays the error sound instead of clicking).
local function wire(button, onClick, look)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	button.Activated:Connect(function()
		if button:GetAttribute("Disabled") then
			Sfx.play("Error")
			return
		end
		Sfx.play("Click")
		TweenService:Create(scale, PRESS_TWEEN, { Scale = 0.92 }):Play()
		task.delay(0.08, function()
			TweenService:Create(scale, PRESS_TWEEN, { Scale = 1 }):Play()
		end)
		if onClick then
			onClick(button)
		end
	end)
	if look then
		button:GetAttributeChangedSignal("Disabled"):Connect(look)
	end
end

local function heightOf(guiObject, default)
	return if guiObject.Size.Y.Offset > 0 and guiObject.Size.Y.Scale == 0 then guiObject.Size.Y.Offset else default
end

-- Flag colours: the palette colour a screen asks for -> the kit's flag and its text colour.
local FLAGS = {
	[P.Money] = "lime", [P.Grass] = "lime", [P.Sky] = "blue", [P.Grape] = "purple", [P.Disabled] = "grey",
	[P.Sun] = "gold", [P.Orange] = "orange", [P.Coral] = "red", [P.Danger] = "red",
}
local FLAG_INK = {
	lime = P.FlagInkLime, blue = P.FlagInkBlue, grey = P.FlagInkGrey, gold = P.FlagInkGold,
	orange = P.FlagInkOrange, red = P.White, purple = P.White,
}
-- Text area inside the flag, in image pixels (the slanted ends and notch stay clear).
local FLAG_TEXT = { left = 52, right = 68 }

local buttonColours = setmetatable({}, { __mode = "k" })

local function setFlagColour(button, color)
	local flag = FLAGS[color]
	button.Image = Kit.flag[flag or "grey"]
	button.ImageColor3 = if flag then P.White else color
	local label = button:FindFirstChild("Label")
	if label then
		label.TextColor3 = FLAG_INK[flag] or P.KitText
	end
end

-- Change a button's colour (keeps the grey "disabled" look working).
function UiKit.recolour(button, color)
	buttonColours[button] = color
	if not button:GetAttribute("Disabled") then
		setFlagColour(button, color)
	end
end

-- Flag button from the menu kit. props.key/args/text, props.color (palette colour), props.onClick,
-- props.style (text size cap). Returns the button; button:SetAttribute("Disabled", true) greys it out.
function UiKit.button(props)
	local button = UiKit.image(Kit.flag.grey, {}, "ImageButton")
	button.Size = UDim2.new(1, 0, 0, Theme.ButtonHeight)
	local style = props.style or "Heading"
	local label = UiKit.label({
		key = props.key, args = props.args, text = props.text, style = style, font = "Title",
		Name = "Label", AnchorPoint = Vector2.new(0, 0.5), Parent = button,
	})
	buttonColours[button] = props.color or P.Sky
	local onClick = props.onClick
	props.key, props.args, props.text, props.color, props.onClick, props.style = nil, nil, nil, nil, nil, nil
	apply(button, props)

	local height = heightOf(button, Theme.ButtonHeight)
	local sliceScale = height / Kit.flag.height
	button.ScaleType = Enum.ScaleType.Slice
	button.SliceCenter = Kit.flag.slice
	button.SliceScale = sliceScale
	label.Position = UDim2.new(0, FLAG_TEXT.left * sliceScale, 0.5, 0)
	label.Size = UDim2.new(1, -(FLAG_TEXT.left + FLAG_TEXT.right) * sliceScale, 0.56, 0)
	UiKit.fit(label, math.min(Theme.TextSize[style], height * 0.46))
	setFlagColour(button, buttonColours[button])

	wire(button, onClick, function()
		setFlagColour(button, if button:GetAttribute("Disabled") then P.Disabled else buttonColours[button])
	end)
	return button
end

-- Hex tab. props.key, props.accent (orange/grey/dark/blue/purple/red), props.onClick, layout props.
-- UiKit.setTabActive(tab, true) gives it the lime glow.
function UiKit.tab(props)
	local button = Instance.new("TextButton")
	button.Text = ""
	button.BackgroundTransparency = 1
	button.AutoButtonColor = false
	local accent = props.accent or "grey"
	local onClick = props.onClick
	local label = UiKit.label({ key = props.key, style = "Body", font = "Heading", color = P.KitTabText, Name = "Label", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.8, 0.6), ZIndex = 2, Parent = button })
	props.key, props.accent, props.onClick = nil, nil, nil
	apply(button, props)
	button:SetAttribute("Accent", accent)

	-- the art is bigger than the tab (shadow, glow): 28 px of image around the shape, 30 below
	local height = heightOf(button, Theme.TabHeight)
	local s = height / 90
	UiKit.sliced({ image = Kit.tab[accent], slice = Kit.tab.slice }, s, {
		Name = "Art", Position = UDim2.fromOffset(-28 * s, -28 * s), Size = UDim2.new(1, 58 * s, 1, 58 * s), Parent = button,
	})
	UiKit.fit(label, height * 0.5)
	wire(button, onClick)
	return button
end

function UiKit.setTabActive(tab, active)
	tab.Art.Image = if active then Kit.tab.active else Kit.tab[tab:GetAttribute("Accent")]
	tab.Label.TextColor3 = if active then P.KitTabActive else P.KitTabText
end

-- Red ribbon with a title (window headers, the bail prompt). Returns the ribbon and its title label.
-- Ribbon art: the plate runs from 50 to 486 of 540 units across; title centre 49.6% / 48% down.
function UiKit.ribbon(props)
	local key, args = props.key, props.args
	props.key, props.args = nil, nil
	local ribbon = UiKit.sliced(Kit.ribbon, 1, props)
	local height = heightOf(ribbon, 116)
	local s = height / Kit.ribbon.height
	ribbon.SliceScale = s
	local title = UiKit.label({
		key = key, args = args, style = "Title", font = "Heading", color = P.KitLight, outline = P.KitRibbonEdge, outlineThickness = 2,
		Name = "Title", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.496, 0.47), Size = UDim2.new(1, -330 * s, 0.5, 0), Rotation = -1.4, Parent = ribbon,
	})
	UiKit.fit(title, height * 0.5)
	return ribbon, title
end

-- Red X burst. props: Position, AnchorPoint, Size, Parent, onClick.
function UiKit.closeButton(props)
	local button = UiKit.image(Kit.close, { Size = UDim2.fromOffset(110, 110), ZIndex = 4 }, "ImageButton")
	local onClick = props.onClick
	props.onClick = nil
	apply(button, props)
	wire(button, onClick)
	return button
end

-- Left-side menu button: dark plate with a coloured trim, white label and an icon on the right.
-- props.key, props.kind (hazard/purple/blue/red/green), props.icon, props.onClick, props.scale.
-- Art (305 x 106 units): label from x 52, centred at y 48; icon centred at (275, 50).
function UiKit.menuButton(props)
	local k = props.scale or 1
	local button = UiKit.image(Kit.menu[props.kind or "blue"] or Kit.menu.blue, { Size = UDim2.fromOffset(Theme.MenuButton.X * k, Theme.MenuButton.Y * k) }, "ImageButton")
	local label = UiKit.label({
		key = props.key, style = "Title", font = "Title", color = P.KitLight, outline = true,
		Name = "Label", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(50 * k, 48 * k), Size = UDim2.fromOffset(196 * k, 48 * k), TextXAlignment = Enum.TextXAlignment.Left, Parent = button,
	})
	UiKit.fit(label, 40 * k)
	if props.icon then
		UiKit.icon(props.icon, { Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(275 * k, 50 * k), Size = UDim2.fromOffset(54 * k, 54 * k), Parent = button })
	end
	local onClick = props.onClick
	props.key, props.kind, props.icon, props.onClick, props.scale = nil, nil, nil, nil, nil
	apply(button, props)
	wire(button, onClick)
	return button
end

-- Clipboard kit: glossy pill button (green or blue) with chunky white text.
-- props.key/args/text, props.pill ("green"/"blue"), props.onClick, props.style. Disabled = dimmed.
function UiKit.clipButton(props)
	local button = UiKit.image(Clip.pill[props.pill or "green"], {}, "ImageButton")
	button.Size = UDim2.new(1, 0, 0, Theme.ButtonHeight)
	local style = props.style or "Heading"
	local label = UiKit.label({
		key = props.key, args = props.args, text = props.text, style = style, font = "Clip", color = P.White, outline = P.ClipInk, outlineThickness = 2.5,
		Name = "Label", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.46), Parent = button,
	})
	local onClick = props.onClick
	props.key, props.args, props.text, props.pill, props.onClick, props.style = nil, nil, nil, nil, nil, nil
	apply(button, props)
	local height = heightOf(button, Theme.ButtonHeight)
	button.ScaleType = Enum.ScaleType.Slice
	button.SliceCenter = Clip.pill.slice
	button.SliceScale = height / Clip.pill.height
	label.Size = UDim2.new(1, -height, 0.62, 0)
	UiKit.fit(label, math.min(Theme.TextSize[style], height * 0.55))
	wire(button, onClick, function()
		button.ImageColor3 = if button:GetAttribute("Disabled") then P.Disabled else P.White
	end)
	return button
end

-- Lists ------------------------------------------------------------------------
-- Single-column scrolling list (used by every menu with lots of content).
function UiKit.scrollList(props)
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 8
	list.ScrollBarImageColor3 = P.KitText
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	UiKit.listLayout(list, nil, 10)
	local padding = UiKit.padding(list, 6)
	padding.PaddingRight = UDim.new(0, 18)
	return apply(list, props)
end

function UiKit.clear(container)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- Progress bar. Returns frame and a setter (0..1).
function UiKit.bar(props)
	local frame = UiKit.shape({ Size = props.Size, Position = props.Position, AnchorPoint = props.AnchorPoint, BackgroundColor3 = P.KitTrack, strokeColor = P.KitEdge, strokeThickness = 2, Parent = props.Parent, corner = UDim.new(0, 4) })
	local fill = UiKit.shape({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = props.color or P.KitFill, stroke = false, corner = UDim.new(0, 4), Parent = frame })
	return frame, function(fraction)
		fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		fill.Visible = fraction > 0.001
	end
end

-- Little "pop" animation for things that appear.
function UiKit.pop(guiObject)
	local scale = guiObject:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", guiObject)
	scale.Scale = 0.6
	TweenService:Create(scale, POP_TWEEN, { Scale = 1 }):Play()
end

return UiKit
