-- Animated bike trails, client-side only. World/BikeBuilder tags each textured Trail
-- "AnimatedTrail" with its cosmetic id (attribute TrailId); this swaps its Texture through that
-- trail's frames in Config/TrailFrames, so the art scrolls and flickers along the trail.
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TrailFrames = require(ReplicatedStorage.Shared.Config.TrailFrames)

local TrailAnimator = {}

local TAG = "AnimatedTrail"
local DEFAULT_FPS = 14

local trails = {} -- Trail -> { frames, fps }
local preloaded = {}

local function preload(id, frames)
	if preloaded[id] then
		return
	end
	preloaded[id] = true
	task.spawn(ContentProvider.PreloadAsync, ContentProvider, frames)
end

local function add(trail)
	if not trail:IsA("Trail") then
		return
	end
	local id = trail:GetAttribute("TrailId")
	local frames = id and TrailFrames.frames[id]
	if not frames or #frames == 0 then
		return
	end
	preload(id, frames)
	trails[trail] = { frames = frames, fps = TrailFrames.fps[id] or DEFAULT_FPS }
end

function TrailAnimator.start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(trail)
		trails[trail] = nil
	end)
	for _, trail in CollectionService:GetTagged(TAG) do
		add(trail)
	end
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for trail, anim in trails do
			-- frames run backwards: each one shifts the art toward the bike, so playing them in
			-- reverse streams it back from the bike toward the trail's tail
			local count = #anim.frames
			local frame = anim.frames[(count - math.floor(now * anim.fps) % count) % count + 1]
			if trail.Texture ~= frame then
				trail.Texture = frame
			end
		end
	end)
end

return TrailAnimator
