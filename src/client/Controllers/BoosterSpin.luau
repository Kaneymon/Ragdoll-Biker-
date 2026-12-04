-- Booster animation, client-side only: fans, propellers and turbines spin, the fireworks bundle and
-- the rocket roll and rattle while they fire, and neon exhausts glow white-hot.
-- World/GearBuilder tags each booster's "Rotor" Motor6D (BoosterRotor, with its idle / boost / wind
-- / spool / shake attributes from Config/GearModels) and its neon shapes (BoosterGlow). Every bike
-- in view spins at idle plus a windmill share of its speed; the local rider's booster also spools
-- up to full speed while the boost button is held (other riders' boost isn't sent to this client).
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local State = require(script.Parent.Parent.State)
local BikeController = require(script.Parent.BikeController)

local BoosterSpin = {}

local ROTOR_TAG = "BoosterRotor"
local GLOW_TAG = "BoosterGlow"
local MAX_DISTANCE = 300 -- studs from the camera; farther rotors stop updating
local WIND_CAP = 0.6 -- windmilling tops out at this share of the boost spin
local GLOW_HOT = Color3.fromRGB(255, 245, 220)
local GLOW_RESPONSE = 8
local TAU = math.pi * 2

local rotors = {} -- Motor6D -> { angle, speed }
local glows = {} -- BasePart -> { base = Color3, heat = number }
local boosting = false
local random = Random.new()

local function localBike()
	local chassis = BikeController.chassis()
	return chassis and chassis.Parent
end

local function step(dt)
	local camera = workspace.CurrentCamera
	local eye = camera and camera.CFrame.Position or Vector3.zero
	local mine = localBike()
	local alpha = 1 - math.exp(-GLOW_RESPONSE * dt)

	for joint, spin in rotors do
		local hub = joint.Part0
		if not hub or not joint.Parent then
			continue
		end
		local isMine = mine ~= nil and joint:IsDescendantOf(mine)
		if not isMine and (hub.Position - eye).Magnitude > MAX_DISTANCE then
			continue
		end
		local idle, boost = joint:GetAttribute("idle") or 0, joint:GetAttribute("boost") or 0
		local wind = math.min((joint:GetAttribute("wind") or 0) * hub.AssemblyLinearVelocity.Magnitude, boost * WIND_CAP)
		local target = if isMine and boosting then boost else idle + wind
		local spool = joint:GetAttribute("spool") or 4
		spin.speed += (target - spin.speed) * (1 - math.exp(-spool * dt))
		spin.angle = (spin.angle + spin.speed * dt) % TAU

		local level = if boost > 0 and isMine and boosting then math.clamp(spin.speed / boost, 0, 1) else 0
		local shake = (joint:GetAttribute("shake") or 0) * level
		local offset = if shake > 0 then Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), 0) * shake else Vector3.zero
		-- the -Z face is the front, so a positive angle turns the fan clockwise seen from behind
		joint.Transform = CFrame.new(offset) * CFrame.Angles(0, 0, spin.angle)
	end

	for part, glow in glows do
		local hot = boosting and mine ~= nil and part:IsDescendantOf(mine)
		local heat = glow.heat + ((if hot then 1 else 0) - glow.heat) * alpha
		if math.abs(heat - glow.heat) > 1e-3 then
			glow.heat = heat
			part.Color = glow.base:Lerp(GLOW_HOT, heat)
		end
	end
end

local function track(tag, list, make)
	local function add(instance)
		list[instance] = make(instance)
	end
	for _, instance in CollectionService:GetTagged(tag) do
		add(instance)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance)
		list[instance] = nil
	end)
end

function BoosterSpin.start()
	track(ROTOR_TAG, rotors, function()
		return { angle = 0, speed = 0 }
	end)
	track(GLOW_TAG, glows, function(part)
		return { base = part.Color, heat = 0 }
	end)
	State.BoostChanged:Connect(function(on)
		boosting = on
	end)
	RunService.RenderStepped:Connect(step)
end

return BoosterSpin
