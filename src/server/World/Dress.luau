-- Helpers for dressing a map with the low-poly pack (ServerStorage.Assets.LowPoly, one Model per
-- asset: pivot at the middle of its base, front facing +Z, Size attribute = its size in studs;
-- assets/models/lowpoly_pack/README.md). Used by the map dressers in World/Maps.
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapGeometry = require(ReplicatedStorage.Shared.Logic.MapGeometry)

local Dress = {}

local YIELD_EVERY = 400 -- placements between yields, so building a big map doesn't freeze
local placed = 0

local function pack()
	return ServerStorage.Assets.LowPoly
end

function Dress.yield()
	placed += 1
	if placed % YIELD_EVERY == 0 then
		task.wait()
	end
end

-- Size (studs) of a pack asset as stored, before any scaling.
function Dress.size(name: string): Vector3
	return pack()[name]:GetAttribute("Size")
end

-- A copy of a pack asset, scaled. collide = false makes it pure decoration.
function Dress.clone(name: string, scale: number?, collide: boolean?)
	local model = pack()[name]:Clone()
	if scale and scale ~= 1 then
		model:ScaleTo(scale)
	end
	if collide == false then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.CanCollide, part.CanQuery = false, false
			end
		end
	end
	return model
end

-- Places a pack asset with its base at `cframe` and parents it.
function Dress.put(name: string, cframe: CFrame, parent: Instance, scale: number?, collide: boolean?)
	local model = Dress.clone(name, scale, collide)
	model:PivotTo(cframe)
	model.Parent = parent
	Dress.yield()
	return model
end

-- A point on the landing slope (or the flat park after it): `along` studs down from the landing's
-- start, `x` studs across from the centre line.
function Dress.ground(g, along: number, x: number): Vector3
	if along <= g.landLength then
		return MapGeometry.landPoint(g, along) + Vector3.new(x, 0, 0)
	end
	return g.landEnd + Vector3.new(x, 0, along - g.landLength)
end

function Dress.normal(g, along: number): Vector3
	return if along <= g.landLength then MapGeometry.landNormalAt(g, along) else Vector3.yAxis
end

-- Standing straight up at a ground point, turned `yaw` radians (0 = front facing +Z, downhill).
-- sink = studs pushed into the ground (a slope is lower on its downhill side).
function Dress.upright(g, along: number, x: number, yaw: number?, sink: number?): CFrame
	return CFrame.new(Dress.ground(g, along, x) - Vector3.new(0, sink or 0, 0)) * CFrame.Angles(0, yaw or 0, 0)
end

-- Lying on the slope (tilted with it), turned `yaw` radians about the slope's normal.
function Dress.flat(g, along: number, x: number, yaw: number?, lift: number?): CFrame
	local normal = Dress.normal(g, along)
	local frame = CFrame.fromMatrix(Dress.ground(g, along, x), Vector3.xAxis, normal)
	return frame * CFrame.new(0, lift or 0, 0) * CFrame.Angles(0, yaw or 0, 0)
end

-- How far the slope drops over `depth` studs (to sink upright things so their uphill side is buried
-- rather than their downhill side floating).
function Dress.drop(g, depth: number): number
	return -g.landDown.Y / g.landDown.Z * depth / 2 + 0.2
end

-- Yaw that turns an asset's front (+Z) to face direction (x, z).
function Dress.face(x: number, z: number): number
	return math.atan2(x, z)
end

function Dress.pick(rng: Random, list)
	return list[rng:NextInteger(1, #list)]
end

return Dress
