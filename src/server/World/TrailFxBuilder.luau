-- Builds a trail's particle layers and light (Config/TrailFx) on the bike's FrameRoot: one Attachment
-- per layer, behind the rear axle ("hub") or at the tyre's ground contact ("ground"), tilted up by
-- the layer's pitch so the emitter fires backwards and up. Controllers/TrailFxDriver runs them on
-- each client:
--   spray layers are tagged TrailFxEmitter with their base rate in attributes; the driver turns the
--     rate up and down with speed;
--   path layers (layer.path = spacing) are tagged TrailFxPath and never emit by themselves (Rate 0,
--     disabled): the driver drops their particles one every Spacing studs along the path the bike
--     moved, so they stay where they were dropped and draw the bike's route.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TrailFx = require(ReplicatedStorage.Shared.Config.TrailFx)

local TrailFxBuilder = {}

local function numbers(value): NumberSequence
	if type(value) == "number" then
		return NumberSequence.new(value)
	end
	local keys = {}
	for _, key in value do
		table.insert(keys, NumberSequenceKeypoint.new(key[1], key[2]))
	end
	return NumberSequence.new(keys)
end

local function colors(value): ColorSequence
	if typeof(value) == "Color3" then
		return ColorSequence.new(value)
	end
	local keys = {}
	for _, key in value do
		table.insert(keys, ColorSequenceKeypoint.new(key[1], key[2]))
	end
	return ColorSequence.new(keys)
end

local function range(value, default): NumberRange
	value = value or default
	return NumberRange.new(value[1], value[2])
end

-- { min, max } sizes: a random size between them that stays put (envelope around the middle value)
local function sizes(value): NumberSequence
	if type(value) == "table" and #value == 2 and type(value[1]) == "number" then
		local mid, half = (value[1] + value[2]) / 2, (value[2] - value[1]) / 2
		return NumberSequence.new({ NumberSequenceKeypoint.new(0, mid, half), NumberSequenceKeypoint.new(1, mid, half) })
	end
	return numbers(value)
end

local function emitter(layer, index): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Layer" .. index
	e.Texture = TrailFx.IMAGES[layer.texture] or ""
	if layer.flip then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode[layer.flip.mode]
		e.FlipbookFramerate = NumberRange.new(layer.flip.fps or 20)
		e.FlipbookStartRandom = layer.flip.mode ~= "OneShot"
	end
	e.EmissionDirection = Enum.NormalId.Back
	e.Rate = layer.rate or 0
	e.Lifetime = range(layer.life, { 0.5, 0.8 })
	e.Speed = range(layer.speed, if layer.path then { 0, 0 } else { 5, 8 })
	local spread = layer.spread or { 15, 15 }
	e.SpreadAngle = Vector2.new(spread[1], spread[2])
	e.Size = sizes(layer.size or 1)
	e.Transparency = numbers(layer.transparency or { { 0, 0 }, { 0.8, 0.2 }, { 1, 1 } })
	e.Squash = numbers(layer.squash or 0)
	e.Color = colors(layer.color or Color3.new(1, 1, 1))
	e.Acceleration = layer.accel or Vector3.zero
	e.Drag = layer.drag or 0
	e.VelocityInheritance = layer.inherit or 0
	e.Rotation = range(layer.rot, { 0, 0 })
	e.RotSpeed = range(layer.spin, { 0, 0 })
	e.LightEmission = layer.light or 0
	e.LightInfluence = layer.shade or (if (layer.light or 0) > 0 then 0 else 1)
	e.Brightness = layer.bright or 1
	e.ZOffset = layer.z or 0
	e.LockedToPart = layer.locked == true
	e.Orientation = if layer.along then Enum.ParticleOrientation.VelocityParallel else Enum.ParticleOrientation.FacingCamera
	e:SetAttribute("Ground", layer.ground == true)
	if layer.path then
		e.Rate = 0
		e.Enabled = false
		e:SetAttribute("Spacing", layer.path)
		e:AddTag("TrailFxPath")
	else
		e:SetAttribute("BaseRate", layer.rate)
		e:AddTag("TrailFxEmitter")
	end
	return e
end

local function point(at, rear, wheelRadius)
	if at == "ground" then
		return rear + Vector3.new(0, 0.15 - wheelRadius, 0.5)
	end
	return rear + Vector3.new(0, 0, wheelRadius * 0.7) -- "hub": just behind the tyre, axle height
end

-- Does this trail have particles? (Otherwise BikeBuilder draws its plain ribbon.)
function TrailFxBuilder.has(id): boolean
	return TrailFx.trails[id] ~= nil
end

-- Keeps the Config/Cosmetics ribbon as well as the particles?
function TrailFxBuilder.keepsRibbon(id): boolean
	local fx = TrailFx.trails[id]
	return fx == nil or fx.ribbon == true
end

-- frameRoot: the part the trail rides on; rear: rear axle (world, at build time); wheelRadius in studs.
function TrailFxBuilder.build(id, frameRoot: BasePart, rear: Vector3, wheelRadius: number)
	local fx = TrailFx.trails[id]
	if not fx then
		return
	end
	local space = frameRoot.CFrame
	for i, layer in fx.layers do
		local attachment = Instance.new("Attachment")
		attachment.Name = "TrailFx" .. i
		local at = point(layer.at, rear, wheelRadius) + (layer.offset or Vector3.zero)
		-- turning about X by -pitch swings the attachment's back (+Z) up toward +Y
		attachment.CFrame = space:ToObjectSpace(CFrame.new(at)) * CFrame.Angles(math.rad(-(layer.pitch or 0)), 0, 0)
		attachment:SetAttribute("Ground", layer.ground == true or layer.at == "ground")
		attachment.Parent = frameRoot
		emitter(layer, i).Parent = attachment
	end
	if fx.light then
		local attachment = Instance.new("Attachment")
		attachment.Name = "TrailFxLight"
		attachment.Position = space:PointToObjectSpace(point(fx.light.at, rear, wheelRadius))
		attachment.Parent = frameRoot
		local light = Instance.new("PointLight")
		light.Color = fx.light.color
		light.Brightness = fx.light.brightness
		light.Range = fx.light.range
		light.Shadows = false
		light:SetAttribute("BaseBrightness", fx.light.brightness)
		light:SetAttribute("Flicker", fx.light.flicker or 0)
		light:AddTag("TrailFxLight")
		light.Parent = attachment
	end
end

return TrailFxBuilder
