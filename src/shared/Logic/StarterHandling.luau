-- The busted starter bike: how its wobble, pull, sluggish steering and chain slips fade out as the
-- repairs (Config/BikeUpgrades, profile.bike levels) are bought. Tuning in Config/StarterHandling.
-- Pure. Controllers/BikeController keeps one state per ride (new / refresh) and asks it each
-- ground step how to bend the steering (steer), the pedal push (drive) and the lean (lean). The
-- server (busted parts on the bike model) and the shop (fix text, respawn) use the repair maths
-- (severity, repaired, busted, lookKey, fixing).
local Config = script.Parent.Parent.Config
local Starter = require(Config.StarterHandling)

local StarterHandling = {}

local SYMPTOMS = { "Wobble", "Pull", "Sluggish", "ChainSlip" }
local TAU = math.pi * 2
local DRIFT_RATE = 2 -- how fast the wobble speed wanders (share of its range a second)

-- Repair maths ------------------------------------------------------------------
-- How much one repair has done of its fixing (0..1), when `over` levels of it do it all.
local function fixed(levels, id, over)
	return math.clamp((levels[id] or 0) / over, 0, 1)
end

-- Strength of one symptom: 1 on a brand new busted bike, 0 once its repairs are done. Each repair
-- takes its weight share off what the others left. over = levels that do all the fixing (nil =
-- the symptom's own `levels`, or FixLevels).
local function strength(spec, levels, over)
	over = over or spec.levels or Starter.FixLevels
	local left = 1
	for id, weight in spec.fixedBy do
		left *= 1 - math.clamp(weight, 0, 1) * fixed(levels, id, over)
	end
	return left
end

-- Every symptom's strength for these repair levels (profile.bike; missing ids count as 0):
-- { Wobble, Pull, Sluggish, ChainSlip }, each 0..1.
function StarterHandling.severity(levels)
	local result = {}
	for _, name in SYMPTOMS do
		result[name] = strength(Starter[name], levels or {})
	end
	return result
end

-- Share of the starter fixing done, counting every symptom as fixed at FixLevels: 0 = brand new
-- busted bike, 1 = every symptom's repairs at FixLevels.
function StarterHandling.repaired(levels)
	local left = 0
	for _, name in SYMPTOMS do
		left += strength(Starter[name], levels or {}, Starter.FixLevels)
	end
	return 1 - left / #SYMPTOMS
end

-- True while this repair still has fixing to do (below Config FixLevels).
function StarterHandling.fixing(levels, id)
	return Starter.FixKeys[id] ~= nil and fixed(levels or {}, id, Starter.FixLevels) < 1
end

-- Text key for what this repair fixes (shop cards), or nil.
function StarterHandling.fixKey(id)
	return Starter.FixKeys[id]
end

-- Bike parts still busted for these repairs: { [part name] = true } (Config Parts). The server
-- builds those parts from the busted model (World/BikeBuilder).
function StarterHandling.busted(levels)
	local result = {}
	for id, parts in Starter.Parts do
		if fixed(levels or {}, id, Starter.FixLevels) < 1 then
			for _, name in parts do
				result[name] = true
			end
		end
	end
	return result
end

-- A string that changes whenever a repair changes the bike's look (the shop respawns the bike then).
function StarterHandling.lookKey(levels)
	local ids = {}
	for id in Starter.Parts do
		if fixed(levels or {}, id, Starter.FixLevels) < 1 then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return table.concat(ids, ",")
end

-- One ride ---------------------------------------------------------------------
-- A fresh ride's handling state. levels = profile.bike, rng = a Random (a new one when nil).
function StarterHandling.new(levels, rng)
	local state = {
		rng = rng or Random.new(),
		severity = nil, -- set by refresh
		phase = 0, -- where the wobble is in its weave (radians)
		drift = 0, -- -1..1: the wobble speeds up and slows down a little
		speedShare = 0, -- speed / FullSpeed (0..1) at the last steer step
		steer = 0, -- the turn the sluggish steering has reached (radians/s)
		slip = 0, -- seconds left of a chain slip
		gap = 0, -- seconds before the chain can slip again
	}
	StarterHandling.refresh(state, levels)
	return state
end

-- New repair levels mid-ride (a repair bought while riding round the lobby).
function StarterHandling.refresh(state, levels)
	state.severity = StarterHandling.severity(levels)
end

-- The turn to use for one ground step (radians/s, + = left like the bike's heading).
-- turn = the stick's turn, already scaled by falloff (the bike's own turn falloff at speed, 0..1),
-- speed = ground speed (studs/s), dt = step seconds.
function StarterHandling.steer(state, turn, falloff, speed, dt)
	local severity = state.severity
	-- sluggish: the stick turns less, and the steering lags behind it
	local sluggish = severity.Sluggish
	local target = turn * (1 - (1 - Starter.Sluggish.Scale) * sluggish)
	if sluggish > 0 then
		state.steer += (target - state.steer) * (1 - math.exp(-dt * Starter.Sluggish.Response / sluggish))
	else
		state.steer = target
	end
	-- wobble and pull: nothing when stopped, full strength from FullSpeed
	local wobble = Starter.Wobble
	state.speedShare = math.clamp(speed / Starter.FullSpeed, 0, 1)
	state.drift = math.clamp(state.drift + (state.rng:NextNumber() * 2 - 1) * DRIFT_RATE * dt, -1, 1)
	state.phase = (state.phase + TAU * wobble.Rate * (1 + wobble.Drift * state.drift) * dt) % TAU
	local weave = wobble.Turn * severity.Wobble * math.sin(state.phase)
	local pull = -Starter.Pull.Side * Starter.Pull.Turn * severity.Pull
	return state.steer + (weave + pull) * state.speedShare * falloff
end

-- Degrees the wobble rocks the bike right now (added to its lean).
function StarterHandling.lean(state)
	return Starter.Wobble.Lean * state.severity.Wobble * state.speedShare * math.cos(state.phase)
end

-- Pedalling for one ground step (pedalling = the pedal input is held). Returns the share of the
-- pedal push that reaches the back wheel (0 while the chain has slipped, else 1) and true on the
-- step a slip starts.
function StarterHandling.drive(state, pedalling, dt)
	local chain = Starter.ChainSlip
	state.gap = math.max(0, state.gap - dt)
	if state.slip > 0 then
		state.slip = math.max(0, state.slip - dt)
		if state.slip == 0 then
			state.gap = chain.Gap
		end
		return 0, false
	end
	local rate = chain.Rate * state.severity.ChainSlip
	if pedalling and rate > 0 and state.gap == 0 and state.rng:NextNumber() < 1 - math.exp(-rate * dt) then
		state.slip = chain.Time[1] + (chain.Time[2] - chain.Time[1]) * state.rng:NextNumber()
		return 0, true
	end
	return 1, false
end

-- How much faster the pedals spin right now (they spin free while the chain has slipped).
function StarterHandling.crankSpin(state)
	return if state.slip > 0 then Starter.ChainSlip.CrankSpin else 1
end

return StarterHandling
