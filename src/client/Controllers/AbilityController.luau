-- The three ability slots (Config/Abilities, Logic/Abilities): which ability sits in each, one set
-- on the bike and one for the ragdoll, and using them. Slot keys are the Ability1..3 actions and the
-- swap keys AbilitySwap1..3 (Config/Controls); on phones the HUD bar presses them (UI/AbilityBar).
-- Using a slot: the wheelie (Controllers/Wheelie), or a move, grab or ragdoll pose
-- (Controllers/TrickController), held for as long as the key is.
-- A slot change shows straight away and is saved by the server (EquipAbility), which checks it; once
-- every change has been answered, the profile it sent back is the truth again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Abilities = require(Shared.Logic.Abilities)
local Controls = require(Shared.Config.Controls)
local Net = require(Shared.Net)
local State = require(script.Parent.Parent.State)
local Input = require(script.Parent.Input)
local TrickController = require(script.Parent.TrickController)
local Wheelie = require(script.Parent.Wheelie)

local AbilityController = {
	actions = {}, -- slot -> { use = action name, swap = action name } (Config/Controls)
}

local slotOf, swapOf = {}, {} -- action name -> slot
for _, action in Controls.actions do
	if action.ability then
		slotOf[action.name] = action.ability
		AbilityController.actions[action.ability] = AbilityController.actions[action.ability] or {}
		AbilityController.actions[action.ability].use = action.name
	elseif action.swap then
		swapOf[action.name] = action.swap
		AbilityController.actions[action.swap] = AbilityController.actions[action.swap] or {}
		AbilityController.actions[action.swap].swap = action.name
	end
end

local pending = {} -- set -> slots changed here that the server hasn't answered yet
local waiting = {} -- set -> how many changes are still waiting for an answer
local refused = {} -- set -> true when the server turned one of those changes down

-- The set the slots use right now: the ragdoll set while flying limp, else the bike set.
function AbilityController.set(): string
	return if State.phase == "Ragdoll" then "ragdoll" else "bike"
end

-- The ability id in each slot of a set ("" = empty).
function AbilityController.slots(set: string)
	return pending[set] or Abilities.slots(State.profile, set)
end

-- Put an owned ability in a slot ("" empties it). Returns false when it can't go there or nothing
-- would change.
function AbilityController.equip(set: string, slot: number, id: string): boolean
	if not State.profile then
		return false
	end
	local before = AbilityController.slots(set)
	local slots = Abilities.place(State.profile, set, before, slot, id)
	if not slots or before[slot] == id then
		return false
	end
	pending[set] = slots
	waiting[set] = (waiting[set] or 0) + 1
	State.AbilitiesChanged:Fire(set, slot, id)
	task.spawn(function()
		local ok, saved = pcall(function()
			return Net.func("EquipAbility"):InvokeServer(set, slot, id)
		end)
		if not ok then
			warn("[AbilityController] EquipAbility failed:", saved)
		end
		if not (ok and saved == true) then
			refused[set] = true
		end
		waiting[set] -= 1
		if waiting[set] <= 0 then
			-- all saved: keep them in our copy of the profile until the server's own copy arrives
			-- (so the slots don't flick back); any refused: back to what the server has
			local profile = State.profile
			if not refused[set] and profile and type(profile.abilities) == "table" then
				profile.abilities[set] = pending[set]
			end
			waiting[set], pending[set], refused[set] = nil, nil, nil
			State.AbilitiesChanged:Fire(set)
		end
	end)
	return true
end

-- Swap key: the next owned ability into this slot of the set in use (then empty, then round again).
function AbilityController.cycle(slot: number)
	if not State.profile then
		return
	end
	local set = AbilityController.set()
	local slots = AbilityController.slots(set)
	if not AbilityController.equip(set, slot, Abilities.cycle(State.profile, set, slots, slot)) then
		State.Notify:Fire("NOTE_ABL_NONE") -- nothing else to put there yet
	end
end

local function onBegan(name)
	local slot = slotOf[name]
	if slot then
		local set = AbilityController.set()
		local def = Abilities.def(AbilityController.slots(set)[slot])
		if not def then
			return
		elseif def.balance then
			Wheelie.begin(def, name)
		else
			TrickController.begin(def, set == "ragdoll", name)
		end
	elseif swapOf[name] then
		AbilityController.cycle(swapOf[name])
	end
end

local function onEnded(name)
	if slotOf[name] then
		TrickController.release(name)
		Wheelie.release(name)
	end
end

function AbilityController.start()
	Wheelie.start()
	Input.Began:Connect(onBegan)
	Input.Ended:Connect(onEnded)
end

return AbilityController
