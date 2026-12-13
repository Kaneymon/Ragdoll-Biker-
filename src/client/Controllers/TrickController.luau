-- Detects and scores tricks:
--  * rotation tricks (flips, 360s) from how far the bike has actually turned in the air,
--  * move tricks (tailwhip, barspin), counted when the spin finishes,
--  * grabs (superman, lazy boy, can-can), counted each time the fill bar fills while held (UI/GrabBar),
--  * ragdoll poses (tuck flip, superman, starfish, Jesus flip): held while flying limp, scored like
--    a grab (fill bar and all). While posed the stick turns the body instead of pushing it,
--    and flips keep flipping on their own (Controllers/RagdollController).
-- Moves, grabs and poses are abilities: Controllers/AbilityController starts them from the ability
-- slots (begin) and lets go of them (release). The wheelie scores through award (Controllers/Wheelie).
-- Abilities score more at higher trick levels (Logic/TrickLevels; not at the daily event).
-- Landing or bailing mid-move or mid-grab loses that move. Also picks the rider's pose.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tricks = require(Shared.Config.Tricks)
local TrickScore = require(Shared.Logic.TrickScore)
local TrickLevels = require(Shared.Logic.TrickLevels)
local RiderPose = require(Shared.Logic.RiderPose)
local Ragdoll = require(Shared.Logic.Ragdoll)
local Poses = require(Shared.Config.Poses)
local State = require(script.Parent.Parent.State)
local Input = require(script.Parent.Input)
local BikeController = require(script.Parent.BikeController)
local RagdollController = require(script.Parent.RagdollController)

local TrickController = {}

local FULL_TURN = math.pi * 2
local SPIN_INPUT = 0.1

local rotationTricks = {}
for _, def in Tricks.list do
	if def.kind == "rotation" then
		table.insert(rotationTricks, def)
	end
end

local turned = { pitch = 0, yaw = 0 }
local lastCFrame = nil
local active = nil -- { def, t, ragdoll, holder } for the move or grab in progress

local function count(list, id)
	local n = 0
	for _, other in list do
		if other == id then
			n += 1
		end
	end
	return n
end

-- Trick levels count everywhere but the daily event (fair play, like its fixed stats).
local function trickLevels()
	return if State.rules().scoreOnly then {} else TrickLevels.of(State.profile)
end

