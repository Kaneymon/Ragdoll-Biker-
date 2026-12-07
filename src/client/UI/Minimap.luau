-- Live minimap down the left side of the screen (Config/Minimap): everyone riding the same map as
-- you, placed by how far down the ramp (orange, at the bottom) and landing slope (green, the rest)
-- they are, climbing the track as they go (the start of the ramp is at the bottom),
-- each with their avatar headshot and the payout their run would make right now counting up under
-- it. The point: you see how far and fast others get and how much they earn.
-- Reads the RunMap / RunProgress / RunEarnings player attributes the server publishes
-- (Services/MinimapService), so riders streamed out of view (StreamingEnabled) still show.
-- Slides right of the left menu (Hud's "Menu" frame) while that shows.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local M = require(Shared.Config.Minimap)
local Format = require(Shared.Util.Format)
local Localize = require(Shared.Services.Localize)
local Location = require(Shared.Logic.Location)
local Progression = require(Shared.Logic.Progression)
local State = require(script.Parent.Parent.State)
local UiKit = require(script.Parent.UiKit)
local Headshot = require(script.Parent.Headshot)

local Minimap = {}

local A = M.attributes
local TRACK_LEFT = 6
local TRACK_TOP = M.titleHeight + 10
local MARKER_LEFT = TRACK_LEFT + M.trackWidth + 14 -- first lane's left edge
local WIDTH = MARKER_LEFT + M.lanes * M.laneWidth + 20

local localPlayer = Players.LocalPlayer
local root, title, menu
local markers = {} -- Player -> { frame, face, money, tick, size, x, y, shown, text }
local rootX = M.edge
local titleMap = nil

-- Hud's left menu is showing (fallback if it can't be found: when Hud would show it).
local function menuShowing()
	if menu then
		return menu.Visible
	end
	return State.phase == "Ready" or State.location() == Location.LOBBY
end

local function buildTrack()
	local track = UiKit.shape({ Name = "Track", Size = UDim2.fromOffset(M.trackWidth, M.trackHeight), Position = UDim2.fromOffset(TRACK_LEFT, TRACK_TOP), BackgroundColor3 = P.KitTrack, strokeColor = P.KitEdge, strokeThickness = 2, corner = UDim.new(0, 4), Parent = root })
	-- riders go up the track: the ramp at the bottom, the landing slope above it
	UiKit.shape({ Name = "Ramp", Size = UDim2.fromScale(1, M.rampShare), Position = UDim2.fromScale(0, 1 - M.rampShare), BackgroundColor3 = P.KitFill, stroke = false, corner = UDim.new(0, 4), Parent = track })
	UiKit.shape({ Name = "Landing", Size = UDim2.fromScale(1, 1 - M.rampShare), BackgroundColor3 = P.Money, stroke = false, corner = UDim.new(0, 4), Parent = track })
	-- a notch at the kicker lip, where the ramp ends and the flight begins
	UiKit.shape({ Name = "Lip", Size = UDim2.new(1, 12, 0, 5), Position = UDim2.fromScale(0.5, 1 - M.rampShare), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = P.KitLight, strokeColor = P.KitEdge, strokeThickness = 1, corner = UDim.new(0, 2), ZIndex = 2, Parent = track })
end

local function newMarker(rider)
	local own = rider == localPlayer
	local size = if own then M.ownHeadshot else M.headshot
	local frame = Instance.new("Frame")
	frame.Name = rider.Name
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Size = UDim2.fromOffset(size, size)
	frame.ZIndex = if own then 3 else 2 -- your own marker draws over the others
	frame.Parent = root
	-- a short line back to the exact spot on the track (markers in other lanes sit further out)
	local tick = Instance.new("Frame")
	tick.Name = "Tick"
	tick.BorderSizePixel = 0
	tick.BackgroundColor3 = if own then P.Sun else P.KitLight
	tick.AnchorPoint = Vector2.new(1, 0.5)
	tick.Position = UDim2.fromScale(0, 0.5)
	tick.Size = UDim2.fromOffset(0, 2)
	tick.Parent = frame
	local face = UiKit.image("", { Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = P.KitTrack, Parent = frame })
	UiKit.corner(face, UDim.new(0.5, 0))
	UiKit.stroke(face, if own then P.Sun else P.KitLight, if own then 3 else 2)
	Headshot.apply(face, rider.UserId)
	local money = UiKit.label({ text = "", style = "Small", font = "Title", color = P.KitMoney, outline = P.KitMoneyEdge, outlineThickness = 1.5, Name = "Earnings", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 1), Size = UDim2.fromOffset(M.laneWidth + 14, 20), Visible = false, Parent = frame })
	UiKit.fit(money, 18)
	return { frame = frame, face = face, money = money, tick = tick, size = size, x = nil, y = nil, shown = 0, text = "" }
