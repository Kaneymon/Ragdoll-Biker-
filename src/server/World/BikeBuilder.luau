-- Builds the BMX: the textured mesh bike (ServerStorage.Assets.Bike, made by tools/bike_template.luau)
-- in the equipped paint job, with the starter bike's unrepaired parts taken from the busted model
-- (ServerStorage.Assets.BikeStarter, tools/bike_starter_template.luau; Config/StarterHandling), or
-- the cartoon bike from simple shapes when that template is missing,
-- plus the equipped booster (World/GearBuilder) and trail (Config/Cosmetics).
-- Rig (all in chassis space, -Z = forward):
--   Chassis (invisible physics root)
--     Motor6D "Whip"  -> FrameRoot (frame, seat, rear wheel, gear)   tailwhip spins this
--       Motor6D "RearSpin" -> rear wheel                             wheel roll
--       Motor6D "Crank" -> CrankRoot (sprocket, crank arms, pedals; LeftPedal/RightPedal feet) pedalling
--     Motor6D "Bars"  -> BarsRoot (handlebars, forks; LeftGrip/RightGrip hands) barspin spins this
--       Motor6D "FrontSpin" -> front wheel (on FrameRoot for the simple-shapes bike)
-- The mesh bike's Whip and Bars turn round the head tube (its "Steer" attachment's Y axis, tilted
-- back like a real BMX), so the forks stay in the frame and the front wheel steers with them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage.Shared
local P = require(Shared.Config.Palette)
local Bike = require(Shared.Config.Bike)
local Starter = require(Shared.Config.StarterHandling)
local Poses = require(Shared.Config.Poses)
local Build = require(script.Parent.Build)
local GearBuilder = require(script.Parent.GearBuilder)
local TrailFxBuilder = require(script.Parent.TrailFxBuilder)

local BikeBuilder = {}

local WHEEL_RADIUS = 1.25
local AXLE_Y = WHEEL_RADIUS - Bike.Hover
local POINTS = {
	rear = Vector3.new(0, AXLE_Y, 1.95),
	front = Vector3.new(0, AXLE_Y, -1.95),
	crank = Vector3.new(0, -0.7, 0.5),
	seat = Vector3.new(0, 0.55, 0.95),
	headTop = Vector3.new(0, 0.75, -1.5),
	headBottom = Vector3.new(0, 0.05, -1.7),
	barsPivot = Vector3.new(0, 0.75, -1.5),
	boosterStrut = Vector3.new(0, 0.45, 1.3), -- where the booster's support bar meets the frame
}
local TRAIL_TRANSPARENCY = NumberSequence.new(0.15, 1)
local GRIP_OFFSET = Vector3.new(0, 0.7, 0.1) -- from the bars pivot to the bar (see barsParts)
local GRIP_SPREAD = 1.0 -- grip centre distance from the middle of the bar
local PEDAL_OFFSET = Vector3.new(0.65, 0.45, 0) -- right pedal from the crank axle (the left one is mirrored)
local SLIPPERY = PhysicalProperties.new(1, 0, 0, 100, 100)

local function visual(props, parent)
	props.Anchored = false
	props.Massless = true
	props.Parent = parent
	return Build.decor(props)
end

local function tube(a, b, radius, color, parent, material)
	local part = Build.tube(a, b, radius, { Color = color, Material = material or Enum.Material.SmoothPlastic, Anchored = false, Massless = true, Parent = parent })
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	return part
end

local function weldAll(root, parts)
	for _, part in parts do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
	end
end

-- Motor6D turning part1 round frame's axes (Transform = rotation in that frame).
local function motorAt(name, part0, part1, frame: CFrame)
	local joint = Instance.new("Motor6D")
	joint.Name = name
	joint.Part0 = part0
	joint.Part1 = part1
	joint.C0 = part0.CFrame:ToObjectSpace(frame)
	joint.C1 = part1.CFrame:ToObjectSpace(frame)
	joint.Parent = part0
	return joint
end

local function motor(name, part0, part1, pivot)
	return motorAt(name, part0, part1, CFrame.new(pivot))
end

local function pivotPart(name, at, parent)
	return visual({ Name = name, Size = Vector3.one * 0.2, CFrame = CFrame.new(at), Transparency = 1 }, parent)
end

