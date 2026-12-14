-- In-run HUD: money/level, menu buttons, trick multiplier, speed, bail prompt, boost, injury feed, toasts.
-- Kept big and sparse: each element only shows in the phases where it matters.
-- Layout keeps clear of Roblox's own buttons (screens use CoreUISafeInsets) and of the
-- phone thumbstick (bottom left) and jump/action buttons (bottom right): info sits along the top
-- and right edge, menus on the left, prompts in the middle.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ground = require(Shared.Logic.Ground)
local P = require(Shared.Config.Palette)
local Theme = require(Shared.Config.Theme)
local ImpactFx = require(Shared.Config.ImpactFx)
local Progression = require(Shared.Logic.Progression)
local TrickScore = require(Shared.Logic.TrickScore)
local SpeedCurve = require(Shared.Logic.SpeedCurve) -- impact feel: speed soft cap
local Format = require(Shared.Util.Format)
local Localize = require(Shared.Services.Localize)
local State = require(script.Parent.Parent.State)
local Input = require(script.Parent.Parent.Controllers.Input)
local BikeController = require(script.Parent.Parent.Controllers.BikeController)
local GearController = require(script.Parent.Parent.Controllers.GearController)
local BailButton = require(script.Parent.Parent.Controllers.BailButton)
local RagdollController = require(script.Parent.Parent.Controllers.RagdollController)
local Session = require(script.Parent.Parent.Controllers.Session)
local Location = require(Shared.Logic.Location)
local Ragdoll = require(Shared.Logic.Ragdoll)
local UiKit = require(script.Parent.UiKit)
local Window = require(script.Parent.Window)
local Pointer = require(script.Parent.Pointer)
local TrickBucketHud = require(script.Parent.TrickBucketHud)
local UiAssets = require(Shared.Config.UiAssets)
local Kit = UiAssets.V3

local Hud = {}

local FEED_MAX = 6
local FEED_LIFETIME = 3
local FEED_BADGE = 56 -- injury badge size on a feed row (pixels)
local TOAST_TIME = 2
local TRICK_TOAST_TIME = 1.2
local BAIL_LOOKAHEAD = 0.9
local FADE = TweenInfo.new(0.4)
local IN_RUN = { Riding = true, Air = true, Ragdoll = true }
local PROMPT_ORDER = 30 -- the "press W to ride" prompt draws above menus and popups
local TOAST_ORDER = 25 -- toasts draw above the windows and the payout sheet, under the prompt
local TOAST_TOP = UDim2.new(0.5, 0, 0, 8) -- top centre, above the windows and the payout clipboard
local TOAST_IN_RUN = UDim2.new(0.5, 0, 0, 210) -- mid-run: under the multiplier, trick bucket and trick captions
local LOBBY_MENU_PHASES = { Ready = true, Riding = true, Air = true } -- menu stays up riding round the lobby

local ui = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function anchored(props, x, y)
	props.AnchorPoint = Vector2.new(x, y)
	return props
end

