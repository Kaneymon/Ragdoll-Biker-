-- Bike paint jobs and trails, bought with in-game money at the Lobby's Cosmetics stall (UI/GarageWindow).
-- Profile slots profile.paints / profile.trails ({ owned = id -> true, equipped = id }).
-- Paints: frame / accent colours and finish for World/BikeBuilder. On the textured BMX the frame
-- colour tints the frame and cranks, the accent the bars and forks; baked = keep the model's own
-- paint (frame / accent then just describe it for the shop cards). The simple-shapes bike also uses
-- the accent on the fork, head tube, rims and sprocket.
-- Trails: a Trail behind the rear wheel (colour from -> to, width in studs, lifetime in seconds).
-- The first paint is free and owned from the start; "" = no trail.
-- event = true: a daily event prize (Config/Event prizes); never sold (no price), the garage
-- shows it as an event prize until it's won. reward = true: a playtime reward (Config/DailyRewards),
-- never sold either.
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

return {
	paints = {
		{ id = "classic", nameKey = "BIKE_CLASSIC", price = 0, frame = rgb(30, 120, 230), accent = rgb(230, 40, 180), baked = true },
		{ id = "midnight", nameKey = "BIKE_MIDNIGHT", price = 15000, frame = rgb(30, 34, 52), accent = rgb(90, 200, 255) },
		{ id = "lime", nameKey = "BIKE_LIME", price = 40000, frame = rgb(150, 230, 60), accent = rgb(40, 40, 46) },
		{ id = "chrome", nameKey = "BIKE_CHROME", price = 150000, frame = rgb(210, 215, 222), accent = rgb(255, 120, 40), material = Enum.Material.Metal },
		{ id = "candy", nameKey = "BIKE_CANDY", price = 600000, frame = rgb(255, 120, 200), accent = rgb(130, 230, 255) },
		{ id = "gold", nameKey = "BIKE_GOLD", price = 5000000, frame = rgb(255, 196, 40), accent = rgb(25, 25, 30), material = Enum.Material.Foil },
		{ id = "neon", nameKey = "BIKE_NEON", price = 40000000, frame = rgb(80, 255, 170), accent = rgb(170, 90, 255), material = Enum.Material.Neon },
		-- Workstream 7: daily event prize
		{ id = "event_champion", nameKey = "BIKE_EVENT_CHAMPION", event = true, frame = rgb(255, 200, 40), accent = rgb(120, 60, 255), material = Enum.Material.Foil },
		-- playtime reward (Config/DailyRewards, 2 hours in a day)
		{ id = "reward_grinder", nameKey = "BIKE_REWARD_GRINDER", reward = true, frame = rgb(60, 62, 70), accent = rgb(255, 150, 30), material = Enum.Material.DiamondPlate },
	},
	trails = {
		{ id = "smoke", nameKey = "TRAIL_SMOKE", price = 10000, from = rgb(235, 235, 240), to = rgb(150, 150, 160), width = 1.2, lifetime = 0.6 },
		{ id = "fire", nameKey = "TRAIL_FIRE", price = 75000, from = rgb(255, 220, 60), to = rgb(255, 60, 20), width = 1.6, lifetime = 0.5, light = true },
		{ id = "ocean", nameKey = "TRAIL_OCEAN", price = 300000, from = rgb(120, 230, 255), to = rgb(20, 80, 220), width = 1.6, lifetime = 0.7, light = true },
		{ id = "toxic", nameKey = "TRAIL_TOXIC", price = 1500000, from = rgb(190, 255, 60), to = rgb(40, 160, 40), width = 2, lifetime = 0.8, light = true },
		{ id = "rainbow", nameKey = "TRAIL_RAINBOW", price = 12000000, rainbow = true, width = 2.4, lifetime = 1, light = true },
		-- Workstream 7: daily event prize
		{ id = "event_comet", nameKey = "TRAIL_EVENT_COMET", event = true, from = rgb(255, 245, 160), to = rgb(255, 90, 200), width = 2.2, lifetime = 0.9, light = true },
		-- playtime reward (Config/DailyRewards, 2 hours in a day)
		{ id = "reward_dedication", nameKey = "TRAIL_REWARD_DEDICATION", reward = true, from = rgb(255, 255, 255), to = rgb(255, 170, 40), width = 2, lifetime = 0.8, light = true },
	},
}
