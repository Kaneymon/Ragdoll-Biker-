-- The daily FREE BUFF EVENT and the lobby fountain that counts down to it.
-- Once a day, at a random time inside that day's UTC 24 h block (Logic/EventSchedule, the same on
-- every server), every player gets a call to join. Joiners ride a copy of the Skate Park built far
-- away (the "arena") with fixed medium stats, and for `duration` seconds compete for the highest
-- earnings. Event earnings are a score only (never paid). The top 3 win an event-only paint or
-- trail and a timed buff; everyone who scored gets a small reward; then everyone goes back to the
-- lobby. Run by Services/EventService; HUD countdown, invite, live board and results in UI/EventBoard.
-- Times are seconds; positions are studs.
local P = require(script.Parent.Palette)

return {
	-- Schedule (Logic/EventSchedule). The event's start (the join call) is a pseudo-random second
	-- of each UTC day, picked from the day number and `salt`, so every server agrees. The whole
	-- event (join + live + ending + results) always fits inside its day.
	salt = 7331, -- change to reshuffle every day's start time
	joinWindow = 60, -- the call to join is open this long
	duration = 600, -- the competition itself
	grace = 12, -- after the time's up, runs that already bailed may still land and count
	results = 15, -- results on screen (everyone is back in the lobby) before the countdown restarts
	hudSoon = 300, -- on the ramps the HUD countdown only shows once the event is this close
	ticks = 10, -- the last seconds of the join window and of the event tick (Feedback/EventAudio)

	-- The arena: a copy of `copyOf` (a Config/Maps id) built by World/MapBuilder at its origin plus
	-- `offset`, with its own id. Only X moves, so the copy keeps the map's heights and lengths
	-- (and whatever ramp / lane layout that map has).
	arena = { id = "event_arena", copyOf = "skate_park", offset = Vector3.new(-10000, 0, 0) },

	-- Fair play: every participant rides with these instead of their own upgrades. Every bike repair
	-- (Config/BikeUpgrades) is set to `upgradeLevel` and every biker item (Config/BikerItems) is worn
	-- at `itemLevel`; ramp lanes are plain; Robux passes and power-ups are off; no boosters or bombs
	-- (Logic/Location Event rules).
	-- (rampLevel can be a fraction: 2.5 of Config/Ramp's 5 levels starts halfway up the range)
	fair = { upgradeLevel = 3, itemLevel = 2, rampLevel = 2.5, gravity = 1 },

	-- Prizes (Services/EventService). Each of the top 3 gets the first prize on its list they
	-- don't own yet (Config/Cosmetics event entries), or `ownedMoney` (a Progression.levelReward
	-- spec) if they own them all, plus `buff` (a Config/Store rewards power-up) for `minutes`.
	-- Everyone who scored at least once gets `participation`.
	prizes = {
		places = {
			{ cosmetics = { { kind = "paints", id = "event_champion" }, { kind = "trails", id = "event_comet" } }, buff = "event_2x_money", minutes = 30 },
			{ cosmetics = { { kind = "trails", id = "event_comet" }, { kind = "paints", id = "event_champion" } }, buff = "event_2x_money", minutes = 20 },
			{ cosmetics = { { kind = "trails", id = "event_comet" }, { kind = "paints", id = "event_champion" } }, buff = "event_2x_money", minutes = 15 },
		},
		ownedMoney = { base = 25000, perLevel = 5000 },
		participation = { base = 2000, perLevel = 600 },
	},

	board = { rows = 3 }, -- live HUD board: the top rows plus your own

	-- Replicated state: Services/EventService sets these attributes on ReplicatedStorage (phase =
	-- idle / join / live / ending / results, ends = unix time the phase ends, next = unix time of the
	-- next scheduled start, length = this event's live seconds) and on each participating Player
	-- (joined, score); the client only reads them (Controllers/EventWatch). The countdown sign's
	-- text labels carry signTag.
	attributes = { phase = "EventPhase", ends = "EventEnds", next = "EventNext", length = "EventLength", joined = "EventJoined", score = "EventScore" },
	signTag = "EventSign",

	-- Debug / test mode: a test-mode player (Settings > Effects) gets a START EVENT button on the
	-- HUD countdown, and Studio's server command bar can run
	-- require(game.ServerScriptService.Server.Services.EventService).startNow().
	-- A debug start uses these shorter windows; autoStartInStudio = seconds after the server starts
	-- in Studio to start one by itself (false = never).
	debug = { joinWindow = 20, duration = 120, autoStartInStudio = false },

	-- The lobby fountain (World/FountainBuilder) at the middle of the deck (Config/Lobby centre).
	-- Sizes match the Blender model (tools/fountain_blender.py, assets/models/fountain): until it's
	-- uploaded as ServerStorage.Assets.Lobby.Fountain (Basin / Plinth / Statue MeshParts) a
	-- placeholder is built from parts. The water surface and jets are always in-game parts.
	fountain = {
		sides = 12, -- the basin is a 12-sided ring
		radius = 18, -- outer
		rimHeight = 2.6,
		rimWidth = 2.2,
		floorHeight = 0.4, -- top of the basin floor
		water = { height = 2.0, color = Color3.fromRGB(90, 190, 255), transparency = 0.35 },
		plinth = { radius = 7, topRadius = 6, height = 8 }, -- the top is wide enough for both tyres
		statueYaw = 180, -- degrees; 0 = the statue faces +Z (towards the ramps), 180 = towards the title sign
		stone = Color3.fromRGB(214, 196, 160), -- placeholder colours (the mesh uses the low-poly palette)
		rock = Color3.fromRGB(140, 146, 156),
		bronze = Color3.fromRGB(214, 160, 60),
		-- riders spawn in a ring round it, between these distances from the centre
		spawn = { from = 30, to = 52 },
		-- water jets: `count` round the basin at `radius` spraying up and in towards the statue,
		-- plus a bubbling ring at the plinth's foot (ParticleEmitter settings)
		jets = {
			count = 8, radius = 13.5, tilt = 28, -- degrees in from straight up
			emitter = {
				Rate = 60, Speed = NumberRange.new(26, 30), Lifetime = NumberRange.new(1.1, 1.3), SpreadAngle = Vector2.new(4, 4),
				Acceleration = Vector3.new(0, -46, 0), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.4) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.8, 0.4), NumberSequenceKeypoint.new(1, 1) }),
				Color = ColorSequence.new(Color3.fromRGB(235, 250, 255), Color3.fromRGB(150, 215, 255)), LightEmission = 0.3, Drag = 0.4,
			},
			splash = {
				Rate = 30, Speed = NumberRange.new(3, 6), Lifetime = NumberRange.new(0.6, 0.9), SpreadAngle = Vector2.new(70, 70),
				Acceleration = Vector3.new(0, -20, 0), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 1.6) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
				Color = ColorSequence.new(Color3.fromRGB(255, 255, 255)), LightEmission = 0.2,
			},
		},
		-- the countdown sign hovering over the statue: a four-sided board, text in Config/Text
		sign = { height = 30, width = 26, tall = 9, depth = 1.2, color = Color3.fromRGB(40, 44, 60), trim = P.Sun, text = P.Sun },
	},
}
