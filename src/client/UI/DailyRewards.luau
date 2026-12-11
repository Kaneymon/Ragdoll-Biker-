-- Playtime rewards (Config/DailyRewards, Services/DailyRewardService).
--   The box: a dark kit plate on the right of the screen with a clock and, under it, the timer that
--   matters most ("Ready!" when a reward can be claimed, else the next reward's countdown, else the
--   time until everything resets). A red badge in its top-right corner counts the rewards ready to
--   claim. Shown wherever the left-hand menu shows (not mid-run, not at the daily event).
--   The window (click the box): REWARDS, a grid of the rewards, each its icon as a black silhouette
--   with a white countdown over it until it's ready ("Ready!", in colour, click to claim), then
--   "Claimed!". Under the grid: "Get FREE rewards for playing!" and how many are claimed.
--   The reward popup: claiming pops the reward's icon up over spinning rays, with what you got
--   and an OK button.
-- Icons are the GUI kit's (UiKit.icon names in Config/DailyRewards); "clock" is drawn from frames
-- (the kit has no clock picture yet).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local DailyConfig = require(Shared.Config.DailyRewards)
local DailyRewards = require(Shared.Logic.DailyRewards)
local Location = require(Shared.Logic.Location)
local Localize = require(Shared.Services.Localize)
local Sfx = require(Shared.Services.Sfx)
local Net = require(Shared.Net)
local Kit = require(Shared.Config.UiAssets).V3
local State = require(script.Parent.Parent.State)
local UiKit = require(script.Parent.UiKit)
local Window = require(script.Parent.Window)

local DailyRewardsUi = {}

local A = DailyConfig.attributes
local TICK = 0.25
local BOX = Vector2.new(124, 132) -- the HUD box
local BADGE = 38
local COLUMNS = 3
local TILE = 150 -- grid cell height (icon + name)
local ICON = 104
local SILHOUETTE = Color3.fromRGB(24, 26, 32)
local POPUP_ORDER = 26 -- over the windows (10), the payout sheet (20) and the toasts (25)
local LOBBY_PHASES = { Ready = true, Riding = true, Air = true } -- where the menu shows (UI/Hud)

local player = Players.LocalPlayer
local box, boxTimer, badge, badgeText, boxHands
local window
local tiles = {} -- id -> { icon (the icon or clock frame), label, button, name }
local footerCount, footerResets
local popup
local pending = false

-- Clock --------------------------------------------------------------------------------------
-- A round face with a rim, four ticks and two hands. Returns the frame and its hands { hour, minute }.
local function clock(props, face, ink)
	local frame = UiKit.shape({ BackgroundColor3 = face, corner = UDim.new(0.5, 0), strokeColor = ink, strokeThickness = 4 })
	for k, v in props do
		frame[k] = v
	end
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = frame
	for i = 0, 3 do
		local tick = Instance.new("Frame")
		tick.BorderSizePixel = 0
		tick.BackgroundColor3 = ink
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		local angle = math.rad(i * 90)
		tick.Position = UDim2.fromScale(0.5 + math.sin(angle) * 0.36, 0.5 - math.cos(angle) * 0.36)
		tick.Size = if i % 2 == 0 then UDim2.fromScale(0.07, 0.16) else UDim2.fromScale(0.16, 0.07)
		UiKit.corner(tick, UDim.new(0.5, 0))
		tick.Parent = frame
	end
	local function hand(length, width)
		local pivot = Instance.new("Frame")
		pivot.BackgroundTransparency = 1
		pivot.AnchorPoint = Vector2.new(0.5, 0.5)
		pivot.Position = UDim2.fromScale(0.5, 0.5)
		pivot.Size = UDim2.fromScale(1, 1)
		pivot.Parent = frame
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = ink
		bar.AnchorPoint = Vector2.new(0.5, 1)
		bar.Position = UDim2.fromScale(0.5, 0.53)
		bar.Size = UDim2.fromScale(width, length)
		UiKit.corner(bar, UDim.new(0.5, 0))
		bar.Parent = pivot
		return pivot
	end
	local hands = { hour = hand(0.24, 0.09), minute = hand(0.34, 0.07) }
	hands.hour.Rotation, hands.minute.Rotation = 300, 0
	local dot = Instance.new("Frame")
	dot.BorderSizePixel = 0
	dot.BackgroundColor3 = ink
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromScale(0.14, 0.14)
	UiKit.corner(dot, UDim.new(0.5, 0))
	dot.Parent = frame
	return frame, hands