-- Top left: money badge, level badge and the silver star with the level number (menu kit), and the
-- XP bar under the level badge: money earned toward the next level (Progression.level).
local BADGE = 1.2 -- badge art scale (art units -> screen pixels)
local XP_BAR = 18 -- XP bar height (pixels)
local XP_GAP = 4 -- above and below the XP bar
local function buildTopLeft(gui)
	local k = BADGE
	ui.money = UiKit.image(Kit.money, { Size = UDim2.fromOffset(182 * k, 48 * k), Position = UDim2.fromOffset(12, 12), Parent = gui })
	ui.moneyText = UiKit.label({ text = "$0", style = "Title", color = P.KitMoney, outline = P.KitMoneyEdge, outlineThickness = 1.5, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(60 * k, 24 * k), Size = UDim2.fromOffset(104 * k, 32 * k), TextXAlignment = Enum.TextXAlignment.Left, Parent = ui.money })
	UiKit.fit(ui.moneyText, 30 * k)
	ui.level = UiKit.image(Kit.level, { Size = UDim2.fromOffset(160 * k, 53 * k), Position = UDim2.fromOffset(12, 12 + 39 * k), Parent = gui })
	ui.levelText = UiKit.label({ key = "HUD_LEVEL", args = { 1 }, style = "Heading", font = "Title", color = P.KitLight, outline = P.KitEdge, outlineThickness = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(52 * k, 27 * k), Size = UDim2.fromOffset(62 * k, 26 * k), TextXAlignment = Enum.TextXAlignment.Left, Parent = ui.level })
	UiKit.fit(ui.levelText, 23 * k)
	local star = UiKit.image(Kit.star, { Size = UDim2.fromOffset(72 * k, 74 * k), Position = UDim2.fromOffset(12 + 118 * k, 12 + 33 * k), Parent = gui })
	ui.starText = UiKit.label({ text = "1", style = "Heading", font = "Title", color = P.KitLight, outline = P.KitEdge, outlineThickness = 1.5, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(35 * k, 37 * k), Size = UDim2.fromOffset(34 * k, 24 * k), Parent = star })
	UiKit.fit(ui.starText, 22 * k)
	local xp
	xp, ui.setXp = UiKit.bar({ Size = UDim2.fromOffset(116 * k, XP_BAR), Position = UDim2.fromOffset(12 + 4 * k, 12 + 92 * k + XP_GAP), color = P.Sun, Parent = gui })
	xp.Name = "XpBar"
	ui.xpText = UiKit.label({ text = "", style = "Small", font = "Title", color = P.KitLight, outline = P.KitEdge, outlineThickness = 1, Size = UDim2.new(1, -8, 1, 0), Position = UDim2.fromOffset(4, 0), ZIndex = 3, Parent = xp })
	UiKit.fit(ui.xpText, XP_BAR - 3)
end

-- Left: the menu plates. PLAY (lobby) or LOBBY (ramp) on top, then the menus. MAPS and UPGRADES
-- are named for the tutorial's arrow (UI/Pointer: "hud.maps", "hud.upgrades").
local MENU_SCALE, PLAY_SCALE = 0.85, 0.95
local MENU_HEIGHT = 600 -- room for PLAY/LOBBY and five plates
local function buildMenu(gui, windows)
	ui.menu = Instance.new("Frame")
	ui.menu.Name = "Menu" -- UI/Minimap moves aside while it shows
	ui.menu.BackgroundTransparency = 1
	ui.menu.Size = UDim2.fromOffset(Theme.MenuButton.X, MENU_HEIGHT)
	ui.menu.Position = UDim2.fromOffset(4, 12 + 92 * BADGE + XP_BAR + 2 * XP_GAP + 4)
	ui.menu.Parent = gui
	UiKit.listLayout(ui.menu, nil, 6, Enum.HorizontalAlignment.Left)
	-- PLAY in the lobby takes you to your ramp; LOBBY on the ramp takes you back (one shows at a time)
	ui.play = UiKit.menuButton({ key = "BTN_PLAY", Name = "Play", kind = "green", icon = "play", scale = PLAY_SCALE, LayoutOrder = 0, Parent = ui.menu, onClick = function()
		Session.travel(Location.RAMP)
	end })
	ui.lobby = UiKit.menuButton({ key = "BTN_LOBBY", Name = "Lobby", kind = "green", icon = "home", scale = PLAY_SCALE, LayoutOrder = 0, Parent = ui.menu, onClick = function()
		Session.travel(Location.LOBBY)
	end })
	local maps = UiKit.menuButton({ key = "BTN_MAPS", Name = "Maps", kind = "gold", icon = "map", scale = MENU_SCALE, LayoutOrder = 1, Parent = ui.menu, onClick = function()
		windows.maps:toggle()
	end })
	Pointer.register("hud.maps", maps)
	local upgrades = UiKit.menuButton({ key = "BTN_UPGRADES", Name = "Upgrades", kind = "hazard", icon = "arrow", scale = MENU_SCALE, LayoutOrder = 2, Parent = ui.menu, onClick = function()
		windows.upgrades:toggle()
	end })
	Pointer.register("hud.upgrades", upgrades)
	UiKit.menuButton({ key = "SHOP_COSMETICS", Name = "Cosmetics", kind = "purple", icon = "shirt", scale = MENU_SCALE, LayoutOrder = 3, Parent = ui.menu, onClick = function()
		windows.garage:toggle()
	end })
	UiKit.menuButton({ key = "BTN_STORE", Name = "Store", kind = "red", icon = "cash", scale = MENU_SCALE, LayoutOrder = 4, Parent = ui.menu, onClick = function()
		windows.store:toggle()
	end })
	UiKit.menuButton({ key = "BTN_SETTINGS", Name = "Settings", kind = "blue", icon = "gear", scale = MENU_SCALE, LayoutOrder = 5, Parent = ui.menu, onClick = function()
		windows.settings:toggle()
	end })
