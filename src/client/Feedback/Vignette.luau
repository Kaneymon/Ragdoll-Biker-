-- Screen-edge vignette for the speed feel (Config/ImpactFx SpeedFeel.Vignette): the four edges of the
-- screen darken towards the middle, more the faster you go past the speed knee. Built from frames
-- with gradients (no image asset); the corners come out darker where two edges overlap.
-- Feedback/SpeedFeel drives it with set(amount).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ImpactFx = require(Shared.Config.ImpactFx)

local Vignette = {}

local V = ImpactFx.SpeedFeel.Vignette
local gui = nil
local edges = {} -- { frame, gradient }
local shown = -1

-- One edge: a band Size of the screen deep, solid at the edge, clear towards the middle.
-- rotation = the gradient's direction (0 = solid on the left, 90 = top, 180 = right, 270 = bottom).
local function edge(rotation, size, position, anchor)
	local frame = Instance.new("Frame")
	frame.Name = "Edge"
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = V.Color
	frame.Size = size
	frame.Position = position
	frame.AnchorPoint = anchor
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Parent = frame
	frame.Parent = gui
	table.insert(edges, { frame = frame, gradient = gradient })
end

local function create()
	gui = Instance.new("ScreenGui")
	gui.Name = "SpeedVignette"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = V.DisplayOrder
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local s = V.Size
	edge(0, UDim2.fromScale(s, 1), UDim2.fromScale(0, 0), Vector2.new(0, 0))
	edge(180, UDim2.fromScale(s, 1), UDim2.fromScale(1, 0), Vector2.new(1, 0))
	edge(90, UDim2.fromScale(1, s), UDim2.fromScale(0, 0), Vector2.new(0, 0))
	edge(270, UDim2.fromScale(1, s), UDim2.fromScale(0, 1), Vector2.new(0, 1))
end

-- amount = 0..1 opacity at the very edge.
function Vignette.set(amount: number)
	amount = math.clamp(amount, 0, 1)
	if not gui or math.abs(amount - shown) < 0.004 then
		return
	end
	shown = amount
	gui.Enabled = amount > 0.004
	if not gui.Enabled then
		return
	end
	-- solid end (keypoint 0) at the screen edge, eased off to clear at the inner end
	local edgeAlpha = 1 - amount
	local sequence = NumberSequence.new({
		NumberSequenceKeypoint.new(0, edgeAlpha),
		NumberSequenceKeypoint.new(0.45, 1 - amount * 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	for _, item in edges do
		item.gradient.Transparency = sequence
	end
end

function Vignette.start()
	create()
	Vignette.set(0)
end

return Vignette
