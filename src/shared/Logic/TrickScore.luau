-- Trick lookup and multiplier maths (shared so the client HUD and server payout agree).
-- Tricks are the flips (Config/Tricks) and the abilities (Config/Abilities: moves, grabs, the
-- wheelie and the ragdoll poses), looked up by id.
-- The combo mult (Config/Tricks Combo): every bonus is x the combo mult. A trick not done yet in
-- this combo raises it (UniqueMult); the same trick again, back to back, lowers it (RepeatMult)
-- once FreeInARow is used up (flips and spins get a few free). Anything else leaves it as it is.
-- A held grab scores each time its fill bar fills (Config/Tricks GrabFill); the fills are repeats of
-- the same id, so a grab counts once for the combo mult, and each loop of the bar is worth more
-- (GrabFill.Growth). The wheelie keeps its flat ticks.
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
	return { lastTrick = nil, inARow = 0, seen = {}, mult = 1 }
end

-- Move the combo mult for doing `def` next (updates the combo).
local function stepCombo(combo, def)
	local C = Tricks.Combo
	local id = def.id
	if combo.lastTrick == id then
		combo.inARow += 1
		if def.kind == "grab" then
			return -- the next fill of the same grab (or the same grab again straight after)
		end
		local free = C.FreeInARow[def.kind] or C.FreeInARow.default
		if combo.inARow > free then
			combo.mult = math.max(combo.mult * C.RepeatMult, C.Min)
		end
	else
		combo.inARow = 1
		if not combo.seen[id] then
			combo.seen[id] = true
			combo.mult = math.min(combo.mult * C.UniqueMult, C.Max)
		end
	end
	combo.lastTrick = id
end

-- x on a grab fill's bonus for its loop of the fill bar (1 = the first fill). The wheelie: 1.
function TrickScore.grabLoopMult(def, loop: number): number
	if def.kind ~= "grab" or def.balance then
		return 1
	end
	local G = Tricks.GrabFill
	return math.min(1 + (loop - 1) * G.Growth, G.MaxMult)
end

-- HUD colour for a combo mult: red (spamming) -> green (neutral) -> gold (a varied line).
function TrickScore.comboColor(mult: number): Color3
	local stops = Tricks.Combo.Colors
	if mult <= stops[1].mult then
		return stops[1].color
	end
	for i = 2, #stops do
		local a, b = stops[i - 1], stops[i]
		if mult <= b.mult then
			local t = math.log(mult / a.mult) / math.log(b.mult / a.mult)
			return a.color:Lerp(b.color, t)
		end
	end
	return stops[#stops].color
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
	stepCombo(combo, def)
	return (def.bonus + upgrade) * combo.mult * TrickScore.grabLoopMult(def, combo.inARow) * (trickMult or 1) * TrickLevels.mult(level)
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
