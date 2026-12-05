-- The lobby fountain (Config/Event fountain) in the middle of the deck: a 12-sided stone basin,
-- a rock plinth and a statue of a biker doing a superman on a BMX, with a see-through water
-- surface, water jets (particles) and the four-sided countdown sign hovering above it.
-- The basin, plinth and statue come from ServerStorage.Assets.Lobby.Fountain once the Blender
-- model (tools/fountain_blender.py, assets/models/fountain) is uploaded; until then they are
-- built from parts here. Water, jets and the sign are always built here.
-- The sign's countdown labels carry the EventSign tag; UI/EventBoard fills them in on each client
-- (localised, from the event clock), so the server never touches them again.
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Lobby = require(Shared.Config.Lobby)
local Event = require(Shared.Config.Event)
local Theme = require(Shared.Config.Theme)
local P = require(Shared.Config.Palette)
local Surfaces = require(Shared.Config.Surfaces)
local Localize = require(Shared.Services.Localize)
local Build = require(script.Parent.Build)
local ZFight = require(script.Parent.ZFight)

local FountainBuilder = {}

FountainBuilder.NAME = "Fountain"
local SIGN_TAG = Event.signTag -- countdown TextLabels on the sign (UI/EventBoard)
local CANVAS_WIDTH = 400 -- SurfaceGui pixels across a sign face
local SIDEWAYS = CFrame.Angles(0, 0, math.rad(90)) -- cylinders run along X; this stands them up
local RIM_LIFT = 0.03 -- every other rim block sits this much higher, so overlapping tops never flicker

local F = Event.fountain

-- Basin, plinth and statue from parts ------------------------------------------------------------
local function innerApothem()
	return F.radius - F.rimWidth
end

local function buildBasin(model, base)
	local n = F.sides
	local mid = F.radius - F.rimWidth / 2
	local length = 2 * F.radius * math.tan(math.pi / n) -- the outer edge of each side
	for i = 0, n - 1 do
		local a = (i + 0.5) / n * 2 * math.pi
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local height = F.rimHeight + (i % 2) * RIM_LIFT
		Build.part({
			Name = "Rim", Size = Vector3.new(length, height, F.rimWidth),
			CFrame = CFrame.lookAt(base.Position + out * mid + Vector3.yAxis * (height / 2), base.Position + out * (mid + 1) + Vector3.yAxis * (height / 2)),
			Color = F.stone, Material = Enum.Material.Sandstone, Parent = model,
		})
	end
	Build.part({
		Name = "BasinFloor", Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(F.floorHeight, (innerApothem() + 0.3) * 2, (innerApothem() + 0.3) * 2),
		CFrame = base * CFrame.new(0, F.floorHeight / 2, 0) * SIDEWAYS,
		Color = F.stone, Material = Enum.Material.Slate, Parent = model,
	})
end

local function buildPlinth(model, base)
	local p = F.plinth
	local tiers = 3
	for i = 0, tiers - 1 do
		local r = p.radius + (p.topRadius - p.radius) * i / (tiers - 1)
		local from = F.floorHeight + (p.height - F.floorHeight) * i / tiers
		local h = (p.height - F.floorHeight) / tiers
		Build.part({ Name = "Plinth", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, r * 2, r * 2), CFrame = base * CFrame.new(0, from + h / 2, 0) * SIDEWAYS, Color = F.rock, Material = Enum.Material.Rock, Parent = model })
	end
	local rng = Random.new(5)
	for i = 0, 6 do -- boulders round its foot
		local a = i / 7 * 2 * math.pi + rng:NextNumber(-0.2, 0.2)
		local size = rng:NextNumber(1.6, 2.6)
		local at = Vector3.new(math.cos(a), 0, math.sin(a)) * (p.radius + size * 0.25) + Vector3.yAxis * (F.floorHeight + size * 0.3)
		Build.part({ Name = "Boulder", Shape = Enum.PartType.Ball, Size = Vector3.one * size, CFrame = base * CFrame.new(at), Color = F.rock, Material = Enum.Material.Rock, Parent = model })
	end
end

-- A block from a to b (thickness across), for the statue's tubes and limbs.
local function rod(model, frame, a, b, width, depth)
	local length = (b - a).Magnitude
	return Build.part({
		Name = "Statue", Size = Vector3.new(width, depth or width, length),
		CFrame = frame * CFrame.lookAt((a + b) / 2, b),
		Color = F.bronze, Material = Enum.Material.Metal, Reflectance = 0.08, Parent = model,
	})
