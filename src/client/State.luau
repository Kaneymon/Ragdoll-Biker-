-- Client-wide state and event hub. Controllers fire events here; UI and Feedback listen.
-- Nothing in here plays sounds or draws UI, so gameplay code never needs to know about effects.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Util.Signal)
local Progression = require(Shared.Logic.Progression)
local InjuryModel = require(Shared.Logic.InjuryModel)
local TrickScore = require(Shared.Logic.TrickScore)
local Tricks = require(Shared.Config.Tricks)
local Location = require(Shared.Logic.Location)
local EventRules = require(Shared.Logic.EventRules)

local State = {
	-- Phases: Loading, Ready (on bike, not moving), Riding, Air, Ragdoll, Resting, Payout
	phase = "Loading",
	profile = nil,
	stats = nil, -- all upgrade stats (bike + biker)
	gravity = workspace.Gravity, -- this rider's gravity (studs/s^2), see Controllers/RobuxEffects
	mapGravity = 1, -- share of normal gravity on the loaded map (Config/MapLighting, Controllers/MapAmbience)
	character = nil,
	run = nil,
	-- Speed of time for this rider's physics (Controllers/SlowMo). Velocities you read while it is
	-- below 1 are slowed by it too; divide by it for the real speed.
	timeScale = 1,
	-- speed of tricks and spins (Controllers/SlowMo): the same as timeScale, except in bullet time,
	-- where they slow far less than the world (Config/ImpactFx BulletTime)
	trickScale = 1,

	PhaseChanged = Signal.new(), -- (phase, previous)
	ProfileChanged = Signal.new(), -- (profile)
	StatsChanged = Signal.new(), -- (stats) upgrades, passes or power-ups changed
	RunReset = Signal.new(),
	Launched = Signal.new(), -- (how) left the ground: "hop" (bunnyhop), "kicker" (launch ramp) or "edge" (rolled off)
	Landed = Signal.new(), -- (impactSpeed, instance, material) what the wheels landed on
	Trick = Signal.new(), -- (def, bonus, pending) a trick scored into the trick bucket (held grabs score each
	-- time their bar fills); pending = the bucket's multiplier so far (Controllers/TrickBucket)
	MultBanked = Signal.new(), -- (amount, multiplier) the bucket was secured: amount added, run multiplier now
	MultLost = Signal.new(), -- (amount) the bucket was thrown away (the floor hit mid ragdoll trick)
	TrickStarted = Signal.new(), -- (def, ragdoll) a move or grab began (Controllers/TrickController)
	GrabFilled = Signal.new(), -- (def, loop, ragdoll) a held grab's fill bar filled and scored (loop 1, 2, ...)
	PosedTurn = Signal.new(), -- (axis, core) a posed ragdoll starts a full turn, "pitch" (roll) or "yaw" (spin) (Controllers/RagdollController)
	RequestBail = Signal.new(), -- (reason, extraVelocity?)
	Bailed = Signal.new(), -- (reason)
	Impact = Signal.new(), -- (part, speedChange, result, kind, surface) kind = nil (hit), "contact" or "blast";
	-- surface = the RaycastResult of what was hit, when known (Config/Surfaces sounds)
	Exploded = Signal.new(), -- (position, force)
	BoostChanged = Signal.new(), -- (boosting, fuelFraction)
	LuckyHit = Signal.new(), -- (luckyDef, nameKey, extraMoney) server rolled a lucky hit
	Payout = Signal.new(), -- (sheet)
	-- (beat) the payout sheet's animation, for sounds (Feedback/PayoutSounds): "rec" (the replay starts,
	-- UI/ReplayWindow), "bone" (bones dropped onto the x-ray), "type" (receipt letters typed), "slam" (the total lands)
	PayoutBeat = Signal.new(),
	CashedOut = Signal.new(), -- (total)
	Notify = Signal.new(), -- (textKey, ...)
	Status = Signal.new(), -- (id, ...) server confirmed a special impact: "concussion" or "limb" (limbId)
	TimeScaleChanged = Signal.new(), -- (scale, previous) slow motion
	SlowMo = Signal.new(), -- (on, kind, handover) slow motion started / finished; kind = "big", "button"
	-- or "cut" (Controllers/SlowMo); handover = it finished because a stronger kind took over
	SlowMoHit = Signal.new(), -- (part) the hit a slow-down was waiting for just happened
	BikeHit = Signal.new(), -- (part, speedChange, surface) the empty bike hit something after a bail
	-- (Controllers/WreckDetector); surface = the RaycastResult of what it hit
	ChainSlipped = Signal.new(), -- () the busted starter bike's chain slipped (Logic/StarterHandling)
	-- Abilities (workstream 3): Controllers/AbilityController and Controllers/Wheelie
	AbilitiesChanged = Signal.new(), -- (set, slot?, id?) a slot was changed here (slot = nil: just redraw)
	WheelieStarted = Signal.new(), -- () the front wheel lifts
	WheelieWarning = Signal.new(), -- () the balance needle nears looping out
	WheelieEnded = Signal.new(), -- (reason) "down" (front wheel back down), "loopout" or "cancel"
	-- workstream 8: AFK zone, server buffs
	AfkEarned = Signal.new(), -- (amount, perSecond) AFK cash since the last popup (Services/AfkService)
	Gifted = Signal.new(), -- (userId, displayName, storeItemId) someone gifted the server a buff (Logic/ServerBuffs)
	-- (step, previous) the tutorial moved on (Controllers/Tutorial): "ride", "spin", "land", "bail",
	-- "ragdoll", "missed" / "crashed" (back to the top), "upgrade", "maps", "done"; nil = not in it
	TutorialStep = Signal.new(),
}

