-- A bouncing arrow that points at a named button: how the tutorial shows a new player what to press
-- next (Controllers/Tutorial, UI/TutorialPrompts) instead of opening windows for them.
-- Buttons register under a name when they're built (Pointer.register): the HUD's menu plates
-- ("hud.maps", "hud.upgrades"), window tabs ("upgrades.tab.bike"), card buttons ("upgrades.bike.buy",
-- "maps.hill_park.buy", "maps.hill_park.ride", via the `pointer` field of a Card or UpgradeRow
-- button). Steps name buttons, not screen positions, so moving a button never breaks the tutorial.
-- The arrow waits while its button is hidden, follows it every frame, and scrolls a list to bring
-- it into view.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Config.Theme)
local UiAssets = require(Shared.Config.UiAssets)

local Pointer = {}

local SIZE = 72 -- arrow size at design height (pixels)
local GAP = 10 -- between the arrow's tip and the button
local BOUNCE, BOUNCE_SPEED = 10, 7 -- pixels, radians a second
local LEFT_SIDE = 0.4 -- buttons in the left share of the screen get the arrow on their right

local targets = {} -- name -> GuiObject (the latest one registered under that name)
local wanted = nil -- name the arrow points at (nil = hidden)
local gui, arrow = nil, nil

-- Registers (or replaces) the button the arrow uses for `name`.
function Pointer.register(name: string, button: GuiObject)
	targets[name] = button
end

-- Registers the button already known as `existing` under a second name too (nil = forget `name`).
function Pointer.alias(name: string, existing: string?)
	targets[name] = if existing then targets[existing] else nil
end

-- Whether a button is registered under `name` and still on screen somewhere.
function Pointer.known(name: string): boolean
	local button = targets[name]
	return button ~= nil and button.Parent ~= nil
end

-- Point at the button registered as `name` (nil = hide the arrow).
function Pointer.point(name: string?)
	wanted = name
end

function Pointer.pointing(): string?
	return wanted
end

-- The button and everything above it are shown.
local function shown(button: GuiObject): boolean
	local node: Instance? = button
	while node do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		elseif node:IsA("LayerCollector") then
			return node.Enabled and node.Parent ~= nil
		end
		node = node.Parent
	end
	return false
end

-- Scrolls the list a button sits in so the button is in view. Returns false while it isn't yet.
local function scrollTo(button: GuiObject): boolean
	local list = button:FindFirstAncestorWhichIsA("ScrollingFrame")
	if not list then
		return true
	end
	local top, bottom = list.AbsolutePosition.Y, list.AbsolutePosition.Y + list.AbsoluteSize.Y
	local y0, y1 = button.AbsolutePosition.Y, button.AbsolutePosition.Y + button.AbsoluteSize.Y
	if y0 >= top and y1 <= bottom then
		return true
	end
	local shift = (y0 + y1) / 2 - (top + bottom) / 2
	list.CanvasPosition = Vector2.new(list.CanvasPosition.X, math.max(0, list.CanvasPosition.Y + shift))
	return false
end

local function step()
	local button = wanted and targets[wanted]
	if not (button and button.Parent and shown(button) and button.AbsoluteSize.X > 0) then
		arrow.Visible = false
		return
	end
	scrollTo(button)
	local viewport = workspace.CurrentCamera.ViewportSize
	local scale = math.clamp(viewport.Y / Theme.DesignHeight, Theme.MinScale, Theme.MaxScale)
	local size = SIZE * scale
	local position, extent = button.AbsolutePosition, button.AbsoluteSize
	local centre = position + extent / 2
	local bounce = (math.sin(os.clock() * BOUNCE_SPEED) + 1) / 2 * BOUNCE * scale
	arrow.Size = UDim2.fromOffset(size, size)
	if centre.X < gui.AbsoluteSize.X * LEFT_SIDE or button:FindFirstAncestorWhichIsA("ScrollingFrame") then
		-- right of the button, pointing left at it (HUD buttons, and flags on a window's list rows,
		-- where an arrow above would sit on the row above)
		arrow.Rotation = -90
		arrow.Position = UDim2.fromOffset(position.X + extent.X + GAP * scale + size / 2 + bounce, centre.Y)
	else
		-- above the button, pointing down at it
		arrow.Rotation = 180
		arrow.Position = UDim2.fromOffset(centre.X, position.Y - GAP * scale - size / 2 - bounce)
	end
	arrow.Visible = true
end

function Pointer.create()
	gui = Instance.new("ScreenGui")
	gui.Name = "Pointer"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- the same space as every other screen (UiKit.screen)
	gui.DisplayOrder = 41 -- over the windows and the tutorial's ribbon (UI/TutorialPrompts, 40)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	arrow = Instance.new("ImageLabel")
	arrow.Name = "Arrow"
	arrow.BackgroundTransparency = 1
	arrow.Image = UiAssets.V3.icons.arrow -- points up; turned to face the button
	arrow.ScaleType = Enum.ScaleType.Fit
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Visible = false
	arrow.Parent = gui
	RunService.RenderStepped:Connect(step)
	return Pointer
end

return Pointer
