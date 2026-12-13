-- Paste into the Studio MCP's execute_luau (Edit mode) to list "<studio path> <adler32>" for every
-- script under the three Rojo roots, sorted, in the same format as tools/checksums.py. To check
-- that the place matches a commit:
--   python tools/checksums.py | sort > repo.txt
--   (save this snippet's output as studio.txt)
--   diff repo.txt studio.txt
-- A line only in repo.txt is missing from the place; only in studio.txt is a leftover script that
-- studio_patch.py doesn't delete. A changed number means that script differs. To find which
-- commit a stale script matches, compare its number with checksums of the file's git history.
-- The override StarterPlayerScripts.RbxCharacterSounds is listed last (checksums.py skips it).
local function adler(s)
	s = s:gsub("\r\n", "\n")
	local a, b = 1, 0
	local i, n = 1, #s
	while i <= n do
		local j = math.min(i + 3999, n)
		for _, c in { string.byte(s, i, j) } do
			a += c
			b += a
		end
		a %= 65521
		b %= 65521
		i = j + 1
	end
	return b * 65536 + a
end

local out = {}
local roots = {
	{ game:GetService("ReplicatedStorage"):FindFirstChild("Shared"), "ReplicatedStorage.Shared" },
	{ game:GetService("ServerScriptService"):FindFirstChild("Server"), "ServerScriptService.Server" },
	{ game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("Client"), "StarterPlayer.StarterPlayerScripts.Client" },
}
for _, r in roots do
	local root, prefix = r[1], r[2]
	if not root then
		table.insert(out, "MISSING " .. prefix)
		continue
	end
	for _, d in root:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			table.insert(out, prefix .. "." .. d:GetFullName():sub(#root:GetFullName() + 2) .. " " .. adler(d.Source))
		end
	end
end
table.sort(out)
local sounds = game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("RbxCharacterSounds")
table.insert(out, "(override) RbxCharacterSounds " .. (if sounds then adler(sounds.Source) else "MISSING"))
return table.concat(out, "\n")
