-- Records the run for the payout's POV replay of the hardest hit (UI/ReplayWindow, tuning in
-- Config/PayoutFx Replay). On the ramps (where runs pay out) it keeps a rolling buffer, SampleRate
-- times a second, of the CFrames of every part of the rider, the bike (later its wreck) and moving
-- props near the rider: loose physics parts, other riders and anything a script moves, such as the
-- Space Station hazards under the camera. When a hit (State.Impact) is the hardest of the run so
-- far, the last Before seconds are kept and the next After seconds are added to them: that window
-- (MaxLength at most) is the replay.
-- The rider and bike are copied as the run starts, because the server removes the wrecked bike a
-- few seconds after a bail and the replay is built at the payout. Each copied part carries a
-- ReplayIndex attribute: its place in `parts` and in every frame's list of CFrames.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PayoutFx = require(Shared.Config.PayoutFx)
local VisualCopy = require(Shared.Util.VisualCopy)
local State = require(script.Parent.Parent.State)

local ImpactRecorder = {}

local R = PayoutFx.Replay
local TAG = "ReplayIndex"
ImpactRecorder.TAG = TAG
local PREPARING = { Ready = true, Riding = true, Air = true, Ragdoll = true, Resting = true } -- copy the rider and bike
local RECORDING = { Riding = true, Air = true, Ragdoll = true, Resting = true }
local SCANNING = { Riding = true, Air = true, Ragdoll = true } -- look for moving props
local HEAD_ACCESSORIES = { Hat = true, Hair = true, Face = true, Eyebrow = true, Eyelash = true }

-- This run: { character, bike, parts = { BasePart }, index = { [BasePart] = i }, templates (Folder),
-- props (Folder in templates), propCount, clock (seconds recorded) }. parts[1] is the head.
local run = nil
local ring = {} -- the last Before seconds of frames: { t, cf = { [i] = CFrame } } (nil = part gone)
local best = nil -- the hardest hit so far: { frames, damage, hitAt, closeAt, open, part (index) }
local sampleTimer, scanTimer = 0, 0
local lastSeen = {} -- part -> its CFrame at the last prop scan (scripted movers show up by moving)
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude

local function clear()
	run, best = nil, nil
	ring, lastSeen = {}, {}
	sampleTimer, scanTimer = 0, 0
end

local function bikeOf(character)
	local link = character:FindFirstChild("Bike")
	local bike = link and link:IsA("ObjectValue") and link.Value
	return if bike and bike.Parent then bike else nil
end

-- Every part of `model` you can see, after what's already in `into`, up to MaxTracked in all.
local function visibleParts(model, into)
	for _, part in model:GetDescendants() do
		if #into >= R.MaxTracked then
			break
		end
		if part:IsA("BasePart") and part.Transparency < 1 and part ~= into[1] then
			table.insert(into, part)
		end
	end
end

local function attachedTo(handle, head)
	for _, item in handle:GetChildren() do
		if item:IsA("JointInstance") or item:IsA("WeldConstraint") then
			if item.Part0 == head or item.Part1 == head then
				return true
			end
		elseif item:IsA("Constraint") then
			local a0, a1 = item.Attachment0, item.Attachment1
			if (a0 and a0.Parent == head) or (a1 and a1.Parent == head) then
				return true
			end
		end
	end
	return false
end

-- The head and what's worn on it (hats, hair, face): hidden in the replay, the camera is in there.
local function onHead(character, head)
	local set = { [head] = true }
	for _, accessory in character:GetChildren() do
		local handle = accessory:IsA("Accessory") and accessory:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") and (HEAD_ACCESSORIES[accessory.AccessoryType.Name] or attachedTo(handle, head)) then
			set[handle] = true
		end
	end
	return set
end

-- A look-only copy of `model` whose recorded parts (parts[first..last]) carry their index. Parts of
-- the copy that aren't recorded are hidden: they would never move.
local function copyModel(model, parts, first, last)
	for i = first, last do
		parts[i]:SetAttribute(TAG, i)
	end
	local copy = VisualCopy.clone(model)
	for i = first, last do
		parts[i]:SetAttribute(TAG, nil)
	end
	if copy then
		for _, part in copy:GetDescendants() do
			if part:IsA("BasePart") and part:GetAttribute(TAG) == nil then
				part.Transparency = 1
			end
		end
	end
	return copy
end

local function hide(part)
	part.Transparency = 1
	for _, item in part:GetDescendants() do
		if item:IsA("Decal") then
			item.Transparency = 1
		end
	end
end

