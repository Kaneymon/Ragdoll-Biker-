-- Hill & Park dressing (Config/Maps hill_park, dress = "Park"), laid out like a real park rather than
-- scattered: an iron railing round the edge with a tree avenue inside it, a cobbled path winding
-- down the middle with lamps, benches and bins along it, a stream across the middle (with ponds at
-- both ends and a little bridge where the path crosses), woodland groves, a picnic lawn, flower beds,
-- and a playground and plaza in the flat park at the bottom. The pack's assets are in
-- ServerStorage.Assets.LowPoly (World/Dress); swings and the jungle gym are the old park props.
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local P = require(ReplicatedStorage.Shared.Config.Palette)
local Build = require(script.Parent.Parent.Build)
local Dress = require(script.Parent.Parent.Dress)

local Park = {}

local EDGE = 200 -- the railing line (studs from the centre)
local AVENUE = 182 -- tree avenue inside the railing
local AVENUE_STEP = 46
local LAMP_STEP = 90 -- along the path
local BENCH_STEP = 170
local PATH_STEP = 22 -- cobble pieces overlap their neighbours a little on the bends
local PATH_SCALE = 1.25 -- the pack's cobble path is 10.6 studs wide
local PLAZA_AT = 160 -- studs past the foot of the slope (the path runs into its top edge)
local LAWN_TOP = 150 -- the top of the slope stays open (that's where riders land)

local function pathX(path, along)
	return path.amplitude * math.sin(along / path.wavelength * math.pi * 2)
end

local function pathSlope(path, along) -- dx per stud down the slope
	return path.amplitude * math.pi * 2 / path.wavelength * math.cos(along / path.wavelength * math.pi * 2)
end

-- x of a spot `offset` studs to the side of the path, measured square to it.
local function besidePath(path, along, offset)
	return pathX(path, along) + offset * math.sqrt(1 + pathSlope(path, along) ^ 2)
end

local function nearStream(def, along, margin)
	return math.abs(along - def.surround.stream.at) < margin
end

-- How far a spot is from the path's centre line (roughly, square to it).
local function fromPath(path, along, x)
	local dx = math.abs(x - pathX(path, along))
	return dx / math.sqrt(1 + pathSlope(path, along) ^ 2)
end

local function oldProp(folder, name, scale)
	local model = ServerStorage.Assets[folder][name]:Clone()
	model:ScaleTo(model:GetScale() * scale)
	return model
end

-- Iron railing down both sides and across the bottom; the force field is just outside it.
local function railings(def, g, folder)
	local piece = Dress.size("Railing_Iron").X
	local total = g.landLength + def.parkLength - 10
	for _, side in { -1, 1 } do
		for along = piece / 2, total, piece do
			Dress.put("Railing_Iron", Dress.flat(g, along, side * EDGE, math.pi / 2), folder)
		end
	end
	for x = -EDGE + piece / 2, EDGE - piece / 2, piece do
		Dress.put("Railing_Iron", Dress.upright(g, total, x, 0), folder)
	end
end

-- Trees evenly down both sides, big and small in turn, hedges between them in the lower half.
local function avenue(def, g, folder, rng)
	local i = 0
	for along = 40, g.landLength + def.parkLength - 40, AVENUE_STEP do
		i += 1
		for _, side in { -1, 1 } do
			local tree = if i % 2 == 0 then "RoundTree_Large" else "RoundTree_Small"
			if along > g.landLength * 0.45 and along < g.landLength * 0.55 then
				tree = "RoundTree_Autumn"
			end
			local size = Dress.size(tree)
			Dress.put(tree, Dress.upright(g, along, side * AVENUE, rng:NextNumber(0, math.pi * 2), Dress.drop(g, size.Z * 0.3)), folder, rng:NextNumber(0.95, 1.15))
			if along > g.landLength * 0.55 and along < g.landLength then
				Dress.put("Hedge_Straight", Dress.flat(g, along + AVENUE_STEP / 2, side * (AVENUE + 2), math.pi / 2), folder)
			end
		end
	end
end

-- The winding cobbled path, with lamps alternating sides and benches facing it (bin on one side,
-- planter on the other).
local function path(def, g, folder, rng)
	local spec = def.path
	local layer = 0
	-- down the slope it winds; across the flat park it eases round into the plaza's top edge
	local finish = g.landLength + PLAZA_AT - Dress.size("Paving_Plaza").X * 1.5
	local function course(along)
		if along <= g.landLength then
			return pathX(spec, along), pathSlope(spec, along)
		end
		local length = finish - g.landLength
		local t = math.clamp((along - g.landLength) / length, 0, 1)
		local x0, m0 = pathX(spec, g.landLength), pathSlope(spec, g.landLength) * length
		-- Hermite curve from the slope's end (position and heading) to the plaza's centre, heading straight
		local h00, h10, h01 = 2 * t ^ 3 - 3 * t ^ 2 + 1, t ^ 3 - 2 * t ^ 2 + t, -2 * t ^ 3 + 3 * t ^ 2
		local d00, d10 = (6 * t ^ 2 - 6 * t) / length, (3 * t ^ 2 - 4 * t + 1) / length
		return h00 * x0 + h10 * m0 + h01 * 0, d00 * x0 + d10 * m0
	end
	for along = spec.start, finish, PATH_STEP do
		local x, dx = course(along)
		layer += 1
		Dress.put("Path_Cobble_Straight", Dress.flat(g, along, x, math.atan2(dx, 1), 0.06 + (layer % 2) * 0.02), folder, PATH_SCALE, false)
	end
	local side = 1
	for along = spec.start + 40, g.landLength - 20, LAMP_STEP do
		side = -side
		if not nearStream(def, along, 24) then
			Dress.put("LampPost_Classic", Dress.upright(g, along, besidePath(spec, along, side * 11), 0, 0.4), folder, 1.2)
		end
	end
	side = -1
	for along = spec.start + 85, g.landLength - 40, BENCH_STEP do
		side = -side
		if nearStream(def, along, 40) then
			along += 60
		end
		local x = besidePath(spec, along, side * 15)
		local yaw = Dress.face(-side, 0) -- looking at the path
		-- a little wooden deck keeps the bench, bin and planter level on the slope
		local deck = Dress.pad(g, along, x, 9, 26, 0, "wood", folder)
		Dress.put("Bench_Street", Dress.onPad(g, deck, along, x, yaw), folder, 1.4)
		Dress.put("Bin_Litter", Dress.onPad(g, deck, along + 8.5, x, yaw), folder, 1.3)
		Dress.put("Planter_Street", Dress.onPad(g, deck, along - 9, x, yaw), folder, 1.2)
		Dress.put("FlowerPatch_Mixed", Dress.flat(g, along - 8, x + side * 8, rng:NextNumber(0, 6)), folder, 0.9)
	end
end

-- The stream across the middle (pieces end to end across the slope), ponds at both ends, a plank
-- bridge where the path crosses, reeds and stones along the banks.
local function stream(def, g, folder, rng)
	local at = def.surround.stream.at
	local length = Dress.size("Stream_Wide").Z
	for x = -EDGE + length / 2, EDGE - length / 2 + 1, length do
		Dress.put("Stream_Wide", Dress.flat(g, at, x, math.pi / 2, 0.05), folder, 1, false)
	end
	for _, side in { -1, 1 } do
		Dress.put("Pond", Dress.flat(g, at, side * (EDGE - 34), rng:NextNumber(0, 6), 0.04), folder, 1.6, false)
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2
			local x, z = side * (EDGE - 34) + math.cos(a) * 28, at + math.sin(a) * 28
			Dress.put(if i % 2 == 0 then "Reeds" else "Rock_Meadow_A", Dress.flat(g, z, x, rng:NextNumber(0, 6)), folder, rng:NextNumber(1, 1.4))
		end
	end
	for x = -EDGE + 60, EDGE - 60, 22 do
		if fromPath(def.path, at, x) > 16 then
			for _, bank in { -1, 1 } do
				local name = Dress.pick(rng, { "Reeds", "Grass_TuftTall", "Rock_Meadow_B", "Pebbles", "Reeds" })
				Dress.put(name, Dress.flat(g, at + bank * 16, x + rng:NextNumber(-6, 6), rng:NextNumber(0, 6)), folder, rng:NextNumber(1, 1.5))
			end
		end
	end
	-- the bridge: a low plank deck with rails, square to the stream
	local x = pathX(def.path, at)
	local frame = Dress.flat(g, at, x, math.atan2(pathSlope(def.path, at), 1), 0.9)
	local bridge = Build.model("Bridge", folder)
	for i = -7, 7 do
		Build.decor({ Name = "Plank", Size = Vector3.new(17, 0.5, 1.9), CFrame = frame * CFrame.new(0, 0.6 + 0.9 * math.cos(i / 7 * math.pi / 2), i * 2), Color = if i % 2 == 0 then P.Wood else P.WoodDark, Material = Enum.Material.WoodPlanks, Parent = bridge })
	end
	for _, side in { -1, 1 } do
		Build.decor({ Name = "Rail", Size = Vector3.new(0.6, 0.6, 30), CFrame = frame * CFrame.new(side * 8, 4, 0), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = bridge })
		for z = -14, 14, 7 do
			Build.decor({ Name = "Post", Size = Vector3.new(0.7, 4, 0.7), CFrame = frame * CFrame.new(side * 8, 2.2, z), Color = P.WoodDark, Material = Enum.Material.Wood, Parent = bridge })
		end
	end
end

-- A grove: trees on a loose grid with logs, stumps, ferns and mushrooms under them.
local function grove(def, g, folder, rng, fromAlong, toAlong, fromX, toX, trees)
	for along = fromAlong, toAlong, 34 do
		for x = fromX, toX, 34 do
			local a, px = along + rng:NextNumber(-9, 9), x + rng:NextNumber(-9, 9)
			if fromPath(def.path, a, px) > 26 then
				local tree = Dress.pick(rng, trees)
				Dress.put(tree, Dress.upright(g, a, px, rng:NextNumber(0, 6), Dress.drop(g, 6)), folder, rng:NextNumber(0.85, 1.2))
				local under = Dress.pick(rng, { "Fern", "Fern", "Mushrooms", "Log_Mossy", "TreeStump_Mossy", "Grass_Patch", "Bush_Small" })
				Dress.put(under, Dress.flat(g, a + rng:NextNumber(8, 14), px + rng:NextNumber(-8, 8), rng:NextNumber(0, 6)), folder, rng:NextNumber(1, 1.3))
			end
		end
	end
end

-- Picnic lawn: tables in two rows with a wheelie bin, shaded by autumn trees.
local function picnic(def, g, folder, rng, along, x)
	-- the tables stand on one big wooden deck, level with the top of the slope under it
	local deck = Dress.pad(g, along + 13, x + 22, 70, 52, 0, "wood", folder)
	for row = 0, 1 do
		for col = 0, 2 do
			local table_ = oldProp("Park", "PicnicTable", 1.5)
			table_:PivotTo(Dress.onPad(g, deck, along + row * 26, x + col * 22))
			table_.Parent = folder
		end
	end
	local slab = Dress.pad(g, along - 14, x - 32, 8, 8, 0, "concrete", folder)
	Dress.put("Bin_Wheelie", Dress.onPad(g, slab, along - 14, x - 32), folder, 1.3)
	Dress.put("RoundTree_Autumn", Dress.upright(g, along + 64, x + 22, rng:NextNumber(0, 6), Dress.drop(g, 6)), folder)
	Dress.put("RoundTree_Autumn", Dress.upright(g, along + 13, x + 76, rng:NextNumber(0, 6), Dress.drop(g, 6)), folder)
end

-- A flower bed: a block of mixed flowers with a picket border.
local function flowerBed(g, folder, rng, along, x)
	for i = -1, 1 do
		for j = 0, 1 do
			local name = Dress.pick(rng, { "FlowerPatch_Mixed", "Flower_Tulip", "Flower_Daisy", "Flower_Bluebell", "Flower_Buttercup" })
			Dress.put(name, Dress.flat(g, along + j * 6, x + i * 7, rng:NextNumber(0, 6)), folder, 1.3)
		end
	end
	local picket = Dress.size("Fence_Picket").X
	for _, side in { -1, 1 } do
		for i = -1, 1 do
			Dress.put("Fence_Picket", Dress.flat(g, along + 3 + side * 9, x + i * picket, 0), folder)
		end
		Dress.put("Fence_Picket", Dress.flat(g, along + 3, x + side * (picket * 1.5 + 0.3), math.pi / 2), folder, 2.1)
	end
end

-- Playground in the flat park: swings and climbing frames inside a picket fence.
local function playground(g, folder, along, x)
	local w, d = 80, 70
	local picket = Dress.size("Fence_Picket").X
	for px = x - w / 2 + picket / 2, x + w / 2 - picket / 2, picket do
		for _, z in { along - d / 2, along + d / 2 } do
			if math.abs(px - x) > 6 or z > along then -- a gate in the top fence
				Dress.put("Fence_Picket", Dress.flat(g, z, px, 0), folder)
			end
		end
	end
	for pz = along - d / 2 + picket / 2, along + d / 2 - picket / 2, picket do
		for _, px in { x - w / 2, x + w / 2 } do
			Dress.put("Fence_Picket", Dress.flat(g, pz, px, math.pi / 2), folder)
		end
	end
	for i, spot in { { -20, -15, "SwingSet" }, { 20, -15, "SwingSet" }, { -18, 18, "JungleGym" }, { 18, 18, "JungleGym" } } do
		local prop = oldProp("Park", spot[3], 1.6)
		prop:PivotTo(Dress.flat(g, along + spot[2], x + spot[1], if i % 2 == 0 then math.pi else 0))
		prop.Parent = folder
	end
	Dress.put("Bench_Street", Dress.upright(g, along - d / 2 - 6, x + 20, math.pi), folder, 1.4)
end

-- Plaza at the foot of the path: paving with benches round it and lamps at the corners.
local function plaza(g, folder, along, x)
	local tile = Dress.size("Paving_Plaza").X
	for i = -2, 2 do
		for j = -1, 2 do
			Dress.put("Paving_Plaza", Dress.flat(g, along + j * tile, x + i * tile, 0, 0.03 + ((i + j) % 2) * 0.02), folder, 1, false)
		end
	end
	for _, side in { -1, 1 } do
		Dress.put("LampPost_Classic", Dress.upright(g, along - tile * 1.5, x + side * tile * 2.5), folder, 1.2)
		Dress.put("LampPost_Classic", Dress.upright(g, along + tile * 2.5, x + side * tile * 2.5), folder, 1.2)
		Dress.put("Bench_Street", Dress.upright(g, along + tile * 0.5, x + side * tile * 2.2, Dress.face(-side, 0)), folder, 1.4)
		Dress.put("Planter_Street", Dress.upright(g, along + tile * 2, x + side * tile * 1.2, 0), folder, 1.4)
	end
end

-- Lawns: a light scatter of grass tufts, flowers and meadow rocks away from everything else.
local function lawns(def, g, folder, rng)
	for _ = 1, 260 do
		local along = rng:NextNumber(LAWN_TOP, g.landLength + def.parkLength - 30)
		local x = rng:NextNumber(-AVENUE + 14, AVENUE - 14)
		if fromPath(def.path, along, x) > 12 and not nearStream(def, along, 26) then
			local name = Dress.pick(rng, { "Grass_Tuft", "Grass_Tuft", "Grass_TuftTall", "Flower_Daisy", "Flower_Buttercup", "Rock_Meadow_B", "Grass_Patch" })
			Dress.put(name, Dress.flat(g, along, x, rng:NextNumber(0, 6)), folder, rng:NextNumber(1.2, 1.8))
		end
	end
end

-- Trees on the grassy terrain just outside the hill under the mega ramp lanes (the lanes fill the
-- hill inside the force field), dropped onto the terrain.
local function rampTrees(def, g, folder, rng)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	for along = 40, g.rampLength - 30, 48 do
		for _, side in { -1, 1 } do
			local x = side * (g.hillHalf + 60 + rng:NextNumber(0, 110))
			local z = (g.origin + g.down * along).Z
			local hit = workspace:Raycast(Vector3.new(g.origin.X + x, g.origin.Y + 1200, z), Vector3.new(0, -4000, 0), params)
			if hit and hit.Material ~= Enum.Material.Water then
				local tree = Dress.pick(rng, { "PineTree_Tall", "PineTree_Medium", "RoundTree_Large", "BirchTree" })
				Dress.put(tree, CFrame.new(hit.Position - Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), folder, rng:NextNumber(0.9, 1.2))
			end
		end
	end
end

-- Trees, rocks and bushes on the rolling hills outside the force field (dropped onto the terrain).
local function hillside(def, g, folder, rng)
	local s = def.surround
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local zFrom, zTo = g.origin.Z - 300, g.landEnd.Z + def.parkLength + 300
	for _ = 1, 420 do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local x = side * rng:NextNumber(s.flat + 40, s.halfWidth - 120)
		local z = rng:NextNumber(zFrom, zTo)
		local top = Vector3.new(g.origin.X + x, g.origin.Y + 1200, z)
		local hit = workspace:Raycast(top, Vector3.new(0, -4000, 0), params)
		if hit and hit.Material ~= Enum.Material.Water and hit.Normal.Y > 0.82 then
			local name = Dress.pick(rng, { "RoundTree_Large", "RoundTree_Small", "PineTree_Tall", "PineTree_Medium", "BirchTree", "RoundTree_Autumn", "Bush_Large", "Rock_Meadow_Big" })
			Dress.put(name, CFrame.new(hit.Position - Vector3.new(0, 1, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), folder, rng:NextNumber(1, 1.6))
		end
	end
end

function Park.build(def, g, model)
	local rng = Random.new(def.seed + 100)
	def.parkLength = def.parkLength or 400
	local folder = Build.model("Park", model)
	railings(def, g, Build.model("Railings", folder))
	avenue(def, g, Build.model("Avenue", folder), rng)
	path(def, g, Build.model("Path", folder), rng)
	stream(def, g, Build.model("Stream", folder), rng)
	local woods = Build.model("Groves", folder)
	grove(def, g, woods, rng, 260, 640, -158, -70, { "PineTree_Tall", "PineTree_Medium", "BirchTree", "PineTree_Small" })
	grove(def, g, woods, rng, 1000, 1420, 70, 158, { "BirchTree", "RoundTree_Small", "PineTree_Medium", "RoundTree_Large" })
	picnic(def, g, Build.model("Picnic", folder), rng, 300, 70)
	local beds = Build.model("FlowerBeds", folder)
	for _, spot in { { 700, -120 }, { 960, -130 }, { 1100, -60 }, { 560, 130 }, { 1500, 120 }, { 1560, -110 } } do
		if fromPath(def.path, spot[1], spot[2]) > 24 then
			flowerBed(g, beds, rng, spot[1], spot[2])
		end
	end
	playground(g, Build.model("Playground", folder), g.landLength + 200, -120)
	plaza(g, Build.model("Plaza", folder), g.landLength + PLAZA_AT, 0)
	lawns(def, g, Build.model("Lawns", folder), rng)
	rampTrees(def, g, Build.model("RampTrees", folder), rng)
	hillside(def, g, Build.model("Hillside", folder), rng)
end

return Park
