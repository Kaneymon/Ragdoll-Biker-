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
	GrabTick = 0.25, -- seconds per grab tick (divided by trick speed)
	GrabUpgradeShare = 0.25, -- share of the Wheels bonus each grab tick gets
	SpinPose = "Tuck", -- rider pose while flipping
	RagdollShare = 0.25, -- ragdoll poses score this share of their usual bonus
	list = {
		{ id = "backflip", nameKey = "TRICK_BACKFLIP", kind = "rotation", axis = "pitch", sign = 1, bonus = 0.1 },
		{ id = "frontflip", nameKey = "TRICK_FRONTFLIP", kind = "rotation", axis = "pitch", sign = -1, bonus = 0.12 },
		{ id = "threesixty", nameKey = "TRICK_360", kind = "rotation", axis = "yaw", sign = 0, bonus = 0.12 }, -- spun round flat
	},
}
