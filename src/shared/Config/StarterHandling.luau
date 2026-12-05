-- The busted starter bike (Logic/StarterHandling, hooked into Controllers/BikeController).
-- New players start on a bike that wobbles, pulls to one side, steers sluggishly and slips its
-- chain. Each symptom is at full strength with every repair at level 0 and fades out as the
-- repairs in its `fixedBy` are bought (ids = Config/BikeUpgrades ids, weight = how much that repair
-- counts). A repair has done all its fixing at FixLevels levels, so the first FixLevels levels of
-- each repair make the bike rideable; the levels after that only raise its stats.
return {
	FixLevels = 2,
	-- Wobble and pull fade in with speed (nothing when stopped): full strength at FullSpeed studs/s.
	FullSpeed = 35,

	-- Speed wobble: the front end weaves left and right and the bike rocks with it.
	-- Turn = radians/s of weave in the steering, Rate = weaves a second, Drift = how far the weave
	-- speed wanders (share of Rate) so it never feels like a metronome, Lean = degrees of rock.
	Wobble = { fixedBy = { handles = 1, wheels = 1, seat = 0.5 }, Turn = 1.3, Rate = 1.6, Drift = 0.35, Lean = 5 },

	-- Bent frame: the bike keeps steering itself to one side. Turn = radians/s (before the bike's own
	-- turn falloff at speed, like the stick), Side = 1 pulls right, -1 left.
	Pull = { fixedBy = { frame = 1, handles = 0.5 }, Turn = 0.3, Side = 1 },

	-- Sluggish steering: the stick reaches only Scale of the normal turn rate, and the steering
	-- follows it at Response per second (a repaired bike follows at once).
	Sluggish = { fixedBy = { handles = 1, frame = 0.5 }, Scale = 0.45, Response = 2.5 },

	-- Chain slip: while pedalling on the ground the chain jumps the teeth about Rate times a second,
	-- the pedals spin free (CrankSpin x faster, no push) for Time = { min, max } seconds, then it
	-- catches again. Gap = seconds at least between slips.
	ChainSlip = { fixedBy = { sprocket = 1, pedals = 0.5 }, Rate = 0.35, Time = { 0.35, 0.7 }, Gap = 1.2, CrankSpin = 2.5 },

	-- Shop text while a repair still has fixing to do (level below FixLevels); after that the card
	-- shows the upgrade's own description (Config/BikeUpgrades descKey).
	FixKeys = {
		handles = "FIX_HANDLES",
		frame = "FIX_FRAME",
		pedals = "FIX_PEDALS",
		sprocket = "FIX_SPROCKET",
		wheels = "FIX_WHEELS",
		seat = "FIX_SEAT",
	},

	-- Bike model by repair state: World/BikeBuilder uses ServerStorage.Assets[template] and falls
	-- back to "Bike" when that model isn't there. repaired = share of the starter fixing done
	-- (0 = brand new busted bike, 1 = every symptom fixed); the first look with `below` above it wins.
	-- "BikeStarter" = the busted, rusty BMX (not uploaded yet; same parts and pivots as "Bike").
	Looks = {
		{ template = "BikeStarter", below = 1 },
		{ template = "Bike" },
	},
}