-- Starts a run's recording: which parts to record, and their look-only copies.
local function track(character, bike)
	local head = character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return nil
	end
	local parts = { head }
	visibleParts(character, parts)
	local riderCount = #parts
	if bike then
		visibleParts(bike, parts)
	end
	local templates = Instance.new("Folder")
	templates.Name = "ReplayTemplates"
	local rider = copyModel(character, parts, 1, riderCount)
	if not rider then
		return nil
	end
	rider.Name = "Rider"
	rider.Parent = templates
	if bike and #parts > riderCount then
		local copy = copyModel(bike, parts, riderCount + 1, #parts)
		if copy then
			copy.Name = "Bike"
			copy.Parent = templates
		end
	end
	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = templates

	local index = {}
	for i, part in parts do
		index[part] = i
	end
	local hidden = {}
	for part in onHead(character, head) do
		if index[part] then
			hidden[index[part]] = true
		end
	end
	for _, part in rider:GetDescendants() do
		if part:IsA("BasePart") and hidden[part:GetAttribute(TAG)] then
			hide(part)
		end
	end
	return { character = character, bike = bike, parts = parts, index = index, templates = templates, props = props, propCount = 0, clock = 0 }
end

local function sample()
	local last = ring[#ring]
	if last and last.t == run.clock then
		return -- already have this moment
	end
	local cf = {}
	for i, part in run.parts do
		if part.Parent then
			cf[i] = part.CFrame
		end
	end
	local frame = { t = run.clock, cf = cf }
	table.insert(ring, frame)
	while ring[1].t < run.clock - R.Before do
		table.remove(ring, 1)
	end
	if best and best.open then
		table.insert(best.frames, frame)
		best.open = run.clock < best.closeAt
	end
end

-- Moving props ----------------------------------------------------------------------------------
local function addProp(part)
	local copy = VisualCopy.part(part)
	if not copy then
		return
	end
	table.insert(run.parts, part)
	local i = #run.parts
	run.index[part] = i
	copy:SetAttribute(TAG, i)
	copy.Parent = run.props
	run.propCount += 1
end

local function consider(part, seen)
	if run.index[part] or part.Transparency >= 1 or run.propCount >= R.MaxProps then
		return
	end
	local cf = part.CFrame
	seen[part] = cf
	local moving
	if part.Anchored then -- moved by a script: it's somewhere else since the last scan
		local before = lastSeen[part]
		moving = before ~= nil and before ~= cf
	else
		moving = part.AssemblyLinearVelocity.Magnitude >= R.PropMinSpeed * State.timeScale
	end
	if moving then
		addProp(part)
	end
end

local function scanProps()
	if run.propCount >= R.MaxProps then
		return
	end
	local center = run.parts[1].Position
	local exclude = { run.character, Workspace.Terrain }
	if run.bike then
		table.insert(exclude, run.bike)
	end
	overlap.FilterDescendantsInstances = exclude
	local seen = {}
	for _, part in Workspace:GetPartBoundsInRadius(center, R.PropRadius, overlap) do
		consider(part, seen)
	end
	-- things a script moves under the camera (the Space Station hazards), in case queries skip them
	local camera = Workspace.CurrentCamera
	if camera then
		for _, part in camera:GetDescendants() do
			if part:IsA("BasePart") and (part.Position - center).Magnitude <= R.PropRadius + part.Size.Magnitude / 2 then
				consider(part, seen)
			end
		end
	end
	lastSeen = seen
end

-- Every frame -----------------------------------------------------------------------------------
local function step(dt)
	local phase = State.phase
	local character = State.character
	if not PREPARING[phase] or not character or not character.Parent or not State.rules().payout then
		return
	end
	local bike = bikeOf(character)
	if not run or run.character ~= character or (bike ~= nil and run.bike ~= bike) then
		clear()
		-- (a rider that can't be copied isn't tried again every frame)
		local ok, tracked = pcall(track, character, bike)
		if not ok then
			warn("[ImpactRecorder] couldn't copy the rider:", tracked)
		end
		run = (ok and tracked) or { character = character, bike = bike, failed = true }
	end
	if run.failed or not RECORDING[phase] then
		return
	end
	run.clock += dt
	if SCANNING[phase] then
		scanTimer += dt
		if scanTimer >= R.PropScanEvery then
			scanTimer = 0
			scanProps()
		end
	end
	local interval = 1 / R.SampleRate
	sampleTimer += dt
	if sampleTimer >= interval then
		sampleTimer %= interval
		sample()
	end
end

-- A hit harder than any before it this run starts a new replay window round it.
local function onImpact(part, _speed, result, kind)
	if not run or run.failed or not result or not R.Kinds[kind or "hit"] or not RECORDING[State.phase] then
		return
	end
	if best and result.mph <= best.damage then
		return
	end
	sample() -- the moment of the hit itself
	best = { frames = table.clone(ring), damage = result.mph, hitAt = run.clock, closeAt = run.clock + R.After, open = true, part = run.index[part] }
end

-- The hardest hit's replay, or nil if nothing was hit this run:
-- { frames = { { t, cf = { [index] = CFrame } } } with t from 0, hitAt, length, hitPart (index or nil),
--   head = 1 (the head's index), templates = Folder (Rider, Bike, Props: copies tagged ReplayIndex) }.
-- The frames and templates are never changed afterwards: copy the templates, don't move them.
function ImpactRecorder.replay()
	if not run or run.failed or not best or #best.frames < 2 then
		return nil
	end
	local frames = best.frames
	local last = frames[#frames].t
	local first = 1
	while frames[first].t < last - R.MaxLength do
		first += 1
	end
	local start = frames[first].t
	local out = {}
	for i = first, #frames do
		table.insert(out, { t = frames[i].t - start, cf = frames[i].cf })
	end
	if #out < 2 then
		return nil
	end
	return { frames = out, hitAt = math.max(best.hitAt - start, 0), length = last - start, hitPart = best.part, head = 1, templates = run.templates }
end

function ImpactRecorder.start()
	RunService.Heartbeat:Connect(step)
	State.Impact:Connect(onImpact)
	State.RunReset:Connect(clear) -- a new character: a new run
	State.PhaseChanged:Connect(function(phase)
		if phase == "Payout" and best then
			best.open = false -- the replay ends where the payout starts
		end
	end)
end

return ImpactRecorder
