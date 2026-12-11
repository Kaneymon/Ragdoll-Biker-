-- Abilities: what the three ability slots can hold (UI/AbilityBar, Controllers/AbilityController).
-- Two sets, each with its own three slots: "bike" (riding) and "ragdoll" (flying limp after a bail).
-- Every ability is also a trick (Logic/TrickScore finds it here by id), so adding one is this one
-- entry, plus its text keys (Config/Text) and, if it needs a new one, a pose (Config/Poses).
--
--   id: also the trick id in run reports; set: "bike" or "ragdoll"; nameKey / descKey: Config/Text
--   level: the player level that unlocks it (no price: reaching the level is enough; the first one
--   unlocked at each level goes straight into an empty slot, Services/RunTracker)
--   free = true: everyone owns it from the start (the starters)
--   icon: rbxassetid image for the bar and the menu ("" = the name shows instead). Locked abilities
--   are drawn as a black silhouette with ??? until unlocked.
-- Each set's tricks score more the later they unlock (per second of air: grabs tick every
-- Tricks.GrabTick). Doing a trick levels it up (Config/Tricks Levels, Logic/TrickLevels).
-- The trick part (same fields as Config/Tricks):
--   kind "move": a bike part spins (joint, about the head tube) over duration seconds, scored when
--   it finishes; air only. kind "grab": held, scores its bonus every tick while held
--   (Tricks.GrabTick, or tick = seconds per tick); air only on the bike.
--   pose: rider pose (Config/Poses); bonus: added to the multiplier (each tick for grabs)
--   balance = true: the wheelie (Controllers/Wheelie): ground only, ticks while the balance
--   needle is in the green (Wheelie below)
--   maxPerRun: most times it can score in one run (client and server both cap it, Logic/TrickScore)
--   Ragdoll set: grabs held while flying limp (bonus = what they score there). While one is held the
--   stick turns the body (Controllers/RagdollController); spin = how much faster; flip = it keeps
--   flipping on its own while held (1 = backwards, -1 = forwards; the stick still steers it).
return {
	Slots = 3,
	-- What a new player has in each slot ("" = empty). Also the profile template's starting slots.
	Defaults = {
		bike = { "wheelie", "", "" },
		ragdoll = { "tuck_flip", "", "" },
	},

	-- Wheelie balance (Controllers/Wheelie, UI/BalanceBar). The needle runs 0..1: 0 = the front wheel
	-- is back down (the wheelie ends), 1 = looped out (a bail on the ramps, a fall in the lobby).
	-- Each frame: accel = Lift while the key is held, else -Drop; plus Tip x (needle - Balance)
	-- (past the balance point the bike tips further back on its own, before it it falls forward);
	-- plus a random wander of up to Drift (changing DriftRate times a second); minus Damping x speed.
	Wheelie = {
		Start = 0.12, -- needle when the front wheel pops up
		StartSpeed = 0.9, -- needle speed of the pop (per second)
		Lift = 1.6,
		Drop = 1.4,
		Tip = 0.8,
		Balance = 0.55,
		Damping = 2.2,
		Drift = 0.6,
		DriftRate = 0.6,
		Green = { 0.42, 0.68 }, -- needle range that scores
		Warn = 0.82, -- past this: the warning sound and the red flash
		MaxAngle = 70, -- degrees the nose is up at needle 1 (the green is about 30-48)
		VisualRate = 18, -- how fast the bike's pitch follows the needle
		SettleRate = 14, -- how fast the bike levels out after a wheelie ends in the air
		LoopOutPush = 18, -- studs/s backwards off the bike when looping out
		LoopOutPop = 10, -- studs/s up
	},

	-- Each set unlocks a new trick every 4 player levels (4, 8, 12, ...).
	list = {
		-- On the bike
		{ id = "wheelie", set = "bike", nameKey = "TRICK_WHEELIE", descKey = "ABL_WHEELIE_DESC", level = 1, free = true, icon = "", -- TODO icon
			kind = "grab", balance = true, pose = "Wheelie", bonus = 0.02, tick = 0.5, maxPerRun = 60 },
		{ id = "tailwhip", set = "bike", nameKey = "TRICK_TAILWHIP", descKey = "ABL_TAILWHIP_DESC", level = 4, icon = "", -- TODO icon
			kind = "move", joint = "Whip", duration = 0.7, bonus = 0.1, pose = "Whip" },
		{ id = "barspin", set = "bike", nameKey = "TRICK_BARSPIN", descKey = "ABL_BARSPIN_DESC", level = 8, icon = "", -- TODO icon
			kind = "move", joint = "Bars", duration = 0.5, bonus = 0.12, pose = "Barspin" },
		{ id = "superman", set = "bike", nameKey = "TRICK_SUPERMAN", descKey = "ABL_SUPERMAN_DESC", level = 12, icon = "", -- TODO icon
			kind = "grab", pose = "Superman", bonus = 0.07 },
		{ id = "cancan", set = "bike", nameKey = "TRICK_CANCAN", descKey = "ABL_CANCAN_DESC", level = 16, icon = "", -- TODO icon
			kind = "grab", pose = "CanCan", bonus = 0.08 },
		{ id = "lazyboy", set = "bike", nameKey = "TRICK_LAZYBOY", descKey = "ABL_LAZYBOY_DESC", level = 20, icon = "", -- TODO icon
			kind = "grab", pose = "Lazyboy", bonus = 0.1 },

		-- Flying limp after a bail
		{ id = "tuck_flip", set = "ragdoll", nameKey = "TRICK_TUCK_FLIP", descKey = "ABL_TUCK_FLIP_DESC", level = 1, free = true, icon = "", -- TODO icon
			kind = "grab", pose = "BallTuck", bonus = 0.06, spin = 2, flip = 1 },
		{ id = "rag_superman", set = "ragdoll", nameKey = "TRICK_SUPERMAN", descKey = "ABL_RAG_SUPERMAN_DESC", level = 4, icon = "", -- TODO icon
			kind = "grab", pose = "RagSuperman", bonus = 0.07 },
		{ id = "starfish", set = "ragdoll", nameKey = "TRICK_STARFISH", descKey = "ABL_STARFISH_DESC", level = 8, icon = "", -- TODO icon
			kind = "grab", pose = "Starfish", bonus = 0.08 },
		{ id = "jesus_flip", set = "ragdoll", nameKey = "TRICK_JESUS_FLIP", descKey = "ABL_JESUS_FLIP_DESC", level = 12, icon = "", -- TODO icon
			kind = "grab", pose = "JesusCross", bonus = 0.09, flip = -1 },
	},
}
