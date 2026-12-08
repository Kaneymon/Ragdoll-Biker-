-- World setup: collision groups, text table, maps, the lobby, and spawn points.
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Lighting = game:GetService("Lighting")
local Maps = require(Shared.Config.Maps)
local Environment = require(Shared.Config.Environment)
local Bike = require(Shared.Config.Bike)
local MapGeometry = require(Shared.Logic.MapGeometry)
local Localize = require(Shared.Services.Localize)
local MapBuilder = require(script.Parent.Parent.World.MapBuilder)
local LobbyBuilder = require(script.Parent.Parent.World.LobbyBuilder)
local TutorialBuilder = require(script.Parent.Parent.World.TutorialBuilder)
local RampKit = require(Shared.World.RampKit)

local WorldService = {}

WorldService.RIDERS_GROUP = "Riders" -- riders on the ramps: pass through each other
WorldService.SLOPE_GROUP = "Slope" -- riders past the kicker: bump into each other, not into ramp riders

local function folder(name)
	local existing = workspace:FindFirstChild(name)
	if existing then
		return existing
	end
	local new = Instance.new("Folder")
	new.Name = name
	new.Parent = workspace
	return new
end

local function setupCollisionGroups()
	PhysicsService:RegisterCollisionGroup(WorldService.RIDERS_GROUP)
	PhysicsService:RegisterCollisionGroup(WorldService.SLOPE_GROUP)
	PhysicsService:CollisionGroupSetCollidable(WorldService.RIDERS_GROUP, WorldService.RIDERS_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(WorldService.RIDERS_GROUP, WorldService.SLOPE_GROUP, false)
end

-- Maps, the lobby and the tutorial hill already baked into the place are kept (so they can be
-- hand-edited); missing ones are built. (To rebuild the tutorial hill, delete World.Tutorial.)
local function buildMaps()
	local world = folder("World")
	for _, def in Maps.list do
		if not def.comingSoon and not world:FindFirstChild(def.id) then
			MapBuilder.build(def, world)
		end
	end
	if not world:FindFirstChild("Lobby") then
		LobbyBuilder.build(world)
	end
	if not world:FindFirstChild("Tutorial") then
		TutorialBuilder.build(world)
	end
end

local function setupEnvironment()
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	for key, value in Environment.Atmosphere do
		atmosphere[key] = value
	end
	atmosphere.Parent = Lighting
	for key, value in Environment.Lighting do
		Lighting[key] = value
	end
end

-- Where a rider starts on their own lane (built on their client, Controllers/OwnRamp): map = a map
-- id or a map def (e.g. a copy of one built somewhere else), laneUpgrades = profile.lane (nil = plain).
function WorldService.spawnCFrame(map, rampLevel, laneUpgrades)
	local def = if type(map) == "table" then map else MapGeometry.def(map)
	local lane = MapGeometry.lane(MapGeometry.get(def), laneUpgrades)
	return MapGeometry.spawnCFrame(def, rampLevel, Bike.Hover, lane)
end

-- Rebuilds maps from code (Config/Maps), replacing the baked Workspace.World.<id> models (hand
-- edits to them are lost). ids = map ids (nil = every map). Terrain belongs to the maps (the Hill
-- Park's hills and the Mountain), so when any map with terrain is rebuilt, ALL terrain is cleared
-- and every terrain map is rebuilt too. Yields (terrain is laid in batches): run it from the
-- command bar in edit mode, then set LevelOfDetail = Disabled on each new map model by hand
-- (scripts can't) and save. Ramp lanes are never baked: each client builds its own (Controllers/OwnRamp).
function WorldService.rebuildMaps(ids)
	local world = folder("World")
	local list, terrain = {}, false
	for _, def in Maps.list do
		if not def.comingSoon and (ids == nil or table.find(ids, def.id)) then
			table.insert(list, def)
			terrain = terrain or def.terrain ~= nil or def.surround ~= nil
		end
	end
	if terrain then
		workspace.Terrain:Clear()
		for _, def in Maps.list do
			if not def.comingSoon and (def.terrain or def.surround) and not table.find(list, def) then
				table.insert(list, def)
			end
		end
	end
	for _, def in list do
		local old = world:FindFirstChild(def.id)
		if old then
			old:Destroy()
		end
		MapBuilder.build(def, world)
		task.wait()
	end
	return #list
end

function WorldService.start()
	-- workspace.FallenPartsDestroyHeight is set to -2000 in the place (scripts can't write it).
	-- workspace.StreamingEnabled is ON in the place (scripts can't write it either): without it
	-- every client downloads all maps and the Mountain's terrain before it can start. The baked map
	-- models have LevelOfDetail = Disabled (set in Studio; scripts can't write that either):
	-- StreamingMesh showed a grey low-detail stand-in instead of the map you were riding, since a
	-- map is bigger than the streaming radius and never counts as fully loaded. The Lobby keeps
	-- StreamingMesh.
	setupCollisionGroups()
	setupEnvironment()
	Localize.publishTable()
	RampKit.shareAssets() -- the barrier mesh, for the lanes clients build (Controllers/OwnRamp)
	buildMaps()
	folder("Bikes")
end

return WorldService
