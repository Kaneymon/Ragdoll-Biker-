-- Ramp lane upgrade cards (Config/Lanes, Logic/Lanes) on the Upgrades window's Ramp tab, after the
-- start-height card: Steepness and Wideness (levelled), then the Flat and High launchers (bought
-- once; with both, they sit side by side at the bottom of the lane and you steer onto one).
-- Bought with Shop.buy("lane", id) / Shop.buy("launcher", id); ShopService checks and charges.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Progression = require(Shared.Logic.Progression)
local Lanes = require(Shared.Logic.Lanes)
local State = require(script.Parent.Parent.State)
local Card = require(script.Parent.Card)
local Shop = require(script.Parent.Shop)

local RampLaneCards = {}

-- Adds the cards to `parent`, LayoutOrder from `firstOrder` on.
function RampLaneCards.render(parent, firstOrder: number)
	local upgrades = State.profile.lane -- nil until the profile has it (Lanes treats that as level 0)
	local order = firstOrder
	for _, def in Lanes.upgrades() do
		local level = Lanes.level(upgrades, def.id)
		Card.new(parent, {
			title = { def.nameKey },
			desc = { def.descKey },
			lines = { { "UPG_LEVEL", { level, def.maxLevel } } },
			buttons = { Shop.priceButton(Progression.upgradeCost(def, level), function()
				Shop.buy("lane", def.id)
			end) },
			order = order,
		})
		order += 1
	end
	local ownedCount = 0
	for _, def in Lanes.launchers() do
		if Lanes.owns(upgrades, def.id) then
			ownedCount += 1
		end
	end
	for _, def in Lanes.launchers() do
		local owned = Lanes.owns(upgrades, def.id)
		local lines = {}
		if owned and ownedCount > 1 then
			table.insert(lines, { "LANE_PICK" })
		end
		local button = if owned
			then { "BTN_OWNED", color = P.Grape, disabled = true }
			else Shop.priceButton(def.price, function()
				Shop.buy("launcher", def.id)
			end)
		Card.new(parent, { title = { def.nameKey }, desc = { def.descKey }, lines = lines, buttons = { button }, order = order })
		order += 1
	end
end

return RampLaneCards
