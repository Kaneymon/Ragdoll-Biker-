-- Space Station dressing (Config/Maps space_station, dress = "Space"): a giant resource-harvesting
-- tube. Glass panels in a hexagonal metal frame run the whole way down the landing (Logic/SpaceTube),
-- with a ring of beams and cross-braces every bay and heavy pipe junctions every so often: a pipe
-- across the tube with a hub in the middle that the laser wheel turns round. The moving things
-- (asteroids, ships, the laser blades) are each player's own (Controllers/SpaceHazards); their
-- models are kept in ReplicatedStorage.SpaceKit, made here if the place doesn't have them yet.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SpaceTube = require(ReplicatedStorage.Shared.Logic.SpaceTube)
local Surfaces = require(ReplicatedStorage.Shared.Config.Surfaces)
local Build = require(script.Parent.Parent.Build)
local Dress = require(script.Parent.Parent.Dress)

local Space = {}

local SECTION = 1800 -- glass panels and long beams are built in lengths of this many studs
local GLASS = { Color = Color3.fromRGB(160, 220, 232), Transparency = 0.82, Material = Enum.Material.Glass }
local METAL = Color3.fromRGB(84, 92, 106)
local METAL_LIGHT = Color3.fromRGB(150, 156, 168)
local ACCENT = Color3.fromRGB(236, 168, 40)
local BEAM = 5 -- frame ring beam thickness
local BRACE = 2.4
local LONG = 7 -- the long beams at the corners
local PIPE = 10 -- junction pipe radius

local function quiet(part)
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	return part
end

-- A beam between two world points (square section), `up` keeps its faces square to the tube.
local function beam(a, b, thick, color, up, folder, name)
	return Build.part({
		Name = name or "Beam",
		Size = Vector3.new(thick, thick, (b - a).Magnitude + thick),
		CFrame = CFrame.lookAt((a + b) / 2, b, up),
		Color = color,
		Material = Enum.Material.DiamondPlate,
		Parent = folder,
	})
end

-- Every side of the hexagon but the floor, as pairs of corners.
local function sides(tube)
	local corners = SpaceTube.corners(tube)
	local list = {}
	for i = 1, #corners - 1 do -- the last side (corner 6 to 1) is the floor
		table.insert(list, { corners[i], corners[i + 1] })
	end
	return list
end

-- A frame ring round the tube at `frame` (with diagonal braces back to the previous ring).
local function ring(tube, frame, previous, folder, thick, color, flip)
	for k, side in sides(tube) do
		local a, b = frame * Vector3.new(side[1].X, side[1].Y, 0), frame * Vector3.new(side[2].X, side[2].Y, 0)
		beam(a, b, thick, color, frame.LookVector, folder, "Ring")
		if previous then -- a cross-brace across this side's panel
			local pa = previous * Vector3.new(side[1].X, side[1].Y, 0)
			local pb = previous * Vector3.new(side[2].X, side[2].Y, 0)
			if (k + (if flip then 1 else 0)) % 2 == 0 then
				beam(pa, b, BRACE, METAL_LIGHT, frame.LookVector:Cross(b - pa), folder, "Brace")
			else
				beam(pb, a, BRACE, METAL_LIGHT, frame.LookVector:Cross(a - pb), folder, "Brace")
			end
		end
	end
	Dress.yield()
end

-- Glass and the long corner beams from `from` to `to` studs down the tube.
local function skin(tube, g, folder, from, to)
	local a, b = SpaceTube.frame(g, from), SpaceTube.frame(g, to)
	local length = (b.Position - a.Position).Magnitude
	local mid = a:Lerp(b, 0.5)
	for _, side in sides(tube) do
		local p, q = side[1], side[2]
		local across = (mid:VectorToWorldSpace(Vector3.new(q.X - p.X, q.Y - p.Y, 0))).Unit
		local along = mid.LookVector
		local centre = mid * Vector3.new((p.X + q.X) / 2, (p.Y + q.Y) / 2, 0)
		local panel = Build.part({
			Name = "Glass",
			Size = Vector3.new((q - p).Magnitude, 0.6, length),
			CFrame = CFrame.fromMatrix(centre, across, along:Cross(across)),
			Color = GLASS.Color,
			Transparency = GLASS.Transparency,
			Material = GLASS.Material,
			Parent = folder,
		})
		quiet(panel)
	end
	for _, corner in SpaceTube.corners(tube) do
		local p0, p1 = a * Vector3.new(corner.X, corner.Y, 0), b * Vector3.new(corner.X, corner.Y, 0)
		local long = beam(p0, p1, LONG, METAL, mid.UpVector, folder, "Long")
		long.Size -= Vector3.new(0, 0, LONG) -- butt the sections end to end
	end
end

