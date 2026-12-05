-- Sounds for the AFK zone and server buffs (workstream 8): a coin tick with each AFK popup
-- (State.AfkEarned) and a fanfare when someone gifts the server a buff (State.Gifted).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared.Services.Sfx)
local State = require(script.Parent.Parent.State)

local RewardAudio = {}

function RewardAudio.start()
	State.AfkEarned:Connect(function()
		Sfx.play("AfkCoin")
	end)
	State.Gifted:Connect(function()
		Sfx.play("GiftFanfare")
	end)
end

return RewardAudio