end

-- A reward's picture: the kit icon, or the drawn clock. silhouette = all black.
local function rewardIcon(def, props, silhouette)
	if def.icon == "clock" then
		local frame = clock(props, if silhouette then SILHOUETTE else P.KitLight, if silhouette then SILHOUETTE else P.KitEdge)
		return frame
	end
	local icon = UiKit.icon(def.icon, props)
	icon.ImageColor3 = if silhouette then SILHOUETTE else Color3.new(1, 1, 1)
	return icon
end

-- State ----------------------------------------------------------------------------------------
-- Seconds played today and the claimed list (nil before the server has sent them).
local function progress()
	local start = player:GetAttribute(A.start)
	if type(start) ~= "number" or not State.profile then
		return nil, nil
	end
	local daily = State.profile.daily
	local day = player:GetAttribute(A.day)
	local claimed = if type(daily) == "table" and daily.day == day then daily.claimed else {}
	return workspace:GetServerTimeNow() - start, claimed
end

local function shown(): boolean
	if not State.profile or State.location() == Location.EVENT then
		return false
	end
	return State.phase == "Ready" or (State.location() == Location.LOBBY and LOBBY_PHASES[State.phase] == true)
end

-- Popup ------------------------------------------------------------------------------------------
local function buildPopup()
	local gui = UiKit.screen("RewardPopup", POPUP_ORDER)
	local dim = Instance.new("TextButton") -- swallows clicks behind it
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.Size = UDim2.fromScale(1, 1)
	dim.Visible = false
	dim.Parent = gui
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(520, 520)
	holder.Parent = dim
	-- spinning rays: a big kit star behind the icon, turning slowly
	local rays = UiKit.icon("star", { Size = UDim2.fromOffset(360, 360), Position = UDim2.fromScale(0.5, 0.36), AnchorPoint = Vector2.new(0.5, 0.5), ImageTransparency = 0.35, Parent = holder })
	rays.ImageColor3 = P.Sun
	local title = UiKit.caption({ key = "DR_POPUP_TITLE", style = "Title", color = P.Sun, Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromScale(0.5, 0), AnchorPoint = Vector2.new(0.5, 0), Parent = holder })
	UiKit.fit(title, 48)
	local what = UiKit.caption({ text = "", style = "Heading", color = P.KitLight, Size = UDim2.new(1, 0, 0, 44), Position = UDim2.new(0.5, 0, 0, 350), AnchorPoint = Vector2.new(0.5, 0), Parent = holder })
	UiKit.fit(what, 34)
	local slot = Instance.new("Frame")
	slot.BackgroundTransparency = 1
	slot.AnchorPoint = Vector2.new(0.5, 0.5)
	slot.Position = UDim2.fromScale(0.5, 0.36)
	slot.Size = UDim2.fromOffset(170, 170)
	slot.Parent = holder
	local spin = nil
	local function hide()
		dim.Visible = false
		if spin then
			spin:Disconnect()
			spin = nil
		end
	end
	UiKit.button({ key = "DR_OK", color = P.Money, style = "Title", Size = UDim2.fromOffset(220, 70), Position = UDim2.new(0.5, 0, 0, 420), AnchorPoint = Vector2.new(0.5, 0), Parent = holder, onClick = hide })
	popup = {
		show = function(def, text)
			UiKit.clear(slot)
			rewardIcon(def, { Size = UDim2.fromScale(1, 1), Parent = slot }, false)
			what.Text = text
			dim.Visible = true
			UiKit.pop(holder)
			-- the icon bursts in from small with a twist, then the rays keep turning until OK
			local scale = slot:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", slot)
			scale.Scale = 0.1
			slot.Rotation = -25
			TweenService:Create(scale, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			TweenService:Create(slot, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
			if not spin then
				spin = RunService.RenderStepped:Connect(function(dt)
					rays.Rotation = (rays.Rotation + 25 * dt) % 360
				end)
			end
			pcall(Sfx.play, "Purchase")
		end,
	}
end

-- Claiming ---------------------------------------------------------------------------------------
local function claim(def)
	if pending then
		return
	end
	pending = true
	task.spawn(function()
		local ok, done, noteKey, a1, a2 = pcall(function()
			return Net.func("ClaimDailyReward"):InvokeServer(def.id)
		end)
		pending = false
		if not ok then
			return
		end
		if done then
			popup.show(def, Localize.get(noteKey, a1, a2))
		elseif noteKey then
			State.Notify:Fire(noteKey)
		end
	end)
end

-- Window -----------------------------------------------------------------------------------------
local function render(win)
	table.clear(tiles)
	local body = win.body
	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, 0, 0, math.ceil(#DailyRewards.list() / COLUMNS) * (TILE + 12))
	grid.LayoutOrder = 1
	grid.Parent = body
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(1 / COLUMNS, -12, 0, TILE)
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	local _, claimed = progress()
	for i, def in DailyRewards.list() do
		local cell = Instance.new("ImageButton")
		cell.BackgroundTransparency = 1
		cell.Image = ""
		cell.AutoButtonColor = false
		cell.LayoutOrder = i
		cell.Parent = grid
		local ready = false
		local played = progress()
		if played then
			ready = (DailyRewards.state(def, claimed, played)) ~= "waiting"
		end
		local icon = rewardIcon(def, { Size = UDim2.fromOffset(ICON, ICON), Position = UDim2.new(0.5, 0, 0, 4), AnchorPoint = Vector2.new(0.5, 0), Parent = cell }, not ready)
		local label = UiKit.label({ text = "", style = "Heading", font = "Title", color = Color3.new(1, 1, 1), outline = P.KitEdge, outlineThickness = 2.5, Size = UDim2.fromOffset(ICON + 40, 40), Position = UDim2.new(0.5, 0, 0, 4 + ICON / 2), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3, Parent = cell })
		UiKit.fit(label, 30)
		local name = UiKit.label({ key = def.nameKey, style = "Small", font = "Title", color = P.KitText, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0.5, 0, 0, ICON + 12), AnchorPoint = Vector2.new(0.5, 0), Parent = cell })
		UiKit.fit(name, 20)
		cell.MouseButton1Click:Connect(function()
			local p, c = progress()
			if not p then
				return
			end
			local state = DailyRewards.state(def, c, p)
			if state == "ready" then
				claim(def)
			else
				State.Notify:Fire(if state == "claimed" then "NOTE_DAILY_CLAIMED" else "NOTE_DAILY_NOT_YET")
			end
		end)
		tiles[def.id] = { icon = icon, label = label, silhouette = not ready, cell = cell, def = def }
	end
	local footer = Instance.new("Frame")
	footer.BackgroundTransparency = 1
	footer.Size = UDim2.new(1, 0, 0, 96)
	footer.LayoutOrder = 2
	footer.Parent = body
	local free = UiKit.label({ key = "DR_FOOTER", style = "Heading", font = "Title", color = P.Sun, outline = P.KitEdge, outlineThickness = 2, Size = UDim2.new(1, 0, 0, 38), Parent = footer })
	UiKit.fit(free, 32)
	footerCount = UiKit.label({ text = "", style = "Body", font = "Title", color = P.Money, outline = P.KitEdge, outlineThickness = 1.5, Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 40), Parent = footer })
	UiKit.fit(footerCount, 24)
	footerResets = UiKit.label({ text = "", style = "Small", font = "Title", color = P.KitText, Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 70), Parent = footer })
	UiKit.fit(footerResets, 18)
