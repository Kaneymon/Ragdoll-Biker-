-- Payout sheet extras: the POV replay of the run's hardest hit (Controllers/ImpactRecorder,
-- UI/ReplayWindow, UI/ReplayScene) and the sheet's entrance animation (UI/PayoutAnim): bones drop
-- onto the x-ray, the receipt types out, the total slams down. Sounds for both: Feedback/PayoutSounds.
-- Times are seconds, distances studs, UI sizes design pixels (Theme.DesignHeight).
return {
	Replay = {
		-- Recording (Controllers/ImpactRecorder), only on the ramps (where runs pay out).
		SampleRate = 30, -- frames per second kept in the rolling buffer
		Before = 3, -- seconds kept from before the hardest hit
		After = 3.5, -- seconds kept after it
		MaxLength = 8, -- the whole replay is never longer than this
		Kinds = { hit = true, blast = true, contact = false }, -- which State.Impact kinds can be "the hardest hit"
		MaxTracked = 140, -- rider + bike parts recorded (rider first)
		-- Moving props near the rider: loose physics parts, other riders and anything a script moves
		-- (the Space Station hazards live under the camera). Looked for every PropScanEvery seconds.
		PropRadius = 70,
		PropScanEvery = 0.25,
		PropMinSpeed = 2, -- studs/s an unanchored part must move to count
		MaxProps = 40,

		-- The scene (UI/ReplayScene). Copies are anchored and live only in the ViewportFrame.
		MaxParts = 700, -- everything in the scene: rider, bike, props, map parts and terrain pieces
		MaxStatic = 320, -- map parts, nearest the hit first
		StaticWindow = 1.5, -- map parts are looked for round where the head is within this many seconds of the hit
		StaticMargin = 60, -- ... plus this far round it
		StaticMaxBox = 700, -- the search box is never bigger than this on any side
		Terrain = { -- Roblox terrain can't go in a viewport: a low-poly stand-in made of wedges
			Enabled = true,
			Cells = 7, -- cells per side round the hit (4 wedges each)
			CellSize = 22,
			Above = 200, -- raycasts start this far above the hit ...
			Below = 400, -- ... and reach this far below it
		},
		BuildBatch = 80, -- parts copied per frame while the scene builds (no hitch as the sheet opens)

		-- Playback (UI/ReplayWindow): loops while the payout sheet is open.
		PlaybackSpeed = 1,
		LoopPause = 0.6, -- hold on the last frame before looping
		FieldOfView = 80,
		EyeOffset = CFrame.new(0, 0.2, -0.65), -- the camera, in the head's space (just in front of the face)
		HitFlash = 0.45, -- white flash over the picture at the hit (0 = none): starting transparency
		HitFlashTime = 0.18,
		Sky = Color3.fromRGB(170, 205, 235), -- background when the map has no Atmosphere colour
		Ambient = Color3.fromRGB(150, 150, 160),
		LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-0.4, -1, -0.3),

		-- The window, to the left of the clipboard
		Size = Vector2.new(320, 200),
		Gap = 18, -- from the clipboard's left edge
		Top = 150, -- from the clipboard's top
		Bezel = 7, -- (not tilted like the x-ray: ViewportFrames don't rotate)
		EdgeMargin = 8, -- pushed back on screen by at least this much on narrow screens
		-- Camera overlay
		OverlayColor = Color3.fromRGB(255, 255, 255),
		OverlayTransparency = 0.35,
		CornerInset = 10,
		CornerArm = 18,
		CornerThickness = 2,
		CircleSize = 26,
		RecColor = Color3.fromRGB(235, 40, 40),
		RecBlink = 0.5, -- seconds on, seconds off
		ScanLineGap = 3, -- pixels between scan lines
		ScanLineTransparency = 0.82,
		ScanBand = { height = 0.14, transparency = 0.9, period = 3.2 }, -- the brighter band rolling down
	},

	-- The payout sheet's entrance (UI/PayoutAnim). 0 = the sheet opening.
	Sheet = {
		BoneDrop = 0.1, -- each bone's drop
		BoneSpread = 1.4, -- the last bone starts this long after the first (top of the body first)
		BoneFall = 0.035, -- how far each bone drops in, as a share of the film's height
		TypeStart = 0,
		TypeTime = 1.5, -- the whole receipt types out over this long
		ScrollSpeed = 14, -- how fast the receipt list glides down to the line being typed ...
		ScrollMargin = 6, -- ... keeping this many pixels of room under it
		SlamAt = 0.2, -- the total slams down this long after the sheet opens, while the receipt types
		SlamFrom = 2.6, -- starting scale of the total
		SlamTime = 0.12, -- falling onto the paper
		Punch = 1.16, -- scale it bulges to after landing ...
		PunchTime = 0.24, -- ... and settles back over this long
		ShakeTime = 0.35, -- the clipboard shakes ...
		ShakePixels = 9, -- ... this much, dying away
	},

	-- Sounds (Feedback/PayoutSounds; hooks in Config/Sounds). gap = least time between two plays,
	-- so a fast run of bones or letters is a ticking, not a wall of sound.
	Sounds = {
		rec = { sound = "ReplayRec" },
		bone = { sound = "BoneDrop", gap = 0.05 },
		type = { sound = "TypeClick", gap = 0.045 },
		slam = { sound = "MoneySlam", bass = 0.7, shake = 1.2 },
	},
}
