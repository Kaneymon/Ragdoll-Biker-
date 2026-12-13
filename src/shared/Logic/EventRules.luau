-- Daily event rules shared by server and client (Config/Event): the arena map, the fair stats
-- every participant rides with, and the prizes. Pure apart from reading config.
local Config = script.Parent.Parent.Config
local Event = require(Config.Event)
local Maps = require(Config.Maps)
local BikerItems = require(Config.BikerItems)
local Location = require(script.Parent.Location)
local Progression = require(script.Parent.Progression)
local TutorialRules = require(script.Parent.TutorialRules)

local EventRules = {}

-- Arena ------------------------------------------------------------------------------------------
local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local arena = nil

-- The arena's map def: a deep copy of Config/Event.arena.copyOf with its own id and origin, so
-- World/MapBuilder builds it and Logic/MapGeometry measures it like any other map (whatever ramp
-- or lane layout that map has, the copy has too). Built once, then shared.
function EventRules.arena()
	if not arena then
		local source = nil
		for _, def in Maps.list do
			if def.id == Event.arena.copyOf then
				source = def
			end
		end
		assert(source, "Config/Event arena.copyOf is not a map: " .. tostring(Event.arena.copyOf))
		arena = deepCopy(source)
		arena.id = Event.arena.id
		arena.origin = source.origin + Event.arena.offset
		arena.copyOf = source.id
		arena.price, arena.level = 0, 1
	end
	return arena
end

-- The map def a player at `location` rides: the arena at the event, else their selected map.
function EventRules.mapFor(profile, location)
	if location == Location.EVENT then
		return EventRules.arena()
	end
	return Progression.map(profile.maps.selected) or Progression.map(Maps.default)
end

-- The ramp a player at `location` rides: the map def, their lane upgrades (profile.lane; nil = a
-- plain lane) and their start height. At the event everyone gets a plain lane at the fair height on
-- the arena. Used by the server for spawns (Services/LocationService) and by the client for its own
-- lane (Controllers/OwnRamp) and the teleport-back guard (Controllers/RampGuard).
function EventRules.ride(profile, location)
	if location == Location.EVENT then
		return EventRules.arena(), nil, Event.fair.rampLevel
	end
	return EventRules.mapFor(profile, location), profile.lane, profile.rampLevel
end

-- Which map's sky and lighting (Config/MapLighting) a player at `location` sees.
function EventRules.lightingId(profile, location)
	if location == Location.EVENT then
		return Event.arena.copyOf
	end
	return profile.maps.selected
end

-- Fair stats -------------------------------------------------------------------------------------
-- A stand-in profile with every bike repair at the fair level, every biker item worn at the fair
-- item level and no passes or power-ups; everything else (and anything other workstreams add)
-- comes from the real profile. (Ramp lanes on the arena are plain for everyone: EventRules.ride.)
function EventRules.fairProfile(profile)
	local fair = table.clone(profile)
	local levels = {}
	for _, def in Progression.upgradeSet("bike").list do
		levels[def.id] = math.min(Event.fair.upgradeLevel, def.maxLevel)
	end
	fair.bike = levels
	local items = { owned = {}, equipped = {} }
	for _, def in BikerItems.list do
		items.owned[def.id] = math.min(Event.fair.itemLevel, BikerItems.MaxLevel)
		items.equipped[def.id] = true
	end
	fair.items = items
	fair.lane = nil
	fair.passes, fair.powerups = {}, {}
	fair.settings = table.clone(profile.settings)
	fair.settings.gravity = Event.fair.gravity
	fair.rampLevel = Event.fair.rampLevel
	return fair
end

-- Progression.stats for where the player is: at the event everyone gets the same fair stats, and on
-- the tutorial hill every new player the same tutorial stats (Logic/TutorialRules).
-- now = os.time() on the server, workspace:GetServerTimeNow() on the client.
function EventRules.stats(profile, now, location)
	if location == Location.EVENT then
		return Progression.stats(EventRules.fairProfile(profile), now)
	elseif location == Location.TUTORIAL then
		return Progression.stats(TutorialRules.profile(profile), now)
	end
	return Progression.stats(profile, now)
end

-- Prizes -----------------------------------------------------------------------------------------
-- The prize a profile wins for finishing at `place` (1 = first): { cosmetic = {kind, id} or nil,
-- money = number (only when every prize cosmetic is owned), buff = store item id, seconds }.
-- nil for places outside the top ones.
function EventRules.prize(profile, place)
	local spec = Event.prizes.places[place]
	if not spec then
		return nil
	end
	local prize = { buff = spec.buff, seconds = spec.minutes * 60, money = 0 }
	for _, option in spec.cosmetics do
		if Progression.cosmetic(option.kind, option.id) and not profile[option.kind].owned[option.id] then
			prize.cosmetic = { kind = option.kind, id = option.id }
			break
		end
	end
	if not prize.cosmetic then
		prize.money = Progression.levelReward(Event.prizes.ownedMoney, profile)
	end
	return prize
end

-- The small reward every participant who scored gets.
function EventRules.participation(profile)
	return Progression.levelReward(Event.prizes.participation, profile)
end

-- Standings from { {player, score} }: highest score first (ties: whoever got there first, i.e.
-- the order given). Returns a new sorted list.
function EventRules.rank(entries)
	local list = table.clone(entries)
	for i, entry in list do
		entry.order = entry.order or i
	end
	table.sort(list, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		return a.order < b.order
	end)
	return list
end

return EventRules