end

-- Every tick: the box's timer and badge, the window's tiles and footer.
local function refresh()
	box.Visible = shown()
	local played, claimed = progress()
	if not played then
		box.Visible = false
		return
	end
	local now = workspace:GetServerTimeNow()
	local ready, done, soonest = 0, 0, math.huge
	local total = #DailyRewards.list()
	for _, def in DailyRewards.list() do
		local state, left = DailyRewards.state(def, claimed, played)
		if state == "ready" then
			ready += 1
		elseif state == "claimed" then
			done += 1
		else
			soonest = math.min(soonest, left)
		end
		local tile = tiles[def.id]
		if tile and tile.cell.Parent then
			local silhouette = state == "waiting"
			if silhouette ~= tile.silhouette then
				window:refresh() -- redraw the icons in colour (or black)
				return
			end
			tile.label.Text = if state == "ready" then Localize.get("DR_READY") elseif state == "claimed" then Localize.get("DR_CLAIMED") else DailyRewards.clock(left)
			tile.label.TextColor3 = if state == "claimed" then P.Money else Color3.new(1, 1, 1)
			if tile.icon:IsA("ImageLabel") then
				tile.icon.ImageTransparency = if state == "claimed" then 0.45 else 0
			end
		end
	end
	local resetsIn = DailyRewards.dayEnd(now) - now
	badge.Visible = ready > 0
	badgeText.Text = tostring(ready)
	boxTimer.Text = if ready > 0 then Localize.get("DR_READY") elseif soonest < math.huge then DailyRewards.clock(soonest) else DailyRewards.clock(resetsIn)
	boxTimer.TextColor3 = if ready > 0 then P.Sun else P.KitLight
	if footerCount and footerCount.Parent then
		footerCount.Text = Localize.get("DR_COUNT", done, total)
		footerResets.Text = Localize.get("DR_RESETS", DailyRewards.clock(resetsIn))
	end
	-- the box's clock ticks round with the real time
	local t = os.time() % 43200
	boxHands.minute.Rotation = (t % 3600) / 3600 * 360
	boxHands.hour.Rotation = t / 43200 * 360
