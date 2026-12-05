-- The payout's POV replay of the run's hardest hit (Controllers/ImpactRecorder): a little camcorder
-- screen taped to the left of the insurance clipboard, playing the hit on a loop from inside the
-- rider's head while the sheet is open. Hidden when nothing was hit. Overlay: corner brackets, a
-- circle in the middle, a blinking red REC dot, scan lines and a flash at the hit.
-- Tuning in Config/PayoutFx Replay; the scene is built by UI/ReplayScene.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Clip = require(Shared.Config.UiAssets).Clip
local PayoutFx = require(Shared.Config.PayoutFx)
local State = require(script.Parent.Parent.State)
local ImpactRecorder = require(script.Parent.Parent.Controllers.ImpactRecorder)
local UiKit = require(script.Parent.UiKit)
local ReplayScene = require(script.Parent.ReplayScene)

local ReplayWindow = {}

local R = PayoutFx.Replay
local FAR = CFrame.new(0, -1e5, 0) -- where a part waits while it isn't in the shot
local BLACK = Color3.new(0, 0, 0)

local window, viewport, camera, overlay, recDot, flash, band
local session = 0 -- goes up whenever the sheet opens or closes, so an old build or loop stops
local world, loop = nil, nil

local function bar(parent, size, position, anchor, zIndex)
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = R.OverlayColor
	frame.BackgroundTransparency = R.OverlayTransparency
	frame.Size, frame.Position, frame.AnchorPoint = size, position, anchor
	frame.ZIndex = zIndex or 3
	frame.Parent = parent
	return frame
end

-- An L-shaped bracket in one corner of the picture (ax, ay = 0 or 1: which corner).
local function bracket(parent, ax, ay)
	local inset, arm, thick = R.CornerInset, R.CornerArm, R.CornerThickness
	local at = UDim2.new(ax, if ax == 0 then inset else -inset, ay, if ay == 0 then inset else -inset)
	local anchor = Vector2.new(ax, ay)
	bar(parent, UDim2.fromOffset(arm, thick), at, anchor)
	bar(parent, UDim2.fromOffset(thick, arm), at, anchor)
end

local function buildOverlay(parent)
	local frame = Instance.new("Frame")
	frame.Name = "Overlay"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = 2
	frame.Parent = parent

	-- scan lines, and a brighter band rolling down over them
	local height = R.Size.Y - 2 * R.Bezel
	local count = math.floor(height / R.ScanLineGap)
	for i = 0, count - 1 do
		local line = Instance.new("Frame")
		line.BorderSizePixel = 0
		line.BackgroundColor3 = BLACK
		line.BackgroundTransparency = R.ScanLineTransparency
		line.Size = UDim2.new(1, 0, 0, 1)
		line.Position = UDim2.fromScale(0, i / count)
		line.ZIndex = 2
		line.Parent = frame
	end
	band = Instance.new("Frame")
	band.BorderSizePixel = 0
	band.BackgroundColor3 = R.OverlayColor
	band.BackgroundTransparency = R.ScanBand.transparency
	band.Size = UDim2.fromScale(1, R.ScanBand.height)
	band.ZIndex = 2
	band.Parent = frame
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
	fade.Parent = band

	-- corner brackets and the circle in the middle
	for _, corner in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		bracket(frame, corner[1], corner[2])
	end
	local circle = Instance.new("Frame")
	circle.BackgroundTransparency = 1
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Position = UDim2.fromScale(0.5, 0.5)
	circle.Size = UDim2.fromOffset(R.CircleSize, R.CircleSize)
	circle.ZIndex = 3
	circle.Parent = frame
	UiKit.corner(circle, UDim.new(1, 0))
	local ring = UiKit.stroke(circle, R.OverlayColor, R.CornerThickness)
	ring.Transparency = R.OverlayTransparency

	-- REC: a red dot that blinks, and the word
	local inset = R.CornerInset + 8
	recDot = Instance.new("Frame")
	recDot.BorderSizePixel = 0
	recDot.BackgroundColor3 = R.RecColor
	recDot.Size = UDim2.fromOffset(10, 10)
	recDot.Position = UDim2.fromOffset(inset, inset + 2)
	recDot.ZIndex = 3
	recDot.Parent = frame
	UiKit.corner(recDot, UDim.new(1, 0))
	local rec = UiKit.label({ key = "REPLAY_REC", font = "Mono", color = R.OverlayColor, Size = UDim2.fromOffset(40, 14), Position = UDim2.fromOffset(inset + 15, inset), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3, Parent = frame })
	UiKit.fit(rec, 14)
	local title = UiKit.label({ key = "REPLAY_TITLE", font = "Mono", color = R.OverlayColor, Size = UDim2.new(0.6, 0, 0, 14), Position = UDim2.new(1, -inset, 1, -inset), AnchorPoint = Vector2.new(1, 1), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3, Parent = frame })
	title.TextTransparency = R.OverlayTransparency
	UiKit.fit(title, 13)

	-- the flash at the moment of the hit
	flash = Instance.new("Frame")
	flash.BorderSizePixel = 0
	flash.BackgroundColor3 = R.OverlayColor
	flash.BackgroundTransparency = 1
	flash.Size = UDim2.fromScale(1, 1)
	flash.ZIndex = 4
	flash.Parent = frame
	return frame
