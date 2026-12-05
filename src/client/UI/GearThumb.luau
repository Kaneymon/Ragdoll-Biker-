-- Shop thumbnail of a booster or exploder: its Config/GearModels shapes (the same ones
-- World/GearBuilder puts on the bike and the bomb belt) in a ViewportFrame. A silhouette (hidden
-- gear, Logic/GearGate) draws the model solid dark, so only its outline gives it away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GearModels = require(Shared.Config.GearModels)
local P = require(Shared.Config.Palette)

local GearThumb = {}

local SHAPES = { Block = Enum.PartType.Block, Ball = Enum.PartType.Ball, Cylinder = Enum.PartType.Cylinder }
local FOV = 30
local FILL = 1.05 -- camera distance x the distance that just fits the model
-- Where the camera looks from (model space). Boosters: -Z = the bike's front, so this is a
-- three-quarter view from behind-right, onto the fan or exhaust. Bombs: +Z faces away from the hips.
local VIEW = { boosters = Vector3.new(1, 0.55, 0.9).Unit, exploders = Vector3.new(0.7, 0.45, 1).Unit }
local AMBIENT = Color3.fromRGB(190, 190, 190)
local LIGHT = Color3.fromRGB(255, 255, 255)
local LIGHT_DIRECTION = Vector3.new(-1, -2, -1)

-- The shape list of a booster (body and its turning rotor) or an exploder's bomb.
local function shapesOf(kind, id)
	if kind == "boosters" then
		local model = GearModels.boosters[id]
		if not model then
			return nil
		end
		local list = table.clone(model.parts)
		if model.rotor then
			table.move(model.rotor.parts, 1, #model.rotor.parts, #list + 1, list)
		end
		return list
	end
	return GearModels.bombs[id]
end

-- A ViewportFrame showing the gear (unparented, unsized: Card places it).
-- kind = "boosters" or "exploders"; silhouette = true for hidden gear.
function GearThumb.new(kind, id, silhouette)
	local frame = Instance.new("ViewportFrame")
	frame.Name = "Thumb"
	frame.BackgroundTransparency = 1
	frame.Ambient = AMBIENT
	frame.LightColor = LIGHT
	frame.LightDirection = LIGHT_DIRECTION
	if silhouette then
		frame.ImageColor3 = P.KitEdge
	end

	local shapes = shapesOf(kind, id)
	if not shapes or #shapes == 0 then
		return frame
	end
	local model = Instance.new("Model")
	for _, spec in shapes do
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Shape = SHAPES[spec.shape] or Enum.PartType.Block
		part.Size = spec.size
		part.CFrame = spec.at
		part.Color = spec.color
		part.Material = spec.material or Enum.Material.SmoothPlastic
		part.Parent = model
	end
	model.Parent = frame

	local box, size = model:GetBoundingBox()
	local radius = size.Magnitude / 2
	local distance = radius / math.sin(math.rad(FOV / 2)) * FILL
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.CFrame = CFrame.lookAt(box.Position + (VIEW[kind] or VIEW.boosters) * distance, box.Position)
	camera.Parent = frame
	frame.CurrentCamera = camera
	return frame
end

return GearThumb
