-- Wooden mega ramp pieces in the Config/MegaRamp look (chipboard decks, metal barriers, curved
-- kickers with metal side walls). Used for each player's own mega ramp lane (World/LaneBuilder, built
-- on their client) and the lobby obby (built on the server).
-- Directions: `forward` = the way riders go along the piece, `up` = the riding surface's normal.
-- The barrier mesh lives in ServerStorage.Assets, which clients can't see, so the server copies it
-- to ReplicatedStorage.RampAssets at start (RampKit.shareAssets) for clients to build with.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local MegaRamp = require(ReplicatedStorage.Shared.Config.MegaRamp)
local Build = require(script.Parent.Build)

local RampKit = {}

local OVERLAP = 0.4 -- pieces overlap a little so there are no cracks between them
local CLIENT_ASSETS = "RampAssets" -- ReplicatedStorage folder with the barrier mesh for clients

-- The barrier model to clone (nil on a client before the server has shared it).
local function barrierTemplate()
	local spec = MegaRamp.barrier
	if RunService:IsServer() then
		return ServerStorage.Assets[spec.folder][spec.mesh]
	end
	local shared = ReplicatedStorage:FindFirstChild(CLIENT_ASSETS)
	return shared and shared:FindFirstChild(spec.mesh)
end

-- Server: copies the barrier mesh where clients can clone it (call once at start).
function RampKit.shareAssets()
	local folder = ReplicatedStorage:FindFirstChild(CLIENT_ASSETS) or Instance.new("Folder")
	folder.Name = CLIENT_ASSETS
	local spec = MegaRamp.barrier
	if not folder:FindFirstChild(spec.mesh) then
		ServerStorage.Assets[spec.folder][spec.mesh]:Clone().Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

-- Client: waits (up to `timeout` seconds) until the server has shared the barrier mesh.
function RampKit.waitForAssets(timeout: number?): boolean
	local folder = ReplicatedStorage:WaitForChild(CLIENT_ASSETS, timeout or 30)
	return folder ~= nil and folder:WaitForChild(MegaRamp.barrier.mesh, timeout or 30) ~= nil
end

-- A chipboard part (tiled = split if too big for one part).
function RampKit.wood(props, tiled)
	local look = MegaRamp.surface
	props.Material, props.MaterialVariant, props.Color = look.material, look.variant, look.color
	return if tiled then Build.tiled(props) else Build.part(props)
end

local function barrierFolder(parent)
	return parent:FindFirstChild("Barriers") or Build.model("Barriers", parent)
end

-- Stretches a barrier model along its length (its Z axis) by `factor`.
local function stretchBarrier(barrier, factor)
	local pivot = barrier:GetPivot()
	for _, part in barrier:GetDescendants() do
		if part:IsA("BasePart") then
			local offset = pivot:ToObjectSpace(part.CFrame)
			part.Size = Vector3.new(part.Size.X, part.Size.Y, part.Size.Z * factor)
			part.CFrame = pivot * (offset.Rotation + Vector3.new(offset.X, offset.Y, offset.Z * factor))
		end
	end
end

-- Metal barrier sections along a straight line from `from`, `length` studs along `forward`.
-- stretch = each section is the barrier mesh stretched this much along the line (fewer parts on
-- long runs; default 1). No barriers when the mesh isn't there (a client before the server shared it).
function RampKit.barrierLine(parent, from, forward, up, length, stretch)
	local spec = MegaRamp.barrier
	local template = barrierTemplate()
	if not template then
		return
	end
	local folder = barrierFolder(parent)
	local count = math.max(1, math.ceil(length / (spec.length * (stretch or 1)) - 0.25))
	local step = length / count
	for i = 1, count do
		local barrier = template:Clone()
		if stretch and stretch ~= 1 then
			stretchBarrier(barrier, step / spec.length)
		end
		barrier:PivotTo(CFrame.lookAt(from + forward * (step * (i - 0.5)), from + forward * (step * i), up))
		barrier.Parent = folder
	end
end

-- A straight deck whose top surface starts at `from` and runs `length` studs along `forward`
-- (which may slope), with barriers down both sides (stretched by `barrierStretch`, default 1).
-- Returns where the top surface ends.
function RampKit.deck(parent, name, from, forward, up, length, width, thickness, barrierStretch)
	local right = up:Cross(forward).Unit
	local centre = from + forward * (length / 2) - up * (thickness / 2)
	RampKit.wood({ Name = name, Size = Vector3.new(width, thickness, length + OVERLAP), CFrame = CFrame.fromMatrix(centre, right, up), Parent = parent }, true)
	for _, side in { -1, 1 } do
		RampKit.barrierLine(parent, from + right * (side * (width / 2 + MegaRamp.barrier.inset)), forward, up, length, barrierStretch)
	end
	return from + forward * length
end

-- A curved launch kicker starting flat at `start` heading `forward` (horizontal), bending up to
-- `endAngle` degrees on a circle of `radius`. Segments are tagged Launch (the bike flies off).
-- Returns the lip (top edge) and the launch direction.
function RampKit.kicker(parent, start, forward, width, radius, endAngle, segments, depth)
	local side = MegaRamp.kickerSide
	local right = Vector3.yAxis:Cross(forward).Unit
	local centre = start + Vector3.yAxis * radius
	local e = math.rad(endAngle)
	local function arcPoint(phi)
		return centre - Vector3.yAxis * (radius * math.cos(phi)) + forward * (radius * math.sin(phi))
	end
	for i = 0, segments - 1 do
		local a, b = arcPoint(e * i / segments), arcPoint(e * (i + 1) / segments)
		local along = (b - a).Unit
		local up = along:Cross(right)
		local mid = (a + b) / 2
		local length = (b - a).Magnitude + OVERLAP
		local segment = RampKit.wood({ Name = "Kicker", Size = Vector3.new(width, depth, length), CFrame = CFrame.fromMatrix(mid - up * (depth / 2), right, up), Parent = parent })
		segment:SetAttribute("Launch", true)
		for _, x in { -1, 1 } do -- metal side walls follow the curve
			local offset = right * (x * (width / 2 + side.thickness / 2))
			Build.part({ Name = "KickerSide", Size = Vector3.new(side.thickness, side.height, length), CFrame = CFrame.fromMatrix(mid + offset + up * (side.height / 2), right, up), Material = side.material, Color = side.color, Parent = parent })
		end
	end
	local lip = arcPoint(e)
	return lip, (forward * math.cos(e) + Vector3.yAxis * math.sin(e)).Unit
end

return RampKit
