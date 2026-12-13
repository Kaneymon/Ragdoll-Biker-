-- GARAGE: bike paint jobs and trails (Config/Cosmetics), opened from the Lobby's Cosmetics stall.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Progression = require(Shared.Logic.Progression)
local State = require(script.Parent.Parent.State)
local Window = require(script.Parent.Window)
local Card = require(script.Parent.Card)
local Shop = require(script.Parent.Shop)

local GarageWindow = {}

local TABS = {
	{ id = "paints", key = "TAB_BIKES" },
	{ id = "trails", key = "TAB_TRAILS" },
}

-- A square crop of a textured trail's art on a dark tile, for its garage card.
local function trailThumb(def)
	if not def.texture then
		return nil
	end
	local tile = Instance.new("Frame")
	tile.BackgroundColor3 = Color3.fromRGB(26, 28, 36)
	tile.ClipsDescendants = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.18, 0)
	corner.Parent = tile
	local art = Instance.new("ImageLabel")
	art.BackgroundTransparency = 1
	art.Size = UDim2.fromScale(1, 1)
	art.Image = def.texture
	art.ImageRectOffset = Vector2.new(0, 384)
	art.ImageRectSize = Vector2.new(256, 256)
	art.Parent = tile
	return tile
end

-- One card per paint / trail: buy it, or wear it once owned.
local function render(window, kind)
	local slot = State.profile[kind]
	for i, def in Progression.cosmetics(kind) do
		local button
		if slot.owned[def.id] then
			local wearing = slot.equipped == def.id
			button = { if wearing then "BTN_EQUIPPED" else "BTN_EQUIP", color = if wearing then P.Grape else P.Sky, onClick = function()
				Shop.equip(kind, def.id)
			end }
		elseif def.event then -- Workstream 7: daily event prizes are won, never sold (Config/Event)
			button = { "BTN_EVENT_PRIZE", color = P.Disabled, disabled = true }
		elseif def.reward then -- playtime rewards are earned by playing, never sold (Config/DailyRewards)
			button = { "BTN_REWARD_PRIZE", color = P.Disabled, disabled = true }
		else
			button = Shop.priceButton(def.price, function()
				Shop.buy(kind, def.id)
			end, "BTN_BUY")
		end
		local desc = if def.event then "GARAGE_EVENT_DESC" elseif def.reward then "GARAGE_REWARD_DESC" elseif kind == "paints" then "GARAGE_PAINT_DESC" else "GARAGE_TRAIL_DESC"
		Card.new(window.body, { title = { def.nameKey }, lines = { { desc } }, buttons = { button }, color = if kind == "paints" then def.frame else nil, thumb = if kind == "trails" then trailThumb(def) else nil, order = i })
	end
end

function GarageWindow.create()
	local window = Window.new({
		titleKey = "WIN_GARAGE",
		tabs = TABS,
		render = render,
	})
	State.ProfileChanged:Connect(function()
		window:refresh()
	end)
	return window
end

return GarageWindow
