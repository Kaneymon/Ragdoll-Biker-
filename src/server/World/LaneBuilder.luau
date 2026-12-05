-- One player's mega ramp lane on one map (Logic/MapGeometry.lane, Config/Lanes): a copy of the
-- standard mega ramp (Config/MegaRamp) in its owner's slot, shaped by their upgrades: a start deck,
-- the ramp at their Steepness and Wideness, a runout and their kickers (the standard kicker, or
-- their launchers side by side), with barriers down both sides and metal walls round the kickers.
-- Chipboard supports box in the space under it down to the ground: steeper lanes stand above the
-- map's hill (which follows the standard angle), and on terrain maps the terrain sits a little
-- below every lane. Built while the game runs by Services/LaneService (never baked into the place).
-- No yields: a lane is built in one go, so it never shows half-built.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MegaRamp = require(Shared.Config.MegaRamp)
local LaneConfig = require(Shared.Config.Lanes)
local MapGeometry = require(Shared.Logic.MapGeometry)
local Build = require(script.Parent.Build)
local RampKit = require(script.Parent.RampKit)

local LaneBuilder = {}

local KICKER_DEPTH = 40 -- kicker segments reach this far under their surface (into the ground)
local HILL_BELOW = 0.4 -- the part hill and shelf sit this far under the ramp line (World/MapBuilder)
local SUPPORT_INSET = 0.3 -- supports are this much narrower each side than the deck (no shared faces)

local function support(props, className)
	local look = MegaRamp.surface
	props.Name = "Support"
	props.Material, props.MaterialVariant, props.Color = look.material, look.variant, MegaRamp.support.color
	return Build.part(props, className)
end

-- Two wedges filling the triangle a, b, c (all in one plane), `thickness` thick across that plane.
local function triangle(parent, a, b, c, thickness)
	local ab, ac, bc = b - a, c - a, c - b
	if ab:Cross(ac).Magnitude < 0.05 then -- no area: nothing to fill
		return
	end
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	support({ Size = Vector3.new(thickness, height, math.abs(ab:Dot(back))), CFrame = CFrame.fromMatrix((a + b) / 2, right, up, back), Parent = parent }, "WedgePart")
	support({ Size = Vector3.new(thickness, height, math.abs(ac:Dot(back))), CFrame = CFrame.fromMatrix((a + c) / 2, -right, up, -back), Parent = parent }, "WedgePart")
end

-- A box under a flat stretch of deck from z0 to z1, from `top` down to `bottom`.
local function box(parent, x, width, z0, z1, top, bottom)
	if top - bottom > 0.05 and z1 - z0 > 0.05 then
		support({ Size = Vector3.new(width, top - bottom, z1 - z0), CFrame = CFrame.new(x, (top + bottom) / 2, (z0 + z1) / 2), Parent = parent })
	end
end

-- Fills under the lane down to the ground where there would be a gap.
local function supports(def, g, lane, model)
	local spec = MegaRamp.standard
	local thickness = spec.ramp.thickness
	local width = lane.width - SUPPORT_INSET * 2
	local below = if def.terrain then def.terrain.underRamp else HILL_BELOW
	local shelfBelow = if def.terrain then def.terrain.underShelf else HILL_BELOW
	local steeper = lane.angle > g.rampAngle + 1e-3
	-- supports start inside the deck and end a deck's thickness into the ground
	local inside = Vector3.yAxis * (thickness / 2)
	local function floor(z)
		return MapGeometry.rampY(g, z) - below - thickness
	end
	if steeper or below > thickness / 2 then
		local a, b = lane.bottom - inside, lane.top - inside
		local c = Vector3.new(lane.x, floor(lane.top.Z), lane.top.Z)
		local d = Vector3.new(lane.x, floor(lane.bottom.Z), lane.bottom.Z)
		triangle(model, a, b, c, width)
		triangle(model, a, c, d, width)
		box(model, lane.x, width, lane.top.Z - spec.startDeck, lane.top.Z, lane.top.Y - thickness / 2, c.Y)
	end
	if shelfBelow > thickness / 2 then -- under the runout (the kickers already reach the ground)
		box(model, lane.x, width, lane.bottom.Z, lane.kickStart.Z, lane.bottom.Y - thickness / 2, lane.bottom.Y - shelfBelow - thickness)
	end
end

-- The lane as a Model named Lane_<slot> (not parented). def = the map's Config/Maps entry, g = its
-- MapGeometry.get, lane = MapGeometry.lane(g, slot, slots, upgrades).
function LaneBuilder.build(def, g, lane)
	local spec = MegaRamp.standard
	local thickness = spec.ramp.thickness
	local stretch = LaneConfig.barrierStretch
	local model = Instance.new("Model")
	model.Name = "Lane_" .. lane.slot
	RampKit.deck(model, "StartDeck", lane.top - Vector3.zAxis * spec.startDeck, Vector3.zAxis, Vector3.yAxis, spec.startDeck, lane.width, thickness, stretch)
	RampKit.deck(model, "Ramp", lane.top, lane.down, lane.normal, g.rampLength, lane.width, thickness, stretch)
	RampKit.deck(model, "Runout", lane.bottom, Vector3.zAxis, Vector3.yAxis, spec.runout, lane.width, thickness, stretch)
	for _, kicker in lane.kickers do
		local folder = Build.model("Kicker_" .. kicker.id, model)
		RampKit.kicker(folder, kicker.start, Vector3.zAxis, kicker.width, kicker.radius, kicker.endAngle, kicker.segments, KICKER_DEPTH)
	end
	supports(def, g, lane, model)
	model:SetAttribute("Slot", lane.slot)
	return model
end

return LaneBuilder
