-- Particle trails: what each trail in Config/Cosmetics looks like on the bike. World/TrailFxBuilder
-- builds one ParticleEmitter per layer (each on its own Attachment behind the rear wheel) and the
-- trail's PointLight; Controllers/TrailFxDriver runs them on each client.
-- A trail with no entry here keeps the plain ribbon (Trail) from Config/Cosmetics; ribbon = true
-- keeps that ribbon as well as the particles (tron line, neon ribbon, rainbow: the ribbon IS the look).
--
-- Two kinds of layer:
--   path layers (path = spacing in studs) draw the bike's route: the driver drops one particle every
--     `path` studs along the way the emitter moved, and they stay there (speed about 0, no inherit), so
--     a flip leaves a spiral in the sky. Every trail has at least one; they run in the air too.
--   spray layers (rate) throw particles off the bike: Rate = rate x speed / FullSpeed (up to MaxBoost x).
-- Nothing emits below Gate studs/s: a trail only shows once the bike is properly moving.
--
-- Layer fields (all optional except texture, and path or rate):
--   texture   key in IMAGES                    flip     { mode, fps } plays a 4x4 flipbook (Loop starts at a random frame)
--   at        "hub" (behind the axle) / "ground" (where the tyre meets the ground)
--   offset    studs from that point (bike space, +Z = backwards, +Y = up)
--   pitch     degrees the emitter is tilted up from straight back (90 = straight up)
--   path      studs between particles dropped along the bike's path (a path layer)
--   rate      particles per second at FullSpeed (a spray layer)   ground   true = only while the tyre is on the ground
--   life      { min, max } s    speed { min, max } studs/s (path layers default 0)    spread { x, y } degrees
--   size / transparency / squash  number, or { {time, value}, ... } keypoints (squash < 0 stretches a streak along its motion)
--   color     Color3, or { {time, Color3}, ... }
--   accel     Vector3 studs/s^2 (world)        drag  per second        inherit  share of the bike's velocity
--   rot       { min, max } start degrees       spin  { min, max } degrees/s
--   light     LightEmission (0 solid .. 1 glowing; 1 washes out against a bright sky, so daytime layers stay lower)     bright  Brightness
--   shade     LightInfluence (default 0 when light > 0, else 1; 0 = the same colour in sun and shadow)
--   along     true = VelocityParallel: the image's WIDTH lies along the motion (use the *_side sprites), locked = moves with the bike, z = ZOffset
-- light (per trail): PointLight { color, brightness, range, flicker = share it jitters by } at "ground"/"hub".
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local GRAVITY = Vector3.new(0, -70, 0)
local FALL = Vector3.new(0, -45, 0) -- drops falling off the path: slower than real gravity, so the curtain hangs a moment
local ALL_ROUND = { 180, 180 }
local POP = { { 0, 0 }, { 0.08, 1 }, { 0.85, 0.9 }, { 1, 0 } } -- grows in, holds, shrinks away (x a size below)

local function scaled(keys, by)
	local out = {}
	for i, key in keys do
		out[i] = { key[1], key[2] * by }
	end
	return out
end

local RAINBOW = {
	{ 0, rgb(255, 70, 70) }, { 0.2, rgb(255, 170, 40) }, { 0.4, rgb(255, 240, 60) },
	{ 0.6, rgb(80, 230, 90) }, { 0.8, rgb(70, 160, 255) }, { 1, rgb(190, 90, 255) },
}

