-- The one place that turns gameplay events into sounds, particles and camera shake.
-- Gameplay code only fires State events; swap or extend effects here without touching it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared.Services.Sfx)
local Vfx = require(Shared.Services.Vfx)
local Flashes = require(Shared.Config.Flashes)
local Bones = require(Shared.Config.Bones)
local BreakSounds = require(Shared.Config.BreakSounds)
local ImpactRules = require(Shared.Logic.ImpactRules)
local Surface = require(Shared.Logic.Surface)
local Surfaces = require(Shared.Config.Surfaces)
local BikeSounds = require(Shared.Config.BikeAudio)
local ImpactFx = require(Shared.Config.ImpactFx)
local State = require(script.Parent.Parent.State)
local ScreenFlash = require(script.Parent.ScreenFlash)
local SpeedLines = require(script.Parent.SpeedLines)
local Concussion = require(script.Parent.Concussion)
local Wind = require(script.Parent.Wind)
local BikeAudio = require(script.Parent.BikeAudio)
local SpinWhoosh = require(script.Parent.SpinWhoosh)
local AbilityAudio = require(script.Parent.AbilityAudio) -- workstream 3: ability slots and the wheelie
local BodyTint = require(script.Parent.BodyTint)
local SpeedFeel = require(script.Parent.SpeedFeel)
local PayoutSounds = require(script.Parent.PayoutSounds)
local RewardAudio = require(script.Parent.RewardAudio) -- workstream 8: AFK coin tick, gift fanfare
local BikeController = require(script.Parent.Parent.Controllers.BikeController)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)

local Feedback = {}

local GROAN_CHANCE = 0.35
local NOTICE_SOUNDS = { NOTE_BOUGHT = "Purchase", NOTE_NO_MONEY = "Error", NOTE_MAX = "Error", NOTE_ERROR = "Error" }
local boost = { sound = nil, flame = nil }
local bass = { volume = 0, queued = false, last = 0 } -- the bass thump for hits in the same moment
local slowMoSound = nil -- the long whoosh running through a slow-down
local boneGroup = {}
for _, bone in Bones.list do
	boneGroup[bone.id] = bone.group
end

-- The break sound for a bone-breaking hit (Config/BreakSounds): shattered, dislocated, or by the
-- body area of the first bone it reached.
local function breakSound(result)
	local report = State.run.report
	local hook = nil
	for _, bone in result.bones do
		if (report.bones[bone] or 0) >= BreakSounds.ShatterMph then
			hook = "Shatter"
			break
		end
	end
	hook = hook or (result.injury and BreakSounds.injuries[result.injury.id]) or BreakSounds.groups[boneGroup[result.bones[1]]]
	return if hook and Sfx.has(hook) then hook else BreakSounds.Fallback
end

-- High-speed breaks get an extra crunch, higher and louder the faster the hit (Config/BreakSounds Crunch).
local function breakCrunch(speed)
	local C = BreakSounds.Crunch
	if speed < C.MinSpeed then
		return
	end
	local share = math.clamp((speed - C.MinSpeed) / (C.FullAt - C.MinSpeed), 0, 1)
	Sfx.play("BreakCrunch", nil, {
		pitch = C.Pitch[1] + (C.Pitch[2] - C.Pitch[1]) * share,
		volume = C.Volume[1] + (C.Volume[2] - C.Volume[1]) * share,
	})
end

local function injuryFx()
	return State.profile == nil or State.profile.settings.injuryFx
end

-- Severity to a volume multiplier for the foley and surface layers (Config/BikeAudio Hit).
local function hitVolume(severity)
	local H = BikeSounds.Hit
	return H.MinVolume + (H.MaxVolume - H.MinVolume) * math.clamp(severity / H.FullAtSeverity, 0, 1)
end

