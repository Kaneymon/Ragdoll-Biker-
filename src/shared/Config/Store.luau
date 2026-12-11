-- Robux catalogue. Real purchases are not wired yet (fill in gamePassId / productId once products
-- exist); in test mode every item is free and granted straight away (Services/MonetizationService).
-- What an item gives:
--   pass = owned forever, can be switched on/off in Settings; effects apply while it's on
--   duration = seconds a power-up lasts (buying again adds time); effects apply while it runs
--   money = cash added to the wallet
--   serverBuff = seconds it buffs EVERY player in the server (Services/ServerBuffService, rules in
--     ServerBuffs below); giftKey = the buff's short name in the "{player} has gifted everyone ..." popup
-- effects (combined in Logic/Progression.effects):
--   payoutMult = payouts x this, endlessBones = bones never get harder to break,
--   gravityControl = the gravity slider (GravityRange), gravityMult = gravity x this,
--   speedMult = bike pedal / top speed x this, trickSpeedMult = tricks go x this fast,
--   endlessBoost = boost fuel never runs out, freeShopping = in-game money purchases are free,
--   bulletTime = bullet time in the air (Controllers/SlowMo, Config/ImpactFx BulletTime),
--   slowMoButton = the slow-mo button in the air (UI/SlowMoButton, tuning Config/ImpactFx SlowMoButton)
--   trickBonusMult = each trick adds x this much to the trick multiplier (Logic/TrickScore)
return {
	GravityRange = { min = 0.25, max = 10 }, -- Gravity Controller slider (x normal gravity)
	DoublePayoutId = "double_payout", -- the 2x MONEY button on the payout sheet (price: Economy.DoubleMoneyRobux)
	-- Server buffs (workstream 8): how buying the same buff again stacks, and how a server buff
	-- combines with the player's own passes and power-ups.
	ServerBuffs = {
		maxLeft = 2 * 60 * 60, -- buying again adds the buff's time on top of what's left, up to this many seconds
		withOwn = "multiply", -- "multiply" = a 2x Money server buff on top of the 2x Money pass makes 4x; "max" = the bigger one wins
	},
	-- Workstream 7: power-ups that are only ever given as rewards (daily event prizes, Config/Event),
	-- never sold or offered. They run like power-ups (profile.powerups, Progression.effects); the
	-- giver sets the duration.
	rewards = {
		{ id = "event_2x_money", nameKey = "PW_EVENT_2X_MONEY", effects = { payoutMult = 2 } },
		-- playtime rewards (Config/DailyRewards)
		{ id = "reward_2x_money", nameKey = "PW_REWARD_2X_MONEY", effects = { payoutMult = 2 } },
		{ id = "reward_bullet_time", nameKey = "PW_BULLET_TIME", effects = { bulletTime = true } },
	},
	tabs = {
		{
			id = "passes",
			nameKey = "TAB_PASSES",
			items = {
				{ id = "pass_2x_money", nameKey = "PASS_2X_MONEY", robux = 299, gamePassId = 0, pass = true, effects = { payoutMult = 2 } },
				{ id = "pass_infinite_bones", nameKey = "PASS_INF_BONES", robux = 199, gamePassId = 0, pass = true, effects = { endlessBones = true } },
				{ id = "pass_gravity_control", nameKey = "PASS_GRAVITY_CTRL", robux = 149, gamePassId = 0, pass = true, effects = { gravityControl = true } },
				-- impact feel workstream
				{ id = "pass_slowmo", nameKey = "PASS_SLOWMO", robux = 129, gamePassId = 0, pass = true, effects = { slowMoButton = true } },
			},
		},
		{
			id = "powerups",
			nameKey = "TAB_POWERUPS",
			items = {
				{ id = "pw_gravity2", nameKey = "PW_GRAVITY2", robux = 25, productId = 0, duration = 600, effects = { gravityMult = 2 } },
				{ id = "pw_gravity5", nameKey = "PW_GRAVITY5", robux = 49, productId = 0, duration = 600, effects = { gravityMult = 5 } },
				{ id = "pw_speed3", nameKey = "PW_SPEED3", robux = 39, productId = 0, duration = 600, effects = { speedMult = 3 } },
				{ id = "pw_trick10", nameKey = "PW_TRICK10", robux = 39, productId = 0, duration = 600, effects = { trickSpeedMult = 10 } },
				{ id = "pw_fuel", nameKey = "PW_FUEL", robux = 29, productId = 0, duration = 600, effects = { endlessBoost = true } },
			},
		},
		{
			id = "money",
			nameKey = "TAB_MONEY",
			items = {
				{ id = "cash_100k", nameKey = "CASH_100K", robux = 49, productId = 0, money = 100000 },
				{ id = "cash_250k", nameKey = "CASH_250K", robux = 99, productId = 0, money = 250000 },
				{ id = "cash_500k", nameKey = "CASH_500K", robux = 179, productId = 0, money = 500000 },
				{ id = "cash_1m", nameKey = "CASH_1M", robux = 299, productId = 0, money = 1000000 },
				{ id = "cash_10m", nameKey = "CASH_10M", robux = 1999, productId = 0, money = 10000000 },
				{ id = "cash_inf", nameKey = "CASH_INF", robux = 4999, gamePassId = 0, pass = true, effects = { freeShopping = true } },
			},
		},
		-- Server buffs (workstream 8): developer products that buff everyone in the server for 15 minutes.
		{
			id = "server",
			nameKey = "TAB_SERVER_BUFFS",
			items = {
				{ id = "sb_money2", nameKey = "SB_MONEY2", giftKey = "SB_MONEY2_GIFT", robux = 99, productId = 0, serverBuff = 900, effects = { payoutMult = 2 } },
				{ id = "sb_gravity2", nameKey = "SB_GRAVITY2", giftKey = "SB_GRAVITY2_GIFT", robux = 49, productId = 0, serverBuff = 900, effects = { gravityMult = 2 } },
				{ id = "sb_trickspeed2", nameKey = "SB_TRICKSPEED2", giftKey = "SB_TRICKSPEED2_GIFT", robux = 49, productId = 0, serverBuff = 900, effects = { trickSpeedMult = 2 } },
				{ id = "sb_trickmult2", nameKey = "SB_TRICKMULT2", giftKey = "SB_TRICKMULT2_GIFT", robux = 79, productId = 0, serverBuff = 900, effects = { trickBonusMult = 2 } },
			},
		},
	},
}
