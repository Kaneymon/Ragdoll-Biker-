-- Hidden gear: boosters and exploders stay blacked out in the shop (black silhouette, "???",
-- redacted description) and can't be bought until the player reaches the item's unlock level
-- (`level` on each item in Config/Boosters and Config/Exploders). Gear already owned always shows.
-- Pure: the server checks purchases with it and UI/UpgradesWindow draws the cards from it.
local Progression = require(script.Parent.Progression)

local GearGate = {}

-- Player level that reveals this booster or exploder (1 = always shown).
function GearGate.level(def)
	return def.level or 1
end

-- True while the item is hidden for this profile. kind = "boosters" or "exploders";
-- skipLocks = test mode (everything unlocked).
function GearGate.hidden(profile, kind, def, skipLocks)
	if skipLocks or profile[kind].owned[def.id] ~= nil then
		return false
	end
	return Progression.level(profile.totalEarned) < GearGate.level(def)
end

return GearGate
