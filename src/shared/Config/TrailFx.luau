-- Particle trails: what each trail in Config/Cosmetics looks like on the bike. World/TrailFxBuilder
-- builds one ParticleEmitter per layer (each on its own Attachment behind the rear wheel) and the
-- trail's PointLight; Controllers/TrailFxDriver scales their Rate with the bike's speed on each client.
-- A trail with no entry here keeps the plain ribbon (Trail) from Config/Cosmetics; ribbon = true
-- keeps that ribbon as well as the particles (tron line, neon ribbon, rainbow: the ribbon IS the look).
--
-- Layer fields (all optional except texture):
--   texture   key in IMAGES                    flip     { mode, fps } plays a 4x4 flipbook (Loop starts at a random frame)
--   at        "hub" (behind the axle) / "ground" (where the tyre meets the ground)
--   offset    studs from that point (bike space, +Z = backwards, +Y = up)
--   pitch     degrees the emitter is tilted up from straight back (90 = straight up)
--   rate      particles per second at FullSpeed (x MaxBoost above it, x idle when stopped)
--   idle      share of rate while stopped (default 0)     ground   true = only while the tyre is on the ground
--   life      { min, max } s    speed { min, max } studs/s    spread { x, y } degrees
--   size / transparency / squash  number, or { {time, value}, ... } keypoints (squash < 0 stretches a streak along its motion)
--   color     Color3, or { {time, Color3}, ... }
--   accel     Vector3 studs/s^2 (world)        drag  per second        inherit  share of the bike's velocity
--   rot       { min, max } start degrees       spin  { min, max } degrees/s
--   light     LightEmission (0 solid .. 1 glowing; 1 washes out against a bright sky, so daytime layers stay lower)     bright  Brightness     shade  LightInfluence (default 0 when light > 0)
--   along     true = VelocityParallel: the image's WIDTH lies along the motion (use the *_side sprites), locked = moves with the bike, z = ZOffset
-- light (per trail): PointLight { color, brightness, range, flicker = share it jitters by } at "ground"/"hub".
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local GRAVITY = Vector3.new(0, -70, 0)

