-- The tutorial's steps on this client (Config/Tutorial, server side Services/TutorialService).
-- Runs while the player is on Home Street (Logic/Location TUTORIAL) and hasn't finished it
-- (profile.tutorialDone), and fires State.TutorialStep for UI/TutorialPrompts and
-- Feedback/TutorialAudio. The run steps:
--   ride     on the bike at the top: "Press W to ride" (the HUD's own start prompt)
--   spin     off the kicker: a fixed launch (Config/Tutorial launch) and slow motion; hold to spin
--   land     a spin (any rotation trick) scored: land it
--   bail     landed after a spin: bail
--   ragdoll  bailed: the ragdoll run, then the payout sheet (the fixed tutorial cash)
--   missed / crashed  landed without a spin, or crashed: back to the top after a moment
-- Once that's paid, the menu steps come from the save (UI/TutorialPrompts points an arrow at the
-- buttons; nothing opens by itself, and they can ride again between steps):
--   upgrade  nothing bought yet: buy an upgrade
--   maps     bought something: buy Hill and Park in the Maps window (it costs whatever's left)
--   go       own it: RIDE HERE (reaching it finishes the tutorial, Services/TutorialService)
-- nil = not in the tutorial.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.Tutorial)
local Location = require(Shared.Logic.Location)
local TutorialRules = require(Shared.Logic.TutorialRules)
local Net = require(Shared.Net)
local State = require(script.Parent.Parent.State)
local BikeController = require(script.Parent.BikeController)
local SlowMo = require(script.Parent.SlowMo)

local Tutorial = {}

local KICKER_REACH = 40 -- a launch counts as the kicker jump from this far before the lip on
local RUN_STEPS = { ride = true, spin = true, land = true } -- a bail now is a crash

local step = nil
local paid = false -- cashed out the starter cash this visit (before the save says so)

local function inTutorial()
	local profile = State.profile
	return State.location() == Location.TUTORIAL and profile ~= nil and profile.tutorialDone ~= true
end

local function setStep(new)
	local previous = step
	if new == previous then
		return
	end
	step = new
	State.TutorialStep:Fire(new, previous)
end

-- Everything an upgrade purchase can raise, summed (bike repairs, ramp, lane, biker items).
local function levels(profile)
	local total = profile.rampLevel or 0
	for _, level in profile.bike or {} do
		total += level
	end
	for key, level in profile.lane or {} do
		if type(level) == "number" then
			total += level
		elseif key == "launchers" then
			for _ in level do
				total += 1
			end
		end
	end
	for _, level in (profile.items and profile.items.owned) or {} do
		total += level
	end
	return total
end

local function restart(reason)
	setStep(reason)
	task.delay(Config.restartDelay, function()
		if step == reason and inTutorial() then
			Net.event("TutorialRestart"):FireServer()
		end
	end)
end

-- The menu step the save is at (after the starter cash is paid).
local function menuStep(profile): string
	if next(profile.maps.owned) then
		return "go"
	elseif levels(profile) > 0 then
		return "maps"
	end
	return "upgrade"
end

local function hasPaid(): boolean
	return paid or (State.profile ~= nil and State.profile.tutorialPaid == true)
end

-- The step a fresh bike at the top starts on.
local function onReady()
	if hasPaid() then
		setStep(menuStep(State.profile))
	else
		setStep("ride")
	end
end

-- Off the kicker (or off the end of the run-in beside it): the same jump for everyone.
local function onLaunched(how)
	if step ~= "ride" or (how ~= "kicker" and how ~= "edge") then
		return
	end
	local chassis = BikeController.chassis()
	local lipZ = TutorialRules.piece("runIn").to.Z
	if not chassis or chassis.Position.Z < lipZ - KICKER_REACH then
		return -- rolled off a kerb up the street
	end
	chassis.AssemblyLinearVelocity = Vector3.new(0, Config.launch.up, Config.launch.forward)
	chassis.AssemblyAngularVelocity = Vector3.zero
	SlowMo.tutorial()
	setStep("spin")
end

local MENU_STEPS = { upgrade = true, maps = true, go = true }

local function onLocation()
	if inTutorial() then
		State.refreshStats() -- tutorial stats (Logic/TutorialRules via Logic/EventRules)
		if State.phase == "Ready" or (MENU_STEPS[step] and hasPaid()) then
			onReady()
		end
	else
		paid = false
		setStep(nil)
	end
end

local function onProfile(profile)
	if not inTutorial() then
		if step ~= nil then
			onLocation() -- finished (or the profile arrived after the place did)
		end
	elseif step == nil then
		onLocation() -- the profile arrived after the place did
	elseif MENU_STEPS[step] then
		setStep(menuStep(profile)) -- bought something
	end
end

-- The current step (see the top), or nil.
function Tutorial.step(): string?
	return step
end

-- Skip: done, ride to the tutorial's map (the server gives it and moves us).
function Tutorial.finish(): boolean
	if not inTutorial() then
		return false
	end
	local ok = Net.func("TutorialFinish"):InvokeServer()
	return ok == true
end

function Tutorial.start()
	State.PhaseChanged:Connect(function(phase)
		if phase == "Ready" and inTutorial() then
			onReady()
		end
	end)
	State.Launched:Connect(onLaunched)
	State.Trick:Connect(function(def)
		if step == "spin" and def.kind == "rotation" then
			setStep("land")
		end
	end)
	State.Landed:Connect(function()
		if step == "spin" then
			restart("missed")
		elseif step == "land" then
			setStep("bail")
		end
	end)
	State.Bailed:Connect(function()
		if step == "bail" then
			setStep("ragdoll")
		elseif RUN_STEPS[step] then
			restart("crashed")
		end
	end)
	State.CashedOut:Connect(function()
		if step == "ragdoll" and inTutorial() then
			paid = true
		end
	end)
	State.ProfileChanged:Connect(onProfile)
	Players.LocalPlayer:GetAttributeChangedSignal(Location.ATTRIBUTE):Connect(onLocation)
	onLocation()
end

return Tutorial
