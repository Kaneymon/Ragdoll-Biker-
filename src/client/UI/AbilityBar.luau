-- Bottom-middle HUD bar with the three ability slots (Controllers/AbilityController): the bike set on
-- the bike, the ragdoll set while flying limp. Each slot shows its ability and its key.
--  * Phones: the slots are the buttons (hold to use, through Input.press).
--  * Elsewhere clicking a slot opens the Upgrades window's Tricks tab (UI/TricksTab).
--  * The arrow tab over a slot swaps what's in it (like the 1/2/3 keys or the D-pad).
--  * EDIT opens the Tricks tab too, to unlock abilities and arrange both sets.
-- Clear of the phone thumbstick (bottom left) and jump button (bottom right), and lifted over the
-- "Press W to ride!" prompt while that shows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local UiAssets = require(Shared.Config.UiAssets)
local Abilities = require(Shared.Logic.Abilities)
local Localize = require(Shared.Services.Localize)
local State = require(script.Parent.Parent.State)
local Input = require(script.Parent.Parent.Controllers.Input)
local AbilityController = require(script.Parent.Parent.Controllers.AbilityController)
local UiKit = require(script.Parent.UiKit)
local KeyHint = require(script.Parent.KeyHint)

local Kit = UiAssets.V3

local AbilityBar = {}

local SLOT = 92 -- slot size, pixels at the design height (UiKit.autoScale)
local GAP = 10
local TAB = 30 -- the swap tab over each slot
local EDIT = 84 -- EDIT button width
local BADGE = 30 -- the key badge on a slot's corner
local ICON = 50
local LIFT = { normal = 16, ready = 108 } -- bar bottom above the screen's bottom (ready: over the start prompt)
local SHOW = { Ready = true, Riding = true, Air = true, Ragdoll = true }
local MOVE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SET_KEYS = { bike = "TAB_ABL_BIKE", ragdoll = "TAB_ABL_RAGDOLL" }

local ui = { slots = {} }
local windows = nil
local shownSet = nil
local useSlot = {} -- slot key action -> slot

local function plateButton(props)
	return UiKit.sliced(Kit.plate, 0.5, props, "ImageButton")
end

-- The Upgrades window on its Tricks tab; again while it's showing closes it.
local TRICKS_TAB = "tricks"
local function toggleWindow()
	local window = windows and windows.upgrades
	if not window then
		return
	end
	if window.root.Visible and window.tab == TRICKS_TAB then
		window:close()
	else
		window:openTab(TRICKS_TAB)
	end
end

-- A key shown as text, or as the gamepad's button glyph.
local function setKey(label, image, actionName)
	local text, glyph = KeyHint.get(actionName)
	label.Text = text or ""
	label.Visible = text ~= nil and glyph == nil
	image.Image = glyph or ""
	image.Visible = glyph ~= nil
	return text ~= nil
end

-- Phones: a finger on a slot holds its key until that finger lifts (wherever it went).
local function holdTouch(slot, input)
	local s = ui.slots[slot]
	if s.touch then
		return
	end
	s.touch = input
	Input.press(s.use, true)
	local connection
	connection = input.Changed:Connect(function()
		local inputState = input.UserInputState
		if inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			connection:Disconnect()
			if s.touch == input then
				s.touch = nil
				Input.press(s.use, false)
			end
		end
	end)
end

local function buildSlot(parent, slot)
	local actions = AbilityController.actions[slot]
	local s = { use = actions.use, swap = actions.swap }
	useSlot[actions.use] = slot

	local column = Instance.new("Frame")
	column.Name = "Slot" .. slot
	column.BackgroundTransparency = 1
	column.Size = UDim2.fromOffset(SLOT, TAB + 4 + SLOT)
	column.LayoutOrder = slot
	column.Parent = parent

	-- swap tab: arrow plus the swap key
	local tab = plateButton({ Name = "Swap", Size = UDim2.fromOffset(SLOT - 12, TAB), Position = UDim2.fromScale(0.5, 0), AnchorPoint = Vector2.new(0.5, 0), Parent = column })
	UiKit.icon("arrow", { Size = UDim2.fromOffset(TAB - 8, TAB - 8), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 12, 0.5, 0), Rotation = 90, Parent = tab })
	s.swapText = UiKit.label({ text = "", style = "Small", font = "Title", color = P.KitLight, outline = true, outlineThickness = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -14, 0.5, 0), Size = UDim2.fromOffset(30, TAB - 8), Parent = tab })
	UiKit.fit(s.swapText, 18)
	s.swapImage = UiKit.image("", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -14, 0.5, 0), Size = UDim2.fromOffset(TAB - 8, TAB - 8), Visible = false, Parent = tab })
	tab.Activated:Connect(function()
		AbilityController.cycle(slot)
	end)

	-- the slot: icon (when the ability has one) and name
	s.button = plateButton({ Name = "Use", Size = UDim2.fromOffset(SLOT, SLOT), Position = UDim2.fromOffset(0, TAB + 4), Parent = column })
	s.scale = Instance.new("UIScale")
	s.scale.Parent = s.button
	s.icon = UiKit.image("", { Name = "Icon", Size = UDim2.fromOffset(ICON, ICON), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Visible = false, Parent = s.button })
	s.icon.ScaleType = Enum.ScaleType.Fit
	s.name = UiKit.caption({ text = "", style = "Body", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -14, 0, 44), outlineThickness = 2, Parent = s.button })
	UiKit.fit(s.name, 24)

	-- key badge on the top-left corner
	s.badge = UiKit.shape({ Size = UDim2.fromOffset(BADGE, BADGE), Position = UDim2.fromOffset(-8, -8), BackgroundColor3 = P.KitEdge, strokeColor = P.KitLight, strokeThickness = 2, corner = UDim.new(0.5, 0), ZIndex = 3, Parent = s.button })
	s.badgeText = UiKit.label({ text = "", style = "Small", font = "Title", color = P.KitLight, Size = UDim2.new(1, -4, 1, -4), Position = UDim2.fromOffset(2, 2), ZIndex = 4, Parent = s.badge })
	UiKit.fit(s.badgeText, 20)
	s.badgeImage = UiKit.image("", { Size = UDim2.new(1, -4, 1, -4), Position = UDim2.fromOffset(2, 2), ZIndex = 4, Visible = false, Parent = s.badge })

	s.button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			holdTouch(slot, input)
		end
	end)
	s.button.Activated:Connect(function(input)
		if input and input.UserInputType == Enum.UserInputType.Touch then
			return -- phones use the slot itself
		end
		toggleWindow()
	end)
	ui.slots[slot] = s
