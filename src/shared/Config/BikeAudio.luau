-- Bike sound tuning (Feedback/BikeAudio and the jump/landing sounds in Feedback). Hooks are in
-- Config/Sounds: Pedal, Coast, BikeJump, BikeLand, BikeLandHeavy, BikeLandSoft.
return {
	-- Pedal loop: plays while pedalling on the ground; plays faster the faster you go.
	Pedal = {
		MinPitch = 0.85,
		MaxPitch = 1.35, -- at the bike's cycle speed (stats.cycleSpeed)
	},
	-- Coast loop: freewheel ticking while rolling with no pedalling. The ticks speed up with speed.
	Coast = {
		MinSpeed = 4, -- studs/s; slower than this is silent
		RefSpeed = 45, -- studs/s that plays the recording at its own speed
		MinPitch = 0.45,
		MaxPitch = 1.5,
		FullVolumeSpeed = 25, -- studs/s; quieter below this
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
}
