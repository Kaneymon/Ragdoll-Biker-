-- Keeps Robux effects live on this client: gravity (the Gravity Controller slider times any
-- gravity power-up, times the loaded map's gravity) and the stats, which are refreshed the moment a timed power-up runs out.
-- Gravity is set on this client only: the rider's own bike and ragdoll are simulated here.
-- Roblox caps workspace.Gravity at ENGINE_MAX_GRAVITY, so anything above that is added to the
-- rider's own parts every physics step. Slow motion (State.timeScale) scales gravity by the
-- time scale squared, so falls slow down as much as everything else.
-- Server buffs (Logic/ServerBuffs, bought by anyone in the server) count too: their stats are
-- refreshed when one starts, gets longer or runs out.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ServerBuffs = require(ReplicatedStorage:WaitForChild("Shared").Logic.ServerBuffs)
local State = require(script.Parent.Parent.State)

local RobuxEffects = {}

local CHECK_INTERVAL = 1 -- seconds between power-up expiry checks
local ENGINE_MAX_GRAVITY = 1000
local normalGravity = workspace.Gravity
local extraGravity = 0 -- the part of the gravity the engine can't do

local function updateWorkspace()
	local gravity = State.gravity * State.timeScale ^ 2
	workspace.Gravity = math.min(gravity, ENGINE_MAX_GRAVITY)
	extraGravity = gravity - workspace.Gravity
end

local function applyGravity(stats)
	State.gravity = normalGravity * stats.gravity * State.mapGravity
	updateWorkspace()
end

-- Pulls every loose assembly of the rider (body, ragdoll limbs, bike) down by the extra gravity.
local function pullRider(_, dt)
	local character = State.character
	if extraGravity <= 0 or not character then
		return
	end
	local pull = Vector3.new(0, -extraGravity * dt, 0)
	local done = {}
	for _, part in character:GetDescendants() do
		local root = part:IsA("BasePart") and part.AssemblyRootPart
		if root and not done[root] and not root.Anchored then
			done[root] = true
			root.AssemblyLinearVelocity += pull
		end
	end
end

-- Did any power-up or server buff run out between the two server times?
local function anyEnded(profile, from, to)
	local folder = ServerBuffs.folder()
	for _, list in { profile.powerups, if folder then folder:GetAttributes() else {} } do
		for _, endsAt in list do
			if type(endsAt) == "number" and endsAt > from and endsAt <= to then
				return true
			end
		end
	end
	return false
end

-- Stats and menus again (gravity, trick speed, the Store's time left).
local function refresh()
	if State.profile then
		State.setProfile(State.profile)
	end
end

local function watchExpiry()
	local last = workspace:GetServerTimeNow()
	while true do
		task.wait(CHECK_INTERVAL)
		local now = workspace:GetServerTimeNow()
		if State.profile and anyEnded(State.profile, last, now) then
			refresh()
		end
		last = now
	end
end

-- A server buff started or got longer (Services/ServerBuffService sets the attributes).
local function watchServerBuffs()
	local folder = ReplicatedStorage:WaitForChild(ServerBuffs.FOLDER)
	folder.AttributeChanged:Connect(refresh)
	refresh()
end

function RobuxEffects.start()
	State.StatsChanged:Connect(applyGravity)
	State.TimeScaleChanged:Connect(updateWorkspace)
	RunService.Stepped:Connect(pullRider)
	task.spawn(watchExpiry)
	task.spawn(watchServerBuffs)
end

return RobuxEffects
