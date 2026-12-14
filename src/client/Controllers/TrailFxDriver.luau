-- Bike trails, client-side. World/TrailFxBuilder and World/BikeBuilder build the equipped trail on the
-- bike's FrameRoot; every frame this runs it on each client:
--   TrailFxPath    path layers: client-only copies of each one, on Attachments in Terrain, drop one
--                  particle every Spacing studs along the path the emitter moved this frame. Those
--                  particles stay where they were dropped, so the trail draws the bike's route (a flip
--                  leaves a spiral in the sky), however fast it goes. Particles Emit()ted in one frame
--                  all appear where their emitter is when the frame is drawn, so each drop in a frame
--                  has its own copy (a pool of up to Config/TrailFx PathMaxPerFrame per layer).
--   TrailFxEmitter spray layers: their Rate follows the bike's speed (Config/TrailFx FullSpeed,
--                  MaxBoost); ground layers (sparks, dust, spray) stop while the tyre is off the ground.
--   TrailFxRibbon  the trail's ribbon (Trail): on or off; a flat one (tyre tracks) only on the ground.
--   TrailFxLight   the trail's PointLight: flickers.
-- Nothing shows until the bike is properly moving: above Config/TrailFx Gate studs/s, off again below
-- GateOff. The local bike's speed is divided by State.timeScale, so slow motion doesn't hide it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TrailFx = require(ReplicatedStorage.Shared.Config.TrailFx)
local State = require(script.Parent.Parent.State)

local TrailFxDriver = {}

local emitters = {} -- ParticleEmitter -> true
local lights = {} -- PointLight -> true
local ribbons = {} -- Trail -> true
local paths = {} -- source ParticleEmitter -> { template, pool = { { holder, emitter } }, spacing, last, carry }

local gates = setmetatable({}, { __mode = "k" }) -- FrameRoot -> trail showing (kept between frames)
local mine = setmetatable({}, { __mode = "k" }) -- FrameRoot -> it's the local player's bike

-- Speed and ground contact per FrameRoot, worked out once a frame.
local frameCache = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function bikeOf(root: Instance): Model?
	local node = root.Parent
	while node and node ~= workspace do
		if node:IsA("Model") and string.sub(node.Name, 1, 5) == "Bike_" then
			return node
		end
		node = node.Parent
	end
	return nil
end

local function isMine(root: BasePart): boolean
	local known = mine[root]
	if known == nil then
		local bike = bikeOf(root)
		known = bike ~= nil and bike.Name == "Bike_" .. Players.LocalPlayer.UserId
		mine[root] = known
	end
	return known
end

local function rigState(root: BasePart)
	local state = frameCache[root]
	if state then
		return state
	end
	local speed = root.AssemblyLinearVelocity.Magnitude
	if isMine(root) and State.timeScale > 0 then
		speed /= State.timeScale
	end
	local on = speed >= (if gates[root] then TrailFx.GateOff else TrailFx.Gate)
	gates[root] = on
	state = {
		speed = speed,
		on = on,
		-- spray layers fade in over the first stretch past the gate instead of popping on
		fade = if on then math.clamp((speed - TrailFx.GateOff) / (TrailFx.FadeIn - TrailFx.GateOff), 0, 1) else 0,
		grounded = nil,
	}
	frameCache[root] = state
	return state
end

local function grounded(root: BasePart, attachment: Attachment, state)
	if state.grounded == nil then
		params.FilterDescendantsInstances = { bikeOf(root) or root }
		local from = attachment.WorldPosition + Vector3.new(0, 1, 0)
		state.grounded = workspace:Raycast(from, Vector3.new(0, -(1 + TrailFx.GroundReach), 0), params) ~= nil
	end
	return state.grounded
end

-- The FrameRoot an emitter or light hangs off (it sits on an Attachment on the FrameRoot).
local function rigOf(instance): BasePart?
	local attachment = instance.Parent
	local root = attachment and attachment.Parent
	return if root and root:IsA("BasePart") then root else nil
end

local function stepEmitters()
	for e in emitters do
		local root = rigOf(e)
		if not root then
			continue
		end
		local state = rigState(root)
		local share = if state.on then math.min(state.speed / TrailFx.FullSpeed, TrailFx.MaxBoost) * state.fade else 0
		if share > 0 and e:GetAttribute("Ground") and not grounded(root, e.Parent, state) then
			share = 0
		end
		local rate = (e:GetAttribute("BaseRate") or 0) * share
		if math.abs(e.Rate - rate) > 0.5 or (rate == 0 and e.Rate ~= 0) then
			e.Rate = rate
		end
	end
end