end

local function buildCentre(gui)
	ui.mult = UiKit.caption(anchored({ text = "x1", style = "Huge", color = P.Sun, Size = UDim2.fromOffset(400, 90), Position = UDim2.new(0.5, 0, 0, 20), Parent = gui }, 0.5, 0))
	TrickBucketHud.create(gui, ui.mult) -- the trick bucket ("+0.45") just under the multiplier
	ui.trick = UiKit.caption(anchored({ text = "", style = "Heading", Size = UDim2.fromOffset(560, 44), Position = UDim2.new(0.5, 0, 0, 160), Parent = gui }, 0.5, 0))
	ui.start = UiKit.caption(anchored({ key = "HUD_START", style = "Title", Size = UDim2.fromOffset(820, 76), Position = UDim2.new(0.5, 0, 1, -20), Parent = UiKit.screen("StartPrompt", PROMPT_ORDER) }, 0.5, 1))
	ui.start.TextSize = 60 -- the kit's big caption
	ui.bail, ui.bailText = UiKit.ribbon(anchored({ key = "HUD_BAIL", Size = UDim2.fromOffset(640, 120), Position = UDim2.fromScale(0.5, 0.55), Visible = false, Parent = gui }, 0.5, 0.5))
	-- toasts (level up, new trick, ...) get their own layer over the windows and the payout sheet
	-- (UI/Window 10, UI/PayoutSheet 20), under the "press W" prompt (PROMPT_ORDER)
	ui.toast = UiKit.row(anchored({ Size = UDim2.fromOffset(540, 64), Position = TOAST_TOP, Visible = false, Parent = UiKit.screen("Toasts", TOAST_ORDER) }, 0.5, 0))
	ui.toastText = UiKit.label({ text = "", style = "Heading", color = P.KitText, Size = UDim2.new(1, -UiKit.ROW_TEXT_X * 0.5 - 12, 1, -10), Position = UDim2.fromOffset(UiKit.ROW_TEXT_X * 0.5, 3), Parent = ui.toast })
	UiKit.fit(ui.toastText, Theme.TextSize.Heading)
end

-- Boost / Explosives meter art (272 x 158 units): the fill runs from x 28.5 to 239.
local METER = Vector2.new(272, 158)
local FILL_FROM, FILL_TO = 28.5, 239

