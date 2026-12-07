-- MAPS (its own plate on the HUD's left menu): one card per map with what it pays. Home Street
-- (Config/Maps home, the tutorial's street hill) comes first and is always yours; then the mega ramp
-- maps (Config/Maps list). An owned map has RIDE HERE, which selects it and takes you there in one
-- tap (RIDING HERE, greyed, while you're already on it); one you can't buy yet says the level it
-- unlocks at; the rest have their price (Logic/Progression.mapPrice: Hill and Park costs whatever
-- money you have, FREE at $0). Buttons are named for the tutorial's arrow (UI/Pointer):
-- "maps.<id>.buy", "maps.<id>.ride".
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Maps = require(Shared.Config.Maps)
local Location = require(Shared.Logic.Location)
local Progression = require(Shared.Logic.Progression)
local Localize = require(Shared.Services.Localize)
local Net = require(Shared.Net)
local State = require(script.Parent.Parent.State)
local Session = require(script.Parent.Parent.Controllers.Session)
local Window = require(script.Parent.Window)
local Card = require(script.Parent.Card)
local Shop = require(script.Parent.Shop)

local MapsWindow = {}

-- On this map's ramp right now (riding it, or waiting at the top).
local function ridingOn(def): boolean
	return State.location() == Location.RAMP and State.profile.maps.selected == def.id
end

-- RIDE HERE: select the map, then go to its ramp. On the ramp already, selecting respawns you on the
-- new map's ramp (ShopService.LoadoutChanged); anywhere else it's a trip.
local function rideHere(def)
	if State.profile.maps.selected ~= def.id and not Net.func("SelectMap"):InvokeServer(def.id) then
		return
	end
	if State.location() ~= Location.RAMP or not (State.phase == "Ready" or State.isRiding()) then
		Session.travel(Location.RAMP)
	end
	Window.closeAll()
end

local function priceButton(def)
	local price = Progression.mapPrice(def, State.profile)
	local button = Shop.priceButton(price, function()
		Shop.buy("map", def.id)
	end)
	if price == 0 and button.color == P.Money then
		button[2] = { Localize.get("BTN_FREE") } -- "FREE", not "$0"
	end
	return button
end

local function homeCard(window)
	local home = Maps.home
	local here = State.location() == Location.TUTORIAL
	local button = { if here then "BTN_SELECTED" else "BTN_SELECT", color = if here then P.Grape else P.Sky, disabled = here, pointer = "maps." .. home.id .. ".ride", onClick = function()
		Session.travel(Location.TUTORIAL)
		Window.closeAll()
	end }
	Card.new(window.body, { title = { home.nameKey }, lines = { { "MAP_DESC", { home.payoutMult } } }, buttons = { button }, order = 0 })
end

local function render(window)
	local profile = State.profile
	if not profile then
		return
	end
	homeCard(window)
	local level = Progression.level(profile.totalEarned)
	for i, def in Maps.list do
		local button
		if def.comingSoon then
			button = { "BTN_SOON", color = P.Disabled, disabled = true }
		elseif profile.maps.owned[def.id] then
			local here = ridingOn(def)
			button = { if here then "BTN_SELECTED" else "BTN_SELECT", color = if here then P.Grape else P.Sky, disabled = here, pointer = "maps." .. def.id .. ".ride", onClick = function()
				rideHere(def)
			end }
		elseif level < def.level and not Progression.testMode(profile) then
			button = { "BTN_LOCKED", { def.level }, color = P.Disabled, disabled = true }
		else
			button = priceButton(def)
			button.pointer = "maps." .. def.id .. ".buy"
		end
		Card.new(window.body, { title = { def.nameKey }, lines = { { "MAP_DESC", { def.payoutMult } } }, buttons = { button }, order = i })
	end
end

function MapsWindow.create()
	local window = Window.new({
		titleKey = "WIN_MAPS",
		render = render,
	})
	State.ProfileChanged:Connect(function()
		window:refresh()
	end)
	game:GetService("Players").LocalPlayer:GetAttributeChangedSignal(Location.ATTRIBUTE):Connect(function()
		window:refresh()
	end)
	return window
end

return MapsWindow
