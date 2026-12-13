-- Builds ServerStorage.Assets.BikeStarter, the busted, rusty starter BMX. World/BikeBuilder takes a
-- part from it instead of ServerStorage.Assets.Bike while that part's repair isn't done
-- (Config/StarterHandling Parts). Same part names, scale, placement and rig points as
-- tools/bike_template.luau, so busted and clean parts mix on one bike; the grips and pedal feet
-- follow the bent bars and pedals. Run in Studio edit mode after bike_template.luau, then save.
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")
local Bike = require(game:GetService("ReplicatedStorage").Shared.Config.Bike)

local MODEL_ASSET = 105678045318737 -- BMX_Bike_Starter.fbx (busted, rusty, baked textures)

-- Blender model space, the same as tools/bike_template.luau (the starter bike was exported in place
-- of the clean one, so every pivot matches).
local CENTRE_X = 0.309
local HUB_FRONT = Vector3.new(0.304, 12.827, -0.519)
local HUB_REAR = Vector3.new(0.304, 6.675, -0.519)
local TYRE_RADIUS = 1.688
local SCALE = Bike.WheelRadius / TYRE_RADIUS
local AXLE_Y = Bike.WheelRadius - Bike.Hover
local MID_Y = (HUB_FRONT.Y + HUB_REAR.Y) / 2

local function chassisPoint(b: Vector3)
	return Vector3.new((b.X - CENTRE_X) * SCALE, (b.Z - HUB_FRONT.Z) * SCALE + AXLE_Y, -(b.Y - MID_Y) * SCALE)
end
local function blenderPoint(p: Vector3)
	return Vector3.new(-p.X / 100, p.Z / 100, p.Y / 100)
end

local STEER_PIVOT = chassisPoint(Vector3.new(0.309, 12.063, 2.117))
local STEER_AXIS = Vector3.new(0, 0.980, 0.198).Unit
local POINTS = {
	FrontWheel = { Hub = chassisPoint(HUB_FRONT) },
	RearWheel = { Hub = chassisPoint(HUB_REAR) },
	Crank = { Axle = chassisPoint(Vector3.new(0.309, 8.676, -0.237)), RightPedal = chassisPoint(Vector3.new(1.293, 8.89, -1.341)), LeftPedal = chassisPoint(Vector3.new(-0.67, 8.453, 0.887)) },
	-- the bent bars: grip centres measured on the busted mesh
	BarsForks = { LeftGrip = chassisPoint(Vector3.new(-1.962, 11.551, 5.338)), RightGrip = chassisPoint(Vector3.new(2.288, 11.041, 4.913)) },
	Frame = { SeatTop = chassisPoint(Vector3.new(0.325, 8.738, 2.621)), Strut = chassisPoint(Vector3.new(0.309, 8.25, 1.9)) },
	-- the bent pedals: where the feet go (BikeBuilder uses these over the crank's pedal points)
	PedalLeft = { Foot = chassisPoint(Vector3.new(-0.621, 8.481, 0.632)) },
	PedalRight = { Foot = chassisPoint(Vector3.new(1.238, 9.011, -1.65)) },
}
local NAMES = { BMX_Starter_Frame = "Frame", BMX_Starter_Seat = "Seat", BMX_Starter_BarsForks = "BarsForks", BMX_Starter_FrontWheel = "FrontWheel", BMX_Starter_RearWheel = "RearWheel", BMX_Starter_RearCog = "RearCog", BMX_Starter_Crank = "Crank", BMX_Starter_PedalL = "PedalLeft", BMX_Starter_PedalR = "PedalRight" }

local function place(part: MeshPart)
	local centre = chassisPoint(blenderPoint(part.Position))
	local pivot = chassisPoint(blenderPoint(part:GetPivot().Position))
	part.Size *= SCALE / 100
	part.CFrame = CFrame.new(centre) * CFrame.Angles(0, math.pi, 0)
	part.PivotOffset = CFrame.new(part.CFrame:PointToObjectSpace(pivot))
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = true, false, false, false, true
	part.CollisionFidelity = Enum.CollisionFidelity.Hull
end

local function attach(part, name, cframe)
	local a = Instance.new("Attachment")
	a.Name = name
	a.CFrame = part.CFrame:ToObjectSpace(cframe)
	a.Parent = part
end

local old = ServerStorage.Assets:FindFirstChild("BikeStarter")
if old then
	old:Destroy()
end
local template = Instance.new("Model")
template.Name = "BikeStarter"
local meshes = InsertService:LoadAsset(MODEL_ASSET)
for _, part in meshes:GetDescendants() do
	if part:IsA("MeshPart") and NAMES[part.Name] then
		place(part)
		part.Name = NAMES[part.Name]
		part.Parent = template
	end
end
meshes:Destroy()

for partName, points in POINTS do
	local part = template[partName]
	for name, at in points do
		attach(part, name, CFrame.new(at))
	end
end
local up = STEER_AXIS
local right = Vector3.xAxis
attach(template.BarsForks, "Steer", CFrame.fromMatrix(STEER_PIVOT, right, up, right:Cross(up)))
template:SetAttribute("WheelRadius", Bike.WheelRadius)
template.Parent = ServerStorage.Assets
return string.format("BikeStarter template: %d parts", #template:GetChildren())
