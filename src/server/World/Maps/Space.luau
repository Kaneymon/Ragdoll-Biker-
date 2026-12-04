-- Space Station dressing (Config/Maps space_station, dress = "Space"): a giant resource-harvesting
-- tube built from the Blender kit in ServerStorage.Assets.SpaceTube (assets/models/space_tube):
-- an octagonal glass tube in a truss frame (one `SpaceTube_Bay` every `tube.bay` studs, following
-- Logic/SpaceTube's frame down the landing and on across the flat park), heavy pipe junctions with
-- a hub the laser wheel turns round, and a station round the outside: catwalks with robotic arms,
-- tower cranes, station towers, a feed pipe and asteroids drifting past. The moving things
-- (asteroids, ships, the laser blades) are each player's own (Controllers/SpaceHazards); their
-- models are kept in ReplicatedStorage.SpaceKit, made here from the kit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SpaceTube = require(ReplicatedStorage.Shared.Logic.SpaceTube)
local Surfaces = require(ReplicatedStorage.Shared.Config.Surfaces)
local Build = require(script.Parent.Parent.Build)
local Dress = require(script.Parent.Parent.Dress)

local Space = {}

local KIT_VERSION = 2 -- bump when SpaceKit's contents change, so an old copy in the place is rebuilt
local ROCKS = { "Asteroid_A", "Asteroid_B", "Asteroid_C", "Asteroid_D", "Asteroid_E", "Asteroid_F" }
local STATION_EVERY = 2 -- a station cluster at every other junction
local OUTSIDE_ROCKS = 6 -- static asteroids drifting outside the glass, per junction
local CATWALK_Y = 260 -- catwalk deck height off the tube's floor

-- A copy of a kit model (pivot = its origin in Blender), pure decoration.
local function clone(name: string, scale: number?)
	local model = ServerStorage.Assets.SpaceTube[name]:Clone()
	if scale and scale ~= 1 then
		model:ScaleTo(scale)
	end
	return model
end

local function place(name, cframe, parent, scale)
	local model = clone(name, scale)
	model:PivotTo(cframe)
	model.Parent = parent
	Dress.yield()
	return model
end

-- The robotic arm in a working pose: the parts above each joint turn round it. Joints (rest pose,
-- studs from the base): turret yaw at 30 up, shoulder 74 up, elbow 184 up, wrist 100 out (-Z).
local ARM_JOINTS = {
	{ CFrame.new(0, 30, 0), "Y" },
	{ CFrame.new(0, 74, 0), "X" },
	{ CFrame.new(0, 184, 0), "X" },
	{ CFrame.new(0, 184, -100), "X" },
}
local ARM_ORDER = { Turret = 1, UpperArm = 2, Forearm = 3, Gripper = 4 }

local function posedArm(rng)
	local model = clone("RoboticArm")
	local angles = { rng:NextNumber(-0.6, 0.6), rng:NextNumber(-0.2, 0.55), rng:NextNumber(-0.7, 0.1), rng:NextNumber(-0.3, 0.4) }
	local frames = {}
	local previous = CFrame.new()
	for i, joint in ARM_JOINTS do
		local turn = if joint[2] == "Y" then CFrame.Angles(0, angles[i], 0) else CFrame.Angles(angles[i], 0, 0)
		frames[i] = previous * joint[1] * turn * joint[1]:Inverse() -- rest pose -> posed, for this segment
		previous = frames[i]
	end
	for _, part in model:GetChildren() do
		local order = ARM_ORDER[part.Name:match("^RoboticArm_(%w+)_") or ""]
		if order then
			part.CFrame = frames[order] * part.CFrame
		end
	end
	return model
end

-- A station cluster beside the tube at `along`, on `side` (-1 left, 1 right).
local function station(tube, g, folder, along, side, rng)
	local frame = SpaceTube.frame(g, along)
	local out = SpaceTube.middle(tube) + 140 -- the catwalk line, just outside the frame
	for k = -2, 2 do
		place("CatwalkPlatform", frame * CFrame.new(side * out, CATWALK_Y, k * 120), folder)
	end
	for _, k in { -1, 1 } do -- arms working on the frame, reaching towards the tube
		local arm = posedArm(rng)
		arm:PivotTo(frame * CFrame.new(side * (out + 6), CATWALK_Y, k * 150) * CFrame.Angles(0, side * math.pi / 2, 0))
		arm.Parent = folder
		Dress.yield()
	end
	place("StationTower", frame * CFrame.new(side * (out + 520), -300, 120), folder, 1.6)
	-- the crane's jib runs along its -X: swing it away from the tube
	local swing = (if side > 0 then math.pi else 0) + rng:NextNumber(-0.6, 0.6)
	place("TowerCrane", frame * CFrame.new(side * (out + 280), CATWALK_Y, -260) * CFrame.Angles(0, swing, 0), folder)
	for k = -3, 3 do -- the feed pipe under the catwalks
		place("ExternalPipe", frame * CFrame.new(side * (out + 90), 120, k * 300), folder)
	end
end

local function rocksOutside(tube, g, folder, along, rng)
	local a = SpaceTube.middle(tube)
	local frame = SpaceTube.frame(g, along)
	for _ = 1, OUTSIDE_ROCKS do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local at = CFrame.new(side * rng:NextNumber(a + 400, a + 2600), rng:NextNumber(-900, 2200), rng:NextNumber(-1300, 1300))
		local spin = CFrame.Angles(rng:NextNumber(0, 6.3), rng:NextNumber(0, 6.3), rng:NextNumber(0, 6.3))
		place(ROCKS[rng:NextInteger(1, #ROCKS)], frame * at * spin, folder, rng:NextNumber(0.8, 4)).Name = "Asteroid"
	end
end

-- ReplicatedStorage.SpaceKit: asteroid rocks, a cargo ship and a laser blade, for the client.
local function kit()
	local existing = ReplicatedStorage:FindFirstChild("SpaceKit")
	if existing and existing:GetAttribute("Version") == KIT_VERSION then
		return
	elseif existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "SpaceKit"
	folder:SetAttribute("Version", KIT_VERSION)
	local rocks = Instance.new("Folder")
	rocks.Name = "Asteroids"
	rocks.Parent = folder
	for _, name in ROCKS do
		clone(name).Parent = rocks
	end
	local ship = clone("CargoShip", 1.3) -- nose to -Z, as the client flies it
	ship.Name = "CargoShip"
	ship.Parent = folder
	local blade = clone("SpaceTube_LaserBlade") -- radial along +Y from 26 to 372 studs, 420 wide
	blade.Name = "LaserBlade"
	blade.Parent = folder
	folder.Parent = ReplicatedStorage
end

function Space.build(def, g, model)
	local tube = def.tube
	local folder = Build.model("Tube", model)
	folder:SetAttribute(Surfaces.Attribute, "metal")
	-- the glass and frame, a bay at a time (each bay's ring is at its start)
	local bays = Build.model("Bays", folder)
	for along = 0, g.landLength + def.parkLength, tube.bay do
		place("SpaceTube_Bay", SpaceTube.frame(g, along), bays)
	end
	local junctions = Build.model("Junctions", folder)
	local outside = Build.model("Station", model)
	local rng = Random.new(def.seed or 47)
	for i, along in SpaceTube.junctions(tube, g) do
		local junction = place("SpaceTube_Junction", SpaceTube.frame(g, along), junctions)
		local hub = junction:FindFirstChild("SpaceTube_Junction_Laser")
		if hub then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 90, 80), 60, 2
			light.Parent = hub
		end
		if i % STATION_EVERY == 1 then
			station(tube, g, outside, along, if (i // STATION_EVERY) % 2 == 0 then 1 else -1, rng)
		end
		rocksOutside(tube, g, outside, along, rng)
	end
	kit()
end

return Space
