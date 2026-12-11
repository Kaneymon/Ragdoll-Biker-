-- Playtime rewards (Config/DailyRewards, Logic/DailyRewards, UI/DailyRewards): counts how long each
-- player has played today and gives a reward when they claim one whose minutes they've reached.
-- Today's playtime lives in profile.daily.played; the time since it was last written there is
-- added every saveEvery seconds and when the player leaves. The client draws the countdowns from
-- two Player attributes (Config/DailyRewards attributes): when today's counting started (server
-- time) and which UTC day it is, so nothing is sent every second.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local DailyConfig = require(Shared.Config.DailyRewards)
local DailyRewards = require(Shared.Logic.DailyRewards)
local Progression = require(Shared.Logic.Progression)
local Abilities = require(Shared.Logic.Abilities)
local Net = require(Shared.Net)
local Localize = require(Shared.Services.Localize)
local Format = require(Shared.Util.Format)
local DataService = require(script.Parent.DataService)

local DailyRewardService = {}

local A = DailyConfig.attributes
local GRACE = 2 -- seconds of clock difference allowed on a claim
local counting = {} -- player -> os.time() the playtime since then isn't in profile.daily.played yet

local function now(): number
	return os.time()
end

-- Writes the playtime counted since the last write into the profile (starting over on a new day),
-- and refreshes the attributes. Returns profile.daily (nil without a profile).
local function commit(player)
	local profile = DataService.get(player)
	local since = counting[player]
	if not profile or not since then
		return nil
	end
	local t = now()
	local before = profile.daily and profile.daily.day
	local daily = DailyRewards.today(profile, t)
	if before == daily.day then
		daily.played += math.max(0, t - since)
	else
		-- a new day: only the time since midnight counts towards it
		daily.played = math.max(0, t - math.max(since, daily.day * 24 * 60 * 60))
	end
	counting[player] = t
	player:SetAttribute(A.start, t - daily.played)
	player:SetAttribute(A.day, daily.day)
	if before ~= nil and before ~= daily.day then
		DataService.push(player) -- the claimed list went back to empty
	end
	return daily
end

-- Gives one reward. Returns the note to show (key, args...).
local function grant(profile, def, t)
	if def.kind == "money" then
		profile.money += def.amount
		return "NOTE_DAILY_MONEY", Format.money(def.amount)
	elseif def.kind == "buff" then
		local ends = profile.powerups[def.buff] or 0
		if def.untilDayEnd then
			profile.powerups[def.buff] = math.max(ends, DailyRewards.dayEnd(t))
		else
			profile.powerups[def.buff] = math.max(t, ends) + def.seconds
		end
		return "NOTE_DAILY_BUFF", Localize.get(def.nameKey)
	elseif def.kind == "trick" then
		local trick = Abilities.def(def.trick)
		if trick and not Abilities.owns(profile, trick.id) then
			profile.abilities.owned[trick.id] = true
			Abilities.autoEquip(profile, trick)
			return "NOTE_TRICK_UNLOCKED", Localize.get(trick.nameKey)
		end
		profile.money += def.ownedMoney
		return "NOTE_DAILY_MONEY", Format.money(def.ownedMoney)
	elseif def.kind == "cosmetic" then
		for _, entry in def.cosmetics do
			local cosmetic = Progression.cosmetic(entry.kind, entry.id)
			local slot = profile[entry.kind]
			if cosmetic and slot and not slot.owned[entry.id] then
				slot.owned[entry.id] = true
				return "NOTE_DAILY_COSMETIC", Localize.get(cosmetic.nameKey)
			end
		end
		profile.money += def.ownedMoney
		return "NOTE_DAILY_MONEY", Format.money(def.ownedMoney)
	end
	return "NOTE_ERROR"
end

local function onClaim(player, id)
	local def = DailyRewards.def(id)
	local daily = commit(player)
	if not def or not daily then
		return false, "NOTE_ERROR"
	end
	local state = DailyRewards.state(def, daily.claimed, daily.played + GRACE)
	if state ~= "ready" then
		return false, if state == "claimed" then "NOTE_DAILY_CLAIMED" else "NOTE_DAILY_NOT_YET"
	end
	local note
	DataService.update(player, function(profile)
		daily.claimed[def.id] = true
		note = table.pack(grant(profile, def, now()))
	end)
	return true, table.unpack(note, 1, note.n) -- the client's reward popup shows it (UI/DailyRewards)
end

local function onLoaded(player)
	counting[player] = now()
	commit(player)
end

function DailyRewardService.start()
	Net.func("ClaimDailyReward").OnServerInvoke = onClaim
	DataService.Loaded:Connect(onLoaded)
	for _, player in Players:GetPlayers() do
		if DataService.get(player) and not counting[player] then
			onLoaded(player)
		end
	end
	-- (DataService saves on PlayerRemoving too; this write is best effort, the regular one below
	-- keeps the loss to under saveEvery seconds either way)
	Players.PlayerRemoving:Connect(function(player)
		commit(player)
		counting[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(DailyConfig.saveEvery)
			for player in counting do
				if player.Parent then
					commit(player)
				else
					counting[player] = nil
				end
			end
		end
	end)
end

return DailyRewardService
