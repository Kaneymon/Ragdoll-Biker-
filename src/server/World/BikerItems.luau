-- Puts the worn biker items (Config/BikerItems) on a rider, R15 or R6: each one welded to its body
-- part (Config/BikerItemModels says where and how) inside a "BikerItems" model in the character.
-- The ragdoll leaves them alone: it only changes the body's own parts and its Motor6D /
-- AnimationConstraint joints, and these are Welds, so the items stay on in a ragdoll and fly off
-- with a popped limb. Each item is the uploaded mesh when there is one (an imported template in
-- ServerStorage.Assets.BikerItems, or mesh.meshId), otherwise a placeholder built from parts.
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local BikerItemsConfig = require(Shared.Config.BikerItems)
local Models = require(Shared.Config.BikerItemModels)
local Build = require(script.Parent.Build)

local BikerItems = {}

local ROOT_NAME = "ItemRoot" -- not "Root": Logic/Joints finds the body's joints by name
local ROOT_SIZE = Vector3.one * 0.2
local SHAPES = { Block = Enum.PartType.Block, Ball = Enum.PartType.Ball, Cylinder = Enum.PartType.Cylinder }
local SHEEN_ATTRIBUTE = "BaseReflectance" -- a body part's own Reflectance while the sheen is on
local DROP = { "JointInstance", "WeldConstraint", "Humanoid", "AnimationController", "LuaSourceContainer" }

local meshes = {} -- id -> part to copy the mesh from, false = none (nil = not looked up yet)
local loading = {} -- id -> true while its mesh is being made
local versions = setmetatable({}, { __mode = "k" }) -- character -> how many dress calls so far

local function largest(v: Vector3)
	return math.max(v.X, v.Y, v.Z)
end

local function weld(part0, part1, c0, name)
	local joint = Instance.new("Weld")
	joint.Name = name or "ItemWeld"
	joint.Part0 = part0
	joint.Part1 = part1
	joint.C0 = c0
	joint.Parent = part1
	return joint
end

local function loose(part)
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
end

local function newPart(props, parent, className: string?)
	props.Anchored = false
	props.Massless = true
	local part = Build.decor(props, className)
	part.Parent = parent
	return part
end

-- Mesh sources ----------------------------------------------------------------
-- Bones for a runtime mesh that came without them (positions from the manifest, mesh space =
-- item space round the mesh's centre).
local function addBones(part, model)
	local made, heads = {}, {}
	for _, spec in model.bones do
		local bone = Instance.new("Bone")
		bone.Name = spec.name
		bone.Position = spec.head - (if spec.parent then heads[spec.parent] else model.mesh.centre)
		bone.Parent = if spec.parent then made[spec.parent] else part
		made[spec.name], heads[spec.name] = bone, spec.head
	end
end

local function loadMesh(id, model)
	local assets = ServerStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild(Models.Folder)
	local template = folder and folder:FindFirstChild(model.template)
	if template then
		local main = if template:IsA("MeshPart") then template else template:FindFirstChildWhichIsA("MeshPart", true)
		if main then
			return template
		end
		warn("[BikerItems] template " .. model.template .. " has no MeshPart")
	end
	local mesh = model.mesh
	if mesh.meshId == "" then
		return nil
	end
	local ok, made = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromUri(mesh.meshId))
	if not ok then
		warn("[BikerItems] mesh for " .. id .. " failed:", made)
		return nil
	end
	if mesh.colorMap ~= "" then
		local maps = { ColorMap = Content.fromUri(mesh.colorMap) }
		if mesh.normalMap ~= "" then
			maps.NormalMap = Content.fromUri(mesh.normalMap)
		end
		local okLook, look = pcall(AssetService.CreateSurfaceAppearanceAsync, AssetService, maps)
		if okLook then
			look.Parent = made
		else
			made.TextureID = mesh.colorMap
		end
	end
	if model.bones and not made:FindFirstChildWhichIsA("Bone", true) then
		addBones(made, model)
	end
	return made
end

-- What an item's mesh is copied from (a template or a runtime MeshPart), or nil for the placeholder.
local function meshFor(id, model)
	while loading[id] do
		task.wait()
	end
	if meshes[id] == nil then
		loading[id] = true
		local ok, result = pcall(loadMesh, id, model)
		loading[id] = nil
		meshes[id] = ok and result or false
	end
	return meshes[id] or nil
end

-- Building ----------------------------------------------------------------------
-- Items grow with the body part they sit on (width and depth against Models.Reference).
local function scaleOf(part, name)
	local ref = Models.Reference[name]
	if not ref then
		return 1
	end
	return (part.Size.X / ref.X + part.Size.Z / ref.Z) / 2
end

local function scaled(cf: CFrame, scale)
	return CFrame.new(cf.Position * scale) * cf.Rotation
end

-- A copy of the mesh (and anything else in its template), sized to mesh.size x scale with its
-- bounding box at mesh.centre, everything welded to root.
local function addMesh(source, model, scale, root, item)
	local copy = source:Clone()
	local main = if copy:IsA("MeshPart") then copy else copy:FindFirstChildWhichIsA("MeshPart", true)
	local fit = scale * largest(model.mesh.size) / largest(main.Size)
	local mainCF = main.CFrame
	local place = CFrame.new(model.mesh.centre * scale)
	local things = copy:GetDescendants()
	table.insert(things, 1, copy)
	for _, thing in things do
		if thing:IsA("BasePart") then
			local at = place * scaled(mainCF:ToObjectSpace(thing.CFrame), fit)
			thing.Size *= fit
			loose(thing)
			thing.CFrame = root.CFrame * at
			weld(root, thing, at)
		elseif thing:IsA("Attachment") then -- bones are attachments too
			thing.CFrame = scaled(thing.CFrame, fit)
		else
			for _, class in DROP do
				if thing:IsA(class) then
					thing:Destroy()
					break
				end
			end
		end
	end
	copy.Parent = item
