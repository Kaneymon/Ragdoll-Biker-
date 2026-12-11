-- Playtime reward rules (Config/DailyRewards), shared by Services/DailyRewardService and UI/DailyRewards.
-- profile.daily = { day = UTC day number, played = seconds played that day (saved), claimed = id -> true }
local Config = script.Parent.Parent.Config
local DailyConfig = require(Config.DailyRewards)

local DailyRewards = {}

local DAY = 24 * 60 * 60

function DailyRewards.list()
	return DailyConfig.list
end

function DailyRewards.def(id)
	for _, def in DailyConfig.list do
		if def.id == id then
			return def
		end
	end
	return nil
end

-- The UTC day number of a unix time, and the unix time that day ends (midnight UTC).
function DailyRewards.day(now: number): number
	return now // DAY
end

function DailyRewards.dayEnd(now: number): number
	return (now // DAY + 1) * DAY
end

-- profile.daily for today: a save from an earlier day starts over (0 played, nothing claimed).
-- Cleans up bad saved values in place. Returns it.
function DailyRewards.today(profile, now: number)
	local daily = profile.daily
	if type(daily) ~= "table" then
		daily = {}
		profile.daily = daily
	end
	local today = DailyRewards.day(now)
	if daily.day ~= today or type(daily.played) ~= "number" or type(daily.claimed) ~= "table" then
		daily.day, daily.played, daily.claimed = today, 0, {}
	end
	return daily
end

-- "ready" (minutes reached, not claimed), "claimed", or "waiting" plus the seconds still to play.
function DailyRewards.state(def, claimed, played: number): (string, number)
	if claimed and claimed[def.id] then
		return "claimed", 0
	end
	local left = def.minutes * 60 - played
	if left <= 0 then
		return "ready", 0
	end
	return "waiting", left
end

-- "9m 53s", or "1h 29m" for an hour or more (the REWARDS window's gift timers).
function DailyRewards.short(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	local h, m, s = seconds // 3600, seconds % 3600 // 60, seconds % 60
	if h > 0 then
		return string.format("%dh %dm", h, m)
	end
	return string.format("%dm %ds", m, s)
end

-- "4:59" / "1:05:00" for a countdown in seconds.
function DailyRewards.clock(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	local h, m, s = seconds // 3600, seconds % 3600 // 60, seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

return DailyRewards
