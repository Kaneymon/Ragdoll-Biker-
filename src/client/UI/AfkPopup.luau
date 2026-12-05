-- AFK zone popup (Services/AfkService -> State.AfkEarned): every few seconds a "+$1,234" floats up
-- from the middle of the screen with the current AFK rate under it, so players see the cash and
-- the rate climb the longer they stay.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local State = require(script.Parent.Parent.State)
local UiKit = require(script.Parent.UiKit)

local AfkPopup = {}

local START_Y = 0.36 -- share of the screen height (above the rider)
local RISE = 70 -- pixels it floats up
local LIFE = 2.2 -- seconds on screen
local FADE_AFTER = 1.3 -- seconds before it starts fading

local gui

local function fadeOut(label, info)
	TweenService:Create(label, info, { TextTransparency = 1 }):Play()
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		TweenService:Create(stroke, info, { Transparency = 1 }):Play()
	end
end

local function onEarned(amount, perSecond)
	if type(amount) ~= "number" or amount <= 0 then
		return
	end
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromOffset(420, 110)
	holder.Position = UDim2.fromScale(0.5, START_Y)
	holder.Parent = gui
	local cash = UiKit.caption({ key = "AFK_POPUP", args = { Format.money(amount) }, style = "Huge", color = P.KitMoney, Size = UDim2.new(1, 0, 0, 72), Parent = holder })
	UiKit.fit(cash, 64)
	local rate = UiKit.label({ key = "AFK_RATE", args = { Format.money(if type(perSecond) == "number" then perSecond else 0) }, style = "Heading", font = "Title", color = P.KitLight, outline = true, Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 72), Parent = holder })
	UiKit.fit(rate, 28)
	UiKit.pop(holder)
	TweenService:Create(holder, TweenInfo.new(LIFE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, START_Y, -RISE) }):Play()
	task.delay(FADE_AFTER, function()
		local info = TweenInfo.new(LIFE - FADE_AFTER)
		fadeOut(cash, info)
		fadeOut(rate, info)
	end)
	task.delay(LIFE, function()
		holder:Destroy()
	end)
end

function AfkPopup.create()
	gui = UiKit.screen("AfkPopup", 3)
	State.AfkEarned:Connect(onEarned)
end

return AfkPopup
