-- Maps. Geometry feeds Logic/MapGeometry (maths) and World/MapBuilder (parts).
-- Every map has the same standard mega ramp (Config/MegaRamp standard) with each player's own
-- lane on it (Config/Lanes); maps differ by their landing slope (each 3x the previous map's),
-- theme and payout.
-- x = the map's centre line. origin (worked out at the bottom of this file, don't set it here) =
-- the top of the standard mega ramp on that line (downhill is +Z), so that every map's park ends
-- at END_Y. Maps sit side by side on X, SPACING apart, so every map can see (and see the riders
-- on) its neighbours (the Mountain sits on the far side of the Hill Park, at -SPACING).
-- props = how many of each prop per 1000 studs of landing slope (capped by PropCap).
-- propAreas = where across the slope a prop may go: { from, to } studs from the centre line
--   (either side); anything not listed can go anywhere.
-- street = draw a road down the middle, pavements either side and houses along the outside.
-- path = a brick-lined path winding down the landing slope (amplitude/wavelength in studs),
--   starting `start` studs down it; props keep clear of it.
-- hillTrees = prop keys planted beside the mega ramp lanes (hillTreeCount of them, default 24).
-- surfaces = stripes of a different floor down the slope ({ width, color, material }, centred).
-- barrier = { height, chunk, hidden } overrides the force field ceiling (BarrierHeight) and chunk
--   length; hidden = the force field is see-through (it still stops riders).
-- propGap = extra studs kept between props. fenceMesh = Config/MeshProps key used for the
--   perimeter fence (one segment every `length` studs) instead of plain rails.
-- fenceSurface = what the plain white rails sound like when hit (Config/Surfaces kind, default wood).
-- decals = images from Config/Decals scattered on the floor ({ set, count, size, area }).
-- landing.dips = big roll-in / roll-out hollows across the whole landing slope
--   ({ at = studs down the slope, length, depth }, see Logic/MapGeometry).
-- endWall = what closes off the bottom of the park: { wall = MeshProps key, column = MeshProps key
--   between sections (optional) } or { houses = true } for a row of house fronts.
-- dress = World/Maps/<dress> lays the map's dressing out by hand (park, streets, mountain, space,
--   skate park); fences = false leaves out the plain perimeter fence (the dresser builds its own).
-- surround = rolling terrain round the part runway (World/TerrainBuilder buildSurround).
-- path.cobble = the winding path is laid by the dresser from the pack's cobble pieces.
-- terrain = the ground is Roblox terrain (World/TerrainBuilder) instead of parts: the ride line with
--   bumps on the landing, valley sides, a summit behind the start, materials by height and slope.
--   cell = grid size (studs), shell = terrain thickness, halfWidth = how far out the valley sides
--   reach, under* = how far the terrain sits below the ramp / shelf parts, iceDepth = studs below
--   the top where snow and ice stop, glacierSlope / grassSlope = degrees (steeper than grassSlope
--   is rock), shelfFlatten = how much the valley sides drop away beside the kicker shelf,
--   sideRise / wallStart = how high the valley walls climb and how far past the fence they start.
--   skirt = rock walls from the terrain's edges down to the floor: lip = how far the edges turn
--   down, thickness, step = length of each wall section.
-- Prop keys: the part-built props in World/Props and the textured meshes in Config/MeshProps.
-- costsEverything = the map costs whatever money the player has, even $0 (Logic/Progression.mapPrice):
--   Hill and Park, the map the tutorial has new players buy with what they earned on Home Street.
-- Maps.home = Home Street, the small street hill every new player starts on (the tutorial,
--   Config/Tutorial, World/TutorialBuilder): always owned, listed first in the Maps window, and ridden
--   at Logic/Location TUTORIAL rather than on a mega ramp, so it isn't in Maps.list.
local P = require(script.Parent.Palette)
local MegaRamp = require(script.Parent.MegaRamp)

local SPACING = 2000 -- studs between map centres on X (each force field box is 1620 wide)
local END_Y = -250 -- height of every map's park (the bottom of its landing slope)

-- kickerA / kickerB = colours of the small launch-ramp props; material = surface texture for the
-- ground (nil = smooth plastic). The mega ramp lanes all look the same (Config/MegaRamp).
local function theme(ground, groundDark, kickerA, kickerB, material)
	return { ground = ground, groundDark = groundDark, kickerA = kickerA, kickerB = kickerB, material = material }
end

