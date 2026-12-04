-- Streets dressing (Config/Maps streets, dress = "Streets"): a four-lane town road down the hill,
-- golden hour. Tightly packed houses on both sides with little front gardens (picket fences,
-- railings round the front steps, plants and bins), pavements with lamp posts, street furniture
-- spaced out along the kerb, telephone poles with cables strung across the road, side roads
-- turning off now and then (corner shops, signs, give-way lines, zebra crossings) and plenty of
-- cars in the lanes and parked along the kerbs (cars are hazards: they blow up when you hit them).
-- The pack's assets are in ServerStorage.Assets.LowPoly (World/Dress), cars in ServerStorage.Assets.Cars.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local P = require(ReplicatedStorage.Shared.Config.Palette)
local Build = require(script.Parent.Parent.Build)
local Dress = require(script.Parent.Parent.Dress)
local Props = require(script.Parent.Parent.Props)

local Streets = {}

-- Across the street (studs from the centre line)
local ROAD = 96 -- half the road's width
local LANES = { 24, 72 } -- lane centres; +x lanes run downhill, -x lanes uphill (drive on the left)
local KERB = 1.2
local PAVEMENT = 28
local GARDEN = 16
local FRONT = ROAD + PAVEMENT + GARDEN -- where the house fronts stand
local OUTER = 210 -- the force field
local ON_PAVEMENT = -0.8 -- "sink" that stands things on top of the pavement

-- Down the street
local CLEAR_TOP = 260 -- the top of the slope stays clear of cars (riders land there)
local LAMP_STEP = 84
local POLE_STEP = 168
local FURNITURE_STEP = 42
local JUNCTION_EVERY = { 900, 1500 } -- studs between side roads
local SIDE_ROAD = 56 -- side road width (between the corner buildings)
local HOUSE_SCALE = 1.3
local LANE_GAP = { 70, 210 } -- studs between cars in a lane
local PARKED_GAP = { 30, 110 }

local HOUSES = {
	"Building_TownhouseOchre", "Building_NarrowBlue", "Building_RoseShop", "Building_TerraceCream",
	"Building_BrickTerrace", "Building_ApartmentGrey", "Building_NarrowBlue", "Building_TerraceCream",
}
local CORNERS = { "Building_CornerShop", "Building_CornerTerracotta" }

-- A flat strip on the slope (and on across the flat park at the bottom), x from..to.
local function strip(g, folder, name, from, to, height, color, material, alongFrom, alongTo)
	local function piece(a, b, normal)
		local length = (b - a).Magnitude
		if length < 0.5 then
			return
		end
		local frame = CFrame.fromMatrix((a + b) / 2, normal:Cross((b - a).Unit).Unit, normal)
		for _, part in Build.tiled({ Name = name, Size = Vector3.new(to - from, height, length), CFrame = frame * CFrame.new((from + to) / 2, height / 2, 0), Color = color, Material = material, Parent = folder }) do
			part.CanTouch = false
		end
	end
	alongFrom = alongFrom or 0
	alongTo = alongTo or g.landLength
	local slopeTo = math.min(alongTo, g.landLength)
	if slopeTo > alongFrom then
		piece(Dress.ground(g, alongFrom, 0), Dress.ground(g, slopeTo, 0), g.landNormal)
	end
	if alongTo > g.landLength then
		piece(Dress.ground(g, math.max(alongFrom, g.landLength), 0), Dress.ground(g, alongTo, 0), Vector3.yAxis)
	end
end

-- Side roads: where each one turns off, and which side(s).
local function junctions(def, g, rng)
	local list = {}
	local along = rng:NextNumber(500, 800)
	while along < g.landLength - 400 do
		local roll = rng:NextNumber()
		table.insert(list, { at = along, sides = if roll < 0.3 then { -1, 1 } elseif roll < 0.65 then { -1 } else { 1 } })
		along += rng:NextNumber(JUNCTION_EVERY[1], JUNCTION_EVERY[2])
	end
	return list
