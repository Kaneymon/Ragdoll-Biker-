-- The held-grab fill bar (Controllers/TrickController, State.run.grabFill): a bar under the middle
-- of the screen that fills while a grab or ragdoll pose is held. Nothing scores until it fills;
-- then it pops, sparks burst off it and off the rider, the trick scores, and it loops. Every loop
-- recolours the bar and pops harder (Config/Tricks GrabFill). Letting go mid-fill loses that fill.
-- No numbers on it: the HUD multiplier and trick toast show what scored.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Tricks = require(Shared.Config.Tricks)
local Ragdoll = require(Shared.Logic.Ragdoll)
local Vfx = require(Shared.Services.Vfx)
local State = require(script.Parent.Parent.State)
local BikeController = require(script.Parent.Parent.Controllers.BikeController)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local UiKit = require(script.Parent.UiKit)

local GrabBar = {}

local G = Tricks.GrabFill
local WIDTH, HEIGHT = 320, 26
local POP_TIME = 0.28
local FLASH_TIME = 0.25
local SPARK_SIZE = Vector2.new(5, 18)
local SPARK_TIME = { 0.3, 0.6 }
local RING_SIZE = { 40, 260 } -- px across at the end of the ring, loop 1 .. MaxLevel

local ui = {}
local rng = Random.new()

local function lerp(range, t)
	return range[1] + (range[2] - range[1]) * t
end

-- 0 at the first loop, 1 from MaxLevel on.
local function level(loop)
	return math.clamp((loop - 1) / math.max(G.MaxLevel - 1, 1), 0, 1)
end

local function loopColor(loop)
	return G.Colors[math.clamp(loop, 1, #G.Colors)]
end

local function build(gui)
	ui.root = Instance.new("Frame")
	ui.root.Name = "GrabFill"
	ui.root.BackgroundTransparency = 1
	ui.root.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	ui.root.AnchorPoint = Vector2.new(0.5, 0.5)
	ui.root.Position = UDim2.fromScale(0.5, 0.64)
	ui.root.Visible = false
	ui.root.Parent = gui
	ui.scale = Instance.new("UIScale")
	ui.scale.Parent = ui.root

	ui.track = UiKit.shape({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = P.KitTrack, strokeColor = P.KitEdge, strokeThickness = 3, corner = UDim.new(0, 8), Parent = ui.root })
	ui.track.ClipsDescendants = true
	ui.fill = Instance.new("Frame")
	ui.fill.BorderSizePixel = 0
	ui.fill.Size = UDim2.fromScale(0, 1)
	ui.fill.Parent = ui.track
	UiKit.corner(ui.fill, UDim.new(0, 8))
	ui.flash = Instance.new("Frame")
	ui.flash.BorderSizePixel = 0
	ui.flash.BackgroundColor3 = P.White
	ui.flash.BackgroundTransparency = 1
	ui.flash.Size = UDim2.fromScale(1, 1)
	ui.flash.ZIndex = 2
	ui.flash.Parent = ui.track

	-- sparks and the ring live outside the bar so its pop doesn't scale them
	ui.burst = Instance.new("Frame")
	ui.burst.Name = "GrabSparks"
	ui.burst.BackgroundTransparency = 1
	ui.burst.Size = UDim2.fromOffset(0, 0)
	ui.burst.Position = ui.root.Position
	ui.burst.Parent = gui
end

local function tween(instance, time, goal, style)
	local t = TweenService:Create(instance, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

local function spark(color, reach)
	local angle = rng:NextNumber(0, math.pi * 2)
	local dir = Vector2.new(math.cos(angle), math.sin(angle))
	local start = dir * Vector2.new(WIDTH * 0.5, HEIGHT * 0.5) * rng:NextNumber(0.2, 1) -- off the bar
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = if rng:NextNumber() < 0.35 then P.White else color
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(SPARK_SIZE.X, SPARK_SIZE.Y * rng:NextNumber(0.6, 1.2))
	frame.Rotation = math.deg(angle) + 90 -- streaks point the way they fly
	frame.Position = UDim2.fromOffset(start.X, start.Y)
	frame.ZIndex = 3
	frame.Parent = ui.burst
	UiKit.corner(frame, UDim.new(0.5, 0))
	local stop = start + dir * reach * rng:NextNumber(0.5, 1)
	local time = rng:NextNumber(SPARK_TIME[1], SPARK_TIME[2])
	tween(frame, time, { Position = UDim2.fromOffset(stop.X, stop.Y), Size = UDim2.fromOffset(2, 4), BackgroundTransparency = 1 }).Completed:Connect(function()
		frame:Destroy()
	end)
end

local function ring(color, t)
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(HEIGHT, HEIGHT)
	frame.ZIndex = 2
	frame.Parent = ui.burst
	UiKit.corner(frame, UDim.new(0.5, 0))
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = lerp({ 4, 10 }, t)
	stroke.Parent = frame
	local size = WIDTH * 0.5 + lerp(RING_SIZE, t)
	tween(stroke, 0.4, { Transparency = 1, Thickness = 1 })
	tween(frame, 0.4, { Size = UDim2.fromOffset(size, size) }).Completed:Connect(function()
		frame:Destroy()
	end)
end

-- Where the rider is: the body while posed limp, else the bike.
local function riderPosition(ragdoll)
	local part = if ragdoll then State.character and Ragdoll.core(State.character) else BikeController.chassis()
	return part and part.Position
end

local function onFilled(_def, loop, ragdoll)
	local t = level(loop)
	local color = loopColor(loop)
	-- the bar: pop, white flash, then recolour for the next loop
	ui.scale.Scale = lerp(G.Pop, t)
	tween(ui.scale, POP_TIME, { Scale = 1 }, Enum.EasingStyle.Back)
	ui.flash.BackgroundTransparency = 0
	tween(ui.flash, FLASH_TIME, { BackgroundTransparency = 1 })
	ui.fill.BackgroundColor3 = loopColor(loop + 1)
	-- the burst
	if Vfx.enabled then
		ring(color, t)
		local reach = lerp(G.SparkReach, t)
		for _ = 1, math.floor(lerp(G.Sparks, t)) do
			spark(color, reach)
		end
		local position = riderPosition(ragdoll)
		if position then
			Vfx.burst("GrabSpark", position, lerp(G.WorldSparks, t))
		end
	end
	local shake = lerp(G.Shake, t)
	if shake > 0 then
		CameraController.shake(shake)
	end
end

local function step()
	local fill = State.run and State.run.grabFill
	local show = fill ~= nil
	if show ~= ui.root.Visible then
		ui.root.Visible = show
		if show then
			ui.fill.BackgroundColor3 = loopColor(1)
			ui.scale.Scale = 0.6
			tween(ui.scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end
	if show then
		ui.fill.Size = UDim2.fromScale(math.clamp(fill, 0, 1), 1)
	end
end

function GrabBar.create()
	build(UiKit.screen("GrabBar", 3))
	State.GrabFilled:Connect(onFilled)
	RunService.RenderStepped:Connect(step)
end

return GrabBar
