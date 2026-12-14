-- Every remote the game uses. Net.luau creates/looks these up by name.
return {
	Events = {
		"ProfileChanged", -- server -> client: full profile snapshot
		"Bail", -- client -> server: rider left the bike (secured bike trick ids, Controllers/TrickBucket)
		"Impacts", -- client -> server: batch of ragdoll hurts { part, speed, kind = nil | "contact" | "blast" }
		"RunFinished", -- client -> server: ragdoll came to rest (secured ragdoll pose trick ids, secured bike trick ids)
		"LuckyHit", -- server -> client: a lucky hit (modifier id, name text key, extra money)
		"BombUsed", -- client -> server: an exploder bomb went off (hide one from the belt)
		"PayoutReady", -- server -> client: insurance sheet
		"Notify", -- server -> client: short message key
		"Status", -- server -> client: special impact ("concussion") or ("limb", limbId), Config/ImpactFx
		-- workstream 8: AFK zone, server buffs
		"AfkEarned", -- server -> client: AFK cash since the last popup (amount, cash per second now)
		"ServerBuffGifted", -- server -> all clients: someone bought a server buff (userId, displayName, storeItemId)
		-- Workstream 7 (daily event, Services/EventService)
		"EventResults", -- server -> client: final standings and this player's prize (results table)
		-- Tutorial (Services/TutorialService)
		"TutorialRestart", -- client -> server: missed the spin or crashed, back to the top of the hill
	},
	Functions = {
		"GetProfile",
		"Purchase",
		"Equip",
		"SelectMap",
		"SetSetting",
		"CashOut",
		"PromptRobux",
		"TogglePass", -- switch an owned gamepass on/off
		"Travel", -- go to the Lobby or your Ramp (Logic/Location)
		"EquipAbility", -- (set, slot, abilityId or "") put an owned ability in a slot (workstream 3)
		-- Workstream 7 (daily event, Services/EventService)
		"EventJoin", -- answer the call to join: () -> ok, noteKey
		"EventDebugStart", -- test mode only: start an event now: () -> ok, noteKey
		-- Tutorial (Services/TutorialService)
		"ClaimDailyReward", -- (rewardId) -> ok, noteKey: claim a playtime reward (Services/DailyRewardService)
		"TutorialFinish", -- GO on the last step (or Skip): () -> ok; marks it done and rides to the first map
	},
}
