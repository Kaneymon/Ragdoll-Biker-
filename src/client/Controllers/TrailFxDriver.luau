-- Particle trails, client-side: World/TrailFxBuilder tags each trail emitter TrailFxEmitter (with its
-- BaseRate, Idle share and Ground flag) and each trail light TrailFxLight. Every frame this sets an
-- emitter's Rate from its bike's speed (Config/TrailFx FullSpeed, MaxBoost), cuts ground layers
-- (sparks, dust, spray) while the tyre is off the ground, and flickers the lights.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TrailFx = require(ReplicatedStorage.Shared.Config.TrailFx)

local TrailFxDriver = {}

local emitters = {} -- ParticleEmitter -> true
local lights = {} -- PointLight -> true

local function rigOf(instance)
	local attachment = instance.Parent
	return attachment and attachment.Parent -- the bike's FrameRoot
end

-- Speed and ground contact per FrameRoot, worked out once a frame.
local frameCache = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function rigState(root: BasePart)
	local state = frameCache[root]
	if state then
		return state
	end
	state = { speed = root.AssemblyLinearVelocity.Magnitude, grounded = nil }
	frameCache[root] = state
	return state
end

local function grounded(root: BasePart, attachment: Attachment, state)
	if state.grounded == nil then
		local bike = root:FindFirstAncestorOfClass("Model")
		params.FilterDescendantsInstances = { bike or root }
		local from = attachment.WorldPosition + Vector3.new(0, 1, 0)
		state.grounded = workspace:Raycast(from, Vector3.new(0, -(1 + TrailFx.GroundReach), 0), params) ~= nil
	end
	return state.grounded
end

local function step()
	table.clear(frameCache)
	for e in emitters do
		local root = rigOf(e)
		if not (root and root:IsA("BasePart")) then
			continue
		end
		local state = rigState(root)
		local speed = state.speed
		local share
		if speed < TrailFx.MinSpeed then
			share = e:GetAttribute("Idle") or 0
		else
			share = math.clamp(speed / TrailFx.FullSpeed, e:GetAttribute("Idle") or 0, TrailFx.MaxBoost)
		end
		if share > 0 and e:GetAttribute("Ground") and not grounded(root, e.Parent, state) then
			share = 0
		end
		local rate = (e:GetAttribute("BaseRate") or 0) * share
		if math.abs(e.Rate - rate) > 0.5 or (rate == 0 and e.Rate ~= 0) then
			e.Rate = rate
		end
	end
	local now = os.clock()
	for light in lights do
		local root = rigOf(light)
		local moving = root and root:IsA("BasePart") and rigState(root).speed >= TrailFx.MinSpeed
		local base = light:GetAttribute("BaseBrightness") or 1
		local flicker = light:GetAttribute("Flicker") or 0
		local jitter = 1 - flicker * (0.5 + 0.5 * math.noise(now * 18, base * 7.3))
		light.Brightness = if moving then base * jitter else base * 0.35 * jitter
	end
end

local function track(set, tag)
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance)
		set[instance] = true
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance)
		set[instance] = nil
	end)
	for _, instance in CollectionService:GetTagged(tag) do
		set[instance] = true
	end
end

function TrailFxDriver.start()
	track(emitters, "TrailFxEmitter")
	track(lights, "TrailFxLight")
	RunService.RenderStepped:Connect(step)
end

return TrailFxDriver
