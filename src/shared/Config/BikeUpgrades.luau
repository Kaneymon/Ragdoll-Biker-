-- Bike repairs (the Bike tab): the six parts of the busted starter bike, 5 levels each, every level
-- a big step. value(level) = Bike.Base[stat] + perLevel * level, or values[level + 1] for a part
-- that lists its values. cost(level) = baseCost * growth ^ level; level 1 of each stays under $110
-- so the tutorial's first repair is affordable. Saves above maxLevel are capped to it
-- (Logic/Progression.capLevels).
-- The ids are the old bike part ids, so old saves (profile.bike) keep their levels: wheels =
-- Wheels, handles = Handlebars, frame = Frame, pedals = Suspension, sprocket = Chain, seat = Seat
-- (names in Config/Text). How the starter bike's wobble, pull, sluggish steering and chain slips
-- fade as they're bought is in Config/StarterHandling.
--   wheels    less wobble (no stat: Config/StarterHandling Wobble fades over all 5 levels)
--   handles   faster steering (steerSpeed x the turn rate) and less wobble
--   frame     faster flips and 360s (spinSpeed)
--   pedals    higher jumps off kickers and bunnyhops (jumpHeight, studs/s of pop)
--   sprocket  faster pedalling (cycleSpeed, top pedalling speed)
--   seat      softer landings: a landing that hits the ground faster than landLimit (studs/s, into
--             the ground) is a crash; at level 5 none are (math.huge). Maps only (Logic/Location
--             hardLandings), not the lobby. Measured clean landings on Hill and Park hit about 145
--             from the lowest start and about 450 from the top (more with Steepness and boosters),
--             so level 0 takes the early runs and each level buys a good step more.
-- statKey = the row's stat text (UI/UpgradeStats): the stat at a level as a multiple of level 0's,
-- or for the Wheels the starter wobble left (%); statMaxKey = the text when it's math.huge.
return {
	{ id = "wheels", nameKey = "UPG_WHEELS", descKey = "UPG_WHEELS_DESC", statKey = "STAT_WOBBLE", maxLevel = 5, baseCost = 60, growth = 5 },
	{ id = "handles", nameKey = "UPG_HANDLES", descKey = "UPG_HANDLES_DESC", statKey = "STAT_STEER", stat = "steerSpeed", perLevel = 0.1, maxLevel = 5, baseCost = 45, growth = 5 },
	{ id = "frame", nameKey = "UPG_FRAME", descKey = "UPG_FRAME_DESC", statKey = "STAT_FLIP", stat = "spinSpeed", perLevel = 0.2, maxLevel = 5, baseCost = 50, growth = 5 },
	{ id = "pedals", nameKey = "UPG_PEDALS", descKey = "UPG_PEDALS_DESC", statKey = "STAT_JUMP", stat = "jumpHeight", perLevel = 12, maxLevel = 5, baseCost = 80, growth = 5 },
	{ id = "sprocket", nameKey = "UPG_SPROCKET", descKey = "UPG_SPROCKET_DESC", statKey = "STAT_PEDAL", stat = "cycleSpeed", perLevel = 18, maxLevel = 5, baseCost = 80, growth = 5 },
	{ id = "seat", nameKey = "UPG_SEAT", descKey = "UPG_SEAT_DESC", statKey = "STAT_LANDING", statMaxKey = "STAT_LANDING_ANY", stat = "landLimit", values = { 260, 360, 480, 640, 850, math.huge }, maxLevel = 5, baseCost = 100, growth = 5 },
}
