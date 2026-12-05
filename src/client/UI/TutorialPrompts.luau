-- The tutorial's prompts (Controllers/Tutorial steps, Config/Tutorial). While on the tutorial hill
-- the HUD is hidden (Config/Tutorial hideGuis) apart from the "Press W to ride" start prompt, and
-- each step shows a ribbon: spin, land, bail, back to the top; then the Upgrades window opens on
-- the repairs ("Pick an upgrade!") and on the maps ("Go to the next map!" with a GO button).
-- A small Skip button finishes it early.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.Tutorial)
local UiKit = require(script.Parent.UiKit)
local State = require(script.Parent.Parent.State)
local Input = require(script.Parent.Parent.Controllers.Input)
local Tutorial = require(script.Parent.Parent.Controllers.Tutorial)

local TutorialPrompts = {}

local ORDER = 40 -- above the windows, the payout sheet and the start prompt
local REOPEN_DELAY = 0.4 -- the Upgrades window comes back this long after it's closed on a menu step
local MENU_STEPS = { upgrade = true, maps = true }

local player = Players.LocalPlayer
local ui = {}
local hidden = {} -- ScreenGui -> true while the tutorial hides it

-- Text key for a step's ribbon (nil = no ribbon).
local function promptKey(step)
	local device = Input.device()
	local suffix = if device == "touch" then "_TOUCH" elseif device == "console" then "_PAD" else ""
	if step == "spin" then
		return "TUT_SPIN" .. suffix
	elseif step == "bail" then
		return "TUT_BAIL" .. suffix
	end
	return ({ land = "TUT_LAND", missed = "TUT_MISSED", crashed = "TUT_CRASHED", upgrade = "TUT_UPGRADE", maps = "TUT_MAPS" })[step]
end

-- Hide the HUD screens (and the start prompt on the menu steps); nil step = show them all again.
local function setScreens(step)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return
	end
	local hide = {}
	if step ~= nil then
		for _, name in Config.hideGuis do
			hide[name] = true
		end
		hide.StartPrompt = MENU_STEPS[step] == true
	end
	for _, screen in gui:GetChildren() do
		if screen:IsA("ScreenGui") then
			if hide[screen.Name] then
				hidden[screen] = true
				screen.Enabled = false
			elseif hidden[screen] then
				hidden[screen] = nil
				screen.Enabled = true
			end
		end
	end
end

local function openWindow(windows, step)
	local tab = if step == "maps" then Config.mapsTab else Config.upgradeTab
	windows.upgrades:openTab(tab)
end

local function onStep(windows, step)
	setScreens(step)
	local key = promptKey(step)
	ui.ribbon.Visible = key ~= nil
	if key then
		UiKit.setText(ui.ribbonText, key)
		-- in the run the ribbon sits over the rider; with a menu up it sits above it
		ui.ribbon.Position = if MENU_STEPS[step] then UDim2.new(0.5, 0, 0, 4) else UDim2.fromScale(0.5, 0.3)
		ui.ribbon.AnchorPoint = if MENU_STEPS[step] then Vector2.new(0.5, 0) else Vector2.new(0.5, 0.5)
		UiKit.pop(ui.ribbon)
	end
	ui.go.Visible = step == "maps"
	if step == "maps" then
		UiKit.pop(ui.go)
	end
	ui.skip.Visible = step ~= nil and step ~= "ragdoll"
	if MENU_STEPS[step] then
		openWindow(windows, step)
	elseif step == nil then
		windows.upgrades:close()
	end
end

local busy = false
local function finish(button)
	if busy then
		return
	end
	busy = true
	button:SetAttribute("Disabled", true)
	Tutorial.finish()
	busy = false
	button:SetAttribute("Disabled", false)
end

function TutorialPrompts.create(windows)
	local gui = UiKit.screen("Tutorial", ORDER)
	ui.ribbon, ui.ribbonText = UiKit.ribbon({ key = "TUT_SPIN", Size = UDim2.fromOffset(760, 120), Position = UDim2.fromScale(0.5, 0.3), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Parent = gui })
	ui.go = UiKit.menuButton({ key = "TUT_GO", kind = "green", icon = "play", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Visible = false, Parent = gui, onClick = function()
		finish(ui.go)
	end })
	ui.skip = UiKit.button({ key = "TUT_SKIP", style = "Small", Size = UDim2.fromOffset(200, 48), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Visible = false, Parent = gui, onClick = function()
		finish(ui.skip)
	end })

	State.TutorialStep:Connect(function(step)
		onStep(windows, step)
	end)
	-- closing the Upgrades window on a menu step brings it straight back (the steps need it)
	windows.upgrades.root:GetPropertyChangedSignal("Visible"):Connect(function()
		if not windows.upgrades.root.Visible and MENU_STEPS[Tutorial.step()] then
			task.delay(REOPEN_DELAY, function()
				local step = Tutorial.step()
				if MENU_STEPS[step] and not windows.upgrades.root.Visible then
					openWindow(windows, step)
				end
			end)
		end
	end)
	-- screens made after the tutorial started stay hidden too
	player:WaitForChild("PlayerGui").ChildAdded:Connect(function(child)
		if child:IsA("ScreenGui") and Tutorial.step() ~= nil then
			task.defer(setScreens, Tutorial.step())
		end
	end)
	if Tutorial.step() ~= nil then
		onStep(windows, Tutorial.step())
	end
end

return TutorialPrompts
