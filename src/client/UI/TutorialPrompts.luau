-- The tutorial's prompts (Controllers/Tutorial steps, Config/Tutorial). During the first run on Home
-- Street the HUD is hidden (Config/Tutorial hideGuis) apart from the "Press W to ride" start prompt,
-- and each step shows a ribbon: spin, land, bail, back to the top. After the payout the HUD comes
-- back (popups stay hidden, Config/Tutorial menuHideGuis) and the menu steps show a ribbon at the
-- top and a bouncing arrow (UI/Pointer) on the next button to press; nothing opens by itself:
--   upgrade  UPGRADES on the HUD, then the Bike tab, then a repair they can afford
--   maps     MAPS on the HUD, then Hill and Park's buy button
--   go       MAPS on the HUD, then Hill and Park's RIDE HERE
-- The arrow and the menu ribbons only show while the bike waits at the top (the HUD's menu is hidden
-- mid-run). A small Skip button finishes the tutorial early. Buttons are found by their Pointer
-- names, so if the menus move, only those names need to follow (UI/Hud, UI/Window, UI/Card).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.Tutorial)
local UiKit = require(script.Parent.UiKit)
local Pointer = require(script.Parent.Pointer)
local State = require(script.Parent.Parent.State)
local Input = require(script.Parent.Parent.Controllers.Input)
local Tutorial = require(script.Parent.Parent.Controllers.Tutorial)

local TutorialPrompts = {}

local ORDER = 40 -- above the windows, the payout sheet and the start prompt
local POINT_EVERY = 0.1 -- seconds between working out what the arrow points at
local MENU_STEPS = { upgrade = true, maps = true, go = true }

local player = Players.LocalPlayer
local ui = {}
local hidden = {} -- ScreenGui -> true while the tutorial hides it
local windows = nil

-- Text key for a step's ribbon (nil = no ribbon).
local function promptKey(step)
	local device = Input.device()
	local suffix = if device == "touch" then "_TOUCH" elseif device == "console" then "_PAD" else ""
	if step == "spin" then
		return "TUT_SPIN" .. suffix
	elseif step == "bail" then
		return "TUT_BAIL" .. suffix
	end
	return ({ land = "TUT_LAND", missed = "TUT_MISSED", crashed = "TUT_CRASHED", upgrade = "TUT_UPGRADE", maps = "TUT_MAPS", go = "TUT_RIDE_PARK" })[step]
end

-- Hide the HUD screens during the first run, and the popups on the menu steps; nil step = show them
-- all again.
local function setScreens(step)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return
	end
	local hide = {}
	if step ~= nil then
		for _, name in if MENU_STEPS[step] then Config.menuHideGuis else Config.hideGuis do
			hide[name] = true
		end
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

-- The button the arrow points at on a menu step (a UI/Pointer name), or nil.
local function target(step): string?
	if not MENU_STEPS[step] or State.phase ~= "Ready" then
		return nil
	end
	if step == "upgrade" then
		local upgrades = windows.upgrades
		if not upgrades.root.Visible then
			return "hud.upgrades"
		elseif upgrades.tab ~= Config.upgradeTab then
			return "upgrades.tab." .. Config.upgradeTab
		end
		return "upgrades." .. Config.upgradeTab .. ".buy"
	end
	if not windows.maps.root.Visible then
		return "hud.maps"
	end
	return "maps." .. Config.nextMap .. (if step == "go" then ".ride" else ".buy")
end

-- The ribbon: over the rider in the run, along the top on the menu steps (only at the top of the hill).
local function showRibbon(step)
	local key = promptKey(step)
	local visible = key ~= nil and (not MENU_STEPS[step] or State.phase == "Ready")
	local wasVisible = ui.ribbon.Visible
	ui.ribbon.Visible = visible
	if not visible then
		return
	end
	UiKit.setText(ui.ribbonText, key)
	ui.ribbon.Position = if MENU_STEPS[step] then UDim2.new(0.5, 0, 0, 4) else UDim2.fromScale(0.5, 0.3)
	ui.ribbon.AnchorPoint = if MENU_STEPS[step] then Vector2.new(0.5, 0) else Vector2.new(0.5, 0.5)
	if not wasVisible or ui.ribbonKey ~= key then
		UiKit.pop(ui.ribbon)
	end
	ui.ribbonKey = key
end

local function onStep(step)
	setScreens(step)
	showRibbon(step)
	ui.skip.Visible = step ~= nil and step ~= "ragdoll"
	Pointer.point(target(step))
end

local busy = false
local function skip()
	if busy then
		return
	end
	busy = true
	ui.skip:SetAttribute("Disabled", true)
	Tutorial.finish()
	busy = false
	ui.skip:SetAttribute("Disabled", false)
end

function TutorialPrompts.create(allWindows)
	windows = allWindows
	local gui = UiKit.screen("Tutorial", ORDER)
	ui.ribbon, ui.ribbonText = UiKit.ribbon({ key = "TUT_SPIN", Size = UDim2.fromOffset(760, 120), Position = UDim2.fromScale(0.5, 0.3), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Parent = gui })
	ui.skip = UiKit.button({ key = "TUT_SKIP", style = "Small", Size = UDim2.fromOffset(200, 48), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Visible = false, Parent = gui, onClick = skip })

	State.TutorialStep:Connect(onStep)
	State.PhaseChanged:Connect(function()
		showRibbon(Tutorial.step())
	end)
	-- the arrow follows the windows: which is open, which tab, what's affordable
	task.spawn(function()
		while true do
			local step = Tutorial.step()
			if MENU_STEPS[step] or Pointer.pointing() ~= nil then
				Pointer.point(target(step))
			end
			task.wait(POINT_EVERY)
		end
	end)
	-- screens made after the tutorial started stay hidden too
	player:WaitForChild("PlayerGui").ChildAdded:Connect(function(child)
		if child:IsA("ScreenGui") and Tutorial.step() ~= nil then
			task.defer(setScreens, Tutorial.step())
		end
	end)
	if Tutorial.step() ~= nil then
		onStep(Tutorial.step())
	end
end

return TutorialPrompts
