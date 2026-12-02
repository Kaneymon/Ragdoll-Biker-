-- Sound service: every sound in the game goes through here by name (see Config/Sounds).
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local Sounds = require(script.Parent.Parent.Config.Sounds)

local Sfx = { enabled = true }

local MAX_ONE_SHOT = 15 -- seconds; no one-shot is longer than this
local playing = {} -- group -> sounds of that group playing right now (Config/Sounds Groups)

local function create(name, parent)
	local def = Sounds[name]
	if not def or #def.ids == 0 then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = "Sfx_" .. name
	sound.SoundId = def.ids[math.random(1, #def.ids)]
	sound.Volume = def.volume or 0.5
	sound.Looped = def.loop == true
	if def.pitch then
		sound.PlaybackSpeed = def.pitch[1] + math.random() * (def.pitch[2] - def.pitch[1])
	end
	sound.Parent = parent or SoundService
	return sound
end

-- Does this hook have any sound to play?
function Sfx.has(name: string): boolean
	local def = Sounds[name]
	return def ~= nil and #def.ids > 0
end

-- One-shot. parent = a part/attachment for 3D sound, nil for 2D.
-- Sounds in a group stop at the group's limit: extra plays are skipped until one finishes.
function Sfx.play(name: string, parent: Instance?)
	if not Sfx.enabled then
		return
	end
	local def = Sounds[name]
	local group = def and def.group
	local limit = group and Sounds.Groups[group]
	if limit and (playing[group] or 0) >= limit then
		return
	end
	local sound = create(name, parent)
	if sound then
		if limit then
			playing[group] = (playing[group] or 0) + 1
			sound.Destroying:Once(function()
				playing[group] -= 1
			end)
		end
		sound.Ended:Once(function()
			sound:Destroy()
		end)
		-- safety net: a sound that never loads never ends, and would hold its group's slot forever
		Debris:AddItem(sound, MAX_ONE_SHOT)
		sound:Play()
	end
end

-- Looping sound handle: handle:set(playing, speed), handle:destroy(). Safe with no ids.
local Loop = {}
Loop.__index = Loop

function Loop:set(playing: boolean, speed: number?)
	local sound = self.sound
	if not sound then
		return
	end
	playing = playing and Sfx.enabled
	if playing and not sound.IsPlaying then
		sound:Play()
	elseif not playing and sound.IsPlaying then
		sound:Stop()
	end
	if speed then
		sound.PlaybackSpeed = speed
	end
end

function Loop:destroy()
	if self.sound then
		self.sound:Destroy()
		self.sound = nil
	end
end

function Sfx.loop(name: string, parent: Instance?)
	return setmetatable({ sound = create(name, parent) }, Loop)
end

return Sfx
