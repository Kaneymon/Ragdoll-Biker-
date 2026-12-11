-- Playtime rewards panel (Config/DailyRewards, Services/DailyRewardService): a column on the right
-- side of the screen with one row per reward. Each row counts down the playtime still needed today,
-- then shows a CLAIM button, then CLAIMED. "Resets in" counts down to midnight UTC, when it all
-- starts over. Shown wherever the left-hand menu shows (not mid-run, not at the daily event).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local DailyConfig = require(Shared.Config.DailyRewards)
local DailyRewards = require(Shared.Logic.DailyRewards)
local Location = require(Shared.Logic.Location)
local Localize = require(Shared.Services.Localize)
local Net = require(Shared.Net)
local State = require(script.Parent.Parent.State)
local UiKit = require(script.Parent.UiKit)

local DailyRewardsUi = {}

local A = DailyConfig.attributes
local WIDTH, ROW, GAP, HEADER = 310, 58, 6, 64
local BUTTON_W = 88 -- (fits "1:59:59"; the rest of the row is the reward name)
local TICK = 0.25
-- where the menu shows (UI/Hud): ready to ride anywhere, or riding round the lobby
local LOBBY_PHASES = { Ready = true, Riding = true, Air = true }

local player = Players.LocalPlayer
local root, resets = nil, nil
local rows = {} -- id -> { timer, button }
local pending = {} -- id -> true while a claim is on its way

local function claim(id)
	if pending[id] then
		return
	end
	pending[id] = true
	task.spawn(function()
		local ok, ok2, noteKey = pcall(function()
			return Net.func("ClaimDailyReward"):InvokeServer(id)
		end)
		pending[id] = nil
		if ok and not ok2 and noteKey then
			State.Notify:Fire(noteKey)
		end
	end)
end

local function build()
	local gui = UiKit.screen("DailyRewards", 2)
	local count = #DailyRewards.list()
	root = Instance.new("Frame")
	root.Name = "DailyRewards"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(1, 0.5)
	root.Position = UDim2.new(1, -16, 0.55, 0)
	root.Size = UDim2.fromOffset(WIDTH, HEADER + count * (ROW + GAP))
	root.Visible = false
	root.Parent = gui

	local header = UiKit.plate({ Size = UDim2.fromOffset(WIDTH, HEADER - GAP), Parent = root })
	local title = UiKit.label({ key = "DR_TITLE", style = "Heading", font = "Title", color = P.Sun, outline = true, Size = UDim2.new(1, -24, 0.55, 0), Position = UDim2.fromOffset(12, 3), Parent = header })
	UiKit.fit(title, 24)
	resets = UiKit.label({ text = "", style = "Small", font = "Title", color = P.KitLight, Size = UDim2.new(1, -24, 0.38, 0), Position = UDim2.new(0, 12, 0.56, 0), Parent = header })
	UiKit.fit(resets, 17)

	for i, def in DailyRewards.list() do
		local row = UiKit.row({ Size = UDim2.fromOffset(WIDTH, ROW), Position = UDim2.fromOffset(0, HEADER + (i - 1) * (ROW + GAP)), accent = P.Sun, Parent = root })
		local textX = UiKit.ROW_TEXT_X * 0.5
		if def.icon and def.icon ~= "" then
			UiKit.icon(def.icon, { Size = UDim2.fromOffset(30, 30), Position = UDim2.new(0, textX, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = row })
			textX += 36
		end
		local name = UiKit.label({ key = def.nameKey, style = "Body", font = "Title", color = P.KitText, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -(textX + BUTTON_W + 12), 0.5, 0), Position = UDim2.fromOffset(textX, 4), Parent = row })
		UiKit.fit(name, 20)
		local minutes = UiKit.label({ text = if def.minutes >= 60 then (def.minutes / 60) .. " hr" else def.minutes .. " min", style = "Small", color = P.KitText, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -(textX + BUTTON_W + 12), 0.36, 0), Position = UDim2.new(0, textX, 0.52, 0), Parent = row })
		UiKit.fit(minutes, 16)
		local timer = UiKit.label({ text = "", style = "Body", font = "Title", color = P.KitText, Size = UDim2.new(0, BUTTON_W, 1, -12), Position = UDim2.new(1, -8, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = row })
		UiKit.fit(timer, 22)
		local button = UiKit.button({ key = "DR_CLAIM", style = "Small", color = P.Money, Size = UDim2.fromOffset(BUTTON_W, ROW - 14), Position = UDim2.new(1, -6, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Visible = false, Parent = row, onClick = function()
			claim(def.id)
		end })
		rows[def.id] = { timer = timer, button = button }
	end
end

local function shown(): boolean
	if not State.profile then
		return false
	end
	local location = State.location()
	if location == Location.EVENT then
		return false
	end
	return State.phase == "Ready" or (location == Location.LOBBY and LOBBY_PHASES[State.phase] == true)
end

local function refresh()
	local show = shown()
	root.Visible = show
	local start = player:GetAttribute(A.start)
	if not show or type(start) ~= "number" then
		return
	end
	local now = workspace:GetServerTimeNow()
	local played = now - start
	local daily = State.profile.daily
	local day = player:GetAttribute(A.day)
	local claimed = if type(daily) == "table" and daily.day == day then daily.claimed else nil
	resets.Text = Localize.get("DR_RESETS", DailyRewards.clock(DailyRewards.dayEnd(now) - now))
	for _, def in DailyRewards.list() do
		local row = rows[def.id]
		local state, left = DailyRewards.state(def, claimed, played)
		row.button.Visible = state == "ready"
		row.timer.Visible = state ~= "ready"
		if state == "claimed" then
			row.timer.Text = Localize.get("DR_CLAIMED")
			row.timer.TextColor3 = P.Disabled
		elseif state == "waiting" then
			row.timer.Text = DailyRewards.clock(left)
			row.timer.TextColor3 = P.KitText
		end
	end
end

function DailyRewardsUi.create()
	build()
	State.ProfileChanged:Connect(refresh)
	State.PhaseChanged:Connect(refresh)
	task.spawn(function()
		while true do
			refresh()
			task.wait(TICK)
		end
	end)
end

return DailyRewardsUi
