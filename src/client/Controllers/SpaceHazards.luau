-- The Space Station's moving hazards, each player's own (Config/Maps space_station `tube`,
-- Logic/SpaceTube): asteroids drifting through the tube round you, cargo ships flying up and down
-- it, and laser wheels turning round the pipe junctions. The lasers chop asteroids into smaller
-- pieces (the small ones burst) and blow up ships that fly into them. Touching a laser, an
-- asteroid or a ship throws you like an exploder (Controllers/Blast, which also hurts). The laser
-- wheels turn by the server clock, so every player sees them in the same place.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Location = require(Shared.Logic.Location)
local MapGeometry = require(Shared.Logic.MapGeometry)
local SpaceTube = require(Shared.Logic.SpaceTube)
local Ragdoll = require(Shared.Logic.Ragdoll)
local Vfx = require(Shared.Services.Vfx)
local State = require(script.Parent.Parent.State)
local BikeController = require(script.Parent.BikeController)
local RagdollController = require(script.Parent.RagdollController)
local Blast = require(script.Parent.Blast)

local SpaceHazards = {}

local MAP = "space_station"
local RIDER_RADIUS = 4
local HIT_COOLDOWN = 1.2 -- seconds between throws, so one hazard doesn't throw you twice
local LASER_RANGE = 3600 -- laser wheels are shown this far up and down the tube from you
local CHOP_SIZE = 16 -- asteroids smaller than this burst instead of splitting
local LASER_RED = Color3.fromRGB(255, 40, 46)

local def, g, tube = nil, nil, nil
local folder = nil -- everything shown, under the camera
local asteroids = {} -- { model, along, x, y, velocity (Vector3 x, y, along), spin, turn (CFrame), radius }
local ships = {} -- { model, along, x, y, speed, phase }
local wheels = {} -- junction index -> { blades = { parts } }
local junctions = {}
local nextShip = 0
local lastHit = 0
local rng = Random.new()

local function riderPart()
	local character = RagdollController.character()
	return if character then Ragdoll.core(character) else BikeController.chassis()
end

local function active()
	return Location.of(Players.LocalPlayer) == Location.RAMP and State.profile ~= nil and State.profile.maps.selected == MAP
end

local function throw(origin, force, direction)
	local now = os.clock()
	if now - lastHit < HIT_COOLDOWN then
		return
	end
	lastHit = now
	Blast.launch(origin, force, direction.Unit)
end

-- World CFrame of a spot in tube coordinates.
local function place(along, x, y)
	return SpaceTube.frame(g, along) * CFrame.new(x, y, 0)
end

---------------------------------------------------------------- asteroids

local function keepInside(a)
	local half = SpaceTube.halfWidth(tube, a.y) - a.radius - 6
	if math.abs(a.x) > half then
		a.x = math.sign(a.x) * half
		a.velocity = Vector3.new(-a.velocity.X, a.velocity.Y, a.velocity.Z)
	end
	local top = SpaceTube.height(tube) - a.radius - 6
	if a.y < a.radius + 4 or a.y > top then
		a.y = math.clamp(a.y, a.radius + 4, top)
		a.velocity = Vector3.new(a.velocity.X, -a.velocity.Y, a.velocity.Z)
	end
end

local function spawnAsteroid(along, size, x, y, velocity)
	local templates = ReplicatedStorage.SpaceKit.Asteroids:GetChildren()
	local model = templates[rng:NextInteger(1, #templates)]:Clone()
	local _, extents = model:GetBoundingBox()
	model:ScaleTo(model:GetScale() * size / math.max(extents.X, extents.Y, extents.Z))
	local radius = size * 0.45
	local spec = tube.asteroids
	local a = {
		model = model,
		along = along,
		x = x or rng:NextNumber(-tube.floor, tube.floor),
		y = y or rng:NextNumber(radius + 10, SpaceTube.height(tube) - radius - 10),
		velocity = velocity or Vector3.new(rng:NextNumber(-1, 1) * spec.drift * 0.5, rng:NextNumber(-1, 1) * spec.drift * 0.3, rng:NextNumber(-1, 1) * spec.drift),
		spin = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)).Unit * rng:NextNumber(0.2, 0.9),
		turn = CFrame.Angles(rng:NextNumber(0, 6.3), rng:NextNumber(0, 6.3), rng:NextNumber(0, 6.3)),
		radius = radius,
	}
	keepInside(a)
	model.Parent = folder
	table.insert(asteroids, a)
	return a
