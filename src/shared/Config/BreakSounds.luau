-- Which break sound a bone-breaking hit plays (hooks in Config/Sounds).
-- The worst thing that happened picks the sound: a shattered bone first, then a dislocation,
-- then the body area of the first bone the hit reached (Config/Bones groups).
-- A hook with no sound ids falls back to Fallback.
return {
	Fallback = "BoneCrack",
	MinSeverity = 1, -- hits below this play the softer Squelch / Thud instead
	ShatterMph = 1800, -- a bone pushed past this (Injuries "shattered") plays Shatter
	injuries = {
		dislocation = "Dislocation",
	},
	groups = {
		skull = "BreakSkull",
		jaw = "BreakJaw",
		neck = "BreakNeck",
		ribs = "BreakRibs",
		spine = "BreakSpine",
		collar_l = "BreakCollar",
		collar_r = "BreakCollar",
		pelvis = "BreakPelvis",
		arm_l = "BreakArm",
		arm_r = "BreakArm",
		forearm_l = "BreakArm",
		forearm_r = "BreakArm",
		hand_l = "BreakHand",
		hand_r = "BreakHand",
		leg_l = "BreakLeg",
		leg_r = "BreakLeg",
		shin_l = "BreakLeg",
		shin_r = "BreakLeg",
		foot_l = "BreakFoot",
		foot_r = "BreakFoot",
	},
}
