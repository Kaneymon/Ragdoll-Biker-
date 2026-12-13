-- Pictures and colours for the Ramp and Bike upgrade rows (UI/UpgradeRow, drawn by UI/UpgradeThumb),
-- the same row look as the Biker tab. No uploaded images: a bike repair shows the matching parts
-- of the player's own bike (cloned from workspace.Bikes by part name, World/BikeBuilder names), and
-- a ramp upgrade a little model made of parts. Keys are upgrade ids: Config/BikeUpgrades ids, "ramp"
-- (start height, Config/Ramp) and Config/Lanes upgrade and launcher ids.
--   color  = the row's colour strip and the tile behind the picture
--   parts  = bike part names to show
--   shapes = { shape = "Wedge" / "Block" / "Ball" / "Cylinder", size, at (CFrame), color } for a
--            built picture (WedgePart: the slope rises towards +Z)
--   view   = direction the camera looks from (model space), zoom = 1 fits the model's bounding
--            sphere in the tile (more = closer, for long thin pictures)
local P = require(script.Parent.Palette)

local RAMP_VIEW = Vector3.new(1, 0.6, -0.55).Unit -- side, front and above: shows the slope

return {
	bike = {
		wheels = { color = P.Sky, parts = { "FrontWheel" }, view = Vector3.new(1, 0.2, 0.15).Unit },
		handles = { color = P.Grape, parts = { "BarsForks" }, view = Vector3.new(0.6, 0.5, -1).Unit },
		frame = { color = P.Coral, parts = { "Frame" }, view = Vector3.new(1, 0.25, 0.1).Unit },
		pedals = { color = P.Orange, parts = { "BarsForks", "FrontWheel" }, view = Vector3.new(1, 0.3, -0.45).Unit, zoom = 1.25 },
		sprocket = { color = P.Sun, parts = { "Crank", "PedalLeft", "PedalRight", "RearCog", "RearWheel" }, view = Vector3.new(1, 0.25, 0.1).Unit, zoom = 1.15 },
		seat = { color = P.Money, parts = { "Seat" }, view = Vector3.new(1, 0.6, 0.4).Unit },
	},
	ramp = {
		-- start height: the mega ramp with the rider (a ball) high up it
		ramp = { color = P.KitFill, view = RAMP_VIEW, shapes = {
			{ shape = "Wedge", size = Vector3.new(5, 8, 16), at = CFrame.new(0, 0, 0), color = P.Wood },
			{ shape = "Ball", size = Vector3.new(2.6, 2.6, 2.6), at = CFrame.new(0, 3.4, 4.6), color = P.Sun },
		} },
		-- steepness: a steep ramp
		steepness = { color = P.Coral, view = RAMP_VIEW, shapes = {
			{ shape = "Wedge", size = Vector3.new(5, 13, 9), at = CFrame.new(0, 0, 0), color = P.Wood },
		} },
		-- wideness: a wide, low ramp
		wideness = { color = P.Sky, view = Vector3.new(0.6, 0.65, -0.75).Unit, shapes = {
			{ shape = "Wedge", size = Vector3.new(16, 5, 11), at = CFrame.new(0, 0, 0), color = P.Wood },
		} },
		-- launchers: a long low kicker, a short steep one
		flat = { color = P.Grass, view = RAMP_VIEW, shapes = {
			{ shape = "Wedge", size = Vector3.new(6, 2.2, 14), at = CFrame.new(0, 0, 0), color = P.Metal },
		} },
		high = { color = P.Grape, view = RAMP_VIEW, shapes = {
			{ shape = "Wedge", size = Vector3.new(6, 7, 5), at = CFrame.new(0, 0, 0), color = P.Metal },
		} },
	},
}