end

local function burst(position, scale)
	Vfx.burst("Explosion", position, scale)
end

-- A laser (or the rider) broke it: split it in two, or burst it if it's small.
local function chop(i, across)
	local a = table.remove(asteroids, i)
	local position = a.model:GetPivot().Position
	a.model:Destroy()
	burst(position, math.clamp(a.radius / 20, 0.4, 1.5))
	local size = a.radius / 0.45
	if size * 0.62 >= CHOP_SIZE and #asteroids < tube.asteroids.count * 1.4 then
		for _, side in { -1, 1 } do
			local push = across * side * rng:NextNumber(14, 30)
			spawnAsteroid(a.along + push.Z, size * 0.62, a.x + push.X, a.y + push.Y, a.velocity + push)
		end
	end
end

---------------------------------------------------------------- ships

local function spawnShip(viewAlong)
	local spec = tube.ships
	local model = ReplicatedStorage.SpaceKit.CargoShip:Clone()
	local towards = rng:NextNumber() < 0.5 -- flying up the tube towards you, or down it ahead of you
	local speed = rng:NextNumber(spec.speed[1], spec.speed[2]) * (if towards then -1 else 1)
	local y = rng:NextNumber(90, SpaceTube.height(tube) - 120)
	local half = SpaceTube.halfWidth(tube, y) - 50
	table.insert(ships, {
		model = model,
		along = viewAlong + (if towards then rng:NextNumber(1600, 2600) else rng:NextNumber(300, 900)),
		x = rng:NextNumber(-half, half),
		y = y,
		speed = speed,
		phase = rng:NextNumber(0, 6.3),
	})
	model.Parent = folder
end

local function explodeShip(i)
	local ship = table.remove(ships, i)
	local position = ship.model:GetPivot().Position
	ship.model:Destroy()
	burst(position, 2.2)
end

---------------------------------------------------------------- lasers

local function buildWheel()
	local laser = tube.laser
	local length = laser.reach - laser.hub
	local blades = {}
	for _ = 1, laser.blades do
		local blade = Instance.new("Model")
		blade.Name = "LaserBlade"
		local function part(name, size, offset, transparency)
			local p = Instance.new("Part")
			p.Name = name
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Material = Enum.Material.Neon
			p.Color = LASER_RED
			p.Transparency = transparency
			p.Size = size
			p:SetAttribute("Offset", offset)
			p.Parent = blade
			return p
		end
		-- the kit's blade (World/Maps/Space: the Blender mesh, radial along +Y from 26 to 372 studs),
		-- stretched to this wheel's hub and reach
		local mesh = ReplicatedStorage.SpaceKit:FindFirstChild("LaserBlade")
		if mesh then
			local stretch = length / (372 - 26)
			for _, source in mesh:GetChildren() do
				if source:IsA("BasePart") then
					local p = source:Clone()
					p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
					p.Size = Vector3.new(source.Size.X, source.Size.Y * stretch, source.Size.Z)
					p:SetAttribute("Offset", Vector3.new(source.Position.X, laser.hub + (source.Position.Y - 26) * stretch, source.Position.Z))
					p.Parent = blade
				end
			end
			blade.Parent = folder
			table.insert(blades, blade)
			continue
		end
		-- (no kit blade) a see-through sheet with a hatching of brighter beams across it, and a hot edge
		part("Sheet", Vector3.new(tube.floor, length, laser.thickness * 0.4), Vector3.new(0, laser.hub + length / 2, 0), 0.85)
		for k = 0, 7 do
			local x = -tube.floor / 2 + tube.floor * (k + 0.5) / 8
			part("Hatch", Vector3.new(0.7, length, laser.thickness * 0.6), Vector3.new(x, laser.hub + length / 2, 0), 0.25)
		end
		for k = 1, 4 do
			part("Hatch", Vector3.new(tube.floor, 0.7, laser.thickness * 0.6), Vector3.new(0, laser.hub + length * k / 4.5, 0), 0.35)
		end
		part("Edge", Vector3.new(tube.floor, 1.6, laser.thickness), Vector3.new(0, laser.reach - 0.8, 0), 0)
		blade.Parent = folder
		table.insert(blades, blade)
	end
	return { blades = blades }
