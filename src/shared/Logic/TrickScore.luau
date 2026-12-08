-- Trick lookup and multiplier maths (shared so the client HUD and server payout agree).
-- Tricks are the flips (Config/Tricks) and the abilities (Config/Abilities: moves, grabs, the
-- wheelie and the ragdoll poses), looked up by id.
-- Variety rules: a move/grab worth more after a different trick, a flip worth more after a
-- different flip. Grab ticks are repeats of the same id, so only the first tick gets variety.
-- A trick with maxPerRun scores at most that many times in a run (later entries add nothing).
-- An ability's bonus also grows with its trick level (Logic/TrickLevels; levels = { id -> level }).
local Tricks = require(script.Parent.Parent.Config.Tricks)
local Abilities = require(script.Parent.Parent.Config.Abilities)
local TrickLevels = require(script.Parent.TrickLevels)

local TrickScore = {}

local byId = {}
for _, list in { Tricks.list, Abilities.list } do
	for _, def in list do
		byId[def.id] = def
	end
end

function TrickScore.def(id)
	return byId[id]
end

-- What every trick bonus is multiplied by: the Aura Farmer Cape (stats.trickMult) x the 2x Trick
-- Multiplier server buff (stats.trickBonusMult, or the buff as it was at the bail: serverBuff).
function TrickScore.bonusMult(stats, serverBuff: number?): number
	return (stats.trickMult or 1) * (serverBuff or stats.trickBonusMult or 1)
end

function TrickScore.newCombo()
	return { lastTrick = nil, lastFlip = nil }
end

-- Bonus for doing `id` next in this combo (updates the combo). trickMult = x on the whole bonus
-- (TrickScore.bonusMult: the Aura Farmer Cape x the 2x Trick Multiplier server buff; nil = 1).
-- level = the trick's level (Logic/TrickLevels; nil = 0). Ragdoll poses score their own bonus.
function TrickScore.award(combo, id, trickBonus, trickMult, level)
	local def = byId[id]
	if not def then
		return 0
	end
	local upgrade = if def.kind == "grab" then trickBonus * Tricks.GrabUpgradeShare else trickBonus
	local bonus = def.bonus + upgrade
	if def.kind == "rotation" then
		if combo.lastFlip and combo.lastFlip ~= id then
			bonus *= Tricks.FlipVariety
		end
		combo.lastFlip = id
	elseif combo.lastTrick and combo.lastTrick ~= id then
		bonus *= Tricks.TrickVariety
	end
	combo.lastTrick = id
	return bonus * (trickMult or 1) * TrickLevels.mult(level)
end

-- Riding tricks first, then poses held while ragdolling (same combo). levels = { id -> trick
-- level } (Logic/TrickLevels.of; nil = all 0).
function TrickScore.multiplier(trickIds, trickBonus, ragdollIds, trickMult, levels)
	local combo = TrickScore.newCombo()
	local mult = Tricks.StartMultiplier
	local count = 0
	local perId = {} -- times each trick has scored (maxPerRun)
	for _, list in { trickIds, ragdollIds or {} } do
		for _, id in list do
			count += 1
			if count > Tricks.MaxTricksPerRun then
				break
			end
			local def = byId[id]
			perId[id] = (perId[id] or 0) + 1
			if not (def and def.maxPerRun and perId[id] > def.maxPerRun) then
				mult += TrickScore.award(combo, id, trickBonus, trickMult, levels and levels[id])
			end
		end
	end
	return math.floor(mult * 100 + 0.5) / 100
end

return TrickScore
