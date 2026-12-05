-- Body-part damage tint (Config/ImpactFx BodyTint): each hurt body part takes on a colour from light
-- red to a deep, almost black red as its damage this run grows (the sum of its bones' damage,
-- Logic/InjuryModel, grouped by body part as Config/Bones does for R6 and R15). Every hit flashes the
-- part and fades it into its new colour over Flash seconds of game time, so slow motion stretches
-- it; sliding contact only fades. The tint is a Highlight per body part (fill only, no outline,
-- hidden behind anything in front of it), so it shows over Shirts, Pants and T-shirts on every rig;
-- layered clothing and accessories are their own meshes and stay untinted on top of it. It goes
-- away with the character (respawn) and is cleared on every new run.
-- Uses at most one Highlight per body part (15 on R15); Roblox draws at most 31 at a time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ImpactFx = require(Shared.Config.ImpactFx)
local Bones = require(Shared.Config.Bones)
local Sfx = require(Shared.Services.Sfx)
local State = require(script.Parent.Parent.State)

local BodyTint = {}

local B = ImpactFx.BodyTint
local tints = {} -- body part -> { highlight, fromColor, fromAlpha, toColor, toAlpha, t }
local thumpAt = 0

-- The part's damage this run: the sum of its bones' damage mph.
local function damageOf(partName: string): number
	local report = State.run.report
	local total = 0
	for _, bone in Bones.byPart[partName] or {} do
		total += report.bones[bone] or 0
	end
	return total
end

-- 0..1 how far along the colours the part is (log scale from StartMph to FullMph).
local function shade(mph: number): number
	if mph <= B.StartMph then
		return 0
	end
	return math.clamp(math.log(mph / B.StartMph) / math.log(B.FullMph / B.StartMph), 0, 1)
end

local function colorAt(t: number): Color3
	local colors = B.Colors
	if #colors == 1 then
		return colors[1]
	end
	local x = t * (#colors - 1)
	local i = math.clamp(math.floor(x) + 1, 1, #colors - 1)
	return colors[i]:Lerp(colors[i + 1], math.clamp(x - (i - 1), 0, 1))
end

local function newHighlight(part: BasePart): Highlight
	local highlight = Instance.new("Highlight")
	highlight.Name = "DamageTint"
	highlight.Adornee = part
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.OutlineTransparency = 1
	highlight.FillTransparency = 1
	highlight.FillColor = B.Colors[1]
	highlight.Parent = part
	return highlight
end

local function clear()
	for _, tint in tints do
		tint.highlight:Destroy()
	end
	table.clear(tints)
end

local function injuryFx(): boolean
	return State.profile == nil or State.profile.settings.injuryFx
end

local function onImpact(part, _speed, _result, kind)
	local character = State.character
	if not injuryFx() or not part or not character or not part:IsDescendantOf(character) or not Bones.byPart[part.Name] then
		return
	end
	local tint = tints[part]
	if not tint or not tint.highlight.Parent then
		tint = { highlight = newHighlight(part), toColor = B.Colors[1], toAlpha = 1 }
		tints[part] = tint
	end
	local s = shade(damageOf(part.Name))
	local flash = kind ~= "contact"
	-- start from the flash, or (sliding) from wherever the tint is right now
	tint.fromColor = if flash then B.FlashColor else tint.highlight.FillColor
	tint.fromAlpha = if flash then B.FlashTransparency else tint.highlight.FillTransparency
	tint.toColor = colorAt(s)
	tint.toAlpha = B.Transparency[1] + (B.Transparency[2] - B.Transparency[1]) * s
	tint.t = 0
	local now = os.clock()
	if flash and now - thumpAt >= B.ThumpGap then
		thumpAt = now
		Sfx.play("TintThump")
	end
end

local function step(dt)
	for part, tint in tints do
		if not tint.highlight.Parent then
			tints[part] = nil
		elseif tint.t and tint.t < 1 then
			tint.t = math.min(1, tint.t + dt * State.timeScale / B.Flash)
			local k = 1 - (1 - tint.t) ^ 2 -- fast out of the flash, settling into the colour
			tint.highlight.FillColor = tint.fromColor:Lerp(tint.toColor, k)
			tint.highlight.FillTransparency = tint.fromAlpha + (tint.toAlpha - tint.fromAlpha) * k
		end
	end
end

function BodyTint.start()
	State.Impact:Connect(onImpact)
	State.RunReset:Connect(clear)
	RunService.RenderStepped:Connect(step)
end

return BodyTint
