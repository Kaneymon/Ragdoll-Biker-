-- Hold the boost button for a short push. Upgrades add thrust and fuel.
-- thrust = studs/s^2, fuel = seconds. upgrade cost = price * upgradeCostScale * upgradeGrowth^level
-- level = player level that reveals the item in the shop; below it the card is blacked out and it
-- can't be bought (Logic/GearGate). Set about where the money earned nears its price.
return {
	upgradeCostScale = 0.25,
	upgradeGrowth = 3.75,
	thrustPerLevel = 0.2,
	fuelPerLevel = 0.16,
	maxLevel = 5, -- like every upgrade (saves above it are capped, Logic/Progression.capLevels)
	list = {
		{ id = "desk_fan", nameKey = "BOOST_FAN", level = 4, price = 1000, thrust = 45, fuel = 2, color = Color3.fromRGB(200, 220, 255) },
		{ id = "propeller", nameKey = "BOOST_PROP", level = 9, price = 10000, thrust = 75, fuel = 2.5, color = Color3.fromRGB(255, 205, 60) },
		{ id = "fireworks", nameKey = "BOOST_FIREWORKS", level = 13, price = 60000, thrust = 120, fuel = 1.8, color = Color3.fromRGB(255, 110, 110) },
		{ id = "tiny_jet", nameKey = "BOOST_JET", level = 18, price = 400000, thrust = 165, fuel = 3, color = Color3.fromRGB(150, 110, 255) },
		{ id = "turbine", nameKey = "BOOST_TURBINE", level = 23, price = 3000000, thrust = 230, fuel = 3.5, color = Color3.fromRGB(120, 130, 150) },
		{ id = "rocket", nameKey = "BOOST_ROCKET", level = 28, price = 25000000, thrust = 340, fuel = 4, color = Color3.fromRGB(255, 150, 50) },
	},
}
