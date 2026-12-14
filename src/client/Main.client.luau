-- Client entry point: start controllers, effects and UI in order.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localize = require(Shared.Services.Localize)

local Client = script.Parent
local Controllers = Client.Controllers
local UI = Client.UI

Localize.init()

-- Requires module and calls module[method](...), protected: a part that fails to start logs its
-- error (with where it happened) and the rest still start, so one broken screen or controller
-- can't stop Session (last) from giving the player their bike. Returns what the call returned.
local function start(module: Instance, method: string, ...)
	local ok, result = xpcall(function(...)
		return require(module)[method](...)
	end, debug.traceback, ...)
	if not ok then
		warn(string.format("[Client] %s failed to start: %s", module.Name, tostring(result)))
		return nil
	end
	return result
end

for _, name in { "Input", "BikeController", "TrickController", "RagdollController", "DamageDetector", "WreckDetector", "GearController", "HazardController", "CameraController", "RobuxEffects", "SlowMo", "MapAmbience", "SpaceHazards", "BoosterSpin", "CapeFlutter", "TrailAnimator", "TrailFxDriver" } do -- CapeFlutter: workstream 6
	start(Controllers[name], "start")
end
start(Controllers.BailButton, "start") -- Space / A: bail, and with an exploder the bomb button
start(Controllers.AbilityController, "start") -- workstream 3: ability slots (and the wheelie)
start(Controllers.SpeedCap, "start") -- impact feel: speed soft cap on gravity
start(Controllers.ImpactRecorder, "start") -- workstream 2: records the hardest hit for the payout replay
start(Controllers.Tutorial, "start") -- the new-player tutorial's steps
-- private ramps: your own lane, putting you back if you climb it, other riders as ghosts
start(Controllers.OwnRamp, "start")
start(Controllers.RampGuard, "start")
start(Controllers.GhostRiders, "start")
start(Client.Feedback.Feedback, "start")

start(UI.Pointer, "create") -- the tutorial's arrow (before the windows and HUD register buttons on it)
local windows = {
	maps = start(UI.MapsWindow, "create"),
	upgrades = start(UI.UpgradesWindow, "create"), -- its Tricks tab is the ability shop (UI/TricksTab)
	store = start(UI.StoreWindow, "create"),
	settings = start(UI.SettingsWindow, "create"),
	garage = start(UI.GarageWindow, "create"),
}
start(UI.Hud, "create", windows)
start(UI.PayoutSheet, "create")
start(UI.OfferPopup, "create", windows)
start(UI.GravitySlider, "create")
start(UI.SlowMoButton, "create") -- impact feel: the slow-mo pass's button
-- workstream 8: live minimap, server buff gift popup, AFK cash popup (after Hud: the minimap finds its menu)
start(UI.Minimap, "create")
start(UI.GiftPopup, "create")
start(UI.AfkPopup, "create")
start(UI.DailyRewards, "create") -- playtime rewards panel on the right
start(UI.ShopPrompts, "start", windows)
start(UI.AbilityBar, "create", windows) -- workstream 3: slot bar
start(UI.BalanceBar, "create") -- workstream 3: wheelie balance meter
start(UI.GrabBar, "create") -- held grabs' fill bar, pop and sparks

-- Workstream 7 (daily event): the replicated event clock, its sounds and its HUD / popups
start(Controllers.EventWatch, "start")
start(Client.Feedback.EventAudio, "start")
start(UI.EventBoard, "create", windows)

-- The new-player tutorial: prompts, and its sounds (after every other screen: it hides the HUD)
start(UI.TutorialPrompts, "create", windows)
start(Client.Feedback.TutorialAudio, "start")

-- Last: starts receiving the profile and the character's bike.
start(Controllers.Session, "start")
