-- The new-player tutorial (Config/Tutorial). A player whose profile hasn't done it starts on the
-- tutorial hill (Logic/Location TUTORIAL) instead of the lobby; Controllers/Tutorial and
-- UI/TutorialPrompts run the steps on their side. The server only:
--   * decides who does it: profile.tutorialDone, worked out once for saves from before the
--     tutorial (anyone who has already earned something has done it)
--   * puts them back at the top after a missed spin or a crash (TutorialRestart)
--   * finishes it (TutorialFinish, GO on the last step or Skip): marks it done, selects the first
--     map and rides them there
-- The run itself pays the fixed tutorial cash, once (Services/RunTracker, profile.tutorialPaid).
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

-- Whether this profile still has the tutorial to do. Saves from before the tutorial existed have
-- no tutorialDone yet: they count as done if they've ever earned anything.
local function needsTutorial(profile)
	if profile.tutorialDone == nil then
		profile.tutorialDone = (profile.totalEarned or 0) > 0 or (profile.stats and profile.stats.totalRuns or 0) > 0
	end
	return Tutorial.enabled and not profile.tutorialDone
end

local function onLoaded(player, profile)
	if handled[player] or not player.Parent then
		return
	end
	handled[player] = true
	if not needsTutorial(profile) then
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

local function onFinish(player)
	if Location.of(player) ~= Location.TUTORIAL or not DataService.get(player) then
		return false
	end
	DataService.update(player, function(profile)
		profile.tutorialDone = true
		if profile.maps.owned[Tutorial.nextMap] then
			profile.maps.selected = Tutorial.nextMap
		end
	end)
	LocationService.travel(player, Location.RAMP)
	return true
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
	Net.event("TutorialRestart").OnServerEvent:Connect(onRestart)
	Net.func("TutorialFinish").OnServerInvoke = onFinish
end

return TutorialService
