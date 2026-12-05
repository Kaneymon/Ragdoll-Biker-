-- Where a player is: riding round the Lobby (and its obby), riding their map's Ramp for a payout,
-- or riding the daily event's arena for a score (Event).
-- The server (Services/LocationService) sets it as a player attribute; both sides read the riding
-- rules from here.
local Location = {
	LOBBY = "Lobby",
	RAMP = "Ramp",
	EVENT = "Event", -- the daily event's arena (Services/EventService, Config/Event)
	ATTRIBUTE = "Location",
}

-- tricks = the trick buttons work (in the air; on the ground E still opens the lobby shops),
-- hop = Space / A bunnyhops (lobby; on the ramps that button bails), bail = can jump off on purpose
-- (and stopping for a while bails you), gear = boosters and exploders work, payout = the run is
-- paid (else stopping after a crash sends you back to the lobby's middle), bump = riders collide
-- with each other from the start (on the ramps they only do once they're past their kicker, see
-- BikeService)
local RULES = {
	Lobby = { tricks = true, hop = true, bail = false, gear = false, payout = false, bump = true },
	Ramp = { tricks = true, hop = false, bail = true, gear = true, payout = true, bump = false },
	-- Workstream 7 (daily event): like a ramp, but no boosters or bombs (fair play), and the payout
	-- is a score only (scoreOnly: never paid, Services/RunTracker and Services/EventService)
	Event = { tricks = true, hop = false, bail = true, gear = false, payout = true, bump = false, scoreOnly = true },
}

function Location.of(player)
	return player:GetAttribute(Location.ATTRIBUTE) or Location.LOBBY
end

function Location.rules(location)
	return RULES[location] or RULES.Lobby
end

return Location
