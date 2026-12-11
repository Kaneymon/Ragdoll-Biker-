-- Biker items: the Biker tab of the Upgrades window (they replaced the old biker upgrades).
-- Each item is bought once (level 1), and only one can be worn at a time (profile.items.equipped).
-- It levels up, up to MaxLevel, from bones broken while it's worn (profile.items.bones = id ->
-- bones, counted at the cash out, Services/RunTracker): LevelBones[n] bones makes it level n + 1.
-- Its stat only counts while it's worn.
--   stat value = Base[stat] + perLevel * level, or with first set: first + perLevel * (level - 1)
-- format = how the menu shows the stat: "percent" (0.45 -> 45%) or "mult" (x1.6).
-- color = the row's strip colour; thumb = the menu picture (render: assets/models/biker_items/thumbs,
-- "" = the shirt icon until it's uploaded). Looks on the body: Config/BikerItemModels.
local P = require(script.Parent.Palette)

return {
	MaxLevel = 5,
	-- Bones broken while worn to reach level 2, 3, 4 and 5 (one entry per level past 1).
	LevelBones = { 500, 1500, 4000, 10000 }, -- 20x the original 25 / 75 / 200 / 500
	-- Cardboard Wings glide (the item with glide = true, Controllers/RagdollController): flying limp,
	-- the fall is held at MaxFall studs/s (less FallPerLevel for each level past 1), Brake = how fast
	-- a faster fall eases down to it (per second), and Forward = the share of the fall speed taken
	-- off that pushes the body forward (until it's going MaxForward studs/s across the ground).
	-- Level 1 is as strong as the old level 5 (fall held at 50), and each level after adds half the old step.
	Glide = { MaxFall = 50, FallPerLevel = 5, Brake = 4, Forward = 0.5, MaxForward = 300 },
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
			stat = "bounce", perLevel = 0.14, price = 12000, format = "percent",
			color = P.Orange, thumb = "", -- TODO id: thumbs/ArmBand_Thumb.png
		},
		{
			id = "babyoil", nameKey = "ITEM_BABYOIL", descKey = "ITEM_BABYOIL_DESC",
			stat = "slide", perLevel = 0.15, price = 20000, format = "percent",
			color = P.Coral, thumb = "", -- TODO id: thumbs/BabyOil_Thumb.png
		},
		{
			id = "wings", nameKey = "ITEM_WINGS", descKey = "ITEM_WINGS_DESC",
			-- first = the stat at level 1 (the old level 5: 0.15 + 0.3 x 5), then perLevel for each level after
			stat = "airControl", first = 1.65, perLevel = 0.15, price = 40000, format = "percent", glide = true,
			color = P.Wood, thumb = "", -- TODO id: thumbs/CardboardWings_Thumb.png
		},
		{
			id = "cape", nameKey = "ITEM_CAPE", descKey = "ITEM_CAPE_DESC",
			stat = "trickMult", perLevel = 0.3, price = 150000, format = "mult",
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
