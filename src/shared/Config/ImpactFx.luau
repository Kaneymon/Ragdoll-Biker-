-- Impact feel: FOV overshoot, speed lines, slow motion, concussion and limb pops.
-- Speeds are studs/s (the same units as stats.highestSpeed). "Top speed" = your recorded top
-- speed (stats.highestSpeed); limb pops also count this run's bike top speed (sent at the bail).
return {
	-- 1) FOV overshoot: the camera's field of view is a spring. Sudden speed gains kick it wider,
	-- sudden losses (impacts) kick it narrower; it overshoots and settles back quickly.
	Fov = {
		AccelRate = 45, -- studs/s per second of speed gain needed to kick the FOV wider
		DecelRate = 120, -- studs/s per second of speed loss needed to kick it narrower
		UpGain = 4.4, -- spring kick (degrees/s) per stud/s gained
		DownGain = 3.2, -- spring kick (degrees/s) per stud/s lost
		Stiffness = 140, -- how hard the FOV is pulled back to normal (higher = faster)
		Damping = 0.42, -- 0..1, lower = more overshoot and wobble before it settles
		MaxWider = 44, -- degrees
		MaxNarrower = 36, -- degrees
		-- The faster you go, the more dramatic it gets, peaking at FullAt studs/s: kicks are Gain
		-- times stronger, it can swing out to MaxWider / in to MaxNarrower degrees, springs back
		-- slower (Stiffness) and wobbles more (Damping). It eases off over FadeTime seconds after
		-- you slow down, so the wobble from a fast crash stays big.
		-- (The FOV itself stays within 20..120, Roblox's limit, so the widest swing tops out there.)
		Dramatic = { FullAt = 2000, Gain = 15, MaxWider = 228, MaxNarrower = 240, Stiffness = 70, Damping = 0.2, FadeTime = 1.5 },
	},

	-- 2) Speed lines when you're within Within (35%) of your top speed.
	SpeedLines = {
		Within = 0.35,
		MinTopSpeed = 60, -- a brand new player's "top speed" counts as at least this
		MaxRate = 90, -- lines per second at full intensity
		Life = { 0.18, 0.32 }, -- seconds each line lives
		Length = { 0.14, 0.3 }, -- share of the screen's half-diagonal
		Thickness = { 2, 4 }, -- pixels
		Radius = { 0.62, 0.95 }, -- start distance from the screen centre (share of half-diagonal)
		Travel = 0.22, -- how far a line streaks inwards over its life (share of half-diagonal)
		Opacity = 0.75, -- at full intensity
		DisplayOrder = 4, -- under the HUD
	},

	-- 3) Concussion: a dead stop on your head within RecordShare (5%) of your hardest hit ever.
	Concussion = {
		MinLevel = 8, -- player level needed (test mode skips it)
		RecordShare = 0.95, -- hit's raw mph >= this share of stats.recordImpact
		MinMph = 60, -- never for soft bumps (and not for a brand new player's first hit)
		DeadStop = 0.3, -- head speed right after the hit <= this share of its speed before
		Mult = 3, -- earnings bonus for the run (once per run)
		Hold = 5, -- seconds at full strength
		Fade = 7, -- seconds to fade out after that
		Exposure = 0.9, -- added to Lighting.ExposureCompensation at full strength (2.2 blew the screen out white)
		Brightness = 0.12,
		Contrast = 0.35,
		Blur = 7, -- BlurEffect size (pulses with the wave)
		Wave = { Roll = 7, Yaw = 3, Fov = 6, Speed = 1.6 }, -- camera sway in degrees, waves per second
		-- The recorded tinnitus whine (Config/Sounds Ringing): Volume x the hook's for Hold seconds,
		-- then it fades out over Fade seconds (its own timing, not the picture's).
		Ring = { Volume = 2, Hold = 1.5, Fade = 7 },
	},

	-- 4) Limb pop: a hit while going within Within (10%) of your top speed has Chance to pop the
	-- limb that hit off. Each limb lost multiplies the run's earnings by Mult.
	Limb = {
		Within = 0.10,
		MinSpeed = 60,
		Chance = 0.025,
		Mult = 1.5,
		-- limb id -> the joint that holds it on (R15 name, Logic/Joints maps it on R6),
		-- the parts that come off, and the name text key.
		list = {
			LeftArm = { joint = "LeftShoulder", nameKey = "LIMB_LEFT_ARM", parts = { "LeftUpperArm", "LeftLowerArm", "LeftHand", "Left Arm" } },
			RightArm = { joint = "RightShoulder", nameKey = "LIMB_RIGHT_ARM", parts = { "RightUpperArm", "RightLowerArm", "RightHand", "Right Arm" } },
			LeftLeg = { joint = "LeftHip", nameKey = "LIMB_LEFT_LEG", parts = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "Left Leg" } },
			RightLeg = { joint = "RightHip", nameKey = "LIMB_RIGHT_LEG", parts = { "RightUpperLeg", "RightLowerLeg", "RightFoot", "Right Leg" } },
		},
	},

	-- 6) Slow motion: once per run, when the ragdoll beats your top speed, the game looks
	-- Lookahead seconds down your flight path. If it ends in a hard hit, time slows until the
	-- hit and for After seconds more, then speeds back up. Never longer than MaxTime in total.
	SlowMo = {
		MinLevel = 8, -- player level needed (test mode skips it)
		Scale = 0.25, -- speed of time while slowed
		MinSpeed = 80, -- studs/s needed (so tiny tumbles never trigger it)
		Lookahead = 0.5, -- seconds of flight path checked (so at most Lookahead / Scale real seconds before the hit)
		Steps = 12, -- ray segments along that path
		MinImpactSpeed = 50, -- speed into the surface (studs/s) that counts as an impact, not a slide
		After = 3, -- seconds after the hit
		MaxTime = 6, -- seconds, the whole event
		EaseIn = 0.2, -- seconds to slow down
		EaseOut = 0.45, -- seconds to get back to full speed
		MissGrace = 0.6, -- if the predicted hit doesn't come, count it this long after the predicted time
		Fov = -8, -- camera zooms in a little while slowed
		Tint = Color3.fromRGB(215, 230, 255),
		Saturation = -0.25,
	},

	-- Bass thump under every body hit (Feedback, hook BassImpact; not the empty bike): its volume follows the hit's speed
	-- change, from Volume[1] at MinSpeed (or less) to Volume[2] at FullAt studs/s. Curve < 1 makes
	-- mid-sized hits louder than a straight line would. Hits in the same moment (several limbs at
	-- once) play one thump at the loudest of their volumes, at most one every Cooldown seconds.
	-- Sliding along the ground doesn't count as a hit.
	Bass = { MinSpeed = 30, FullAt = 1000, Volume = { 0.1, 1 }, Curve = 0.6, Cooldown = 0.06 },

	-- Spin whooshes (Feedback/SpinWhoosh): while the ragdoll spins faster than MinRate (radians/s,
	-- slow motion taken out; 6.3 = one turn a second) a whoosh plays every TurnsPerWhoosh turns, so
	-- faster spins whoosh more often (never closer than MinGap seconds). Volume follows the spin
	-- straight from 0 (still) to 1 at FullVolumeTurns turns a second. Pitch rises from MinRate to
	-- FullRate. Response = how fast the measured spin follows the body (filters out jitter).
	-- Ragdoll steering caps the spin at Config/Bike Glide.MaxSpin (20 rad/s, about 3.2 turns a
	-- second) x air control, so FullRate = 20.
	Spin = { MinRate = 6, FullRate = 20, TurnsPerWhoosh = 1, MinGap = 0.15, FullVolumeTurns = 10, Pitch = { 0.9, 1.35 }, Response = 10 },

	-- Rushing wind loop (Feedback/Wind): silent below MinSpeed, full at FullSpeed (real studs/s).
	Wind = {
		MinSpeed = 25,
		FullSpeed = 260,
		MaxVolume = 0.55,
		Pitch = { 0.7, 1.35 }, -- at MinSpeed and FullSpeed
		Response = 6, -- how fast the volume follows the speed (higher = snappier)
	},
}
