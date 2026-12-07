-- Where a player is: riding round the Lobby (and its obby), riding their map's Ramp for a payout,
-- riding the daily event's arena for a score (Event), or riding Home Street (Tutorial: the small street
-- hill new players start on and do the tutorial on, Config/Maps home).
-- The server (Services/LocationService) sets it as a player attribute; both sides read the riding
-- rules from here.
local Location = {
	LOBBY = "Lobby",
	RAMP = "Ramp",
	EVENT = "Event", -- the daily event's arena (Services/EventService, Config/Event)
	TUTORIAL = "Tutorial", -- Home Street, the tutorial's hill (Services/TutorialService, Config/Tutorial)
	ATTRIBUTE = "Location",
}

-- tricks = the trick buttons work (in the air; on the ground E still opens the lobby shops),
-- hop = Space / A bunnyhops (lobby; on the ramps that button bails), bail = can jump off on purpose
-- (and stopping for a while bails you), gear = boosters and exploders work, payout = the run is
-- paid (else stopping after a crash sends you back to the lobby's middle), bump = riders collide
-- with each other from the start (on the ramps they only do once they're past their kicker, see
-- BikeService), tutorial = Home Street (its first run pays the fixed tutorial cash, then runs pay at
-- Config/Maps home's rate),
-- hardLandings = landing harder than the Seat takes is a crash (Config/BikeUpgrades seat)
local RULES = {
	Lobby = { tricks = true, hop = true, bail = false, gear = false, payout = false, bump = true },
	Ramp = { tricks = true, hop = false, bail = true, gear = true, payout = true, bump = false, hardLandings = true },
	-- Workstream 7 (daily event): like a ramp, but no boosters or bombs (fair play), and the payout
	-- is a score only (scoreOnly: never paid, Services/RunTracker and Services/EventService)
	Event = { tricks = true, hop = false, bail = true, gear = false, payout = true, bump = false, scoreOnly = true, hardLandings = true },
	-- Home Street: like a ramp without boosters or bombs; the first payout is the fixed tutorial cash
	-- (Config/Tutorial, Services/RunTracker)
	Tutorial = { tricks = true, hop = false, bail = true, gear = false, payout = true, bump = false, tutorial = true, hardLandings = true },
}

function Location.of(player)
	return player:GetAttribute(Location.ATTRIBUTE) or Location.LOBBY
end

function Location.rules(location)
	return RULES[location] or RULES.Lobby
end

return Location
