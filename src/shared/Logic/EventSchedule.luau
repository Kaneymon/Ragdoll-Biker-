-- When the daily event happens (Config/Event). Pure maths on UTC unix time, so every server (and
-- every client) gets the same answer without talking to each other.
-- Each UTC day (unix time // 86400) has one event. Its start (when the call to join goes out) is a
-- pseudo-random second of that day, picked by hashing the day number with Config/Event.salt, and
-- kept early enough that the whole event (join + live + ending + results) ends inside the day.
local Event = require(script.Parent.Parent.Config.Event)

local EventSchedule = {}

local DAY = 86400
local TWO_32 = 4294967296

-- a * b mod 2^32 without losing precision (Luau numbers are doubles: exact only up to 2^53)
local function mul32(a: number, b: number): number
	local low, high = a % 65536, a // 65536
	return (low * b + ((high * b) % 65536) * 65536) % TWO_32
end

-- A well-mixed 32-bit hash of a whole number ("lowbias32", Chris Wellons).
function EventSchedule.hash(n: number): number
	local x = n % TWO_32
	x = bit32.bxor(x, bit32.rshift(x, 16))
	x = mul32(x, 0x7feb352d)
	x = bit32.bxor(x, bit32.rshift(x, 15))
	x = mul32(x, 0x846ca68b)
	x = bit32.bxor(x, bit32.rshift(x, 16))
	return x
end

-- Seconds from the call to join to the end of the results.
function EventSchedule.span(): number
	return Event.joinWindow + Event.duration + Event.grace + Event.results
end

-- The UTC day a unix time falls in.
function EventSchedule.day(now: number): number
	return now // DAY
end

-- Unix time the event of a UTC day starts (the call to join).
function EventSchedule.startOf(day: number): number
	local room = DAY - EventSchedule.span()
	local offset = EventSchedule.hash(day * 7919 + Event.salt) % room
	return day * DAY + offset
end

-- The next event start that a player can still join: today's if its join window hasn't closed
-- yet (it may already be open), else tomorrow's.
function EventSchedule.nextStart(now: number): number
	local today = EventSchedule.startOf(EventSchedule.day(now))
	if now < today + Event.joinWindow then
		return today
	end
	return EventSchedule.startOf(EventSchedule.day(now) + 1)
end

-- Is a scheduled join window open right now? Returns its start, or nil.
function EventSchedule.joinOpen(now: number): number?
	local start = EventSchedule.nextStart(now)
	if now >= start and now < start + Event.joinWindow then
		return start
	end
	return nil
end

-- "HH:MM:SS" for a number of seconds (negative counts as 0).
function EventSchedule.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d:%02d", s // 3600, (s // 60) % 60, s % 60)
end

-- "M:SS" for a number of seconds (shorter, for the live board).
function EventSchedule.short(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

return EventSchedule
