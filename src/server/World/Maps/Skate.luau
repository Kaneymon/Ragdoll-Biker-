-- Skate park dressing (Config/Maps skate_park, dress = "Skate"): the concrete run becomes one long
-- U-channel. Half-pipe walls curve up both sides all the way down (through the rolling dips and
-- across the flat park at the bottom) to metal coping and a flat deck along the force field. The
-- ramps, quarter pipes, launchers, rails and boxes (ServerStorage.Assets.Skate, Config/MeshProps)
-- are laid out in sets, one set to each flat stretch between the dips, a lot bigger than before.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapGeometry = require(ReplicatedStorage.Shared.Logic.MapGeometry)
local MeshProps = require(ReplicatedStorage.Shared.Config.MeshProps)
local Surfaces = require(ReplicatedStorage.Shared.Config.Surfaces)
local Build = require(script.Parent.Parent.Build)
local Dress = require(script.Parent.Parent.Dress)
local Props = require(script.Parent.Parent.Props)

local Skate = {}

-- Across the channel (studs from the centre line)
local FLOOR = 135 -- where the walls start curving up (the concrete floor is 270 wide)
local RADIUS = 52 -- the walls' curve: a quarter circle, vertical at the top
local DECK = 216 -- the deck runs out past the force field (at 210)
local SLABS = 9 -- flat slabs making up each wall's curve
local THICK = 2
local CONCRETE = Color3.fromRGB(178, 178, 172)
local COPING = Color3.fromRGB(122, 126, 134)

-- Sizes (relative to the stored models; the old random props were 1.3 to 1.7)
local RAMP_SCALE = 3.4
local RAIL_SCALE = 2.4
local CLEAR_TOP = 280 -- the top of the slope stays clear (riders land there)
local DIP_MARGIN = 70 -- kept clear before and after each dip

-- One length of both walls, coping and decks, on a straight piece of ground from a to b.
local function wallPiece(folder, a, b, normal, overlap)
	local dir = (b - a).Unit
	local length = (b - a).Magnitude + overlap * 2
	local frame = CFrame.fromMatrix((a + b) / 2, normal:Cross(dir).Unit, normal)
	for _, side in { -1, 1 } do
		local centre = Vector2.new(FLOOR, RADIUS)
		for i = 0, SLABS - 1 do
			local t0, t1 = i / SLABS * math.pi / 2, (i + 1) / SLABS * math.pi / 2
			local p0 = Vector2.new(FLOOR + RADIUS * math.sin(t0), RADIUS * (1 - math.cos(t0)))
			local p1 = Vector2.new(FLOOR + RADIUS * math.sin(t1), RADIUS * (1 - math.cos(t1)))
			local mid = (p0 + p1) / 2
			local out = (mid - centre).Unit * (THICK / 2) -- the slab sits behind the riding surface
			local at = mid + out
			local tilt = math.atan2(p1.Y - p0.Y, p1.X - p0.X)
			Build.tiled({
				Name = "HalfPipe",
				Size = Vector3.new((p1 - p0).Magnitude + 0.3, THICK, length),
				CFrame = frame * CFrame.new(side * at.X, at.Y, 0) * CFrame.Angles(0, 0, side * tilt),
				Color = CONCRETE,
				Material = Enum.Material.Concrete,
				Parent = folder,
			})
		end
		local top = FLOOR + RADIUS
		Build.tiled({ Name = "Deck", Size = Vector3.new(DECK - top, RADIUS + 2, length), CFrame = frame * CFrame.new(side * (top + DECK) / 2, (RADIUS - 2) / 2, 0), Color = CONCRETE, Material = Enum.Material.Concrete, Parent = folder })
		local coping = Build.part({ Name = "Coping", Size = Vector3.new(length, 1.6, 1.6), Shape = Enum.PartType.Cylinder, CFrame = frame * CFrame.new(side * (top + 0.4), RADIUS - 0.1, 0) * CFrame.Angles(0, math.pi / 2, 0), Color = COPING, Material = Enum.Material.Metal, Parent = folder })
		coping:SetAttribute(Surfaces.Attribute, "metal")
	end
	Dress.yield()
end

local function walls(def, g, folder)
	for _, seg in MapGeometry.landSegments(g) do
		local a, b = MapGeometry.landPoint(g, seg[1]), MapGeometry.landPoint(g, seg[2])
		local overlap = if seg[2] - seg[1] < 200 then 1.2 else 0
		wallPiece(folder, a, b, (b - a).Unit:Cross(Vector3.xAxis).Unit, overlap)
	end
	wallPiece(folder, g.landEnd, g.landEnd + Vector3.new(0, 0, def.parkLength), Vector3.yAxis, 0.6)
	-- close off the top end of each wall so it doesn't show its hollow back
	local frame = Dress.flat(g, 0, 0, 0, 0)
	for _, side in { -1, 1 } do
		for i = 0, 5 do
			local x = FLOOR + RADIUS * i / 6
			local h = RADIUS * (1 - math.cos(math.asin(math.min(1, (x + RADIUS / 12 - FLOOR) / RADIUS))))
			Build.part({ Name = "WallEnd", Size = Vector3.new(RADIUS / 6, h + 0.5, 2), CFrame = frame * CFrame.new(side * (x + RADIUS / 12), (h + 0.5) / 2 - 0.5, -1), Color = CONCRETE, Material = Enum.Material.Concrete, Parent = folder })
		end
	end