-- Drops one of a path layer's particles at `at` with copy `index` of its pool (made when first needed).
local function drop(path, index: number, at: CFrame)
	local slot = path.pool[index]
	if not slot then
		local holder = Instance.new("Attachment")
		holder.Name = "TrailFxPath"
		local emitter = path.template:Clone()
		emitter.Parent = holder
		holder.Parent = workspace.Terrain
		slot = { holder = holder, emitter = emitter }
		path.pool[index] = slot
	end
	slot.holder.WorldCFrame = at
	slot.emitter:Emit(1)
end

local function stepPaths()
	local camera = workspace.CurrentCamera
	for source, path in paths do
		local attachment = source.Parent
		local root = rigOf(source)
		if not (root and attachment:IsA("Attachment")) then
			path.last = nil
			continue
		end
		local state = rigState(root)
		local on = state.on
		if on and source:GetAttribute("Ground") and not grounded(root, attachment, state) then
			on = false
		end
		if on and camera and not isMine(root) and (camera.CFrame.Position - root.Position).Magnitude > TrailFx.PathRange then
			on = false -- someone else's bike, far away: not worth the particles
		end
		if not on then
			path.last = nil
			continue
		end
		local cf = attachment.WorldCFrame
		local position = cf.Position
		local last = path.last
		path.last = position
		if not last then
			-- just turned on: start the path here
			drop(path, 1, cf)
			path.carry = 0
			continue
		end
		local distance = (position - last).Magnitude
		if distance > TrailFx.PathJump then
			path.carry = 0 -- teleported (respawn, new run): don't draw a line across the map
			continue
		end
		local step = path.spacing
		local first = step - path.carry -- distance along this frame's move to the next drop
		if distance < first then
			path.carry += distance
			continue
		end
		local count = math.floor((distance - first) / step) + 1
		if count > TrailFx.PathMaxPerFrame then
			-- very fast: spread this frame's drops out a little further instead of dropping more
			count = TrailFx.PathMaxPerFrame
			step = distance / count
			first = step
		end
		local rotation = cf.Rotation
		for i = 0, count - 1 do
			drop(path, i + 1, rotation + last:Lerp(position, (first + i * step) / distance))
		end
		path.carry = distance - (first + (count - 1) * step)
	end
end

local function stepRibbons()
	for trail in ribbons do
		local root = trail.Parent
		if not (root and root:IsA("BasePart")) then
			continue
		end
		local state = rigState(root)
		local on = state.on
		if on and trail:GetAttribute("Ground") and trail.Attachment0 then
			on = grounded(root, trail.Attachment0, state)
		end
		if trail.Enabled ~= on then
			trail.Enabled = on
		end
	end
end

local function stepLights()
	local now = os.clock()
	for light in lights do
		local root = rigOf(light)
		local state = root and rigState(root)
		local on = state ~= nil and state.on
		if light.Enabled ~= on then
			light.Enabled = on
		end
		if on then
			local base = light:GetAttribute("BaseBrightness") or 1
			local flicker = light:GetAttribute("Flicker") or 0
			light.Brightness = base * (0.4 + 0.6 * state.fade) * (1 - flicker * (0.5 + 0.5 * math.noise(now * 18, base * 7.3)))
		end
	end
end

local function step()
	table.clear(frameCache)
	stepPaths()
	stepEmitters()
	stepRibbons()
	stepLights()
end

local function addPath(source)
	if not source:IsA("ParticleEmitter") or paths[source] then
		return
	end
	local template = source:Clone()
	for _, tag in template:GetTags() do
		template:RemoveTag(tag)
	end
	template.Enabled = false
	template.Rate = 0
	paths[source] = { template = template, pool = {}, spacing = math.max(source:GetAttribute("Spacing") or 1, 0.1), last = nil, carry = 0 }
end

local function removePath(source)
	local path = paths[source]
	if not path then
		return
	end
	paths[source] = nil
	-- let what's already drawn fade out instead of vanishing with the bike
	task.delay(path.template.Lifetime.Max + 0.1, function()
		for _, slot in path.pool do
			slot.holder:Destroy()
		end
		path.template:Destroy()
	end)
end

local function track(tag, added, removed)
	CollectionService:GetInstanceAddedSignal(tag):Connect(added)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(removed)
	for _, instance in CollectionService:GetTagged(tag) do
		added(instance)
	end
end

local function trackSet(set, tag)
	track(tag, function(instance)
		set[instance] = true
	end, function(instance)
		set[instance] = nil
	end)
end

function TrailFxDriver.start()
	trackSet(emitters, "TrailFxEmitter")
	trackSet(lights, "TrailFxLight")
	trackSet(ribbons, "TrailFxRibbon")
	track("TrailFxPath", addPath, removePath)
	RunService.RenderStepped:Connect(step)
end

return TrailFxDriver
