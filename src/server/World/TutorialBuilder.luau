-- Builds the tutorial hill (Config/Tutorial, Logic/TutorialRules) as Workspace.World.Tutorial, so
-- the bike's ground rays find it like any map: a short street down a gentle hill (road, pavements,
-- lamp posts and low-poly houses from the pack, no cars), a skate park kicker across the bottom,
-- then a concrete landing slope that eases into a run-out with a brick wall at the end.
-- Invisible walls along both sides keep riders on the street.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local P = require(Shared.Config.Palette)
local Tutorial = require(Shared.Config.Tutorial)
local TutorialRules = require(Shared.Logic.TutorialRules)
local Build = require(script.Parent.Build)
local Dress = require(script.Parent.Dress)

local TutorialBuilder = {}

local SEED = 101
local SLAB = 2 -- road / concrete thickness
local KERB = 0.8 -- pavements stand this high above the road
local HOUSES = {
	"Building_TownhouseOchre", "Building_NarrowBlue", "Building_RoseShop", "Building_TerraceCream",
	"Building_BrickTerrace", "Building_ApartmentGrey",
}
local LAMP_STEP = 70

local function hasAsset(name)
	local pack = ServerStorage:FindFirstChild("Assets") and ServerStorage.Assets:FindFirstChild("LowPoly")
	return pack ~= nil and pack:FindFirstChild(name) ~= nil
end

-- A frame on a piece of road: +Z down it, +Y its up, at `along` studs down it, `x` across.
local function frameOn(piece, along, x)
	local at = piece.from + piece.along * along + Vector3.new(x, 0, 0)
	return CFrame.fromMatrix(at, Vector3.xAxis, piece.normal)
end

-- A box lying on a piece: `from`..`to` across, `top` = its top above the road surface, running
-- down the piece from `alongFrom` to `alongTo` (default: all of it).
local function slab(folder, piece, name, from, to, top, thickness, color, material, alongFrom, alongTo)
	alongFrom = alongFrom or 0
	alongTo = alongTo or piece.length
	local frame = frameOn(piece, (alongFrom + alongTo) / 2, (from + to) / 2)
	return Build.tiled({
		Name = name,
		Size = Vector3.new(to - from, thickness, alongTo - alongFrom),
		CFrame = frame * CFrame.new(0, top - thickness / 2, 0),
		Color = color,
		Material = material,
		Parent = folder,
	})
end

