-- Ramp lanes: every player has their own copy of the standard mega ramp (Config/MegaRamp standard)
-- on the centre line of every map, shaped by their ramp upgrades, and only they can see and ride it:
-- each client builds its own lane (Controllers/OwnRamp with Shared/World/LaneBuilder), so everyone
-- starts in the middle and nobody gets squeezed. Other riders float down the middle on ramps you
-- can't see, drawn as ghosts until they pass the kicker (Controllers/GhostRiders). Maths in
-- Logic/Lanes. Upgrades are bought with in-game cash (Purchase "lane" / "launcher",
-- Services/ShopService) and saved in profile.lane.
return {
	-- fullWidth = studs across a lane's riding surface at full Wideness.
	fullWidth = 42,
	-- Baked map dressing (the trees beside the ramp, World/MapBuilder) keeps this wide a bank clear
	-- round the centre line. The maps were built when lanes stood side by side; kept so they don't
	-- need rebuilding.
	bankWidth = 300,
	-- Two launchers side by side sit `split` studs apart (their metal side walls between them).
	split = 1.6,
	-- Lane barriers are the ramp barrier mesh stretched this much along the lane (fewer parts).
	barrierStretch = 2,
	-- Levelled upgrades, 5 levels each like every upgrade: cost = baseCost * growth ^ level.
	-- steepness: the lane's angle is the standard angle + perLevel degrees per level.
	-- wideness: the lane is `base` of fullWidth at level 0, + perLevel per level (1 = all of it).
	-- statKey = the row's stat text (UI/UpgradeStats): the lane's angle / width; a launcher's endAngle.
	upgrades = {
		{ id = "steepness", nameKey = "LANE_STEEP", descKey = "LANE_STEEP_DESC", statKey = "STAT_ANGLE", maxLevel = 5, perLevel = 3.6, baseCost = 2500, growth = 5.3 },
		{ id = "wideness", nameKey = "LANE_WIDE", descKey = "LANE_WIDE_DESC", statKey = "STAT_WIDTH", maxLevel = 5, base = 0.5, perLevel = 0.1, baseCost = 500, growth = 3.36 },
	},
	-- Launchers replace the standard kicker at the bottom of the lane (bought once). Owning both
	-- puts them side by side (in this order across the lane) and the rider steers into one.
	-- radius / endAngle / segments = the kicker's curve, like Config/MegaRamp standard.kicker.
	launchers = {
		{ id = "flat", nameKey = "LANE_FLAT", descKey = "LANE_FLAT_DESC", statKey = "STAT_LIP", price = 20000, radius = 340, endAngle = 16, segments = 14 }, -- long and low: fly further
		{ id = "high", nameKey = "LANE_HIGH", descKey = "LANE_HIGH_DESC", statKey = "STAT_LIP", price = 60000, radius = 75, endAngle = 58, segments = 12 }, -- short and steep: big air
	},
}
