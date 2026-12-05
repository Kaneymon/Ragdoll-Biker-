-- The Lobby: a round floating deck in the sky behind the maps, looking down the ramps (+Z), ringed
-- with mega ramp barriers. Players ride round it on their bikes (no boosting, bombs or bailing),
-- shop, check the leaderboards, idle in the AFK corner or ride out along the obby; PLAY takes them
-- to their ramp. Built by World/LobbyBuilder.
-- Angles are degrees around the deck: 0 = +X (east, where the obby leaves), 90 = +Z (towards the
-- ramps). Prop models are in ServerStorage.Assets.Lobby (tools/lobby_props_blender.py).
return {
	centre = Vector3.new(3000, 3000, -1500), -- top of the deck
	radius = 150,
	thickness = 10,
	rim = { color = Color3.fromRGB(70, 74, 82), material = Enum.Material.DiamondPlate, height = 1.2, width = 3 },
	underside = { depth = 70, color = Color3.fromRGB(88, 92, 100), material = Enum.Material.Metal },
	spawnRadius = 24, -- riders appear within this of the centre, facing the ramps
	sign = { angle = 270, distance = 125, size = Vector2.new(60, 16) }, -- the big title board

	-- shops: one MarketStall per menu. window = Hud window id, tab = tab to open on (nil = the
	-- window's own tab).
	stallDistance = 104,
	stallScale = 1,
	-- the name board hung under the front of the MarketStall roof (model faces -Z, pivot at its base)
	stallSign = { y = 15.2, z = -9.6, size = Vector2.new(13, 2.6), depth = 0.4, color = Color3.fromRGB(150, 100, 60) },
	stallPrompt = { y = 4, z = -12 }, -- the shop prompt, just in front of the counter
	stalls = {
		{ angle = 225, nameKey = "SHOP_COSMETICS", window = "garage" },
		{ angle = 180, nameKey = "SHOP_STORE", window = "store", distance = 108 },
		{ angle = 315, nameKey = "SHOP_UPGRADES", window = "upgrades" },
	},

	-- leaderboards: profile field shown, top `size` players
	boardDistance = 112,
	boardWidth = 26, -- studs (the model is scaled up from its 16 stud screen)
	boardText = { y = 9, z = -0.06, size = Vector2.new(16, 10) }, -- the screen on the BoardFrame model
	refresh = 60, -- seconds between leaderboard updates
	size = 10,
	boards = {
		{ angle = 125, id = "earned", titleKey = "BOARD_EARNED", stat = "totalEarned", format = "money" },
		{ angle = 55, id = "bones", titleKey = "BOARD_BONES", stat = "totalBones", format = "number" },
	},

	-- AFK corner: stay inside `radius` (the skatepark deck) to earn cash every second (Logic/AfkPay).
	-- The rate starts at perSecond (base + perLevel x level) and climbs the longer you stay: x1 on
	-- arrival up to x rampUp.maxMult after rampUp.fullAfter seconds (curve 1 = a steady climb, below 1
	-- climbs faster at first). Leaving the zone starts the climb again. Every popupEvery seconds the
	-- player sees a popup with what they earned since the last one. moneyBuffs = the 2x Money pass and
	-- server buff count here too. openSide is the gap in the fences, in degrees round from +X in the
	-- AfkSkatepark model.
	afk = {
		angle = 150, distance = 82, radius = 22, openSide = 84,
		perSecond = { base = 4, perLevel = 2 }, -- the old lump was 250 + 120 x level a minute
		rampUp = { fullAfter = 900, maxMult = 3, curve = 1 },
		popupEvery = 5,
		moneyBuffs = true,
	},

	-- the obby: a wooden ramp course running out from the east edge (+X), dropping as it goes.
	-- Pieces in order: slope = sloped deck (length, angle), kicker = launch curve, gap = air
	-- (length, drop below the kicker lip), flat = level deck (finish = the finish line is on it).
	-- Lobby riding rules apply; falling off sends riders back to the middle of the lobby.
	-- Reaching the end pays `reward`.
	obby = {
		width = 30,
		thickness = 4,
		start = 40, -- flat start deck at deck height, starting at the edge
		fallMargin = 150, -- studs below the course's lowest point that count as falling off
		reward = { base = 1500, perLevel = 500 },
		pieces = {
			{ kind = "slope", length = 140, angle = 22 },
			{ kind = "kicker", radius = 30, endAngle = 28 },
			{ kind = "gap", length = 40, drop = 30 },
			{ kind = "slope", length = 220, angle = 20 },
			{ kind = "kicker", radius = 34, endAngle = 32 },
			{ kind = "gap", length = 60, drop = 40 },
			{ kind = "slope", length = 240, angle = 18 },
			{ kind = "kicker", radius = 38, endAngle = 35 },
			{ kind = "gap", length = 80, drop = 50 },
			{ kind = "slope", length = 260, angle = 16 },
			{ kind = "flat", length = 80, finish = true },
		},
	},
}
