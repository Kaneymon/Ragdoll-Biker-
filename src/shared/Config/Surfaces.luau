-- Surface registry: what something sounds like when the rider hits it or the bike lands on it.
-- Each kind names two sound hooks (Config/Sounds): hit = the body hitting it, land = a layer under
-- the tyre landing on it. Logic/Surface looks an object up in this order:
--   1. an Attribute on the part or any model it sits in: SetAttribute("Surface", "metal") (World/Props sets
--      it from Config/MeshProps `surface`; an attribute anywhere beats any name)
--   2. names: a word of the part's or a parent model's name is a key below (case-insensitive)
--   3. materials: the part's Material, or the terrain material under the hit
--   4. Default: anything not in the registry gets this kind's default sounds.
local M = Enum.Material

return {
	Attribute = "Surface",
	Default = "hard",
	BigHitSeverity = 1.5, -- hits this hard also play HitBig, whatever they hit

	kinds = {
		metal = { hit = "HitMetal", land = "LandMetal" },
		wood = { hit = "HitWood", land = "LandWood" },
		glass = { hit = "HitGlass", land = "LandGlass" },
		dirt = { hit = "HitDirt", land = "LandDirt" }, -- grass, sand, snow, mud, gravel
		hard = { hit = "HitHard", land = "LandHard" }, -- concrete, asphalt, stone; also the default
	},

	-- Name keywords for props whose material doesn't say what they are: a word of the name, or two words
	-- run together ("GrindBox"), plurals included.
	names = {
		car = "metal",
		bus = "metal",
		van = "metal",
		truck = "metal",
		rail = "metal",
		fence = "metal",
		bin = "metal",
		lamp = "metal",
		pole = "metal",
		sign = "metal",
		hydrant = "metal",
		grindbox = "metal",
		kickerside = "metal",
		treadplate = "metal",
		pipebench = "metal", -- "PipeBench" tries "pipebench" before "bench"
		bench = "wood",
		crate = "wood",
		pallet = "wood",
		plank = "wood",
		tree = "wood",
		trunk = "wood",
		stall = "wood",
		megaramp = "wood",
		plywood = "wood",
		ply = "wood",
		window = "glass",
		glass = "glass",
		bottle = "glass",
		bush = "dirt",
		hedge = "dirt",
		grass = "dirt",
		flower = "dirt",
		hay = "dirt",
		beanbag = "dirt",
		rock = "hard",
		boulder = "hard",
	},

	materials = {
		[M.Metal] = "metal",
		[M.DiamondPlate] = "metal",
		[M.CorrodedMetal] = "metal",
		[M.Foil] = "metal",
		[M.Wood] = "wood",
		[M.WoodPlanks] = "wood",
		[M.Cardboard] = "wood",
		[M.Glass] = "glass",
		[M.Ice] = "glass",
		[M.Glacier] = "glass",
		[M.Grass] = "dirt",
		[M.LeafyGrass] = "dirt",
		[M.Ground] = "dirt",
		[M.Sand] = "dirt",
		[M.Snow] = "dirt",
		[M.Mud] = "dirt",
		[M.Salt] = "dirt",
		[M.Fabric] = "dirt", -- soft: the dull thuds
		[M.Concrete] = "hard",
		[M.Asphalt] = "hard",
		[M.Pavement] = "hard",
		[M.Brick] = "hard",
		[M.Cobblestone] = "hard",
		[M.Granite] = "hard",
		[M.Marble] = "hard",
		[M.Slate] = "hard",
		[M.Rock] = "hard",
		[M.Basalt] = "hard",
		[M.Limestone] = "hard",
		[M.Sandstone] = "hard",
		[M.Pebble] = "dirt",
	},
}