-- Score a trick (a flip, a finished move, a grab tick). Tricks with maxPerRun stop scoring once
-- they've hit it (Logic/TrickScore caps them the same way). Returns true when it scored.
local function award(def, ragdoll)
	local run = State.run
	local list = if ragdoll then run.ragdollTricks else run.tricks
	if def.maxPerRun and count(list, def.id) >= def.maxPerRun then
		return false
	end
	table.insert(list, def.id)
	local levels = trickLevels()
	local bonus = TrickScore.award(run.combo, def.id, State.stats.trickBonus, TrickScore.bonusMult(State.stats), levels[def.id])
	run.multiplier = TrickScore.multiplier(run.tricks, State.stats.trickBonus, run.ragdollTricks, TrickScore.bonusMult(State.stats), levels)
	Players.LocalPlayer:SetAttribute("RunTricks", #run.tricks + #run.ragdollTricks)
	State.Trick:Fire(def, bonus, run.multiplier)
	return true
end
TrickController.award = award

local function poseJoints(poseName)
	local names = {}
	for name in Poses[poseName].joints do
		table.insert(names, name)
	end
	return names
end

-- Pull the limp body into (or let it out of) a grab pose.
local function ragdollPose(def, on)
	local character = State.character
	if not character then
		return false
	end
	if on then
		RiderPose.track(character, nil, def.pose)
	else
		RiderPose.release(character)
	end
	return Ragdoll.drive(character, poseJoints(def.pose), on)
end

local function rotationTrick(axis, direction)
	for _, def in rotationTricks do
		if def.axis == axis and (def.sign == 0 or def.sign == direction) then
			return def
		end
	end
	return nil
end

local function trackRotation()
	local chassis = BikeController.chassis()
	if not chassis then
		return
	end
	local cf = chassis.CFrame
	if lastCFrame then
		local rx, ry = lastCFrame:ToObjectSpace(cf):ToEulerAnglesXYZ()
		turned.pitch += rx
		turned.yaw += ry
	end
	lastCFrame = cf
	local needed = FULL_TURN * Tricks.FullTurnTolerance
	for axis, amount in turned do
		if math.abs(amount) >= needed then
			local direction = math.sign(amount)
			turned[axis] -= direction * FULL_TURN
			local def = rotationTrick(axis, direction)
			if def then
				award(def)
			end
		end
	end
end

local function spinJoint(def, alpha)
	local joint = BikeController.joint(def.joint)
	if joint then
		joint.Transform = CFrame.Angles(0, alpha * FULL_TURN, 0)
	end
end

local function stopActive()
	if active and active.def.kind == "move" then
		spinJoint(active.def, 0)
	elseif active and active.ragdoll then
		ragdollPose(active.def, false)
	end
	active = nil
	State.run.grabFill = nil
	State.run.trickBusy = false
	State.run.posed = false
	State.run.posedSpin = 1
	State.run.posedFlip = 0
end

-- holder = the input action holding it (the ability slot's key); a grab ends when it's let go.
local function start(def, ragdoll, holder)
	active = { def = def, t = 0, ragdoll = ragdoll, holder = holder }
	State.run.trickBusy = true
	State.run.posed = ragdoll == true
	State.run.posedSpin = if ragdoll then def.spin or 1 else 1
	State.run.posedFlip = if ragdoll then def.flip or 0 else 0
	State.TrickStarted:Fire(def, ragdoll == true)
end

local function stepActive(dt)
	if not active then
		return
	end
	local def = active.def
	if def.kind == "move" then
		active.t += dt * State.stats.trickSpeed / def.duration
		if active.t >= 1 then
			stopActive()
			award(def)
		else
			spinJoint(def, active.t)
		end
	elseif def.kind == "grab" then
		-- nothing scores until the fill bar fills; then it scores, fires the pop and loops
		active.t += dt * State.stats.trickSpeed
		local fill = Tricks.GrabFill.Time
		local ragdoll = active.ragdoll == true
		while active and active.t >= fill do
			active.t -= fill
			if award(def, ragdoll) then
				State.GrabFilled:Fire(def, State.run.combo.inARow, ragdoll)
			end
		end
		State.run.grabFill = if active then active.t / fill else nil
	end
end

-- Rider pose: the trick in progress, a pose an ability holds on the ground (the wheelie), a tuck
-- while flipping, a foot down when stopped, otherwise riding.
local function currentPose()
	if active and active.def.pose then
		return active.def.pose
	end
	if State.run.groundPose then
		return State.run.groundPose
	end
	local move = Input.move()
	if State.phase == "Air" and (math.abs(move.Z) > SPIN_INPUT or math.abs(move.X) > SPIN_INPUT) then
		return Tricks.SpinPose
	end
	if BikeController.standing() then
		return "Stand"
	end
	return "Ride"
end

local function step(dt)
	-- moves and grab ticks run in game time, so slow motion doesn't fit in more tricks (bullet time
	-- does: State.trickScale slows them far less than the world)
	if State.phase == "Air" then
		trackRotation()
		stepActive(dt * State.trickScale)
	elseif State.phase == "Ragdoll" then
		stepActive(dt * State.trickScale)
	end
	if State.character and (State.isRiding() or State.phase == "Ready") then
		RiderPose.blend(State.character, currentPose())
	end
end

-- Where rides don't pay (the lobby), each jump is its own combo.
local function freshCombo()
	local run = State.run
	run.tricks, run.ragdollTricks = {}, {}
	run.combo = TrickScore.newCombo()
	run.multiplier = Tricks.StartMultiplier
	Players.LocalPlayer:SetAttribute("RunTricks", 0)
end

local function onPhase(phase)
	if phase == "Air" then
		if not State.rules().payout then
			freshCombo()
		end
		turned.pitch, turned.yaw = 0, 0
		local chassis = BikeController.chassis()
		lastCFrame = chassis and chassis.CFrame
	else
		lastCFrame = nil
		stopActive()
	end
end

-- Start a move or grab (an ability, Controllers/AbilityController). On the bike: in the air.
-- ragdoll = a ragdoll pose: flying limp, off the ground. holder = the input action holding it.
-- Returns true when it started (one trick at a time).
function TrickController.begin(def, ragdoll: boolean, holder: string): boolean
	if active or def.balance or (def.kind ~= "move" and def.kind ~= "grab") then
		return false
	end
	if ragdoll then
		if State.phase ~= "Ragdoll" or def.kind ~= "grab" or not RagdollController.inAir() or not ragdollPose(def, true) then
			return false
		end
	elseif State.phase ~= "Air" then
		return false
	end
	start(def, ragdoll, holder)
	return true
end

-- The input holding a grab or pose was let go: it ends (moves always finish their spin).
function TrickController.release(holder: string)
	if active and active.def.kind == "grab" and active.holder == holder then
		stopActive()
	end
end

function TrickController.start()
	RunService.Heartbeat:Connect(step)
	State.PhaseChanged:Connect(onPhase)
end

return TrickController
