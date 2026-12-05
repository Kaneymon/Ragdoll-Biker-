-- The daily event on screen (Config/Event, Controllers/EventWatch):
--   * a countdown chip top right (under the speed plate, or under the boost meter when it shows):
--     time to the next event, the join window (tap it to reopen the invite), the time left
--   * the running event buff (Config/Store rewards) under it, and a START EVENT button in test mode
--   * in the arena, the live board: the top Event.board.rows riders plus your own place
--   * the call to join (invite popup) and the results popup with your prize
--   * the text on the lobby fountain's countdown sign (World/FountainBuilder tags its label)
-- Draws only; joining and prizes are the server's (Services/EventService).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Event = require(Shared.Config.Event)
local P = require(Shared.Config.Palette)
local Theme = require(Shared.Config.Theme)
local EventSchedule = require(Shared.Logic.EventSchedule)
local Progression = require(Shared.Logic.Progression)
local Location = require(Shared.Logic.Location)
local Localize = require(Shared.Services.Localize)
local Sfx = require(Shared.Services.Sfx)
local Format = require(Shared.Util.Format)
local State = require(script.Parent.Parent.State)
local EventWatch = require(script.Parent.Parent.Controllers.EventWatch)
local UiKit = require(script.Parent.UiKit)
local StoreWindow = require(script.Parent.StoreWindow)

local EventBoard = {}

local TICK = 0.25
local WIDTH = 270
local CHIP_HEIGHT = 74
local CHIP_Y, CHIP_Y_GEAR = 96, 258 -- under the speed plate / under the boost meter (UI/Hud)
local ROW_HEIGHT = 34
local RIBBON_HEIGHT = 110
local MEDALS = { P.Sun, P.Stone, P.Orange }
local RESULTS_EXTRA = 6 -- the results popup stays this long after the results phase
local CRASHED = { Ragdoll = true, Resting = true } -- the injury feed (UI/Hud) takes the right side

local ui = {}
local localPlayer = Players.LocalPlayer
local resultsShownAt = 0

-- Layout helpers -----------------------------------------------------------------------------------
local function textBox(props)
	local size = Theme.TextSize[props.style or "Body"] or Theme.TextSize.Body -- read first: UiKit.label clears props.style
	local label = UiKit.label(props)
	UiKit.fit(label, size)
	return label
end

-- Does UI/Hud show the boost / explosives meter right now (where the chip normally goes)?
local function gearShown()
	local profile = State.profile
	return profile ~= nil and State.rules().gear == true
		and (Progression.equippedBooster(profile) ~= nil or (Progression.equippedExploder(profile)) ~= nil)
end