end

local function junctionAt(list, along, side, margin)
	for _, j in list do
		if math.abs(along - j.at) < SIDE_ROAD / 2 + margin then
			for _, s in j.sides do
				if s == side or side == 0 then
					return j
				end
			end
		end
	end
	return nil
end

-- Road markings: dashed centre line, dashed lane lines, solid edge lines.
local function markings(def, g, folder, list)
	local function dash(along, x, length, width)
		Build.decor({ Name = "Marking", Size = Vector3.new(width, 0.1, length), CFrame = Dress.flat(g, along, x, 0, 0.05), Color = P.White, Material = Enum.Material.SmoothPlastic, Parent = folder })
	end
	for along = 30, g.landLength + def.parkLength - 30, 24 do
		dash(along, 0, 12, 1.2)
		Dress.yield()
	end
	for _, x in { -48, 48 } do
		for along = 30, g.landLength + def.parkLength - 30, 18 do
			dash(along, x, 6, 0.8)
		end
	end
	for _, side in { -1, 1 } do
		local from = 0
		for _, j in list do -- the edge line breaks at side roads
			if table.find(j.sides, side) then
				local to = j.at - SIDE_ROAD / 2 - 8
				if to > from then
					strip(g, folder, "EdgeLine", side * (ROAD - 4) - 0.5, side * (ROAD - 4) + 0.5, 0.08, P.White, Enum.Material.SmoothPlastic, from, to)
				end
				from = j.at + SIDE_ROAD / 2 + 8
			end
		end
		strip(g, folder, "EdgeLine", side * (ROAD - 4) - 0.5, side * (ROAD - 4) + 0.5, 0.08, P.White, Enum.Material.SmoothPlastic, from, g.landLength + def.parkLength)
	end
end

-- Pavements, kerbs and garden strips down both sides, broken at the side roads (which get their
-- own pavements running out to the force field).
local function pavements(def, g, folder, list)
	local total = g.landLength + def.parkLength
	for _, side in { -1, 1 } do
		local x0, x1 = ROAD, ROAD + PAVEMENT
		local function run(from, to)
			if to - from < 1 then
				return
			end
			local lo, hi = math.min(side * x0, side * (x0 + KERB)), math.max(side * x0, side * (x0 + KERB))
			strip(g, folder, "Kerb", lo, hi, 0.9, P.Stone, Enum.Material.Concrete, from, to)
			lo, hi = math.min(side * (x0 + KERB), side * x1), math.max(side * (x0 + KERB), side * x1)
			strip(g, folder, "Pavement", lo, hi, 0.8, P.Concrete, Enum.Material.Pavement, from, to)
			lo, hi = math.min(side * x1, side * OUTER), math.max(side * x1, side * OUTER)
			strip(g, folder, "Gardens", lo, hi, 0.6, P.GrassDark, Enum.Material.Grass, from, to)
		end
		local from = 0
		for _, j in list do
			if table.find(j.sides, side) then
				run(from, j.at - SIDE_ROAD / 2)
				from = j.at + SIDE_ROAD / 2
				-- the side road's own pavements and give-way line
				for _, edge in { -1, 1 } do
					local along = j.at + edge * (SIDE_ROAD / 2 - 6)
					local lo, hi = math.min(side * ROAD, side * OUTER), math.max(side * ROAD, side * OUTER)
					Build.part({ Name = "SidePavement", Size = Vector3.new(hi - lo, 0.8, 12), CFrame = Dress.flat(g, along, (lo + hi) / 2, 0, 0.4), Color = P.Concrete, Material = Enum.Material.Pavement, Parent = folder })
				end
				for k = 0, 5 do
					local x = side * (ROAD + 2)
					Build.decor({ Name = "GiveWay", Size = Vector3.new(0.8, 0.1, 3), CFrame = Dress.flat(g, j.at - SIDE_ROAD / 2 + 14 + k * 5.5, x, 0, 0.05), Color = P.White, Parent = folder })
					Build.decor({ Name = "GiveWay", Size = Vector3.new(0.8, 0.1, 3), CFrame = Dress.flat(g, j.at - SIDE_ROAD / 2 + 14 + k * 5.5, x + side * 1.6, 0, 0.05), Color = P.White, Parent = folder })
				end
				for x = ROAD + 20, OUTER, 16 do -- the side road's centre line
					Build.decor({ Name = "Marking", Size = Vector3.new(8, 0.1, 1), CFrame = Dress.flat(g, j.at, side * x, 0, 0.05), Color = P.White, Parent = folder })
				end
			end
		end
		run(from, total)
	end
