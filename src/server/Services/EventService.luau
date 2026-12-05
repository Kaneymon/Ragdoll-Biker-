-- The daily FREE BUFF EVENT (Config/Event). Phases:
--   idle    -> waiting for today's start (Logic/EventSchedule, the same on every server)
--   join    -> every player is called to join (EventJoin) for Event.joinWindow seconds; joiners go
--              straight to the arena (a copy of the Skate Park, Logic/EventRules.arena) to warm up
--   live    -> everyone in the arena respawns at the top and rides for Event.duration seconds with
--              fair stats; each run's payout is added to their event score (never paid)
--   ending  -> time's up: runs that bailed in time may still land for Event.grace seconds
--   results -> prizes are given, everyone in the arena goes back to the lobby, and every player
--              gets the standings (EventResults) for Event.results seconds
-- The clock is shared through attributes on ReplicatedStorage (EventPhase, EventEnds = unix time
-- the phase ends, EventNext = unix time of the next scheduled start); participants carry
-- EventJoined (in the event) and EventScore (their score, kept on the board if they leave early).
-- It also builds the arena and the lobby fountain if the place doesn't have them baked in yet.
-- Debug: EventService.startNow() (Studio command bar) or the EventDebugStart remote (test mode).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Event = require(Shared.Config.Event)
local EventSchedule = require(Shared.Logic.EventSchedule)
local EventRules = require(Shared.Logic.EventRules)
local Location = require(Shared.Logic.Location)
local Format = require(Shared.Util.Format)
local Net = require(Shared.Net)
local DataService = require(script.Parent.DataService)
local ShopService = require(script.Parent.ShopService)
local LocationService = require(script.Parent.LocationService)
local RunTracker = require(script.Parent.RunTracker)
local LaneService = require(script.Parent.LaneService)
local World = script.Parent.Parent.World
local MapBuilder = require(World.MapBuilder)
local FountainBuilder = require(World.FountainBuilder)

local EventService = {}

local A = Event.attributes

local TICK = 0.25
local STANDINGS_SENT = 10 -- rows of the standings sent with the results
local OPEN = { join = true, live = true, ending = true } -- phases with participants

local phase = "idle"
local ends = 0 -- os.time() the current phase ends
local duration = Event.duration -- this event's live length (shorter for debug starts)
local liveFrom, liveTo = math.huge, math.huge -- os.clock() the live phase started / ended
local participants = {} -- player -> { score, runs, order, left }
local joinCount = 0
local handled = {} -- scheduled start times already run (or skipped)
local arenaReady = false
local debugQueued = false

local function setPhase(newPhase, endsAt)
	phase, ends = newPhase, endsAt
	ReplicatedStorage:SetAttribute(A.phase, phase)
	ReplicatedStorage:SetAttribute(A.ends, ends)
end

local function notify(player, key, ...)
	Net.event("Notify"):FireClient(player, key, ...)
end

-- Participants still riding in the arena.
local function riding()
	local count = 0
	for player, p in participants do
		if not p.left and player.Parent and Location.of(player) == Location.EVENT then
			count += 1
		end
	end
	return count
end

local function clearPlayer(player)
	player:SetAttribute(A.joined, nil)
	player:SetAttribute(A.score, nil)
end

-- Phases -------------------------------------------------------------------------------------------
local function startJoin(now, joinWindow, liveLength)
	participants, joinCount = {}, 0
	duration = liveLength
	liveFrom, liveTo = math.huge, math.huge
	ReplicatedStorage:SetAttribute(A.length, duration)
	setPhase("join", now + joinWindow)
end

local function startLive(now)
	setPhase("live", now + duration)
	liveFrom = os.clock()
	for player, p in participants do
		if not p.left and Location.of(player) == Location.EVENT then
			notify(player, "NOTE_EVENT_GO", math.floor(duration / 60 + 0.5))
			task.defer(player.LoadCharacter, player) -- everyone starts fresh from the top
		end
	end
end

local function startEnding(now)
	liveTo = os.clock()
	setPhase("ending", now + Event.grace)
end

local function toIdle()
	for player in participants do
		if player.Parent then
			clearPlayer(player)
		end
	end
	participants = {}
	setPhase("idle", 0)
end

