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
	TrickVariety = 1.3, -- move/grab bonus x this when it differs from the previous trick
	FlipVariety = 1.75, -- flip bonus x this when it differs from the previous flip
	GrabTick = 0.25, -- seconds per grab tick (divided by trick speed)
	GrabUpgradeShare = 0.25, -- share of the Wheels bonus each grab tick gets
	SpinPose = "Tuck", -- rider pose while flipping
	RagdollShare = 0.25, -- ragdoll poses score this share of their usual bonus
	RagdollFlipShare = 1.5, -- ...and the ones that flip on their own (`flip`: Tuck Flip, Jesus Flip) this share (6x)
	list = {
		{ id = "backflip", nameKey = "TRICK_BACKFLIP", kind = "rotation", axis = "pitch", sign = 1, bonus = 0.1 },
		{ id = "frontflip", nameKey = "TRICK_FRONTFLIP", kind = "rotation", axis = "pitch", sign = -1, bonus = 0.12 },
		{ id = "threesixty", nameKey = "TRICK_360", kind = "rotation", axis = "yaw", sign = 0, bonus = 0.12 }, -- spun round flat
	},
}