-- What the body hit, as a sound (Config/Surfaces registry, default list when it isn't in there).
local function surfaceHit(part, surface, volume, severity)
	local sounds = Surface.sounds(surface and surface.Instance, surface and surface.Material)
	Sfx.play(sounds.hit, part, { volume = volume })
	if severity >= Surfaces.BigHitSeverity then
		Sfx.play("HitBig", part, { volume = volume })
	end
end

-- The bass thump under every hit (Config/ImpactFx Bass): louder the harder the hit. Several hits in
-- the same moment play one thump, at the loudest of their volumes.
local function bassHit(speed)
	local B = ImpactFx.Bass
	local share = math.clamp((speed - B.MinSpeed) / (B.FullAt - B.MinSpeed), 0, 1) ^ B.Curve
	bass.volume = math.max(bass.volume, B.Volume[1] + (B.Volume[2] - B.Volume[1]) * share)
	if bass.queued then
		return
	end
	bass.queued = true
	task.defer(function()
		bass.queued = false
		local now = os.clock()
		if now - bass.last >= B.Cooldown then
			bass.last = now
			Sfx.play("BassImpact", nil, { volume = bass.volume })
		end
		bass.volume = 0
	end)
end

local function onImpact(part, speed, result, kind, surface)
	if kind ~= "contact" then
		bassHit(speed)
	end
	if not injuryFx() then
		return
	end
	local severity = result.severity
	if kind == "contact" then -- sliding: a soft scrape, no crunch or shake
		Sfx.play("Thud", part)
		surfaceHit(part, surface, 0.4, 0)
		Vfx.burst("Impact", part.Position, 0.5)
		return
	end
	-- every hit: a random body-slam, what it hit, then the bone sound
	local volume = hitVolume(severity)
	Sfx.play("BodySlam", part, { volume = volume })
	if kind ~= "blast" then
		surfaceHit(part, surface, volume, severity)
	end
	if severity >= BreakSounds.MinSeverity then -- breaks play flat so they're loud wherever the camera is
		Sfx.play(breakSound(result))
		breakCrunch(speed)
	else
		Sfx.play(if severity >= 0.5 then "Squelch" else "Thud", part)
	end
	if severity >= 0.5 and math.random() < GROAN_CHANCE then
		Sfx.play("Groan", part)
	end
	Vfx.burst(if severity >= 1 then "BigImpact" else "Impact", part.Position, math.clamp(severity, 0.5, 2))
	CameraController.shake(math.min(severity, 2.5))
end

-- Lucky hit: a flash that is redder and fades slower for the bigger multipliers.
local function onLucky(lucky)
	Sfx.play(if lucky.mult >= 10 then "LuckyBig" else "Lucky")
	if Vfx.enabled then
		ScreenFlash.flash(Flashes[lucky.flash])
	end
end

-- Special impacts the server confirmed (Config/ImpactFx).
local function onStatus(id, limbId)
	local character = State.character
	if id == "concussion" then
		Sfx.play("Concussed")
		CameraController.shake(3)
	elseif id == "limb" and character then
		local part = ImpactRules.popLimb(character, limbId) -- the server already did; this is instant
		local limb = ImpactRules.limb(limbId)
		for _, name in if part or not limb then {} else limb.parts do
			part = part or character:FindFirstChild(name)
		end
		if part then
			Sfx.play("LimbPop", part)
			Vfx.burst("LimbPop", part.Position)
		end
		CameraController.shake(2)
	end
end

-- Where a trick sound plays: the bike while riding, the body for grabs while ragdolling.
local function trickPart()
	local chassis = BikeController.chassis()
	local character = State.character
	return chassis or (character and character.PrimaryPart)
end

-- The reward sound for every trick (Config/BikeAudio TrickReward), and for every fill of a held
-- grab's bar (UI/GrabBar), climbing in pitch. rewarded = wheelies that already rewarded this hold
-- (they tick, so they ting once); combo = tricks rewarded since the last landing.
local rewarded, combo = {}, 0

local function rewardTrick(def)
	if def.balance then
		if rewarded[def.id] then
			return
		end
		rewarded[def.id] = true
	end
	local R = BikeSounds.TrickReward
	Sfx.play(R.Hook, nil, { pitch = math.min(1 + combo * R.PitchStep, R.MaxPitch) })
	combo += 1
end

-- A move or grab began: the tailwhip / barspin whoosh, or a swish into the grab pose.
local function onTrickStarted(def)
	rewarded[def.id] = nil
	local hook = BikeSounds.Tricks[def.kind] and BikeSounds.Tricks[def.kind].start
	if hook then
		Sfx.play(hook, trickPart())
	end
end

-- A trick scored: a whoosh for each full flip, the catch at the end of a tailwhip or barspin.
local function onTrick(def)
	local hook = BikeSounds.Tricks[def.kind] and BikeSounds.Tricks[def.kind].done
	if hook then
		Sfx.play(hook, trickPart())
	end
	rewardTrick(def)
	local chassis = BikeController.chassis()
	if chassis then
		Vfx.burst("Trick", chassis.Position)
	end
end

-- A posed ragdoll starts a full turn (Controllers/RagdollController): the bike's flip whoosh.
local function onPosedTurn(_axis, core)
	Sfx.play(BikeSounds.Tricks.rotation.done, core)
end

-- The empty bike hit something after a bail: a bike clatter plus what it hit (Config/Surfaces).
local function onBikeHit(part, speed, surface)
	local W = BikeSounds.Wreck
	local t = math.clamp((speed - W.MinHit) / (W.FullAt - W.MinHit), 0, 1)
	local volume = W.Volume[1] + (W.Volume[2] - W.Volume[1]) * t
	Sfx.play("BikeHit", part, { volume = volume })
	Sfx.play(Surface.sounds(surface.Instance, surface.Material).hit, part, { volume = volume * W.SurfaceLayer })
end

local function onExploded(position)
	Sfx.play("Explosion")
	Vfx.burst("Explosion", position)
	CameraController.shake(3)
end

local function clearBoost()
	if boost.sound then
		boost.sound:destroy()
	end
	if boost.flame then
		boost.flame:destroy()
	end
	boost.sound, boost.flame = nil, nil
end

local function onBoost(on)
	if on and not boost.sound then
		local chassis = BikeController.chassis()
		local mount = chassis and chassis.Parent:FindFirstChild("BoosterMount", true)
		boost.sound = Sfx.loop("Boost", mount)
		boost.flame = if mount then Vfx.attach(mount:GetAttribute("Flame") or "Boost", mount.Nozzle) else nil
	end
	if boost.sound then
		boost.sound:set(on)
	end
	if boost.flame then
		boost.flame:set(on)
	end
end

local function onPhase(phase)
	if phase == "Ready" or phase == "Ragdoll" then
		clearBoost()
	end
end

-- The big slow-down: a long whoosh that fades out as time speeds back up. A mini cut: a short
-- whoosh. The slow-mo button: its own sound in, the whoosh out. handover = a stronger kind took
-- over (time stays slowed), so no sound out.
local function onSlowMo(on, kind, handover)
	if kind == "cut" then
		if on then
			Sfx.play("SlowMoCut")
		end
		return
	end
	if on then
		Sfx.fadeOut(slowMoSound, 0.2)
		slowMoSound = Sfx.play(if kind == "button" then "SlowMoButton" else "SlowMoIn")
	else
		Sfx.fadeOut(slowMoSound, if handover then 0.2 else 0.8)
		slowMoSound = nil
		if not handover then
			Sfx.play("SlowMoOut")
		end
	end
end

-- Leaving the ground: the tyre pop for every jump (bunnyhops too), plus a whoosh off kickers.
local function onLaunched(how)
	local chassis = BikeController.chassis()
	if how ~= "edge" then
		Sfx.play("BikeJump", chassis)
	end
	if how == "kicker" then
		Sfx.play("Launch")
	end
end

-- Landing: soft / normal / heavy by how hard it hit, plus a layer for what it landed on.
local function onLanded(impact, instance, material)
	local L = BikeSounds.Land
	local chassis = BikeController.chassis()
	local hook = if impact >= L.HeavyAbove then "BikeLandHeavy" elseif impact < L.SoftBelow then "BikeLandSoft" else "BikeLand"
	Sfx.play(hook, chassis)
	local t = math.clamp((impact - L.SoftBelow) / (L.HeavyAbove - L.SoftBelow), 0, 1)
	Sfx.play(Surface.sounds(instance, material).land, chassis, { volume = L.LayerVolume[1] + (L.LayerVolume[2] - L.LayerVolume[1]) * t })
end

local function onProfile(profile)
	Sfx.enabled = profile.settings.sfx
	Vfx.enabled = profile.settings.vfx
end

function Feedback.start()
	Sfx.preload()
	SpeedLines.start()
	Concussion.start()
	Wind.start()
	BikeAudio.start()
	SpinWhoosh.start()
	AbilityAudio.start()
	BodyTint.start()
	SpeedFeel.start()
	PayoutSounds.start()
	RewardAudio.start()
	State.Status:Connect(onStatus)
	State.SlowMo:Connect(onSlowMo)
	State.SlowMoHit:Connect(function()
		Sfx.play("SlowMoHit") -- flat, not from the part: the camera can be a long way off
	end)
	State.ProfileChanged:Connect(onProfile)
	State.Impact:Connect(onImpact)
	State.Trick:Connect(onTrick)
	State.TrickStarted:Connect(onTrickStarted)
	State.WheelieStarted:Connect(function()
		table.clear(rewarded) -- the wheelie has no TrickStarted; each wheelie rewards once
	end)
	State.PhaseChanged:Connect(function(phase)
		if phase ~= "Air" and phase ~= "Ragdoll" then
			combo = 0 -- landed (or respawned): the next jump starts from the normal pitch
		end
	end)
	State.PosedTurn:Connect(onPosedTurn)
	State.BikeHit:Connect(onBikeHit)
	State.LuckyHit:Connect(onLucky)
	State.Exploded:Connect(onExploded)
	State.BoostChanged:Connect(onBoost)
	State.PhaseChanged:Connect(onPhase)
	State.Launched:Connect(onLaunched)
	State.Landed:Connect(onLanded)
	State.ChainSlipped:Connect(function()
		Sfx.play("ChainSlip", BikeController.chassis())
	end)
	State.Bailed:Connect(function(reason)
		if reason == "crash" then
			Sfx.play("Crash")
		elseif reason == "player" then -- jumped off with the Bail button
			local character = State.character
			local root = character and character.PrimaryPart
			Sfx.play("BailJump", root)
			Sfx.play("BailLeap", root)
		elseif reason ~= "loopout" then -- looping out a wheelie: Feedback/AbilityAudio
			Sfx.play("Bail")
		end
	end)
	-- the trick bucket thrown away (Controllers/TrickBucket): a crash, a DJ scratch over the top
	State.MultLost:Connect(function()
		Sfx.play("TrickLostCrash")
		Sfx.play("TrickLostScratch")
	end)
	State.Payout:Connect(function()
		Sfx.play("Payout")
	end)
	State.CashedOut:Connect(function()
		Sfx.play("CashOut")
	end)
	State.Notify:Connect(function(key)
		local sound = NOTICE_SOUNDS[key]
		if sound then
			Sfx.play(sound)
		end
	end)
end

return Feedback
