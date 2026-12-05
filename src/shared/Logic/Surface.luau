-- What kind of surface something is, for sounds (registry in Config/Surfaces).
local Surfaces = require(script.Parent.Parent.Config.Surfaces)

local Surface = {}

-- Words in an instance name: "StreetCar_03" -> street, car, 03; "GrindBox" -> grind, box.
local function words(name: string)
	local spaced = string.gsub(name, "(%l)(%u)", "%1 %2")
	local list = {}
	for word in string.gmatch(string.lower(spaced), "%w+") do
		table.insert(list, word)
	end
	return list
end

-- A name matches a keyword when one word, or two words side by side, are the keyword (plurals too):
-- "Car", "Cars", "GrindBox" and "grind_box" all match; "Trail" doesn't match "rail".
local function byName(name: string)
	local list = words(name)
	local candidates = {}
	for i, word in list do
		table.insert(candidates, word)
		if list[i + 1] then
			table.insert(candidates, word .. list[i + 1])
		end
	end
	for _, candidate in candidates do
		local kind = Surfaces.names[candidate]
		if not kind and string.sub(candidate, -1) == "s" then -- plurals: cars, fences, benches
			kind = Surfaces.names[string.sub(candidate, 1, -2)] or Surfaces.names[string.sub(candidate, 1, -3)]
		end
		if kind then
			return kind
		end
	end
	return nil
end

-- The part, then each model it sits in, stopping below World (the World folder and what's above it
-- say nothing about what a prop is made of).
local function chain(instance: Instance?)
	local list = {}
	local node = instance
	while node and node ~= workspace and node ~= game do
		table.insert(list, node)
		node = node.Parent
		if node and node.Name == "World" and node.Parent == workspace then
			break
		end
	end
	return list
end

-- The kind name for a hit: instance = what was hit (nil = nothing known), material = the
-- raycast's material (terrain reports the voxel's material there).
function Surface.kind(instance: Instance?, material: Enum.Material?): string
	local list = chain(instance)
	for _, node in list do -- an attribute anywhere up the chain beats any name ("Rail" in a wooden fence)
		local tagged = node:GetAttribute(Surfaces.Attribute)
		if tagged and Surfaces.kinds[tagged] then
			return tagged
		end
	end
	for _, node in list do
		local named = byName(node.Name)
		if named then
			return named
		end
	end
	local mat = material or (instance and instance:IsA("BasePart") and instance.Material)
	return (mat and Surfaces.materials[mat]) or Surfaces.Default
end

-- The kind's sound hooks: { hit = "...", land = "..." }.
function Surface.sounds(instance: Instance?, material: Enum.Material?)
	return Surfaces.kinds[Surface.kind(instance, material)]
end

return Surface
