-- Builds ServerStorage.Assets.Bike, the template World/BikeBuilder clones for every bike.
-- Run in Studio (edit mode, e.g. the command bar or the Studio MCP's execute_luau): it loads the
-- uploaded BMX meshes (assets/models/bmx/README.md), scales them into chassis space (-Z forward,
-- chassis centre at the origin, wheels touching the ground Bike.Hover below it) and adds the rig
-- points as attachments. Save the place afterwards.
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")
local Bike = require(game:GetService("ReplicatedStorage").Shared.Config.Bike)

local MODEL_ASSET = 124554124752828 -- BMX_Bike.fbx (baked colours)
local PAINT_ASSET = 82969279611374 -- BMX_Bike_Paintable.fbx (frame, bars/forks, crank in white paint)

-- Blender model space (metres, Z up, the bike faces +Y). The import turns metres into studs x100
-- and maps Blender (x, y, z) to (-x, z, y); BLENDER() below undoes that.
local CENTRE_X = 0.309 -- the bike's middle
local HUB_FRONT = Vector3.new(0.304, 12.827, -0.519)
local HUB_REAR = Vector3.new(0.304, 6.675, -0.519)
local TYRE_RADIUS = 1.688
local SCALE = Bike.WheelRadius / TYRE_RADIUS -- studs per Blender metre
local AXLE_Y = Bike.WheelRadius - Bike.Hover
local MID_Y = (HUB_FRONT.Y + HUB_REAR.Y) / 2

-- Blender point -> chassis space
local function chassisPoint(b: Vector3)
	return Vector3.new((b.X - CENTRE_X) * SCALE, (b.Z - HUB_FRONT.Z) * SCALE + AXLE_Y, -(b.Y - MID_Y) * SCALE)
end
-- import space (studs x100, Blender (-x, z, y)) -> Blender metres
local function blenderPoint(p: Vector3)
	return Vector3.new(-p.X / 100, p.Z / 100, p.Y / 100)
end

local STEER_PIVOT = chassisPoint(Vector3.new(0.309, 12.063, 2.117)) -- head-tube centre
local STEER_AXIS = Vector3.new(0, 0.980, 0.198).Unit -- the head tube, leaning back 11.4 degrees
local POINTS = {
	FrontWheel = { Hub = chassisPoint(HUB_FRONT) },
	RearWheel = { Hub = chassisPoint(HUB_REAR) },
	Crank = { Axle = chassisPoint(Vector3.new(0.309, 8.676, -0.237)), RightPedal = chassisPoint(Vector3.new(1.293, 8.89, -1.341)), LeftPedal = chassisPoint(Vector3.new(-0.67, 8.453, 0.887)) },
	BarsForks = { LeftGrip = chassisPoint(Vector3.new(-2.202, 11.551, 4.608)), RightGrip = chassisPoint(Vector3.new(2.82, 11.551, 4.608)) },
	Frame = { SeatTop = chassisPoint(Vector3.new(0.325, 8.738, 2.621)), Strut = chassisPoint(Vector3.new(0.309, 8.25, 1.9)) },
}
local NAMES = { BMX_Frame = "Frame", BMX_Seat = "Seat", BMX_BarsForks = "BarsForks", BMX_FrontWheel = "FrontWheel", BMX_RearWheel = "RearWheel", BMX_RearCog = "RearCog", BMX_Crank = "Crank", BMX_PedalL = "PedalLeft", BMX_PedalR = "PedalRight" }
local PAINT_NAMES = { BMX_FramePaint = "Frame", BMX_BarsForksPaint = "BarsForks", BMX_CrankPaint = "Crank" }

-- A mesh moved from import space into chassis space (turned 180 degrees so it faces -Z).
local function place(part: MeshPart)
	local centre = chassisPoint(blenderPoint(part.Position))
	local pivot = chassisPoint(blenderPoint(part:GetPivot().Position))
	part.Size *= SCALE / 100
	part.CFrame = CFrame.new(centre) * CFrame.Angles(0, math.pi, 0)
	part.PivotOffset = CFrame.new(part.CFrame:PointToObjectSpace(pivot))
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = true, false, false, false, true
	part.CollisionFidelity = Enum.CollisionFidelity.Hull -- only collides when the wrecked bike tumbles (Logic/BikeWreck)
end

local function attach(part, name, cframe)
	local a = Instance.new("Attachment")
	a.Name = name
	a.CFrame = part.CFrame:ToObjectSpace(cframe)
	a.Parent = part
end

local old = ServerStorage.Assets:FindFirstChild("Bike")
if old then
	old:Destroy()
end
local template = Instance.new("Model")
template.Name = "Bike"
local meshes = InsertService:LoadAsset(MODEL_ASSET)
for _, part in meshes:GetDescendants() do
	if part:IsA("MeshPart") and NAMES[part.Name] then
		place(part)
		part.Name = NAMES[part.Name]
		part.Parent = template
	end
end
meshes:Destroy()
local paintMaps = Instance.new("Folder")
paintMaps.Name = "PaintMaps" -- white-paint SurfaceAppearances, tinted by the paint job (BikeBuilder)
paintMaps.Parent = template
local paints = InsertService:LoadAsset(PAINT_ASSET)
for _, part in paints:GetDescendants() do
	if part:IsA("MeshPart") and PAINT_NAMES[part.Name] then
		local look = part:FindFirstChildOfClass("SurfaceAppearance")
		look.Name = PAINT_NAMES[part.Name]
		look.Parent = paintMaps
	end
end
paints:Destroy()

for partName, points in POINTS do
	local part = template[partName]
	for name, at in points do
		attach(part, name, CFrame.new(at))
	end
end
-- Steering axis: the bars and the tailwhip turn round this attachment's Y axis.
local up = STEER_AXIS
local right = Vector3.xAxis
attach(template.BarsForks, "Steer", CFrame.fromMatrix(STEER_PIVOT, right, up, right:Cross(up)))
template:SetAttribute("WheelRadius", Bike.WheelRadius)
template.Parent = ServerStorage.Assets
return string.format("Bike template: %d parts, scale %.4f, axle y %.3f", #template:GetChildren() - 1, SCALE, AXLE_Y)
