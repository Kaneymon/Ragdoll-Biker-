-- Playtime rewards (Config/DailyRewards, Services/DailyRewardService).
--   The box: a dark kit plate on the right of the screen with a clock and, under it, the timer that
--   matters most ("Ready!" when a reward can be claimed, else the next reward's countdown, else the
--   time until everything resets). A red badge in its top-right corner counts the rewards ready to
--   claim. Shown wherever the left-hand menu shows (not mid-run, not at the daily event).
--   The window (click the box): REWARDS, sized to its content: in the kit frame, a 3x2 grid of gift
--   boxes, each with a white outlined countdown over it ("9m 53s") until it's
--   ready ("Ready!", click to claim), then "Claimed!" over a faded gift. Under the grid: "Get FREE
--   rewards for playing!" and how many are claimed. No reward names: the gift is the surprise.
--   The reward popup: claiming blurs the world and reveals the icon in a 360 sunbeam glow, with what you got
--   and an OK button (also A / Cross on a gamepad, Enter on a keyboard).
-- The gifts (assets/ui/v3/gift_*.png) are drawn by tools/ui_gift.py; the clock is
-- assets/ui/v3/icon_clock.png, drawn by tools/ui_icon_clock.py in the kit's style.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local ContentProvider = game:GetService("ContentProvider")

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
local Input = require(script.Parent.Parent.Controllers.Input)

local DailyRewardsUi = {}