end

local function drawSlot(slot, id)
	local s = ui.slots[slot]
	local def = Abilities.def(id)
	local hasIcon = def ~= nil and def.icon ~= nil and def.icon ~= ""
	s.icon.Visible = hasIcon
	s.icon.Image = if hasIcon then def.icon else ""
	s.name.Text = Localize.get(if def then def.nameKey else "ABL_EMPTY")
	s.name.Position = if hasIcon then UDim2.new(0.5, 0, 1, -20) else UDim2.fromScale(0.5, 0.5)
	s.name.Size = if hasIcon then UDim2.new(1, -14, 0, 26) else UDim2.new(1, -14, 0, 44)
	s.name.TextTransparency = if def then 0 else 0.4
	s.button.ImageTransparency = if def then 0 else 0.3
	s.badge.Visible = setKey(s.badgeText, s.badgeImage, s.use)
	setKey(s.swapText, s.swapImage, s.swap)
end

local function refresh()
	local set = AbilityController.set()
	local slots = AbilityController.slots(set)
	for slot = 1, Abilities.Slots do
		drawSlot(slot, slots[slot])
	end
	UiKit.setText(ui.setLabel, SET_KEYS[set])
	if set ~= shownSet then
		if shownSet ~= nil and ui.bar.Visible then
			UiKit.pop(ui.bar) -- the other set came up (bailed, or back on a bike)
		end
		shownSet = set
	end
end

local function setPressed(name, on)
	local slot = useSlot[name]
	local s = slot and ui.slots[slot]
	if s then
		s.button.ImageColor3 = if on then P.KitTabActive else P.White
		s.scale.Scale = if on then 0.92 else 1
	end
end

local function onPhase(phase)
	ui.bar.Visible = SHOW[phase] == true
	local lift = if phase == "Ready" then LIFT.ready else LIFT.normal
	TweenService:Create(ui.bar, MOVE, { Position = UDim2.new(0.5, 0, 1, -lift) }):Play()
	refresh()
end

local function build(gui)
	ui.bar = Instance.new("Frame")
	ui.bar.Name = "AbilityBar"
	ui.bar.BackgroundTransparency = 1
	ui.bar.Size = UDim2.fromOffset(Abilities.Slots * (SLOT + GAP) + EDIT, TAB + 4 + SLOT)
	ui.bar.AnchorPoint = Vector2.new(0.5, 1)
	ui.bar.Position = UDim2.new(0.5, 0, 1, -LIFT.normal)
	ui.bar.Visible = false
	ui.bar.Parent = gui
	local layout = UiKit.listLayout(ui.bar, Enum.FillDirection.Horizontal, GAP)
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	for slot = 1, Abilities.Slots do
		buildSlot(ui.bar, slot)
	end
	-- EDIT, with the set the slots are showing under it
	local edit = plateButton({ Name = "Edit", Size = UDim2.fromOffset(EDIT, SLOT), LayoutOrder = Abilities.Slots + 1, Parent = ui.bar })
	local editText = UiKit.label({ key = "HUD_ABL_EDIT", style = "Heading", font = "Title", color = P.KitLight, outline = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -10), Size = UDim2.new(1, -14, 0, 30), Parent = edit })
	UiKit.fit(editText, 26)
	ui.setLabel = UiKit.label({ text = "", style = "Small", font = "Title", color = P.KitTabActive, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 16), Size = UDim2.new(1, -12, 0, 22), Parent = edit })
	UiKit.fit(ui.setLabel, 16)
	edit.Activated:Connect(function()
		toggleWindow()
	end)
end

-- windows = the menu windows (Main.client); windows.upgrades has the Tricks tab.
function AbilityBar.create(allWindows)
	windows = allWindows
	build(UiKit.screen("AbilityBar", 2))
	onPhase(State.phase)
	State.PhaseChanged:Connect(onPhase)
	State.ProfileChanged:Connect(refresh)
	State.AbilitiesChanged:Connect(refresh)
	UserInputService.LastInputTypeChanged:Connect(refresh) -- key hints follow the device
	Input.Began:Connect(function(name)
		setPressed(name, true)
	end)
	Input.Ended:Connect(function(name)
		setPressed(name, false)
	end)
end

return AbilityBar
