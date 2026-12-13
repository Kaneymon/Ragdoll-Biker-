-- The new-player tutorial (Config/Tutorial). A player whose profile hasn't done it starts on Home
-- Street (Logic/Location TUTORIAL, Config/Maps home) instead of the lobby; Controllers/Tutorial and
-- UI/TutorialPrompts run the steps on their side, working out where they are from the save. The
-- server only:
--   * decides who does it: profile.tutorialDone, worked out once for saves from before the
--     tutorial (anyone who has already earned something has done it)
--   * puts them back at the top after a missed spin or a crash (TutorialRestart)
--   * marks it done the first time they reach a mega ramp map (the last step is buying Hill and
--     Park and pressing RIDE HERE in the Maps window), or on Skip (TutorialFinish), which also gives
--     them Hill and Park and rides them there
-- The first run pays the fixed tutorial cash, once (Services/RunTracker, profile.tutorialPaid).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Tutorial = require(Shared.Config.Tutorial)
local Location = require(Shared.Logic.Location)
local Net = require(Shared.Net)
local DataService = require(script.Parent.DataService)
local LocationService = require(script.Parent.LocationService)
local BikeService = require(script.Parent.BikeService)

local TutorialService = {}

local RESTART_COOLDOWN = 1
local lastRestart = {} -- player -> os.clock()
local handled = {} -- player -> true once their tutorial state was checked this session

-- Done: the tutorial's map is theirs (Hill and Park; it costs whatever they have, so skipping it
-- early costs nothing) and selected.
local function markDone(profile)
	profile.tutorialDone = true
	if not next(profile.maps.owned) then
		profile.maps.owned[Tutorial.nextMap] = true
	end
	if profile.maps.owned[Tutorial.nextMap] then
		profile.maps.selected = Tutorial.nextMap
	end
end

-- Whether this profile still has the tutorial to do. Saves from before the tutorial existed have
-- no tutorialDone yet: they count as done if they've ever earned anything. (With the tutorial
-- switched off, new players are simply given its map.)
local function needsTutorial(profile)
	if profile.tutorialDone == nil then
		profile.tutorialDone = (profile.totalEarned or 0) > 0 or (profile.stats and profile.stats.totalRuns or 0) > 0
	end
	if not profile.tutorialDone and not Tutorial.enabled then
		markDone(profile)
	end
	return not profile.tutorialDone
end

local function onLoaded(player, profile)
	if handled[player] or not player.Parent then
		return
	end
	handled[player] = true
	local needs = needsTutorial(profile)
	DataService.push(player) -- (the client reads tutorialDone to know whether it's in the tutorial)
	if not needs then
		return
	end
	-- Normally the profile loads before the first character is on its bike (BikeService waits for
	-- it), so saying where they are is enough; if they're already riding round the lobby, respawn.
	if BikeService.get(player) then
		LocationService.travel(player, Location.TUTORIAL)
	else
		LocationService.place(player, Location.TUTORIAL)
	end
end

local function onRestart(player)
	local now = os.clock()
	if Location.of(player) ~= Location.TUTORIAL or now - (lastRestart[player] or 0) < RESTART_COOLDOWN then
		return
	end
	lastRestart[player] = now
	LocationService.travel(player, Location.TUTORIAL)
end

-- Skip: done now, and off to Hill and Park.
local function onFinish(player)
	local profile = DataService.get(player)
	if Location.of(player) ~= Location.TUTORIAL or not profile or profile.tutorialDone then
		return false
	end
	DataService.update(player, markDone)
	LocationService.travel(player, Location.RAMP)
	return true
end

-- Reaching a mega ramp map (RIDE HERE on the map they bought) finishes it.
local function onMoved(player, location)
	local profile = DataService.get(player)
	if location == Location.RAMP and profile and not profile.tutorialDone then
		DataService.update(player, markDone)
	end
end

function TutorialService.start()
	DataService.Loaded:Connect(onLoaded)
	-- profiles that loaded before this service started (Studio: no DataStore, so instantly)
	for _, player in Players:GetPlayers() do
		local profile = DataService.get(player)
		if profile then
			onLoaded(player, profile)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRestart[player] = nil
		handled[player] = nil
	end)
	LocationService.Moved:Connect(onMoved)
	Net.event("TutorialRestart").OnServerEvent:Connect(onRestart)
	Net.func("TutorialFinish").OnServerInvoke = onFinish
end

return TutorialService
