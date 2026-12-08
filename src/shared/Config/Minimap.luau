-- Live minimap (UI/Minimap): everyone riding the same map as you, placed by how far down the ramp
-- and landing they are, with their headshot and the payout their run would make right now.
-- The server publishes the numbers as player attributes (Services/MinimapService), so riders that
-- are streamed out (StreamingEnabled) still show. Where a rider is: Logic/MapProgress.
return {
	publishEvery = 0.25, -- seconds between server updates of the attributes below
	attributes = { map = "RunMap", progress = "RunProgress", earnings = "RunEarnings" },
	-- The track, drawn bottom to top (riders climb it as they go down the map): the ramp, from its top
	-- to the kicker lip, fills the bottom rampShare of it; the gap and landing slope the rest. The
	-- landing is very long, so landCurve (< 1) spreads out its top, where most riders come down.
	rampShare = 0.35,
	landCurve = 0.6,
	showInLobby = true, -- in the lobby, show who's riding your selected map

	-- Screen layout, in design pixels (UiKit.autoScale). Left side, below the money and level badges.
	top = 150,
	trackHeight = 380,
	titleHeight = 30,
	edge = 14, -- from the left edge while the left menu is hidden (riding the ramp)
	besideMenu = 304, -- from the left edge while the left menu shows (the PLAY plate reaches ~294)
	trackWidth = 12,
	headshot = 44,
	ownHeadshot = 52, -- your own marker is a little bigger, with a gold ring
	lanes = 3, -- riders close together on the track spread over this many side-by-side lanes
	laneWidth = 62,
	minGap = 70, -- pixels between riders in one lane (headshot + earnings line) before the next lane is used
	follow = 10, -- how fast markers glide to their new spot (higher = snappier)
	countUp = 0.4, -- about how long the earnings under a rider take to count up to the server's number
}
