-- Server buffs (Config/Store items with serverBuff): developer products that buff every player in
-- the server for a while. The server (Services/ServerBuffService) keeps when each one ends as an
-- attribute on ReplicatedStorage.ServerBuffs (attribute = item id, value = the os.time() it ends),
-- so the server and every client read the same running buffs; Logic/Progression.effects folds them
-- into everyone's effects. Not saved: a buff lasts as long as the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Store = require(script.Parent.Parent.Config.Store)

local ServerBuffs = { FOLDER = "ServerBuffs" }

local items = {} -- id -> Store item with serverBuff
for _, tab in Store.tabs do
	for _, item in tab.items do
		if item.serverBuff then
			items[item.id] = item
		end
	end
end

function ServerBuffs.item(id)
	return items[id]
end

-- The folder holding the end times (nil until the server makes it and it replicates).
function ServerBuffs.folder()
	return ReplicatedStorage:FindFirstChild(ServerBuffs.FOLDER)
end

-- id -> end time of every buff still running at `now` (os.time() on the server,
-- workspace:GetServerTimeNow() on the client, like power-ups).
function ServerBuffs.running(now: number)
	local running = {}
	local folder = ServerBuffs.folder()
	if folder then
		for id, endsAt in folder:GetAttributes() do
			if items[id] and type(endsAt) == "number" and endsAt > now then
				running[id] = endsAt
			end
		end
	end
	return running
end

-- Seconds left on a server buff (0 = not running).
function ServerBuffs.left(id: string, now: number): number
	local folder = ServerBuffs.folder()
	local endsAt = folder and folder:GetAttribute(id)
	return if type(endsAt) == "number" then math.max(0, endsAt - now) else 0
end

-- When a buff ends after someone buys it at `now` (Config/Store ServerBuffs): its time goes on top
-- of whatever is left, up to maxLeft from now.
function ServerBuffs.extend(endsAt: number?, now: number, item): number
	local from = math.max(now, endsAt or 0)
	return math.min(from + item.serverBuff, now + Store.ServerBuffs.maxLeft)
end

-- A server buff's number effect on top of the player's own passes and power-ups
-- (Config/Store ServerBuffs withOwn).
function ServerBuffs.combine(own: number, buff: number): number
	if Store.ServerBuffs.withOwn == "max" then
		return math.max(own, buff)
	end
	return own * buff
end

return ServerBuffs
