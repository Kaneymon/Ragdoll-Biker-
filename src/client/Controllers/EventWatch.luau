-- The daily event as this client sees it (Config/Event, run by Services/EventService): reads the
-- replicated event clock and scores, receives the results, and turns them into signals for the
-- HUD (UI/EventBoard) and sounds (Feedback/EventAudio). Plays nothing and draws nothing itself.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Event = require(Shared.Config.Event)
local Store = require(Shared.Config.Store)
local EventRules = require(Shared.Logic.EventRules)
local Progression = require(Shared.Logic.Progression)
local Location = require(Shared.Logic.Location)
local Net = require(Shared.Net)
local Signal = require(Shared.Util.Signal)
local State = require(script.Parent.Parent.State)

local EventWatch = {
	PhaseChanged = Signal.new(), -- (phase, previous) idle / join / live / ending / results
	JoinedChanged = Signal.new(), -- (joined) this player joined or left the event
	Results = Signal.new(), -- (results) from Services/EventService (see EventService finish)
}

local A = Event.attributes
local player = Players.LocalPlayer
local lastPhase = "idle"

function EventWatch.phase(): string
	return ReplicatedStorage:GetAttribute(A.phase) or "idle"
end

function EventWatch.now(): number
	return workspace:GetServerTimeNow()
end

-- Seconds until the current phase ends (join / live / ending / results), or until the next
-- scheduled event when idle.
function EventWatch.left(): number
	local phase = EventWatch.phase()
	local target = if phase == "idle" then ReplicatedStorage:GetAttribute(A.next) else ReplicatedStorage:GetAttribute(A.ends)
	return math.max(0, (target or 0) - EventWatch.now())
end

-- Has the server shared the event clock yet (left() is 0 until it has)?
function EventWatch.ready(): boolean
	return ReplicatedStorage:GetAttribute(A.next) ~= nil
end

-- Minutes the competition lasts (shorter for test-mode starts).
function EventWatch.minutes(): number
	local seconds = ReplicatedStorage:GetAttribute(A.length) or Event.duration
	return math.max(1, math.floor(seconds / 60 + 0.5))
end

-- Is this player in the event (joined and still in it)?
function EventWatch.joined(): boolean
	return player:GetAttribute(A.joined) == true
end

-- Riding in the arena right now?
function EventWatch.inArena(): boolean
	return Location.of(player) == Location.EVENT
end

-- Everyone with an event score, best first: { { player, score, name } }.
function EventWatch.standings()
	local entries = {}
	for i, other in Players:GetPlayers() do
		local score = other:GetAttribute(A.score)
		if type(score) == "number" then
			table.insert(entries, { player = other, score = score, name = other.DisplayName, order = i })
		end
	end
	return EventRules.rank(entries)
end

-- Answer the call to join. Returns ok, note key.
function EventWatch.join()
	return Net.func("EventJoin"):InvokeServer()
end

-- Test mode: start an event now. Returns ok, note key.
function EventWatch.debugStart()
	return Net.func("EventDebugStart"):InvokeServer()
end

-- The running event reward power-up with the most time left: item def, seconds left (or nil).
function EventWatch.buff()
	local profile = State.profile
	if not profile then
		return nil, 0
	end
	local best, left = nil, 0
	for _, item in Store.rewards or {} do
		local seconds = Progression.powerupLeft(profile, item.id, EventWatch.now())
		if seconds > left then
			best, left = item, seconds
		end
	end
	return best, left
end

function EventWatch.start()
	lastPhase = EventWatch.phase()
	ReplicatedStorage:GetAttributeChangedSignal(A.phase):Connect(function()
		local phase = EventWatch.phase()
		if phase ~= lastPhase then
			local previous = lastPhase
			lastPhase = phase
			EventWatch.PhaseChanged:Fire(phase, previous)
		end
	end)
	player:GetAttributeChangedSignal(A.joined):Connect(function()
		EventWatch.JoinedChanged:Fire(EventWatch.joined())
	end)
	-- going to or from the arena swaps between your own stats and the event's fair ones
	player:GetAttributeChangedSignal(Location.ATTRIBUTE):Connect(function()
		if State.profile then
			State.refreshStats()
		end
	end)
	Net.event("EventResults").OnClientEvent:Connect(function(results)
		if type(results) == "table" then
			EventWatch.Results:Fire(results)
		end
	end)
end

return EventWatch
