-- Mega ramp start height. Each level starts you further up the slope (more speed).
-- Start = a fraction of the selected map's ramp length, so the same level is worth more
-- on bigger maps. Costs climb faster than payouts on purpose so later levels take real effort.
-- 5 levels like every upgrade (saves above it are capped, Logic/Progression.capLevels).
return {
	maxLevel = 5,
	startFraction = 0.1, -- level 0 starts 10% up the ramp
	topFraction = 0.99, -- max level starts almost at the top
	baseCost = 120,
	growth = 14.8,
	statKey = "STAT_START", -- the row's stat text: % of the way up the ramp (UI/UpgradeStats)
	-- Riding back up your ramp: more than guardDistance studs (along the slope) above your start
	-- puts you back at your start (Controllers/RampGuard). The server respawns anyone more than
	-- serverGuardDistance above it (Services/BikeService), in case a client skips the check.
	guardDistance = 15,
	serverGuardDistance = 60,
}
