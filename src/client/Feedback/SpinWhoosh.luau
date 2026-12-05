-- Spin whooshes (Config/ImpactFx Spin): while the ragdoll spins fast, a whoosh plays every
-- TurnsPerWhoosh turns, so a faster spin whooshes more often, higher, and louder (volume = turns
-- a second / FullVolumeTurns, 0 to 1).
-- The spin is the body core's angular speed with slow motion taken out, smoothed so a single
-- jolt from a hit doesn't count as spinning.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ImpactFx = require(Shared.Config.ImpactFx)
local Sfx = require(Shared.Services.Sfx)
local Ragdoll = require(Shared.Logic.Ragdoll)
local State = require(script.Parent.Parent.State)
local RagdollController = require(script.Parent.Parent.Controllers.RagdollController)

local SpinWhoosh = {}

local S = ImpactFx.Spin
local TURN = math.pi * 2
local rate = 0 -- smoothed spin, radians/s
local turned = 0 -- radians since the last whoosh
local lastWhoosh = 0

local function reset()
	rate, turned = 0, 0
end

local function step(dt)
	-- A posed body turns under the stick and whooshes each turn itself (Feedback onPosedTurn).
	local character = State.phase == "Ragdoll" and not State.run.posed and RagdollController.character()
	local core = character and character.Parent and Ragdoll.core(character)
	if not core then
		reset()
		return
	end
	local measured = core.AssemblyAngularVelocity.Magnitude / State.timeScale
	rate += (measured - rate) * math.min(1, dt * S.Response)
	if rate < S.MinRate then
		turned = 0
		return
	end
	turned += rate * dt * State.timeScale -- in game time, so slow motion spaces the whooshes out too
	local now = os.clock()
	if turned >= S.TurnsPerWhoosh * TURN and now - lastWhoosh >= S.MinGap then
		turned = 0
		lastWhoosh = now
		local share = math.clamp((rate - S.MinRate) / (S.FullRate - S.MinRate), 0, 1)
		Sfx.play("SpinWhoosh", nil, {
			volume = math.clamp(rate / TURN / S.FullVolumeTurns, 0, 1),
			pitch = (S.Pitch[1] + (S.Pitch[2] - S.Pitch[1]) * share) * State.timeScale ^ 0.5,
		})
	end
end

function SpinWhoosh.start()
	RunService.Heartbeat:Connect(step)
end

return SpinWhoosh
