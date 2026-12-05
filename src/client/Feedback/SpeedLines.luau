-- Speed lines (Config/ImpactFx SpeedLines): thin white streaks round the edge of the screen that
-- rush inwards, getting thicker and busier as you close in on your top speed.
-- Past the speed knee (Config/ImpactFx SpeedFeel) they also show however far you are from your top
-- speed, and come LineRate x as thick at full speed feel. Speeds are the HUD's (virtual) speeds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ImpactFx = require(Shared.Config.ImpactFx)
local Vfx = require(Shared.Services.Vfx)
local ImpactRules = require(Shared.Logic.ImpactRules)
local SpeedCurve = require(Shared.Logic.SpeedCurve)
local State = require(script.Parent.Parent.State)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)

local SpeedLines = {}

local S = ImpactFx.SpeedLines
local FEEL = ImpactFx.SpeedFeel
local POOL_SIZE = 48 -- made at the start
local MAX_LINES = 160 -- more are made while the speed feel calls for them, up to this many
local rng = Random.new()
local gui, pool, live = nil, {}, {}
local spawnDebt = 0

local function range(pair)
	return rng:NextNumber(pair[1], pair[2])
end

local function makeLine()
	local line = Instance.new("Frame")
	line.Name = "SpeedLine"
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.BackgroundColor3 = Color3.new(1, 1, 1)
	line.BorderSizePixel = 0
	line.Visible = false
	-- faded at the inner end, solid at the outer end
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.6, 0.2),
		NumberSequenceKeypoint.new(1, 0.6),
	})
	gradient.Parent = line
	line.Parent = gui
	return line
end

local function create()
	gui = Instance.new("ScreenGui")
	gui.Name = "SpeedLines"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = S.DisplayOrder
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _ = 1, POOL_SIZE do
		table.insert(pool, makeLine())
	end
end

local function spawnLine(strength, viewport)
	local frame = table.remove(pool) or (if #live < MAX_LINES then makeLine() else nil)
	if not frame then
		return
	end
	local halfDiagonal = viewport.Magnitude / 2
	local angle = rng:NextNumber(0, math.pi * 2)
	local dir = Vector2.new(math.cos(angle), math.sin(angle))
	frame.Size = UDim2.fromOffset(range(S.Length) * halfDiagonal, range(S.Thickness) * (0.6 + 0.4 * strength))
	frame.Rotation = math.deg(angle) -- the frame's right end (the gradient's solid end) points outwards
	frame.Visible = true
	table.insert(live, {
		frame = frame,
		dir = dir,
		radius = range(S.Radius) * halfDiagonal,
		travel = S.Travel * halfDiagonal,
		age = 0,
		life = range(S.Life),
		opacity = S.Opacity * (0.5 + 0.5 * strength),
	})
end

-- 0..1 how strong the lines are, and how many times MaxRate they spawn at.
local function strength()
	if not Vfx.enabled or not (State.isRiding() or State.phase == "Ragdoll") then
		return 0, 1
	end
	local speed = CameraController.virtualSpeed() -- records are virtual speeds
	local feel = SpeedCurve.feel(speed)
	local power = math.max(ImpactRules.speedLineStrength(speed, State.recordSpeed()), feel * FEEL.LineMinStrength)
	return power, 1 + (FEEL.LineRate - 1) * feel
end

local function step(dt)
	local viewport = workspace.CurrentCamera.ViewportSize
	local centre = viewport / 2
	local power, rate = strength()
	spawnDebt += power * S.MaxRate * rate * dt
	while spawnDebt >= 1 do
		spawnDebt -= 1
		spawnLine(power, viewport)
	end
	if power == 0 then
		spawnDebt = 0
	end
	for i = #live, 1, -1 do
		local line = live[i]
		line.age += dt
		local t = line.age / line.life
		if t >= 1 then
			line.frame.Visible = false
			table.insert(pool, line.frame)
			table.remove(live, i)
		else
			local r = line.radius - line.travel * t
			local pos = centre + line.dir * r
			line.frame.Position = UDim2.fromOffset(pos.X, pos.Y)
			local fade = math.sin(t * math.pi) -- in and out
			line.frame.BackgroundTransparency = 1 - line.opacity * fade
		end
	end
end

function SpeedLines.start()
	create()
	RunService.RenderStepped:Connect(step)
end

return SpeedLines
