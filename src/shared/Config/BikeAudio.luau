-- Bike sound tuning (Feedback/BikeAudio, and the jump, landing, trick and wreck sounds in Feedback).
-- Hooks are in Config/Sounds: Pedal, Coast, BikeJump, BikeLand*, Trick*, BikeHit.
return {
	-- Both riding loops follow speed: the low end standing still, the high end at the bike's top
	-- pedalling speed (stats.cycleSpeed) and faster.
	DefaultTopSpeed = 70, -- studs/s, until the player's stats arrive
	-- Pedal loop: plays while pedalling on the ground; plays faster (and higher) the faster you go.
	Pedal = {
		MinPitch = 0.85, -- playback speed standing still
		MaxPitch = 1.35, -- at the top pedalling speed
	},
	-- Coast loop: freewheel ticking whenever the bike moves without pedalling, in the air too.
	Coast = {
		MinSpeed = 4, -- studs/s; slower than this is silent
		Volume = { 0.7, 1 }, -- share of the hook's volume (Coast is 1)
		Pitch = { 0.9, 1.2 }, -- the pitch you hear
		PlaybackSpeed = { 0.6, 2 }, -- how fast the recording plays; the pitch above is kept apart from it
	},
	-- Landings: impact = speed into the ground (studs/s), from BikeController.
	Land = {
		SoftBelow = 18, -- small drops and bunnyhops: BikeLandSoft
		HeavyAbove = 55, -- big drops: BikeLandHeavy
		LayerVolume = { 0.5, 1.2 }, -- the surface layer's volume from soft to heavy landings
	},
	-- Hits: severity (InjuryModel) to volume multiplier for the body-slam and surface sounds.
	Hit = {
		MinVolume = 0.55,
		MaxVolume = 1.3,
		FullAtSeverity = 1.5,
	},
	-- Trick sounds by kind (Config/Tricks): start = when it begins, done = each time it scores.
	-- Grabs score every tick while held, so they only sound when they start.
	Tricks = {
		rotation = { done = "TrickFlip" }, -- each full flip
		move = { start = "TrickSpin", done = "TrickCatch" }, -- tailwhip, barspin: the whoosh, then the catch
		grab = { start = "TrickGrab" }, -- superman, lazy boy, can-can
	},
	-- One reward sound for every trick that scores (hook TrickLanded), on top of the sounds above.
	-- Grabs and the wheelie score every tick while held, so they reward once per hold. It plays flat
	-- (not from the bike). PitchStep > 0 raises it with each trick in the same jump (back to 1 on
	-- landing); 0 keeps every trick the same, like the reference.
	TrickReward = {
		Hook = "TrickLanded",
		PitchStep = 0, -- added per earlier trick in this jump
		MaxPitch = 1.3,
	},
	-- The empty bike after a bail (Controllers/WreckDetector): a hit is a sudden change in its speed
	-- with the world in that direction. Plays BikeHit plus what it hit (Config/Surfaces).
	Wreck = {
		MinHit = 14, -- studs/s of sudden speed change; smaller knocks are silent
		FullAt = 60, -- studs/s of speed change that plays at full volume
		Volume = { 0.35, 1.1 }, -- volume multiplier from MinHit to FullAt
		SurfaceLayer = 0.6, -- what it hit, at this share of the bike's volume
		Cooldown = 0.12, -- seconds between two hits of the same bike
		IgnoreAfterBail = 0.15, -- seconds; bailing changes its speed on purpose
		ListenFor = 15, -- seconds after the bail; it has stopped by then
		Reach = 3, -- studs past the part's own size to look for what it hit
	},
}
