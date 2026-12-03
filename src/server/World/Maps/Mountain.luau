-- Mountain dressing (Config/Maps mountain, dress = "Mountain"): the low-poly pack's nature and
-- mountain assets on the ravine. Pines and boulders on the run itself (snowy ones up high), rock
-- cliffs, pine woods and scree on the steep ravine walls either side, and big snowy peaks and
-- ranges along the rims. Everything is dropped onto the terrain (World/TerrainBuilder).
local Build = require(script.Parent.Parent.Build)
local Dress = require(script.Parent.Parent.Dress)

local Mountain = {}

local RUN_STEP = 140 -- studs down the slope between rows of things on the run
local WALL_STEP = 90 -- ... and on the ravine walls
local RIM_STEP = 2200 -- between the big backdrop peaks on the rims
local SNOW_DEPTH = 2300 -- studs below the start where the snowy trees and rocks stop

local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include

-- The terrain under (x, z): position and normal, or nil (water, nothing).
local function ground(g, x, z)
	terrainOnly.FilterDescendantsInstances = { workspace.Terrain }
	local top = Vector3.new(g.origin.X + x, g.origin.Y + 3000, z)
	local hit = workspace:Raycast(top, Vector3.new(0, -60000, 0), terrainOnly)
	if hit and hit.Material ~= Enum.Material.Water then
		return hit.Position, hit.Normal
	end
	return nil
end

local function snowy(g, y)
	return y > g.origin.Y - SNOW_DEPTH
end

local function drop(g, folder, rng, name, x, z, scale, sink, tilt)
	local at, normal = ground(g, x, z)
	if not at then
		return
	end
	local frame = if tilt then CFrame.fromMatrix(at, normal:Cross(Vector3.zAxis).Unit:Cross(normal).Unit, normal) else CFrame.new(at)
	local size = Dress.size(name) * scale
	Dress.put(name, frame * CFrame.new(0, -sink * size.Y, 0) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), folder, scale)
end

-- On the run: pines and boulders spread across the slope (kept off the very top of the landing).
local function run(def, g, folder, rng)
	local half = def.landing.width / 2 - 30
	for along = 260, g.landLength - 60, RUN_STEP do
		local z = Dress.ground(g, along, 0).Z
		local y = Dress.ground(g, along, 0).Y
		local high = snowy(g, y)
		for _ = 1, 2 do
			local x = rng:NextNumber(-half, half)
			if rng:NextNumber() < 0.55 then
				local tree = if high then Dress.pick(rng, { "PineTree_Snowy", "PineTree_SnowySmall" }) else Dress.pick(rng, { "PineTree_Tall", "PineTree_Medium", "PineTree_Small", "PineTree_Young" })
				drop(g, folder, rng, tree, x, z + rng:NextNumber(-40, 40), rng:NextNumber(1.1, 1.7), 0.02, false)
			else
				local rock = if high then Dress.pick(rng, { "Boulder_Snowy", "Boulder_Tall", "Boulder_Snowy" }) else Dress.pick(rng, { "Boulder_Large", "Boulder_Tall", "Boulder_Cluster", "Boulder_Flat" })
				drop(g, folder, rng, rock, x, z + rng:NextNumber(-40, 40), rng:NextNumber(1.2, 2.2), 0.25, false)
			end
		end
	end
end

-- The ravine walls: cliffs where it's steep, pine woods where it's gentler, scree at the foot.
local function walls(def, g, folder, rng)
	local t = def.terrain
	local inner = def.landing.width / 2 + 40
	for along = 0, g.landLength + def.parkLength, WALL_STEP do
		local z = Dress.ground(g, math.min(along, g.landLength), 0).Z + math.max(0, along - g.landLength)
		for _, side in { -1, 1 } do
			for _ = 1, 3 do
				local x = side * rng:NextNumber(inner, t.halfWidth - 60)
				local at, normal = ground(g, x, z + rng:NextNumber(-40, 40))
				if at then
					local high = snowy(g, at.Y)
					local steep = normal.Y < 0.72
					if steep then
						local cliff = if high then "RockCliff_Snowy" else "RockCliff"
						-- cliffs lean into the wall, their face turned towards the run
						local face = CFrame.lookAt(at, at + Vector3.new(-side, 0, 0))
						local scale = rng:NextNumber(1.4, 2.6)
						Dress.put(cliff, face * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, -0.3 * Dress.size(cliff).Y * scale, 0), folder, scale)
					elseif rng:NextNumber() < 0.7 then
						local tree = if high then Dress.pick(rng, { "PineTree_Snowy", "PineTree_SnowySmall" }) else Dress.pick(rng, { "PineTree_Tall", "PineTree_Medium", "PineTree_Tall", "BirchTree", "DeadTree" })
						Dress.put(tree, CFrame.new(at - Vector3.new(0, 1, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), folder, rng:NextNumber(1.3, 2.2))
					else
						local rock = if high then "Boulder_Snowy" else Dress.pick(rng, { "RockPile_Scree", "Boulder_Large", "Boulder_Cluster" })
						Dress.put(rock, CFrame.new(at - Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), folder, rng:NextNumber(1.5, 3))
					end
				end
			end
		end
	end
end

-- Big snowy peaks and ranges along both rims, so the ravine has mountains above it.
local function rims(def, g, folder, rng)
	local t = def.terrain
	local i = 0
	for along = 600, g.landLength, RIM_STEP do
		local z = Dress.ground(g, along, 0).Z
		for _, side in { -1, 1 } do
			i += 1
			local x = side * (t.halfWidth - 120)
			local at = ground(g, x, z + rng:NextNumber(-300, 300))
			if at then
				local name = if i % 3 == 0 then "MountainRange_Snowy" else "MountainPeak_Snowy"
				local scale = rng:NextNumber(1.4, 2.2)
				-- long side along the ravine
				local frame = CFrame.new(at - Vector3.new(0, 40 * scale, 0)) * CFrame.Angles(0, math.pi / 2 + rng:NextNumber(-0.3, 0.3), 0)
				Dress.put(name, frame, folder, scale, false)
			end
		end
	end
end

-- Pines both sides of the mega ramp, up the mountain.
local function rampTrees(def, g, folder, rng)
	for along = 60, def.ramp.length - 40, 70 do
		for _, side in { -1, 1 } do
			local x = side * rng:NextNumber(def.ramp.width / 2 + 25, def.landing.width / 2)
			local z = (g.origin + g.down * along).Z
			local at = ground(g, x, z)
			if at then
				local tree = if snowy(g, at.Y) then Dress.pick(rng, { "PineTree_Snowy", "PineTree_SnowySmall" }) else Dress.pick(rng, { "PineTree_Tall", "PineTree_Medium" })
				Dress.put(tree, CFrame.new(at - Vector3.new(0, 1, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), folder, rng:NextNumber(1.3, 2))
			end
		end
	end
end

function Mountain.build(def, g, model)
	local rng = Random.new(def.seed + 300)
	def.parkLength = def.parkLength or 400
	local folder = Build.model("Nature", model)
	run(def, g, Build.model("Run", folder), rng)
	walls(def, g, Build.model("Walls", folder), rng)
	rims(def, g, Build.model("Rims", folder), rng)
	rampTrees(def, g, Build.model("RampTrees", folder), rng)
end

return Mountain
