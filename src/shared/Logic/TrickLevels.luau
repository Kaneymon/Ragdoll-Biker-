-- Trick levels (Config/Tricks Levels): the abilities (Config/Abilities) level up as you use them.
-- profile.trickUses = { id -> uses }. Pure: the server counts the uses at the cash out
-- (Services/RunTracker), and both sides score a trick at its level (Logic/TrickScore).
local Config = script.Parent.Parent.Config
local Tricks = require(Config.Tricks)
local Abilities = require(Config.Abilities)

local TrickLevels = {}

local L = Tricks.Levels
TrickLevels.Max = #L.Uses

local kindOf = {}
for _, def in Abilities.list do
	kindOf[def.id] = def.kind
end

-- Level for this many uses, and the uses the next level needs (nil at the top).
function TrickLevels.level(uses: number): (number, number?)
	local level = 0
	for i, need in L.Uses do
		if uses >= need then
			level = i
		else
			return level, need
		end
	end
	return level, nil
end

-- What a trick at this level scores, x its usual bonus.
function TrickLevels.mult(level: number?): number
	return 1 + L.PerLevel * (level or 0)
end

-- Uses of one trick so far.
function TrickLevels.uses(profile, id: string): number
	local saved = profile and profile.trickUses
	local n = type(saved) == "table" and saved[id]
	return if type(n) == "number" then n else 0
end

-- Every trick's level: { id -> level } (only the ones above 0).
function TrickLevels.of(profile)
	local levels = {}
	local saved = profile and profile.trickUses
	if type(saved) ~= "table" then
		return levels
	end
	for id, uses in saved do
		if kindOf[id] and type(uses) == "number" then
			local level = TrickLevels.level(uses)
			if level > 0 then
				levels[id] = level
			end
		end
	end
	return levels
end

-- Uses in one run's trick list (Logic/TrickScore ids): every move is a use; a grab or wheelie
-- scores a tick at a time, so a run of the same grab's ticks is one use. Flips aren't abilities and
-- aren't counted. Returns { id -> uses }.
function TrickLevels.count(list): { [string]: number }
	local counts = {}
	local previous = nil
	for _, id in list or {} do
		local kind = kindOf[id]
		if kind and (kind == "move" or id ~= previous) then
			counts[id] = (counts[id] or 0) + 1
		end
		previous = id
	end
	return counts
end

return TrickLevels
