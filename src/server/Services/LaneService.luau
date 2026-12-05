-- Ramp lanes (Config/Lanes): every player in the server has their own mega ramp lane, side by side
-- at the top of every map, all feeding that map's landing slope. On joining, a player gets a slot
-- (one per Players.MaxPlayers, filled from the middle out; player attribute LaneSlot), and their
-- lane is built on every map from their ramp upgrades (profile.lane): their selected map first. It
-- is rebuilt whenever those upgrades change (ShopService.LoadoutChanged) and removed when they leave.
-- Lanes live in workspace.World.Lanes.<map id> (under World, so the bike's and camera's ground rays
-- see them) and are never baked into the place. Everyone sees everyone's lanes.
-- Maps built later (like an event arena: a copy of a Config/Maps entry with its own id and origin)
-- get lanes too once they're passed to LaneService.addMap.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Maps = require(Shared.Config.Maps)
local Lanes = require(Shared.Logic.Lanes)
local MapGeometry = require(Shared.Logic.MapGeometry)
local DataService = require(script.Parent.DataService)
local ShopService = require(script.Parent.ShopService)
local LaneBuilder = require(script.Parent.Parent.World.LaneBuilder)

local LaneService = {}

local SLOT_ATTRIBUTE = "LaneSlot"
local FOLDER = "Lanes"
local NARROW_WARNING = 24 -- warn in the output when a slot is narrower than this (a crowded server)

local slotCount = Lanes.slots()
local owners = {} -- slot -> player
local slotOf = {} -- player -> slot
local maps = {} -- map id -> { def, g, fair, folder, models = {player -> Model}, built = {player -> signature} }
local mapOrder = {} -- map ids in the order they were added

local function lanesFolder()
	local world = workspace:WaitForChild("World")
	local folder = world:FindFirstChild(FOLDER)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER
		folder:SetAttribute("Slots", slotCount)
		folder.Parent = world
	end
	return folder
end

local function present(player)
	return player.Parent == Players
end

-- The player's slot (1 = the middle lane), handed out the first time it's asked for.
function LaneService.slot(player): number
	local slot = slotOf[player]
	if slot then
		return slot
	elseif not present(player) then
		return 1 -- already left (a spawn still finishing): don't hold a slot for them
	end
	slot = slotCount -- never more players than slots; if there ever are, they share the last one
	for k = 1, slotCount do
		if not owners[k] then
			slot = k
			break
		end
	end
	owners[slot] = owners[slot] or player
	slotOf[player] = slot
	player:SetAttribute(SLOT_ATTRIBUTE, slot)
	return slot
end

-- The ramp upgrades a player's lane on this map is built from: none on a fair map (the daily
-- event's arena), where every lane is the plain standard one.
local function upgradesOn(entry, profile)
	return if entry.fair then nil else profile.lane
end

-- The player's lane on a map (Logic/MapGeometry.lane), built or not.
function LaneService.lane(player, mapId)
	local entry = maps[mapId]
	local profile = DataService.get(player)
	if not entry or not profile then
		return nil
	end
	return MapGeometry.lane(entry.g, LaneService.slot(player), slotCount, upgradesOn(entry, profile))
end

-- Builds the player's lane on one map if it's missing or out of date. No yields.
local function buildOn(entry, player, profile)
	local upgrades = upgradesOn(entry, profile)
	local signature = Lanes.signature(upgrades)
	if entry.built[player] == signature or not present(player) then
		return
	end
	local lane = MapGeometry.lane(entry.g, LaneService.slot(player), slotCount, upgrades)
	local model = LaneBuilder.build(entry.def, entry.g, lane)
	model:SetAttribute("OwnerId", player.UserId)
	model:SetAttribute("Signature", signature)
	local old = entry.models[player]
	if old then
		old:Destroy()
	end
	model.Parent = entry.folder
	entry.models[player] = model
	entry.built[player] = signature
end

-- Makes sure the player's lane on `mapId` matches their upgrades right now (builds it if not).
-- BikeService calls this before putting a rider on their ramp.
function LaneService.ensure(player, mapId)
	local entry = maps[mapId]
	local profile = DataService.get(player)
	if entry and profile then
		buildOn(entry, player, profile)
	end
end

-- Every map, the player's selected map first, a frame between maps.
local function ensureAll(player)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	local selected = profile.maps.selected
	LaneService.ensure(player, selected)
	for _, id in mapOrder do
		if id ~= selected then
			task.wait()
			if not present(player) then
				return
			end
			LaneService.ensure(player, id)
		end
	end
end

-- Adds lanes to a map (a Config/Maps entry, or a copy of one with its own id and origin). Builds
-- every present player's lane there. Returns the folder its lanes go in. fair = every lane there is
-- the plain standard lane whatever its owner's upgrades (the daily event's arena).
function LaneService.addMap(def, fair: boolean?)
	local existing = maps[def.id]
	if existing then
		return existing.folder
	end
	local folder = lanesFolder():FindFirstChild(def.id) or Instance.new("Folder")
	folder.Name = def.id
	folder.Parent = lanesFolder()
	maps[def.id] = { def = def, g = MapGeometry.get(def), fair = fair == true, folder = folder, models = {}, built = {} }
	table.insert(mapOrder, def.id)
	for player in slotOf do
		local profile = DataService.get(player)
		if profile then
			buildOn(maps[def.id], player, profile)
		end
	end
	return folder
end

local function onJoin(player)
	local profile = DataService.waitFor(player)
	if profile and present(player) then
		LaneService.slot(player)
		ensureAll(player)
	end
end

local function onLeave(player)
	for _, entry in maps do
		local model = entry.models[player]
		if model then
			model:Destroy()
		end
		entry.models[player] = nil
		entry.built[player] = nil
	end
	local slot = slotOf[player]
	if slot and owners[slot] == player then
		owners[slot] = nil
	end
	slotOf[player] = nil
end

function LaneService.start()
	local width = Lanes.slotWidth(slotCount)
	if width < NARROW_WARNING then
		warn(string.format("[LaneService] Players.MaxPlayers is %d, so each ramp lane slot is only %.1f studs wide. Lower the server size (Game Settings > Places) for wider lanes.", slotCount, width))
	end
	for _, def in Maps.list do
		if not def.comingSoon then
			LaneService.addMap(def)
		end
	end
	Players.PlayerAdded:Connect(onJoin)
	for _, player in Players:GetPlayers() do
		task.spawn(onJoin, player)
	end
	Players.PlayerRemoving:Connect(onLeave)
	-- bought a ramp upgrade (or anything else in the loadout): rebuild the lanes if their shape changed
	ShopService.LoadoutChanged:Connect(ensureAll)
end

return LaneService