-- HUD stack (chip, buff, debug button, live board) -------------------------------------------------
local function buildStack(gui)
	ui.stack = Instance.new("Frame")
	ui.stack.Name = "EventStack"
	ui.stack.BackgroundTransparency = 1
	ui.stack.AnchorPoint = Vector2.new(1, 0)
	ui.stack.Position = UDim2.new(1, -16, 0, CHIP_Y)
	ui.stack.Size = UDim2.fromOffset(WIDTH, 0)
	ui.stack.AutomaticSize = Enum.AutomaticSize.Y
	ui.stack.Parent = gui
	UiKit.listLayout(ui.stack, nil, 8, Enum.HorizontalAlignment.Right)

	ui.chip = UiKit.plate({ Name = "Chip", Size = UDim2.fromOffset(WIDTH, CHIP_HEIGHT), LayoutOrder = 1, Parent = ui.stack })
	ui.chipTitle = textBox({ key = "EVENT_SIGN_TITLE", style = "Small", font = "Title", color = P.KitTabText, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -44, 0, 22), Position = UDim2.fromOffset(22, 7), Parent = ui.chip })
	ui.chipValue = textBox({ text = "", style = "Heading", font = "Title", color = P.Sun, outline = true, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -44, 0, 34), Position = UDim2.fromOffset(22, 31), Parent = ui.chip })
	-- during the join window the chip reopens the invite
	ui.chipButton = Instance.new("TextButton")
	ui.chipButton.Name = "Open"
	ui.chipButton.Text = ""
	ui.chipButton.BackgroundTransparency = 1
	ui.chipButton.Size = UDim2.fromScale(1, 1)
	ui.chipButton.ZIndex = 3
	ui.chipButton.Parent = ui.chip
	ui.chipButton.Activated:Connect(function()
		if EventWatch.phase() == "join" and not EventWatch.joined() then
			Sfx.play("Click")
			EventBoard.showInvite()
		end
	end)

	ui.buff = UiKit.plate({ Name = "Buff", Size = UDim2.fromOffset(WIDTH, 50), LayoutOrder = 2, Visible = false, Parent = ui.stack })
	ui.buffText = textBox({ text = "", style = "Body", font = "Title", color = P.KitMoney, outline = true, Size = UDim2.new(1, -40, 1, -14), Position = UDim2.fromOffset(20, 7), Parent = ui.buff })

	ui.debug = UiKit.button({ key = "EVENT_DEBUG_START", color = P.Orange, style = "Small", Size = UDim2.fromOffset(WIDTH, 50), LayoutOrder = 3, Visible = false, Parent = ui.stack, onClick = function()
		local _, note = EventWatch.debugStart()
		if note then
			State.Notify:Fire(note)
		end
	end })

	ui.board = Instance.new("Frame")
	ui.board.Name = "Board"
	ui.board.BackgroundTransparency = 1
	ui.board.Size = UDim2.fromOffset(WIDTH, 0)
	ui.board.AutomaticSize = Enum.AutomaticSize.Y
	ui.board.LayoutOrder = 4
	ui.board.Visible = false
	ui.board.Parent = ui.stack
	UiKit.listLayout(ui.board, nil, 4, Enum.HorizontalAlignment.Right)
	ui.rows = {}
	for i = 1, Event.board.rows + 1 do -- the top rows plus a spare for your own place
		local row = UiKit.row({ Size = UDim2.fromOffset(WIDTH, ROW_HEIGHT), LayoutOrder = i, Visible = false, accent = MEDALS[i] or P.Sky, Parent = ui.board })
		local x = UiKit.ROW_TEXT_X * 0.5
		local name = textBox({ text = "", style = "Small", font = "Title", color = P.KitText, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(0.62, -x, 1, -8), Position = UDim2.fromOffset(x, 3), Parent = row })
		local score = textBox({ text = "", style = "Small", font = "Title", color = P.KitText, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(0.38, -12, 1, -8), Position = UDim2.new(0.62, 0, 0, 3), Parent = row })
		ui.rows[i] = { frame = row, name = name, score = score }
	end
end

local function setRow(row, place, name, score, mine)
	row.frame.Visible = true
	row.name.Text = place .. ". " .. name
	row.score.Text = Format.money(score)
	row.name.TextColor3 = if mine then P.Money else P.KitText
	local strip = row.frame:FindFirstChild("Strip")
	if strip then
		strip.BackgroundColor3 = if mine then P.Money else (MEDALS[place] or P.Sky)
	end
end

