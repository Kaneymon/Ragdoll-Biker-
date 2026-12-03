-- Textured low-poly props modelled and baked in Blender (tools/park_props_blender.py; texture ids in
-- assets/models/park/README.md) and kept as Models in
-- ServerStorage.Assets.<folder>. Keys are the prop names used in Config/Maps `props`.
-- mesh = model name; scale = { min, max } random size; upright = stands straight up on slopes
-- (else tilts with the ground); collide = solid for bikes and ragdolls; folder = overrides the
-- default asset folder; launch = the bike flies off it (like the kickers); facing = keeps pointing
-- downhill instead of a random turn (ramps); sink = share of its height buried in terrain ground;
-- surface = what it sounds like when the rider hits it (Config/Surfaces kind, set as its Surface attribute).
return {
	folder = "Park",
	list = {
		oakTrees = { mesh = "OakTree", scale = { 1.4, 2.1 }, upright = true, collide = true, surface = "wood" },
		firTrees = { mesh = "FirTree", scale = { 1.4, 2.3 }, upright = true, collide = true, surface = "wood" },
		bushes = { mesh = "Bush", scale = { 1, 1.7 }, upright = false, collide = true, surface = "dirt" },
		flowers = { mesh = "FlowerPatch", scale = { 1.3, 2.2 }, upright = false, collide = false, surface = "dirt" },
		parkBenches = { mesh = "Bench", scale = { 1.3, 1.3 }, upright = false, collide = true, surface = "wood" },
		picnicTables = { mesh = "PicnicTable", scale = { 1.3, 1.3 }, upright = false, collide = true, surface = "wood" },
		parkLamps = { mesh = "Lamp", scale = { 1.3, 1.3 }, upright = true, collide = true, surface = "metal" },
		swings = { mesh = "SwingSet", scale = { 1.4, 1.4 }, upright = false, collide = true, surface = "metal" },
		jungleGyms = { mesh = "JungleGym", scale = { 1.4, 1.4 }, upright = false, collide = true, surface = "metal" },
		grassClumps = { mesh = "GrassClump", scale = { 1.2, 2.2 }, upright = false, collide = false, surface = "dirt" },

		-- Mountain: tall pines (the park's fir tree, bigger) and boulders
		-- (tools/mountain_props_blender.py, ids in assets/models/mountain/README.md)
		pines = { mesh = "FirTree", scale = { 2.2, 3.8 }, upright = true, collide = true, sink = 0.03, surface = "wood" },
		boulders = { folder = "Mountain", mesh = "Boulder", scale = { 1.5, 4 }, upright = true, collide = true, sink = 0.3, surface = "hard" },

		-- Skate Park (tools/skate_props_blender.py, ids in assets/models/skate/README.md)
		quarterPipes = { folder = "Skate", mesh = "QuarterPipe", scale = { 1.4, 1.4 }, collide = true, launch = true, facing = true, surface = "hard" },
		skateLaunchRamps = { folder = "Skate", mesh = "SkateLaunchRamp", scale = { 1.4, 1.4 }, collide = true, launch = true, facing = true, surface = "hard" },
		jumpBoxes = { folder = "Skate", mesh = "JumpBox", scale = { 1.4, 1.4 }, collide = true, launch = true, facing = true, surface = "wood" },
		hipBumps = { folder = "Skate", mesh = "HipBump", scale = { 1.3, 1.7 }, collide = true, launch = true, facing = true, surface = "hard" },
		grindBoxes = { folder = "Skate", mesh = "GrindBox", scale = { 1.4, 1.4 }, collide = true, surface = "metal" },
		grindRails = { folder = "Skate", mesh = "GrindRail", scale = { 1.4, 1.4 }, collide = true, surface = "metal" },
		skateBenches = { folder = "Skate", mesh = "SkateBench", scale = { 1.3, 1.3 }, collide = true, surface = "wood" },
		chainFence = { folder = "Skate", mesh = "ChainLinkFence", scale = { 1, 1 }, collide = true, surface = "metal" },

		-- Walls across the bottom of the maps (tools/wall_props_blender.py, ids in assets/models/walls/README.md)
		brickWall = { folder = "Walls", mesh = "BrickWall", scale = { 1.5, 1.5 }, collide = true, surface = "hard" },
		brickColumn = { folder = "Walls", mesh = "BrickColumn", scale = { 1.5, 1.5 }, collide = true, surface = "hard" },
	},
}
