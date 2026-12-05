-- The lobby AFK corner (Config/Lobby afk, Logic/AfkPay): players who stay on the rug (on or off
-- their bike) earn cash every second, at a rate that climbs the longer they stay. Every popupEvery
-- seconds they get an AfkEarned popup with what they made since the last one, along with a fresh
-- profile snapshot (money isn't pushed every second). Leaving the rug starts the climb again.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Lobby = require(Shared.Config.Lobby)
local Location = require(Shared.Logic.Location)
local Progression = require(Shared.Logic.Progression)
local AfkPay = require(Shared.Logic.AfkPay)
local Net = require(Shared.Net)
local DataService = require(script.Parent.DataService)

local AfkService = {}

local TICK = 1
local HEIGHT = 12 -- how far above the rug still counts as on it
-- player -> { seconds = time on the rug, carry = cash under $1 not paid yet, window = cash paid
-- since the last popup, sincePopup = seconds since the last popup, rate = cash per second now }
local sessions = {}

local function onRug(player, rug)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or Location.of(player) ~= Location.LOBBY then
		return false
	end
	local offset = root.Position - rug.Position
	return Vector2.new(offset.X, offset.Z).Magnitude <= Lobby.afk.radius and math.abs(offset.Y) < HEIGHT
end

-- The popup for what was earned since the last one, with the new money.
local function flush(player, session)
	if session.window > 0 then
		Net.event("AfkEarned"):FireClient(player, session.window, session.rate)
		DataService.push(player)
	end
	session.window = 0
	session.sincePopup = 0
end

-- One second on the rug: pay the current rate (whole dollars, the rest carries over).
local function payTick(player, session)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	session.seconds += TICK
	session.rate = AfkPay.rate(profile, session.seconds, Progression.effects(profile, os.time()).payoutMult)
	local cash = session.carry + session.rate * TICK
	local whole = math.floor(cash)
	session.carry = cash - whole
	if whole > 0 then
		profile.money += whole -- pushed with the next popup (flush)
		session.window += whole
	end
	session.sincePopup += TICK
	if session.sincePopup >= Lobby.afk.popupEvery then
		flush(player, session)
	end
end

local function watch(rug)
	while true do
		task.wait(TICK)
		for _, player in Players:GetPlayers() do
			local session = sessions[player]
			if onRug(player, rug) then
				if not session then
					session = { seconds = 0, carry = 0, window = 0, sincePopup = 0, rate = 0 }
					sessions[player] = session
				end
				payTick(player, session)
			elseif session then
				flush(player, session) -- show what was earned since the last popup
				sessions[player] = nil -- the climb starts again next time
			end
		end
	end
end

function AfkService.start()
	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil
	end)
	task.spawn(function()
		watch(workspace:WaitForChild("World"):WaitForChild("Lobby"):WaitForChild("Afk"):WaitForChild("AfkZone"))
	end)
end

return AfkService