end

-- A front garden: picket fence along the pavement with a gate gap, stone steps up to the door with
-- iron railings either side, plants, and a wheelie bin or two.
local function garden(g, folder, rng, along, side, width)
	local fenceX = side * (ROAD + PAVEMENT + 1)
	local picket = Dress.size("Fence_Picket").X
	local lean = Dress.face(side, 0) -- turned to run along the street
	for z = along - width / 2 + picket / 2, along + width / 2 - picket / 2, picket do
		if math.abs(z - along) > picket * 0.6 then
			Dress.put("Fence_Picket", Dress.flat(g, z, fenceX, math.pi / 2, 0.6), folder)
		end
	end
	local frame = Dress.flat(g, along, side * (FRONT - 3), 0, 0.6)
	for step = 0, 2 do
		Build.part({ Name = "Step", Size = Vector3.new(6 - step * 1.6, 0.8 + step * 0.8, 6), CFrame = frame * CFrame.new(side * (-step * 1.6) / 2 + side * (step * 1.6), (0.8 + step * 0.8) / 2, 0), Color = P.Stone, Material = Enum.Material.Slate, Parent = folder })
	end
	for _, edge in { -1, 1 } do
		Dress.put("Railing_Iron", Dress.flat(g, along + edge * 3.6, side * (FRONT - 4), 0, 0.6), folder, 0.75)
	end
	local plants = { "Bush_Small", "Bush_Flowering", "FlowerPatch_Mixed", "Planter_Street", "Flower_Tulip", "Bush_Berry", "Grass_TuftTall" }
	for _, edge in { -1, 1 } do
		if width > 16 then
			Dress.put(Dress.pick(rng, plants), Dress.flat(g, along + edge * (width / 4 + 2), side * (FRONT - 8), rng:NextNumber(0, 6), 0.6), folder, rng:NextNumber(0.9, 1.2))
		end
	end
	if rng:NextNumber() < 0.55 then
		Dress.put(Dress.pick(rng, { "Bin_Wheelie", "Bin_WheelieBlue" }), Dress.upright(g, along + width / 2 - 3, side * (FRONT - 3), lean + math.pi, -0.6), folder)
	end
end

-- Air conditioners, satellite dishes and drainpipes on some of the house fronts.
local function fixtures(g, folder, rng, along, side, width, height, base)
	local facade = side * (FRONT - 0.6)
	local lean = Dress.face(-side, 0)
	if rng:NextNumber() < 0.55 then
		local up = rng:NextNumber(10, math.max(12, height * 0.6))
		local offset = (width / 2 - 2.5) * (if rng:NextNumber() < 0.5 then -1 else 1)
		Dress.put("Part_ACUnit", CFrame.new(Dress.ground(g, along + offset, facade) + Vector3.new(0, up - base, 0)) * CFrame.Angles(0, lean, 0), folder)
	end
	if rng:NextNumber() < 0.35 then
		local offset = (width / 2 - 2) * (if rng:NextNumber() < 0.5 then -1 else 1)
		Dress.put("Part_SatelliteDish", CFrame.new(Dress.ground(g, along + offset, facade) + Vector3.new(0, height * 0.82 - base, 0)) * CFrame.Angles(0, lean, 0), folder)
	end
	if rng:NextNumber() < 0.4 then
		Dress.put("Part_Drainpipe", CFrame.new(Dress.ground(g, along + width / 2 - 0.6, facade) - Vector3.new(0, base, 0)) * CFrame.Angles(0, lean, 0), folder, height / Dress.size("Part_Drainpipe").Y * 0.9)
	end
