-- Blasts that launch you (off the bike, or harder while ragdolling). force = studs/s added.
-- Buying one gives 1 bomb per run; extra bombs cost price * chargeGrowth ^ owned (1x, 5x, 25x).
-- Upgrading raises the blast power of every bomb of that type.
-- level = player level that reveals the item in the shop; below it the card is blacked out and it
-- can't be bought (Logic/GearGate). Set about where the money earned nears its price.
return {
	upgradeCostScale = 0.25,
	upgradeGrowth = 3.75,
	forcePerLevel = 0.2,
	maxLevel = 5, -- like every upgrade (saves above it are capped, Logic/Progression.capLevels)
	maxCharges = 3,
	chargeGrowth = 5,
	list = {
		{ id = "grenade", nameKey = "EXP_GRENADE", level = 7, price = 7500, force = 120, color = Color3.fromRGB(70, 160, 70) },
		{ id = "landmine", nameKey = "EXP_LANDMINE", level = 13, price = 50000, force = 210, color = Color3.fromRGB(120, 130, 150) },
		{ id = "rpg", nameKey = "EXP_RPG", level = 18, price = 400000, force = 330, color = Color3.fromRGB(196, 140, 90) },
		{ id = "nuke", nameKey = "EXP_NUKE", level = 23, price = 2500000, force = 600, color = Color3.fromRGB(255, 205, 60) },
	},
}