return {
	-- Speed (studs/s) at which a spray layer emits its full rate; above it the rate keeps growing up to
	-- MaxBoost x, so the gaps between particles stay small at high speed.
	FullSpeed = 45,
	MaxBoost = 3,
	Gate = 20, -- studs/s: no trail at all below this (it shows once the bike is properly moving)
	GateOff = 15, -- once showing, it stays until the bike drops below this (no flicker round the gate)
	FadeIn = 32, -- spray layers fade in from GateOff to this
	PathMaxPerFrame = 8, -- most particles a path layer drops in one frame (faster: they spread out)
	PathJump = 60, -- studs moved in one frame that count as a teleport (no line drawn across it)
	PathRange = 350, -- other players' paths aren't drawn further than this from the camera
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
				{ -- the path: a thick smoke line that hangs, spreads and rises
					texture = "smoke", flip = { mode = "OneShot" }, at = "hub", path = 1.1,
					life = { 1.7, 2.2 }, speed = { 0, 0.6 }, spread = ALL_ROUND, size = { { 0, 1.8 }, { 1, 5 } },
					transparency = { { 0, 0 }, { 0.6, 0.25 }, { 1, 1 } }, color = rgb(235, 235, 240),
					accel = Vector3.new(0, 1.2, 0), rot = { -180, 180 }, spin = { -30, 30 },
				},
				{ -- big rolling puffs
					texture = "smoke", flip = { mode = "OneShot" }, at = "hub", pitch = 15, rate = 18,
					life = { 1.1, 1.6 }, speed = { 3, 6 }, spread = { 20, 15 }, size = { { 0, 1.8 }, { 1, 5.5 } },
					transparency = { { 0, 0.1 }, { 0.7, 0.3 }, { 1, 1 } }, color = rgb(225, 225, 232),
					accel = Vector3.new(0, 3, 0), drag = 1.2, rot = { -180, 180 }, spin = { -40, 40 },
				},
				{ -- small fast puffs straight off the tyre
					texture = "smoke", flip = { mode = "OneShot" }, at = "ground", pitch = 10, rate = 12, ground = true,
					life = { 0.5, 0.8 }, speed = { 6, 10 }, spread = { 25, 10 }, size = { { 0, 0.9 }, { 1, 2.6 } },
					transparency = { { 0, 0.15 }, { 1, 1 } }, color = rgb(245, 245, 250), drag = 2, rot = { -180, 180 }, spin = { -90, 90 },
				},
			},
		},

		dust = {
			layers = {
				{ -- the path: a line of dust clouds
					texture = "dust", flip = { mode = "OneShot" }, at = "hub", path = 1.1,
					life = { 1.3, 1.7 }, speed = { 0, 0.5 }, spread = ALL_ROUND, size = { { 0, 2.2 }, { 1, 4.5 } },
					transparency = { { 0, 0 }, { 0.7, 0.2 }, { 1, 1 } }, accel = Vector3.new(0, -0.8, 0),
					rot = { -40, 40 }, spin = { -20, 20 },
				},
				{ -- dust clouds kicked up behind the tyre
					texture = "dust", flip = { mode = "OneShot" }, at = "ground", pitch = 20, rate = 22, ground = true,
					life = { 0.7, 1.0 }, speed = { 6, 12 }, spread = { 30, 15 }, size = { { 0, 1.6 }, { 1, 4 } },
					transparency = { { 0, 0 }, { 0.75, 0.2 }, { 1, 1 } }, accel = Vector3.new(0, -4, 0), drag = 2,
					rot = { -30, 30 }, spin = { -30, 30 },
				},
				{ -- pebbles flicked off the knobblies
					texture = "pixel", at = "ground", pitch = 35, rate = 22, ground = true,
					life = { 0.4, 0.7 }, speed = { 14, 22 }, spread = { 25, 20 }, size = { { 0, 0.26 }, { 1, 0.2 } },
					color = rgb(150, 115, 75), accel = GRAVITY, rot = { -180, 180 }, spin = { -360, 360 },
				},
			},
		},

		wind = {
			layers = {
				{ -- the path: a pale streak of moving air
					texture = "glow", at = "hub", offset = Vector3.new(0, 0.6, 0), path = 0.5,
					life = { 1.0, 1.3 }, size = { { 0, 2 }, { 1, 0.5 } }, color = rgb(205, 240, 255),
					transparency = { { 0, 0.2 }, { 1, 1 } }, light = 0.45, bright = 1.5,
				},
				{ -- cartoon swooshes left curling along the path
					texture = "wind", flip = { mode = "OneShot" }, at = "hub", offset = Vector3.new(0, 0.6, 0), path = 3.5,
					life = { 0.6, 0.8 }, size = { { 0, 2.8 }, { 1, 3.8 } }, rot = { -30, 30 },
					transparency = { { 0, 0.05 }, { 1, 0.7 } }, light = 0.5,
				},
				{ -- swooshes curling off the back
					texture = "wind", flip = { mode = "OneShot" }, at = "hub", offset = Vector3.new(0, 1.2, 0), rate = 12,
					life = { 0.45, 0.65 }, speed = { 2, 4 }, spread = { 35, 35 }, size = { { 0, 2.6 }, { 1, 3.6 } },
					transparency = { { 0, 0.1 }, { 1, 0.6 } }, light = 0.5, rot = { -20, 20 },
				},
				{ -- thin air streaks
					texture = "spark", at = "hub", offset = Vector3.new(0, 1.4, 0), rate = 26, along = true,
					life = { 0.2, 0.35 }, speed = { 30, 42 }, spread = { 25, 25 }, size = 0.18, squash = -2.6,
					transparency = { { 0, 0.3 }, { 1, 1 } }, light = 0.6,
				},
			},
		},

		fire = { -- jet afterburner: a hot locked core, licking flame tongues, embers and dark smoke
			light = { color = rgb(255, 150, 50), brightness = 3, range = 14, flicker = 0.35, at = "hub" },
			layers = {
				{ -- the path: a burning line of flames laid along the way the bike went
					texture = "flame", flip = { mode = "Loop", fps = 20 }, at = "hub", along = true, path = 0.7,
					life = { 0.55, 0.8 }, speed = { 0.6, 1.2 }, spread = { 5, 5 },
					size = { { 0, 1.3 }, { 0.3, 1.6 }, { 1, 0.4 } }, squash = { { 0, -0.3 }, { 1, -0.8 } },
					color = { { 0, rgb(255, 200, 80) }, { 0.5, rgb(255, 110, 25) }, { 1, rgb(170, 30, 15) } },
					transparency = { { 0, 0.05 }, { 0.7, 0.2 }, { 1, 1 } }, light = 0.35, bright = 2,
				},
				{ -- ...and the smoke it leaves behind
					texture = "smoke", flip = { mode = "OneShot" }, at = "hub", path = 1.6,
					life = { 1.4, 1.9 }, speed = { 0, 0.5 }, spread = ALL_ROUND, size = { { 0, 1.4 }, { 1, 3.8 } },
					color = rgb(70, 62, 60), transparency = { { 0, 0.4 }, { 1, 1 } }, accel = Vector3.new(0, 2, 0),
					rot = { -180, 180 }, spin = { -30, 30 }, shade = 1,
				},
				{ -- nozzle glow
					texture = "glow", at = "hub", locked = true, rate = 25,
					life = { 0.08, 0.12 }, speed = { 0, 0 }, size = { { 0, 1.8 }, { 1, 1.4 } },
					color = rgb(255, 225, 160), light = 1, bright = 2, z = 1,
				},
				{ -- white-hot core cone, stuck to the bike
					texture = "flame", flip = { mode = "Loop", fps = 24 }, at = "hub", locked = true, along = true, rate = 70,
					life = { 0.14, 0.2 }, speed = { 20, 26 }, spread = { 3, 3 },
					size = { { 0, 0.7 }, { 0.3, 1.1 }, { 1, 0.3 } }, squash = { { 0, -0.6 }, { 1, -1.6 } },
					color = { { 0, rgb(255, 250, 215) }, { 0.35, rgb(255, 205, 85) }, { 1, rgb(255, 125, 35) } },
					transparency = { { 0, 0 }, { 0.8, 0.1 }, { 1, 1 } }, light = 0.6, bright = 2, z = 0.5,
				},
				{ -- flame tongues trailing out behind
					texture = "flame", flip = { mode = "Loop", fps = 20 }, at = "hub", along = true, rate = 45, inherit = 0.5,
					life = { 0.3, 0.45 }, speed = { 14, 20 }, spread = { 7, 7 },
					size = { { 0, 1.2 }, { 0.35, 2.3 }, { 1, 0.7 } }, squash = { { 0, -0.4 }, { 1, -1.4 } },
					color = { { 0, rgb(255, 170, 50) }, { 0.4, rgb(255, 90, 20) }, { 1, rgb(190, 30, 15) } },
					transparency = { { 0, 0.05 }, { 0.7, 0.25 }, { 1, 1 } }, light = 0.35, bright = 2,
				},
				{ -- embers
					texture = "star", at = "hub", rate = 16,
					life = { 0.5, 0.9 }, speed = { 8, 16 }, spread = { 25, 25 }, size = { { 0, 0.4 }, { 1, 0 } },
					color = { { 0, rgb(255, 240, 140) }, { 1, rgb(255, 120, 30) } }, accel = Vector3.new(0, 5, 0), drag = 2,
					rot = { -180, 180 }, spin = { -200, 200 }, light = 1, bright = 2,
				},
			},
		},

		cherry_blossom = {
			layers = {
				{ -- the path: a soft pink line
					texture = "glow", at = "hub", offset = Vector3.new(0, 0.8, 0), path = 0.5,
					life = { 1.1, 1.4 }, size = { { 0, 2.2 }, { 1, 0.6 } }, color = rgb(255, 140, 195),
					transparency = { { 0, 0.15 }, { 1, 1 } }, light = 0.3, bright = 1.5,
				},
				{ -- petals left along the path, drifting slowly down
					texture = "cherry_blossom", flip = { mode = "Loop", fps = 12 }, at = "hub", offset = Vector3.new(0, 0.8, 0), path = 0.7,
					life = { 2.0, 2.6 }, speed = { 0, 1 }, spread = ALL_ROUND, size = scaled(POP, 1.2),
					accel = Vector3.new(0, -1.2, 0), drag = 0.5, rot = { -180, 180 }, spin = { -120, 120 }, shade = 0,
				},
				{ -- petals tumbling away and drifting down
					texture = "cherry_blossom", flip = { mode = "Loop", fps = 14 }, at = "hub", offset = Vector3.new(0, 0.8, 0), rate = 40,
					life = { 1.8, 2.6 }, speed = { 4, 9 }, spread = { 55, 55 }, size = scaled(POP, 1.0),
					accel = Vector3.new(0, -2.5, 0), drag = 1, rot = { -180, 180 }, spin = { -140, 140 }, shade = 0,
				},
				{ -- pink sparkles
					texture = "star", at = "hub", offset = Vector3.new(0, 0.8, 0), rate = 14,
					life = { 0.5, 0.9 }, speed = { 1, 3 }, spread = { 60, 60 }, size = { { 0, 0 }, { 0.3, 0.6 }, { 1, 0 } },
					color = rgb(255, 170, 210), light = 0.6, rot = { -180, 180 }, spin = { -90, 90 },
				},
			},
		},

		ocean = { -- Waterfall: a stream of water along the path that pours off it like a curtain
			layers = {
				{ -- the path: a blue water line
					texture = "glow", at = "hub", path = 0.45,
					life = { 0.9, 1.2 }, size = { { 0, 2.3 }, { 1, 0.8 } }, color = rgb(60, 160, 255),
					transparency = { { 0, 0.05 }, { 0.6, 0.25 }, { 1, 1 } }, light = 0.15, shade = 0,
				},
				{ -- its white foamy core
					texture = "glow", at = "hub", path = 0.6,
					life = { 0.5, 0.7 }, size = { { 0, 1.1 }, { 1, 0.4 } }, color = rgb(230, 248, 255),
					transparency = { { 0, 0.15 }, { 1, 1 } }, light = 0.4,
				},
				{ -- drops pouring down off the path
					texture = "drop", at = "hub", along = true, path = 0.35,
					life = { 0.7, 1.0 }, speed = { 0.5, 2 }, spread = { 25, 25 }, size = { { 0, 0.5 }, { 1, 0.36 } },
					squash = { { 0, -0.5 }, { 1, -2 } }, color = rgb(100, 195, 255), accel = FALL,
					transparency = { { 0, 0 }, { 0.8, 0.1 }, { 1, 1 } }, light = 0.15, shade = 0,
				},
				{ -- a rooster tail of droplets off the back wheel
					texture = "drop", at = "ground", pitch = 40, rate = 100, ground = true, along = true,
					life = { 0.5, 0.8 }, speed = { 14, 24 }, spread = { 18, 14 }, size = { { 0, 0.45 }, { 1, 0.32 } },
					color = rgb(90, 190, 255), accel = GRAVITY, light = 0.15, shade = 0,
				},
				{ -- spray mist
					texture = "glow", at = "ground", pitch = 25, rate = 26, ground = true,
					life = { 0.4, 0.6 }, speed = { 4, 8 }, spread = { 25, 20 }, size = { { 0, 1.6 }, { 1, 3.2 } },
					color = rgb(200, 235, 255), transparency = { { 0, 0.35 }, { 1, 1 } }, light = 0.3, drag = 2,
				},
			},
		},

		sparks = { -- an angle grinder on the tarmac: fast glowing streaks with gravity, a hot flash, orange light
			light = { color = rgb(255, 160, 60), brightness = 4, range = 12, flicker = 0.6, at = "ground" },
			layers = {
				{ -- the path: a white-hot sparkler line, in the air too
					texture = "glow", at = "hub", path = 0.5,
					life = { 0.35, 0.55 }, size = { { 0, 1.0 }, { 1, 0.2 } },
					color = { { 0, rgb(255, 240, 170) }, { 1, rgb(255, 110, 30) } }, light = 0.8, bright = 3,
				},
				{ -- sparks spitting off that line
					texture = "spark", at = "hub", along = true, path = 0.6,
					life = { 0.25, 0.5 }, speed = { 6, 14 }, spread = ALL_ROUND, size = { { 0, 0.22 }, { 1, 0.06 } }, squash = -1.6,
					color = { { 0, rgb(255, 240, 170) }, { 1, rgb(255, 100, 20) } }, accel = Vector3.new(0, -60, 0), drag = 1,
					light = 0.6, bright = 3,
				},
				{ -- the streaks
					texture = "spark", at = "ground", pitch = 22, rate = 130, along = true, inherit = 0.15,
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
					texture = "glow", at = "ground", locked = true, rate = 35,
					life = { 0.05, 0.1 }, speed = { 0, 0 }, size = { 1.4, 2.4 },
					color = rgb(255, 210, 130), light = 1, bright = 3, z = 1,
				},
			},
		},

		bloody_spray = {
			layers = {
				{ -- the path: cartoon splats left hanging
					texture = "bloody_spray", flip = { mode = "OneShot" }, at = "hub", path = 1.2,
					life = { 0.9, 1.2 }, speed = { 0, 0.5 }, spread = ALL_ROUND, size = { { 0, 2.1 }, { 1, 3 } },
					rot = { -30, 30 }, shade = 0,
				},
				{ -- drips falling off the path
					texture = "drop", at = "hub", along = true, path = 0.6,
					life = { 0.6, 0.9 }, speed = { 0.5, 2 }, spread = { 25, 25 }, size = { { 0, 0.38 }, { 1, 0.28 } },
					squash = { { 0, -0.4 }, { 1, -1.6 } }, color = rgb(200, 20, 35), accel = FALL, shade = 0,
				},
				{ -- cartoon splat puffs off the tyre
					texture = "bloody_spray", flip = { mode = "OneShot" }, at = "ground", pitch = 20, rate = 18, ground = true,
					life = { 0.4, 0.6 }, speed = { 5, 9 }, spread = { 25, 15 }, size = { { 0, 1.8 }, { 1, 2.8 } }, rot = { -20, 20 }, shade = 0,
				},
				{ -- droplets
					texture = "drop", at = "ground", pitch = 35, rate = 55, ground = true, along = true,
					life = { 0.45, 0.75 }, speed = { 12, 22 }, spread = { 22, 18 }, size = { { 0, 0.42 }, { 1, 0.3 } },
					color = rgb(200, 20, 35), accel = GRAVITY, shade = 0,
				},
			},
		},

		toxic = {
			light = { color = rgb(130, 255, 60), brightness = 2, range = 10, flicker = 0.15, at = "hub" },
			layers = {
				{ -- the path: a glowing line of goo
					texture = "glow", at = "hub", path = 0.5,
					life = { 1.0, 1.3 }, size = { { 0, 2.2 }, { 1, 0.6 } }, color = rgb(120, 255, 60),
					transparency = { { 0, 0.1 }, { 1, 1 } }, light = 0.35, bright = 1.5,
				},
				{ -- bubbles left along the path, rising and popping
					texture = "bubble", at = "hub", path = 1.0,
					life = { 1.0, 1.6 }, speed = { 0.5, 1.5 }, spread = ALL_ROUND, size = { { 0, 0.3 }, { 0.9, 0.85 }, { 1, 1.1 } },
					transparency = { { 0, 0.05 }, { 0.88, 0.05 }, { 1, 1 } }, color = rgb(150, 255, 70),
					accel = Vector3.new(0, 3, 0), light = 0.6,
				},
				{ -- drips off the path
					texture = "drop", at = "hub", along = true, path = 0.9,
					life = { 0.6, 0.9 }, speed = { 0.5, 1.5 }, spread = { 25, 25 }, size = { { 0, 0.34 }, { 1, 0.26 } },
					squash = { { 0, -0.4 }, { 1, -1.6 } }, color = rgb(140, 255, 60), accel = FALL, light = 0.5,
				},
				{ -- acid spray bursts
					texture = "acid_spray", flip = { mode = "OneShot" }, at = "hub", rate = 16,
					life = { 0.45, 0.65 }, speed = { 5, 9 }, spread = { 20, 20 }, size = { { 0, 1.8 }, { 1, 3 } },
					light = 0.6, rot = { -25, 25 },
				},
				{ -- glowing bubbles that float up and pop
					texture = "bubble", at = "hub", rate = 18,
					life = { 0.8, 1.4 }, speed = { 3, 6 }, spread = { 40, 40 }, size = { { 0, 0.2 }, { 0.9, 0.7 }, { 1, 1 } },
					transparency = { { 0, 0.1 }, { 0.88, 0.1 }, { 1, 1 } }, color = rgb(150, 255, 70),
					accel = Vector3.new(0, 4, 0), drag = 1, light = 0.7,
				},
			},
		},

		bones_skulls = {
			layers = {
				{ -- the path: a pale line of bone dust
					texture = "smoke", flip = { mode = "OneShot" }, at = "hub", offset = Vector3.new(0, 0.6, 0), path = 1.0,
					life = { 1.0, 1.4 }, speed = { 0, 0.4 }, spread = ALL_ROUND, size = { { 0, 1.3 }, { 1, 3 } },
					color = rgb(230, 225, 240), transparency = { { 0, 0.15 }, { 1, 1 } }, rot = { -180, 180 },
				},
				{ -- bones hanging along the path, spinning
					texture = "bone_tumble", flip = { mode = "Loop", fps = 14 }, at = "hub", offset = Vector3.new(0, 0.6, 0), path = 1.6,
					life = { 1.6, 2.2 }, speed = { 0, 1 }, spread = ALL_ROUND, size = scaled(POP, 2),
					accel = Vector3.new(0, -2, 0), rot = { -180, 180 }, shade = 0,
				},
				{ -- ...and skulls
					texture = "skull_tumble", flip = { mode = "Loop", fps = 14 }, at = "hub", offset = Vector3.new(0, 0.6, 0), path = 3.5,
					life = { 1.6, 2.2 }, speed = { 0, 1 }, spread = ALL_ROUND, size = scaled(POP, 2.4),
					accel = Vector3.new(0, -2, 0), rot = { -30, 30 }, shade = 0,
				},
				{ -- tumbling skulls thrown off the back
					texture = "skull_tumble", flip = { mode = "Loop", fps = 16 }, at = "hub", offset = Vector3.new(0, 0.6, 0), pitch = 35, rate = 6,
					life = { 0.9, 1.3 }, speed = { 10, 16 }, spread = { 30, 25 }, size = { { 0, 0.6 }, { 0.15, 1.3 }, { 1, 1.2 } },
					accel = Vector3.new(0, -45, 0), rot = { -30, 30 }, shade = 0,
				},
				{ -- tumbling bones
					texture = "bone_tumble", flip = { mode = "Loop", fps = 16 }, at = "hub", offset = Vector3.new(0, 0.6, 0), pitch = 35, rate = 10,
					life = { 0.9, 1.3 }, speed = { 10, 18 }, spread = { 35, 30 }, size = { { 0, 0.5 }, { 0.15, 1.1 }, { 1, 1.0 } },
					accel = Vector3.new(0, -45, 0), rot = { -180, 180 }, shade = 0,
				},
			},
		},

		lightning = {
			light = { color = rgb(140, 220, 255), brightness = 4, range = 14, flicker = 0.9, at = "hub" },
			layers = {
				{ -- the path: a crackling electric line
					texture = "glow", at = "hub", path = 0.45,
					life = { 0.5, 0.8 }, size = { { 0, 1.4 }, { 1, 0.3 } },
					color = { { 0, rgb(235, 250, 255) }, { 1, rgb(90, 190, 255) } }, light = 0.85, bright = 2.5,
				},
				{ -- bolts flashing along it
					texture = "lightning", flip = { mode = "Random", fps = 20 }, at = "hub", path = 3,
					life = { 0.25, 0.4 }, size = { 2.6, 3.6 }, rot = { -180, 180 },
					transparency = { { 0, 0 }, { 1, 1 } }, color = rgb(150, 220, 255), light = 1, bright = 2,
				},
				{ -- bolts crackling round the back wheel
					texture = "lightning", flip = { mode = "Random", fps = 20 }, at = "hub", locked = true, rate = 22,
					life = { 0.1, 0.18 }, speed = { 0, 0 }, size = { 2.4, 3.6 }, rot = { -180, 180 },
					color = rgb(170, 230, 255), light = 1, bright = 2, z = 0.5,
				},
				{ -- electric sparks
					texture = "spark", at = "hub", rate = 40, along = true,
					life = { 0.15, 0.3 }, speed = { 20, 35 }, spread = { 180, 180 }, size = { { 0, 0.2 }, { 1, 0.05 } }, squash = -1.6,
					color = { { 0, rgb(255, 255, 255) }, { 1, rgb(90, 190, 255) } }, drag = 4, light = 1, bright = 3,
				},
			},
		},

		tron_line = {
			ribbon = true,
			light = { color = rgb(60, 230, 255), brightness = 2, range = 10, flicker = 0.05, at = "hub" },
			layers = {
				{ -- glowing data bits left along the light wall
					texture = "pixel", at = "hub", path = 0.9,
					life = { 1.2, 1.8 }, speed = { 0.5, 2 }, spread = ALL_ROUND, size = { { 0, 0.4 }, { 1, 0 } },
					color = rgb(90, 240, 255), drag = 2, light = 1, bright = 2,
				},
				{ -- data bits peeling off
					texture = "pixel", at = "hub", rate = 22,
					life = { 0.6, 1.0 }, speed = { 1, 3 }, spread = { 35, 35 }, size = { { 0, 0.35 }, { 1, 0 } },
					color = rgb(90, 240, 255), drag = 2, light = 1, bright = 2,
				},
			},
		},

		ribbon = {
			ribbon = true,
			layers = {
				{ -- sparkles left along the ribbon
					texture = "star", at = "hub", offset = Vector3.new(0, 0.8, 0), path = 0.8,
					life = { 1.0, 1.5 }, speed = { 0.5, 1.5 }, spread = ALL_ROUND, size = { { 0, 0 }, { 0.2, 0.7 }, { 1, 0 } },
					color = { { 0, rgb(255, 90, 220) }, { 0.5, rgb(120, 140, 255) }, { 1, rgb(80, 240, 255) } },
					rot = { -180, 180 }, spin = { -120, 120 }, light = 1, bright = 2,
				},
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
				{ -- rainbow stars left along the ribbon
					texture = "star", at = "hub", offset = Vector3.new(0, 0.8, 0), path = 0.7,
					life = { 1.0, 1.5 }, speed = { 0.5, 1.5 }, spread = ALL_ROUND, size = { { 0, 0 }, { 0.2, 0.7 }, { 1, 0 } },
					color = RAINBOW, rot = { -180, 180 }, spin = { -150, 150 }, light = 1, bright = 2,
				},
				{ -- little rainbows popping out
					texture = "rainbow", flip = { mode = "OneShot" }, at = "hub", offset = Vector3.new(0, 1, 0), rate = 3,
					life = { 1.0, 1.3 }, speed = { 2, 4 }, spread = { 30, 30 }, size = { 2.4, 3.2 },
					accel = Vector3.new(0, 2, 0), light = 0.4,
				},
				{ -- rainbow stars
					texture = "star", at = "hub", offset = Vector3.new(0, 0.8, 0), rate = 16,
					life = { 0.6, 1.0 }, speed = { 3, 6 }, spread = { 50, 50 }, size = { { 0, 0 }, { 0.2, 0.55 }, { 1, 0 } },
					color = RAINBOW, rot = { -180, 180 }, spin = { -150, 150 }, drag = 1, light = 1, bright = 2,
				},
			},
		},

		dark_matter = {
			light = { color = rgb(170, 80, 255), brightness = 2.5, range = 12, flicker = 0.25, at = "hub" },
			layers = {
				{ -- the path: a black void line (drawn solid, so it darkens what's behind)
					texture = "glow", at = "hub", path = 0.5,
					life = { 1.0, 1.3 }, size = { { 0, 2.5 }, { 1, 0.8 } }, color = rgb(20, 0, 40),
					transparency = { { 0, 0.1 }, { 1, 1 } }, light = 0, shade = 0, z = -0.5,
				},
				{ -- its purple rim
					texture = "glow", at = "hub", path = 0.6,
					life = { 0.7, 1.0 }, size = { { 0, 1.5 }, { 1, 0.3 } },
					color = { { 0, rgb(220, 150, 255) }, { 1, rgb(120, 40, 255) } }, light = 0.9, bright = 2,
				},
				{ -- a black void at the core
					texture = "glow", at = "hub", locked = true, rate = 10,
					life = { 0.35, 0.5 }, speed = { 0, 0 }, size = { { 0, 2.6 }, { 1, 2.2 } },
					color = rgb(10, 0, 20), transparency = { { 0, 0.3 }, { 1, 1 } }, light = 0, shade = 0, z = -0.5,
				},
				{ -- swirling void orbs that collapse
					texture = "dark_matter", flip = { mode = "Loop", fps = 20 }, at = "hub", rate = 10,
					life = { 0.9, 1.3 }, speed = { 2, 5 }, spread = { 40, 40 }, size = { { 0, 1.2 }, { 0.6, 2.8 }, { 1, 0 } },
					rot = { -180, 180 }, spin = { -120, -50 }, light = 0.5,
				},
				{ -- purple wisps
					texture = "glow", at = "hub", rate = 22,
					life = { 0.4, 0.7 }, speed = { 6, 10 }, spread = { 180, 180 }, size = { { 0, 0.9 }, { 1, 0 } },
					color = { { 0, rgb(230, 170, 255) }, { 1, rgb(120, 40, 255) } }, drag = 5, light = 1, bright = 2,
				},
			},
		},

		event_comet = { -- the daily event's trail: its gold-to-pink ribbon plus a tail of stars
			ribbon = true,
			layers = {
				{
					texture = "star", at = "hub", path = 0.9,
					life = { 0.9, 1.3 }, speed = { 0.5, 2 }, spread = ALL_ROUND, size = { { 0, 0 }, { 0.2, 0.6 }, { 1, 0 } },
					color = { { 0, rgb(255, 245, 160) }, { 1, rgb(255, 90, 200) } }, rot = { -180, 180 }, spin = { -120, 120 },
					light = 1, bright = 2,
				},
			},
		},

		reward_dedication = { -- the playtime reward's trail: its white-to-orange ribbon plus a glowing line
			ribbon = true,
			layers = {
				{
					texture = "glow", at = "hub", path = 0.7,
					life = { 0.8, 1.1 }, size = { { 0, 1.1 }, { 1, 0 } },
					color = { { 0, rgb(255, 255, 255) }, { 1, rgb(255, 170, 40) } }, light = 0.8, bright = 2,
				},
			},
		},
	},
}
