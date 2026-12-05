-- Daily event sounds (Config/Sounds EventHorn / EventTick / EventFanfare), from Controllers/EventWatch:
-- the horn when the call to join goes out and again at GO, a tick for each of the last seconds of
-- the join window (players not in yet) and of the event (riders in it), and the fanfare with the
-- results (louder and brighter for the top 3). All flat, so they're heard wherever the camera is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Event = require(Shared.Config.Event)
local Sfx = require(Shared.Services.Sfx)
local EventWatch = require(script.Parent.Parent.Controllers.EventWatch)

local EventAudio = {}

local PODIUM = 3
local lastTick = nil -- the whole second last ticked

local function tickStep()
	local phase = EventWatch.phase()
	local counting = (phase == "join" and not EventWatch.joined()) or (phase == "live" and EventWatch.joined())
	if not counting then
		lastTick = nil
		return
	end
	local left = math.ceil(EventWatch.left())
	if left >= 1 and left <= Event.ticks and left ~= lastTick then
		lastTick = left
		Sfx.play("EventTick")
	end
end

function EventAudio.start()
	EventWatch.PhaseChanged:Connect(function(phase)
		if phase == "join" or (phase == "live" and EventWatch.joined()) then
			Sfx.play("EventHorn")
		end
	end)
	EventWatch.Results:Connect(function(results)
		local winner = results.place ~= nil and results.place <= PODIUM
		Sfx.play("EventFanfare", nil, { volume = if winner then 1.2 else 0.7, pitch = if winner then 1.06 else 1 })
	end)
	RunService.Heartbeat:Connect(tickStep)
end

return EventAudio