end

local function bladeTurns(i, now)
	local laser = tube.laser
	local base = SpaceTube.laserTurn(tube, i, now)
	local list = {}
	for k = 0, laser.blades - 1 do
		list[k + 1] = base + k * math.pi * 2 / laser.blades
	end
	return list
end

-- Is a point (world) inside one of junction i's blades? Returns the way the blade is sweeping.
local function inBlade(hub, turns, point, margin)
	local laser = tube.laser
	local q = hub:PointToObjectSpace(point)
	if math.abs(q.X) > tube.floor then
		return nil
	end
	local r = math.sqrt(q.Y * q.Y + q.Z * q.Z)
	if r < laser.hub or r > laser.reach + margin then
		return nil
	end
	local angle = math.atan2(q.Z, q.Y)
	for _, turn in turns do
		local diff = (angle - turn + math.pi) % (math.pi * 2) - math.pi
		if math.abs(diff) * r < laser.thickness / 2 + margin then
			local sweep = if (turns.index or 0) % 2 == 0 then 1 else -1 -- the way it turns (Logic/SpaceTube)
			return hub:VectorToWorldSpace(Vector3.new(0, -math.sin(turn), math.cos(turn)) * sweep)
		end
	end
	return nil
end

---------------------------------------------------------------- the frame step

local function clear()
	for _, a in asteroids do
		a.model:Destroy()
	end
	for _, ship in ships do
		ship.model:Destroy()
	end
	for _, wheel in wheels do
		for _, blade in wheel.blades do
			blade:Destroy()
		end
	end
	asteroids, ships, wheels = {}, {}, {}
	if folder then
		folder:Destroy()
		folder = nil
	end
end

