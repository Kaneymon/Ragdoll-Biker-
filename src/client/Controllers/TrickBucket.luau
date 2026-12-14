-- The trick bucket: every trick scores into a temporary multiplier first (State.run.pending), and
-- only counts towards the run's multiplier once it's secured:
--  * on the bike: land on the wheels (Controllers/TrickController banks it as they touch down, and
--    when a wheelie's front wheel comes back down). A landing harder than the Seat takes still
--    counts (secured, then the rider is thrown). A crash landing (bad angle, sideslip, mid-move),
--    riding into something or looping out a wheelie throws it away (Controllers/BikeController,
--    Controllers/Wheelie).
--  * off the bike: hit the floor while not holding a ragdoll trick. Hitting the floor mid ragdoll
--    trick throws the whole bucket away (MultLost), that trick with it.
-- Bailing (the Bail key, a bomb, a hazard) keeps the bucket: bike tricks still in it are secured
-- (or lost) by the body's floor hit.
-- Only secured tricks go to the server (State.run.tricks / ragdollTricks), so the payout agrees.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tricks = require(Shared.Config.Tricks)
local TrickScore = require(Shared.Logic.TrickScore)
local TrickLevels = require(Shared.Logic.TrickLevels)
local State = require(script.Parent.Parent.State)

local TrickBucket = {}

-- Trick levels count everywhere but the daily event (fair play, like its fixed stats).
local function trickLevels()
	return if State.rules().scoreOnly then {} else TrickLevels.of(State.profile)
end

-- The secured lists, plus the bucket's tricks when withPending (bike ones after the bike's,
-- ragdoll ones after the ragdoll's, the same order the server scores them in).
local function lists(withPending: boolean)
	local run = State.run
	local bike, ragdoll = table.clone(run.tricks), table.clone(run.ragdollTricks)
	if withPending then
		for _, entry in run.pending do
			table.insert(if entry.ragdoll then ragdoll else bike, entry.id)
		end
	end
	return bike, ragdoll
end

local function multiplier(bike, ragdoll)
	return TrickScore.multiplier(bike, State.stats.trickBonus, ragdoll, TrickScore.bonusMult(State.stats), trickLevels())
end

-- A copy of a combo (Logic/TrickScore newCombo), its seen set too.
local function copyCombo(combo)
	local copy = table.clone(combo)
	copy.seen = table.clone(combo.seen or {})
	return copy
end

local function round(value: number): number
	return math.floor(value * 100 + 0.5) / 100
end

-- Times a trick is in the run so far, secured or not (Logic/TrickScore maxPerRun).
local function used(id: string, ragdoll: boolean): number
	local run = State.run
	local n = 0
	for _, other in if ragdoll then run.ragdollTricks else run.tricks do
		if other == id then
			n += 1
		end
	end
	for _, entry in run.pending do
		if entry.id == id and entry.ragdoll == ragdoll then
			n += 1
		end
	end
	return n
end

local function countAttribute()
	local run = State.run
	Players.LocalPlayer:SetAttribute("RunTricks", #run.tricks + #run.ragdollTricks + #run.pending)
end

-- A trick scored (a flip, a finished move, a grab fill): into the bucket. Returns its bonus, or nil
-- when it can't score (a trick with maxPerRun that has hit it).
function TrickBucket.add(def, ragdoll: boolean?): number?
	local run = State.run
	ragdoll = ragdoll == true
	if def.maxPerRun and used(def.id, ragdoll) >= def.maxPerRun then
		return nil
	end
	table.insert(run.pending, { id = def.id, ragdoll = ragdoll })
	local bonus = TrickScore.award(run.combo, def.id, State.stats.trickBonus, TrickScore.bonusMult(State.stats), trickLevels()[def.id])
	run.pendingMult = round(multiplier(lists(true)) - run.multiplier)
	countAttribute()
	return bonus
end

function TrickBucket.has(): boolean
	return #State.run.pending > 0
end

-- Secure the bucket: its tricks join the run multiplier.
function TrickBucket.bank()
	local run = State.run
	if #run.pending == 0 then
		return
	end
	local amount = run.pendingMult
	run.tricks, run.ragdollTricks = lists(true)
	table.clear(run.pending)
	run.pendingMult = 0
	run.multiplier = multiplier(run.tricks, run.ragdollTricks)
	run.bankedCombo = copyCombo(run.combo)
	State.MultBanked:Fire(amount, run.multiplier)
end

-- Throw the bucket away. The combo goes back to how it was at the last secure, so the next trick
-- scores the way the server will score it.
function TrickBucket.lose()
	local run = State.run
	if #run.pending == 0 then
		return
	end
	local amount = run.pendingMult
	table.clear(run.pending)
	run.pendingMult = 0
	run.combo = copyCombo(run.bankedCombo)
	countAttribute()
	State.MultLost:Fire(amount)
end

-- The body hit the floor (or came to rest): mid ragdoll trick loses the bucket, otherwise it's secured.
function TrickBucket.settle(midTrick: boolean)
	if midTrick then
		TrickBucket.lose()
	else
		TrickBucket.bank()
	end
end

-- Empty everything, secured or not, without a fuss (where each jump is its own combo: the lobby).
function TrickBucket.reset()
	local run = State.run
	run.tricks, run.ragdollTricks = {}, {}
	table.clear(run.pending)
	run.pendingMult = 0
	run.combo = TrickScore.newCombo()
	run.bankedCombo = TrickScore.newCombo()
	run.multiplier = Tricks.StartMultiplier
	countAttribute()
end

return TrickBucket
