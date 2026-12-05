-- After each cash out: a random Store item at its normal Robux price (Robux prices are fixed per
-- product on the Creator Dashboard, so there are no random discounts).
-- The item is the big headline; below it: buy (Robux price), UPGRADES or PLAY.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared.Config.Palette)
local Store = require(Shared.Config.Store)
local Location = require(Shared.Logic.Location)
local Localize = require(Shared.Services.Localize)
local Sfx = require(Shared.Services.Sfx)
local State = require(script.Parent.Parent.State)
local UiKit = require(script.Parent.UiKit)
local StoreWindow = require(script.Parent.StoreWindow)
local Window = require(script.Parent.Window)

local OfferPopup = {}

local root, dealLabel, buyButton
local current = nil
local allItems = {}
for _, tab in Store.tabs do
	for _, item in tab.items do
		table.insert(allItems, item)
	end
end

local function show()
	local choices = {}
	for _, item in allItems do
		if not StoreWindow.owns(item) then
			table.insert(choices, item)
		end
	end
	if #choices == 0 then
		return
	end
	current = choices[math.random(1, #choices)]
	UiKit.setText(dealLabel, "OFFER_ITEM", Localize.get(current.nameKey))
	if StoreWindow.isTesting() then
		UiKit.setText(buyButton, "BTN_FREE")
	else
		UiKit.setText(buyButton, "BTN_ROBUX", current.robux)
	end
	root.Visible = true
	UiKit.pop(root)
	Sfx.play("Offer")
end

local function hide()
	root.Visible = false
end

-- windows = the menu windows from Main (the UPGRADES button opens windows.upgrades).
function OfferPopup.create(windows)
	local gui = UiKit.screen("Offer", 15)
	root = UiKit.panel({ Size = UDim2.fromOffset(580, 400), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Parent = gui })
	local header = UiKit.plate({ Size = UDim2.new(1, -90, 0, 150), Position = UDim2.new(0.5, 0, 0, 36), AnchorPoint = Vector2.new(0.5, 0), Parent = root })
	dealLabel = UiKit.caption({ text = "", style = "Huge", Size = UDim2.new(1, -70, 1, -28), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = header })
	UiKit.fit(dealLabel, 64)

	buyButton = UiKit.button({ key = "BTN_ROBUX", args = { 0 }, color = P.Money, style = "Title", Size = UDim2.new(0.74, 0, 0, 80), Position = UDim2.new(0.5, 0, 0, 246), AnchorPoint = Vector2.new(0.5, 0.5), Parent = root, onClick = function()
		if StoreWindow.prompt(current.id) then
			hide()
		end
	end })
	UiKit.button({ key = "BTN_UPGRADES", color = P.Orange, style = "Heading", Size = UDim2.new(0.4, 0, 0, 62), Position = UDim2.new(0.29, 0, 0, 332), AnchorPoint = Vector2.new(0.5, 0.5), Parent = root, onClick = function()
		hide()
		windows.upgrades:open()
	end })
	UiKit.button({ key = "BTN_PLAY", color = P.Sky, style = "Heading", Size = UDim2.new(0.4, 0, 0, 62), Position = UDim2.new(0.71, 0, 0, 332), AnchorPoint = Vector2.new(0.5, 0.5), Parent = root, onClick = hide })

	State.CashedOut:Connect(function()
		if State.location() == Location.EVENT then
			return -- Workstream 7: no offers between daily event runs
		end
		local connection
		connection = State.PhaseChanged:Connect(function(phase)
			if phase == "Ready" then
				connection.Disconnect()
				show()
			end
		end)
	end)
	State.PhaseChanged:Connect(function(phase)
		if phase == "Riding" then
			hide()
		end
	end)
	Window.Opened:Connect(hide) -- any menu (Upgrades, Store, Settings) replaces the popup
	Window.AllClosed:Connect(hide)
end

return OfferPopup