end

local function prop(key, scale, frame, folder, rng)
	local spec = table.clone(MeshProps.list[key])
	spec.scale = { scale, scale }
	local model = Props.mesh(spec, rng)
	model:PivotTo(frame)
	model.Parent = folder
	Dress.yield()
	return model
end

-- The flat stretches between the dips, { from, to } down the slope.
local function stretches(def, g)
	local dips = table.clone(g.dips)
	table.sort(dips, function(a, b)
		return a.at < b.at
	end)
	local list, from = {}, CLEAR_TOP
	for _, dip in dips do
		local to = dip.at - DIP_MARGIN
		if to - from > 200 then
			table.insert(list, { from, to })
		end
		from = dip.at + dip.length + DIP_MARGIN
	end
	if g.landLength - 60 - from > 200 then
		table.insert(list, { from, g.landLength - 60 })
	end
	return list
end

-- Feature sets, one per stretch, in turn.
local SETS = {
	-- a launch line down the middle: kicker, then hips either side, then a big jump box
	function(g, folder, rng, from, length)
		prop("skateLaunchRamps", RAMP_SCALE, Dress.flat(g, from + length * 0.22, 0, 0, 0), folder, rng)
		for _, side in { -1, 1 } do
			prop("hipBumps", RAMP_SCALE, Dress.flat(g, from + length * 0.5, side * 72, 0, 0), folder, rng)
		end
		prop("jumpBoxes", RAMP_SCALE, Dress.flat(g, from + length * 0.78, 0, 0, 0), folder, rng)
	end,
	-- a rail garden: long rails and boxes running down the slope in staggered rows
	function(g, folder, rng, from, length)
		local rows = math.max(2, math.floor(length / 130))
		for r = 0, rows - 1 do
			local along = from + length * (r + 0.5) / rows
			local shift = if r % 2 == 0 then 0 else 32
			for _, x in { -96, -32, 32, 96 } do
				local key = if (r + math.floor(x / 64)) % 3 == 0 then "grindBoxes" else "grindRails"
				prop(key, RAIL_SCALE, Dress.flat(g, along, x + shift * math.sign(x) * 0.5, math.pi / 2, 0), folder, rng)
			end
		end
	end,
	-- quarter pipes in pairs out to the sides, launchers in the middle
	function(g, folder, rng, from, length)
		for _, side in { -1, 1 } do
			prop("quarterPipes", RAMP_SCALE, Dress.flat(g, from + length * 0.25, side * 80, 0, 0), folder, rng)
			prop("skateLaunchRamps", RAMP_SCALE, Dress.flat(g, from + length * 0.55, side * 34, 0, 0), folder, rng)
		end
		prop("quarterPipes", RAMP_SCALE, Dress.flat(g, from + length * 0.82, 0, 0, 0), folder, rng)
		for _, side in { -1, 1 } do
			prop("grindRails", RAIL_SCALE, Dress.flat(g, from + length * 0.82, side * 90, math.pi / 2, 0), folder, rng)
		end
	end,
}

local function features(def, g, folder, rng)
	for i, stretch in stretches(def, g) do
		local from, to = stretch[1], stretch[2]
		SETS[(i - 1) % #SETS + 1](g, folder, rng, from, to - from)
	end
	-- a row of quarter pipes across the flat park at the bottom
	for _, x in { -96, 0, 96 } do
		prop("quarterPipes", RAMP_SCALE, Dress.flat(g, g.landLength + def.parkLength * 0.55, x, 0, 0), folder, rng)
	end
end

-- Benches and lamps up on the decks, looking into the channel.
local function decks(def, g, folder, rng)
	local top = FLOOR + RADIUS
	local x = (top + 210) / 2
	local i = 0
	for along = 120, g.landLength + def.parkLength - 40, 130 do
		i += 1
		local side = if i % 2 == 0 then 1 else -1
		local at = (Dress.flat(g, along, side * x, 0, 0) * CFrame.new(0, RADIUS, 0)).Position
		if i % 3 == 0 then
			Dress.put("LampPost_Modern", CFrame.new(at) * CFrame.Angles(0, Dress.face(-side, 0), 0), folder, 1.2)
		else
			prop("skateBenches", 1.6, CFrame.new(at) * CFrame.Angles(0, Dress.face(-side, 0), 0), folder, rng)
		end
	end
end

function Skate.build(def, g, model)
	local rng = Random.new(def.seed + 400)
	def.parkLength = def.parkLength or 400
	local folder = Build.model("SkatePark", model)
	local wallFolder = Build.model("HalfPipes", folder)
	wallFolder:SetAttribute(Surfaces.Attribute, "hard")
	walls(def, g, wallFolder)
	features(def, g, Build.model("Features", folder), rng)
	decks(def, g, Build.model("Decks", folder), rng)
end

return Skate
