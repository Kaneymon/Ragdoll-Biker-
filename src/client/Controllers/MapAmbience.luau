-- Each player's own sky, lighting and gravity for the map they have loaded (Config/MapLighting).
-- Lighting changed on a client stays on that client, so riders on different maps see different
-- skies at the same time. In the Lobby the place's own sky and lighting come back.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapLighting = require(Shared.Config.MapLighting)
local Tutorial = require(Shared.Config.Tutorial)
local Location = require(Shared.Logic.Location)
local EventRules = require(Shared.Logic.EventRules)
local State = require(script.Parent.Parent.State)

local MapAmbience = {}

local SKY_FACES = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }
local LIGHTING_KEYS = {
	"ClockTime", "GeographicLatitude", "Brightness", "ExposureCompensation", "Ambient", "OutdoorAmbient",
	"ColorShift_Top", "ColorShift_Bottom", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ShadowSoftness",
}
local EFFECT_KEYS = {
	atmosphere = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" },
	bloom = { "Intensity", "Size", "Threshold" },
	sunRays = { "Intensity", "Spread" },
	colorCorrection = { "Brightness", "Contrast", "Saturation", "TintColor" },
}
local CLOUD_KEYS = { "Cover", "Density", "Color" }

local objects = {} -- atmosphere, bloom, sunRays, colorCorrection, sky
local lobby = nil -- the place's own settings, captured at start
local current = nil -- map id being shown ("" = lobby)
local backdrop = nil -- { model, offset } that follows the camera

local function find(class)
	local existing = Lighting:FindFirstChildOfClass(class)
	if existing then
		return existing
	end
	local new = Instance.new(class)
	new.Parent = Lighting
	return new
end

local function snapshot(instance, keys)
	local out = {}
	for _, key in keys do
		out[key] = instance[key]
	end
	return out
end

local function capture()
	objects.sky = find("Sky")
	objects.atmosphere = find("Atmosphere")
	objects.bloom = find("BloomEffect")
	objects.sunRays = find("SunRaysEffect")
	objects.colorCorrection = Lighting:FindFirstChild("MapColorCorrection") or Instance.new("ColorCorrectionEffect")
	objects.colorCorrection.Name = "MapColorCorrection"
	objects.colorCorrection.Parent = Lighting
	lobby = {
		sky = snapshot(objects.sky, SKY_FACES),
		celestial = objects.sky.CelestialBodiesShown, sunSize = objects.sky.SunAngularSize, starCount = objects.sky.StarCount,
		lighting = snapshot(Lighting, LIGHTING_KEYS),
		clouds = false,
		colorCorrection = { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) },
	}
	for name, keys in EFFECT_KEYS do
		if name ~= "colorCorrection" then
			lobby[name] = snapshot(objects[name], keys)
		end
	end
end

local function tween(instance, goal, seconds)
	if next(goal) then
		TweenService:Create(instance, TweenInfo.new(seconds, Enum.EasingStyle.Sine), goal):Play()
	end
end

local function pick(values, keys)
	local out = {}
	for _, key in keys do
		if values[key] ~= nil then
			out[key] = values[key]
		end
	end
	return out
end

local function setClouds(spec, seconds)
	local clouds = workspace.Terrain:FindFirstChild("MapClouds")
	if not spec then
		if clouds then
			clouds:Destroy()
		end
		return
	end
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Name = "MapClouds"
		clouds.Cover = 0
		clouds.Parent = workspace.Terrain
	end
	tween(clouds, pick(spec, CLOUD_KEYS), seconds)
end

local function clearBackdrop()
	if backdrop then
		backdrop.model:Destroy()
		backdrop = nil
	end
end

