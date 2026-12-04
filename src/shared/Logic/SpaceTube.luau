-- The Space Station's harvesting tube (Config/Maps space_station `tube`): a glass tube with an
-- octagonal cross-section whose flat bottom is the runway, and pipe junctions down the landing
-- slope with laser blades turning round them. Shared so the server (World/Maps/Space builds the
-- glass and frame) and the client (Controllers/SpaceHazards: asteroids, ships, lasers) agree.
--
-- Tube coordinates: along = studs down the landing slope from its start (on past its end across
-- the flat park), x = studs across from the centre line, y = studs up off the floor.
local SpaceTube = {}

-- The cross-section is a regular octagon standing on one flat side (the floor), the shape of the
-- Blender kit (ServerStorage.Assets.SpaceTube, assets/models/space_tube). Its centre is `middle`
-- studs up: the apothem of an octagon whose sides are all `floor` long.
local TAN = math.tan(math.rad(22.5))

function SpaceTube.middle(tube)
	return tube.floor / 2 / TAN
end

function SpaceTube.height(tube)
	return SpaceTube.middle(tube) * 2
end

-- The cross-section's corners, round from the floor's right-hand edge (Vector2 x, y).
function SpaceTube.corners(tube)
	local a = SpaceTube.middle(tube)
	local r = a / math.cos(math.rad(22.5))
	local list = {}
	for k = 0, 7 do
		local t = math.rad(-67.5 + 45 * k)
		table.insert(list, Vector2.new(r * math.cos(t), a + r * math.sin(t)))
	end
	return list
end

-- Half the tube's width at height y: widening at 45 degrees off the floor, straight up the
-- side walls, then closing in again under the roof.
function SpaceTube.halfWidth(tube, y)
	local w, a = tube.floor / 2, SpaceTube.middle(tube)
	y = math.clamp(y, 0, a * 2)
	if y < a - w then
		return w + y
	elseif y > a + w then
		return w + (a * 2 - y)
	end
	return a
end

-- The floor's centre at `along`: X across, Y up off the floor, Z down the tube.
function SpaceTube.frame(g, along)
	if along <= g.landLength then
		return CFrame.fromMatrix(g.landStart + g.landDown * along, Vector3.xAxis, g.landNormal)
	end
	return CFrame.fromMatrix(g.landEnd + Vector3.new(0, 0, along - g.landLength), Vector3.xAxis, Vector3.yAxis)
end

-- A world position in tube coordinates (along, x, y). Only meaningful over the landing.
function SpaceTube.toTube(g, position)
	local offset = position - g.landStart
	return offset:Dot(g.landDown), offset.X, offset:Dot(g.landNormal)
end

-- Studs down the landing of each pipe junction (and its laser wheel).
function SpaceTube.junctions(tube, g)
	local list = {}
	for along = tube.junctions.first, g.landLength - tube.junctions.step / 2, tube.junctions.step do
		table.insert(list, along)
	end
	return list
end

-- Junction i's hub: on the pipe's axis (its X axis runs across the tube).
function SpaceTube.hub(tube, g, along)
	return SpaceTube.frame(g, along) * CFrame.new(0, SpaceTube.middle(tube), 0)
end

-- Turn (radians) of junction i's laser wheel at a server time: the same for every player.
function SpaceTube.laserTurn(tube, i, now)
	local laser = tube.laser
	local direction = if i % 2 == 0 then 1 else -1
	return direction * laser.speed * now + i * 1.7
end

return SpaceTube
