-- Puts each fresh character on a bike at their start (lobby or ramp, Logic/Location), and
-- takes them off it at bail. Also keeps riders from bumping into each other on the ramps: bikes
-- and bodies are in the Riders collision group until they're past their map's kicker, then in
-- the Slope group, where everyone collides (WorldService sets the groups up).
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Progression = require(Shared.Logic.Progression)
local Location = require(Shared.Logic.Location)
local EventRules = require(Shared.Logic.EventRules)
local MapGeometry = require(Shared.Logic.MapGeometry)
local Ragdoll = require(Shared.Logic.Ragdoll)
local BikeWreck = require(Shared.Logic.BikeWreck)
local RiderPose = require(Shared.Logic.RiderPose)
local StarterHandling = require(Shared.Logic.StarterHandling)
local TutorialRules = require(Shared.Logic.TutorialRules)
local DataService = require(script.Parent.DataService)
local WorldService = require(script.Parent.WorldService)
local LocationService = require(script.Parent.LocationService)
local LaneService = require(script.Parent.LaneService)
local GearService = require(script.Parent.GearService)
local BikeBuilder = require(script.Parent.Parent.World.BikeBuilder)

local BikeService = {}

local BIKE_LIFETIME_AFTER_BAIL = 6
local STREAM_TIMEOUT = 10 -- seconds to wait for the ground round a ride start to stream in
local ZONE_CHECK = 0.25 -- seconds between "past the kicker yet?" checks
local GROUP_ATTRIBUTE = "CollisionGroup" -- the rider's current group, for parts added later
local bikes = {} -- player -> bike model

local function groupOf(player)
	return player:GetAttribute(GROUP_ATTRIBUTE) or WorldService.RIDERS_GROUP
end

local function setRiderPart(player, part)
	if part:IsA("BasePart") then
		part.Massless = true
		part.CanCollide = false
		part.CollisionGroup = groupOf(player)
	end
end

-- Moves the rider's body and bike into a collision group.
local function setGroup(player, group)
	if player:GetAttribute(GROUP_ATTRIBUTE) == group then
		return
	end
	player:SetAttribute(GROUP_ATTRIBUTE, group)
	for _, holder in { player.Character, bikes[player] } do
		for _, part in if holder then holder:GetDescendants() else {} do
			if part:IsA("BasePart") then
				part.CollisionGroup = group
			end
		end
	end
end

-- Riders start on their own ramp lane (LaneService), built for their current upgrades first (at
-- the daily event, their plain lane on the arena).
local function spawnSlot(player, profile)
	local location = Location.of(player)
	if location == Location.RAMP or location == Location.EVENT then
		LaneService.ensure(player, EventRules.mapFor(profile, location).id)
	end
	return LaneService.slot(player)
end

local function gearFor(profile, rules, location)
	local _, booster = Progression.equippedBooster(profile)
	return {
		paint = Progression.equippedCosmetic(profile, "paints"),
		trail = Progression.equippedCosmetic(profile, "trails"),
		booster = if rules.gear then booster else nil,
		-- busted starter bike until it's repaired (the tutorial lends a repaired one, Logic/TutorialRules)
		template = StarterHandling.template(TutorialRules.bikeLevels(profile, location)),
	}
end

function BikeService.get(player)
	return bikes[player]
end

function BikeService.remove(player)
	local bike = bikes[player]
	if bike then
		bike:Destroy()
		bikes[player] = nil
	end
end

local function mount(player, character)
	local profile = DataService.waitFor(player)
	local humanoid = character:WaitForChild("Humanoid")
	local root = character:WaitForChild("HumanoidRootPart")
	-- Quick respawns: a newer character may have spawned while this one waited; leave its bike alone.
	if not profile or not character.Parent or player.Character ~= character then
		return
	end
	local location = Location.of(player)
	local rules = Location.rules(location)
	setGroup(player, if rules.bump then WorldService.SLOPE_GROUP else WorldService.RIDERS_GROUP)
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	Ragdoll.setup(character)

	BikeService.remove(player)
	local bike = BikeBuilder.build(gearFor(profile, rules, location))
	bike.Name = "Bike_" .. player.UserId
	local start = LocationService.rideStart(player, profile, spawnSlot(player, profile))
	-- StreamingEnabled: load the ground round the start before the rider is put there
	pcall(player.RequestStreamAroundAsync, player, start.Position, STREAM_TIMEOUT)
	if not character.Parent or player.Character ~= character then
		return
	end
	bike:PivotTo(start)
	-- the owner always has their whole bike (BikeController waits for its parts)
	bike.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	bike:AddPersistentPlayer(player)
	for _, part in bike:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = groupOf(player)
		end
	end
	bike.Parent = workspace.Bikes
	bikes[player] = bike

	for _, part in character:GetDescendants() do
		setRiderPart(player, part)
	end
	character.DescendantAdded:Connect(function(part)
		if not character:GetAttribute("Ragdolled") then
			setRiderPart(player, part)
		elseif part:IsA("BasePart") then
			part.CollisionGroup = groupOf(player)
		end
	end)

	if rules.gear then
		GearService.dress(character, profile)
	end
	RiderPose.apply(character, "Ride")
	humanoid.PlatformStand = true
	local chassis = bike.PrimaryPart
	root.CFrame = chassis.CFrame * RiderPose.seat("Ride")
	local weld = Instance.new("Weld")
	weld.Name = "RiderWeld"
	weld.Part0 = chassis
	weld.Part1 = root
	weld.C0 = RiderPose.seat("Ride")
	weld.Parent = chassis

	local link = Instance.new("ObjectValue")
	link.Name = "Bike"
	link.Value = bike
	link.Parent = character
	chassis:SetNetworkOwner(player)
end

-- Rider leaves the bike: ragdoll on the server too so everyone sees it.
function BikeService.detach(player)
	local character = player.Character
	local bike = bikes[player]
	if bike then
		local weld = bike.PrimaryPart and bike.PrimaryPart:FindFirstChild("RiderWeld")
		if weld then
			weld:Destroy()
		end
		bikes[player] = nil
		BikeWreck.loosen(bike)
		Debris:AddItem(bike, BIKE_LIFETIME_AFTER_BAIL)
	end
	if character then
		local profile = DataService.get(player)
		Ragdoll.enable(character, Ragdoll.surface(EventRules.stats(profile, os.time(), Location.of(player))))
	end
end

-- Ramp riders past their map's kicker line (the furthest lip of any lane's kicker) are "on the
-- slope" and collide with each other (event riders likewise on the arena).
local function watchZones()
	while true do
		task.wait(ZONE_CHECK)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local core = character and Ragdoll.core(character)
			local location = Location.of(player)
			local profile = core and (location == Location.RAMP or location == Location.EVENT) and DataService.get(player)
			if profile then
				local lipZ = MapGeometry.get(EventRules.mapFor(profile, location)).lipZ
				setGroup(player, if core.Position.Z > lipZ then WorldService.SLOPE_GROUP else WorldService.RIDERS_GROUP)
			end
		end
	end
end

function BikeService.start()
	local function onPlayer(player)
		player.CharacterAdded:Connect(function(character)
			mount(player, character)
		end)
		if player.Character then
			task.spawn(mount, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(BikeService.remove)
	task.spawn(watchZones)
end

return BikeService
