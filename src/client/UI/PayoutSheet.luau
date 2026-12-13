-- INSURANCE PAYOUT: a hospital claim form on a clipboard (the clipboard kit, Config/UiAssets.Clip).
-- Left: the skeleton as an x-ray photo taped to the form. Right: a scrolling receipt of everything that
-- hurt, with the bill, bonuses and total pinned underneath so they are always visible, then the buttons.
-- It comes in animated (UI/PayoutAnim), with the POV replay of the hardest hit beside it (UI/ReplayWindow).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Economy = require(Shared.Config.Economy)
local Store = require(Shared.Config.Store)
local Bones = require(Shared.Config.Bones)
local Theme = require(Shared.Config.Theme)
local Clip = require(Shared.Config.UiAssets).Clip
local InjuryModel = require(Shared.Logic.InjuryModel)
local Format = require(Shared.Util.Format)
local Localize = require(Shared.Services.Localize)
local State = require(script.Parent.Parent.State)
local Session = require(script.Parent.Parent.Controllers.Session)
local UiKit = require(script.Parent.UiKit)
local Skeleton = require(script.Parent.Skeleton)
local StoreWindow = require(script.Parent.StoreWindow)
local PayoutAnim = require(script.Parent.PayoutAnim)
local ReplayWindow = require(script.Parent.ReplayWindow)

local PayoutSheet = {}

local ROW_HEIGHT = 26
local TOTALS_HEIGHT = 196 -- bill, tricks, map, bonus, money bonus, total
local BUTTONS_HEIGHT = 150 -- under the receipt
local TOP = 158 -- clip, tape title and form heading
local BOTTOM = 26
local RECEIPT_SIZE = 18

local root, list, totals, setBones, bonesLabel, cashButton, doubleButton
local bones -- the x-ray's bone images in drop order (UI/Skeleton)
local typed, slam = {}, nil -- this sheet's receipt labels in typing order, and the total's holder (UI/PayoutAnim)
local stopAnim = nil

