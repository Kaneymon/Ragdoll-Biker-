-- Shape of saved player data. Missing fields in old saves are filled in from here.
local Abilities = require(script.Parent.Abilities)

return {
	version = 1,
	money = 0,
	totalEarned = 0,
	rampLevel = 0,
	-- Ramp lanes (workstream 5, Config/Lanes): upgrade levels, and launchers = id -> true when owned
	lane = { steepness = 0, wideness = 0, launchers = {} },
	bike = { handles = 0, frame = 0, pedals = 0, sprocket = 0, wheels = 0, seat = 0 },
	boosters = { owned = {}, equipped = "" }, -- owned: id -> level
	exploders = { owned = {}, charges = {}, equipped = "" }, -- charges: id -> bombs per run
	-- Biker items (workstream 6, Config/BikerItems): owned = id -> level, equipped = id -> true (worn,
	-- only one), bones = id -> bones broken while worn (its level).
	-- Old saves still hold `biker` (the old upgrades); Services/BikerItemsService refunds it once.
	items = { owned = {}, equipped = {}, bones = {} },
	-- new players own no mega ramp map: they start on Home Street (Config/Maps home) and buy Hill and
	-- Park in the tutorial
	maps = { owned = {}, selected = "hill_park" },
	paints = { owned = { classic = true }, equipped = "classic" }, -- bike paint jobs (Config/Cosmetics)
	trails = { owned = {}, equipped = "" }, -- bike trails (Config/Cosmetics), "" = none
	-- ability slots (workstream 3, Config/Abilities): owned = id -> true for ones bought before they
	-- unlocked by level (kept; the rest unlock at their level), bike / ragdoll = the ability id in
	-- each slot, "" = empty. trickUses: id -> uses (trick levels, Logic/TrickLevels).
	abilities = { owned = {}, bike = table.clone(Abilities.Defaults.bike), ragdoll = table.clone(Abilities.Defaults.ragdoll) },
	trickUses = {},
	-- playtime rewards (Config/DailyRewards): UTC day number, seconds played that day, id -> true claimed
	daily = { day = 0, played = 0, claimed = {} },
	passes = {}, -- Robux gamepasses (Config/Store): id -> switched on
	powerups = {}, -- Robux power-ups: id -> os.time() when it runs out
	settings = { sfx = true, vfx = true, injuryFx = true, testMode = false, gravity = 1 }, -- gravity = Gravity Controller slider
	stats = {
		totalRuns = 0,
		totalDistance = 0,
		totalBones = 0,
		totalEarned = 0,
		highestSpeed = 0,
		furthestFall = 0,
		recordImpact = 0, -- hardest single hit ever, real mph (lucky hits)
		recordBones = 0,
		recordInjuries = 0,
		totalMultiplier = 0,
		bestMultiplier = 0,
		totalTricks = 0,
		bestTricks = 0,
	},
}
