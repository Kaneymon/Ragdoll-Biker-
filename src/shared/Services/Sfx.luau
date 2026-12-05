-- Sound service: every sound in the game goes through here by name (see Config/Sounds).
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Sounds = require(script.Parent.Parent.Config.Sounds)

local Sfx = { enabled = true }

local MAX_ONE_SHOT = 15 -- seconds; no one-shot is longer than this
local playing = {} -- group -> sounds of that group playing right now (Config/Sounds Groups)

-- Every sound a hook can play: plain ids ("rbxassetid://..") and sheet clips ({ id, region }).
local options = {}
for name, def in Sounds do
	if type(def) == "table" and (def.ids or def.clips) then
		local list = {}
		for _, id in def.ids or {} do
			table.insert(list, { id = id })
		end
		for _, clip in def.clips or {} do
			table.insert(list, clip)
		end
		options[name] = list
	end
end

-- opts (all optional): volume = multiplier on the hook's volume, pitch = multiplier on its pitch.
local function create(name, parent, opts)
	local def, list = Sounds[name], options[name]
	if not list or #list == 0 then
		return nil
	end
	local pick = list[math.random(1, #list)]
	local sound = Instance.new("Sound")
	sound.Name = "Sfx_" .. name
	sound.SoundId = pick.id
	sound.Volume = (def.volume or 0.5) * (opts and opts.volume or 1)
	sound.Looped = def.loop == true
	if pick.region then -- a clip from a sound sheet (Config/SoundSheets)
		local range = NumberRange.new(pick.region[1], pick.region[2])
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = range
		if sound.Looped then
			sound.LoopRegion = range
		end
	end
	local speed = 1
	if def.pitch then
		speed = def.pitch[1] + math.random() * (def.pitch[2] - def.pitch[1])
	end
	sound.PlaybackSpeed = speed * (opts and opts.pitch or 1)
	sound.Parent = parent or SoundService
	return sound
end

-- Load every sound in Config/Sounds up front (client, once). A new Sound of an id nothing has
-- loaded yet starts about 0.3 s late; while one loaded Sound of that id exists, new ones start the
-- next frame. So each id gets one silent Sound kept in SoundService. Returns how many ids.
function Sfx.preload(): number
	local folder = SoundService:FindFirstChild("SfxPreload") or Instance.new("Folder")
	folder.Name = "SfxPreload"
	folder.Parent = SoundService
	local seen, sounds = {}, {}
	for _, list in options do
		for _, option in list do
			if not seen[option.id] then
				seen[option.id] = true
				local sound = Instance.new("Sound")
				sound.SoundId = option.id
				sound.Volume = 0
				sound.Parent = folder
				table.insert(sounds, sound)
			end
		end
	end
	task.spawn(ContentProvider.PreloadAsync, ContentProvider, sounds)
	return #sounds
end

-- Does this hook have any sound to play?
function Sfx.has(name: string): boolean
	return options[name] ~= nil and #options[name] > 0
end

-- One-shot. parent = a part/attachment for 3D sound, nil for 2D. opts: see create.
-- Sounds in a group stop at the group's limit: extra plays are skipped until one finishes.
-- Returns the Sound (or nil) so a caller can fade or stop it early.
function Sfx.play(name: string, parent: Instance?, opts: { volume: number?, pitch: number? }?): Sound?
	if not Sfx.enabled then
		return nil
	end
	local def = Sounds[name]
	local group = def and def.group
	local limit = group and Sounds.Groups[group]
	if limit and (playing[group] or 0) >= limit then
		return nil
	end
	local sound = create(name, parent, opts)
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
	return sound
end

-- Fade a playing one-shot out over `seconds`, then remove it.
function Sfx.fadeOut(sound: Sound?, seconds: number)
	if not sound or not sound.Parent then
		return
	end
	local tween = TweenService:Create(sound, TweenInfo.new(seconds), { Volume = 0 })
	tween.Completed:Once(function()
		sound:Destroy()
	end)
	tween:Play()
end

-- Looping sound handle: handle:set(playing, speed?, volume?, pitch?), handle:destroy(). Safe with no ids.
local Loop = {}
Loop.__index = Loop

-- speed = PlaybackSpeed (how fast it plays, which also raises its pitch).
-- volume (optional) = multiplier on the hook's volume, e.g. to follow speed.
-- pitch (optional) = the pitch heard, kept apart from speed by a PitchShiftSoundEffect (it can
-- shift from half to double the playback pitch).
function Loop:set(playing: boolean, speed: number?, volume: number?, pitch: number?)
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
	if volume then
		sound.Volume = self.volume * volume
	end
	if pitch then
		if not self.shift then
			self.shift = Instance.new("PitchShiftSoundEffect")
			self.shift.Parent = sound
		end
		self.shift.Octave = math.clamp(pitch / sound.PlaybackSpeed, 0.5, 2)
	end
end

function Loop:destroy()
	if self.sound then
		self.sound:Destroy()
		self.sound, self.shift = nil, nil
	end
end

-- A hook with several options picks one each time a loop is made.
function Sfx.loop(name: string, parent: Instance?)
	local sound = create(name, parent)
	return setmetatable({ sound = sound, volume = sound and sound.Volume or 0 }, Loop)
end

return Sfx