-- A ringed gas giant far off in the sky; it moves with the camera so it never gets closer.
local function buildPlanet(spec)
	local model = Instance.new("Model")
	model.Name = "SkyPlanet"
	local function part(props)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		for k, v in props do
			p[k] = v
		end
		p.Parent = model
		return p
	end
	local r = spec.diameter / 2
	local centre = CFrame.Angles(math.rad(spec.tilt), 0, math.rad(spec.tilt * 0.6))
	part({ Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.one * spec.diameter, Color = spec.color, CFrame = centre })
	-- cloud bands: thin discs through the planet, a little wider than it, in slightly different colours
	for i, band in { { -0.35, 0.92 }, { 0.05, 0.85 }, { 0.42, 0.95 } } do
		local y = band[1] * r
		local width = 2 * math.sqrt(r * r - y * y) + 4
		part({ Name = "Band" .. i, Shape = Enum.PartType.Cylinder, Size = Vector3.new(r * 0.12, width, width), Color = spec.color:Lerp(Color3.fromRGB(170, 110, 80), band[2] - 0.6), CFrame = centre * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)) })
	end
	local segments, inner, outer = 72, r * 1.35, r * 2.05
	for ring, bounds in { { inner, inner + (outer - inner) * 0.55 }, { inner + (outer - inner) * 0.62, outer } } do
		local radius = (bounds[1] + bounds[2]) / 2
		local width = bounds[2] - bounds[1]
		for i = 1, segments do
			local a = (i / segments) * math.pi * 2
			part({ Name = "Ring" .. ring, Size = Vector3.new(width, 2, 2 * math.pi * radius / segments + 2), Color = spec.ring, Transparency = 0.15 * ring, CFrame = centre * CFrame.Angles(0, a, 0) * CFrame.new(radius, 0, 0) })
		end
	end
	model.WorldPivot = centre
	return model
end

local function setBackdrop(spec)
	clearBackdrop()
	if not (spec and spec.planet) then
		return
	end
	local model = buildPlanet(spec.planet)
	model.Parent = workspace.CurrentCamera
	backdrop = { model = model, offset = spec.planet.direction.Unit * spec.planet.distance, rotation = model.WorldPivot.Rotation }
end

local function followCamera()
	if backdrop then
		local camera = workspace.CurrentCamera
		backdrop.model:PivotTo(CFrame.new(camera.CFrame.Position + backdrop.offset) * backdrop.rotation)
	end
end

local function apply(preset, seconds)
	local sky = objects.sky
	for i, face in SKY_FACES do
		sky[face] = preset.sky[face] or preset.sky[i]
	end
	sky.CelestialBodiesShown = preset.celestial ~= false
	sky.SunAngularSize = preset.sunSize or 11
	sky.StarCount = preset.starCount or 3000
	tween(Lighting, pick(preset.lighting, LIGHTING_KEYS), seconds)
	for name, keys in EFFECT_KEYS do
		if preset[name] then
			tween(objects[name], pick(preset[name], keys), seconds)
		end
	end
	setClouds(preset.clouds, seconds)
	setBackdrop(preset.backdrop)
	State.mapGravity = preset.gravity or 1
	if State.profile then
		State.refreshStats() -- re-applies gravity (Controllers/RobuxEffects)
	end
end

local function loadedMap()
	local location = Location.of(Players.LocalPlayer)
	if location == Location.TUTORIAL then
		return Tutorial.lighting -- the tutorial hill (Config/Tutorial)
	end
	if (location ~= Location.RAMP and location ~= Location.EVENT) or not State.profile then
		return ""
	end
	return EventRules.lightingId(State.profile, location) -- the event arena looks like the map it copies
end

local function refresh(instant)
	local id = loadedMap()
	if id == current then
		return
	end
	current = id
	apply(MapLighting.maps[id] or lobby, if instant then 0 else MapLighting.TweenSeconds)
end

function MapAmbience.start()
	capture()
	Players.LocalPlayer:GetAttributeChangedSignal(Location.ATTRIBUTE):Connect(function()
		refresh(false)
	end)
	State.ProfileChanged:Connect(function()
		refresh(false)
	end)
	RunService:BindToRenderStep("MapBackdrop", Enum.RenderPriority.Camera.Value + 1, followCamera)
	refresh(true)
end

return MapAmbience
