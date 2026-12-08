-- Body-part hit flash (Config/ImpactFx BodyTint): every hit flashes the hurt body part red. The red
-- fades in over FadeIn, holds for Hold, then fades out over FadeOut (real seconds, slow motion or
-- not), and the limb is back to normal. How deep the red is grows with the part's damage
-- this run (the sum of its bones' damage, Logic/InjuryModel, grouped by body part as Config/Bones
-- does for R6 and R15). A hit during a flash fades in again from wherever it is. Sliding contact
-- doesn't flash. The flash is a Highlight per body part (fill only, no outline, hidden behind
-- anything in front of it), so it shows over Shirts, Pants and T-shirts on every rig; layered
-- clothing and accessories are their own meshes and stay untinted on top of it. It goes away with
-- the character (respawn) and is cleared on every new run.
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
local tints = {} -- body part -> { highlight, color, alpha, fromAlpha, t } (t = seconds into the flash)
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
	if kind == "contact" or not injuryFx() or not part or not character or not part:IsDescendantOf(character) or not Bones.byPart[part.Name] then
		return
	end
	local tint = tints[part]
	if not tint or not tint.highlight.Parent then
		tint = { highlight = newHighlight(part) }
		tints[part] = tint
	end
	local s = shade(damageOf(part.Name))
	tint.color = colorAt(s)
	tint.alpha = B.Transparency[1] + (B.Transparency[2] - B.Transparency[1]) * s
	tint.fromAlpha = tint.highlight.FillTransparency -- a hit mid-flash fades in from where it is
	tint.t = 0
	tint.highlight.FillColor = tint.color
	tint.highlight.Enabled = true
	local now = os.clock()
	if now - thumpAt >= B.ThumpGap then
		thumpAt = now
		Sfx.play("TintThump")
	end
end

-- Fill transparency t seconds into a flash: fade in, hold, fade out (1 = invisible). nil = done.
local function flashAlpha(tint, t: number): number?
	if t < B.FadeIn then
		return tint.fromAlpha + (tint.alpha - tint.fromAlpha) * (t / B.FadeIn)
	end
	t -= B.FadeIn
	if t < B.Hold then
		return tint.alpha
	end
	t -= B.Hold
	if t < B.FadeOut then
		return tint.alpha + (1 - tint.alpha) * (t / B.FadeOut)
	end
	return nil
end

local function step(dt)
	for part, tint in tints do
		if not tint.highlight.Parent then
			tints[part] = nil
		elseif tint.t then
			tint.t += dt
			local alpha = flashAlpha(tint, tint.t)
			tint.highlight.FillTransparency = alpha or 1
			if not alpha then
				tint.t = nil -- done: the limb is back to normal until the next hit
				tint.highlight.Enabled = false -- off Roblox's count of 31 Highlights drawn at once
			end
		end
	end
end

function BodyTint.start()
	State.Impact:Connect(onImpact)
	State.RunReset:Connect(clear)
	RunService.RenderStepped:Connect(step)
end

return BodyTint