return {
	-- Speed (studs/s) at which a layer emits its full rate; above it the rate keeps growing up to MaxBoost x,
	-- so the gaps between particles stay small at high speed.
	FullSpeed = 45,
	MaxBoost = 3,
	MinSpeed = 2, -- slower than this counts as stopped
	GroundReach = 2.2, -- studs below the tyre that still count as on the ground

	-- 4x4 flipbooks from the project folder vfx/flipbooks, and single sprites from tools/trail_particles.py
	-- (vfx/particles). Uploaded to the owner's account (Open Cloud), all approved.
	IMAGES = {
		smoke = "rbxassetid://112438934271722",
		dust = "rbxassetid://114901348549442",
		wind = "rbxassetid://118789352828783",
		lightning = "rbxassetid://131448195204500",
		dark_matter = "rbxassetid://91987478372460",
		bloody_spray = "rbxassetid://95368182334724",
		skull_tumble = "rbxassetid://89272168951112",
		bone_tumble = "rbxassetid://130044828685098",
		acid_spray = "rbxassetid://131368035104018",
		cherry_blossom = "rbxassetid://103131923222666",
		rainbow = "rbxassetid://71946669466685",
		ribbon = "rbxassetid://80414182713929",
		flame = "rbxassetid://102527593480229", -- flame_side_4x4
		spark = "rbxassetid://113956750595601", -- spark_side
		glow = "rbxassetid://138252295356425",
		star = "rbxassetid://82174688966926",
		drop = "rbxassetid://128502229100333", -- drop_side
		bubble = "rbxassetid://107227357909817",
		pixel = "rbxassetid://127356779614500",
	},

	trails = {
		smoke = {
			layers = {
				{ -- big rolling puffs
					texture = "smoke", flip = { mode = "OneShot" }, at = "hub", pitch = 15, rate = 14, idle = 0.25,
					life = { 1.1, 1.6 }, speed = { 3, 6 }, spread = { 20, 15 }, size = { { 0, 1.6 }, { 1, 5.5 } },
					transparency = { { 0, 0.15 }, { 0.7, 0.3 }, { 1, 1 } }, color = rgb(225, 225, 232),
					accel = Vector3.new(0, 3, 0), drag = 1.2, rot = { -180, 180 }, spin = { -40, 40 },
				},
				{ -- small fast puffs straight off the tyre
					texture = "smoke", flip = { mode = "OneShot" }, at = "ground", pitch = 10, rate = 10, ground = true,
					life = { 0.5, 0.8 }, speed = { 6, 10 }, spread = { 25, 10 }, size = { { 0, 0.8 }, { 1, 2.4 } },
					transparency = { { 0, 0.2 }, { 1, 1 } }, color = rgb(245, 245, 250), drag = 2, rot = { -180, 180 }, spin = { -90, 90 },
				},
			},
		},

		dust = {
			layers = {
				{ -- dust clouds kicked up behind the tyre
					texture = "dust", flip = { mode = "OneShot" }, at = "ground", pitch = 20, rate = 16, ground = true,
					life = { 0.7, 1.0 }, speed = { 6, 12 }, spread = { 30, 15 }, size = { { 0, 1.4 }, { 1, 3.6 } },
					transparency = { { 0, 0 }, { 0.75, 0.2 }, { 1, 1 } }, accel = Vector3.new(0, -4, 0), drag = 2,
					rot = { -30, 30 }, spin = { -30, 30 },
				},
				{ -- pebbles flicked off the knobblies
					texture = "pixel", at = "ground", pitch = 35, rate = 18, ground = true,
					life = { 0.4, 0.7 }, speed = { 14, 22 }, spread = { 25, 20 }, size = { { 0, 0.22 }, { 1, 0.18 } },
					color = rgb(150, 115, 75), accel = GRAVITY, rot = { -180, 180 }, spin = { -360, 360 },
				},
			},
		},

		wind = {
			layers = {
				{ -- cartoon swooshes curling off the back
					texture = "wind", flip = { mode = "OneShot" }, at = "hub", offset = Vector3.new(0, 1.2, 0), rate = 9,
					life = { 0.45, 0.65 }, speed = { 2, 4 }, spread = { 35, 35 }, size = { { 0, 2.6 }, { 1, 3.6 } },
					transparency = { { 0, 0.1 }, { 1, 0.6 } }, light = 0.5, rot = { -20, 20 },
				},
				{ -- thin air streaks
					texture = "spark", at = "hub", offset = Vector3.new(0, 1.4, 0), rate = 26, along = true,
					life = { 0.2, 0.35 }, speed = { 30, 42 }, spread = { 25, 25 }, size = 0.16, squash = -2.6,
					transparency = { { 0, 0.4 }, { 1, 1 } }, light = 0.6,
				},
			},
		},

		fire = { -- jet afterburner: a hot locked core, licking flame tongues, embers and dark smoke
			light = { color = rgb(255, 150, 50), brightness = 3, range = 14, flicker = 0.35, at = "hub" },
			layers = {
				{ -- nozzle glow
					texture = "glow", at = "hub", locked = true, rate = 25, idle = 0.6,
					life = { 0.08, 0.12 }, speed = { 0, 0 }, size = { { 0, 1.8 }, { 1, 1.4 } },
					color = rgb(255, 225, 160), light = 1, bright = 2, z = 1,
				},
				{ -- white-hot core cone, stuck to the bike
					texture = "flame", flip = { mode = "Loop", fps = 24 }, at = "hub", locked = true, along = true, rate = 70, idle = 0.5,
					life = { 0.14, 0.2 }, speed = { 20, 26 }, spread = { 3, 3 },
					size = { { 0, 0.7 }, { 0.3, 1.1 }, { 1, 0.3 } }, squash = { { 0, -0.6 }, { 1, -1.6 } },
					color = { { 0, rgb(255, 250, 215) }, { 0.35, rgb(255, 205, 85) }, { 1, rgb(255, 125, 35) } },
					transparency = { { 0, 0 }, { 0.8, 0.1 }, { 1, 1 } }, light = 0.6, bright = 2, z = 0.5,
				},
				{ -- flame tongues trailing out behind
					texture = "flame", flip = { mode = "Loop", fps = 20 }, at = "hub", along = true, rate = 45, idle = 0.3, inherit = 0.5,
					life = { 0.3, 0.45 }, speed = { 14, 20 }, spread = { 7, 7 },
					size = { { 0, 1.2 }, { 0.35, 2.3 }, { 1, 0.7 } }, squash = { { 0, -0.4 }, { 1, -1.4 } },
					color = { { 0, rgb(255, 170, 50) }, { 0.4, rgb(255, 90, 20) }, { 1, rgb(190, 30, 15) } },
					transparency = { { 0, 0.05 }, { 0.7, 0.25 }, { 1, 1 } }, light = 0.35, bright = 2,
				},
				{ -- embers
					texture = "star", at = "hub", rate = 16, idle = 0.2,
					life = { 0.5, 0.9 }, speed = { 8, 16 }, spread = { 25, 25 }, size = { { 0, 0.4 }, { 1, 0 } },
					color = { { 0, rgb(255, 240, 140) }, { 1, rgb(255, 120, 30) } }, accel = Vector3.new(0, 5, 0), drag = 2,
					rot = { -180, 180 }, spin = { -200, 200 }, light = 1, bright = 2,
				},
				{ -- dark smoke left behind (like the reference's cartoon fireball)
					texture = "smoke", flip = { mode = "OneShot" }, at = "hub", offset = Vector3.new(0, 0, 2.5), rate = 7,
					life = { 0.9, 1.3 }, speed = { 3, 6 }, spread = { 20, 20 }, size = { { 0, 1.4 }, { 1, 4 } },
					color = rgb(70, 62, 60), transparency = { { 0, 0.35 }, { 1, 1 } }, accel = Vector3.new(0, 4, 0), drag = 1.2,
					rot = { -180, 180 }, spin = { -40, 40 }, shade = 1,
				},
			},
		},

		cherry_blossom = {
			layers = {
				{ -- petals tumbling away and drifting down
					texture = "cherry_blossom", flip = { mode = "Loop", fps = 14 }, at = "hub", offset = Vector3.new(0, 0.8, 0), rate = 16, idle = 0.2,
					life = { 1.8, 2.6 }, speed = { 3, 7 }, spread = { 55, 55 }, size = { { 0, 0 }, { 0.1, 0.7 }, { 0.85, 0.6 }, { 1, 0 } },
					accel = Vector3.new(0, -2.5, 0), drag = 1, rot = { -180, 180 }, spin = { -140, 140 },
				},
				{ -- pink sparkles
					texture = "star", at = "hub", offset = Vector3.new(0, 0.8, 0), rate = 6,
					life = { 0.5, 0.9 }, speed = { 1, 3 }, spread = { 60, 60 }, size = { { 0, 0 }, { 0.3, 0.45 }, { 1, 0 } },
					color = rgb(255, 170, 210), light = 0.7, rot = { -180, 180 }, spin = { -90, 90 },
				},
			},
		},

		ocean = { -- a rooster tail of water off the back wheel
			layers = {
				{ -- droplets
					texture = "drop", at = "ground", pitch = 40, rate = 55, ground = true, along = true,
					life = { 0.5, 0.8 }, speed = { 14, 24 }, spread = { 18, 14 }, size = { { 0, 0.35 }, { 1, 0.25 } },
					color = rgb(120, 205, 255), accel = GRAVITY, light = 0.15,
				},
				{ -- spray mist
					texture = "glow", at = "ground", pitch = 25, rate = 18, ground = true,
					life = { 0.4, 0.6 }, speed = { 4, 8 }, spread = { 25, 20 }, size = { { 0, 1.4 }, { 1, 3 } },
					color = rgb(200, 235, 255), transparency = { { 0, 0.5 }, { 1, 1 } }, light = 0.3, drag = 2,
				},
			},
		},

		sparks = { -- an angle grinder on the tarmac: fast glowing streaks with gravity, a hot flash, orange light
			light = { color = rgb(255, 160, 60), brightness = 4, range = 12, flicker = 0.6, at = "ground" },
			layers = {
				{ -- the streaks
					texture = "spark", at = "ground", pitch = 22, rate = 130, idle = 0, along = true, inherit = 0.15,
					life = { 0.25, 0.55 }, speed = { 35, 60 }, spread = { 22, 28 }, size = { { 0, 0.3 }, { 1, 0.12 } },
					squash = { { 0, -2.4 }, { 1, -1.4 } },
					color = { { 0, rgb(255, 245, 190) }, { 0.2, rgb(255, 200, 80) }, { 1, rgb(255, 100, 20) } },
					accel = Vector3.new(0, -90, 0), drag = 1.2, light = 0.5, bright = 3, z = 0.5,
				},
				{ -- a few slower, fatter sparks that hang around
					texture = "spark", at = "ground", pitch = 35, rate = 30, along = true,
					life = { 0.5, 0.9 }, speed = { 18, 30 }, spread = { 30, 30 }, size = { { 0, 0.22 }, { 1, 0.08 } },
					squash = -1.2, color = { { 0, rgb(255, 230, 140) }, { 1, rgb(255, 90, 20) } },
					accel = Vector3.new(0, -60, 0), drag = 0.6, light = 0.5, bright = 3,
				},
				{ -- glowing spark heads, so the spray still reads when it flies straight at the camera
					texture = "glow", at = "ground", pitch = 22, rate = 60,
					life = { 0.25, 0.5 }, speed = { 35, 60 }, spread = { 22, 28 }, size = { { 0, 0.35 }, { 1, 0.1 } },
					color = { { 0, rgb(255, 240, 170) }, { 1, rgb(255, 110, 30) } },
					accel = Vector3.new(0, -90, 0), drag = 1.2, light = 0.8, bright = 3,
				},
				{ -- hot flash where the metal meets the ground
					texture = "glow", at = "ground", locked = true, rate = 35, idle = 0,
					life = { 0.05, 0.1 }, speed = { 0, 0 }, size = { 1.4, 2.4 },
					color = rgb(255, 210, 130), light = 1, bright = 3, z = 1,
				},
			},
		},

		bloody_spray = {
			layers = {
				{ -- cartoon splat puffs
					texture = "bloody_spray", flip = { mode = "OneShot" }, at = "ground", pitch = 20, rate = 12, ground = true,
					life = { 0.4, 0.6 }, speed = { 5, 9 }, spread = { 25, 15 }, size = { { 0, 1.6 }, { 1, 2.6 } }, rot = { -20, 20 },
				},
				{ -- droplets
					texture = "drop", at = "ground", pitch = 35, rate = 35, ground = true, along = true,
					life = { 0.45, 0.75 }, speed = { 12, 22 }, spread = { 22, 18 }, size = { { 0, 0.38 }, { 1, 0.28 } },
					color = rgb(200, 20, 35), accel = GRAVITY,
				},
			},
		},

		toxic = {
			light = { color = rgb(130, 255, 60), brightness = 2, range = 10, flicker = 0.15, at = "hub" },
			layers = {
				{ -- acid spray bursts
					texture = "acid_spray", flip = { mode = "OneShot" }, at = "hub", rate = 12, idle = 0.2,
					life = { 0.45, 0.65 }, speed = { 5, 9 }, spread = { 20, 20 }, size = { { 0, 1.6 }, { 1, 2.8 } },
					light = 0.6, rot = { -25, 25 },
				},
				{ -- glowing bubbles that float up and pop
					texture = "bubble", at = "hub", rate = 14, idle = 0.4,
					life = { 0.8, 1.4 }, speed = { 3, 6 }, spread = { 40, 40 }, size = { { 0, 0.2 }, { 0.9, 0.6 }, { 1, 0.9 } },
					transparency = { { 0, 0.1 }, { 0.88, 0.1 }, { 1, 1 } }, color = rgb(150, 255, 70),
					accel = Vector3.new(0, 4, 0), drag = 1, light = 0.7,
				},
				{ -- drips
					texture = "drop", at = "hub", pitch = -20, rate = 20, along = true,
					life = { 0.4, 0.7 }, speed = { 4, 8 }, spread = { 20, 20 }, size = { { 0, 0.3 }, { 1, 0.22 } },
					color = rgb(140, 255, 60), accel = GRAVITY, light = 0.8,
				},
			},
		},

		bones_skulls = {
			layers = {
				{ -- tumbling skulls
					texture = "skull_tumble", flip = { mode = "Loop", fps = 16 }, at = "hub", offset = Vector3.new(0, 0.6, 0), pitch = 35, rate = 4, idle = 0.1,
					life = { 0.9, 1.3 }, speed = { 10, 16 }, spread = { 30, 25 }, size = { { 0, 0.6 }, { 0.15, 1.2 }, { 1, 1.1 } },
					accel = Vector3.new(0, -45, 0), rot = { -30, 30 },
				},
				{ -- tumbling bones
					texture = "bone_tumble", flip = { mode = "Loop", fps = 16 }, at = "hub", offset = Vector3.new(0, 0.6, 0), pitch = 35, rate = 7, idle = 0.1,
					life = { 0.9, 1.3 }, speed = { 10, 18 }, spread = { 35, 30 }, size = { { 0, 0.5 }, { 0.15, 1.0 }, { 1, 0.9 } },
					accel = Vector3.new(0, -45, 0), rot = { -180, 180 },
				},
			},
		},

		lightning = {
			light = { color = rgb(140, 220, 255), brightness = 4, range = 14, flicker = 0.9, at = "hub" },
			layers = {
				{ -- bolts crackling round the back wheel
					texture = "lightning", flip = { mode = "Random", fps = 20 }, at = "hub", locked = true, rate = 22, idle = 0.5,
					life = { 0.1, 0.18 }, speed = { 0, 0 }, size = { 2.4, 3.6 }, rot = { -180, 180 },
					color = rgb(170, 230, 255), light = 1, bright = 2, z = 0.5,
				},
				{ -- bolts left hanging behind
					texture = "lightning", flip = { mode = "Random", fps = 20 }, at = "hub", rate = 12,
					life = { 0.2, 0.3 }, speed = { 1, 3 }, spread = { 20, 20 }, size = { 2.6, 3.4 }, rot = { 70, 110 },
					transparency = { { 0, 0 }, { 1, 1 } }, color = rgb(120, 200, 255), light = 1, bright = 2,
				},
				{ -- electric sparks
					texture = "spark", at = "hub", rate = 40, along = true,
					life = { 0.15, 0.3 }, speed = { 20, 35 }, spread = { 180, 180 }, size = { { 0, 0.18 }, { 1, 0.05 } }, squash = -1.6,
					color = { { 0, rgb(255, 255, 255) }, { 1, rgb(90, 190, 255) } }, drag = 4, light = 1, bright = 3,
				},
			},
		},

		tron_line = {
			ribbon = true,
			light = { color = rgb(60, 230, 255), brightness = 2, range = 10, flicker = 0.05, at = "hub" },
			layers = {
				{ -- glowing data bits peeling off the light wall
					texture = "pixel", at = "hub", rate = 22,
					life = { 0.6, 1.0 }, speed = { 1, 3 }, spread = { 35, 35 }, size = { { 0, 0.35 }, { 1, 0 } },
					color = rgb(90, 240, 255), drag = 2, light = 1, bright = 2,
				},
			},
		},

		ribbon = {
			ribbon = true,
			layers = {
				{ -- neon swooshes
					texture = "ribbon", flip = { mode = "OneShot" }, at = "hub", offset = Vector3.new(0, 0.8, 0), rate = 6,
					life = { 0.5, 0.7 }, speed = { 2, 4 }, spread = { 40, 40 }, size = { 2.2, 3 }, rot = { -40, 40 }, light = 1,
				},
				{ -- sparkles
					texture = "star", at = "hub", offset = Vector3.new(0, 0.8, 0), rate = 14,
					life = { 0.4, 0.8 }, speed = { 2, 5 }, spread = { 50, 50 }, size = { { 0, 0 }, { 0.3, 0.5 }, { 1, 0 } },
					color = { { 0, rgb(255, 90, 220) }, { 0.5, rgb(120, 140, 255) }, { 1, rgb(80, 240, 255) } },
					rot = { -180, 180 }, spin = { -120, 120 }, light = 1, bright = 2,
				},
			},
		},

		rainbow = {
			ribbon = true,
			layers = {
				{ -- little rainbows popping out
					texture = "rainbow", flip = { mode = "OneShot" }, at = "hub", offset = Vector3.new(0, 1, 0), rate = 3,
					life = { 1.0, 1.3 }, speed = { 2, 4 }, spread = { 30, 30 }, size = { 2.4, 3.2 },
					accel = Vector3.new(0, 2, 0), light = 0.4,
				},
				{ -- rainbow stars
					texture = "star", at = "hub", offset = Vector3.new(0, 0.8, 0), rate = 16,
					life = { 0.6, 1.0 }, speed = { 3, 6 }, spread = { 50, 50 }, size = { { 0, 0 }, { 0.2, 0.55 }, { 1, 0 } },
					color = {
						{ 0, rgb(255, 70, 70) }, { 0.2, rgb(255, 170, 40) }, { 0.4, rgb(255, 240, 60) },
						{ 0.6, rgb(80, 230, 90) }, { 0.8, rgb(70, 160, 255) }, { 1, rgb(190, 90, 255) },
					},
					rot = { -180, 180 }, spin = { -150, 150 }, drag = 1, light = 1, bright = 2,
				},
			},
		},

		dark_matter = {
			light = { color = rgb(170, 80, 255), brightness = 2.5, range = 12, flicker = 0.25, at = "hub" },
			layers = {
				{ -- a black void at the core (drawn solid, so it darkens what's behind)
					texture = "glow", at = "hub", locked = true, rate = 10, idle = 1,
					life = { 0.35, 0.5 }, speed = { 0, 0 }, size = { { 0, 2.6 }, { 1, 2.2 } },
					color = rgb(10, 0, 20), transparency = { { 0, 0.3 }, { 1, 1 } }, light = 0, shade = 0, z = -0.5,
				},
				{ -- swirling void orbs that collapse
					texture = "dark_matter", flip = { mode = "Loop", fps = 20 }, at = "hub", rate = 8, idle = 0.4,
					life = { 0.9, 1.3 }, speed = { 2, 5 }, spread = { 40, 40 }, size = { { 0, 1.2 }, { 0.6, 2.6 }, { 1, 0 } },
					rot = { -180, 180 }, spin = { -120, -50 }, light = 0.5,
				},
				{ -- purple wisps
					texture = "glow", at = "hub", rate = 22, idle = 0.4,
					life = { 0.4, 0.7 }, speed = { 6, 10 }, spread = { 180, 180 }, size = { { 0, 0.9 }, { 1, 0 } },
					color = { { 0, rgb(230, 170, 255) }, { 1, rgb(120, 40, 255) } }, drag = 5, light = 1, bright = 2,
				},
			},
		},
	},
}
