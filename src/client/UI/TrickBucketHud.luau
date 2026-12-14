-- The trick bucket on the HUD (Controllers/TrickBucket): "+0.45" under the run multiplier, growing
-- with each trick.
--  * Secured (State.MultBanked): it flies up into the multiplier, which pops to its new value.
--  * Lost (State.MultLost): it goes big, bold and red, then is sliced in half, the halves sliding
--    apart as they fade.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local Localize = require(Shared.Services.Localize)
local State = require(script.Parent.Parent.State)
local UiKit = require(script.Parent.UiKit)

local TrickBucketHud = {}

local SIZE = UDim2.fromOffset(320, 60)
local POSITION = UDim2.new(0.5, 0, 0, 102) -- just under the multiplier (UI/Hud)
local IN_RUN = { Riding = true, Air = true, Ragdoll = true }

-- secured: flies into the multiplier
local BANK_TIME = 0.22
local BANK_RISE = 60 -- pixels up, onto the multiplier

-- lost: grows red, then the slice
local LOST_GROW = TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local LOST_SCALE = 1.7
local LOST_HOLD = 0.28 -- seconds big and red before the slice
local SLICE_SLIDE = TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SLICE_FADE = TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local SLICE_SHIFT = 46 -- pixels each half slides along the cut
local SLICE_DROP = 10 -- pixels the halves move apart across the cut
local SLICE_TILT = 9 -- degrees each half tips as it goes
local SLASH_TIME = 0.18 -- the white cut line's flash

local ui = {}

local function caption(parent, text, color)
	return UiKit.caption({ text = text, style = "Title", color = color, Size = UDim2.fromScale(1, 1), Parent = parent })
end

local function textOf(amount: number): string
	return Localize.get("HUD_PENDING", Format.mult(amount))
end

local function tween(object, info, goal)
	local t = TweenService:Create(object, info, goal)
	t:Play()
	return t
end

local function refresh()
	local run = State.run
	ui.label.Visible = IN_RUN[State.phase] == true and #run.pending > 0
	if ui.label.Visible then
		ui.label.Text = textOf(run.pendingMult)
	end
end

local function onTrick(_def, _bonus, pending)
	ui.label.Text = textOf(pending)
	ui.label.Visible = IN_RUN[State.phase] == true
	UiKit.pop(ui.label)
end

-- Secured: a copy of the label flies up into the multiplier and fades, then the multiplier pops.
local function onBanked(amount, multiplier)
	ui.label.Visible = false
	local flyer = caption(ui.gui, textOf(amount), P.KitLight)
	flyer.AnchorPoint = Vector2.new(0.5, 0)
	flyer.Size, flyer.Position = SIZE, POSITION
	local info = TweenInfo.new(BANK_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local scale = Instance.new("UIScale")
	scale.Parent = flyer
	tween(scale, info, { Scale = 0.6 })
	tween(flyer, info, { Position = POSITION - UDim2.fromOffset(0, BANK_RISE), TextTransparency = 1 })
	local stroke = flyer:FindFirstChildOfClass("UIStroke")
	if stroke then
		tween(stroke, info, { Transparency = 1 })
	end
	task.delay(BANK_TIME, function()
		flyer:Destroy()
		ui.mult.Text = Localize.get("HUD_MULT", Format.mult(multiplier))
		ui.mult.Visible = IN_RUN[State.phase] == true
		UiKit.pop(ui.mult)
	end)
end

-- One half of the sliced label: a CanvasGroup (it clips) holding the whole label, shifted so only
-- its top or bottom half shows. top = the top half.
local function half(parent, text, top: boolean)
	local group = Instance.new("CanvasGroup")
	group.BackgroundTransparency = 1
	group.Size = UDim2.fromScale(1, 0.5)
	group.Position = if top then UDim2.fromScale(0, 0) else UDim2.fromScale(0, 0.5)
	group.Parent = parent
	local label = caption(group, text, P.KitDanger)
	label.Size = UDim2.fromScale(1, 2)
	label.Position = if top then UDim2.fromScale(0, 0) else UDim2.fromScale(0, -1)
	return group
end

-- Lost: big, bold and red, then cut in half; the halves slide apart along the cut and fade.
local function onLost(amount)
	ui.label.Visible = false
	local text = textOf(amount)
	local holder = Instance.new("Frame")
	holder.Name = "LostBucket"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Size, holder.Position = SIZE, POSITION
	holder.Parent = ui.gui
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local top, bottom = half(holder, text, true), half(holder, text, false)
	tween(scale, LOST_GROW, { Scale = LOST_SCALE })
	task.delay(LOST_HOLD, function()
		-- the cut: a white line flashes across the middle, and the halves part
		local slash = Instance.new("Frame")
		slash.BorderSizePixel = 0
		slash.BackgroundColor3 = P.KitLight
		slash.AnchorPoint = Vector2.new(0.5, 0.5)
		slash.Position = UDim2.fromScale(0.5, 0.5)
		slash.Size = UDim2.new(0, 0, 0, 3)
		slash.ZIndex = 2
		slash.Parent = holder
		local slashInfo = TweenInfo.new(SLASH_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		tween(slash, slashInfo, { Size = UDim2.new(1.2, 0, 0, 3), BackgroundTransparency = 1 })
		tween(top, SLICE_SLIDE, { Position = UDim2.new(0, -SLICE_SHIFT, 0, -SLICE_DROP), Rotation = -SLICE_TILT })
		tween(bottom, SLICE_SLIDE, { Position = UDim2.new(0, SLICE_SHIFT, 0.5, SLICE_DROP), Rotation = SLICE_TILT })
		tween(top, SLICE_FADE, { GroupTransparency = 1 })
		tween(bottom, SLICE_FADE, { GroupTransparency = 1 }).Completed:Once(function()
			holder:Destroy()
		end)
	end)
end

-- gui = the HUD's screen, mult = the run multiplier caption (UI/Hud).
function TrickBucketHud.create(gui, mult)
	ui.gui, ui.mult = gui, mult
	ui.label = caption(gui, "", P.KitLight)
	ui.label.Name = "TrickBucket"
	ui.label.AnchorPoint = Vector2.new(0.5, 0)
	ui.label.Size, ui.label.Position = SIZE, POSITION
	ui.label.Visible = false
	State.Trick:Connect(onTrick)
	State.MultBanked:Connect(onBanked)
	State.MultLost:Connect(onLost)
	State.PhaseChanged:Connect(refresh)
	State.RunReset:Connect(refresh)
end

return TrickBucketHud