local A = DailyConfig.attributes
local TICK = 0.25
local BOX = Vector2.new(124, 132) -- the HUD box
local BADGE = 38
local COLUMNS = 3
local TILE = 168 -- grid cell height (the gift, its timer over it)
local ICON = 164 -- gift size
local GAP = 14 -- between cells
local WINDOW = UDim2.fromOffset(700, 545) -- sized to the grid and footer
local TIMER_SIZE = 36 -- the gift timers' text
local CLAIMED_FADE = 0.45 -- a claimed gift's transparency
local POPUP_ORDER = 35 -- over everything: windows (10), payout (20), toasts (25), the "press W" prompt (30)
-- The reward reveal: a 360 sunbeam glow that pops in (flash, glow, beams), then the icon.
local REVEAL = {
	blur = 18, -- BlurEffect size on the world behind
	glow = 560, beams = 660, -- sizes (pixels, before the screen's UI scale)
	beamSpin = 14, -- degrees a second (the second, fainter layer turns the other way)
	popIn = TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	fade = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	flash = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	iconDelay = 0.15, -- the icon pops in just after the light
}
local OK_ACTION = "RewardPopupOk"
local OK_KEYS = { Enum.KeyCode.ButtonA, Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter } -- Xbox A = PlayStation Cross
local LOBBY_PHASES = { Ready = true, Riding = true, Air = true } -- where the menu shows (UI/Hud)

local player = Players.LocalPlayer
local box, boxTimer, badge, badgeText
local window
local tiles = {} -- id -> { icon, label, cell, def }
local footerCount
local popup
local pending = false

-- A reward's picture: its gift box.
local function giftImage(def, props)
	return UiKit.image(Kit.gifts[def.gift] or Kit.gifts.red, props)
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
-- Scales a GuiObject in with a UIScale tween from `from`.
local function popScale(guiObject, from, info)
	local scale = guiObject:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", guiObject)
	scale.Scale = from
	TweenService:Create(scale, info, { Scale = 1 }):Play()
end

local function buildPopup()
	local gui = UiKit.screen("RewardPopup", POPUP_ORDER)
	gui.ScreenInsets = Enum.ScreenInsets.None -- the dim covers the whole screen, top bar included
	local dim = Instance.new("TextButton") -- swallows clicks behind it
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.3 -- (the world behind is blurred too; this quiets the HUD, which blur skips)
	dim.Size = UDim2.fromScale(1, 1)
	dim.Visible = false
	dim.Parent = gui
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(700, 700)
	holder.Parent = dim
	local centre = UDim2.fromScale(0.5, 0.4)
	local function layer(asset, size, color, z)
		return UiKit.image(asset, { Size = UDim2.fromOffset(size, size), Position = centre, AnchorPoint = Vector2.new(0.5, 0.5), ImageColor3 = color, ZIndex = z, Parent = holder })
	end
	-- 360 sunbeam glow: a warm halo, two layers of beams turning opposite ways, a white flash
	local glow = layer(Kit.glow, REVEAL.glow, P.Sun, 1)
	local beams = layer(Kit.rays, REVEAL.beams, P.Sun, 2)
	local beams2 = layer(Kit.rays, REVEAL.beams * 0.8, Color3.fromRGB(255, 245, 200), 2)
	beams2.Rotation = 360 / 32 -- between the first layer's beams
	local flash = layer(Kit.glow, REVEAL.glow * 0.7, Color3.new(1, 1, 1), 3)
	local title = UiKit.caption({ key = "DR_POPUP_TITLE", style = "Huge", color = P.Sun, Size = UDim2.new(1, 0, 0, 76), Position = UDim2.fromScale(0.5, 0), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 5, Parent = holder })
	UiKit.fit(title, 68)
	local what = UiKit.caption({ text = "", style = "Title", color = P.KitLight, Size = UDim2.new(1, 0, 0, 60), Position = UDim2.new(0.5, 0, 0, 480), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 5, Parent = holder })
	UiKit.fit(what, 52)
	local slot = Instance.new("Frame")
	slot.BackgroundTransparency = 1
	slot.AnchorPoint = Vector2.new(0.5, 0.5)
	slot.Position = centre
	slot.Size = UDim2.fromOffset(250, 250)
	slot.ZIndex = 4
	slot.Parent = holder

	local blur, spin, reopen = nil, nil, false
	local ok -- the OK button
	local function hide()
		if not dim.Visible then
			return
		end
		dim.Visible = false
		ContextActionService:UnbindAction(OK_ACTION)
		if spin then
			spin:Disconnect()
			spin = nil
		end
		if blur then
			local fading = blur
			blur = nil
			local tween = TweenService:Create(fading, REVEAL.fade, { Size = 0 })
			tween.Completed:Connect(function()
				fading:Destroy()
			end)
			tween:Play()
		end
		if reopen and shown() then
			window:open() -- back to the rewards, now showing it claimed
		end
	end
	ok = UiKit.button({ key = "DR_OK", color = P.Money, style = "Title", Size = UDim2.fromOffset(260, 84), Position = UDim2.new(0.5, 0, 0, 560), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 5, Parent = holder, onClick = hide })
	-- the pad's A / Cross glyph on the OK button's left end, shown when playing on a gamepad
	local glyph = UiKit.image("", { Name = "PadGlyph", Size = UDim2.fromOffset(46, 46), Position = UDim2.new(0, -12, 0.5, 0), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 6, Visible = false, Parent = ok })
	local function showGlyph()
		local okImage, image = pcall(UserInputService.GetImageForKeyCode, UserInputService, Enum.KeyCode.ButtonA)
		glyph.Image = if okImage and type(image) == "string" then image else ""
		glyph.Visible = Input.device() == "console" and glyph.Image ~= ""
	end

	-- Warm the reveal up at start: load its images (glow, beams, OK flag, the gifts), then draw it
	-- once, tiny and see-through, so they're on the GPU. Shown cold, the glow, beams and OK button
	-- arrived half a second after the gift.
	task.spawn(function()
		local preload = { gui }
		for _, asset in Kit.gifts do
			table.insert(preload, asset)
		end
		pcall(ContentProvider.PreloadAsync, ContentProvider, preload)
		if dim.Visible then
			return
		end
		local warm = {}
		for _, gift in Kit.gifts do
			table.insert(warm, UiKit.image(gift, { Size = UDim2.fromOffset(64, 64), Position = centre, AnchorPoint = Vector2.new(0.5, 0.5), Parent = holder }))
		end
		local scale = holder:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", holder)
		scale.Scale = 0.02
		dim.BackgroundTransparency = 1
		dim.Interactable = false
		dim.Visible = true
		task.wait(1)
		for _, image in warm do
			image:Destroy()
		end
		if dim.Interactable == false then -- (not shown for real meanwhile)
			dim.Visible = false
			dim.Interactable = true
			dim.BackgroundTransparency = 0.3
			scale.Scale = 1
		end
	end)

	popup = {
		show = function(def, text)
			UiKit.clear(slot)
			giftImage(def, { Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = slot })
			dim.Interactable = true
			dim.BackgroundTransparency = 0.3
			what.Text = text
			-- the window steps aside (UI isn't blurred, so it would fight the reveal); back after OK
			reopen = window.root.Visible
			if reopen then
				window:close()
			end
			dim.Visible = true
			showGlyph()
			-- blur the world behind
			if not blur then
				blur = Instance.new("BlurEffect")
				blur.Name = "RewardPopupBlur"
				blur.Size = 0
				blur.Parent = Lighting
			end
			TweenService:Create(blur, REVEAL.fade, { Size = REVEAL.blur }):Play()
			-- the reveal: flash and glow burst out, the beams swell in, then the icon pops with a twist
			flash.ImageTransparency = 0
			popScale(flash, 0.2, REVEAL.flash)
			TweenService:Create(flash, REVEAL.flash, { ImageTransparency = 1 }):Play()
			popScale(glow, 0, REVEAL.popIn)
			for _, layerImage in { beams, beams2 } do
				layerImage.ImageTransparency = 1
				popScale(layerImage, 0.3, REVEAL.popIn)
				TweenService:Create(layerImage, REVEAL.fade, { ImageTransparency = if layerImage == beams then 0 else 0.45 }):Play()
			end
			slot.Visible = false
			task.delay(REVEAL.iconDelay, function()
				slot.Visible = true
				slot.Rotation = -25
				popScale(slot, 0.1, REVEAL.popIn)
				TweenService:Create(slot, REVEAL.popIn, { Rotation = 0 }):Play()
			end)
			popScale(holder, 0.85, REVEAL.popIn)
			if not spin then
				spin = RunService.RenderStepped:Connect(function(dt)
					beams.Rotation = (beams.Rotation + REVEAL.beamSpin * dt) % 360
					beams2.Rotation = (beams2.Rotation - REVEAL.beamSpin * 0.6 * dt) % 360
				end)
			end
			-- A / Cross / Enter closes it; sinks the press so the bike doesn't hop
			ContextActionService:BindActionAtPriority(OK_ACTION, function(_, inputState)
				if inputState == Enum.UserInputState.Begin then
					pcall(Sfx.play, "Click")
					hide()
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value + 100, table.unpack(OK_KEYS))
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
	-- one centred row of COLUMNS cells per line (a short last row sits in the middle)
	local rows = {}
	local function rowFor(i)
		local r = (i - 1) // COLUMNS + 1
		if not rows[r] then
			local row = Instance.new("Frame")
			row.BackgroundTransparency = 1
			row.Size = UDim2.new(1, 0, 0, TILE)
			row.LayoutOrder = r
			row.Parent = body
			local layout = UiKit.listLayout(row, Enum.FillDirection.Horizontal, GAP)
			layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			rows[r] = row
		end
		return rows[r]
	end
	for i, def in DailyRewards.list() do
		local cell = Instance.new("ImageButton")
		cell.BackgroundTransparency = 1
		cell.Image = ""
		cell.AutoButtonColor = false
		cell.Size = UDim2.new(1 / COLUMNS, -GAP, 1, 0)
		cell.LayoutOrder = i
		cell.Parent = rowFor(i)
		local icon = giftImage(def, { Size = UDim2.fromOffset(ICON, ICON), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = cell })
		-- the timer sits on the gift's lower middle, white with a thick black outline
		local label = UiKit.label({ text = "", style = "Heading", font = "Clip", color = Color3.new(1, 1, 1), outline = Color3.new(0, 0, 0), outlineThickness = 3.5, Size = UDim2.fromOffset(ICON + 30, TIMER_SIZE + 8), Position = UDim2.new(0.5, 0, 0.5, 26), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3, Parent = cell })
		UiKit.fit(label, TIMER_SIZE)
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
		tiles[def.id] = { icon = icon, label = label, cell = cell, def = def }
	end
	local footer = Instance.new("Frame")
	footer.BackgroundTransparency = 1
	footer.Size = UDim2.new(1, 0, 0, 70)
	footer.LayoutOrder = 100
	footer.Parent = body
	local free = UiKit.label({ key = "DR_FOOTER", style = "Heading", font = "Clip", color = P.Sun, outline = P.KitEdge, outlineThickness = 2.5, Size = UDim2.new(1, 0, 0, 36), Parent = footer })
	UiKit.fit(free, 32)
	footerCount = UiKit.label({ text = "", style = "Body", font = "Clip", color = P.KitTabActive, outline = P.KitEdge, outlineThickness = 2, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 38), Parent = footer })
	UiKit.fit(footerCount, 22)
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
			tile.label.Text = if state == "ready" then Localize.get("DR_READY") elseif state == "claimed" then Localize.get("DR_CLAIMED") else DailyRewards.short(left)
			tile.icon.ImageTransparency = if state == "claimed" then CLAIMED_FADE else 0
		end
	end
	local resetsIn = DailyRewards.dayEnd(now) - now
	badge.Visible = ready > 0
	badgeText.Text = tostring(ready)
	boxTimer.Text = if ready > 0 then Localize.get("DR_READY") elseif soonest < math.huge then DailyRewards.clock(soonest) else DailyRewards.clock(resetsIn)
	boxTimer.TextColor3 = if ready > 0 then P.Sun else P.KitLight
	if footerCount and footerCount.Parent then
		footerCount.Text = Localize.get("DR_COUNT", done, total)
	end
end

local function buildBox()
	local gui = UiKit.screen("DailyRewards", 2)
	box = UiKit.sliced(Kit.plate, 0.5, { Name = "DailyRewardsBox", Size = UDim2.fromOffset(BOX.X, BOX.Y), Position = UDim2.new(1, -16, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Visible = false, Parent = gui }, "ImageButton") -- the kit's dark plate, as a button
	UiKit.icon("clock", { Size = UDim2.fromOffset(72, 72), Position = UDim2.new(0.5, 0, 0, 10), AnchorPoint = Vector2.new(0.5, 0), Parent = box })
	boxTimer = UiKit.label({ text = "", style = "Heading", font = "Title", color = P.KitLight, outline = P.KitEdge, outlineThickness = 2, Size = UDim2.new(1, -14, 0, 38), Position = UDim2.new(0.5, 0, 0, 84), AnchorPoint = Vector2.new(0.5, 0), Parent = box })
	UiKit.fit(boxTimer, 32)
	badge = UiKit.shape({ BackgroundColor3 = Color3.fromRGB(230, 40, 45), corner = UDim.new(0.5, 0), strokeColor = Color3.new(1, 1, 1), strokeThickness = 3, Size = UDim2.fromOffset(BADGE, BADGE), Position = UDim2.new(1, 8, 0, -8), AnchorPoint = Vector2.new(1, 0), ZIndex = 4, Visible = false, Parent = box })
	badgeText = UiKit.label({ text = "0", style = "Body", font = "Title", color = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = badge })
	UiKit.fit(badgeText, 24)
	box.MouseButton1Click:Connect(function()
		pcall(Sfx.play, "Click")
		window:toggle()
	end)
end

function DailyRewardsUi.create()
	window = Window.new({ titleKey = "DR_TITLE", render = render, size = WINDOW })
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