end

-- The superman on a BMX, in statue space: on the plinth top, front wheel towards +Z.
-- The bike is about 2x the game's BMX; the rider is a blocky R15 shape lying flat over the bike,
-- hands on the grips and legs straight out behind (Config/Poses Superman).
local function buildStatue(model, frame)
	local r = 2.2 -- wheel radius
	local v = function(x, y, z)
		return Vector3.new(x, y, z)
	end
	for _, z in { -4.2, 4.2 } do
		Build.part({ Name = "Statue", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, r * 2, r * 2), CFrame = frame * CFrame.new(0, r, z), Color = F.bronze, Material = Enum.Material.Metal, Reflectance = 0.08, Parent = model })
	end
	local rear, front, crank = v(0, r, -4.2), v(0, r, 4.2), v(0, r + 0.3, -0.2)
	local seatTop, head, barTop = v(0, r + 1.8, -2.2), v(0, r + 2.4, 3.2), v(0, r + 3.8, 3.0)
	rod(model, frame, seatTop, head, 0.6) -- top tube
	rod(model, frame, crank, head, 0.7) -- down tube
	rod(model, frame, rear, seatTop, 0.45) -- seat stays
	rod(model, frame, rear, crank, 0.45) -- chain stays
	rod(model, frame, front, head, 0.5) -- forks
	rod(model, frame, head, barTop, 0.5) -- stem
	rod(model, frame, v(-2.3, r + 3.8, 3.0), v(2.3, r + 3.8, 3.0), 0.45) -- handlebar
	rod(model, frame, v(0, r + 2.2, -3.2), v(0, r + 2.2, -1.6), 1.2, 0.45) -- seat
	-- the rider, flat out over the bike
	local hip, shoulder = v(0, r + 5.2, -3.0), v(0, r + 6.0, 1.4)
	rod(model, frame, hip, shoulder, 3.6, 1.8) -- torso
	local along = (shoulder - hip).Unit
	local headAt = shoulder + along * 1.3 + Vector3.yAxis * 0.2
	rod(model, frame, headAt - along * 1, headAt + along * 1, 2, 2) -- head
	for _, side in { -1, 1 } do
		rod(model, frame, v(side * 1.9, r + 6.0, 1.2), v(side * 2.1, r + 3.9, 3.0), 1, 1) -- arms to the grips
		local footAt = v(side * 1.1, r + 5.6, -8.0)
		rod(model, frame, v(side * 0.9, r + 5.2, -3.0), footAt, 1.1, 1.1) -- legs straight back
		rod(model, frame, footAt - v(0, 0.4, 0), footAt + v(0, 0.9, 0), 1.1, 0.9) -- feet
	end
end

