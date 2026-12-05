-- Server buffs (Config/Store items with serverBuff, Logic/ServerBuffs): one player buys one and
-- every player in the server gets it. Keeps each buff's end time as an attribute on
-- ReplicatedStorage.ServerBuffs, which everyone's effects read (Logic/Progression.effects), and
-- tells every client who gifted what (ServerBuffGifted -> UI/GiftPopup).
-- MonetizationService calls gift() once a buff is paid for (free in test mode); nothing else here
-- touches Robux.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ServerBuffs = require(Shared.Logic.ServerBuffs)
local Net = require(Shared.Net)

local ServerBuffService = {}

local folder = nil

local function buffFolder()
	if not folder then
		local existing = ReplicatedStorage:FindFirstChild(ServerBuffs.FOLDER)
		folder = if existing and existing:IsA("Folder") then existing else Instance.new("Folder")
		folder.Name = ServerBuffs.FOLDER
		folder.Parent = ReplicatedStorage
	end
	return folder
end

-- Starts the buff for everyone, or adds its time on top of what's left (Config/Store ServerBuffs).
-- Returns false if the item isn't a server buff.
function ServerBuffService.gift(player, item)
	if not item.serverBuff then
		return false
	end
	local buffs = buffFolder()
	buffs:SetAttribute(item.id, ServerBuffs.extend(buffs:GetAttribute(item.id), os.time(), item))
	Net.event("ServerBuffGifted"):FireAllClients(player.UserId, player.DisplayName, item.id)
	return true
end

function ServerBuffService.start()
	buffFolder()
end

return ServerBuffService