local function buildBottom(gui)
	ui.speed = UiKit.plate(anchored({ Size = UDim2.fromOffset(200, 76), Position = UDim2.new(1, -16, 0, 16), Parent = gui }, 1, 0))
	ui.speedText = UiKit.label({ text = "0", style = "Title", color = P.KitLight, outline = true, Size = UDim2.new(1, -48, 0.62, 0), Position = UDim2.new(0, 24, 0, 4), Parent = ui.speed })
	UiKit.fit(ui.speedText, Theme.TextSize.Title)
	UiKit.label({ key = "HUD_SPEED", style = "Small", font = "Title", color = P.KitTabText, Size = UDim2.new(1, -48, 0.3, 0), Position = UDim2.new(0, 18, 0.6, -2), Parent = ui.speed })

	ui.gear = UiKit.image(Kit.boost.frame, { Size = UDim2.fromOffset(METER.X, METER.Y), Position = UDim2.new(1, -6, 0, 96), AnchorPoint = Vector2.new(1, 0), Parent = gui })
	ui.boostClip = Instance.new("Frame")
	ui.boostClip.BackgroundTransparency = 1
	ui.boostClip.ClipsDescendants = true
	ui.boostClip.Size = UDim2.new(0, 0, 1, 0)
	ui.boostClip.Parent = ui.gear
	ui.boostFill = UiKit.image(Kit.boost.fill, { Size = UDim2.fromOffset(METER.X, METER.Y), Parent = ui.boostClip })
	ui.gearTitle = UiKit.label({ key = "HUD_BOOST", style = "Heading", font = "Title", color = P.KitLight, outline = P.KitEdge, outlineThickness = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(144, 40), Size = UDim2.fromOffset(170, 32), Rotation = -6, ZIndex = 2, Parent = ui.gear })
	UiKit.fit(ui.gearTitle, 30)
	ui.boom = UiKit.label({ key = "HUD_BOOM", args = { 1 }, style = "Heading", font = "Title", color = P.KitLight, outline = P.KitEdge, outlineThickness = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(147, 129), Size = UDim2.fromOffset(170, 30), Rotation = -6, ZIndex = 2, Parent = ui.gear })
	UiKit.fit(ui.boom, 27)
	ui.setBoost = function(fraction)
		fraction = math.clamp(fraction, 0, 1)
		ui.boostClip.Size = UDim2.new(0, if fraction > 0.001 then FILL_FROM + fraction * (FILL_TO - FILL_FROM) else 0, 1, 0)
	end
end

local function buildFeed(gui)
	ui.feed = Instance.new("Frame")
	ui.feed.BackgroundTransparency = 1
	ui.feed.Size = UDim2.fromOffset(300, 420)
	ui.feed.Position = UDim2.new(1, -16, 0, 262)
	ui.feed.AnchorPoint = Vector2.new(1, 0)
	ui.feed.Parent = gui
	UiKit.listLayout(ui.feed, nil, 6, Enum.HorizontalAlignment.Right)
end

-- Updates --------------------------------------------------------------------
local hasBooster, hasExploder = false, false
local fuel = 1 -- last booster fuel fraction

local function refreshProfile(profile)
	ui.moneyText.Text = Format.money(profile.money)
	local level, left, need = Progression.level(profile.totalEarned)
	UiKit.setText(ui.levelText, "HUD_LEVEL", level)
	ui.starText.Text = tostring(level)
	ui.setXp(left / need)
	UiKit.setText(ui.xpText, "HUD_XP", Format.number(math.floor(left)), Format.number(math.ceil(need)))
	hasBooster = Progression.equippedBooster(profile) ~= nil
	hasExploder = (Progression.equippedExploder(profile)) ~= nil
	-- one meter: BOOST fuel (orange) when a booster is on, else EXPLOSIVES (red, full while bombs are left)
	UiKit.setText(ui.gearTitle, if hasBooster then "HUD_BOOST" else "HUD_EXPLOSIVES")
	ui.boostFill.Image = if hasBooster then Kit.boost.fill else Kit.boost.fillRed
	if hasBooster then
		ui.setBoost(fuel)
	end
	ui.boom.Visible = hasExploder
	ui.gear.Visible = State.rules().gear == true and (hasBooster or hasExploder)
end

