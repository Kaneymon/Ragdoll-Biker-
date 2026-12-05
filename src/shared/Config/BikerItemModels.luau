-- How the biker items (Config/BikerItems) look on the rider; World/BikerItems builds them.
-- Item space: x = the wearer's right, y = up, z = the wearer's back (Roblox axes, studs); origin = the
-- item's mount point. The Blender models (tools/biker_items_blender.py -> assets/models/biker_items)
-- are made in the same space, so uploaded meshes drop in without turning.
--
-- What gets built for an item, the first one that exists:
--   1. ServerStorage.Assets.BikerItems.<template>: a MeshPart (or a Model holding one) imported from
--      the item's FBX, with its SurfaceAppearance. The cape should come this way: the skinned import
--      keeps its Cape1..Cape5 bones. Scaled to mesh.size and placed by mesh.centre.
--   2. mesh.meshId (+ colorMap / normalMap image ids): made at runtime with AssetService. The cape's
--      bones are added from `bones` (Roblox may not keep the skin on a runtime mesh; then it's stiff).
--   3. `parts`: a placeholder built from parts, until the meshes are uploaded.
-- mounts: one per copy worn. r15 / r6 = { part, at, offset? }: the body part it's welded to, `at` =
-- where on that part as a share of its half size per axis ((0, 1, 1) = top middle of the back),
-- offset = studs on top of that (scaled with the item); turn = rotation of the item there.
-- Items scale with the body part: the mean of (part width / Reference width, part depth / Reference depth).
-- mesh.size / mesh.centre = the mesh's bounding box in item space (assets/models/biker_items/manifest.json).
-- parts: shape = Block | Ball | Cylinder (cylinders run along X; Y below turns them upright).
-- Mesh and texture ids are written "rbxassetid://<id>".
local P = require(script.Parent.Palette)

local Y = CFrame.Angles(0, 0, math.rad(90)) -- cylinder along Y

local function at(x, y, z, turn)
	return CFrame.new(x, y, z) * (turn or CFrame.identity)
end

local function shape(kind, size, cframe, color, material)
	return { shape = kind, size = size, at = cframe, color = color, material = material }
end

local function mount(r15Part, r15At, r6Part, r6At, offset, turn)
	return {
		r15 = { part = r15Part, at = r15At, offset = offset },
		r6 = { part = r6Part, at = r6At, offset = offset },
		turn = turn,
	}
end

local NO_MESH = { meshId = "", colorMap = "", normalMap = "" }

local function mesh(size, centre)
	return { meshId = NO_MESH.meshId, colorMap = NO_MESH.colorMap, normalMap = NO_MESH.normalMap, size = size, centre = centre }
end

local WING_UP = math.rad(25)
local WING_BACK = math.rad(22)

return {
	Folder = "BikerItems", -- the Model in the character holding every worn item
	-- Body part sizes the items are made for (R15 classic and R6).
	Reference = {
		UpperTorso = Vector3.new(2, 1.6, 1),
		LowerTorso = Vector3.new(2, 0.4, 1),
		LeftUpperArm = Vector3.new(1, 1.17, 1),
		RightUpperArm = Vector3.new(1, 1.17, 1),
		Torso = Vector3.new(2, 2, 1),
		["Left Arm"] = Vector3.new(1, 2, 1),
		["Right Arm"] = Vector3.new(1, 2, 1),
	},
	-- Baby Oil: the rider's body parts get this Reflectance (a glossy sheen) while it's worn.
	Sheen = 0.2,

	-- Cape flutter (Controllers/CapeFlutter, client-side). In the cape's own space it's pulled down by
	-- gravity and pushed by the wind (minus its velocity): push = (wind speed / StreamSpeed)^2 x gravity,
	-- at most MaxPush, so at StreamSpeed it hangs out at 45 degrees and at speed it flies flat behind.
	-- Lift (swung back off the back) stays within MinLift..MaxLift radians, sideways sway within
	-- MaxSway. The top link takes FirstShare of the lift and the others bend the rest evenly. Each link
	-- chases its angle on a spring (Stiffness, Damping), so stops and bumps make it swing.
	-- Flutter: a wave running down the cape, Flutter radians at FlutterSpeed studs/s and up (IdleFlutter
	-- standing still), Freq = { standing, at speed } waves a second, WavePhase radians between links.
	-- Capes further than MaxDistance studs from the camera stop moving.
	Cape = {
		Tag = "BikerCape",
		StreamSpeed = 40,
		MaxPush = 25,
		MinLift = 0.05,
		MaxLift = 2.6,
		MaxSway = 0.6,
		FirstShare = 0.7,
		Stiffness = 90,
		Damping = 11,
		IdleFlutter = 0.04,
		Flutter = 0.32,
		FlutterSpeed = 120,
		Freq = { 0.7, 6 },
		WavePhase = 0.9,
		MaxDistance = 250,
	},

	items = {
		-- Inflatable swim arm bands, one round each upper arm.
		armbands = {
			template = "ArmBand",
			mesh = mesh(Vector3.new(2.22, 0.88, 2.29), Vector3.new(0, 0, 0.035)),
			mounts = {
				mount("LeftUpperArm", Vector3.new(0, 0.15, 0), "Left Arm", Vector3.new(0, 0.45, 0)),
				mount("RightUpperArm", Vector3.new(0, 0.15, 0), "Right Arm", Vector3.new(0, 0.45, 0)),
			},
			parts = {
				shape("Cylinder", Vector3.new(0.84, 2.1, 2.1), at(0, 0, 0, Y), P.Orange),
				shape("Cylinder", Vector3.new(0.1, 2.18, 2.18), at(0, 0, 0, Y), P.White),
				shape("Block", Vector3.new(0.14, 0.14, 0.2), at(0, 0.17, 1.12), P.White),
			},
		},
		-- A baby oil bottle in a holster on the back of the right hip, label facing out.
		babyoil = {
			template = "BabyOil",
			sheen = true, -- the rider shines while it's worn (Sheen above)
			mesh = mesh(Vector3.new(0.45, 1.025, 0.352), Vector3.new(0, 0.1325, -0.029)),
			mounts = {
				mount("LowerTorso", Vector3.new(0.75, -1, 1), "Torso", Vector3.new(0.75, -0.85, 1), Vector3.new(0, 0, 0.2), CFrame.Angles(0, math.rad(30), 0)),
			},
			parts = {
				shape("Block", Vector3.new(0.4, 0.66, 0.24), at(0, -0.05, 0), P.Shade),
				shape("Block", Vector3.new(0.42, 0.27, 0.26), at(0, -0.1, 0), P.Paper),
				shape("Cylinder", Vector3.new(0.2, 0.18, 0.18), at(0, 0.38, 0, Y), P.Shade),
				shape("Cylinder", Vector3.new(0.15, 0.2, 0.2), at(0, 0.55, 0, Y), P.Coral),
				shape("Block", Vector3.new(0.45, 0.07, 0.29), at(0, -0.3, 0), P.WoodDark),
				shape("Block", Vector3.new(0.16, 0.42, 0.05), at(0, -0.12, -0.16), P.WoodDark),
			},
		},
		-- Cardboard wings duct-taped to a cardboard plate on the back.
		wings = {
			template = "CardboardWings",
			mesh = mesh(Vector3.new(5.3302, 2.5696, 1.0654), Vector3.new(0, 0.7848, 0.5477)),
			mounts = {
				mount("UpperTorso", Vector3.new(0, 0.1, 1), "Torso", Vector3.new(0, 0.35, 1), Vector3.new(0, 0, 0.02)),
			},
			parts = {
				shape("Block", Vector3.new(1.12, 1, 0.07), at(0, 0, 0.05), P.Wood),
				shape("Block", Vector3.new(2.6, 1.1, 0.07), CFrame.new(1.47, 0.65, 0.47) * CFrame.Angles(0, -WING_BACK, 0) * CFrame.Angles(0, 0, WING_UP), P.Wood),
				shape("Block", Vector3.new(2.6, 1.1, 0.07), CFrame.new(-1.47, 0.65, 0.47) * CFrame.Angles(0, WING_BACK, 0) * CFrame.Angles(0, 0, -WING_UP), P.Wood),
				shape("Block", Vector3.new(0.22, 0.9, 0.09), at(0.45, 0.1, 0.13), P.Stone),
				shape("Block", Vector3.new(0.22, 0.9, 0.09), at(-0.45, 0.1, 0.13), P.Stone),
			},
		},
		-- The Aura Farmer Cape: shoulder pads and a long white cape that flutters (Cape above).
		cape = {
			template = "AuraCape",
			flutter = true, -- tagged Cape.Tag so Controllers/CapeFlutter moves it
			mesh = mesh(Vector3.new(3.59, 4.8362, 1.35), Vector3.new(0, -2.0231, -0.42)),
			-- the skinned mesh's bone chain (manifest.json), for the runtime mesh route
			bones = {
				{ name = "CapeRoot", parent = nil, head = Vector3.new(0, 0, -0.3) },
				{ name = "Cape1", parent = "CapeRoot", head = Vector3.new(0, 0, 0.06) },
				{ name = "Cape2", parent = "Cape1", head = Vector3.new(0, -0.88, 0.06) },
				{ name = "Cape3", parent = "Cape2", head = Vector3.new(0, -1.76, 0.06) },
				{ name = "Cape4", parent = "Cape3", head = Vector3.new(0, -2.64, 0.06) },
				{ name = "Cape5", parent = "Cape4", head = Vector3.new(0, -3.52, 0.06) },
			},
			mounts = {
				mount("UpperTorso", Vector3.new(0, 1, 1), "Torso", Vector3.new(0, 1, 1)),
			},
			parts = {
				shape("Ball", Vector3.one * 1.1, at(1.12, -0.05, -0.42), P.Sun),
				shape("Ball", Vector3.one * 1.1, at(-1.12, -0.05, -0.42), P.Sun),
				shape("Cylinder", Vector3.new(0.14, 1.24, 1.24), at(1.12, -0.05, -0.42, Y), P.Ink),
				shape("Cylinder", Vector3.new(0.14, 1.24, 1.24), at(-1.12, -0.05, -0.42, Y), P.Ink),
			},
			-- placeholder cloth: `links` strips hanging from `top`, each `length` long, widening from
			-- width[1] to width[2], joined by welds the client bends (Controllers/CapeFlutter)
			chain = { links = 5, length = 0.88, top = Vector3.new(0, 0, 0.06), width = { 2.04, 3.1 }, thickness = 0.06, color = P.White, hem = P.Sun, hemHeight = 0.2 },
		},
	},
}