-- Ground height on the centre line at world z (the road surface).
local function heightAt(z)
	local pieces = TutorialRules.pieces()
	for _, piece in pieces do
		if z <= piece.to.Z then
			local t = math.clamp((z - piece.from.Z) / (piece.to.Z - piece.from.Z), 0, 1)
			return piece.from.Y + (piece.to.Y - piece.from.Y) * t
		end
	end
	return pieces[#pieces].to.Y
end

local function streetPiece(folder, piece)
	local half = Tutorial.road / 2
	local outer = half + Tutorial.pavement
	-- the run-in's pavements stop where the kicker starts (it sits on the road, wall to wall)
	local open = if piece.id == "runIn" then piece.length - Tutorial.kicker.length else piece.length
	slab(folder, piece, "Road", -half, half, 0, SLAB, P.Asphalt, Enum.Material.Asphalt)
	for _, side in { -1, 1 } do
		local a, b = side * half, side * outer
		slab(folder, piece, "Pavement", math.min(a, b), math.max(a, b), KERB, SLAB, P.Concrete, Enum.Material.Pavement, 0, open)
		local kerbA, kerbB = side * (half - 0.05), side * (half + 1.2) -- a hair proud of the pavement's edge (no z-fighting)
		slab(folder, piece, "Kerb", math.min(kerbA, kerbB), math.max(kerbA, kerbB), KERB + 0.05, SLAB, P.Stone, Enum.Material.Concrete, 0, open)
	end
	-- dashed centre line
	for along = 6, open - 14, 24 do
		Build.decor({ Name = "Line", Size = Vector3.new(0.8, 0.1, 10), CFrame = frameOn(piece, along + 5, 0) * CFrame.new(0, 0.05, 0), Color = P.White, Parent = folder })
	end
	-- lamp posts on both pavements, facing the road
	if hasAsset("LampPost_Modern") then
		for along = 20, open - 8, LAMP_STEP do
			for _, side in { -1, 1 } do
				local base = frameOn(piece, along + (if side > 0 then LAMP_STEP / 2 else 0), side * (half + 3)).Position
				if (base - piece.from):Dot(piece.along) < open - 8 then
					Dress.put("LampPost_Modern", CFrame.new(base + Vector3.new(0, KERB - 0.1, 0)) * CFrame.Angles(0, Dress.face(-side, 0), 0), folder, 1.15)
				end
			end
		end
	end
end

local function skatePiece(folder, piece)
	local outer = Tutorial.road / 2 + Tutorial.pavement
	slab(folder, piece, "Concrete", -outer, outer, 0, SLAB, P.ConcreteFloor, Enum.Material.Concrete)
	-- low concrete walls along both edges
	for _, side in { -1, 1 } do
		local a, b = side * outer, side * (outer + 2)
		slab(folder, piece, "SideWall", math.min(a, b), math.max(a, b), 5, 7, P.Concrete, Enum.Material.Concrete)
	end
end

-- Houses in a row along one side from z0 to z1 (studs down from the origin), fronts facing the
-- street `gap` studs past the pavement.
local function houseRow(folder, rng, side, z0, z1, gap)
	local front = Tutorial.road / 2 + Tutorial.pavement + gap
	local scale = Tutorial.houseScale
	local z = z0
	local last = nil
	while z < z1 do
		local name = Dress.pick(rng, HOUSES)
		if name == last then
			name = HOUSES[(table.find(HOUSES, name) or 0) % #HOUSES + 1]
		end
		last = name
		if not hasAsset(name) then
			return
		end
		local size = Dress.size(name) * scale
		local width, depth = size.X, size.Z -- width along the street once turned
		if z + width > z1 then
			return
		end
		local centreZ = Tutorial.origin.Z + z + width / 2
		-- on the grass, at its lowest corner, so the uphill side is buried rather than the downhill floating
		local base = math.min(heightAt(centreZ - width / 2), heightAt(centreZ + width / 2)) - 0.3
		local at = Vector3.new(Tutorial.origin.X + side * (front + depth / 2), base, centreZ)
		Dress.put(name, CFrame.new(at) * CFrame.Angles(0, Dress.face(-side, 0), 0), folder, scale)
		z += width + 0.4
	end
end

-- The kicker: a concrete wedge wall to wall at the end of the run-in, high end downhill, with a
-- steel coping along its lip. Its Launch tag makes the bike fly off it (Controllers/BikeController).
local function kicker(folder)
	local runIn = TutorialRules.piece("runIn")
	local spec = Tutorial.kicker
	local width = Tutorial.road + Tutorial.pavement * 2
	local model = Build.model("Kicker", folder)
	local centre = runIn.to + Vector3.new(0, spec.height / 2, -spec.length / 2)
	local ramp = Build.part({ Name = "Ramp", Size = Vector3.new(width, spec.height, spec.length), CFrame = CFrame.new(centre), Color = P.ConcreteFloor, Material = Enum.Material.Concrete, Parent = model }, "WedgePart")
	ramp:SetAttribute("Launch", true)
	local lip = runIn.to + Vector3.new(0, spec.height, -0.4)
	Build.tube(lip - Vector3.new(width / 2, 0, 0), lip + Vector3.new(width / 2, 0, 0), 0.45, { Name = "Coping", Color = P.Metal, Material = Enum.Material.Metal, CanCollide = false, CanQuery = false, CanTouch = false, Parent = model })
	return model
end

local function invisibleWall(folder, name, cframe, size)
	Build.part({ Name = name, Size = size, CFrame = cframe, Transparency = 1, CanQuery = false, CanTouch = false, Parent = folder })
end

function TutorialBuilder.build(parent: Instance)
	local rng = Random.new(SEED)
	local model = Build.model("Tutorial")
	local street = Build.model("Street", model)
	local skate = Build.model("Skate", model)
	local houses = Build.model("Houses", model)
	local walls = Build.model("Walls", model)
	local outer = Tutorial.road / 2 + Tutorial.pavement
	local pieces = TutorialRules.pieces()

	for _, piece in pieces do
		if piece.style == "street" then
			streetPiece(street, piece)
		else
			skatePiece(skate, piece)
		end
		-- grass under and beside everything
		slab(model, piece, "Ground", -outer - 220, outer + 220, -0.3, 6, P.Grass, Enum.Material.Grass)
		-- invisible walls along both sides
		for _, side in { -1, 1 } do
			local frame = frameOn(piece, piece.length / 2, side * (outer + 0.5))
			invisibleWall(walls, "Side", frame * CFrame.new(0, Tutorial.walls.height / 2, 0), Vector3.new(1, Tutorial.walls.height, piece.length + 2))
		end
	end
	-- a wall behind the start, and a brick wall across the end of the run-out
	local first, last = pieces[1], pieces[#pieces]
	invisibleWall(walls, "Back", CFrame.new(first.from + Vector3.new(0, Tutorial.walls.height / 2, -0.5)), Vector3.new(outer * 2, Tutorial.walls.height, 1))
	local endHeight = Tutorial.endWall.height
	Build.part({ Name = "EndWall", Size = Vector3.new(outer * 2 + 4, endHeight, 4), CFrame = CFrame.new(last.to + Vector3.new(0, endHeight / 2, -2)), Color = P.Brick, Material = Enum.Material.Brick, Parent = walls })
	invisibleWall(walls, "End", CFrame.new(last.to + Vector3.new(0, endHeight + Tutorial.walls.height / 2, -2)), Vector3.new(outer * 2, Tutorial.walls.height, 4))

	kicker(model)

	-- houses along the street (start, hill and run-in) and along the run-out
	local streetEnd = TutorialRules.piece("runIn").to.Z - Tutorial.origin.Z
	local runOut = TutorialRules.piece("runOut")
	for _, side in { -1, 1 } do
		houseRow(houses, rng, side, -12, streetEnd, 0)
		houseRow(houses, rng, side, runOut.from.Z - Tutorial.origin.Z + 6, runOut.to.Z - Tutorial.origin.Z - 6, 2.5) -- clear of the side walls
	end

	model.Parent = parent
	return model
end

return TutorialBuilder
