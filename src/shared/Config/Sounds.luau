-- SFX hooks. Put "rbxassetid://123" strings in ids; several ids = random pick each play.
-- Empty ids play nothing, so every hook is safe to call before audio exists.
-- Sources (assets/sound effects): UI = JDSherbert Ultimate UI SFX, gore = free gore foley pack,
-- grunts = Damage Grunt (Male), everything else = Fantasy Arena SFX.
-- group = a limit on how many of these play at once (Groups below). Injury sounds share one
-- group and a wide random pitch so a pile-up of hits doesn't turn into a wall of the same noise.
local INJURY_PITCH = { 0.6, 1.4 }

local function ids(...)
	local list = {}
	for _, id in { ... } do
		table.insert(list, "rbxassetid://" .. id)
	end
	return list
end

return {
	-- Most sounds of a group playing at the same time; extra ones are skipped.
	Groups = {
		Injury = 4,
	},

	Click = { ids = ids("105755889781423"), volume = 0.5 }, -- UI Select 1
	Purchase = { ids = ids("134494267213862"), volume = 0.6 }, -- Arena_Power_Up
	Error = { ids = ids("91648768815102"), volume = 0.5 }, -- UI Error 1
	WindowOpen = { ids = ids("72774655718013"), volume = 0.5 }, -- UI Popup Open
	WindowClose = { ids = ids("130418978017978"), volume = 0.5 }, -- UI Popup Close
	Pedal = { ids = {}, volume = 0.4, loop = true },
	-- Rushing air: volume and pitch follow your real speed (Config/ImpactFx Wind), silent when still.
	Wind = { ids = ids("78670048950508"), volume = 0, loop = true }, -- Magic_Wind_Loop
	Launch = { ids = ids("120617048502957"), volume = 0.5 }, -- Magic_Whoosh
	Land = { ids = ids("130723557063484"), volume = 0.6 }, -- Arena_Skid
	Crash = { ids = ids("117467964555413"), volume = 0.8 }, -- Battle_Impact_Heavy
	Trick = { ids = ids("115404170242618"), volume = 0.6 }, -- Arena_Whoosh
	Bail = { ids = ids("98663860953691"), volume = 0.7 }, -- Arena_Slow_Motion
	BoneCrack = { ids = ids("76572604561188", "137912114915187", "104146365066215", "109357400048916", "85385024338853"), volume = 0.8, pitch = INJURY_PITCH, group = "Injury" }, -- gore 003/008/010/040/045
	Squelch = { ids = ids("120852587553857", "80226458676648", "121242055853531", "131954625148173", "97981223403407", "72002775120098", "115669898306897", "111100717556961", "95380134059434"), volume = 0.7, pitch = INJURY_PITCH, group = "Injury" }, -- gore 014/022/032/035; gore foley: soft tissue tear, strong soft tissue tear, small splatter, small splatter (2), wet swuish
	Thud = { ids = ids("111068195938664", "98059287598452", "115801950710682", "93876278909924"), volume = 0.7, pitch = INJURY_PITCH, group = "Injury" }, -- Battle_Thud, Magic_Thud; gore foley: graze, graze 2
	Groan = { ids = ids("87768980894038", "77664630002399", "93342632400929", "104631339647053", "79075811073146", "121480205792446"), volume = 0.7, pitch = INJURY_PITCH, group = "Injury" }, -- grunts 01/03/05/08/10/14
	Boost = { ids = ids("133159386079842"), volume = 0.6, loop = true }, -- Magic_Beam_Loop
	Explosion = { ids = ids("126659239623111"), volume = 0.9 }, -- Magic_Impact_Fire
	Payout = { ids = {}, volume = 0.7 }, -- silent: Arena_Confetti_Pop (127193298097640) on the injury report sounded bad
	CashOut = { ids = ids("99459759624120"), volume = 0.8 }, -- Arena_Victory
	Offer = { ids = ids("72774655718013"), volume = 0.6 }, -- UI Popup Open
	Lucky = { ids = ids("108250426852713"), volume = 0.8 }, -- Magic_Shatter
	LuckyBig = { ids = ids("87535083560358"), volume = 0.9 }, -- Arena_Roar

	-- Impact feel (Config/ImpactFx)
	SlowMoIn = { ids = ids("98663860953691"), volume = 0.8, pitch = { 0.8, 0.8 } }, -- Arena_Slow_Motion
	SlowMoOut = { ids = ids("120617048502957"), volume = 0.6 }, -- Magic_Whoosh
	Ringing = { ids = ids("101422431566945"), volume = 0.55, loop = true }, -- concussion_ring (assets/sound effects/generated/concussion_ring.wav)
	Concussed = { ids = ids("117467964555413"), volume = 1, pitch = INJURY_PITCH, group = "Injury" }, -- Battle_Impact_Heavy, low
	LimbPop = { ids = ids("122449234141719", "85215879845242", "75235528514424"), volume = 0.9, pitch = INJURY_PITCH, group = "Injury" }, -- gore foley: long wet tearing, slow flesh rip, Wett peeling tear

	-- Break sounds per body area (Config/BreakSounds picks one for each bone-breaking hit).
	-- Sounds from assets/sound effects/gore foley. Empty hooks fall back to BoneCrack.
	BreakSkull = { ids = ids("134745234436025", "127796441402213"), volume = 0.9, pitch = INJURY_PITCH, group = "Injury" }, -- gore foley: loud crunch, bone crunch
	BreakJaw = { ids = ids("121255208803589", "110700180299470"), volume = 0.9, pitch = INJURY_PITCH, group = "Injury" }, -- gore foley: small bone crunch, quick snap pop
	BreakNeck = { ids = ids("99750236101001", "85593214158435"), volume = 0.9, pitch = INJURY_PITCH, group = "Injury" }, -- gore foley: slow snap, snap
	BreakRibs = { ids = ids("99607603147272", "81976892030227", "101264192434722"), volume = 0.9, pitch = INJURY_PITCH, group = "Injury" }, -- gore foley: small bones breaking, small crunching, muffled snapping
	BreakSpine = { ids = ids("77831717696308", "101264192434722"), volume = 0.9, pitch = INJURY_PITCH, group = "Injury" }, -- gore foley: long ripping breaks, muffled snapping
	BreakCollar = { ids = ids("121234607808521", "135574399408305"), volume = 0.9, pitch = INJURY_PITCH, group = "Injury" }, -- gore foley: small break, small quick snap
	BreakPelvis = { ids = ids("127796441402213", "110930485357309"), volume = 0.9, pitch = INJURY_PITCH, group = "Injury" }, -- gore foley: bone crunch, small wet snap
	BreakArm = { ids = ids("124187571677615", "117919718670468", "85593214158435"), volume = 0.9, pitch = INJURY_PITCH, group = "Injury" }, -- gore foley: spiral fracture, spiral fracture (2), snap
	BreakHand = { ids = ids("76446716010009", "135574399408305"), volume = 0.9, pitch = INJURY_PITCH, group = "Injury" }, -- gore foley: fingers breaking, small quick snap
	BreakLeg = { ids = ids("88121751163703", "116484890791410", "117919718670468"), volume = 0.9, pitch = INJURY_PITCH, group = "Injury" }, -- gore foley: femur break, lower leg break, spiral fracture (2)
	BreakFoot = { ids = ids("99607603147272", "121234607808521"), volume = 0.9, pitch = INJURY_PITCH, group = "Injury" }, -- gore foley: small bones breaking, small break
	Dislocation = { ids = ids("123886118865927", "132187648595360", "120812724979764", "91699204589300"), volume = 0.9, pitch = INJURY_PITCH, group = "Injury" }, -- gore foley: joint pop, shoulder dislocation, multi joint dislocation, joint pop tear
	Shatter = { ids = ids("77831717696308", "134745234436025"), volume = 1, pitch = INJURY_PITCH, group = "Injury" }, -- gore foley: long ripping breaks, loud crunch
}
