-- Live minimap (Config/Minimap, UI/Minimap): a few times a second, publishes each rider's run as
-- player attributes every client can read. With StreamingEnabled a client can't see far-away
-- characters, so it never works positions out itself.
--   RunMap      = the map being ridden ("" when not on a ramp)
--   RunProgress = 0..1 down the ramp and landing (Logic/MapProgress)
--   RunEarnings = what the run would pay right now (RunTracker.live): counts up while ragdolling,
--                 then the payout total
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Minimap = require(Shared.Config.Minimap)
local MapProgress = require(Shared.Logic.MapProgress)
local Location = require(Shared.Logic.Location)
local Ragdoll = require(Shared.Logic.Ragdoll)
local DataService = require(script.Parent.DataService)
local RunTracker = require(script.Parent.RunTracker)

local MinimapService = {}

local A = Minimap.attributes
local PROGRESS_STEP = 1000 -- progress is rounded to 1/1000 so tiny moves don't replicate

local function clear(player)
	if player:GetAttribute(A.map) ~= "" then
		player:SetAttribute(A.map, "")
		player:SetAttribute(A.progress, 0)
		player:SetAttribute(A.earnings, 0)
	end
end

local function publish(player)
	local profile = DataService.get(player)
	local core = player.Character and Ragdoll.core(player.Character)
	if not profile or not core or Location.of(player) ~= Location.RAMP then
		clear(player)
		return
	end
	local mapId = profile.maps.selected
	local _, earnings = RunTracker.live(player)
	local progress = MapProgress.of(mapId, core.Position)
	player:SetAttribute(A.map, mapId)
	player:SetAttribute(A.progress, math.floor(progress * PROGRESS_STEP + 0.5) / PROGRESS_STEP)
	player:SetAttribute(A.earnings, math.floor(earnings))
end

function MinimapService.start()
	task.spawn(function()
		while true do
			task.wait(Minimap.publishEvery)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(publish, player)
				if not ok then
					warn("[MinimapService]", err)
				end
			end
		end
	end)
end

return MinimapService
