-- AFK corner pay (Config/Lobby afk): cash per second that grows the longer a player stays in the
-- zone. Pure, so the server (Services/AfkService) and any client preview agree.
local Config = script.Parent.Parent.Config
local Lobby = require(Config.Lobby)
local Progression = require(script.Parent.Progression)

local AfkPay = {}

-- How much the rate has grown after `seconds` in the zone: 1 on arrival, rampUp.maxMult once
-- rampUp.fullAfter seconds have passed.
function AfkPay.rampMult(seconds: number): number
	local R = Lobby.afk.rampUp
	local t = math.clamp(seconds / R.fullAfter, 0, 1) ^ R.curve
	return 1 + (R.maxMult - 1) * t
end

-- Cash per second for this profile after `seconds` in the zone. moneyMult = the player's payout
-- multiplier (Progression.stats payoutMult), used when afk.moneyBuffs is on.
function AfkPay.rate(profile, seconds: number, moneyMult: number?): number
	local base = Progression.levelReward(Lobby.afk.perSecond, profile)
	local mult = if Lobby.afk.moneyBuffs then moneyMult or 1 else 1
	return base * AfkPay.rampMult(seconds) * mult
end

return AfkPay
