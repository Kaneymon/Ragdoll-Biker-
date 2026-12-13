-- The picture on a Ramp or Bike upgrade row (UI/UpgradeRow): a ViewportFrame showing the matching
-- parts of the player's own bike, or a little model built from parts (Config/UpgradeThumbs). The
-- bike parts are copied the first time the bike is around and kept, so the pictures still show
-- while it isn't (ragdolled, between spawns).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Thumbs = require(Shared.Config.UpgradeThumbs)

local UpgradeThumb = {}

local FOV = 30
local FILL = 1.0 -- camera distance x the distance that just fits the model
local AMBIENT = Color3.fromRGB(190, 190, 190)
local LIGHT = Color3.fromRGB(255, 255, 255)
local LIGHT_DIRECTION = Vector3.new(-1, -2, -1)
local SHAPES = { Block = Enum.PartType.Block, Ball = Enum.PartType.Ball, Cylinder = Enum.PartType.Cylinder }

local partCache = {} -- bike part name -> a copy (unparented), once seen

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
end

-- A copy of the named part of this player's bike, placed in the bike's own space (chassis at the
-- origin, front = -Z), or nil if it hasn't been seen yet.
local function bikePart(name: string): BasePart?
	if partCache[name] then
		return partCache[name]
	end
	local bikes = workspace:FindFirstChild("Bikes")
	local bike = bikes and bikes:FindFirstChild("Bike_" .. Players.LocalPlayer.UserId)
	local part = bike and bike:FindFirstChild(name)
	local base = bike and bike.PrimaryPart
	if not (part and part:IsA("BasePart") and base) then
		return nil
	end
	local copy = part:Clone()
	copy.CFrame = base.CFrame:ToObjectSpace(part.CFrame)
	for _, child in copy:GetChildren() do
		if not (child:IsA("SurfaceAppearance") or child:IsA("SpecialMesh") or child:IsA("Decal") or child:IsA("Texture")) then
			child:Destroy() -- joints, attachments, sounds, effects
		end
	end
	still(copy)
	copy.Transparency = 0
	partCache[name] = copy
	return copy
end

local function shapePart(spec): BasePart
	local part: BasePart
	if spec.shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		part = Instance.new("Part")
		part.Shape = SHAPES[spec.shape] or Enum.PartType.Block
	end
	still(part)
	part.Size = spec.size
	part.CFrame = spec.at
	part.Color = spec.color
	part.Material = spec.material or Enum.Material.SmoothPlastic
	return part
end

-- The picture spec for an upgrade: kind = "bike" or "ramp", id = its upgrade id (Config/UpgradeThumbs).
function UpgradeThumb.spec(kind: string, id: string)
	return Thumbs[kind] and Thumbs[kind][id]
end

-- The upgrade row's colour (Config/UpgradeThumbs), or nil.
function UpgradeThumb.color(kind: string, id: string): Color3?
	local spec = UpgradeThumb.spec(kind, id)
	return spec and spec.color
end

-- A ViewportFrame showing the upgrade (unparented, unsized: UI/UpgradeRow places it), or nil when
-- there's nothing to show yet (a bike part before the bike has been seen: the row shows its icon).
function UpgradeThumb.new(kind: string, id: string): ViewportFrame?
	local spec = UpgradeThumb.spec(kind, id)
	if not spec then
		return nil
	end
	local model = Instance.new("Model")
	for _, name in spec.parts or {} do
		local part = bikePart(name)
		if part then
			part:Clone().Parent = model
		end
	end
	for _, shape in spec.shapes or {} do
		shapePart(shape).Parent = model
	end
	if #model:GetChildren() == 0 then
		model:Destroy()
		return nil
	end
	local frame = Instance.new("ViewportFrame")
	frame.Name = "Thumb"
	frame.BackgroundTransparency = 1
	frame.Ambient = AMBIENT
	frame.LightColor = LIGHT
	frame.LightDirection = LIGHT_DIRECTION
	model.Parent = frame
	local box, size = model:GetBoundingBox()
	local radius = size.Magnitude / 2
	local distance = radius / math.sin(math.rad(FOV / 2)) * FILL / (spec.zoom or 1)
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	local view = spec.view or Vector3.new(1, 0.4, 0.4).Unit
	camera.CFrame = CFrame.lookAt(box.Position + view * distance, box.Position)
	camera.Parent = frame
	frame.CurrentCamera = camera
	return frame
end

return UpgradeThumb
