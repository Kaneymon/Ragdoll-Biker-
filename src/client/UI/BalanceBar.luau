-- The wheelie's balance meter (Controllers/Wheelie, State.run.wheelie): a bar across the middle of
-- the screen with a green zone and a drifting needle. Holding the slot key lifts the nose (needle
-- right), letting go drops it (needle left). Left end = the front wheel comes down, right end =
-- looping out. In the green the needle glows and the trick multiplier ticks; near the end it flashes red.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Abilities = require(Shared.Config.Abilities)
local Localize = require(Shared.Services.Localize)
local State = require(script.Parent.Parent.State)
local Input = require(script.Parent.Parent.Controllers.Input)
local UiKit = require(script.Parent.UiKit)
local KeyHint = require(script.Parent.KeyHint)

local BalanceBar = {}

local W = Abilities.Wheelie
local WIDTH, HEIGHT = 460, 30 -- the track
local NEEDLE = Vector2.new(10, HEIGHT + 24)
local FLASH_RATE = 10 -- warning flashes (radians/s of a sine)
local DIM = 0.4 -- zone transparency when not lit

local ui = {}

-- A coloured stretch of the track from..to (0..1).
local function zone(from, to, color)
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = DIM
	frame.Position = UDim2.fromScale(from, 0)
	frame.Size = UDim2.fromScale(to - from, 1)
	frame.Parent = ui.track
	return frame
end

local function hintText(holder)
	local key = KeyHint.get(holder)
	if Input.device() == "touch" or not key then
		return Localize.get("WHEELIE_HINT_TOUCH")
	end
	return Localize.get("WHEELIE_HINT", key)
end

local function build(gui)
	ui.root = Instance.new("Frame")
	ui.root.Name = "Balance"
	ui.root.BackgroundTransparency = 1
	ui.root.Size = UDim2.fromOffset(WIDTH, 110)
	ui.root.AnchorPoint = Vector2.new(0.5, 0.5)
	ui.root.Position = UDim2.fromScale(0.5, 0.6)
	ui.root.Visible = false
	ui.root.Parent = gui

	ui.hint = UiKit.caption({ text = "", style = "Body", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, 0, 0, 28), Parent = ui.root })
	UiKit.fit(ui.hint, 24)

	ui.track = UiKit.shape({ Size = UDim2.fromOffset(WIDTH, HEIGHT), Position = UDim2.fromOffset(0, 46), BackgroundColor3 = P.KitTrack, strokeColor = P.KitEdge, strokeThickness = 3, corner = UDim.new(0, 8), Parent = ui.root })
	ui.track.ClipsDescendants = true
	zone(0, W.Green[1], P.Sun)
	ui.green = zone(W.Green[1], W.Green[2], P.Grass)
	zone(W.Green[2], W.Warn, P.Sun)
	ui.danger = zone(W.Warn, 1, P.Danger)

	ui.needle = UiKit.shape({ Size = UDim2.fromOffset(NEEDLE.X, NEEDLE.Y), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0, 46 + HEIGHT / 2), BackgroundColor3 = P.White, strokeColor = P.KitEdge, strokeThickness = 2, corner = UDim.new(0, 4), ZIndex = 3, Parent = ui.root })

	local ends = { { "BAL_DOWN", 0, Enum.TextXAlignment.Left }, { "BAL_LOOP", 1, Enum.TextXAlignment.Right } }
	for _, info in ends do
		local label = UiKit.caption({ key = info[1], style = "Small", AnchorPoint = Vector2.new(info[2], 0), Position = UDim2.new(info[2], 0, 0, 46 + HEIGHT + 14), Size = UDim2.fromOffset(WIDTH / 2, 22), TextXAlignment = info[3], Parent = ui.root })
		UiKit.fit(label, 20)
	end
end

local function step()
	local wheelie = State.run and State.run.wheelie
	local show = wheelie ~= nil
	if show ~= ui.root.Visible then
		ui.root.Visible = show
		if show then
			ui.hint.Text = hintText(wheelie.holder)
			UiKit.pop(ui.root)
		end
	end
	if not show then
		return
	end
	local needle = math.clamp(wheelie.needle, 0, 1)
	ui.needle.Position = UDim2.new(0, needle * WIDTH, 0, 46 + HEIGHT / 2)
	local flash = 0.5 + 0.5 * math.sin(os.clock() * FLASH_RATE)
	ui.needle.BackgroundColor3 = if wheelie.warning then P.Danger elseif wheelie.balanced then P.KitTabActive else P.White
	ui.green.BackgroundTransparency = if wheelie.balanced then 0 else DIM
	ui.danger.BackgroundTransparency = if wheelie.warning then DIM * flash else DIM
end

function BalanceBar.create()
	build(UiKit.screen("BalanceBar", 3))
	RunService.RenderStepped:Connect(step)
end

return BalanceBar