end

local function buildBox()
	local gui = UiKit.screen("DailyRewards", 2)
	box = UiKit.sliced(Kit.plate, 0.5, { Name = "DailyRewardsBox", Size = UDim2.fromOffset(BOX.X, BOX.Y), Position = UDim2.new(1, -16, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Visible = false, Parent = gui }, "ImageButton") -- the kit's dark plate, as a button
	local face
	face, boxHands = clock({ Size = UDim2.fromOffset(70, 70), Position = UDim2.new(0.5, 0, 0, 12), AnchorPoint = Vector2.new(0.5, 0) }, P.KitLight, P.KitEdge)
	face.Parent = box
	boxTimer = UiKit.label({ text = "", style = "Body", font = "Title", color = P.KitLight, outline = P.KitEdge, outlineThickness = 1.5, Size = UDim2.new(1, -16, 0, 30), Position = UDim2.new(0.5, 0, 0, 88), AnchorPoint = Vector2.new(0.5, 0), Parent = box })
	UiKit.fit(boxTimer, 24)
	badge = UiKit.shape({ BackgroundColor3 = Color3.fromRGB(230, 40, 45), corner = UDim.new(0.5, 0), strokeColor = Color3.new(1, 1, 1), strokeThickness = 3, Size = UDim2.fromOffset(BADGE, BADGE), Position = UDim2.new(1, 8, 0, -8), AnchorPoint = Vector2.new(1, 0), ZIndex = 4, Visible = false, Parent = box })
	badgeText = UiKit.label({ text = "0", style = "Body", font = "Title", color = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = badge })
	UiKit.fit(badgeText, 24)
	box.MouseButton1Click:Connect(function()
		pcall(Sfx.play, "Click")
		window:toggle()
	end)
end

function DailyRewardsUi.create()
	window = Window.new({ titleKey = "DR_TITLE", render = render })
	buildBox()
	buildPopup()
	State.ProfileChanged:Connect(function()
		window:refresh()
	end)
	State.PhaseChanged:Connect(refresh)
	task.spawn(function()
		while true do
			local ok, err = pcall(refresh)
			if not ok then
				warn("[DailyRewards]", err)
			end
			task.wait(TICK)
		end
	end)
end

return DailyRewardsUi