-- Gives one player their prize and reward; returns what they got (for the results screen).
local function reward(player, place, scored)
	local got = nil
	DataService.update(player, function(profile)
		local prize = place and EventRules.prize(profile, place)
		got = { place = place }
		if prize then
			if prize.cosmetic then
				profile[prize.cosmetic.kind].owned[prize.cosmetic.id] = true
			end
			profile.money += prize.money
			profile.powerups[prize.buff] = math.max(os.time(), profile.powerups[prize.buff] or 0) + prize.seconds
			got.prize = { cosmetic = prize.cosmetic, money = prize.money, buff = prize.buff, minutes = prize.seconds // 60 }
		end
		if scored then
			got.thanks = EventRules.participation(profile)
			profile.money += got.thanks
		end
	end)
	return got
end

local function finish(now)
	setPhase("results", now + Event.results) -- first, so the moves below aren't counted as quitting
	local entries = {}
	for player, p in participants do
		if player.Parent and p.score > 0 then
			table.insert(entries, { player = player, score = p.score, order = p.order })
		end
	end
	local standings = EventRules.rank(entries)
	local rows, byPlayer = {}, {}
	for place, entry in standings do
		byPlayer[entry.player] = place
		if place <= STANDINGS_SENT then
			table.insert(rows, { place = place, name = entry.player.DisplayName, userId = entry.player.UserId, score = entry.score })
		end
	end
	local gifts = {}
	for player in participants do
		if player.Parent and DataService.get(player) then
			local place = byPlayer[player]
			gifts[player] = reward(player, place, place ~= nil)
		end
	end
	for _, player in Players:GetPlayers() do
		local p, got = participants[player], gifts[player]
		Net.event("EventResults"):FireClient(player, {
			standings = rows,
			count = #standings,
			joined = p ~= nil,
			place = got and got.place,
			score = p and p.score,
			prize = got and got.prize,
			thanks = got and got.thanks,
		})
		if Location.of(player) == Location.EVENT then
			LocationService.travel(player, Location.LOBBY)
		end
	end
	for player in participants do
		if player.Parent then
			clearPlayer(player)
		end
	end
	participants = {}
end

local nextShown = nil
local function step()
	local now = os.time()
	local nextStart = EventSchedule.nextStart(now)
	if nextStart ~= nextShown then
		nextShown = nextStart
		ReplicatedStorage:SetAttribute(A.next, nextStart)
	end
	if phase == "idle" then
		local scheduled = EventSchedule.joinOpen(now)
		if debugQueued then
			debugQueued = false
			startJoin(now, Event.debug.joinWindow, Event.debug.duration)
		elseif scheduled and not handled[scheduled] then
			handled[scheduled] = true
			startJoin(now, scheduled + Event.joinWindow - now, Event.duration)
		end
	elseif now >= ends or (phase == "live" and riding() == 0) then
		if phase == "join" then
			if riding() > 0 then
				startLive(now)
			else
				toIdle()
			end
		elseif phase == "live" then
			startEnding(now)
		elseif phase == "ending" then
			finish(now)
		elseif phase == "results" then
			setPhase("idle", 0)
		end
	end
end

-- Joining, scoring, leaving ------------------------------------------------------------------------
local function onJoin(player)
	if phase ~= "join" or not arenaReady then
		return false, "NOTE_EVENT_CLOSED"
	end
	if not DataService.get(player) or Location.of(player) == Location.TUTORIAL then -- new players finish the tutorial first
		return false, "NOTE_ERROR"
	end
	local p = participants[player]
	if p and not p.left and Location.of(player) == Location.EVENT then
		return true, "NOTE_EVENT_JOINED"
	end
	joinCount += 1
	participants[player] = { score = 0, runs = 0, order = joinCount, left = false }
	player:SetAttribute(A.joined, true)
	player:SetAttribute(A.score, 0)
	RunTracker.settle(player) -- a payout sheet still open is paid, not lost to the respawn
	LocationService.travel(player, Location.EVENT)
	return true, "NOTE_EVENT_JOINED"
end

-- A score-only run's sheet is ready (RunTracker.Scored): it counts if the rider bailed while the
-- event was live.
local function onScored(player, sheet, bailedAt)
	local p = participants[player]
	if not p or p.left or not OPEN[phase] or type(bailedAt) ~= "number" then
		return
	end
	if bailedAt < liveFrom or bailedAt > liveTo then
		return -- a warm-up run, or bailed after the time was up
	end
	p.score += sheet.total
	p.runs += 1
	player:SetAttribute(A.score, p.score)
	notify(player, "NOTE_EVENT_SCORE", Format.money(sheet.total))
end

-- Leaving the arena (LOBBY / PLAY) quits the event: an early score stays on the board.
local function onMoved(player, location)
	local p = participants[player]
	if not p or location == Location.EVENT or not OPEN[phase] then
		return
	end
	if phase == "join" then
		participants[player] = nil
		clearPlayer(player)
	else
		p.left = true
		player:SetAttribute(A.joined, nil)
	end
end

-- Debug --------------------------------------------------------------------------------------------
-- Starts an event now with the shorter debug windows (Config/Event debug). Returns ok, note key.
function EventService.startNow()
	if phase ~= "idle" or debugQueued then
		return false, "NOTE_EVENT_BUSY"
	end
	debugQueued = true
	return true, "NOTE_EVENT_DEBUG"
end

function EventService.phase()
	return phase
end

-- World --------------------------------------------------------------------------------------------
local function buildWorld()
	local world = workspace:WaitForChild("World")
	local lobby = world:WaitForChild("Lobby", 60)
	if lobby then
		FountainBuilder.ensure(lobby)
	end
	local arena = EventRules.arena()
	if not world:FindFirstChild(arena.id) then
		MapBuilder.build(arena, world)
	end
	LaneService.addMap(arena, true) -- everyone gets a plain lane there (fair)
	arenaReady = true
end

function EventService.start()
	setPhase("idle", 0)
	task.spawn(buildWorld)
	RunTracker.Scored:Connect(onScored)
	LocationService.Moved:Connect(onMoved)
	Players.PlayerRemoving:Connect(function(player)
		participants[player] = nil
	end)
	Net.func("EventJoin").OnServerInvoke = onJoin
	Net.func("EventDebugStart").OnServerInvoke = function(player)
		if not ShopService.testing(player) then
			return false, "NOTE_ERROR"
		end
		return EventService.startNow()
	end
	local auto = Event.debug.autoStartInStudio
	if type(auto) == "number" and RunService:IsStudio() then
		task.delay(auto, EventService.startNow)
	end
	task.spawn(function()
		while true do
			local ok, err = pcall(step)
			if not ok then
				warn("EventService:", err)
			end
			task.wait(TICK)
		end
	end)
end

return EventService