-- Basin, plinth and statue: from the uploaded mesh (its pivot at the middle of the basin's base),
-- or from parts.
local function buildSolid(model, base)
	local mesh = ServerStorage:FindFirstChild("Assets")
	mesh = mesh and mesh:FindFirstChild("Lobby")
	mesh = mesh and mesh:FindFirstChild(FountainBuilder.NAME)
	if mesh then
		local copy = mesh:Clone()
		copy.Name = "Mesh"
		copy:PivotTo(base * CFrame.Angles(0, math.rad(F.statueYaw), 0))
		copy:SetAttribute(Surfaces.Attribute, "hard")
		local statue = copy:FindFirstChild("Statue")
		if statue then
			statue:SetAttribute(Surfaces.Attribute, "metal")
		end
		copy.Parent = model
		return
	end
	local stone = Build.model("Basin", model)
	stone:SetAttribute(Surfaces.Attribute, "hard")
	buildBasin(stone, base)
	buildPlinth(stone, base)
	local statue = Build.model("Statue", model)
	statue:SetAttribute(Surfaces.Attribute, "metal")
	buildStatue(statue, base * CFrame.new(0, F.plinth.height, 0) * CFrame.Angles(0, math.rad(F.statueYaw), 0))
end

-- Water --------------------------------------------------------------------------------------------
local function buildWater(model, base)
	local w = F.water
	local radius = innerApothem() + 0.15 -- tucked a hair into the rim
	local water = Build.decor({
		Name = "Water", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, radius * 2, radius * 2),
		CFrame = base * CFrame.new(0, w.height - 0.1, 0) * SIDEWAYS,
		Color = w.color, Material = Enum.Material.Glass, Transparency = w.transparency, CastShadow = false, Parent = model,
	})
	-- jets: invisible holder with one attachment per nozzle, each pointing up and in
	local holder = Build.decor({ Name = "Jets", Size = Vector3.one, CFrame = base, Transparency = 1, Parent = model })
	local jets = F.jets
	local tilt = math.rad(jets.tilt)
	local function emitter(attachment, settings)
		local e = Instance.new("ParticleEmitter")
		e.EmissionDirection = Enum.NormalId.Top
		for key, value in settings do
			e[key] = value
		end
		e.Parent = attachment
	end
	for i = 0, jets.count - 1 do
		local a = i / jets.count * 2 * math.pi
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local up = (Vector3.yAxis * math.cos(tilt) - out * math.sin(tilt)).Unit
		local right = up:Cross(out).Unit
		local nozzle = Instance.new("Attachment")
		nozzle.Name = "Jet" .. i
		nozzle.CFrame = CFrame.fromMatrix(out * jets.radius + Vector3.yAxis * w.height, right, up)
		nozzle.Parent = holder
		emitter(nozzle, jets.emitter)
	end
	for i = 0, 3 do -- bubbling ring at the plinth's foot
		local a = (i + 0.5) / 4 * 2 * math.pi
		local spot = Instance.new("Attachment")
		spot.Name = "Splash" .. i
		spot.Position = Vector3.new(math.cos(a), 0, math.sin(a)) * (F.plinth.radius + 1.2) + Vector3.yAxis * w.height
		spot.Parent = holder
		emitter(spot, jets.splash)
	end
	return water
end

-- Countdown sign -----------------------------------------------------------------------------------
local function label(parent, text, size, position, color, tagged)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Theme.Font.Title
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = color
	l.Size, l.Position = size, position
	local stroke = Instance.new("UIStroke")
	stroke.Color = P.Ink
	stroke.Thickness = 3
	stroke.Parent = l
	if tagged then
		l.Name = "Countdown"
		CollectionService:AddTag(l, SIGN_TAG)
	end
	l.Parent = parent
	return l
end

local function buildSign(model, base)
	local s = F.sign
	local folder = Build.model("Sign", model)
	folder:SetAttribute(Surfaces.Attribute, "metal")
	local centre = base.Position + Vector3.yAxis * s.height
	local half = s.width / 2 - s.depth / 2
	for i = 0, 3 do
		local a = i * math.pi / 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		-- front and back boards are full width; the side boards fit between them (no overlap)
		local length = if i % 2 == 0 then s.width - s.depth * 2 else s.width
		local at = centre + out * half
		local board = Build.part({ Name = "SignBoard", Size = Vector3.new(length, s.tall, s.depth), CFrame = CFrame.lookAt(at, at + out), Color = s.color, Material = Enum.Material.Metal, Parent = folder })
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(CANVAS_WIDTH, CANVAS_WIDTH * s.tall / length)
		gui.LightInfluence = 0
		gui.MaxDistance = 600
		gui.Parent = board
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.fromScale(1, 1)
		frame.Parent = gui
		local edge = Instance.new("UIStroke")
		edge.Color = s.trim
		edge.Thickness = 6
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Parent = frame
		label(gui, Localize.get("EVENT_SIGN_TITLE"), UDim2.fromScale(0.92, 0.36), UDim2.fromScale(0.04, 0.08), P.White)
		label(gui, Localize.get("EVENT_SIGN_IN", "--:--:--"), UDim2.fromScale(0.92, 0.46), UDim2.fromScale(0.04, 0.46), s.text, true)
	end
end

-- Builds the fountain into the lobby model (if it isn't there yet) and returns it.
function FountainBuilder.ensure(lobby)
	local existing = lobby:FindFirstChild(FountainBuilder.NAME)
	if existing then
		return existing
	end
	local model = Build.model(FountainBuilder.NAME)
	local base = CFrame.new(Lobby.centre)
	buildSolid(model, base)
	buildWater(model, base)
	buildSign(model, base)
	ZFight.fix(model)
	model.Parent = lobby
	return model
end

return FountainBuilder