end

-- The first lane (left to right) with room at height y; riders come in top-to-bottom order (furthest
-- along first).
local function pickLane(laneY, y)
	local best, bestGap = 0, -math.huge
	for lane = 0, M.lanes - 1 do
		local last = laneY[lane]
		if last == nil or y - last >= M.minGap then
			return lane
		end
		if y - last > bestGap then
			best, bestGap = lane, y - last
		end
	end
	return best
end

local function number(rider, name)
	local value = rider:GetAttribute(name)
	return if type(value) == "number" and value == value then value else 0
end

-- Earnings count up towards the server's number; a new run (lower number) starts again at once.
local function countUp(marker, target, dt)
	if target < marker.shown then
		marker.shown = target
	else
		local k = 1 - math.exp(-3 * dt / M.countUp)
		marker.shown = if target - marker.shown < 1 then target else marker.shown + (target - marker.shown) * k
	end
	local text = Format.money(marker.shown)
	if text ~= marker.text then
		marker.text = text
		marker.money.Text = text
	end
	marker.money.Visible = marker.shown >= 1
end

local function step(dt)
	local profile = State.profile
	local mapId = profile and profile.maps.selected
	local show = mapId ~= nil and (M.showInLobby or State.location() ~= Location.LOBBY)
	local riders = {}
	if show then
		for _, rider in Players:GetPlayers() do
			if rider:GetAttribute(A.map) == mapId then
				table.insert(riders, { player = rider, progress = math.clamp(number(rider, A.progress), 0, 1) })
			end
		end
	end
	local onMap = {}
	for _, entry in riders do
		onMap[entry.player] = true
	end
	for rider, marker in markers do
		if not onMap[rider] then
			marker.frame:Destroy()
			markers[rider] = nil
		end
	end
	root.Visible = #riders > 0
	if #riders == 0 then
		return
	end

	if mapId ~= titleMap then
		titleMap = mapId
		local map = Progression.map(mapId)
		UiKit.setText(title, "MINIMAP_TITLE", if map then Localize.get(map.nameKey) else mapId)
	end
	local glide = 1 - math.exp(-M.follow * dt)
	rootX += ((if menuShowing() then M.besideMenu else M.edge) - rootX) * glide
	root.Position = UDim2.fromOffset(rootX, M.top)

	table.sort(riders, function(a, b)
		return a.progress > b.progress -- top of the track (furthest along) first
	end)
	local laneY = {}
	for _, entry in riders do
		local marker = markers[entry.player]
		if not marker then
			marker = newMarker(entry.player)
			markers[entry.player] = marker
		end
		local y = TRACK_TOP + (1 - entry.progress) * M.trackHeight
		local lane = pickLane(laneY, y)
		laneY[lane] = y
		local x = MARKER_LEFT + lane * M.laneWidth + (M.laneWidth - marker.size) / 2
		marker.x = if marker.x then marker.x + (x - marker.x) * glide else x
		marker.y = if marker.y then marker.y + (y - marker.y) * glide else y
		marker.frame.Position = UDim2.fromOffset(marker.x, marker.y)
		marker.tick.Size = UDim2.fromOffset(math.max(0, marker.x - (TRACK_LEFT + M.trackWidth)), 2)
		countUp(marker, number(entry.player, A.earnings), dt)
	end
end

function Minimap.create()
	local gui = UiKit.screen("Minimap", 2)
	root = Instance.new("Frame")
	root.Name = "Minimap"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(WIDTH, TRACK_TOP + M.trackHeight + M.ownHeadshot)
	root.Position = UDim2.fromOffset(rootX, M.top)
	root.Visible = false
	root.Parent = gui
	title = UiKit.caption({ text = "", style = "Body", Size = UDim2.fromOffset(WIDTH, M.titleHeight), TextXAlignment = Enum.TextXAlignment.Left, Parent = root })
	UiKit.fit(title, 24)
	buildTrack()
	local hud = localPlayer:WaitForChild("PlayerGui"):FindFirstChild("Hud")
	menu = hud and hud:FindFirstChild("Menu")
	RunService.RenderStepped:Connect(step)
end

return Minimap
