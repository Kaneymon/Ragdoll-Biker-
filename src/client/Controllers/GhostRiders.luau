-- Other riders on their ramps look like ghosts: each lane is private (Controllers/OwnRamp), so a
-- rider coming down theirs floats in mid air here. Until they're past their kicker (the server's
-- Riders collision group, player attribute CollisionGroup: Services/BikeService) their body, worn
-- items and bike turn to a pale blue force field, with no textures, clothes or trails. Once they're
-- on the slope (and can bump into you) they look normal again. Only on this client, only for others.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)

local GhostRiders = {}

local GROUP_ATTRIBUTE = "CollisionGroup"
local GHOST_GROUP = "Riders"
local BIKE_PREFIX = "Bike_"

local me = Players.LocalPlayer
local saved = {} -- player -> { [instance] = { property = original value } }
local watched = setmetatable({}, { __mode = "k" }) -- holder Model -> true (DescendantAdded hooked)

local HIDE_PARENT = { SurfaceAppearance = true, Shirt = true, Pants = true, ShirtGraphic = true }
local DISABLE = { ParticleEmitter = true, Trail = true, Beam = true, Fire = true, Smoke = true, Sparkles = true, PointLight = true, SpotLight = true, SurfaceLight = true }

local function isGhost(player): boolean
	return player ~= me and player.Parent == Players and player:GetAttribute(GROUP_ATTRIBUTE) == GHOST_GROUP
end

local function holders(player)
	local list = {}
	if player.Character then
		table.insert(list, player.Character)
	end
	local bikes = workspace:FindFirstChild("Bikes")
	local bike = bikes and bikes:FindFirstChild(BIKE_PREFIX .. player.UserId)
	if bike then
		table.insert(list, bike)
	end
	return list
end

-- Turns one instance ghostly, remembering what it looked like.
local function ghostOne(player, instance)
	local store = saved[player]
	if not store or store[instance] then
		return
	end
	local original = nil
	if instance:IsA("BasePart") then
		original = { Material = instance.Material, Color = instance.Color }
		if instance:IsA("MeshPart") then
			original.TextureID = instance.TextureID
			instance.TextureID = ""
		end
		instance.Material = Enum.Material.ForceField
		instance.Color = Palette.Ghost
	elseif instance:IsA("SpecialMesh") then
		original = { TextureId = instance.TextureId }
		instance.TextureId = ""
	elseif instance:IsA("Decal") then -- Textures too
		original = { Transparency = instance.Transparency }
		instance.Transparency = 1
	elseif DISABLE[instance.ClassName] then
		original = { Enabled = instance.Enabled }
		instance.Enabled = false
	elseif HIDE_PARENT[instance.ClassName] then
		original = { Parent = instance.Parent }
		instance.Parent = nil
	end
	if original then
		store[instance] = original
	end
end

local function restore(player)
	local store = saved[player]
	saved[player] = nil
	for instance, original in store or {} do
		for property, value in original do
			if property ~= "Parent" or (value and value.Parent) then
				pcall(function()
					instance[property] = value
				end)
			end
		end
	end
end

local function apply(player)
	if isGhost(player) then
		saved[player] = saved[player] or {}
		for _, holder in holders(player) do
			for _, instance in holder:GetDescendants() do
				ghostOne(player, instance)
			end
		end
	elseif saved[player] then
		restore(player)
	end
end

-- New parts (respawns, streaming, the ragdoll's pieces) join the look while it's on.
local function watch(player, holder)
	if watched[holder] then
		return
	end
	watched[holder] = true
	holder.DescendantAdded:Connect(function(instance)
		if saved[player] then
			ghostOne(player, instance)
		end
	end)
	apply(player)
end

local function onPlayer(player)
	if player == me then
		return
	end
	player:GetAttributeChangedSignal(GROUP_ATTRIBUTE):Connect(function()
		apply(player)
	end)
	player.CharacterAdded:Connect(function(character)
		watch(player, character)
	end)
	if player.Character then
		watch(player, player.Character)
	end
	apply(player)
end

function GhostRiders.start()
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player)
		saved[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	task.spawn(function()
		local bikes = workspace:WaitForChild("Bikes")
		local function onBike(bike)
			local userId = tonumber(string.match(bike.Name, "^" .. BIKE_PREFIX .. "(%d+)$"))
			local player = userId and Players:GetPlayerByUserId(userId)
			if player and player ~= me then
				watch(player, bike)
			end
		end
		bikes.ChildAdded:Connect(onBike)
		for _, bike in bikes:GetChildren() do
			onBike(bike)
		end
	end)
end

return GhostRiders
