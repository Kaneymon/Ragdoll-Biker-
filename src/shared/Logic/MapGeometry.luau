-- Pure map maths from Config/Maps and the standard mega ramp (Config/MegaRamp): where the ramp,
-- kicker line and landing slope are, the shape of a player's own lane (Logic/Lanes), and where riders
-- spawn. Shared so the server (building, spawning) and client (your own lane, out-of-map checks) agree.
-- The map-level ramp (g.origin, g.down, g.bottom ...) is the standard ramp at Steepness level 0 on
-- the map's centre line: the hill under the lanes follows it. Every lane sits on that centre line
-- and shares its foot (g.bottom height and z) and kicker line (g.kickStart z), so all lanes feed the
-- same landing slope; steeper lanes simply start higher.
local Config = script.Parent.Parent.Config
local Maps = require(Config.Maps)
local MegaRamp = require(Config.MegaRamp)
local Ramp = require(Config.Ramp)
local Lanes = require(script.Parent.Lanes)

local MapGeometry = {}

local function slopeVectors(angleDeg)
	local a = math.rad(angleDeg)
	return Vector3.new(0, -math.sin(a), math.cos(a)), Vector3.new(0, math.cos(a), math.sin(a))
end

function MapGeometry.def(id)
	for _, def in Maps.list do
		if def.id == id then
			return def
		end
	end
	return MapGeometry.def(Maps.default)
end

function MapGeometry.get(def)
	local standard = MegaRamp.standard
	local origin, ramp, kicker = def.origin, standard.ramp, standard.kicker
	local down, normal = slopeVectors(ramp.angle)
	local bottom = origin + down * ramp.length
	local kickStart = bottom + Vector3.new(0, 0, standard.runout)
	local centre = kickStart + Vector3.new(0, kicker.radius, 0)
	local e = math.rad(kicker.endAngle)
	local lip = centre + Vector3.new(0, -kicker.radius * math.cos(e), kicker.radius * math.sin(e))
	local landDown, landNormal = slopeVectors(def.landing.angle)
	local landStart = Vector3.new(origin.X, bottom.Y, lip.Z + standard.gap)
	local landEnd = landStart + landDown * def.landing.length
	return {
		origin = origin,
		down = down,
		normal = normal,
		bottom = bottom,
		rampAngle = ramp.angle,
		rampLength = ramp.length,
		kickStart = kickStart,
		kickCentre = centre,
		lip = lip, -- the standard kicker's lip
		lipZ = kickStart.Z + Lanes.furthestLip(), -- past every kicker of every lane
		landDown = landDown,
		landNormal = landNormal,
		landStart = landStart,
		landEnd = landEnd,
		landLength = def.landing.length,
		dips = def.landing.dips or {},
		bankHalf = Lanes.bankHalf(), -- baked dressing keeps clear of this much round the centre line
		hillHalf = def.landing.width / 2 + standard.hillMargin, -- half the width of the hill under them
	}
end

