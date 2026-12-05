-- Look-only copies of parts and models, for ViewportFrames (the payout replay, UI/ReplayScene):
-- every part anchored, not colliding, touched or queried, and everything that isn't looks
-- (scripts, sounds, joints, constraints, effects, prompts, guis, links) removed.
local VisualCopy = {}

-- What a copy keeps besides its parts. Humanoid, clothing and body colours keep a character dressed.
local KEEP = {
	"BasePart", "Model", "Folder", "Accoutrement", "Humanoid", "HumanoidDescription", "BodyColors", "Clothing",
	"ShirtGraphic", "CharacterMesh", "DataModelMesh", "SurfaceAppearance", "Decal", "Attachment", "WrapLayer",
	"WrapTarget", "NumberValue", "StringValue",
}

local function keep(item)
	for _, class in KEEP do
		if item:IsA(class) then
			return true
		end
	end
	return false
end

local function settle(part)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
end

-- Strips a copy down to its looks (in place). Returns it.
function VisualCopy.strip(root: Instance): Instance
	for _, item in root:GetDescendants() do
		if item.Parent and not keep(item) then -- (skips what went with a removed ancestor)
			item:Destroy()
		end
	end
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") then
			settle(item)
		elseif item:IsA("Humanoid") then
			item.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			item.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			item.BreakJointsOnDeath = false
			item.RequiresNeck = false
			item.EvaluateStateMachine = false
		end
	end
	if root:IsA("BasePart") then
		settle(root)
	end
	return root
end

-- A stripped copy, even of something that isn't Archivable (characters aren't). nil if it can't
-- be copied.
function VisualCopy.clone(instance: Instance): Instance?
	local archivable = instance.Archivable
	if not pcall(function()
		instance.Archivable = true
	end) then
		return nil
	end
	local ok, copy = pcall(instance.Clone, instance)
	instance.Archivable = archivable
	return if ok and copy then VisualCopy.strip(copy) else nil
end

-- A copy of one part on its own: parts parented under it are left out (they're copied, and moved,
-- separately if wanted).
function VisualCopy.part(part: BasePart): BasePart?
	local copy = VisualCopy.clone(part)
	if not copy then
		return nil
	end
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") and item.Parent then
			item:Destroy()
		end
	end
	return copy :: BasePart
end

return VisualCopy