local function wheel(name, at, model, paint)
	local hub = visual({ Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.35, WHEEL_RADIUS * 2, WHEEL_RADIUS * 2), CFrame = CFrame.new(at), Color = P.Rubber }, model)
	local parts = {
		visual({ Name = "Rim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, WHEEL_RADIUS * 1.5, WHEEL_RADIUS * 1.5), CFrame = CFrame.new(at), Color = paint.accent }, model),
		visual({ Name = "Hub", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 0.5, 0.5), CFrame = CFrame.new(at), Color = P.Metal }, model),
		visual({ Name = "Spoke", Size = Vector3.new(0.42, WHEEL_RADIUS * 1.45, 0.18), CFrame = CFrame.new(at), Color = P.White }, model),
		visual({ Name = "Spoke", Size = Vector3.new(0.42, 0.18, WHEEL_RADIUS * 1.45), CFrame = CFrame.new(at), Color = P.White }, model),
	}
	weldAll(hub, parts)
	return hub
end

local function frameParts(model, paint)
	local p = POINTS
	local parts = {}
	local function add(part)
		table.insert(parts, part)
	end
	local frame, accent, finish = paint.frame, paint.accent, paint.material
	add(tube(p.seat, p.headTop, 0.16, frame, model, finish)) -- top tube
	add(tube(p.crank, p.headBottom, 0.18, frame, model, finish)) -- down tube
	add(tube(p.crank, p.seat, 0.16, frame, model, finish)) -- seat tube
	add(tube(p.headBottom, p.headTop, 0.2, accent, model)) -- head tube
	for _, x in { -0.28, 0.28 } do
		local offset = Vector3.new(x, 0, 0)
		add(tube(p.crank + offset, p.rear + offset, 0.11, frame, model, finish)) -- chain stays
		add(tube(p.seat + offset * 0.5, p.rear + offset, 0.11, frame, model, finish)) -- seat stays
		add(tube(p.headBottom + offset * 0.4, p.front + offset, 0.13, accent, model)) -- fork
	end
	add(visual({ Name = "Seat", Size = Vector3.new(0.7, 0.3, 1.5), CFrame = CFrame.new(p.seat + Vector3.new(0, 0.3, 0.1)), Color = P.Ink }, model))
	return parts
end

-- Sprocket, crank arms and pedals: one assembly that spins round the crank axle.
local function crankParts(model, paint)
	local p = POINTS
	local parts = {
		visual({ Name = "Sprocket", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 1.1, 1.1), CFrame = CFrame.new(p.crank + Vector3.new(0.3, 0, 0)), Color = paint.accent }, model),
		visual({ Name = "Axle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 0.25, 0.25), CFrame = CFrame.new(p.crank), Color = P.Metal }, model),
	}
	for _, side in { -1, 1 } do
		local pedalAt = p.crank + PEDAL_OFFSET * Vector3.new(side, side, 1)
		table.insert(parts, tube(p.crank + Vector3.new(side * 0.42, 0, 0), pedalAt - Vector3.new(side * 0.2, 0, 0), 0.07, P.Metal, model)) -- crank arm
		table.insert(parts, visual({ Name = "Pedal", Size = Vector3.new(0.7, 0.2, 0.5), CFrame = CFrame.new(pedalAt), Color = P.Ink }, model))
	end
	return parts
end

local function barsParts(model)
	local p = POINTS
	local top = p.headTop + Vector3.new(0, 0.55, 0.1)
	local parts = {
		tube(p.headTop, top, 0.14, P.Metal, model), -- stem
		tube(top + Vector3.new(-1.1, 0.15, 0), top + Vector3.new(1.1, 0.15, 0), 0.12, P.Metal, model), -- bar
	}
	for _, side in { -1, 1 } do
		table.insert(parts, tube(top + Vector3.new(side * 0.8, 0.15, 0), top + Vector3.new(side * 1.25, 0.15, 0), 0.17, P.Ink, model)) -- grip
	end
	return parts
end

-- A ribbon (Trail) behind the rear wheel, as tall as the trail's width (flat ones lie on the ground, as wide
-- as the trail). Textured trails (Config/Cosmetics) keep the art's own colours. Tagged TrailFxRibbon:
-- Controllers/TrailFxDriver only turns it on while the bike is properly moving (flat ones: and on the ground).
local TEXTURED_TRANSPARENCY = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.6, 0.15),
	NumberSequenceKeypoint.new(1, 1),
})
local function addRibbon(def, frameRoot, rear)
	local ends = {}
	for i, y in { -0.5, 0.5 } do
		local attachment = Instance.new("Attachment")
		attachment.Name = "Trail" .. i
		local offset = if def.flat then Vector3.new(y * def.width, 0.1 - WHEEL_RADIUS, 0.4) else Vector3.new(0, y * def.width, 0.4)
		attachment.Position = frameRoot.CFrame:PointToObjectSpace(rear + offset)
		attachment.Parent = frameRoot
		ends[i] = attachment
	end
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = ends[1], ends[2]
	trail.Lifetime = def.lifetime
	trail.LightEmission = if def.light == true then 1 elseif type(def.light) == "number" then def.light else 0
	trail.FaceCamera = not def.flat
	if def.texture then
		trail.Texture = def.texture
		trail.TextureMode = Enum.TextureMode[def.mode or "Wrap"]
		trail.TextureLength = def.length or 8
		trail.Transparency = TEXTURED_TRANSPARENCY
		trail.Color = ColorSequence.new(def.tint or Color3.new(1, 1, 1))
		trail.MinLength = 0.05
		trail:SetAttribute("TrailId", def.id) -- Controllers/TrailAnimator cycles its frames
		trail:AddTag("AnimatedTrail")
	elseif def.rainbow then
		trail.Transparency = TRAIL_TRANSPARENCY
		local keys = {}
		for i = 0, 6 do
			table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 0.85, 1)))
		end
		trail.Color = ColorSequence.new(keys)
	else
		trail.Transparency = TRAIL_TRANSPARENCY
		trail.Color = ColorSequence.new(def.from, def.to)
	end
	trail:SetAttribute("Ground", def.flat == true)
	trail:AddTag("TrailFxRibbon")
	trail.Enabled = false
	trail.Parent = frameRoot
