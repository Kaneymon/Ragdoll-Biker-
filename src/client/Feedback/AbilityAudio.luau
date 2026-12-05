-- Sounds for the ability slots and the wheelie (Config/Sounds, the "Abilities" hooks):
--  * AbilitySwap: an ability put into a slot or taken out (Controllers/AbilityController).
--  * WheelieStart / WheelieDown: the front wheel lifts / comes back down (Controllers/Wheelie).
--  * WheelieWarn: the balance needle nears looping out.
--  * LoopOut: went over backwards; plays instead of the usual bail sound, with the bail leap.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared.Services.Sfx)
local State = require(script.Parent.Parent.State)
local BikeController = require(script.Parent.Parent.Controllers.BikeController)

local AbilityAudio = {}

local function chassis()
	return BikeController.chassis()
end

local function root()
	local character = State.character
	return character and character.PrimaryPart
end

function AbilityAudio.start()
	State.AbilitiesChanged:Connect(function(_set, slot)
		if slot then -- nil = only a redraw (the server answered)
			Sfx.play("AbilitySwap")
		end
	end)
	State.WheelieStarted:Connect(function()
		Sfx.play("WheelieStart", chassis())
	end)
	State.WheelieWarning:Connect(function()
		Sfx.play("WheelieWarn")
	end)
	State.WheelieEnded:Connect(function(reason)
		if reason == "down" then
			Sfx.play("WheelieDown", chassis())
		end
	end)
	State.Bailed:Connect(function(reason)
		if reason == "loopout" then
			local part = root()
			Sfx.play("LoopOut", part)
			Sfx.play("BailLeap", part)
		end
	end)
end

return AbilityAudio
