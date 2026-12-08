-- Biker items (workstream 6, Config/BikerItems): puts the worn ones on the rider (World/BikerItems)
-- when the character spawns, when the avatar has loaded (its body parts get swapped) and when the
-- player buys, puts on or takes off an item. Also refunds the old biker upgrades, once, for saves
-- made before the items, and takes all but one item off saves from when they could all be worn.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BikerItemsConfig = require(Shared.Config.BikerItems)
local Progression = require(Shared.Logic.Progression)
local Format = require(Shared.Util.Format)
local Net = require(Shared.Net)
local DataService = require(script.Parent.DataService)
local ShopService = require(script.Parent.ShopService)
local BikerItems = require(script.Parent.Parent.World.BikerItems)

local BikerItemsService = {}

-- What the old upgrades cost: the price of every level bought, baseCost * growth ^ level.
local function legacySpend(old)
	local legacy = BikerItemsConfig.Legacy
	local total = 0
	for id, level in old do
		local def = legacy.upgrades[id]
		if def and type(level) == "number" then
			for l = 0, math.min(math.floor(level), legacy.maxLevel) - 1 do
				total += math.floor(def.baseCost * def.growth ^ l)
			end
		end
	end
	return total
end

-- Only one item is worn at a time (ShopService): an older save wearing several keeps the first in
-- menu order on.
local function wearOne(player, profile)
	local worn = Progression.wornItems(profile)
	if #worn > 1 then
		table.clear(profile.items.equipped)
		profile.items.equipped[worn[1].def.id] = true
		DataService.push(player)
	end
end

-- Old saves: the biker upgrades (profile.biker) become money back and are removed.
local function migrate(player, profile)
	wearOne(player, profile)
	local old = profile.biker
	if old == nil then
		return
	end
	profile.biker = nil
	local refund = if type(old) == "table" then legacySpend(old) else 0
	if refund > 0 then
		profile.money += refund
		task.delay(BikerItemsConfig.Legacy.noteDelay, function()
			if player.Parent then
				Net.event("Notify"):FireClient(player, "NOTE_ITEMS_REFUND", Format.money(refund))
			end
		end)
	end
	DataService.push(player)
end

local function wornIds(profile)
	local ids = {}
	for _, worn in Progression.wornItems(profile) do
		ids[worn.def.id] = true
	end
	return ids
end

local function dress(player, character, fresh)
	local profile = DataService.waitFor(player)
	if profile and character.Parent and player.Character == character then
		BikerItems.dress(character, wornIds(profile), fresh)
	end
end

local function onPlayer(player)
	player.CharacterAdded:Connect(function(character)
		dress(player, character, false)
	end)
	player.CharacterAppearanceLoaded:Connect(function(character)
		dress(player, character, true)
	end)
	if player.Character then
		task.spawn(dress, player, player.Character, true)
	end
end

function BikerItemsService.start()
	DataService.Loaded:Connect(migrate)
	for _, player in Players:GetPlayers() do -- profiles that loaded before this started
		local profile = DataService.get(player)
		if profile then
			migrate(player, profile)
		end
	end
	ShopService.ItemsChanged:Connect(function(player)
		if player.Character then
			dress(player, player.Character, false)
		end
	end)
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	BikerItems.preload()
end

return BikerItemsService
