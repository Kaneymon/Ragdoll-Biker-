-- The bail button (left click / R1, Config/Controls Bail) is also the bomb button. On the bike it bails
-- you off; with an exploder on and bombs left that bail is a blast (Controllers/Blast). In the
-- ragdoll each press fires the next bomb. Bails you didn't choose (crashes, hard landings, stopping)
-- never use a bomb. On phones the on-screen button reads BOOM while a bomb is ready.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Location = require(Shared.Logic.Location)
local State = require(script.Parent.Parent.State)
local Input = require(script.Parent.Input)
local RagdollController = require(script.Parent.RagdollController)
local GearController = require(script.Parent.GearController)

local BailButton = {}

local function press()
	if State.isRiding() then
		if not State.rules().bail then
			return
		end
		if not GearController.explode() then
			RagdollController.bail("player")
		end
	elseif State.phase == "Ragdoll" then
		GearController.explode()
	end
end

-- The phone button's title: BOOM while the next press fires a bomb, else BAIL.
local function refreshTitle()
	local bomb = GearController.canExplode()
	Input.setTitle("Bail", if bomb then "ACT_BOOM" else "ACT_BAIL_SHORT")
end

-- Whether the next press fires a bomb (the HUD's bail prompt says BOOM then, UI/Hud).
function BailButton.booms(): boolean
	return GearController.canExplode()
end

function BailButton.start()
	Input.Began:Connect(function(name)
		if name == "Bail" then
			press()
			refreshTitle()
		end
	end)
	State.PhaseChanged:Connect(refreshTitle)
	State.RunReset:Connect(function()
		task.defer(refreshTitle) -- after GearController refills the bombs
	end)
	State.ProfileChanged:Connect(refreshTitle)
	Players.LocalPlayer:GetAttributeChangedSignal(Location.ATTRIBUTE):Connect(function()
		task.defer(refreshTitle) -- after Session rebinds the keys for the new place
	end)
	refreshTitle()
end

return BailButton
