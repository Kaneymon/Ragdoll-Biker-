-- "{player} has gifted everyone 2x Money!": everyone in the server sees this when someone buys a
-- server buff (Services/ServerBuffService -> State.Gifted). A dark plate slides down from the top
-- with the gifter's headshot; gifts that arrive together queue up so each gets its moment.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Localize = require(Shared.Services.Localize)
local ServerBuffs = require(Shared.Logic.ServerBuffs)
local State = require(script.Parent.Parent.State)
local UiKit = require(script.Parent.UiKit)
local Headshot = require(script.Parent.Headshot)

local GiftPopup = {}

local SHOW_TIME = 4.5 -- seconds each gift stays down
local GAP = 0.3 -- between queued gifts
local MAX_QUEUE = 6 -- more gifts than this at once are skipped (the buffs still apply)
local SIZE = Vector2.new(680, 124)
local FACE = 92
local TEXT_LEFT = 24 + FACE + 18
local SHOWN_Y, HIDDEN_Y = 236, -180 -- top edge, design pixels (below the toasts; above the screen)
local SLIDE_IN = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SLIDE_OUT = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local root, face, title, sub
local queue = {}
local showing = false

local function show(gift)
	local item = ServerBuffs.item(gift.itemId)
	if not item then
		return
	end
	UiKit.setText(title, "GIFT_POPUP", gift.name, Localize.get(item.giftKey))
	UiKit.setText(sub, "GIFT_POPUP_SUB", item.serverBuff // 60)
	Headshot.apply(face, gift.userId)
	root.Position = UDim2.new(0.5, 0, 0, HIDDEN_Y)
	root.Visible = true
	TweenService:Create(root, SLIDE_IN, { Position = UDim2.new(0.5, 0, 0, SHOWN_Y) }):Play()
	task.wait(SHOW_TIME)
	local out = TweenService:Create(root, SLIDE_OUT, { Position = UDim2.new(0.5, 0, 0, HIDDEN_Y) })
	out:Play()
	out.Completed:Wait()
	root.Visible = false
end

local function playQueue()
	showing = true
	while #queue > 0 do
		show(table.remove(queue, 1))
		task.wait(GAP)
	end
	showing = false
end

local function onGifted(userId, name, itemId)
	if type(userId) ~= "number" or type(name) ~= "string" or #queue >= MAX_QUEUE then
		return
	end
	table.insert(queue, { userId = userId, name = name, itemId = itemId })
	if not showing then
		task.spawn(playQueue)
	end
end

function GiftPopup.create()
	local gui = UiKit.screen("GiftPopup", 14)
	root = UiKit.plate({ Size = UDim2.fromOffset(SIZE.X, SIZE.Y), Position = UDim2.new(0.5, 0, 0, HIDDEN_Y), AnchorPoint = Vector2.new(0.5, 0), Visible = false, Parent = gui })
	face = UiKit.image("", { Size = UDim2.fromOffset(FACE, FACE), Position = UDim2.new(0, 24, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundTransparency = 0, BackgroundColor3 = P.KitTrack, Parent = root })
	UiKit.corner(face, UDim.new(0.5, 0))
	UiKit.stroke(face, P.Sun, 3)
	title = UiKit.caption({ text = "", style = "Title", color = P.Sun, Position = UDim2.fromOffset(TEXT_LEFT, 12), Size = UDim2.new(1, -TEXT_LEFT - 30, 0, 62), TextXAlignment = Enum.TextXAlignment.Left, Parent = root })
	UiKit.fit(title, 40)
	sub = UiKit.label({ text = "", style = "Body", font = "Title", color = P.KitLight, outline = true, Position = UDim2.fromOffset(TEXT_LEFT, 76), Size = UDim2.new(1, -TEXT_LEFT - 30, 0, 32), TextXAlignment = Enum.TextXAlignment.Left, Parent = root })
	UiKit.fit(sub, 24)
	State.Gifted:Connect(onGifted)
end

return GiftPopup
