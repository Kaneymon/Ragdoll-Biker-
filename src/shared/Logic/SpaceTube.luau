-- The Space Station's harvesting tube (Config/Maps space_station `tube`): a glass tube with a
-- hexagonal cross-section whose flat bottom is the runway, and pipe junctions down the landing
-- slope with laser blades turning round them. Shared so the server (World/Maps/Space builds the
-- glass and frame) and the client (Controllers/SpaceHazards: asteroids, ships, lasers) agree.
--
-- Tube coordinates: along = studs down the landing slope from its start (on past its end across
-- the flat park), x = studs across from the centre line, y = studs up off the floor.
local SpaceTube = {}

-- The cross-section's corners, round from the floor's right-hand edge (Vector2 x, y).
function SpaceTube.corners(tube)
	local w = tube.floor / 2
	local mid = tube.floor * math.sin(math.rad(60))
	return {
		Vector2.new(w, 0), Vector2.new(w * 2, mid), Vector2.new(w, mid * 2),
		Vector2.new(-w, mid * 2), Vector2.new(-w * 2, mid), Vector2.new(-w, 0),
	}
end

-- Height of the widest point (where the junction pipes cross), and of the roof.
function SpaceTube.middle(tube)
	return tube.floor * math.sin(math.rad(60))
end

function SpaceTube.height(tube)
	return SpaceTube.middle(tube) * 2
end

-- Half the tube's width at height y.
function SpaceTube.halfWidth(tube, y)
	local w, mid = tube.floor / 2, SpaceTube.middle(tube)
	local t = math.clamp(y / mid, 0, 2)
	return if t <= 1 then w * (1 + t) else w * (3 - t)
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