end

-- Tightly packed houses down both sides (fronts on the FRONT line facing the road), corner shops
-- either side of each side road. Returns the house slots for the gardens.
local function houses(def, g, folder, rng, list)
	local fronts = Build.model("Fronts", folder)
	for _, side in { -1, 1 } do
		local along = 4
		local yaw = Dress.face(-side, 0)
		local lastName = nil
		while along < g.landLength + def.parkLength - 30 do
			local j = junctionAt(list, along, side, 0)
			if j then
				along = j.at + SIDE_ROAD / 2 + 1
				continue
			end
			local nextJunction = junctionAt(list, along + 40, side, 0)
			local corner = nextJunction ~= nil or junctionAt(list, along - 30, side, 0) ~= nil
			local name = if corner then Dress.pick(rng, CORNERS) else Dress.pick(rng, HOUSES)
			if name == lastName then
				name = HOUSES[(table.find(HOUSES, name) or 0) % #HOUSES + 1]
			end
			lastName = name
			local size = Dress.size(name) * HOUSE_SCALE
			local width, depth = size.X, size.Z -- width along the street once turned
			if nextJunction and along + width > nextJunction.at - SIDE_ROAD / 2 then
				along = nextJunction.at - SIDE_ROAD / 2 + 0.01 -- leave the gap (filled by the side road)
				continue
			end
			local centre = along + width / 2
			local base = Dress.drop(g, width) * 2 -- uphill corner sits in the ground, downhill on it
			Dress.put(name, Dress.upright(g, centre, side * (FRONT + depth / 2), yaw, base), folder, HOUSE_SCALE)
			garden(g, fronts, rng, centre, side, width)
			fixtures(g, fronts, rng, centre, side, width, size.Y, base)
			along += width + 0.4
		end
	end
	-- a row across the bottom of the park, facing up the hill
	local x = -OUTER
	while x < OUTER do
		local name = Dress.pick(rng, HOUSES)
		local size = Dress.size(name) * HOUSE_SCALE
		Dress.put(name, Dress.upright(g, g.landLength + def.parkLength - size.Z / 2 - 4, x + size.X / 2, math.pi), folder, HOUSE_SCALE)
		x += size.X + 0.4
	end
end

-- Lamp posts along both kerbs, facing the road.
local function lamps(def, g, folder, list)
	for _, side in { -1, 1 } do
		for along = 40 + (if side > 0 then LAMP_STEP / 2 else 0), g.landLength + def.parkLength - 40, LAMP_STEP do
			if not junctionAt(list, along, side, 6) then
				Dress.put("LampPost_Modern", Dress.upright(g, along, side * (ROAD + 3), Dress.face(-side, 0), ON_PAVEMENT), folder, 1.15)
			end
		end
	end
end

-- Telephone poles at the back of the pavements, cables strung across the road between facing
-- poles and along each side.
local function cables(def, g, folder, list)
	local poleTop = Dress.size("TelephonePole").Y * 1.1 - 2.5
	local wire = { Name = "Cable", Color = Color3.fromRGB(28, 28, 32), Material = Enum.Material.SmoothPlastic, CastShadow = false }
	local function sag(a, b, drop, segments)
		for i = 0, segments - 1 do
			local t0, t1 = i / segments, (i + 1) / segments
			local p0 = a:Lerp(b, t0) - Vector3.new(0, drop * 4 * t0 * (1 - t0), 0)
			local p1 = a:Lerp(b, t1) - Vector3.new(0, drop * 4 * t1 * (1 - t1), 0)
			local props = table.clone(wire)
			props.Parent = folder
			local part = Build.tube(p0, p1, 0.12, props)
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		end
		Dress.yield()
	end
	local previous = {}
	for along = 120, g.landLength + def.parkLength - 60, POLE_STEP do
		local tops = {}
		for _, side in { -1, 1 } do
			local at = along
			if junctionAt(list, at, side, 10) then
				at += SIDE_ROAD + 20
			end
			local x = side * (ROAD + PAVEMENT - 3)
			Dress.put("TelephonePole", Dress.upright(g, at, x, Dress.face(-side, 0), ON_PAVEMENT), folder, 1.1)
			tops[side] = Dress.ground(g, at, x) + Vector3.new(0, poleTop, 0)
		end
		for k, offset in { -2.2, 0, 2.2 } do -- three cables across, a little apart
			local shift = Vector3.new(0, -k * 0.6, offset)
			sag(tops[-1] + shift, tops[1] + shift, 9 + k, 8)
		end
		for _, side in { -1, 1 } do
			if previous[side] then
				sag(previous[side], tops[side], 4, 5)
			end
			previous[side] = tops[side]
		end
	end
end

-- Things along the kerb, one every FURNITURE_STEP, in a sensible mix: bins near benches, post
-- boxes and phone boxes now and then, hydrants and cabinets, and a bus stop every so often.
local function furniture(def, g, folder, rng, list)
	local cycle = { "Bin_Litter", "FireHydrant", "Bench", "StreetCabinet", "Bollards", "PostBox_Pillar", "Bin_Litter", "GritBin", "BikeRack", "PhoneBox_Red", "Bench", "FireHydrant", "Mailbox_Post", "BusStop" }
	for _, side in { -1, 1 } do
		local i = if side > 0 then 4 else 0
		for along = 60, g.landLength + def.parkLength - 40, FURNITURE_STEP do
			if junctionAt(list, along, side, 8) then
				continue
			end
			i += 1
			local kind = cycle[i % #cycle + 1]
			local x = side * (ROAD + 6)
			local toRoad = Dress.face(-side, 0)
			if kind == "Bench" then
				Dress.put("Bench_Street", Dress.upright(g, along, side * (ROAD + PAVEMENT - 5), toRoad, ON_PAVEMENT), folder, 1.2)
				Dress.put("Planter_Street", Dress.upright(g, along + 7, side * (ROAD + PAVEMENT - 5), toRoad, ON_PAVEMENT), folder)
			elseif kind == "Bollards" then
				for k = -1, 1 do
					Dress.put("Bollard", Dress.upright(g, along + k * 4, x - side * 3, 0, ON_PAVEMENT), folder)
				end
			elseif kind == "BusStop" then
				Dress.put("BusStop", Dress.upright(g, along, side * (ROAD + PAVEMENT - 7), toRoad, ON_PAVEMENT), folder, 1.2)
				Build.decor({ Name = "BusLane", Size = Vector3.new(0.8, 0.1, 40), CFrame = Dress.flat(g, along, side * (ROAD - 16), 0, 0.05), Color = P.Sun, Parent = folder })
			else
				Dress.put(kind, Dress.upright(g, along, x, toRoad, ON_PAVEMENT), folder)
			end
			if i % 3 == 0 then -- drains in the gutter and covers in the road
				Dress.put("StormDrain", Dress.flat(g, along + 10, side * (ROAD - 1.5), Dress.face(side, 0), 0.02), folder)
				Dress.put("ManholeCover", Dress.flat(g, along + 20, side * rng:NextNumber(8, ROAD - 20), 0, 0.03), folder)
			end
		end
	end
end

-- Corner signs, give-way signs, traffic lights and a zebra crossing with beacons at side roads.
local function junctionDressing(def, g, folder, rng, list)
	for n, j in list do
		for _, side in j.sides do
			for _, edge in { -1, 1 } do
				local along = j.at + edge * (SIDE_ROAD / 2 + 2)
				Dress.put("Sign_StreetName", Dress.upright(g, along, side * (ROAD + PAVEMENT - 2), Dress.face(-side, 0), ON_PAVEMENT), folder, 1.3)
				Dress.put("Bollard", Dress.upright(g, along, side * (ROAD + 3), 0, ON_PAVEMENT), folder)
			end
			Dress.put(if n % 2 == 0 then "Sign_GiveWay" else "Sign_NoEntry", Dress.upright(g, j.at - SIDE_ROAD / 2 + 4, side * (ROAD + 12), Dress.face(side, 0), ON_PAVEMENT), folder, 1.2)
		end
		if n % 2 == 1 then
			local along = j.at - SIDE_ROAD / 2 - 40
			for x = -ROAD + 6, ROAD - 6, 5 do -- zebra stripes
				Build.decor({ Name = "Zebra", Size = Vector3.new(2.6, 0.1, 14), CFrame = Dress.flat(g, along, x, 0, 0.06), Color = P.White, Parent = folder })
			end
			for _, side in { -1, 1 } do
				Dress.put("BelishaBeacon", Dress.upright(g, along - 8, side * (ROAD + 4), 0, ON_PAVEMENT), folder, 1.1)
				Dress.put("BelishaBeacon", Dress.upright(g, along + 8, side * (ROAD + 4), 0, ON_PAVEMENT), folder, 1.1)
			end
		else
			for _, side in { -1, 1 } do
				Dress.put("TrafficLight", Dress.upright(g, j.at - SIDE_ROAD / 2 - 14, side * (ROAD + 4), Dress.face(0, -1), ON_PAVEMENT), folder, 1.3)
			end
		end
		if rng:NextNumber() < 0.35 then -- roadworks: cones and a barrier in the outside lane
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			local along = j.at + rng:NextNumber(120, 300)
			for k = 0, 6 do
				Dress.put("TrafficCone", Dress.flat(g, along + k * 8, side * (ROAD - 14 - k * 1.5), 0, 0), folder, 1.4)
			end
			Dress.put("RoadBarrier", Dress.flat(g, along + 60, side * (ROAD - 12), 0, 0), folder, 1.3)
		end
	end
end

-- Cars: moving traffic in all four lanes and cars parked along both kerbs.
local function cars(def, g, folder, rng, list)
	local function place(along, x, yaw)
		local car = Props.car(rng)
		car:PivotTo(Dress.flat(g, along, x, yaw, 0))
		car.Parent = folder
		Dress.yield()
	end
	local total = g.landLength + def.parkLength - 30
	for _, lane in LANES do
		for _, side in { -1, 1 } do
			local along = CLEAR_TOP + rng:NextNumber(0, LANE_GAP[2])
			local yaw = if side > 0 then math.pi else 0 -- downhill lanes (+x) face +z
			while along < total do
				place(along, side * lane + rng:NextNumber(-2, 2), yaw + rng:NextNumber(-0.04, 0.04))
				along += rng:NextNumber(LANE_GAP[1], LANE_GAP[2])
			end
		end
	end
	for _, side in { -1, 1 } do
		local along = CLEAR_TOP + rng:NextNumber(0, 60)
		while along < total do
			if not junctionAt(list, along, side, 20) then
				place(along, side * (ROAD - 9), if side > 0 then math.pi else 0)
			end
			along += rng:NextNumber(PARKED_GAP[1], PARKED_GAP[2])
		end
	end
end

function Streets.build(def, g, model)
	local rng = Random.new(def.seed + 200)
	def.parkLength = def.parkLength or 400
	local folder = Build.model("Street", model)
	local list = junctions(def, g, rng)
	markings(def, g, Build.model("Markings", folder), list)
	pavements(def, g, Build.model("Pavements", folder), list)
	houses(def, g, Build.model("Houses", folder), rng, list)
	lamps(def, g, Build.model("Lamps", folder), list)
	cables(def, g, Build.model("Cables", folder), list)
	furniture(def, g, Build.model("Furniture", folder), rng, list)
	junctionDressing(def, g, Build.model("Junctions", folder), rng, list)
	cars(def, g, Build.model("Cars", folder), rng, list)
end

return Streets
