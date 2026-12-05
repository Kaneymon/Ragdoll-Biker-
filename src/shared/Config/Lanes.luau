-- Ramp lanes: every player in the server has their own copy of the standard mega ramp
-- (Config/MegaRamp standard) side by side at the top of every map, all feeding the shared landing
-- slope. Each lane is built from its owner's ramp upgrades (Services/LaneService,
-- World/LaneBuilder; maths in Logic/Lanes). Upgrades are bought with in-game cash
-- (Purchase "lane" / "launcher", Services/ShopService) and saved in profile.lane.
return {
	-- Layout across the top of a map: one slot per player the server can hold (Players.MaxPlayers),
	-- filled from the middle out. A slot is `pitch` wide, or narrower so that every slot fits in
	-- `bankWidth` (kept inside the narrowest landing: the Skate Park's concrete floor and the
	-- Streets' road and pavements). `spacing` = studs kept clear between neighbouring lanes (never
	-- more than a quarter of a slot, never less than minSpacing, so barriers don't overlap);
	-- minWidth = narrowest a lane gets on a crowded server.
	bankWidth = 300,
	pitch = 50,
	spacing = 8,
	minSpacing = 2.2,
	minWidth = 4,
	-- Two launchers side by side sit `split` studs apart (their metal side walls between them).
	split = 1.6,
	-- Lane barriers are the ramp barrier mesh stretched this much along the lane (fewer parts).
	barrierStretch = 2,
	-- Levelled upgrades, priced like the bike parts: cost = baseCost * growth ^ level.
	-- steepness: the lane's angle is the standard angle + perLevel degrees per level.
	-- wideness: the lane fills `base` of its slot at level 0, + perLevel per level (1 = all of it).
	upgrades = {
		{ id = "steepness", nameKey = "LANE_STEEP", descKey = "LANE_STEEP_DESC", maxLevel = 9, perLevel = 2, baseCost = 2500, growth = 2.3 },
		{ id = "wideness", nameKey = "LANE_WIDE", descKey = "LANE_WIDE_DESC", maxLevel = 8, base = 0.5, perLevel = 0.0625, baseCost = 500, growth = 2 },
	},
	-- Launchers replace the standard kicker at the bottom of the lane (bought once). Owning both
	-- puts them side by side (in this order across the lane) and the rider steers into one.
	-- radius / endAngle / segments = the kicker's curve, like Config/MegaRamp standard.kicker.
	launchers = {
		{ id = "flat", nameKey = "LANE_FLAT", descKey = "LANE_FLAT_DESC", price = 20000, radius = 340, endAngle = 16, segments = 14 }, -- long and low: fly further
		{ id = "high", nameKey = "LANE_HIGH", descKey = "LANE_HIGH_DESC", price = 60000, radius = 75, endAngle = 58, segments = 12 }, -- short and steep: big air
	},
}