local function refreshBoard()
	local standings = EventWatch.standings()
	local mineAt = nil
	for place, entry in standings do
		if entry.player == localPlayer then
			mineAt = place
		end
	end
	local shown = math.min(#standings, Event.board.rows)
	for i, row in ui.rows do
		local entry = standings[i]
		if i <= shown and entry then
			local mine = entry.player == localPlayer
			setRow(row, i, if mine then Localize.get("EVENT_BOARD_YOU") else entry.name, entry.score, mine)
		else
			row.frame.Visible = false
		end
	end
	if mineAt and mineAt > shown then
		setRow(ui.rows[shown + 1], mineAt, Localize.get("EVENT_BOARD_YOU"), standings[mineAt].score, true)
	end
end

-- What the chip says: title key, value key, value argument (nil = hide the chip).
local function chipText(phase, left)
	local joined = EventWatch.joined()
	if phase == "idle" then
		local soon = State.location() == Location.LOBBY or left <= Event.hudSoon
		if not soon then
			return nil
		end
		return "EVENT_SIGN_TITLE", "EVENT_HUD_IN", if EventWatch.ready() then EventSchedule.clock(left) else "--:--:--"
	elseif phase == "join" then
		if joined then
			return "EVENT_BOARD_TITLE", "EVENT_HUD_WARMUP", EventSchedule.short(left)
		end
		return "EVENT_SIGN_TITLE", "EVENT_HUD_JOIN", EventSchedule.short(left)
	elseif phase == "live" then
		if joined then
			return "EVENT_BOARD_TITLE", "EVENT_HUD_LIVE", EventSchedule.short(left)
		end
		return "EVENT_SIGN_TITLE", "EVENT_SIGN_LIVE", EventSchedule.short(left)
	elseif phase == "ending" then
		return "EVENT_BOARD_TITLE", "EVENT_HUD_ENDING", nil
	end
	return nil -- results: the popup shows them
end

local function refreshHud(phase, left)
	local crashed = CRASHED[State.phase] == true
	local gear = gearShown()
	ui.stack.Position = UDim2.new(1, -16, 0, if gear then CHIP_Y_GEAR else CHIP_Y)
	-- crashed: the injury feed fills the right side from the boost meter down, so only a chip that
	-- sits above it stays
	ui.stack.Visible = not (crashed and gear)

	local title, valueKey, value = chipText(phase, left)
	ui.chip.Visible = title ~= nil
	if title then
		UiKit.setText(ui.chipTitle, title)
		UiKit.setText(ui.chipValue, valueKey, value)
	end

	local item, seconds = EventWatch.buff()
	local inArena = EventWatch.inArena()
	ui.buff.Visible = item ~= nil and not inArena and not crashed
	if item then
		UiKit.setText(ui.buffText, "EVENT_HUD_BUFF", Localize.get(item.nameKey), EventSchedule.clock(seconds))
	end

	ui.debug.Visible = phase == "idle" and not crashed and StoreWindow.isTesting()

	ui.board.Visible = inArena and not crashed and (phase == "join" or phase == "live" or phase == "ending")
	if ui.board.Visible then
		refreshBoard()
	end
end

-- The lobby fountain's countdown sign --------------------------------------------------------------
local function refreshSigns(phase, left)
	local text
	if phase == "idle" then
		text = Localize.get("EVENT_SIGN_IN", if EventWatch.ready() then EventSchedule.clock(left) else "--:--:--")
	elseif phase == "join" then
		text = Localize.get("EVENT_SIGN_JOIN", EventSchedule.short(left))
	elseif phase == "live" then
		text = Localize.get("EVENT_SIGN_LIVE", EventSchedule.short(left))
	else
		text = Localize.get("EVENT_SIGN_RESULTS")
	end
	for _, label in CollectionService:GetTagged(Event.signTag) do
		if label:IsA("TextLabel") and label.Text ~= text then
			label.Text = text
		end
	end
end

-- Invite (the call to join) ------------------------------------------------------------------------
local function buildInvite(gui)
	ui.invite = UiKit.panel({ Name = "Invite", Size = UDim2.fromOffset(580, 420), Position = UDim2.fromScale(0.5, 0.52), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Parent = gui })
	local ribbon = UiKit.ribbon({ key = "EVENT_INVITE_TITLE", Size = UDim2.new(0.86, 0, 0, RIBBON_HEIGHT), Position = UDim2.new(0.5, 0, 0, -RIBBON_HEIGHT / 2), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 2, Parent = ui.invite })
	ribbon.Title.ZIndex = 3
	UiKit.closeButton({ Position = UDim2.new(1, -30, 0, 10), AnchorPoint = Vector2.new(0.5, 0.5), Parent = ui.invite, onClick = function()
		ui.invite.Visible = false
	end })
	ui.inviteBody = textBox({ key = "EVENT_INVITE_BODY", args = { math.floor(Event.duration / 60) }, style = "Heading", color = P.KitText, Size = UDim2.new(1, -90, 0, 150), Position = UDim2.new(0.5, 0, 0, 72), AnchorPoint = Vector2.new(0.5, 0), Parent = ui.invite })
	ui.inviteTimer = textBox({ key = "EVENT_INVITE_TIMER", args = { "1:00" }, style = "Heading", font = "Title", color = P.KitDanger, Size = UDim2.new(1, -90, 0, 40), Position = UDim2.new(0.5, 0, 0, 232), AnchorPoint = Vector2.new(0.5, 0), Parent = ui.invite })
	ui.joinButton = UiKit.button({ key = "BTN_EVENT_JOIN", color = P.Money, style = "Title", Size = UDim2.new(0.62, 0, 0, 84), Position = UDim2.new(0.5, 0, 0, 336), AnchorPoint = Vector2.new(0.5, 0.5), Parent = ui.invite, onClick = function()
		local ok, note = EventWatch.join()
		if note then
			State.Notify:Fire(note)
		end
		if ok then
			ui.invite.Visible = false
		end
	end })
end

function EventBoard.showInvite()
	if EventWatch.phase() ~= "join" or EventWatch.joined() then
		return
	end
	UiKit.setText(ui.inviteBody, "EVENT_INVITE_BODY", EventWatch.minutes())
	ui.invite.Visible = true
	UiKit.pop(ui.invite)
end

local function refreshInvite(phase, left)
	if not ui.invite.Visible then
		return
	end
	if phase ~= "join" or EventWatch.joined() then
		ui.invite.Visible = false
		return
	end
	UiKit.setText(ui.inviteTimer, "EVENT_INVITE_TIMER", EventSchedule.short(left))
end

-- Results ------------------------------------------------------------------------------------------
local function buildResults(gui)
	ui.results = UiKit.panel({ Name = "Results", Size = UDim2.fromOffset(620, 520), Position = UDim2.fromScale(0.5, 0.52), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Parent = gui })
	local ribbon = UiKit.ribbon({ key = "EVENT_RESULTS_TITLE", Size = UDim2.new(0.86, 0, 0, RIBBON_HEIGHT), Position = UDim2.new(0.5, 0, 0, -RIBBON_HEIGHT / 2), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 2, Parent = ui.results })
	ribbon.Title.ZIndex = 3
	UiKit.closeButton({ Position = UDim2.new(1, -30, 0, 10), AnchorPoint = Vector2.new(0.5, 0.5), Parent = ui.results, onClick = function()
		ui.results.Visible = false
	end })
	ui.podium = {}
	for i = 1, #MEDALS do
		local row = UiKit.row({ Size = UDim2.new(1, -100, 0, 50), Position = UDim2.new(0.5, 0, 0, 70 + (i - 1) * 58), AnchorPoint = Vector2.new(0.5, 0), accent = MEDALS[i], Parent = ui.results })
		local x = UiKit.ROW_TEXT_X * 0.5
		local name = textBox({ text = "", style = "Heading", font = "Title", color = P.KitText, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(0.64, -x, 1, -10), Position = UDim2.fromOffset(x, 4), Parent = row })
		local score = textBox({ text = "", style = "Heading", font = "Title", color = P.KitText, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(0.36, -14, 1, -10), Position = UDim2.new(0.64, 0, 0, 4), Parent = row })
		ui.podium[i] = { frame = row, name = name, score = score }
	end
	ui.noneText = textBox({ key = "EVENT_RESULTS_NONE", style = "Heading", color = P.KitText, Size = UDim2.new(1, -100, 0, 50), Position = UDim2.new(0.5, 0, 0, 128), AnchorPoint = Vector2.new(0.5, 0), Visible = false, Parent = ui.results })
	ui.placeText = textBox({ text = "", style = "Title", font = "Title", color = P.KitText, Size = UDim2.new(1, -100, 0, 48), Position = UDim2.new(0.5, 0, 0, 252), AnchorPoint = Vector2.new(0.5, 0), Parent = ui.results })
	ui.prizeLines = {}
	for i = 1, 4 do
		ui.prizeLines[i] = textBox({ text = "", style = "Heading", color = P.KitText, Size = UDim2.new(1, -100, 0, 36), Position = UDim2.new(0.5, 0, 0, 306 + (i - 1) * 42), AnchorPoint = Vector2.new(0.5, 0), Visible = false, Parent = ui.results })
	end
end

local function cosmeticName(cosmetic)
	local def = cosmetic and Progression.cosmetic(cosmetic.kind, cosmetic.id)
	return if def then Localize.get(def.nameKey) else "?"
end

local function showResults(results)
	local standings = if type(results.standings) == "table" then results.standings else {}
	for i, row in ui.podium do
		local entry = standings[i]
		row.frame.Visible = entry ~= nil
		if entry then
			local mine = entry.userId == localPlayer.UserId
			row.name.Text = i .. ". " .. (if mine then Localize.get("EVENT_BOARD_YOU") else tostring(entry.name))
			row.name.TextColor3 = if mine then P.Money else P.KitText
			row.score.Text = Format.money(entry.score or 0)
		end
	end
	ui.noneText.Visible = #standings == 0

	if results.place then
		UiKit.setText(ui.placeText, "EVENT_RESULTS_PLACE", results.place, results.count or results.place)
	else
		UiKit.setText(ui.placeText, "EVENT_RESULTS_WATCH")
	end

	local lines = {}
	local prize = results.prize
	if type(prize) == "table" then
		if prize.cosmetic then
			table.insert(lines, { "EVENT_PRIZE_COSMETIC", cosmeticName(prize.cosmetic) })
		end
		local item = prize.buff and Progression.storeItem(prize.buff)
		if item then
			table.insert(lines, { "EVENT_PRIZE_BUFF", Localize.get(item.nameKey), prize.minutes or 0 })
		end
		if (prize.money or 0) > 0 then
			table.insert(lines, { "EVENT_PRIZE_MONEY", Format.money(prize.money) })
		end
	end
	if (results.thanks or 0) > 0 then
		table.insert(lines, { "EVENT_PRIZE_THANKS", Format.money(results.thanks) })
	end
	for i, label in ui.prizeLines do
		local line = lines[i]
		label.Visible = line ~= nil
		if line then
			UiKit.setText(label, table.unpack(line))
			label.TextColor3 = if i == 1 and prize and prize.cosmetic then P.Grape else P.KitText
		end
	end

	ui.invite.Visible = false
	ui.results.Visible = true
	UiKit.pop(ui.results)
	local shownAt = os.clock()
	resultsShownAt = shownAt
	task.delay(Event.results + RESULTS_EXTRA, function()
		if resultsShownAt == shownAt then
			ui.results.Visible = false
		end
	end)
end

-- Start ----------------------------------------------------------------------------------------------
local function step()
	local phase = EventWatch.phase()
	local left = EventWatch.left()
	refreshHud(phase, left)
	refreshSigns(phase, left)
	refreshInvite(phase, left)
end

-- windows = the menu windows from Main (unused for now; kept like the other popups' create).
function EventBoard.create(_windows)
	buildStack(UiKit.screen("EventBoard", 2))
	local popups = UiKit.screen("EventPopups", 22)
	buildInvite(popups)
	buildResults(popups)

	EventWatch.PhaseChanged:Connect(function(phase)
		if phase == "join" then
			EventBoard.showInvite()
		elseif phase ~= "results" then
			ui.invite.Visible = false
		end
	end)
	EventWatch.Results:Connect(showResults)
	if EventWatch.phase() == "join" then
		task.defer(EventBoard.showInvite) -- joined the server during the call
	end

	task.spawn(function()
		while true do
			local ok, err = pcall(step)
			if not ok then
				warn("EventBoard:", err)
			end
			task.wait(TICK)
		end
	end)
end

return EventBoard
