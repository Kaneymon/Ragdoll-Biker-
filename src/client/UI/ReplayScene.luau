-- Builds the payout replay's scene (UI/ReplayWindow) inside a WorldModel: copies of the rider, the
-- bike and the moving props that Controllers/ImpactRecorder recorded, the map parts round the hit
-- (nearest first, capped), and a low-poly stand-in for any Roblox terrain there, because terrain
-- can't go in a viewport. Parts streamed out (StreamingEnabled) simply aren't found, so they're
-- skipped. Copies are made a batch per frame so the payout sheet doesn't hitch as it opens.
-- Tuning in Config/PayoutFx Replay.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PayoutFx = require(Shared.Config.PayoutFx)
local Ground = require(Shared.Logic.Ground)
local VisualCopy = require(Shared.Util.VisualCopy)
local ImpactRecorder = require(script.Parent.Parent.Controllers.ImpactRecorder)

local ReplayScene = {}

local R = PayoutFx.Replay
local TAG = ImpactRecorder.TAG
local WEDGE_THICKNESS = 0.2

-- Where the hit happened: the hit part (else the head) in the frame nearest the hit.
local function hitPoint(replay)
	local nearest, gap = replay.frames[1], math.huge
	for _, frame in replay.frames do
		local d = math.abs(frame.t - replay.hitAt)
		if d < gap then
			nearest, gap = frame, d
		end
	end
	local cf = (replay.hitPart and nearest.cf[replay.hitPart]) or nearest.cf[replay.head]
	return if cf then cf.Position else nil
end

-- The box to look for map parts in: round where the head goes near the hit, never too big.
local function searchBox(replay, centre)
	local low, high = centre, centre
	for _, frame in replay.frames do
		local cf = frame.cf[replay.head]
		if cf and math.abs(frame.t - replay.hitAt) <= R.StaticWindow then
			low, high = low:Min(cf.Position), high:Max(cf.Position)
		end
	end
	local margin = Vector3.one * R.StaticMargin
	low, high = low - margin, high + margin
	local size, middle = high - low, (low + high) / 2
	local function axis(s, m, c)
		if s > R.StaticMaxBox then
			return R.StaticMaxBox, c -- too long: centre this side on the hit instead
		end
		return s, m
	end
	local sx, mx = axis(size.X, middle.X, centre.X)
	local sy, my = axis(size.Y, middle.Y, centre.Y)
	local sz, mz = axis(size.Z, middle.Z, centre.Z)
	return CFrame.new(mx, my, mz), Vector3.new(sx, sy, sz)
end

-- How far a part's box is from a point (0 inside it).
local function distanceTo(part, point)
	local rel = part.CFrame:PointToObjectSpace(point)
	local half = part.Size / 2
	local inside = Vector3.new(math.clamp(rel.X, -half.X, half.X), math.clamp(rel.Y, -half.Y, half.Y), math.clamp(rel.Z, -half.Z, half.Z))
	return (rel - inside).Magnitude
end

-- The map's parts round the hit, nearest first, at most `budget`.
local function mapParts(replay, centre, budget)
	if budget <= 0 then
		return {}
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = Ground.instances()
	local boxCFrame, boxSize = searchBox(replay, centre)
	local found = {}
	for _, part in Workspace:GetPartBoundsInBox(boxCFrame, boxSize, params) do
		if part ~= Workspace.Terrain and part.Transparency < 0.98 then
			table.insert(found, { part = part, distance = distanceTo(part, centre) })
		end
	end
	table.sort(found, function(a, b)
		return a.distance < b.distance
	end)
	local out = {}
	for i = 1, math.min(budget, #found) do
		out[i] = found[i].part
	end
	return out
end

-- Terrain stand-in ------------------------------------------------------------------------------
local function terrainLook(material)
	local terrain = Workspace.Terrain
	if material == Enum.Material.Water then
		return terrain.WaterColor, Enum.Material.Glass, 0.25
	end
	local ok, color = pcall(terrain.GetMaterialColor, terrain, material)
	return (if ok then color else Color3.fromRGB(110, 130, 90)), material, 0
end

local function wedge(folder, material)
	local color, look, transparency = terrainLook(material)
	local part = Instance.new("WedgePart")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Color = color
	part.Transparency = transparency
	if not pcall(function()
		part.Material = look
	end) then
		part.Material = Enum.Material.SmoothPlastic
	end
	part.Parent = folder
	return part
end

-- A flat triangle a-b-c from two wedges (split at the foot of the height onto the longest side).
local function triangle(folder, a, b, c, material)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local normal = ac:Cross(ab)
	if normal.Magnitude < 1e-4 or bc.Magnitude < 1e-4 then
		return 0 -- no area
	end
	local right = normal.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local first = wedge(folder, material)
	first.Size = Vector3.new(WEDGE_THICKNESS, height, math.abs(ab:Dot(back)))
	first.CFrame = CFrame.fromMatrix((a + b) / 2, right, up, back)
	local second = wedge(folder, material)
	second.Size = Vector3.new(WEDGE_THICKNESS, height, math.abs(ac:Dot(back)))
	second.CFrame = CFrame.fromMatrix((a + c) / 2, -right, up, -back)
	return 2
end

-- A grid of terrain heights round the hit, drawn as triangles. Returns how many parts it made.
local function terrain(folder, centre, budget)
	local T = R.Terrain
	if not T.Enabled or budget < 4 then
		return 0
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local n, cell = T.Cells, T.CellSize
	local half = n * cell / 2
	local down = Vector3.new(0, -(T.Above + T.Below), 0)
	local grid = {}
	for i = 0, n do
		grid[i] = {}
		for j = 0, n do
			local from = Vector3.new(centre.X - half + i * cell, centre.Y + T.Above, centre.Z - half + j * cell)
			grid[i][j] = Workspace:Raycast(from, down, params) or false
		end
	end
	local made = 0
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local a, b, c, d = grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]
			if a and b and c and d and made + 4 <= budget then
				made += triangle(folder, a.Position, b.Position, c.Position, a.Material)
				made += triangle(folder, a.Position, c.Position, d.Position, c.Material)
			end
		end
	end
	return made
end

-- Builds the scene into `world` (a WorldModel). alive() says whether it's still wanted (it's
-- checked after every batch). Returns { [index] = copy } for the recorded parts, or nil if it was
-- cancelled. The copies start where their templates were; the player moves them.
function ReplayScene.build(replay, world, alive)
	local actors = replay.templates:Clone()
	actors.Parent = world
	local parts, used = {}, 0
	for _, part in actors:GetDescendants() do
		if part:IsA("BasePart") then
			used += 1
			local index = part:GetAttribute(TAG)
			if index then
				parts[index] = part
			end
		end
	end
	local centre = hitPoint(replay)
	if not centre then
		return parts
	end
	task.wait()
	if not alive() then
		return nil
	end

	local ground = Instance.new("Folder")
	ground.Name = "Terrain"
	ground.Parent = world
	used += terrain(ground, centre, R.MaxParts - used)

	local map = Instance.new("Folder")
	map.Name = "Map"
	map.Parent = world
	for i, part in mapParts(replay, centre, math.min(R.MaxStatic, R.MaxParts - used)) do
		if part.Parent then -- (streamed out since the search)
			local copy = VisualCopy.part(part)
			if copy then
				copy.Parent = map
			end
		end
		if i % R.BuildBatch == 0 then
			task.wait()
			if not alive() then
				return nil
			end
		end
	end
	return parts
end

return ReplayScene
