-- Aura Farmer Cape flutter, client-side only (nothing here replicates). Every cape in view (World/
-- BikerItems tags it Config/BikerItemModels Cape.Tag) is pulled down by gravity and pushed back by
-- the wind of its rider's speed, so it hangs at rest, streams out behind at speed and swings
-- sideways in turns, with a ripple running down it. Each joint chases its angle on a spring, so
-- stops, bumps and tumbles make it swing. The uploaded mesh bends on its bones (Bone.Transform);
-- the placeholder bends its welds (C0 = RestC0 x the bend). Both are named Cape1..CapeN, top down.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Models = require(ReplicatedStorage.Shared.Config.BikerItemModels)
local State = require(script.Parent.Parent.State)

local CapeFlutter = {}

local TUNE = Models.Cape
local MAX_DT = 0.05
local RESCAN_SECONDS = 1 -- how often a cape with no joints found yet is looked at again
local TAU = math.pi * 2
local DOWN = Vector3.new(0, -1, 0)

local capes = {} -- tagged Model -> { joints = { setter } | nil, links = { spring }, phase, rescanAt }

-- The joint's rest rotation in the cape root's space (item axes: x right, y up, z back).
local function boneRest(root, bone)
	local cf = bone.CFrame
	local parent = bone.Parent
	while parent and parent:IsA("Bone") do
		cf = parent.CFrame * cf
		parent = parent.Parent
	end
	if not (parent and parent:IsA("BasePart")) then
		return nil
	end
	local joint = parent:FindFirstChild("ItemWeld")
	local partInRoot = if joint and joint:IsA("Weld") and joint.Part0 == root then joint.C0 * joint.C1:Inverse() else root.CFrame:ToObjectSpace(parent.CFrame)
	return (partInRoot * cf).Rotation
end

-- One setter per joint, top down: setter(bend) bends that joint by `bend`, a rotation in item axes.
local function scan(model, root)
	local setters = {}
	local i = 1
	while true do
		local found = model:FindFirstChild("Cape" .. i, true)
		if found and found:IsA("Bone") then
			local rest = boneRest(root, found)
			if not rest then
				break
			end
			local back = rest:Inverse()
			setters[i] = function(bend)
				found.Transform = back * bend * rest
			end
		elseif found and found:IsA("Weld") then
			local rest = found:GetAttribute("RestC0")
			if typeof(rest) ~= "CFrame" then
				rest = found.C0
			end
			setters[i] = function(bend)
				found.C0 = rest * bend
			end
		else
			break
		end
		i += 1
	end
	return setters
end

local function add(model)
	if model:IsA("Model") then
		capes[model] = { joints = nil, links = {}, phase = math.random() * TAU, rescanAt = 0 }
	end
end

-- One spring step: returns the new angle and speed.
local function spring(angle, speed, target, dt)
	speed += (TUNE.Stiffness * (target - angle) - TUNE.Damping * speed) * dt
	return angle + speed * dt, speed
end

local function update(cape, root, dt, slow)
	local velocity = root.AssemblyLinearVelocity / slow
	local speed = velocity.Magnitude
	local frame = root.CFrame
	local push = math.min((speed / TUNE.StreamSpeed) ^ 2, TUNE.MaxPush)
	local wind = if speed > 1e-3 then frame:VectorToObjectSpace(-velocity / speed) else Vector3.zero
	local drape = frame:VectorToObjectSpace(DOWN) + wind * push
	local lift = math.clamp(math.atan2(drape.Z, -drape.Y), TUNE.MinLift, TUNE.MaxLift)
	local sway = math.clamp(math.atan2(drape.X, math.sqrt(drape.Y * drape.Y + drape.Z * drape.Z)), -TUNE.MaxSway, TUNE.MaxSway)

	local share = math.clamp(speed / TUNE.FlutterSpeed, 0, 1)
	local amplitude = TUNE.IdleFlutter + (TUNE.Flutter - TUNE.IdleFlutter) * share
	cape.phase = (cape.phase + TAU * (TUNE.Freq[1] + (TUNE.Freq[2] - TUNE.Freq[1]) * share) * dt) % TAU

	local count = #cape.joints
	for i, setter in cape.joints do
		local portion = if i == 1 then TUNE.FirstShare elseif count > 1 then (1 - TUNE.FirstShare) / (count - 1) else 0
		local link = cape.links[i]
		if not link then
			link = { angle = 0, speed = 0, sway = 0, swaySpeed = 0 }
			cape.links[i] = link
		end
		link.angle, link.speed = spring(link.angle, link.speed, lift * portion, dt)
		link.sway, link.swaySpeed = spring(link.sway, link.swaySpeed, sway * portion, dt)
		-- the ripple grows towards the hem
		local ripple = amplitude * math.sin(cape.phase - i * TUNE.WavePhase) * i / count
		setter(CFrame.Angles(-(link.angle + ripple), 0, 0) * CFrame.Angles(0, 0, link.sway))
	end
end

local function step(dt)
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local character = Players.LocalPlayer.Character
	local now = os.clock()
	for model, cape in capes do
		local root = model.PrimaryPart or model:FindFirstChild("ItemRoot")
		if not (root and root:IsA("BasePart") and model:IsDescendantOf(workspace)) then
			continue
		end
		local mine = character ~= nil and model:IsDescendantOf(character)
		if not mine and (root.Position - eye).Magnitude > TUNE.MaxDistance then
			continue
		end
		if not cape.joints or (#cape.joints == 0 and now >= cape.rescanAt) then
			cape.joints = scan(model, root)
			cape.links = {}
			cape.rescanAt = now + RESCAN_SECONDS
		end
		if #cape.joints > 0 then
			-- slow-mo slows the local rider's own world: undo it for the wind, slow the cape with it
			local slow = if mine then math.max(State.timeScale, 1e-3) else 1
			update(cape, root, math.min(dt, MAX_DT) * slow, slow)
		end
	end
end

function CapeFlutter.start()
	for _, model in CollectionService:GetTagged(TUNE.Tag) do
		add(model)
	end
	CollectionService:GetInstanceAddedSignal(TUNE.Tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TUNE.Tag):Connect(function(model)
		capes[model] = nil
	end)
	RunService.RenderStepped:Connect(step)
end

return CapeFlutter