end

-- The equipped trail: its particles (Config/TrailFx, World/TrailFxBuilder) and/or its ribbon.
local function addTrail(def, frameRoot, rear, wheelRadius)
	if TrailFxBuilder.keepsRibbon(def.id) then
		addRibbon(def, frameRoot, rear)
	end
	TrailFxBuilder.build(def.id, frameRoot, rear, wheelRadius)
end

local function attachAt(name, holder, position)
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.Position = holder.CFrame:PointToObjectSpace(position)
	attachment.Parent = holder
	return attachment
end

-- The cartoon bike from simple shapes (no mesh template in ServerStorage).
local function buildShapes(model, chassis, gear)
	local frameRoot = pivotPart("FrameRoot", POINTS.headTop, model)
	local frame = frameParts(model, gear.paint)
	if gear.booster then
		local booster = Build.model("Booster", model)
		table.insert(frame, GearBuilder.booster(gear.booster.id, CFrame.new(), POINTS.boosterStrut, booster))
	end
	weldAll(frameRoot, frame)
	motor("Whip", chassis, frameRoot, POINTS.headTop)
	motor("FrontSpin", frameRoot, wheel("FrontWheel", POINTS.front, model, gear.paint), POINTS.front)
	motor("RearSpin", frameRoot, wheel("RearWheel", POINTS.rear, model, gear.paint), POINTS.rear)
	if gear.trail then
		addTrail(gear.trail, frameRoot, POINTS.rear, WHEEL_RADIUS)
	end
	local crankRoot = pivotPart("CrankRoot", POINTS.crank, model)
	weldAll(crankRoot, crankParts(model, gear.paint))
	for side, x in { Left = -1, Right = 1 } do -- where the rider's feet sit (they follow the cranks)
		attachAt(side .. "Pedal", crankRoot, POINTS.crank + PEDAL_OFFSET * Vector3.new(x, x, 1))
	end
	motor("Crank", frameRoot, crankRoot, POINTS.crank)

	local barsRoot = pivotPart("BarsRoot", POINTS.barsPivot, model)
	weldAll(barsRoot, barsParts(model))
	for side, x in { Left = -1, Right = 1 } do -- where the rider's hands hold the bars
		attachAt(side .. "Grip", barsRoot, POINTS.barsPivot + GRIP_OFFSET + Vector3.new(x * GRIP_SPREAD, 0, 0))
	end
	motor("Bars", chassis, barsRoot, POINTS.barsPivot)
	model:SetAttribute("WheelRadius", WHEEL_RADIUS)
end

-- Paint jobs on the mesh bike: a baked paint keeps the model's own colours; any other swaps the
-- frame, cranks and bars/forks to white-paint maps (template PaintMaps) tinted with the paint's
-- frame / accent colour. Neon can't glow through a SurfaceAppearance, so it paints plain neon.
local PAINTED = { Frame = "frame", Crank = "frame", BarsForks = "accent" }

local function paintMesh(part, paintMaps, paint)
	local slot = PAINTED[part.Name]
	if not slot or paint.baked then
		return
	end
	local look = part:FindFirstChildOfClass("SurfaceAppearance")
	if paint.material == Enum.Material.Neon then
		if look then
			look:Destroy()
		end
		part.Material, part.Color = paint.material, paint[slot]
		return
	end
	local white = paintMaps and paintMaps:FindFirstChild(part.Name)
	if white then
		if look then
			look:Destroy()
		end
		look = white:Clone()
		look.Parent = part
	end
	if look then
		look.Color = paint[slot]
	end
