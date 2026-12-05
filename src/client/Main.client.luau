-- Client entry point: start controllers, effects and UI in order.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localize = require(Shared.Services.Localize)

local Client = script.Parent
local Controllers = Client.Controllers
local UI = Client.UI

Localize.init()

for _, name in { "Input", "BikeController", "TrickController", "RagdollController", "DamageDetector", "WreckDetector", "GearController", "HazardController", "CameraController", "RobuxEffects", "SlowMo", "MapAmbience", "SpaceHazards", "BoosterSpin", "CapeFlutter" } do -- CapeFlutter: workstream 6
	require(Controllers[name]).start()
end
require(Controllers.AbilityController).start() -- workstream 3: ability slots (and the wheelie)
require(Controllers.SpeedCap).start() -- impact feel: speed soft cap on gravity
require(Controllers.ImpactRecorder).start() -- workstream 2: records the hardest hit for the payout replay
require(Controllers.Tutorial).start() -- the new-player tutorial's steps
require(Client.Feedback.Feedback).start()

local windows = {
	upgrades = require(UI.UpgradesWindow).create(),
	store = require(UI.StoreWindow).create(),
	settings = require(UI.SettingsWindow).create(),
	garage = require(UI.GarageWindow).create(),
}
windows.abilities = require(UI.AbilitiesWindow).create() -- workstream 3: the Tricks window
require(UI.Hud).create(windows)
require(UI.PayoutSheet).create()
require(UI.OfferPopup).create(windows)
require(UI.GravitySlider).create()
require(UI.SlowMoButton).create() -- impact feel: the slow-mo pass's button
-- workstream 8: live minimap, server buff gift popup, AFK cash popup (after Hud: the minimap finds its menu)
require(UI.Minimap).create()
require(UI.GiftPopup).create()
require(UI.AfkPopup).create()
require(UI.ShopPrompts).start(windows)
require(UI.AbilityBar).create(windows) -- workstream 3: slot bar
require(UI.BalanceBar).create() -- workstream 3: wheelie balance meter

-- Workstream 7 (daily event): the replicated event clock, its sounds and its HUD / popups
require(Controllers.EventWatch).start()
require(Client.Feedback.EventAudio).start()
require(UI.EventBoard).create(windows)

-- The new-player tutorial: prompts, and its sounds (after every other screen: it hides the HUD)
require(UI.TutorialPrompts).create(windows)
require(Client.Feedback.TutorialAudio).start()

-- Last: starts receiving the profile and the character's bike.
require(Controllers.Session).start()