local function step(dt)
	if not active() or not ReplicatedStorage:FindFirstChild("SpaceKit") then
		if folder then
			clear()
		end
		return
	end
	if folder and folder.Parent ~= Workspace.CurrentCamera then -- the camera was replaced
		clear()
	end
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "SpaceHazards"
		folder.Parent = Workspace.CurrentCamera
	end
	dt = math.min(dt, 0.1)
	local now = Workspace:GetServerTimeNow()
	local riding = State.phase == "Ragdoll" or State.isRiding()
	local rider = if riding then riderPart() else nil
	local viewPoint = if rider then rider.Position else Workspace.CurrentCamera.Focus.Position
	local viewAlong = math.clamp(SpaceTube.toTube(g, viewPoint), 0, g.landLength)
	local spec = tube.asteroids

	-- laser wheels near you
	local hubs = {}
	for i, along in junctions do
		local near = math.abs(along - viewAlong) < LASER_RANGE
		if near and not wheels[i] then
			wheels[i] = buildWheel()
		elseif not near and wheels[i] then
			for _, blade in wheels[i].blades do
				blade:Destroy()
			end
			wheels[i] = nil
		end
		if wheels[i] then
			local hub = SpaceTube.hub(tube, g, along)
			local turns = bladeTurns(i, now)
			turns.index = i
			for k, blade in wheels[i].blades do
				local frame = hub * CFrame.Angles(turns[k], 0, 0)
				for _, part in blade:GetChildren() do
					part.CFrame = frame * CFrame.new(part:GetAttribute("Offset"))
				end
			end
			table.insert(hubs, { hub = hub, turns = turns, along = along })
		end
	end

	-- asteroids: keep the field full round you, move them, chop them on the lasers
	local count = 0
	for _, a in asteroids do
		if a.radius >= CHOP_SIZE * 0.45 then
			count += 1
		end
	end
	local first = #asteroids == 0
	while count < spec.count do
		local along = if first then viewAlong + rng:NextNumber(-spec.behind, spec.ahead) else viewAlong + rng:NextNumber(spec.ahead * 0.75, spec.ahead)
		if along > 0 and along < g.landLength then
			spawnAsteroid(along, rng:NextNumber(spec.size[1], spec.size[2]))
		end
		count += 1
	end
	for i = #asteroids, 1, -1 do
		local a = asteroids[i]
		a.x += a.velocity.X * dt
		a.y += a.velocity.Y * dt
		a.along += a.velocity.Z * dt
		keepInside(a)
		if a.along < viewAlong - spec.behind or a.along > viewAlong + spec.ahead + 400 or a.along < 0 or a.along > g.landLength then
			a.model:Destroy()
			table.remove(asteroids, i)
			continue
		end
		a.turn *= CFrame.fromAxisAngle(a.spin, a.spin.Magnitude * dt)
		local frame = place(a.along, a.x, a.y)
		a.model:PivotTo(frame * a.turn)
		local chopped = false
		for _, h in hubs do
			if math.abs(h.along - a.along) < tube.laser.reach + a.radius then
				local sweep = inBlade(h.hub, h.turns, frame.Position, a.radius * 0.6)
				if sweep then
					chop(i, frame:VectorToObjectSpace(sweep))
					chopped = true
					break
				end
			end
		end
		if not chopped and rider and (frame.Position - rider.Position).Magnitude < a.radius + RIDER_RADIUS then
			local away = rider.Position - frame.Position
			throw(frame.Position, spec.force, away + frame.UpVector * away.Magnitude * 0.5)
			chop(i, Vector3.xAxis)
		end
	end

	-- ships
	if now > nextShip then
		nextShip = now + rng:NextNumber(tube.ships.every[1], tube.ships.every[2])
		if #ships < tube.ships.max then
			spawnShip(viewAlong)
		end
	end
	for i = #ships, 1, -1 do
		local ship = ships[i]
		ship.along += ship.speed * dt
		ship.phase += dt
		if math.abs(ship.along - viewAlong) > 3200 or ship.along < 0 or ship.along > g.landLength then
			ship.model:Destroy()
			table.remove(ships, i)
			continue
		end
		local bob = math.sin(ship.phase * 0.9) * 6
		local roll = math.sin(ship.phase * 0.6) * 0.12
		local facing = if ship.speed > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity -- nose (-Z) along its way
		local frame = place(ship.along, ship.x, ship.y + bob) * facing * CFrame.Angles(0, 0, roll)
		ship.model:PivotTo(frame)
		local hit = false
		for _, h in hubs do
			if math.abs(h.along - ship.along) < tube.laser.reach + 40 and inBlade(h.hub, h.turns, frame.Position, 16) then
				explodeShip(i)
				hit = true
				break
			end
		end
		if not hit and rider and (frame.Position - rider.Position).Magnitude < 34 + RIDER_RADIUS then
			local away = rider.Position - frame.Position
			explodeShip(i)
			throw(frame.Position, tube.ships.force, away + frame.UpVector * away.Magnitude * 0.6)
		end
	end

	-- the lasers on you
	if rider then
		for _, h in hubs do
			if math.abs(h.along - viewAlong) < tube.laser.reach + 10 then
				local sweep = inBlade(h.hub, h.turns, rider.Position, RIDER_RADIUS)
				if sweep then
					burst(rider.Position, 0.8)
					throw(rider.Position, tube.laser.force, sweep + h.hub.UpVector * 0.4)
					break
				end
			end
		end
	end
end

function SpaceHazards.start()
	def = MapGeometry.def(MAP)
	g = MapGeometry.get(def)
	tube = def.tube
	if not tube then
		return
	end
	junctions = SpaceTube.junctions(tube, g)
	RunService.Heartbeat:Connect(step)
end

return SpaceHazards
