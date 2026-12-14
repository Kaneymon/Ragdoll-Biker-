-- Server entry point: starts each service in dependency order.
local Services = script.Parent.Services

local ORDER = {
	"WorldService", "DataService", "ShopService", "MonetizationService", "LocationService", "BikeService", "RunTracker",
	"ObbyService", "AfkService", "LeaderboardService",
	"BikerItemsService", -- workstream 6: biker items (after DataService and ShopService)
	"ServerBuffService", "MinimapService", -- workstream 8: server buffs, live minimap
	"DailyRewardService", -- playtime rewards (after DataService)
	"TutorialService", -- new players start on the tutorial hill (after DataService, LocationService, BikeService)
}

for _, name in ORDER do
	local service = require(Services[name])
	if service.start then
		service.start()
	end
end

-- Workstream 7: the daily event, last (it hooks into RunTracker and LocationService)
require(Services.EventService).start()
