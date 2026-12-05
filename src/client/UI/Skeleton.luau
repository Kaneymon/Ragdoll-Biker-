-- The payout x-ray: a film photo of the skeleton (art drawn by tools/xray/build_xray.js). The film
-- (soft tissue, glow, frame) is one image and every bone is its own image cut from a sprite sheet
-- (Config/XrayArt), tinted from x-ray white through orange and red to dark red as it gets hurt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Injuries = require(Shared.Config.Injuries)
local Xray = require(Shared.Config.UiAssets).Xray
local XrayArt = require(Shared.Config.XrayArt)
local UiKit = require(script.Parent.UiKit)

local Skeleton = {}

-- Bone damage grows with mph in a straight line, so a broken bone (300 mph) would be only 6% of the way
-- to dust. The tint follows a log scale instead, so every status from bruise to dust looks different.
local FIRST_HURT = Injuries.BoneStatuses[1].minMph
local LOG_DUST = math.log(1 + Injuries.Tuning.DustMph / FIRST_HURT)
local STOPS = { { 0, P.White }, { 0.13, P.XrayBruise }, { 0.5, P.XrayHurt }, { 1, P.XrayDust } }

function Skeleton.tint(mph)
	if mph <= 0 then
		return P.White
	end
	local t = math.clamp(math.log(1 + mph / FIRST_HURT) / LOG_DUST, 0, 1)
	for i = 2, #STOPS do
		local from, to = STOPS[i - 1], STOPS[i]
		if t <= to[1] then
			return from[2]:Lerp(to[2], (t - from[1]) / (to[1] - from[1]))
		end
	end
	return STOPS[#STOPS][2]
end

-- Returns the film image, a function set(boneMph) where boneMph = { [boneId] = mph }, and the bone
-- images top of the body first, { { image, position } }, for the drop-in (UI/PayoutAnim).
function Skeleton.new(parent, props)
	local size = XrayArt.size
	local film = UiKit.image(Xray.background, props)
	film.Parent = parent
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = size.X / size.Y
	aspect.Parent = film

	local bones, drops = {}, {}
	for _, piece in XrayArt.pieces do
		local x, y, w, h = table.unpack(piece.rect)
		local image = UiKit.image(Xray.sheets[piece.sheet], {
			Name = piece.bones[1],
			Size = UDim2.fromScale(w / size.X, h / size.Y),
			Position = UDim2.fromScale(piece.at[1] / size.X, piece.at[2] / size.Y),
			ImageRectOffset = Vector2.new(x, y),
			ImageRectSize = Vector2.new(w, h),
			ZIndex = piece.z,
			Parent = film,
		})
		bones[piece] = image
		table.insert(drops, { image = image, position = image.Position, x = piece.at[1], y = piece.at[2] })
	end
	table.sort(drops, function(a, b)
		if a.y ~= b.y then
			return a.y < b.y
		end
		return a.x < b.x
	end)

	return film, function(boneMph)
		for piece, image in bones do
			local worst = 0
			for _, id in piece.bones do
				worst = math.max(worst, boneMph[id] or 0)
			end
			image.ImageColor3 = Skeleton.tint(worst)
		end
	end, drops
end

return Skeleton