end

-- The placeholder cape: strips hanging from each other on welds named Cape1..CapeN, which
-- Controllers/CapeFlutter bends (RestC0 = the straight-down pose).
local function addChain(chain, scale, root, item)
	local parent, hinge, size = root, chain.top * scale, nil
	for i = 1, chain.links do
		local width = chain.width[1] + (chain.width[2] - chain.width[1]) * (i - 0.5) / chain.links
		size = Vector3.new(width, chain.length, chain.thickness) * scale
		local link = newPart({ Name = "CapeLink" .. i, Size = size, Color = chain.color }, item)
		local joint = weld(parent, link, CFrame.new(hinge), "Cape" .. i)
		joint.C1 = CFrame.new(0, size.Y / 2, 0)
		joint:SetAttribute("RestC0", joint.C0)
		link.CFrame = parent.CFrame * joint.C0 * joint.C1:Inverse()
		parent, hinge = link, Vector3.new(0, -size.Y / 2, 0)
	end
	local hem = chain.hemHeight * scale
	local at = CFrame.new(0, -size.Y / 2 + hem / 2, 0)
	local strip = newPart({ Name = "CapeHem", Size = Vector3.new(size.X + 0.02, hem, size.Z + 0.02), Color = chain.hem }, item)
	strip.CFrame = parent.CFrame * at
	weld(parent, strip, at)
end

local function addParts(model, scale, root, item)
	for _, spec in model.parts do
		local at = scaled(spec.at, scale)
		local part = newPart({
			Name = model.template .. "Part",
			Color = spec.color,
			Material = spec.material or Enum.Material.SmoothPlastic,
			CFrame = root.CFrame * at,
		}, item)
		part.Shape = SHAPES[spec.shape] -- shape first, so the size isn't evened out after
		part.Size = spec.size * scale
		weld(root, part, at)
	end
	if model.chain then
		addChain(model.chain, scale, root, item)
	end
end

local function build(character, id, model, source)
	local rig = if character:FindFirstChild("UpperTorso") then "r15" else "r6"
	local item = Build.model(id)
	for _, mount in model.mounts do
		local spec = mount[rig]
		local body = spec and character:FindFirstChild(spec.part)
		if body and body:IsA("BasePart") then
			local scale = scaleOf(body, spec.part)
			local at = CFrame.new(body.Size / 2 * spec.at + (spec.offset or Vector3.zero) * scale) * (mount.turn or CFrame.identity)
			local root = newPart({ Name = ROOT_NAME, Size = ROOT_SIZE, Transparency = 1, CFrame = body.CFrame * at }, item)
			weld(body, root, at)
			item.PrimaryPart = item.PrimaryPart or root
			if source then
				addMesh(source, model, scale, root, item)
			else
				addParts(model, scale, root, item)
			end
		end
	end
	if not item.PrimaryPart then
		item:Destroy()
		return nil
	end
	if model.flutter then
		CollectionService:AddTag(item, Models.Cape.Tag)
	end
	return item
end

-- Baby Oil: a glossy sheen on the body's own parts while it's worn.
local function setSheen(character, on)
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			local base = part:GetAttribute(SHEEN_ATTRIBUTE)
			if on then
				if base == nil then
					base = part.Reflectance
					part:SetAttribute(SHEEN_ATTRIBUTE, base)
				end
				part.Reflectance = math.max(base, Models.Sheen)
			elseif base ~= nil then
				part.Reflectance = base
				part:SetAttribute(SHEEN_ATTRIBUTE, nil)
			end
		end
	end
end

-- Puts exactly these items on (ids = { id -> true }): takes off the others and adds what's missing.
-- fresh = rebuild them all (the body parts were swapped or resized, e.g. when the avatar loads).
-- May yield the first time an uploaded mesh is fetched; a newer call takes over from an older one.
function BikerItems.dress(character: Model, ids, fresh: boolean?)
	local version = (versions[character] or 0) + 1
	versions[character] = version
	local folder = character:FindFirstChild(Models.Folder)
	if folder and fresh then
		folder:Destroy()
		folder = nil
	end
	if not folder then
		folder = Build.model(Models.Folder)
		folder.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		folder.Parent = character
	end
	for _, child in folder:GetChildren() do
		if not ids[child.Name] then
			child:Destroy()
		end
	end
	local sheen = false
	for id in ids do
		sheen = sheen or (Models.items[id] ~= nil and Models.items[id].sheen == true)
	end
	setSheen(character, sheen)
	for _, def in BikerItemsConfig.list do
		local model = Models.items[def.id]
		if ids[def.id] and model and not folder:FindFirstChild(def.id) then
			local source = meshFor(def.id, model)
			if versions[character] ~= version or folder.Parent ~= character or not character.Parent then
				return -- a newer call took over, or the character is gone
			end
			local item = build(character, def.id, model, source)
			if item then
				item.Parent = folder
			end
		end
	end
end

-- Fetches the uploaded meshes in the background so the first rider doesn't wait for them.
function BikerItems.preload()
	for id, model in Models.items do
		task.spawn(meshFor, id, model)
	end
end

return BikerItems