end

-- The map's own haze colour (Controllers/MapAmbience sets it per map; black in space).
local function skyColor()
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	return if atmosphere then atmosphere.Color else R.Sky
end

-- On narrow screens there isn't room left of the clipboard: slide in until it's on screen.
local function fitOnScreen(token)
	task.delay(0.25, function() -- after the sheet's pop-in (UiKit.pop)
		if session ~= token or not window.Visible then
			return
		end
		window.Position = UDim2.new(0, -R.Gap, 0, R.Top)
		task.wait() -- let the layout catch up
		local gui = window:FindFirstAncestorWhichIsA("LayerCollector")
		local scale = window.AbsoluteSize.X / R.Size.X
		if session ~= token or not gui or scale <= 0 then
			return
		end
		local short = gui.AbsolutePosition.X + R.EdgeMargin - window.AbsolutePosition.X
		if short > 0 then
			window.Position = UDim2.new(0, -R.Gap + short / scale, 0, R.Top)
		end
	end)
end

-- The player: steps the replay on, moving every copy to where its part was, camera in the head.
local function player(replay, parts)
	local frames = replay.frames
	local list, indices, cframes = {}, {}, {}
	for index, part in parts do
		table.insert(list, part)
		table.insert(indices, index)
	end
	local t, k, hold, flashed, blink = 0, 1, 0, false, 0
	local headCFrame = nil
	return function(dt)
		blink += dt
		recDot.Visible = blink % (2 * R.RecBlink) < R.RecBlink
		local band01 = (blink % R.ScanBand.period) / R.ScanBand.period
		band.Position = UDim2.fromScale(0, band01 * (1 + R.ScanBand.height) - R.ScanBand.height)
		if flash.BackgroundTransparency < 1 then
			flash.BackgroundTransparency = math.min(1, flash.BackgroundTransparency + dt * (1 - R.HitFlash) / R.HitFlashTime)
		end
		if hold > 0 then -- holding on the last frame before looping
			hold -= dt
			if hold <= 0 then
				t, k, flashed = 0, 1, false
			end
			return
		end
		t += dt * R.PlaybackSpeed
		if t >= replay.length then
			t, hold = replay.length, R.LoopPause
		end
		while k < #frames - 1 and frames[k + 1].t <= t do
			k += 1
		end
		local a, b = frames[k], frames[k + 1]
		local span = b.t - a.t
		local alpha = if span > 0 then math.clamp((t - a.t) / span, 0, 1) else 1
		for n, index in indices do
			local from, to = a.cf[index], b.cf[index]
			local cf
			if from and to then
				cf = from:Lerp(to, alpha)
			elseif from or to then -- appearing or gone between these two frames
				cf = if alpha < 0.5 then from or to else to or from
			else
				cf = FAR
			end
			cframes[n] = cf
			if index == replay.head then
				headCFrame = cf
			end
		end
		world:BulkMoveTo(list, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		if headCFrame and headCFrame ~= FAR then
			camera.CFrame = headCFrame * R.EyeOffset
		end
		if not flashed and t >= replay.hitAt then
			flashed = true
			if R.HitFlash > 0 then
				flash.BackgroundTransparency = R.HitFlash
			end
		end
	end
end

local function close()
	session += 1
	if loop then
		loop:Disconnect()
		loop = nil
	end
	for _, child in viewport:GetChildren() do
		if child:IsA("WorldModel") then
			child:Destroy()
		end
	end
	world = nil
	flash.BackgroundTransparency = 1
end

local function open()
	close()
	local token = session
	local replay = ImpactRecorder.replay()
	window.Visible = replay ~= nil
	if not replay then
		return
	end
	fitOnScreen(token)
	viewport.BackgroundColor3 = BLACK -- no picture until the scene is ready
	overlay.Visible = false
	task.spawn(function()
		local model = Instance.new("WorldModel")
		model.Parent = viewport
		local ok, parts = pcall(ReplayScene.build, replay, model, function()
			return session == token
		end)
		if not ok then
			warn("[ReplayWindow] couldn't build the replay:", parts)
			if session == token then
				window.Visible = false
			end
		end
		if not ok or session ~= token or not parts then
			model:Destroy()
			return
		end
		world = model
		viewport.BackgroundColor3 = skyColor()
		overlay.Visible = true
		State.PayoutBeat:Fire("rec")
		local step = player(replay, parts)
		step(0)
		loop = RunService.RenderStepped:Connect(step)
	end)
end

-- Builds the window on the clipboard (UI/PayoutSheet's root): it plays whenever the sheet is shown.
function ReplayWindow.create(sheet)
	window = Instance.new("Frame")
	window.Name = "Replay"
	window.BackgroundTransparency = 1
	window.AnchorPoint = Vector2.new(1, 0)
	window.Position = UDim2.new(0, -R.Gap, 0, R.Top)
	window.Size = UDim2.fromOffset(R.Size.X, R.Size.Y)
	window.Visible = false
	window.ZIndex = 5
	window.Parent = sheet
	-- a dark screen with a soft shadow, taped on like the x-ray
	UiKit.shape({ Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(3, 5), BackgroundColor3 = P.ClipInk, BackgroundTransparency = 0.8, corner = UDim.new(0, 12), stroke = false, ZIndex = 5, Parent = window })
	local bezel = UiKit.shape({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = P.ClipInk, corner = UDim.new(0, 12), stroke = false, ZIndex = 6, Parent = window })
	viewport = Instance.new("ViewportFrame")
	viewport.Name = "Screen"
	viewport.BorderSizePixel = 0
	viewport.BackgroundTransparency = 0
	viewport.BackgroundColor3 = BLACK
	viewport.Size = UDim2.new(1, -2 * R.Bezel, 1, -2 * R.Bezel)
	viewport.Position = UDim2.fromOffset(R.Bezel, R.Bezel)
	viewport.Ambient = R.Ambient
	viewport.LightColor = R.LightColor
	viewport.LightDirection = R.LightDirection
	viewport.ZIndex = 7
	viewport.Parent = bezel
	camera = Instance.new("Camera")
	camera.FieldOfView = R.FieldOfView
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	overlay = buildOverlay(viewport)
	local tape = UiKit.image(Clip.maskingTape.image, { Size = UDim2.fromScale(0.34, 1), Position = UDim2.fromScale(0.5, 0), AnchorPoint = Vector2.new(0.5, 0.55), Rotation = -3, ZIndex = 9, Parent = window })
	local tapeShape = Instance.new("UIAspectRatioConstraint")
	tapeShape.AspectRatio = Clip.maskingTape.aspect
	tapeShape.Parent = tape

	sheet:GetPropertyChangedSignal("Visible"):Connect(function()
		if sheet.Visible then
			open()
		else
			close()
			window.Visible = false
		end
	end)
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		if window.Visible then
			fitOnScreen(session)
		end
	end)
end

return ReplayWindow
