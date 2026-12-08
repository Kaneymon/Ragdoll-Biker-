-- Keeps the client in sync with the server: profile, the character's bike, payout and notices.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local RiderPose = require(Shared.Logic.RiderPose)
local InjuryModel = require(Shared.Logic.InjuryModel)
local Location = require(Shared.Logic.Location)
local State = require(script.Parent.Parent.State)
local BikeController = require(script.Parent.BikeController)
local Input = require(script.Parent.Input)
local OwnRamp = require(script.Parent.OwnRamp)

local Session = {}

local player = Players.LocalPlayer

local function stopAnimations(character)
	local animate = character:FindFirstChild("Animate")
	if animate then
		animate.Enabled = false
	end
	local humanoid = character:WaitForChild("Humanoid")
	humanoid.PlatformStand = true
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in animator:GetPlayingAnimationTracks() do
			track:Stop(0)
		end
	end
end

local function onCharacter(character)
	State.setPhase("Loading")
	State.character = character
	State.resetRun()
	Input.setRules(State.rules())
	OwnRamp.ensure() -- the lane under the start spot is there before the bike is driven
	local function isCurrent()
		return State.character == character and character.Parent ~= nil
	end
	local link = character:WaitForChild("Bike", 30)
	local bike = link and (link.Value or link.Changed:Wait() and link.Value)
	if not bike or not isCurrent() then
		return
	end
	stopAnimations(character)
	if BikeController.attach(bike, isCurrent) then
		RiderPose.track(character, bike.Chassis:FindFirstChild("RiderWeld"), "Ride", bike:FindFirstChild("BarsRoot"))
	end
end

-- Go to the Lobby or your Ramp (Logic/Location); the server respawns you there.
function Session.travel(location)
	return Net.func("Travel"):InvokeServer(location)
end

-- Ask the server to pay out; returns success.
function Session.cashOut()
	local ok, total = Net.func("CashOut"):InvokeServer()
	if ok then
		State.CashedOut:Fire(total)
	end
	return ok
end

function Session.start()
	Net.event("ProfileChanged").OnClientEvent:Connect(State.setProfile)
	Net.event("Notify").OnClientEvent:Connect(function(key, ...)
		State.Notify:Fire(key, ...)
	end)
	Net.event("LuckyHit").OnClientEvent:Connect(function(id, nameKey, extra)
		local lucky = InjuryModel.luckyDef(id)
		if lucky then
			State.LuckyHit:Fire(lucky, nameKey, extra)
		end
	end)
	Net.event("Status").OnClientEvent:Connect(function(id, ...)
		State.Status:Fire(id, ...)
	end)
	Net.event("PayoutReady").OnClientEvent:Connect(function(sheet)
		State.setPhase("Payout")
		State.Payout:Fire(sheet)
	end)
	Net.event("AfkEarned").OnClientEvent:Connect(function(amount, perSecond)
		State.AfkEarned:Fire(amount, perSecond)
	end)
	Net.event("ServerBuffGifted").OnClientEvent:Connect(function(userId, displayName, itemId)
		State.Gifted:Fire(userId, displayName, itemId)
	end)
	State.setProfile(Net.func("GetProfile"):InvokeServer())

	-- moved without a respawn (a new player put on the tutorial hill, Services/LocationService.place):
	-- the keys follow the new place's rules
	player:GetAttributeChangedSignal(Location.ATTRIBUTE):Connect(function()
		if State.character then
			Input.setRules(State.rules())
		end
	end)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

return Session
