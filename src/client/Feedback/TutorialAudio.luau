-- Tutorial sounds (Config/Sounds TutorialPrompt / TutorialFail / TutorialDone) on its steps
-- (State.TutorialStep from Controllers/Tutorial). Flat, so they're heard wherever the camera is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared.Services.Sfx)
local State = require(script.Parent.Parent.State)

local TutorialAudio = {}

local PROMPTS = { spin = true, land = true, bail = true, upgrade = true, maps = true }
local FAILS = { missed = true, crashed = true }

function TutorialAudio.start()
	State.TutorialStep:Connect(function(step)
		if PROMPTS[step] then
			Sfx.play("TutorialPrompt")
		elseif FAILS[step] then
			Sfx.play("TutorialFail")
		elseif step == "go" then
			Sfx.play("TutorialDone")
		end
	end)
end

return TutorialAudio
