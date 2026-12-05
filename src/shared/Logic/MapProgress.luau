-- Where a rider is along their map as one 0..1 number, for the live minimap (Config/Minimap,
-- UI/Minimap): 0 = the top of the mega ramp, rampShare = the kicker lip, 1 = the bottom of the
-- landing slope. Pure (positions only), so the server can publish it a few times a second.
-- Maps run downhill along +Z (Config/Maps), so only Z matters.
local Config = script.Parent.Parent.Config
local Minimap = require(Config.Minimap)
local MapGeometry = require(script.Parent.MapGeometry)

local MapProgress = {}

local geometry = {} -- map id -> MapGeometry.get(def), worked out once
local function geometryOf(mapId)
	local g = geometry[mapId]
	if not g then
		g = MapGeometry.get(MapGeometry.def(mapId))
		geometry[mapId] = g
	end
	return g
end

function MapProgress.of(mapId: string, position: Vector3): number
	local g = geometryOf(mapId)
	local z = position.Z
	if z <= g.lip.Z then
		local t = (z - g.origin.Z) / (g.lip.Z - g.origin.Z)
		return Minimap.rampShare * math.clamp(t, 0, 1)
	end
	local t = math.clamp((z - g.lip.Z) / (g.landEnd.Z - g.lip.Z), 0, 1)
	return Minimap.rampShare + (1 - Minimap.rampShare) * t ^ Minimap.landCurve
end

return MapProgress