end

-- The textured BMX: template parts placed in chassis space, rigged on its attachments. Parts in
-- gear.busted come from the busted model (same names and pivots) and keep its rusty look.
local function buildMesh(model, chassis, template, gear, busted)
	local parts = {}
	for _, clean in template:GetChildren() do
		if clean:IsA("BasePart") then
			local wreck = busted and gear.busted and gear.busted[clean.Name] and busted:FindFirstChild(clean.Name)
			local part = (wreck or clean):Clone()
			part.Anchored, part.Massless = false, true
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			if not wreck then
				paintMesh(part, template:FindFirstChild("PaintMaps"), gear.paint)
			end
			part.Parent = model
			parts[part.Name] = part
		end
	end
	local steer = parts.BarsForks.Steer.WorldCFrame
	local rear = parts.RearWheel.Hub.WorldPosition

	local frameRoot = pivotPart("FrameRoot", steer.Position, model)
	local frame = { parts.Frame, parts.Seat }
	if gear.booster then
		local booster = Build.model("Booster", model)
		table.insert(frame, GearBuilder.booster(gear.booster.id, CFrame.new(), parts.Frame.Strut.WorldPosition, booster))
	end
	weldAll(frameRoot, frame)
	motorAt("Whip", chassis, frameRoot, steer)
	weldAll(parts.RearWheel, { parts.RearCog })
	motor("RearSpin", frameRoot, parts.RearWheel, rear)
	if gear.trail then
		addTrail(gear.trail, frameRoot, rear, template:GetAttribute("WheelRadius") or Bike.WheelRadius)
	end

	local axle = parts.Crank.Axle.WorldPosition
	local crankRoot = pivotPart("CrankRoot", axle, model)
	weldAll(crankRoot, { parts.Crank, parts.PedalLeft, parts.PedalRight })
	for _, side in { "Left", "Right" } do -- where the rider's feet sit (they follow the cranks)
		-- a bent busted pedal carries its own Foot point; a straight one sits on the crank's
		local foot = parts["Pedal" .. side]:FindFirstChild("Foot") or parts.Crank[side .. "Pedal"]
		attachAt(side .. "Pedal", crankRoot, foot.WorldPosition)
	end
	motor("Crank", frameRoot, crankRoot, axle)

	local barsRoot = pivotPart("BarsRoot", steer.Position, model)
	weldAll(barsRoot, { parts.BarsForks })
	for _, side in { "Left", "Right" } do -- where the rider's hands hold the bars
		attachAt(side .. "Grip", barsRoot, parts.BarsForks[side .. "Grip"].WorldPosition)
	end
	motor("FrontSpin", barsRoot, parts.FrontWheel, parts.FrontWheel.Hub.WorldPosition)
	motorAt("Bars", chassis, barsRoot, steer)
	model:SetAttribute("FrontOnBars", true)
	model:SetAttribute("WheelRadius", template:GetAttribute("WheelRadius") or Bike.WheelRadius)
end

-- gear = { paint = paint def, trail = trail def?, booster = booster def?, busted = { [part] = true }? }
-- (exploder bombs ride on the rider's belt, see GearService; busted = starter bike parts not repaired
-- yet, Logic/StarterHandling.busted)
function BikeBuilder.build(gear)
	local model = Instance.new("Model")
	model.Name = "Bike"

	local chassis = Build.part({ Name = "Chassis", Size = Vector3.new(1.6, 1.4, 5.4), CFrame = CFrame.new(), Transparency = 1, Anchored = false, CustomPhysicalProperties = SLIPPERY, Parent = model })
	chassis.RootPriority = 10
	model.PrimaryPart = chassis

	local assets = ServerStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild("Bike")
	if template then
		buildMesh(model, chassis, template, gear, assets:FindFirstChild(Starter.BustedTemplate))
	else
		buildShapes(model, chassis, gear)
	end

	for side, x in { Left = 1, Right = -1 } do -- where a foot goes down when stopped (Poses.FootDown)
		local down = Instance.new("Attachment")
		down.Name = side .. "FootDown"
		down.Position = Poses.FootDown * Vector3.new(x, 1, 1)
		down.Parent = chassis
	end

	local align = Instance.new("Attachment")
	align.Name = "AlignAttachment"
	align.Parent = chassis
	local orientation = Instance.new("AlignOrientation")
	orientation.Name = "Upright"
	orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orientation.Attachment0 = align
	orientation.Responsiveness = 60
	orientation.MaxTorque = math.huge
	orientation.Enabled = false
	orientation.Parent = chassis

	return model
end

return BikeBuilder
