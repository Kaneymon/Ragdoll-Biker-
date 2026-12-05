-- Avatar headshots for UI (minimap markers, gift popup), cached per user.
-- Players:GetUserThumbnailAsync yields and can fail (Studio test players have negative ids), so it
-- runs in the background; a failed lookup leaves the image blank (the label's background shows).
local Players = game:GetService("Players")

local Headshot = {}

local SIZE = Enum.ThumbnailSize.Size100x100
local cache = {} -- userId -> image id, or false when the lookup failed
local waiting = {} -- userId -> ImageLabels waiting for it

-- Shows userId's headshot on an ImageLabel (now if cached, else when it arrives).
function Headshot.apply(image: ImageLabel, userId: number)
	image:SetAttribute("HeadshotUser", userId)
	local cached = cache[userId]
	if cached ~= nil then
		image.Image = cached or ""
		return
	end
	image.Image = ""
	if waiting[userId] then
		table.insert(waiting[userId], image)
		return
	end
	waiting[userId] = { image }
	task.spawn(function()
		local ok, url = pcall(Players.GetUserThumbnailAsync, Players, userId, Enum.ThumbnailType.HeadShot, SIZE)
		cache[userId] = if ok and type(url) == "string" then url else false
		for _, label in waiting[userId] do
			if label.Parent and label:GetAttribute("HeadshotUser") == userId then
				label.Image = cache[userId] or ""
			end
		end
		waiting[userId] = nil
	end)
end

return Headshot
