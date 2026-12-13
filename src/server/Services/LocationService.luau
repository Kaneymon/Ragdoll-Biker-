-- Where each player is (Logic/Location): everyone starts riding round the Lobby, PLAY takes them to
-- their map's ramp and the LOBBY button brings them back. Moving somewhere respawns the character
-- there, on a bike (BikeService). Only Services/EventService sends players to the Event arena.
-- Home Street (Location TUTORIAL, the tutorial's street hill) is a place too: new players start
-- there (Services/TutorialService), and the Maps window's RIDE HERE goes back. Someone who owns no
-- mega ramp map yet (a new player) is sent to Home Street by PLAY instead.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Lobby = require(Shared.Config.Lobby)
local Bike = require(Shared.Config.Bike)
local Event = require(Shared.Config.Event)
local Location = require(Shared.Logic.Location)
local EventRules = require(Shared.Logic.EventRules)
local TutorialRules = require(Shared.Logic.TutorialRules)
local Net = require(Shared.Net)
local Signal = require(Shared.Util.Signal)
local WorldService = require(script.Parent.WorldService)
local DataService = require(script.Parent.DataService)

local LocationService = { Moved = Signal.new() } -- (player, location)

local CLIENT_DESTINATIONS = { [Location.LOBBY] = true, [Location.RAMP] = true, [Location.TUTORIAL] = true }
local TRAVEL_COOLDOWN = 1
local lastTravel = {}
local rng = Random.new()

-- Sends the player somewhere and respawns them there.
function LocationService.travel(player, location)
	player:SetAttribute(Location.ATTRIBUTE, location)
	LocationService.Moved:Fire(player, location)
	player:LoadCharacter()
end

-- Says where the player is without respawning them (a character that hasn't been put on its bike
-- yet starts there; Services/TutorialService on join).
function LocationService.place(player, location)
	player:SetAttribute(Location.ATTRIBUTE, location)
	LocationService.Moved:Fire(player, location)
end

-- A random spot in a ring round the fountain in the middle of the deck (Config/Event fountain
-- spawn), facing the ramps.
local function lobbySpawn()
	local a = rng:NextNumber(0, 2 * math.pi)
	local ring = Event.fountain.spawn
	local at = Lobby.centre + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(ring.from, ring.to) + Vector3.yAxis * Bike.Hover
	return CFrame.lookAt(at, at + Vector3.zAxis)
end

-- Where a rider's bike starts: up their own ramp lane on the map's centre line (their client builds
-- it, Controllers/OwnRamp), up a plain lane on the event arena (everyone at the same fair height,
-- Logic/EventRules.ride), at the top of the tutorial hill (Config/Tutorial), or round the middle of
-- the lobby.
function LocationService.rideStart(player, profile)
	local location = Location.of(player)
	if location == Location.LOBBY then
		return lobbySpawn()
	elseif location == Location.TUTORIAL then
		return TutorialRules.spawnCFrame(Bike.Hover, rng:NextNumber(-1, 1))
	end
	local def, upgrades, rampLevel = EventRules.ride(profile, location)
	return WorldService.spawnCFrame(def, rampLevel, upgrades)
end

local function onTravel(player, location)
	local now = os.clock()
	local profile = DataService.get(player)
	if not CLIENT_DESTINATIONS[location] or not profile or now - (lastTravel[player] or 0) < TRAVEL_COOLDOWN then
		return false
	end
	if location == Location.RAMP and not profile.maps.owned[profile.maps.selected] then
		location = Location.TUTORIAL -- no mega ramp map yet: Home Street
	end
	lastTravel[player] = now
	LocationService.travel(player, location)
	return true
end

function LocationService.start()
	local function onPlayer(player)
		-- (Services/TutorialService may already have placed a new player on the tutorial hill)
		if player:GetAttribute(Location.ATTRIBUTE) == nil then
			player:SetAttribute(Location.ATTRIBUTE, Location.LOBBY)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastTravel[player] = nil
	end)
	Net.func("Travel").OnServerInvoke = onTravel
end

return LocationService
