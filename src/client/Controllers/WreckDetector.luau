-- The empty bike after a bail: tells Feedback each time it hits something (State.BikeHit), the
-- way DamageDetector does for the body: a sudden change in speed with the world in that direction.
-- This client simulates the bike after it bails (Logic/BikeWreck), so its speeds are real here.
-- Tuning in Config/BikeAudio Wreck.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ground = require(Shared.Logic.Ground)
local BikeAudio = require(Shared.Config.BikeAudio)
local State = require(script.Parent.Parent.State)
local SpeedCap = require(script.Parent.SpeedCap)

local WreckDetector = {}

local W = BikeAudio.Wreck
local bike = nil -- the bike being listened to
local startedAt = 0
local lastHit = 0
local lastVelocity = {} -- assembly root -> its velocity last frame
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function stop()
	bike = nil
	table.clear(lastVelocity)
end

-- Every separate moving piece of the bike: the frame and bars, and each wheel once it's on a hinge.
local function assemblies()
	local roots, seen = {}, {}
	for _, part in bike:GetDescendants() do
		local root = part:IsA("BasePart") and part.CanCollide and part.AssemblyRootPart
		if root and not seen[root] and not root.Anchored then
			seen[root] = true
			table.insert(roots, root)
		end
	end
	return roots
end

local function step(dt)
	if not bike then
		return
	end
	local now = os.clock()
	if not bike.Parent or now - startedAt > W.ListenFor then
		stop()
		return
	end
	local scale = State.timeScale
	-- gravity's pull since last frame, less what the speed cap took back (Controllers/SpeedCap)
	local gravityStep = Vector3.new(0, -State.gravity * scale * scale * dt, 0) + SpeedCap.correction("wreck")
	-- the biggest sudden change this frame: one sound per knock, not one per wheel
	local best, bestAmount, bestChange, bestTravel = nil, W.MinHit, nil, 0
	for _, root in assemblies() do
		local velocity = root.AssemblyLinearVelocity
		local previous = lastVelocity[root]
		lastVelocity[root] = velocity
		if previous then
			local change = velocity - (previous + gravityStep)
			local amount = change.Magnitude / scale
			if amount > bestAmount then
				best, bestAmount, bestChange = root, amount, change
				bestTravel = math.max(previous.Magnitude, velocity.Magnitude) * dt
			end
		end
	end
	if not best or now - startedAt < W.IgnoreAfterBail or now - lastHit < W.Cooldown then
		return
	end
	local reach = best.Size.Magnitude / 2 + W.Reach + bestTravel
	local surface = workspace:Raycast(best.Position, -bestChange.Unit * reach, rayParams)
	if surface then
		lastHit = now
		State.BikeHit:Fire(best, bestAmount, surface)
	end
end

local function onBailed()
	local character = State.character
	local link = character and character:FindFirstChild("Bike")
	local current = link and link:IsA("ObjectValue") and link.Value
	stop()
	if current then
		bike = current
		startedAt = os.clock()
		rayParams.FilterDescendantsInstances = Ground.instances()
	end
end

function WreckDetector.start()
	RunService.Heartbeat:Connect(step)
	State.Bailed:Connect(onBailed)
	State.PhaseChanged:Connect(function(phase)
		if phase == "Loading" or phase == "Ready" or phase == "Riding" then
			stop()
		end
	end)
	-- Slow motion rescales every velocity on purpose: rescale the remembered ones to match.
	State.TimeScaleChanged:Connect(function(scale, previous)
		local ratio = scale / previous
		for root, velocity in lastVelocity do
			lastVelocity[root] = velocity * ratio
		end
	end)
end

return WreckDetector
