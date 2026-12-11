-- Playtime rewards (the "daily rewards" side panel, UI/DailyRewards; Services/DailyRewardService).
-- Minutes played today count up while you're in the game (any server, saved with the profile);
-- each reward can be claimed once its minutes are reached. Everything resets at midnight UTC
-- (the same day as the daily event, Logic/EventSchedule): minutes go back to 0, every reward can
-- be claimed again.
--   id: saved in profile.daily.claimed; minutes: playtime needed today
--   kind "money": amount added to the wallet (not to totalEarned, so it doesn't level you)
--   kind "buff": a Config/Store rewards power-up (buff) for seconds, or untilDayEnd = until midnight UTC
--   kind "trick": unlocks a trick (Config/Abilities id) early, into an empty slot if there is one;
--     ownedMoney if it's already unlocked
--   kind "cosmetic": the first of cosmetics (Config/Cosmetics, reward = true entries) not owned yet,
--     put on straight away; ownedMoney once all are owned
--   nameKey: the reward's name (Config/Text), gift: the gift box it shows as in the REWARDS window and the
--     reward popup (red, green or purple: Config/UiAssets V3.gifts)
return {
	list = {
		{ id = "cash", minutes = 5, kind = "money", amount = 5500, nameKey = "DR_CASH", gift = "red" },
		{ id = "bullet_time", minutes = 15, kind = "buff", buff = "reward_bullet_time", seconds = 5 * 60, nameKey = "DR_BULLET_TIME", gift = "red" },
		{ id = "barspin", minutes = 30, kind = "trick", trick = "barspin", ownedMoney = 15000, nameKey = "DR_BARSPIN", gift = "red" },
		{ id = "double_money", minutes = 60, kind = "buff", buff = "reward_2x_money", untilDayEnd = true, nameKey = "DR_DOUBLE_MONEY", gift = "green" },
		{ id = "cosmetic", minutes = 120, kind = "cosmetic", ownedMoney = 50000, nameKey = "DR_COSMETIC", gift = "green",
			cosmetics = { { kind = "trails", id = "reward_dedication" }, { kind = "paints", id = "reward_grinder" } } },
		{ id = "cash_big", minutes = 180, kind = "money", amount = 25000, nameKey = "DR_CASH_BIG", gift = "purple" },
	},
	saveEvery = 30, -- seconds between writing the playtime into the profile (it's saved when you leave)
	-- Replicated on the Player: the server time today's playtime started counting from (played =
	-- now - start), and the UTC day number it belongs to.
	attributes = { start = "DailyStart", day = "DailyDay" },
}
