-- Tricks and how much they add to the run multiplier.
-- Here: the flips, detected from real bike rotation in the air (kind "rotation": axis = pitch/yaw,
-- sign = direction), and the scoring rules for every trick.
-- The moves, grabs and ragdoll poses are abilities, put in the ability slots: they live in
-- Config/Abilities with the same trick fields (kind "move" / "grab", pose, bonus, ...), and
-- Logic/TrickScore finds them there by id.
return {
	StartMultiplier = 1,
	FullTurnTolerance = 0.88, -- fraction of 360 that counts as a full flip
	MaxTricksPerRun = 400, -- grab ticks count as entries
	-- The combo mult: every trick's bonus is x this. It starts at 1 each combo (a run; in the lobby,
	-- each jump) and is never shown as a number, only as the colour of the HUD multiplier.
	Combo = {
		UniqueMult = 1.2, -- x on the combo mult for a trick not done yet in this combo
		RepeatMult = 0.5, -- x on the combo mult for doing the same trick again, back to back
		FreeInARow = { rotation = 3, default = 1 }, -- this many in a row before RepeatMult kicks in
		Min = 0.05,
		Max = 10,
		-- HUD multiplier colour by combo mult (blended in log space between the stops)
		Colors = {
			{ mult = 0.25, color = Color3.fromRGB(235, 64, 52) }, -- red: spamming
			{ mult = 1, color = Color3.fromRGB(92, 214, 92) }, -- green: neutral
			{ mult = 2.5, color = Color3.fromRGB(255, 196, 40) }, -- gold: a varied line
		},
	},
	GrabTick = 0.25, -- seconds per wheelie tick when its ability sets no tick (divided by trick speed)
	-- Held grabs (air grabs and ragdoll poses) score nothing until their fill bar fills, then score
	-- and loop; each loop is worth more and pops harder (UI/GrabBar).
	GrabFill = {
		Time = 0.5, -- seconds per fill (divided by trick speed)
		Growth = 0.25, -- each loop's bonus is +this x the first fill's (1, 1.25, 1.5, ...)
		MaxMult = 3, -- ...up to this
		MaxLevel = 5, -- the pop and sparks stop getting bigger after this many loops
		Colors = { Color3.fromRGB(86, 182, 255), Color3.fromRGB(110, 205, 90), Color3.fromRGB(255, 205, 60), Color3.fromRGB(255, 150, 50), Color3.fromRGB(255, 80, 200) }, -- the bar by loop
		Pop = { 1.25, 1.8 }, -- bar pop scale at loop 1 .. MaxLevel
		Sparks = { 10, 34 }, -- UI sparks bursting off the bar at loop 1 .. MaxLevel
		SparkReach = { 90, 220 }, -- px they fly
		WorldSparks = { 1, 3 }, -- x the GrabSpark particle burst at the rider
		Shake = { 0, 0.8 }, -- camera shake
	},
	GrabUpgradeShare = 0.25, -- share of the Wheels bonus each grab tick gets
	SpinPose = "Tuck", -- rider pose while flipping
	-- Trick levels (the abilities, Config/Abilities; Logic/TrickLevels): each time you do one (a move
	-- finished, a grab or wheelie held) is a use, added to profile.trickUses when the run is cashed
	-- out. Reaching Uses[n] uses makes it level n (up to #Uses), and each level adds PerLevel to
	-- what it scores (level 5 = x2).
	Levels = { Uses = { 5, 15, 40, 100, 250 }, PerLevel = 0.2 },
	list = {
		{ id = "backflip", nameKey = "TRICK_BACKFLIP", kind = "rotation", axis = "pitch", sign = 1, bonus = 0.1 },
		{ id = "frontflip", nameKey = "TRICK_FRONTFLIP", kind = "rotation", axis = "pitch", sign = -1, bonus = 0.12 },
		{ id = "threesixty", nameKey = "TRICK_360", kind = "rotation", axis = "yaw", sign = 0, bonus = 0.12 }, -- spun round flat
	},
}