local Maps = {
	default = "hill_park",
	-- after the tutorial's first run (its fixed starter cash), runs here pay at payoutMult
	home = { id = "home_street", nameKey = "MAP_HOME_STREET", payoutMult = 0.5 },
	PropCap = 220, -- max of one prop type on a map
	FenceSpacing = 24, -- studs between fence posts
	BarrierHeight = 6000, -- force field ceiling height above the highest ground in each stretch
	list = {
		{
			id = "hill_park", nameKey = "MAP_HILL_PARK", price = 0, costsEverything = true, level = 1, payoutMult = 1,
			x = 0, seed = 7,
			landing = { angle = 14, length = 1700, width = 420 },
			theme = theme(P.Grass, P.GrassDark, P.Coral, P.Orange, Enum.Material.Grass),
			props = {},
			dress = "Park", fences = false,
			endWall = { wall = "brickWall", column = "brickColumn" },
			path = { start = 40, width = 16, amplitude = 110, wavelength = 520, cobble = true },
			surround = {
				halfWidth = 1100, cell = 40, shell = 30, flat = 300, blend = 320, after = 700, lip = 400,
				hills = { amplitude = 140, scale = 380, rise = 170 },
				back = { height = 240, radius = 620, behind = 520 },
				rockSlope = 40,
				stream = { at = 820, depth = 9, width = 34, valley = 260, water = 5 },
				materials = {
					grass = Enum.Material.Grass, grassAlt = Enum.Material.LeafyGrass, rock = Enum.Material.Rock,
					mud = Enum.Material.Ground, bank = Enum.Material.Mud,
				},
			},
		},
		{
			id = "skate_park", nameKey = "MAP_SKATE_PARK", price = 75000, level = 12, payoutMult = 2,
			x = SPACING * 1, seed = 11,
			landing = {
				angle = 14, length = 5100, width = 420,
				-- steepest roll-in about 33 degrees, rolling out about 8 degrees uphill
				dips = {
					{ at = 1100, length = 360, depth = 45 },
					{ at = 2150, length = 320, depth = 38 },
					{ at = 3250, length = 380, depth = 48 },
					{ at = 4250, length = 320, depth = 40 },
				},
			},
			theme = theme(P.Grass, P.GrassDark, P.Grape, P.Sky, Enum.Material.Grass),
			surfaces = { { width = 270, color = P.ConcreteFloor, material = Enum.Material.Concrete } },
			props = {},
			dress = "Skate", fences = false, -- half-pipe walls instead of the fence
			decals = { set = "graffiti", count = 45, size = 34, area = { 0, 120 } },
			endWall = { wall = "brickWall" },
		},
		{
			id = "streets", nameKey = "MAP_STREETS", price = 2500000, level = 20, payoutMult = 4,
			x = SPACING * 2, seed = 23,
			landing = { angle = 14, length = 15300, width = 420 },
			theme = theme(P.Asphalt, P.Ink, P.Sun, P.Orange),
			props = {},
			dress = "Streets", fences = false,
		},
		{
			id = "mountain", nameKey = "MAP_MOUNTAIN", price = 25000000, level = 30, payoutMult = 8,
			x = -SPACING, seed = 31,
			landing = { angle = 14, length = 45900, width = 420 },
			theme = theme(P.Snow, P.Stone, P.Sky, P.White),
			props = {},
			dress = "Mountain",
			terrain = {
				cell = 40, shell = 24, halfWidth = 720,
				underRamp = 14, underShelf = 14,
				noise = { amplitude = 22, scale = 190, calmStart = 250, edgeCalm = 90, fenceClear = 20 },
				sideRise = 640, sideNoise = 150, wallStart = 30, shelfFlatten = 0.85, -- a deep ravine
				summit = { height = 1100, behind = 650, radius = 620 },
				iceDepth = 2000, glacierSlope = 38, grassSlope = 17,
				skirt = { lip = 700, thickness = 30, step = 400 },
				materials = {
					ice = Enum.Material.Glacier, snow = Enum.Material.Snow,
					rock = Enum.Material.Rock, rockAlt = Enum.Material.Slate,
					grass = Enum.Material.Grass, mud = Enum.Material.Mud,
				},
			},
		},
		{
			id = "space_station", nameKey = "MAP_SPACE", price = 250000000, level = 40, payoutMult = 16,
			x = SPACING * 4, seed = 47,
			landing = { angle = 14, length = 137700, width = 420 },
			theme = theme(P.SpaceFloor, P.Ink, P.Grape, P.Coral),
			props = {},
			dress = "Space", fences = false,
			-- the force field's ceiling stays inside the glass tube (its roof is 1014 studs up)
			barrier = { height = 600, chunk = 400, hidden = true },
			-- the harvesting tube (Logic/SpaceTube, World/Maps/Space, Controllers/SpaceHazards):
			-- floor = width of the octagon's flat bottom (the runway; every side is this long), bay = studs between frame
			-- rings; junctions = pipe junctions down the landing, each with a laser wheel: blades
			-- turning round the pipe (speed = radians/s, reach = studs from the pipe's axis, just past
			-- the floor so a blade sweeps the runway,
			-- force = how hard a blade throws you); asteroids drift round the rider (count, from
			-- ahead/behind studs, size range in studs, drift studs/s, force); ships fly up and down
			-- the tube and blow up when you touch them (max at once, a new one every `every`
			-- seconds, speed studs/s, force).
			tube = {
				floor = 420, bay = 300,
				junctions = { first = 1400, step = 2600 },
				laser = { blades = 4, speed = 0.7, reach = 512, hub = 26, thickness = 1.5, force = 210 },
				asteroids = { count = 60, ahead = 2400, behind = 500, size = { 18, 90 }, drift = 26, force = 120 },
				ships = { max = 3, every = { 4, 9 }, speed = { 120, 240 }, force = 210 },
			},
		},
	},
}

-- Each map's origin: the top of its standard mega ramp, high enough that its landing slope ends at
-- END_Y. (A copy of a map built somewhere else, like an event arena, gets its own origin on a copy
-- of its entry; MapBuilder and Logic/MapGeometry only read def.origin.)
local function drop(angle, length)
	return length * math.sin(math.rad(angle))
end
local standard = MegaRamp.standard.ramp
for _, def in Maps.list do
	def.origin = Vector3.new(def.x, END_Y + drop(standard.angle, standard.length) + drop(def.landing.angle, def.landing.length), 0)
end

return Maps
