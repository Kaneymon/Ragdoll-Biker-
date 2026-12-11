-- Modal window with a title, close button, optional tab row and a single-column scroll list.
-- Only one window is open at a time. Window.Opened fires when any window opens and
-- Window.AllClosed when everything is closed at once (popups close on both).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Config.Theme)
local Sfx = require(Shared.Services.Sfx)
local Signal = require(Shared.Util.Signal)
local UiKit = require(script.Parent.UiKit)
local Pointer = require(script.Parent.Pointer)

local Window = { Opened = Signal.new(), AllClosed = Signal.new() }
Window.__index = Window

local TAB_HEIGHT = 44
local TAB_ACCENTS = { "orange", "grey", "blue", "purple", "red", "dark" }
local RIBBON_HEIGHT = 116
local INSET_X = 40 -- inside the panel's bevel
local openWindow = nil
local gui = nil

local function screen()
	gui = gui or UiKit.screen("Windows", 10)
	return gui
end

-- options: titleKey, tabs = { { id, key } }, render(window, tabId), size = a UDim2 in place of
--   Theme.WindowSize (a window sized to its content),
--   pointer = name prefix for the tutorial's arrow (UI/Pointer): tabs register as "<pointer>.tab.<id>"
-- Menu kit: cream octagon panel, red ribbon title, X burst, hex tabs, a list of rows.
function Window.new(options)
	local self = setmetatable({ options = options, tab = options.tabs and options.tabs[1].id, tabButtons = {} }, Window)
	local root = UiKit.panel({ Name = options.titleKey, Size = options.size or Theme.WindowSize, Position = UDim2.fromScale(0.5, 0.53), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Parent = screen() })
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Theme.WindowMax
	limit.Parent = root
	self.root = root

	-- ribbon sits over the top edge of the panel
	local ribbon = UiKit.ribbon({ key = options.titleKey, Size = UDim2.new(0.66, 0, 0, RIBBON_HEIGHT), Position = UDim2.new(0.5, 0, 0, -RIBBON_HEIGHT / 2), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 2, Parent = root })
	ribbon.Title.ZIndex = 3
	UiKit.closeButton({ Position = UDim2.new(1, -30, 0, 10), AnchorPoint = Vector2.new(0.5, 0.5), Parent = root, onClick = function()
		self:close()
	end })

	local top = RIBBON_HEIGHT / 2
	if options.tabs then
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, -2 * INSET_X - 20, 0, TAB_HEIGHT)
		row.Position = UDim2.new(0.5, 0, 0, top + 4)
		row.AnchorPoint = Vector2.new(0.5, 0)
		row.Parent = root
		local layout = UiKit.listLayout(row, Enum.FillDirection.Horizontal, 6)
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		local width = math.min(150, 620 / #options.tabs)
		for i, tab in options.tabs do
			self.tabButtons[tab.id] = UiKit.tab({ key = tab.key, accent = TAB_ACCENTS[(i - 1) % #TAB_ACCENTS + 1], LayoutOrder = i, Size = UDim2.new(1 / #options.tabs, -6, 0, TAB_HEIGHT), Parent = row, onClick = function()
				self:select(tab.id)
			end })
			local cap = Instance.new("UISizeConstraint")
			cap.MaxSize = Vector2.new(width, TAB_HEIGHT)
			cap.Parent = self.tabButtons[tab.id]
			if options.pointer then
				Pointer.register(options.pointer .. ".tab." .. tab.id, self.tabButtons[tab.id])
			end
		end
		top += TAB_HEIGHT + 18
	end

	self.body = UiKit.scrollList({ Size = UDim2.new(1, -2 * INSET_X + 14, 1, -top - 34), Position = UDim2.fromOffset(INSET_X - 6, top), Parent = root })
	return self
end

function Window:select(tabId)
	self.tab = tabId
	for id, button in self.tabButtons do
		UiKit.setTabActive(button, id == tabId)
	end
	self:refresh()
end

function Window:refresh()
	if self.root.Visible then
		UiKit.clear(self.body)
		self.options.render(self, self.tab)
	end
end

function Window:open()
	local previous = openWindow
	openWindow = self
	if previous and previous ~= self then
		previous:close() -- quietly: switching windows only plays the open sound
	end
	if not self.root.Visible then
		Sfx.play("WindowOpen")
		Window.Opened:Fire(self)
	end
	self.root.Visible = true
	if self.tab then
		self:select(self.tab)
	else
		self:refresh()
	end
	UiKit.pop(self.root)
end

-- Opens on a given tab (nil = the tab it was last on).
function Window:openTab(tabId)
	if tabId then
		self.tab = tabId
	end
	self:open()
end

function Window:close()
	if self.root.Visible and openWindow == self then
		Sfx.play("WindowClose")
	end
	self.root.Visible = false
	if openWindow == self then
		openWindow = nil
	end
end

function Window:toggle()
	if self.root.Visible then
		self:close()
	else
		self:open()
	end
end

function Window.closeAll()
	if openWindow then
		openWindow:close()
	end
	Window.AllClosed:Fire()
end

return Window
