-- Client entry point: start controllers, effects and UI in order.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localize = require(Shared.Services.Localize)

local Client = script.Parent
local Controllers = Client.Controllers
local UI = Client.UI

Localize.init()

for _, name in { "Input", "BikeController", "TrickController", "RagdollController", "DamageDetector", "WreckDetector", "GearController", "HazardController", "CameraController", "RobuxEffects", "SlowMo", "MapAmbience", "SpaceHazards", "BoosterSpin" } do
	require(Controllers[name]).start()
end
require(Client.Feedback.Feedback).start()

local windows = {
	upgrades = require(UI.UpgradesWindow).create(),
	store = require(UI.StoreWindow).create(),
	settings = require(UI.SettingsWindow).create(),
	garage = require(UI.GarageWindow).create(),
}
require(UI.Hud).create(windows)
require(UI.PayoutSheet).create()
require(UI.OfferPopup).create(windows)
require(UI.GravitySlider).create()
require(UI.ShopPrompts).start(windows)

-- Workstream 7 (daily event): the replicated event clock, its sounds and its HUD / popups
require(Controllers.EventWatch).start()
require(Client.Feedback.EventAudio).start()
require(UI.EventBoard).create(windows)

-- Last: starts receiving the profile and the character's bike.
require(Controllers.Session).start()