local function refreshPhase(phase, previous)
	if phase == "Riding" and previous == "Ready" then
		Window.closeAll() -- riding off closes any open menu
	end
	if State.profile then
		refreshProfile(State.profile) -- what's shown can depend on where you are (gear on the obby)
	end
	local inLobby = State.location() == Location.LOBBY
	ui.menu.Visible = phase == "Ready" or (inLobby and LOBBY_MENU_PHASES[phase] == true)
	ui.play.Visible = inLobby
	ui.lobby.Visible = not inLobby
	ui.start.Visible = phase == "Ready"
	ui.speed.Visible = IN_RUN[phase] == true
	local run = State.run
	ui.mult.Visible = IN_RUN[phase] == true and #run.tricks + #run.ragdollTricks + #run.pending > 0
	ui.feed.Visible = phase == "Ragdoll" or phase == "Resting"
	if phase ~= "Air" then
		ui.bail.Visible = false
	end
	if phase == "Ready" then
		UiKit.clear(ui.feed)
		UiKit.setText(ui.start, if Input.device() == "touch" then "HUD_START_TOUCH" else "HUD_START")
	end
end

-- Hide a label after a delay, unless it was shown again in the meantime.
local function hideLater(label, delay)
	local shownAt = os.clock()
	label:SetAttribute("ShownAt", shownAt)
	task.delay(delay, function()
		if label:GetAttribute("ShownAt") == shownAt then
			label.Visible = false
		end
	end)
end

-- The multiplier's colour shows the combo mult (red: spamming, green: neutral, gold: varied).
local function tintMult()
	ui.mult.TextColor3 = TrickScore.comboColor(State.run.combo.mult)
end

-- A trick went into the trick bucket (UI/TrickBucketHud shows it): the multiplier shows what's
-- secured so far (it pops when the bucket is secured into it), tinted by the live combo.
local function onTrick(def, bonus)
	local secured = State.run.multiplier
	ui.mult.Text = Localize.get("HUD_MULT", if secured == math.floor(secured) then secured else Format.mult(secured)) -- "x1", not "x1.0"
	tintMult()
	ui.mult.Visible = true
	ui.trick.Text = Localize.get("HUD_TRICK", Localize.get(def.nameKey), Format.mult(bonus))
	ui.trick.Visible = true
	UiKit.pop(ui.trick)
	hideLater(ui.trick, TRICK_TOAST_TIME)
end

