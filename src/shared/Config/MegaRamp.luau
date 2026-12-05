-- The one standard mega ramp every map uses, and how it looks. Every player gets their own lane:
-- a copy of this ramp with their ramp upgrades applied (Config/Lanes, Logic/Lanes,
-- World/LaneBuilder). Maps differ only by their landing slope, theme and payout (Config/Maps).
-- Look: wooden chipboard panels (MaterialService.Chipboard, baked by tools/ramp_props_blender.py)
-- with metal barriers along the sides and metal side walls round the kickers.
return {
	-- angle = degrees at Steepness level 0 (each lane can be steeper); length = studs down the
	-- slope, the same at every steepness (so steeper lanes start higher); thickness = deck panels.
	-- runout = flat deck from the ramp's foot to the kicker; kicker = the kicker a lane has when
	-- its owner has no launcher (Config/Lanes launchers); gap = from that kicker's lip to the top of
	-- the landing slope; startDeck = flat deck behind the top; hillMargin = the hill under the lanes
	-- reaches this far past the landing slope's edge (into the force field's side walls).
	standard = {
		ramp = { angle = 32, length = 1360, thickness = 8 },
		runout = 70,
		kicker = { radius = 120, endAngle = 40, segments = 12 },
		gap = 70,
		startDeck = 30,
		hillMargin = 50,
	},
	surface = { material = Enum.Material.Wood, variant = "Chipboard", color = Color3.fromRGB(255, 248, 236) },
	support = { color = Color3.fromRGB(214, 198, 176) }, -- the chipboard boxed in under a lane (a shade darker)
	barrier = { folder = "Ramp", mesh = "RampBarrier", length = 16, inset = 0.5 }, -- straight runs
	kickerSide = { material = Enum.Material.DiamondPlate, color = Color3.fromRGB(165, 170, 178), height = 3.6, thickness = 0.5 },
}
