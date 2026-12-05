-- Biker items: the Biker tab of the Upgrades window (they replaced the old biker upgrades).
-- Each item is bought once, then upgraded up to MaxLevel. Its stat only counts while it's worn
-- (profile.items.equipped), and every item can be worn at the same time.
--   stat value = Base[stat] + perLevel * level      (level 1 when bought)
--   price: buy = price, upgrade from level L = price * growth ^ L
-- format = how the menu shows the stat: "percent" (0.45 -> 45%) or "mult" (x1.6).
-- color = the row's strip colour; thumb = the menu picture (render: assets/models/biker_items/thumbs,
-- "" = the shirt icon until it's uploaded). Looks on the body: Config/BikerItemModels.
local P = require(script.Parent.Palette)

return {
	MaxLevel = 5,
	-- Stats with nothing worn.
	Base = {
		airControl = 0.15, -- ragdoll steering in the air (1 = full at any speed, see Bike.Glide)
		slide = 0, -- 0..1, how much ragdoll friction is removed
		bounce = 0, -- extra bounciness added to the ragdoll body
		trickMult = 1, -- x on every trick's bonus to the multiplier (Logic/TrickScore)
		bonesPerHit = 1, -- x on how many bones each hit reaches (the old Boots upgrade, now fixed)
	},
	list = {
		{
			id = "armbands", nameKey = "ITEM_ARMBANDS", descKey = "ITEM_ARMBANDS_DESC",
			stat = "bounce", perLevel = 0.14, price = 12000, growth = 3.5, format = "percent",
			color = P.Orange, thumb = "", -- TODO id: thumbs/ArmBand_Thumb.png
		},
		{
			id = "babyoil", nameKey = "ITEM_BABYOIL", descKey = "ITEM_BABYOIL_DESC",
			stat = "slide", perLevel = 0.15, price = 20000, growth = 3.5, format = "percent",
			color = P.Coral, thumb = "", -- TODO id: thumbs/BabyOil_Thumb.png
		},
		{
			id = "wings", nameKey = "ITEM_WINGS", descKey = "ITEM_WINGS_DESC",
			stat = "airControl", perLevel = 0.3, price = 40000, growth = 3.5, format = "percent",
			color = P.Wood, thumb = "", -- TODO id: thumbs/CardboardWings_Thumb.png
		},
		{
			id = "cape", nameKey = "ITEM_CAPE", descKey = "ITEM_CAPE_DESC",
			stat = "trickMult", perLevel = 0.3, price = 150000, growth = 4, format = "mult",
			color = P.Sun, thumb = "", -- TODO id: thumbs/AuraCape_Thumb.png
		},
	},
	-- The old biker upgrades (helmet, kneepads, body armour, boots: profile.biker = { id -> level })
	-- are refunded once when an old save loads (Services/BikerItemsService): every level's price
	-- back, baseCost * growth ^ level for each level bought. noteDelay = seconds after joining
	-- before the "you got $X back" note shows (so the HUD is up).
	Legacy = {
		noteDelay = 8,
		maxLevel = 50,
		upgrades = {
			helmet = { baseCost = 120, growth = 1.39 },
			kneepads = { baseCost = 100, growth = 1.39 },
			bodyarmour = { baseCost = 140, growth = 1.40 },
			boots = { baseCost = 160, growth = 1.42 },
		},
	},
}
