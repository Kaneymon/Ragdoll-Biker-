-- The payout sheet's entrance (UI/PayoutSheet, tuning in Config/PayoutFx Sheet): the x-ray's bones
-- drop in one after another from the top of the body down, the receipt types out like a
-- typewriter, then the total slams down with a scale punch while the clipboard shakes.
-- Fires State.PayoutBeat ("bone", "type", "slam") so Feedback/PayoutSounds can play along.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PayoutFx = require(Shared.Config.PayoutFx)
local State = require(script.Parent.Parent.State)

local PayoutAnim = {}

local S = PayoutFx.Sheet
local rng = Random.new()

-- parts (all optional):
--   bones = { { image, position } } in drop order (UI/Skeleton), position = where it ends up
--   typed = { TextLabel } in typing order
--   total = the GuiObject holding the total (it slams; it should be anchored at its middle)
--   shake = the GuiObject that shakes when the total lands
--   slamAt = seconds until the slam (default Sheet.SlamAt)
-- Returns stop(): puts everything where it ends up and stops. Safe to call more than once.
function PayoutAnim.play(parts)
	local bones = parts.bones or {}
	local typed = parts.typed or {}
	local total, shake = parts.total, parts.shake
	local slamAt = parts.slamAt or S.SlamAt
	local home = shake and shake.Position
	local scale = nil
	if total then
		scale = total:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		scale.Parent = total
		total.Visible = false
	end

	-- everything starts hidden
	for _, bone in bones do
		bone.image.ImageTransparency = 1
	end
	local lengths, letters = {}, 0
	for i, label in typed do
		lengths[i] = utf8.len(label.Text) or #label.Text
		letters += lengths[i]
		label.MaxVisibleGraphemes = 0
	end

	local landed = {} -- bone index -> true once it's down
	local fallen, shown, slammed, done = 0, 0, false, false
	local ends = math.max(if #bones > 0 then S.BoneSpread + S.BoneDrop else 0, if #typed > 0 then S.TypeStart + S.TypeTime else 0, if total then slamAt + S.SlamTime + math.max(S.PunchTime, S.ShakeTime) else 0)
	local started = os.clock()
	local connection

	local function stop()
		if done then
			return
		end
		done = true
		connection:Disconnect()
		for _, bone in bones do
			bone.image.Position = bone.position
			bone.image.ImageTransparency = 0
		end
		for _, label in typed do
			label.MaxVisibleGraphemes = -1
		end
		if total then
			total.Visible = true
			scale.Scale = 1
		end
		if shake then
			shake.Position = home
		end
	end

	local function dropBones(t)
		local count, any = #bones, false
		for i, bone in bones do
			if not landed[i] then
				local begin = if count > 1 then (i - 1) / (count - 1) * S.BoneSpread else 0
				local p = math.clamp((t - begin) / S.BoneDrop, 0, 1)
				if p <= 0 then
					break -- the rest start later still
				end
				local eased = 1 - (1 - p) ^ 3
				bone.image.Position = bone.position - UDim2.fromScale(0, S.BoneFall * (1 - eased))
				bone.image.ImageTransparency = 1 - p
				if p >= 1 then
					landed[i] = true
					fallen += 1
					any = true
				end
			end
		end
		if any then
			State.PayoutBeat:Fire("bone")
		end
	end

	local function typeOut(t)
		local want = math.floor(letters * math.clamp((t - S.TypeStart) / S.TypeTime, 0, 1))
		if want <= shown then
			return
		end
		shown = want
		local left = shown
		for i, label in typed do
			label.MaxVisibleGraphemes = if shown >= letters then -1 else math.clamp(left, 0, lengths[i])
			left -= lengths[i]
		end
		State.PayoutBeat:Fire("type")
	end

	local function slam(t)
		local u = t - slamAt
		if u < 0 then
			return
		end
		total.Visible = true
		if u < S.SlamTime then -- falling onto the paper, faster and faster
			local p = u / S.SlamTime
			scale.Scale = S.SlamFrom + (1 - S.SlamFrom) * p * p
			return
		end
		if not slammed then
			slammed = true
			State.PayoutBeat:Fire("slam")
		end
		local v = math.clamp((u - S.SlamTime) / S.PunchTime, 0, 1)
		scale.Scale = 1 + (S.Punch - 1) * math.sin(math.pi * v) -- bulges, then settles
		if shake then
			local w = (u - S.SlamTime) / S.ShakeTime
			local amount = if w < 1 then S.ShakePixels * (1 - w) ^ 2 else 0
			shake.Position = home + UDim2.fromOffset(rng:NextNumber(-amount, amount), rng:NextNumber(-amount, amount))
		end
	end

	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if fallen < #bones then
			dropBones(t)
		end
		if shown < letters then
			typeOut(t)
		end
		if total then
			slam(t)
		end
		if t >= ends then
			stop()
		end
	end)
	return stop
end

return PayoutAnim