-- A heavy pipe junction: a thick accent ring, the pipe across the tube at its widest, a hub in
-- the middle (the laser wheel turns round it) and junction boxes where the pipe meets the walls.
local function junction(tube, g, folder, along)
	local hub = SpaceTube.hub(tube, g, along)
	local frame = SpaceTube.frame(g, along)
	local model = Build.model("Junction", folder)
	model:SetAttribute(Surfaces.Attribute, "metal")
	ring(tube, frame * CFrame.new(0, 0, -6), nil, model, 14, ACCENT)
	ring(tube, frame * CFrame.new(0, 0, 6), nil, model, 14, ACCENT)
	local width = tube.floor * 2
	Build.part({ Name = "Pipe", Shape = Enum.PartType.Cylinder, Size = Vector3.new(width, PIPE * 2, PIPE * 2), CFrame = hub, Color = METAL_LIGHT, Material = Enum.Material.Metal, Parent = model })
	local r = tube.laser.hub
	Build.part({ Name = "Hub", Shape = Enum.PartType.Cylinder, Size = Vector3.new(r * 1.6, r * 2, r * 2), CFrame = hub, Color = METAL, Material = Enum.Material.DiamondPlate, Parent = model })
	for _, side in { -1, 1 } do
		local glow = Build.part({ Name = "Emitter", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2, r * 1.3, r * 1.3), CFrame = hub * CFrame.new(side * r * 0.85, 0, 0), Color = Color3.fromRGB(255, 50, 50), Material = Enum.Material.Neon, Parent = model })
		quiet(glow)
		local box = Build.part({ Name = "JunctionBox", Size = Vector3.new(34, 40, 40), CFrame = hub * CFrame.new(side * (width / 2 - 8), 0, 0), Color = METAL, Material = Enum.Material.DiamondPlate, Parent = model })
		box.CanCollide = false
		for _, z in { -1, 1 } do -- feed pipes running off along the walls
			Build.part({ Name = "Feed", Shape = Enum.PartType.Cylinder, Size = Vector3.new(60, 8, 8), CFrame = hub * CFrame.new(side * (width / 2 - 8), 0, z * 48) * CFrame.Angles(0, math.pi / 2, 0), Color = METAL_LIGHT, Material = Enum.Material.Metal, Parent = model })
		end
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 90, 80), 60, 2
	light.Parent = model:FindFirstChild("Hub")
end

-- ReplicatedStorage.SpaceKit: asteroid rocks (the pack's boulders) and a cargo ship, for the client.
local function kit()
	if ReplicatedStorage:FindFirstChild("SpaceKit") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "SpaceKit"
	local rocks = Instance.new("Folder")
	rocks.Name = "Asteroids"
	rocks.Parent = folder
	for _, name in { "Boulder_Large", "Boulder_Tall", "Boulder_Cluster", "Boulder_Flat" } do
		local source = ServerStorage.Assets.LowPoly:FindFirstChild(name)
		if source then
			local rock = source:Clone()
			for _, part in rock:GetDescendants() do
				if part:IsA("BasePart") then
					part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
				end
			end
			rock.Parent = rocks
		end
	end
	-- a chunky yellow cargo hauler, nose to -Z
	local ship = Build.model("CargoShip")
	local yellow, dark = Color3.fromRGB(242, 196, 46), Color3.fromRGB(60, 64, 74)
	local hull = Build.part({ Name = "Hull", Size = Vector3.new(22, 12, 52), CFrame = CFrame.new(), Color = yellow, Parent = ship })
	Build.part({ Name = "Nose", Size = Vector3.new(22, 12, 14), CFrame = CFrame.new(0, 0, -33), Color = yellow, Parent = ship }, "WedgePart")
	Build.part({ Name = "Cockpit", Size = Vector3.new(12, 5, 10), CFrame = CFrame.new(0, 8, -20), Color = Color3.fromRGB(90, 200, 230), Material = Enum.Material.Glass, Transparency = 0.2, Parent = ship })
	for _, side in { -1, 1 } do
		Build.part({ Name = "Wing", Size = Vector3.new(18, 2, 20), CFrame = CFrame.new(side * 19, -2, 8), Color = dark, Parent = ship })
		Build.part({ Name = "Engine", Shape = Enum.PartType.Cylinder, Size = Vector3.new(16, 8, 8), CFrame = CFrame.new(side * 26, -2, 18) * CFrame.Angles(0, math.pi / 2, 0), Color = dark, Parent = ship })
		Build.part({ Name = "Flame", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 6.5, 6.5), CFrame = CFrame.new(side * 26, -2, 26.5) * CFrame.Angles(0, math.pi / 2, 0), Color = Color3.fromRGB(90, 220, 255), Material = Enum.Material.Neon, Parent = ship })
		Build.part({ Name = "Stripe", Size = Vector3.new(0.4, 3, 40), CFrame = CFrame.new(side * 11.1, 1, 0), Color = dark, Parent = ship })
	end
	for i, color in { Color3.fromRGB(220, 80, 50), Color3.fromRGB(60, 120, 200), Color3.fromRGB(220, 80, 50) } do
		Build.part({ Name = "Container", Size = Vector3.new(16, 8, 11), CFrame = CFrame.new(0, 10, -2 + (i - 2) * 13), Color = color, Material = Enum.Material.CorrodedMetal, Parent = ship })
	end
	for _, part in ship:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		end
	end
	ship.PrimaryPart = hull
	ship.Parent = folder
	folder.Parent = ReplicatedStorage
end

function Space.build(def, g, model)
	local tube = def.tube
	local folder = Build.model("Tube", model)
	folder:SetAttribute(Surfaces.Attribute, "metal")
	local total = g.landLength + def.parkLength
	-- glass and long beams
	local skinFolder = Build.model("Skin", folder)
	for from = 0, g.landLength - 1, SECTION do -- down the slope, then across the flat park
		skin(tube, g, skinFolder, from, math.min(from + SECTION, g.landLength))
		Dress.yield()
	end
	skin(tube, g, skinFolder, g.landLength, total)
	-- frame rings with braces between them
	local rings = Build.model("Frame", folder)
	local previous = nil
	local n = 0
	for along = 0, total, tube.bay do
		local frame = SpaceTube.frame(g, along)
		n += 1
		ring(tube, frame, previous, rings, BEAM, METAL, n % 2 == 0)
		previous = frame
	end
	local junctions = Build.model("Junctions", folder)
	for _, along in SpaceTube.junctions(tube, g) do
		junction(tube, g, junctions, along)
	end
	-- the tube's open top end, round the kicker: a last heavy ring
	ring(tube, SpaceTube.frame(g, 0), nil, folder, 16, ACCENT)
	kit()
end

return Space