-- One receipt line: "- name" on the left, value on the right. kind = nil (plain), "bill" (red)
-- or "total" (big green YOU GET).
local function line(parent, order, text, value, kind)
	local total = kind == "total"
	local color = if kind == "bill" then P.ClipRed elseif total then P.ClipGreen else P.ClipInk
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, if total then 40 else ROW_HEIGHT)
	row.LayoutOrder = order
	row.Parent = parent
	local holder = row
	if total then -- the total slams down on its own, scaled about its middle (UI/PayoutAnim)
		holder = Instance.new("Frame")
		holder.Name = "Slam"
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.5)
		holder.Size = UDim2.fromScale(1, 1)
		holder.Parent = row
		slam = holder
	end
	local font = if total then "Clip" else "Mono"
	local size = if total then Theme.TextSize.Heading else RECEIPT_SIZE
	local name = UiKit.label({ text = text, font = font, color = color, Size = UDim2.new(0.66, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, Parent = holder })
	local amount = UiKit.label({ text = value, font = font, color = color, Size = UDim2.new(0.34, 0, 1, 0), Position = UDim2.fromScale(0.66, 0), TextXAlignment = Enum.TextXAlignment.Right, Parent = holder })
	UiKit.fit(name, size)
	UiKit.fit(amount, size)
	if not total then
		table.insert(typed, name)
		table.insert(typed, amount)
	end
end

-- Dashed rule across the form.
local function dashes(parent, y)
	local rule = Instance.new("Frame")
	rule.BackgroundTransparency = 1
	rule.ClipsDescendants = true
	rule.Size = UDim2.new(1, 0, 0, 2)
	rule.Position = UDim2.new(0, 0, 1, y)
	rule.Parent = parent
	UiKit.listLayout(rule, Enum.FillDirection.Horizontal, 5, Enum.HorizontalAlignment.Left)
	for i = 1, 70 do
		local dash = Instance.new("Frame")
		dash.BorderSizePixel = 0
		dash.BackgroundColor3 = P.ClipInk
		dash.BackgroundTransparency = 0.3
		dash.Size = UDim2.fromOffset(7, 2)
		dash.LayoutOrder = i
		dash.Parent = rule
	end
end

local function entry(order, nameKey, count, money)
	line(list, order, "- " .. Localize.get(nameKey) .. " " .. Localize.get("PAY_COUNT", count), Format.money(money))
end

local function show(sheet)
	local refresh = root.Visible -- already open: the sheet came again (2x MONEY doubled it)
	if stopAnim then
		stopAnim()
	end
	typed, slam = {}, nil
	UiKit.clear(list)
	UiKit.clear(totals)
	setBones(sheet.bones)
	UiKit.setText(bonesLabel, "PAY_BONES", sheet.bonesBroken or 0, #Bones.list)
	local order = 0
	for _, bonus in sheet.bonuses or {} do -- concussion / limbs popped off (Config/ImpactFx)
		order += 1
		local name = if bonus.id == "concussion" then Localize.get("PAY_BONUS_CONCUSSION") else Localize.get("PAY_BONUS_LIMB", bonus.count)
		line(list, order, "- " .. name, "x" .. Format.mult(bonus.mult))
	end
	if sheet.impactMoney > 0 then
		order += 1
		line(list, order, "- " .. Localize.get("PAY_HITS"), Format.money(sheet.impactMoney))
	end
	for _, hit in sheet.lucky do -- lucky hits, named after what broke
		order += 1
		local name = Localize.get("PAY_LUCKY_LINE", Localize.get(hit.nameKey), InjuryModel.luckyDef(hit.id).mult)
		line(list, order, "- " .. name, Format.money(hit.money))
	end
	for _, item in sheet.statuses do -- bones by how badly they're hurt, worst first
		order += 1
		local status = InjuryModel.status(item.id)
		entry(order, status.nameKey, item.count, InjuryModel.money(status.value * item.count))
	end
	for _, item in sheet.injuries do -- medical injuries
		order += 1
		local injury = InjuryModel.injury(item.id)
		entry(order, injury.nameKey, item.count, InjuryModel.money(injury.value * item.count))
	end
	if order == 0 then
		line(list, 1, "- " .. Localize.get("PAY_NONE"), "")
	end
	if sheet.tutorial then -- the tutorial run pays the fixed starter cash (Config/Tutorial)
		line(totals, 1, Localize.get("PAY_TUTORIAL"), Format.money(sheet.total), "bill")
	else
		line(totals, 1, Localize.get("PAY_BILL"), Format.money(sheet.bill), "bill")
		line(totals, 2, Localize.get("PAY_TRICKS"), "x" .. Format.mult(sheet.multiplier))
		line(totals, 3, Localize.get("PAY_MAP"), "x" .. Format.mult(sheet.mapMult))
		if (sheet.bonusMult or 1) > 1 then
			line(totals, 4, Localize.get("PAY_BONUS"), "x" .. Format.mult(sheet.bonusMult))
		end
		if sheet.moneyMult > 1 then -- 2x Money pass / 2x MONEY button
			line(totals, 5, Localize.get("PAY_MONEY_BONUS"), "x" .. Format.mult(sheet.moneyMult))
		end
	end
	-- Workstream 7: a daily event run (sheet.event) is a score only: no doubling, and the green
	-- button just starts the next run
	line(totals, 6, Localize.get(if sheet.event then "PAY_EVENT_SCORE" else "PAY_TOTAL"), Format.money(sheet.total), "total")
	doubleButton.Visible = not sheet.doubled and not sheet.event and not sheet.tutorial
	UiKit.setText(doubleButton, if StoreWindow.isTesting() then "BTN_DOUBLE_FREE" else "BTN_DOUBLE", Economy.DoubleMoneyRobux)
	UiKit.setText(cashButton, if sheet.event then "BTN_EVENT_NEXT" else "BTN_CASH_OUT")
	cashButton:SetAttribute("Disabled", false)
	root.Visible = true
	if refresh then -- only the new total slams down
		stopAnim = PayoutAnim.play({ total = slam, shake = root, slamAt = 0 })
	else -- bones drop onto the x-ray and the receipt types out (its list scrolling along), with the total slamming down early
		UiKit.pop(root)
		stopAnim = PayoutAnim.play({ bones = bones, typed = typed, total = slam, shake = root, scroll = list })
	end
end

local function cashOut()
	cashButton:SetAttribute("Disabled", true)
	if Session.cashOut() then
		root.Visible = false
	else
		cashButton:SetAttribute("Disabled", false)
	end
end

local function column(parent, size, position)
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Size, frame.Position = size, position
	frame.Parent = parent
	return frame
end

function PayoutSheet.create()
	local gui = UiKit.screen("Payout", 20)
	-- clipboard: board, paper, metal clip, red tape title
	root = UiKit.sliced(Clip.board, 0.55, { Size = UDim2.fromScale(0.72, 0.86), Position = UDim2.fromScale(0.5, 0.54), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Parent = gui })
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(880, 760)
	limit.Parent = root
	local paper = UiKit.image(Clip.paper, { Size = UDim2.new(1, -48, 1, -58), Position = UDim2.new(0.5, 0, 0, 34), AnchorPoint = Vector2.new(0.5, 0), Parent = root })
	UiKit.image(Clip.clip, { Size = UDim2.fromOffset(300, 128), Position = UDim2.new(0.5, 0, 0, -50), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 3, Parent = root })
	local tape = UiKit.sliced(Clip.tape, 66 / Clip.tape.height, { Size = UDim2.new(0.62, 0, 0, 66), Position = UDim2.new(0.5, 0, 0, 44), AnchorPoint = Vector2.new(0.5, 0), Rotation = -1, ZIndex = 2, Parent = paper })
	local title = UiKit.label({ key = "PAY_TITLE", font = "Clip", color = P.White, outline = P.ClipTapeEdge, outlineThickness = 2.5, Size = UDim2.new(1, -60, 0.72, 0), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2, Parent = tape })
	UiKit.fit(title, 40)
	local heading = UiKit.label({ text = string.upper(Localize.get("PAY_FORM")), font = "Clip", color = P.ClipInk, Size = UDim2.new(1, -40, 0, 30), Position = UDim2.new(0.5, 0, 0, 114), AnchorPoint = Vector2.new(0.5, 0), Parent = paper })
	UiKit.fit(heading, 28)

	local body = column(paper, UDim2.new(1, -48, 1, -(TOP + BOTTOM)), UDim2.fromOffset(24, TOP))
	-- left: the skeleton as an x-ray photo, taped to the form a little crooked, with a soft shadow.
	-- It gets the full height; the breaks count is printed on the film under the feet.
	local figureColumn = column(body, UDim2.fromScale(0.46, 1), UDim2.new())
	local photo = { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = -1.5 }
	local film
	film, setBones, bones = Skeleton.new(figureColumn, photo)
	local shadow = UiKit.shape({ Size = photo.Size, Position = photo.Position + UDim2.fromOffset(3, 5), AnchorPoint = photo.AnchorPoint, Rotation = photo.Rotation, BackgroundColor3 = P.ClipInk, BackgroundTransparency = 0.8, corner = UDim.new(0.05, 0), stroke = false, ZIndex = 0, Parent = figureColumn })
	film:FindFirstChildOfClass("UIAspectRatioConstraint"):Clone().Parent = shadow
	local tapeStrip = UiKit.image(Clip.maskingTape.image, { Size = UDim2.fromScale(0.46, 1), Position = UDim2.fromScale(0.5, 0), AnchorPoint = Vector2.new(0.5, 0.45), Rotation = 4, ZIndex = 20, Parent = film })
	local tapeShape = Instance.new("UIAspectRatioConstraint")
	tapeShape.AspectRatio = Clip.maskingTape.aspect
	tapeShape.Parent = tapeStrip
	bonesLabel = UiKit.label({ key = "PAY_BONES", args = { 0, #Bones.list }, font = "Mono", color = P.White, Size = UDim2.fromScale(0.8, 0.05), Position = UDim2.fromScale(0.5, 0.93), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 20, Parent = film })
	UiKit.fit(bonesLabel, 26)

	-- right: the receipt with the totals pinned under it, then the buttons
	local form = column(body, UDim2.new(0.5, 0, 1, -BUTTONS_HEIGHT), UDim2.fromScale(0.5, 0))
	list = UiKit.scrollList({ Size = UDim2.new(1, 0, 1, -TOTALS_HEIGHT - 8), Parent = form })
	list.ScrollBarImageColor3 = P.ClipInk
	list:FindFirstChildOfClass("UIListLayout").Padding = UDim.new(0, 0)
	dashes(form, -TOTALS_HEIGHT)
	totals = column(form, UDim2.new(1, 0, 0, TOTALS_HEIGHT - 8), UDim2.new(0, 0, 1, -(TOTALS_HEIGHT - 8)))
	UiKit.listLayout(totals, nil, 0, Enum.HorizontalAlignment.Left)

	local actions = column(body, UDim2.new(0.5, 0, 0, BUTTONS_HEIGHT), UDim2.new(0.5, 0, 1, -BUTTONS_HEIGHT))
	cashButton = UiKit.clipButton({ key = "BTN_CASH_OUT", pill = "green", style = "Title", Size = UDim2.new(0.92, 0, 0, 74), Position = UDim2.new(0.5, 0, 0, 50), AnchorPoint = Vector2.new(0.5, 0.5), Parent = actions, onClick = cashOut })
	doubleButton = UiKit.clipButton({ key = "BTN_DOUBLE", args = { Economy.DoubleMoneyRobux }, pill = "blue", style = "Body", Size = UDim2.new(0.7, 0, 0, 50), Position = UDim2.new(0.5, 0, 0, 118), AnchorPoint = Vector2.new(0.5, 0.5), Parent = actions, onClick = function()
		StoreWindow.prompt(Store.DoublePayoutId)
	end })

	ReplayWindow.create(root) -- the POV replay, left of the clipboard
	root:GetPropertyChangedSignal("Visible"):Connect(function()
		if not root.Visible and stopAnim then -- closed mid-animation: leave it all in place for next time
			stopAnim()
			stopAnim = nil
		end
	end)

	State.Payout:Connect(show)
	State.PhaseChanged:Connect(function(phase)
		if phase ~= "Payout" then
			root.Visible = false
		end
	end)
end

return PayoutSheet
