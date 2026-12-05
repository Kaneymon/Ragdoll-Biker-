-- Speed soft cap for gravity (Config/ImpactFx SpeedCap, Logic/SpeedCurve). Past the knee, the speed
-- gravity adds to the rider's flight counts x Scale: the bike in the air, the limp body and the
-- empty bike after a bail. Before each physics step the part of the coming step's gravity that
-- would speed a group up along its direction of travel is taken back down to that share. The whole
-- group (every piece of the body) gets the same change, as gravity pulls them all alike, and the
-- sideways part of gravity is left alone so the flight still curves the same way.
-- Pedalling, boosters, launches and blasts cap their own pushes where they happen (BikeController,
-- GearController, RagdollController, Blast).
-- Hit detectors expect gravity's pull between two frames; correction(group) tells them what was
-- taken back this frame (DamageDetector "body", WreckDetector "wreck").
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ImpactFx = require(Shared.Config.ImpactFx)
local State = require(script.Parent.Parent.State)
local BikeController = require(script.Parent.BikeController)

local SpeedCap = {}

local C = ImpactFx.SpeedCap
local corrections = { body = Vector3.zero, wreck = Vector3.zero } -- group -> velocity change this frame

-- The moving assemblies of a model (or one part's), each once.
local function roots(instances: { Instance }): { BasePart }
	local list, seen = {}, {}
	for _, item in instances do
		local root = item:IsA("BasePart") and item.AssemblyRootPart
		if root and not seen[root] and not root.Anchored then
			seen[root] = true
			table.insert(list, root)
		end
	end
	return list
end

-- Takes back (1 - Scale) of what gravity adds to this group's speed past the knee over dt seconds.
-- Returns the velocity change given to every assembly (slow-motion units).
local function capGroup(list: { BasePart }, dt: number): Vector3
	local mass, momentum = 0, Vector3.zero
	for _, root in list do
		local m = root.AssemblyMass
		mass += m
		momentum += root.AssemblyLinearVelocity * m
	end
	if mass <= 0 then
		return Vector3.zero
	end
	local scale = State.timeScale
	local velocity = momentum / mass / scale -- real speed
	local speed = velocity.Magnitude
	if speed <= C.Knee then
		return Vector3.zero
	end
	local direction = velocity.Unit
	if direction.Y >= 0 then -- climbing: gravity is slowing it, not speeding it up
		return Vector3.zero
	end
	-- real speed gravity adds this step: its pull along the travel over dt of game time
	local gain = math.min(State.gravity * dt * scale * -direction.Y, speed - C.Knee)
	local change = direction * (-(1 - C.Scale) * gain * scale)
	for _, root in list do
		root.AssemblyLinearVelocity += change
	end
	return change
end

local function wreck(character): Model?
	local link = character:FindFirstChild("Bike")
	local bike = link and link:IsA("ObjectValue") and link.Value
	return if bike and bike:GetAttribute("Wrecked") then bike else nil
end

local function step(_, dt)
	corrections.body, corrections.wreck = Vector3.zero, Vector3.zero
	local character = State.character
	if not character or dt <= 0 then
		return
	end
	if State.phase == "Air" then
		local chassis = BikeController.chassis() -- riding in the air: the bike carries the rider
		if chassis and chassis.Parent then
			capGroup(roots({ chassis }), dt)
		end
	elseif State.phase == "Ragdoll" then
		corrections.body = capGroup(roots(character:GetDescendants()), dt)
		local bike = wreck(character)
		if bike then
			corrections.wreck = capGroup(roots(bike:GetDescendants()), dt)
		end
	end
end

-- The velocity change the cap gave a group ("body" or "wreck") before this frame's physics step.
function SpeedCap.correction(group: string): Vector3
	return corrections[group] or Vector3.zero
end

function SpeedCap.start()
	RunService.Stepped:Connect(step)
end

return SpeedCap
