-- The tutorial (Services/TutorialService, Controllers/Tutorial, UI/TutorialPrompts). A new player
-- (no tutorialDone on their profile) starts on Home Street (Config/Maps home), a small street hill,
-- instead of the lobby:
--   ride    the HUD is only "Press W to ride"; they roll down the hill to a skate park kicker
--   spin    off the kicker they get a fixed launch and slow motion, and are told to hold a key to
--           spin round; landing without a spin, or crashing, sends them back to the top
--   bail    after the landing they're told to bail; the ragdoll run pays a fixed amount (once)
--   upgrade the HUD is back; an arrow points at UPGRADES, the Bike tab, then a repair to buy
--   maps    then at MAPS and Hill and Park, which costs whatever money they have left (FREE at $0)
--   go      then at its RIDE HERE; reaching the park finishes the tutorial
-- Nothing opens by itself: the arrow only points (UI/Pointer). Old saves that already earned
-- something skip it. Times are seconds, positions studs.
return {
	enabled = true, -- false = nobody is sent to the tutorial
	lighting = "streets", -- the sky and light it uses (a Config/MapLighting map id)
	nextMap = "hill_park", -- the map they buy and ride to finish (Skip gives it to them)
	cash = 250, -- the fixed payout for the tutorial run (paid once; enough for a couple of repairs)
	-- Every bike repair counts as this level while riding the tutorial (Logic/TutorialRules): the
	-- bike handles cleanly (Config/StarterHandling FixLevels) and spins fast enough for an easy 360.
	bikeLevel = 5,
	restartDelay = 1.6, -- after a missed spin or a crash, before they're back at the top
	upgradeTab = "bike", -- the Upgrades window tab the "pick an upgrade" step points at
	-- ScreenGuis (UiKit.screen names) hidden during the first run, so the HUD is just the prompts.
	-- StartPrompt ("Press W to ride"), Payout and Windows stay.
	hideGuis = { "Hud", "AbilityBar", "BalanceBar", "Minimap", "EventBoard", "EventPopups", "GravityController", "SlowMoButton", "AfkPopup", "GiftPopup", "Offer" },
	-- ...and the ones still hidden on the menu steps after it: popups that open by themselves (the
	-- tutorial never opens anything for them, and nothing else should either).
	menuHideGuis = { "EventPopups", "AfkPopup", "GiftPopup", "Offer" },

	-- Off the kicker the bike's velocity is set to this (studs/s: forward = downhill, up), the same
	-- for everyone, so the jump always lands on the landing slope with time for a spin.
	launch = { forward = 100, up = 100 },
	-- Slow motion over the jump (Controllers/SlowMo "tutorial" kind; ends when the bike lands).
	-- Scale = speed of time, EaseIn / EaseOut = seconds to slow down / speed back up, Duration =
	-- real seconds it may last at most.
	slowMo = { Scale = 0.35, EaseIn = 0.25, EaseOut = 0.3, Duration = 7 },

	-- The hill (World/TutorialBuilder): built at `origin` (the top of the road, far from every map
	-- and the lobby), running downhill along +Z. The road's profile top to bottom: each piece is
	-- `length` studs (flat, measured along Z) dropping at `angle` degrees. "street" pieces are a
	-- road with pavements and houses; "skate" pieces are skate park concrete, wall to wall. The
	-- kicker sits at the end of the run-in, right where the landing slope drops away; the jump lands
	-- about 170 studs past it, and the short pieces after the landing ease it into the run-out.
	origin = Vector3.new(14000, 400, 0),
	road = 44, -- road width
	pavement = 14, -- each side
	profile = {
		{ id = "start", length = 40, angle = 0, style = "street" },
		{ id = "hill", length = 330, angle = 6, style = "street" },
		{ id = "runIn", length = 60, angle = 0, style = "street" },
		{ id = "landing", length = 210, angle = 32, style = "skate" },
		{ id = "ease1", length = 18, angle = 22, style = "skate" },
		{ id = "ease2", length = 18, angle = 12, style = "skate" },
		{ id = "ease3", length = 18, angle = 4, style = "skate" },
		{ id = "runOut", length = 320, angle = 0, style = "skate" },
	},
	kicker = { length = 16, height = 6 }, -- full road width, concrete with a steel coping
	spawn = { along = 14, spread = 8 }, -- start this far down the start deck, up to `spread` either side
	houseScale = 1.3,
	-- invisible side walls keep riders on the street; the end wall stops anyone who never bails
	walls = { height = 40 },
	endWall = { height = 14 },
}
