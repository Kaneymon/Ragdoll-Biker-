-- Bike paint jobs and trails, bought with in-game money at the Lobby's Cosmetics stall (UI/GarageWindow).
-- Profile slots profile.paints / profile.trails ({ owned = id -> true, equipped = id }).
-- Paints: frame / accent colours and finish for World/BikeBuilder. On the textured BMX the frame
-- colour tints the frame and cranks, the accent the bars and forks; baked = keep the model's own
-- paint (frame / accent then just describe it for the shop cards). The simple-shapes bike also uses
-- the accent on the fork, head tube, rims and sprocket.
-- Trails: a Trail behind the rear wheel (width in studs, lifetime in seconds): a texture, or a plain
-- colour fade from -> to. light = LightEmission (true = 1). Most trails are particles instead (Config/TrailFx);
-- the ribbons still drawn (tyre tracks, light cycle, neon ribbon, rainbow, the event and reward trails) last
-- about 2 s so a whole flip's spiral stays on screen.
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
		-- Textured cartoon trails (art in the project folder vfx/trails_roblox: 256 x 1024 strips; a
		-- Trail runs an image's height along its length, so the strips are stored upright).
		-- texture = image id, mode = TextureMode (default Wrap), length = studs per repeat
		-- (TextureLength, about 4 x width keeps the art's proportions), flat = lies on the ground behind the tyre instead
		-- of facing the camera.
		-- Ids smoke / fire / ocean / toxic / rainbow are the old colour trails, kept so owners keep them.
		{ id = "smoke", nameKey = "TRAIL_SMOKE", price = 10000, texture = "rbxassetid://132356580773855", length = 12, width = 3, lifetime = 0.7 },
		{ id = "dust", nameKey = "TRAIL_DUST", price = 25000, texture = "rbxassetid://130368506418545", length = 12, width = 3, lifetime = 0.6 },
		{ id = "wind", nameKey = "TRAIL_WIND", price = 50000, texture = "rbxassetid://121461326604975", mode = "Stretch", width = 2.6, lifetime = 0.45, light = 0.4 },
		{ id = "fire", nameKey = "TRAIL_FIRE", price = 75000, texture = "rbxassetid://103181078591408", length = 13, width = 3.2, lifetime = 0.55, light = 0.8 },
		{ id = "tire_track", nameKey = "TRAIL_TIRE_TRACK", price = 120000, texture = "rbxassetid://94666500221791", length = 4, width = 1, lifetime = 3, flat = true },
		{ id = "cherry_blossom", nameKey = "TRAIL_CHERRY_BLOSSOM", price = 200000, texture = "rbxassetid://132741744950965", length = 14, width = 3.4, lifetime = 0.9 },
		{ id = "ocean", nameKey = "TRAIL_OCEAN", price = 300000, texture = "rbxassetid://112789103712918", length = 11, width = 2.8, lifetime = 0.7, light = 0.2 },
		{ id = "sparks", nameKey = "TRAIL_SPARKS", price = 500000, texture = "rbxassetid://92938283456383", length = 13, width = 3.2, lifetime = 0.5, light = 1 },
		{ id = "bloody_spray", nameKey = "TRAIL_BLOODY_SPRAY", price = 800000, texture = "rbxassetid://121987655109141", length = 13, width = 3.2, lifetime = 0.6 },
		{ id = "toxic", nameKey = "TRAIL_TOXIC", price = 1500000, texture = "rbxassetid://84522001973511", length = 13, width = 3.2, lifetime = 0.7, light = 0.5 },
		{ id = "bones_skulls", nameKey = "TRAIL_BONES_SKULLS", price = 2500000, texture = "rbxassetid://130489950752402", length = 14, width = 3.6, lifetime = 0.9 },
		{ id = "lightning", nameKey = "TRAIL_LIGHTNING", price = 4000000, texture = "rbxassetid://113465731870600", length = 12, width = 3, lifetime = 0.45, light = 1 },
		{ id = "tron_line", nameKey = "TRAIL_TRON_LINE", price = 6000000, texture = "rbxassetid://126228348862162", length = 10, width = 2.6, lifetime = 2.2, light = 1 },
		{ id = "ribbon", nameKey = "TRAIL_RIBBON", price = 9000000, texture = "rbxassetid://137991489145714", length = 13, width = 3.2, lifetime = 2, light = 0.35 },
		{ id = "rainbow", nameKey = "TRAIL_RAINBOW", price = 12000000, texture = "rbxassetid://84082085872314", length = 13, width = 3.2, lifetime = 2, light = 0.2 },
		{ id = "dark_matter", nameKey = "TRAIL_DARK_MATTER", price = 20000000, texture = "rbxassetid://93232162280896", length = 14, width = 3.4, lifetime = 0.8, light = 0.6 },
		-- Workstream 7: daily event prize
		{ id = "event_comet", nameKey = "TRAIL_EVENT_COMET", event = true, from = rgb(255, 245, 160), to = rgb(255, 90, 200), width = 2.2, lifetime = 2, light = 0.35 },
		-- playtime reward (Config/DailyRewards, 2 hours in a day)
		{ id = "reward_dedication", nameKey = "TRAIL_REWARD_DEDICATION", reward = true, from = rgb(255, 255, 255), to = rgb(255, 170, 40), width = 2, lifetime = 2, light = 0.35 },
	},
}