function State.setPhase(phase)
	local previous = State.phase
	if previous ~= phase then
		State.phase = phase
		Players.LocalPlayer:SetAttribute("RunPhase", phase) -- visible to tools/tests
		State.PhaseChanged:Fire(phase, previous)
	end
end

-- Where the player is (Logic/Location) and what's allowed there.
function State.location()
	return Location.of(Players.LocalPlayer)
end

function State.rules()
	return Location.rules(State.location())
end

function State.isRiding()
	return State.phase == "Riding" or State.phase == "Air"
end

-- Upgrade stats plus whatever Robux passes / power-ups are running right now (at the daily
-- event: everyone's fixed fair stats instead, Logic/EventRules).
function State.refreshStats()
	State.stats = EventRules.stats(State.profile, workspace:GetServerTimeNow(), State.location())
	State.StatsChanged:Fire(State.stats)
end

function State.setProfile(profile)
	State.profile = profile
	State.refreshStats()
	State.ProfileChanged:Fire(profile)
end

-- Your recorded top speed (stats.highestSpeed, studs/s).
function State.recordSpeed()
	return if State.profile then State.profile.stats.highestSpeed else 0
end

function State.resetRun()
	State.run = {
		-- tricks secured into the run multiplier (Controllers/TrickBucket), sent to the server
		tricks = {},
		ragdollTricks = {}, -- poses held while ragdolling (Config/Abilities ragdoll set)
		combo = TrickScore.newCombo(),
		multiplier = Tricks.StartMultiplier, -- the secured multiplier
		-- the trick bucket: tricks not secured yet, { id, ragdoll } in the order done, and what they
		-- add to the multiplier; bankedCombo = the combo as it was at the last secure
		pending = {},
		pendingMult = 0,
		bankedCombo = TrickScore.newCombo(),
		maxSpeed = 0,
		trickBusy = false,
		grabFill = nil, -- 0..1 while a held grab's fill bar is filling (UI/GrabBar)
		posed = false, -- a ragdoll pose is held (the stick turns the body, Controllers/RagdollController)
		posedSpin = 1, -- how much faster it turns in that pose (Config/Abilities spin)
		posedFlip = 0, -- the pose keeps flipping on its own this way (Config/Abilities flip; 0 = no)
		groundPose = nil, -- rider pose an ability holds on the ground (the wheelie), over Ride/Stand
		wheelie = nil, -- while wheelying: { needle, balanced, warning, holder } (UI/BalanceBar)
		report = InjuryModel.new(),
	}
	State.RunReset:Fire()
end

State.resetRun()

return State