-- Height of the map-level ramp line (the hill's surface, before any sink) at world z: flat behind
-- the top, down the standard ramp, then flat at the foot.
function MapGeometry.rampY(g, z: number): number
	if z <= g.origin.Z then
		return g.origin.Y
	elseif z >= g.bottom.Z then
		return g.bottom.Y
	end
	return g.bottom.Y + (g.bottom.Z - z) * (g.origin.Y - g.bottom.Y) / (g.bottom.Z - g.origin.Z)
end

-- The top of the steepest lane anyone can have (the force field's ceiling clears it).
function MapGeometry.highestTop(g): Vector3
	local down = slopeVectors(Lanes.maxAngle())
	return g.bottom - down * g.rampLength
end

-- One player's lane on the map's centre line, shaped by their upgrades (profile.lane; nil = none).
-- Returns { x, width, angle, down, normal, top, bottom, kickStart,
-- kickers = { { id, x, width, radius, endAngle, segments, start, lip } }, lipZ }. Positions are world
-- positions on the riding surface.
function MapGeometry.lane(g, upgrades)
	local x = g.origin.X
	local width = Lanes.width(upgrades)
	local angle = Lanes.angle(upgrades)
	local down, normal = slopeVectors(angle)
	local bottom = Vector3.new(x, g.bottom.Y, g.bottom.Z)
	local kickStart = Vector3.new(x, g.kickStart.Y, g.kickStart.Z)
	local kickers, lipZ = {}, kickStart.Z
	for _, k in Lanes.kickers(upgrades, width) do
		local e = math.rad(k.endAngle)
		k.start = kickStart + Vector3.new(k.x, 0, 0)
		k.lip = k.start + Vector3.new(0, k.radius * (1 - math.cos(e)), k.radius * math.sin(e))
		lipZ = math.max(lipZ, k.lip.Z)
		table.insert(kickers, k)
	end
	return {
		x = x,
		width = width,
		angle = angle,
		down = down,
		normal = normal,
		top = bottom - down * g.rampLength,
		bottom = bottom,
		kickStart = kickStart,
		kickers = kickers,
		lipZ = lipZ,
	}
end

-- Landing slope dips (Config/Maps landing.dips): a smooth hollow `depth` studs deep and `length`
-- studs long starting `at` studs down the slope: it rolls in steeper, bottoms out, then rolls back
-- out (briefly uphill on the deep ones) onto the slope. Returns how far the ground is below the
-- plain slope there, and how fast that changes per stud down the slope.
local function dipAt(g, along: number)
	for _, dip in g.dips do
		local t = (along - dip.at) / dip.length
		if t > 0 and t < 1 then
			local w = math.pi * 2
			return dip.depth * (1 - math.cos(w * t)) / 2, dip.depth * w * math.sin(w * t) / (2 * dip.length)
		end
	end
	return 0, 0
end

-- The ground on the landing slope's centre line, `along` studs down it (dips included).
function MapGeometry.landPoint(g, along: number): Vector3
	return g.landStart + g.landDown * along - Vector3.yAxis * dipAt(g, along)
end

-- The ground's up direction there.
function MapGeometry.landNormalAt(g, along: number): Vector3
	local _, rate = dipAt(g, along)
	return (g.landDown - Vector3.yAxis * rate):Cross(Vector3.xAxis).Unit
end

-- Straight pieces that follow the landing slope: { from, to } distances down it. One piece
-- where it's plain, `perDip` pieces through each dip.
function MapGeometry.landSegments(g, perDip: number?)
	local cuts = { 0 }
	local dips = table.clone(g.dips)
	table.sort(dips, function(a, b)
		return a.at < b.at
	end)
	for _, dip in dips do
		local n = perDip or 16
		for i = 0, n do
			local at = dip.at + dip.length * i / n
			if at > cuts[#cuts] + 1e-3 and at < g.landLength then
				table.insert(cuts, at)
			end
		end
	end
	if g.landLength > cuts[#cuts] + 1e-3 then
		table.insert(cuts, g.landLength)
	end
	local segments = {}
	for i = 1, #cuts - 1 do
		table.insert(segments, { cuts[i], cuts[i + 1] })
	end
	return segments
end

-- Studs up the ramp from the bottom for a ramp level (a fraction of the standard ramp).
function MapGeometry.startDistance(_def, rampLevel)
	local t = math.clamp(rampLevel, 0, Ramp.maxLevel) / Ramp.maxLevel
	return MegaRamp.standard.ramp.length * (Ramp.startFraction + (Ramp.topFraction - Ramp.startFraction) * t)
end

-- Where a rider starts on a lane (MapGeometry.lane; nil = a lane with no upgrades), `hover` studs
-- off the deck, facing down it.
function MapGeometry.spawnCFrame(def, rampLevel, hover, lane)
	lane = lane or MapGeometry.lane(MapGeometry.get(def), nil)
	local position = lane.bottom - lane.down * MapGeometry.startDistance(def, rampLevel) + lane.normal * hover
	return CFrame.lookAt(position, position + lane.down, lane.normal)
end

-- How far up a lane's slope a position is: studs from the foot of the ramp, measured along the
-- slope (negative past the foot, on the runout). Compare with startDistance (Controllers/RampGuard).
function MapGeometry.upTheRamp(lane, position: Vector3): number
	return (position - lane.bottom):Dot(-lane.down)
end

-- Lowest ground height of the map (the park at the bottom of the landing slope).
function MapGeometry.floorY(def)
	return MapGeometry.get(def).landEnd.Y
end

return MapGeometry
