-- SLOW-MO button (the slow-mo pass, Config/Store pass_slowmo): shows at the bottom middle of the
-- screen while you're in the air or ragdolling. Pressing it (or the key, Config/Controls SlowMo)
-- gives a few seconds of slow motion (Controllers/SlowMo, tuning Config/ImpactFx SlowMoButton).
-- The bar under it drains while the slow motion runs and fills back up over the cooldown; the
-- button is dimmed until it can be used again (or while something stronger is slowing time).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Theme = require(Shared.Config.Theme)
local State = require(script.Parent.Parent.State)
local Input = require(script.Parent.Parent.Controllers.Input)
local SlowMo = require(script.Parent.Parent.Controllers.SlowMo)
local UiKit = require(script.Parent.UiKit)

local SlowMoButton = {}

local SCALE = 0.8 -- of the menu button art
local BAR_HEIGHT = 12
local DIMMED = 0.45 -- image transparency while it can't be used
local SHOWN_IN = { Air = true, Ragdoll = true }

local root, button, setBar = nil, nil, nil

local function keyText(): string
	local device = Input.device()
	return if device == "touch" then "HUD_SLOWMO_TOUCH" elseif device == "console" then "HUD_SLOWMO_PAD" else "HUD_SLOWMO"
end

local function build()
	local gui = UiKit.screen("SlowMoButton", 6)
	local size = Vector2.new(Theme.MenuButton.X, Theme.MenuButton.Y) * SCALE
	root = Instance.new("Frame")
	root.Name = "SlowMo"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(size.X, size.Y + BAR_HEIGHT + 6)
	root.Position = UDim2.new(0.5, 0, 1, -20)
	root.AnchorPoint = Vector2.new(0.5, 1)
	root.Visible = false
	root.Parent = gui
	button = UiKit.menuButton({ key = "HUD_SLOWMO", kind = "blue", icon = "play", scale = SCALE, Parent = root, onClick = function()
		SlowMo.button()
	end })
	local _bar
	_bar, setBar = UiKit.bar({ Size = UDim2.new(1, -size.X * 0.25, 0, BAR_HEIGHT), Position = UDim2.new(0.5, 0, 1, 0), AnchorPoint = Vector2.new(0.5, 1), color = P.Sky, Parent = root })
end

local function step()
	local show = SlowMo.hasButton() and SHOWN_IN[State.phase] == true
	if show ~= root.Visible then
		root.Visible = show
		if show then
			UiKit.setText(button, keyText())
			UiKit.pop(root)
		end
	end
	if not show then
		return
	end
	local ready, left, usable = SlowMo.buttonState()
	local running = left > 0
	local canPress = usable and ready >= 1
	setBar(if running then left else ready)
	button:SetAttribute("Disabled", not canPress)
	button.ImageTransparency = if canPress or running then 0 else DIMMED
end

function SlowMoButton.create()
	build()
	RunService.RenderStepped:Connect(step)
end

return SlowMoButton
