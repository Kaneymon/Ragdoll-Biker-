-- Rules for the special impacts (Config/ImpactFx): concussions, limb pops and their bonuses.
-- Pure: the server decides with these; the client uses them for previews and effects.
local Config = script.Parent.Parent.Config
local ImpactFx = require(Config.ImpactFx)
local Bones = require(Config.Bones)
local Joints = require(script.Parent.Joints)
local Progression = require(script.Parent.Progression)

local ImpactRules = {}

local limbOfPart = {}
for id, limb in ImpactFx.Limb.list do
	for _, part in limb.parts do
		limbOfPart[part] = id
	end
end

-- Top speed limb pops compare against: the recorded best or this run's, whichever is higher.
function ImpactRules.topSpeed(recordSpeed: number?, runSpeed: number?): number
	return math.max(recordSpeed or 0, runSpeed or 0)
end

-- 0..1 speed line strength: 0 until within SpeedLines.Within of the top speed, 1 at it.
function ImpactRules.speedLineStrength(speed: number, top: number): number
	local S = ImpactFx.SpeedLines
	top = math.max(top, S.MinTopSpeed)
	return math.clamp((speed / top - (1 - S.Within)) / S.Within, 0, 1)
end

-- Has the player reached the level an effect needs (ImpactFx <effect>.MinLevel)? Test mode skips it.
function ImpactRules.unlocked(profile, effect: string): boolean
	local minLevel = ImpactFx[effect].MinLevel or 1
	return profile ~= nil and (Progression.testMode(profile) or Progression.level(profile.totalEarned) >= minLevel)
end

-- A dead stop on the head, within RecordShare of the hardest hit ever (raw mph).
function ImpactRules.isConcussion(partName: string, rawMph: number, recordMph: number, before: number, after: number): boolean
	local C = ImpactFx.Concussion
	if Bones.regions[partName] ~= "head" or rawMph < C.MinMph or rawMph < recordMph * C.RecordShare then
		return false
	end
	return before > 0 and after <= before * C.DeadStop
end

-- Which limb a body part belongs to (nil for head and torso).
function ImpactRules.limbOf(partName: string): string?
	return limbOfPart[partName]
end

function ImpactRules.limb(id: string)
	return ImpactFx.Limb.list[id]
end

-- Can this hit pop a limb? (the roll itself is the server's)
function ImpactRules.canPopLimb(partName: string, speed: number, top: number): boolean
	local L = ImpactFx.Limb
	return limbOfPart[partName] ~= nil and speed >= L.MinSpeed and speed >= top * (1 - L.Within)
end

-- Earnings bonus for the run: list of { id, mult, count } and their product.
function ImpactRules.bonuses(concussed: boolean, limbsLost: number)
	local list, mult = {}, 1
	if concussed then
		table.insert(list, { id = "concussion", mult = ImpactFx.Concussion.Mult, count = 1 })
		mult *= ImpactFx.Concussion.Mult
	end
	if limbsLost > 0 then
		local limbMult = ImpactFx.Limb.Mult ^ limbsLost
		table.insert(list, { id = "limb", mult = limbMult, count = limbsLost })
		mult *= limbMult
	end
	return list, mult
end

-- Pops a limb off the body: removes every joint, socket and pose drive between the limb and the
-- torso so it tumbles away on its own. Safe to call twice, and on both server and client.
-- Returns the limb's root part (where the effects go) or nil.
function ImpactRules.popLimb(character: Model, id: string): BasePart?
	local limb = ImpactFx.Limb.list[id]
	local joint = limb and Joints.find(character, limb.joint)
	local part0, part1 = nil, nil
	if joint then
		part0, part1 = Joints.parts(joint)
	end
	if not (part0 and part1) then
		return nil
	end
	local function links(a, b)
		return (a == part0 and b == part1) or (a == part1 and b == part0)
	end
	for _, item in character:GetDescendants() do
		if item:IsA("JointInstance") or item:IsA("NoCollisionConstraint") then
			if links(item.Part0, item.Part1) then
				item:Destroy()
			end
		elseif item:IsA("Constraint") then
			-- some rigs nest the socket's attachments inside other attachments, so go up to the part
			local a0, a1 = item.Attachment0, item.Attachment1
			if a0 and a1 and links(a0:FindFirstAncestorWhichIsA("BasePart"), a1:FindFirstAncestorWhichIsA("BasePart")) then
				item:Destroy()
			end
		end
	end
	if joint.Parent then
		joint:Destroy()
	end
	character:SetAttribute("Lost" .. id, true)
	return part1
end

return ImpactRules
