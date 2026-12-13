-- Input actions. Pedal/brake/steer and flip direction come from the move stick
-- (WASD, gamepad thumbstick, touch thumbstick) so they work on every device.
-- touch = show an on-screen button on phones. rule = the Logic/Location rule that turns the action
-- on. Space / A only ever jumps (Hop); left click / R1 bails on the ramps, and with an exploder Bail
-- is also the bomb button: the bail is a blast and each press after it fires the next bomb
-- (Controllers/BailButton). A click on a button on screen is the button's, never a bail.
-- airOnly = the key is only taken in the air, so on the ground it still reaches shop prompts (E).
-- keys[1] = the PC key (or mouse button) and keys[2] = the gamepad button shown in Settings >
-- Controls and in the key hints (UI/KeyHint).
return {
	actions = {
		{ name = "Hop", keys = { Enum.KeyCode.Space, Enum.KeyCode.ButtonA }, touch = true, nameKey = "ACT_HOP", rule = "hop" },
		{ name = "Bail", keys = { Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR1 }, touch = true, nameKey = "ACT_BAIL", rule = "bail" },
		{ name = "Boost", keys = { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonR2 }, touch = true, nameKey = "ACT_BOOST", rule = "gear" },
		-- Abilities (workstream 3): the three ability slots (Config/Abilities, Controllers/AbilityController).
		-- ability = the slot the key uses; swap = the slot the key cycles through your abilities.
		-- No touch buttons: on phones the HUD ability bar's slots and arrow tabs are the buttons
		-- (UI/AbilityBar). E is left free for the lobby shop prompts.
		{ name = "Ability1", ability = 1, keys = { Enum.KeyCode.Q, Enum.KeyCode.ButtonX }, nameKey = "ACT_ABILITY_1", rule = "tricks" },
		{ name = "Ability2", ability = 2, keys = { Enum.KeyCode.R, Enum.KeyCode.ButtonB }, nameKey = "ACT_ABILITY_2", rule = "tricks" },
		{ name = "Ability3", ability = 3, keys = { Enum.KeyCode.F, Enum.KeyCode.ButtonL1 }, nameKey = "ACT_ABILITY_3", rule = "tricks" },
		{ name = "AbilitySwap1", swap = 1, keys = { Enum.KeyCode.One, Enum.KeyCode.DPadLeft }, nameKey = "ACT_SWAP_1", rule = "tricks" },
		{ name = "AbilitySwap2", swap = 2, keys = { Enum.KeyCode.Two, Enum.KeyCode.DPadUp }, nameKey = "ACT_SWAP_2", rule = "tricks" },
		{ name = "AbilitySwap3", swap = 3, keys = { Enum.KeyCode.Three, Enum.KeyCode.DPadRight }, nameKey = "ACT_SWAP_3", rule = "tricks" },
		-- impact feel: the slow-mo pass (Controllers/SlowMo); on phones the HUD button (UI/SlowMoButton) does it
		{ name = "SlowMo", keys = { Enum.KeyCode.T, Enum.KeyCode.DPadDown }, touch = false, nameKey = "ACT_SLOWMO", airOnly = true },
	},
	-- Shown in Settings > Controls. pc/console/touch are display labels.
	stick = {
		{ nameKey = "ACT_PEDAL", pc = "W", console = "L-Stick Up", touch = "Stick Up" },
		{ nameKey = "ACT_BRAKE", pc = "S", console = "L-Stick Down", touch = "Stick Down" },
		{ nameKey = "ACT_STEER", pc = "A / D", console = "L-Stick", touch = "Stick" },
		{ nameKey = "ACT_FLIP", pc = "W / S", console = "L-Stick", touch = "Stick" },
		{ nameKey = "ACT_360", pc = "A / D", console = "L-Stick", touch = "Stick" },
	},
}