local function onImpact(_part, _speed, result)
	if not result.injury then
		return
	end
	local entry = UiKit.row({ Size = UDim2.fromOffset(280, 48), sliceScale = 0.4, LayoutOrder = -math.floor(os.clock() * 100) })
	-- The injury's badge sits over the row's left end like a sticker, text after it.
	local badgeImage = UiAssets.InjuryBadges[result.injury.badge or ""]
	local badge = badgeImage and UiKit.image(badgeImage, { Name = "Badge", Size = UDim2.fromOffset(FEED_BADGE, FEED_BADGE), Position = UDim2.new(0, -FEED_BADGE * 0.3, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Rotation = math.random(-8, 8), Parent = entry })
	local textX = if badge then FEED_BADGE * 0.7 + 6 else UiKit.ROW_TEXT_X * 0.4
	local label = UiKit.label({ key = result.injury.nameKey, style = "Body", color = if result.severity >= 1 then P.KitDanger else P.KitText, Size = UDim2.new(1, -textX - 8, 1, -6), Position = UDim2.fromOffset(textX, 1), Parent = entry })
	UiKit.fit(label, Theme.TextSize.Body)
	entry.Parent = ui.feed
	UiKit.pop(entry)
	task.delay(FEED_LIFETIME, function()
		TweenService:Create(entry, FADE, { ImageTransparency = 1 }):Play()
		TweenService:Create(label, FADE, { TextTransparency = 1 }):Play()
		if badge then
			TweenService:Create(badge, FADE, { ImageTransparency = 1 }):Play()
		end
		task.wait(FADE.Time)
		entry:Destroy()
	end)
	local entries = {}
	for _, child in ui.feed:GetChildren() do
		if child:IsA("GuiObject") then
			table.insert(entries, child)
		end
	end
	if #entries > FEED_MAX then
		table.sort(entries, function(a, b)
			return a.LayoutOrder > b.LayoutOrder
		end)
		entries[1]:Destroy()
	end
end

local toastId = 0
local function onNotify(key, ...)
	toastId += 1
	local id = toastId
	ui.toastText.Text = Localize.get(key, ...)
	ui.toast.Position = if ui.mult.Visible then TOAST_IN_RUN else TOAST_TOP
	ui.toast.Visible = true
	UiKit.pop(ui.toast)
	task.delay(TOAST_TIME, function()
		if toastId == id then
			ui.toast.Visible = false
		end
	end)
end

-- "LEFT CLICK TO BAIL!", or "... TO BOOM!" when the bail would be a blast (Controllers/BailButton).
local function bailPromptKey()
	local device = Input.device()
	local base = if BailButton.booms() then "HUD_BOOM_PROMPT" else "HUD_BAIL"
	return if device == "touch" then base .. "_TOUCH" elseif device == "console" then base .. "_PAD" else base
end

local function nearGround(chassis)
	local velocity = chassis.AssemblyLinearVelocity
	if velocity.Y >= 0 then
		return false
	end
	rayParams.FilterDescendantsInstances = Ground.instances()
	return workspace:Raycast(chassis.Position, velocity * BAIL_LOOKAHEAD, rayParams) ~= nil
end

local function step()
	local phase = State.phase
	if IN_RUN[phase] then
		-- the real speed: the bike's measured movement, or the body's (slow motion taken out)
		local character = RagdollController.character()
		local core = character and Ragdoll.core(character)
		local speed = if BikeController.chassis() then BikeController.trueSpeed() elseif core then core.AssemblyLinearVelocity.Magnitude / State.timeScale else 0
		ui.speedText.Text = Format.number(SpeedCurve.toVirtual(speed)) -- impact feel: the virtual speed (Logic/SpeedCurve)
	end
	if phase == "Air" then
		local chassis = BikeController.chassis()
		local show = chassis ~= nil and State.rules().bail and nearGround(chassis)
		if show and not ui.bail.Visible then
			UiKit.setText(ui.bailText, bailPromptKey())
			UiKit.pop(ui.bail)
		end
		ui.bail.Visible = show
	end
	local bombs = GearController.bombsLeft()
	UiKit.setText(ui.boom, if bombs > 0 then "HUD_BOOM" else "HUD_BOOM_USED", bombs)
	if not hasBooster then
		ui.setBoost(if bombs > 0 then 1 else 0)
	end
end

function Hud.create(windows)
	local gui = UiKit.screen("Hud", 1)
	buildTopLeft(gui)
	buildMenu(gui, windows)
	buildCentre(gui)
	buildBottom(gui)
	buildFeed(gui)
	refreshPhase(State.phase)
	if State.profile then
		refreshProfile(State.profile)
	end

	State.ProfileChanged:Connect(refreshProfile)
	State.PhaseChanged:Connect(refreshPhase)
	Players.LocalPlayer:GetAttributeChangedSignal(Location.ATTRIBUTE):Connect(function()
		if State.location() == Location.LOBBY then
			Window.closeAll() -- arriving in the lobby closes any open menu
		end
	end)
	State.Trick:Connect(onTrick)
	State.Impact:Connect(onImpact)
	State.Notify:Connect(onNotify)
	State.LuckyHit:Connect(function(lucky, nameKey, extra)
		onNotify("LUCKY_NOTE", Localize.get(nameKey), lucky.mult, Format.money(extra))
	end)
	State.Status:Connect(function(id, limbId)
		if id == "concussion" then
			onNotify("CONCUSSION_NOTE", ImpactFx.Concussion.Mult)
		elseif id == "limb" and ImpactFx.Limb.list[limbId] then
			onNotify("LIMB_NOTE", Localize.get(ImpactFx.Limb.list[limbId].nameKey), ImpactFx.Limb.Mult)
		end
	end)
	State.BoostChanged:Connect(function(_, fraction)
		fuel = fraction
		if hasBooster then
			ui.setBoost(fraction)
		end
	end)
	State.RunReset:Connect(function()
		ui.mult.Text = Localize.get("HUD_MULT", 1)
		tintMult()
	end)
	State.MultLost:Connect(tintMult) -- the combo went back to the last secure
	RunService.RenderStepped:Connect(step)
end

return Hud
