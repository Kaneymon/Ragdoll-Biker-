-- One run per life: Riding -> Ragdoll -> Payout -> cash out (respawn).
-- The server re-scores tricks and impacts itself; the client only reports what happened.
-- Rides that don't pay (riding round the lobby, Logic/Location) end back in the lobby's middle.
-- Score-only rides (the daily event, Logic/Location scoreOnly) build the same sheet with the
-- event's fair stats (Logic/EventRules), pay nothing, and fire Scored for Services/EventService.
-- The tutorial run (Logic/Location tutorial) pays the fixed tutorial cash (Config/Tutorial), once.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Bike = require(Shared.Config.Bike)
local Economy = require(Shared.Config.Economy)
local Tricks = require(Shared.Config.Tricks)
local ImpactFx = require(Shared.Config.ImpactFx)
local Tutorial = require(Shared.Config.Tutorial)
local Maps = require(Shared.Config.Maps)
local InjuryModel = require(Shared.Logic.InjuryModel)
local ImpactRules = require(Shared.Logic.ImpactRules)
local TrickScore = require(Shared.Logic.TrickScore)
local TrickLevels = require(Shared.Logic.TrickLevels)
local Localize = require(Shared.Services.Localize)
local Abilities = require(Shared.Logic.Abilities)
local Progression = require(Shared.Logic.Progression)
local Ragdoll = require(Shared.Logic.Ragdoll)
local SpeedCurve = require(Shared.Logic.SpeedCurve)
local Location = require(Shared.Logic.Location)
local EventRules = require(Shared.Logic.EventRules)
local Net = require(Shared.Net)
local Signal = require(Shared.Util.Signal)
local DataService = require(script.Parent.DataService)
local GearService = require(script.Parent.GearService)
local BikeService = require(script.Parent.BikeService)
local ShopService = require(script.Parent.ShopService)
local LocationService = require(script.Parent.LocationService)

-- Scored(player, sheet, bailedAt): a score-only run's sheet is ready (bailedAt = os.clock() at the bail)
local RunTracker = { Scored = Signal.new() }

local MAX_IMPACTS_PER_BATCH = 40
-- Sanity caps on client speeds. Clients report virtual speeds (Logic/SpeedCurve), so the caps are the
-- same real speeds as before, turned into virtual speeds.
local MAX_RUN_SPEED = SpeedCurve.toVirtual(Bike.MaxSpeed * 2)
local MAX_HIT_SPEED = SpeedCurve.toVirtual(Bike.MaxSpeed * 4)
local SERVER_REST_TIMEOUT = Bike.Rest.MaxTime + 10
local BACK_TO_LOBBY_DELAY = 1.5 -- after an unpaid ride stops
local NOTE_GAP = 2.5 -- seconds between the cash-out notes (level up, tricks, biker items)
local runs = {} -- player -> run
local luckRng = Random.new()

local function corePosition(player)
	local core = player.Character and Ragdoll.core(player.Character)
	return core and core.Position
end

local function newRun(player)
	runs[player] = {
		phase = "Riding",
		report = InjuryModel.new(),
		tricks = {},
		ragdollTricks = {},
		maxSpeed = 0,
		concussed = false,
		limbsLost = {}, -- limbId -> true
		lostParts = {}, -- body part name -> true (popped limbs don't hurt any more)
		startPos = corePosition(player),
	}
end

-- set = the list's ability set: "bike" (the flips and the bike abilities) or "ragdoll" (the ragdoll
-- poses). Ability tricks only count once the player owns that ability (Logic/Abilities).
local function validTricks(list, set, profile)
	local tricks = {}
	if type(list) ~= "table" then
		return tricks
	end
	for i, id in list do
		if i > Tricks.MaxTricksPerRun then
			break
		end
		local def = type(id) == "string" and TrickScore.def(id)
		local ability = def and Abilities.def(id)
		local fits = if ability then ability.set == set and Abilities.owns(profile, id) else set == "bike"
		if def and fits then
			table.insert(tricks, id)
		end
	end
	return tricks
end

local function buildSheet(player, run)
	local profile = DataService.get(player)
	local location = Location.of(player)
	local stats = EventRules.stats(profile, os.time(), location) -- fair stats at the daily event
	local map = if location == Location.TUTORIAL then Maps.home else EventRules.mapFor(profile, location) -- Home Street pays at its own rate
	local levels = if Location.rules(location).scoreOnly then {} else TrickLevels.of(profile) -- fair play at the daily event
	local multiplier = TrickScore.multiplier(run.tricks, stats.trickBonus, run.ragdollTricks, TrickScore.bonusMult(stats, run.trickBonusMult), levels)
	local summary = InjuryModel.summary(run.report, multiplier, map.payoutMult)
	local limbs = 0
	for _ in run.limbsLost do
		limbs += 1
	end
	local bonuses, bonusMult = ImpactRules.bonuses(run.concussed, limbs)
	local finalPos = corePosition(player) or run.bailPos
	local injuries = {}
	for _, id in run.report.injuryOrder do
		table.insert(injuries, { id = id, count = run.report.injuries[id] })
	end
	local sheet = {
		bones = run.report.bones,
		injuries = injuries,
		bill = summary.bill,
		impactMoney = summary.impactMoney,
		luckyMoney = summary.luckyMoney,
		lucky = summary.lucky,
		multiplier = multiplier,
		mapMult = map.payoutMult,
		moneyMult = stats.payoutMult, -- 2x Money pass (and the 2x MONEY button, see doublePayout)
		bonuses = bonuses, -- concussion / limb pop earnings bonuses: { id, mult, count }
		bonusMult = bonusMult,
		total = math.min(math.floor(summary.total * bonusMult), Economy.MaxPayoutPerRun) * stats.payoutMult,
		bonesHurt = summary.bonesHurt,
		bonesBroken = summary.bonesBroken, -- breaks only: the payout's Breaks x/206 and the bones stats
		statuses = summary.statuses,
		injuryCount = summary.injuryCount,
		tricks = #run.tricks + #run.ragdollTricks,
		maxSpeed = run.maxSpeed,
		distance = if finalPos and run.bailPos then (finalPos - run.bailPos).Magnitude else 0,
		fall = if finalPos and run.startPos then math.max(0, run.startPos.Y - finalPos.Y) else 0,
		event = Location.rules(location).scoreOnly == true or nil, -- a daily event score, not money
	}
	if Location.rules(location).tutorial and not profile.tutorialPaid then -- the first Home Street run: the fixed starter cash
		sheet.tutorial = true
		sheet.total = Tutorial.cash
	end
	return sheet
end

-- ragdollTricks / bikeTricks = the tricks the client secured (Controllers/TrickBucket); bike tricks
-- still unsecured at the bail are secured by the body's floor hit, so the full bike list comes here
-- too (nil: keep the bail's list).
local function finish(player, ragdollTricks, bikeTricks)
	local run = runs[player]
	if not run or run.phase ~= "Ragdoll" then
		return
	end
	if not Location.rules(Location.of(player)).payout then
		run.phase = "Done"
		task.delay(BACK_TO_LOBBY_DELAY, function()
			if runs[player] == run then
				LocationService.travel(player, Location.LOBBY)
			end
		end)
		return
	end
	run.ragdollTricks = validTricks(ragdollTricks, "ragdoll", DataService.get(player))
	if type(bikeTricks) == "table" then
		run.tricks = validTricks(bikeTricks, "bike", DataService.get(player))
	end
	run.phase = "Payout"
	run.sheet = buildSheet(player, run)
	Net.event("PayoutReady"):FireClient(player, run.sheet)
	if run.sheet.event then
		RunTracker.Scored:Fire(player, run.sheet, run.bailedAt)
	end
end

local function onBail(player, trickIds, maxSpeed)
	local run = runs[player]
	if not run or run.phase ~= "Riding" then
		return
	end
	run.phase = "Ragdoll"
	run.tricks = validTricks(trickIds, "bike", DataService.get(player))
	run.maxSpeed = if type(maxSpeed) == "number" and maxSpeed == maxSpeed then math.clamp(maxSpeed, 0, MAX_RUN_SPEED) else 0
	run.bailPos = corePosition(player)
	run.bailedAt = os.clock()
	local stats = EventRules.stats(DataService.get(player), os.time(), Location.of(player))
	run.bonesPerHit = stats.bonesPerHit
	run.endlessBones = stats.endlessBones
	run.trickBonusMult = stats.trickBonusMult -- the 2x Trick Multiplier server buff as it was for the tricks
	run.spentEnough = ShopService.spentEnough(player)
	BikeService.detach(player)
	task.delay(SERVER_REST_TIMEOUT, function()
		if runs[player] == run then
			finish(player)
		end
	end)
end

-- Lucky hits: rolled on record (or near record after big spending) hits; beats the record too.
local function rollLucky(player, run, speed, result)
	local stats = DataService.get(player).stats
	local rawMph = InjuryModel.rawMph(speed)
	local lucky = InjuryModel.rollLucky(rawMph, stats.recordImpact, run.spentEnough, luckRng)
	stats.recordImpact = math.max(stats.recordImpact, math.floor(rawMph))
	if lucky then
		local extra, nameKey = InjuryModel.applyLucky(run.report, lucky, result.money, luckRng)
		Net.event("LuckyHit"):FireClient(player, lucky.id, nameKey, InjuryModel.money(extra))
	end
end

local function number(value, max)
	return if type(value) == "number" and value == value then math.clamp(value, 0, max) else 0
end

-- Concussion and limb pops (Config/ImpactFx), checked before the hit can set a new record.
-- before / after = the part's speed either side of the hit, as the client measured it.
local function specialImpact(player, run, partName, speed, before, after)
	local profile = DataService.get(player)
	local rawMph = InjuryModel.rawMph(speed)
	if not run.concussed and ImpactRules.unlocked(profile, "Concussion") and ImpactRules.isConcussion(partName, rawMph, profile.stats.recordImpact, before, after) then
		run.concussed = true
		Net.event("Status"):FireClient(player, "concussion")
	end
	local limbId = ImpactRules.limbOf(partName)
	local top = ImpactRules.topSpeed(profile.stats.highestSpeed, run.maxSpeed)
	if limbId and not run.limbsLost[limbId] and ImpactRules.canPopLimb(partName, before, top) and luckRng:NextNumber() < ImpactFx.Limb.Chance then
		run.limbsLost[limbId] = true
		for _, name in ImpactRules.limb(limbId).parts do
			run.lostParts[name] = true
		end
		if player.Character then
			ImpactRules.popLimb(player.Character, limbId)
		end
		Net.event("Status"):FireClient(player, "limb", limbId)
	end
end

local function onImpacts(player, batch)
	local run = runs[player]
	if not run or run.phase ~= "Ragdoll" or type(batch) ~= "table" then
		return
	end
	for i, impact in batch do
		if i > MAX_IMPACTS_PER_BATCH then
			break
		end
		if type(impact) == "table" and type(impact.part) == "string" and type(impact.speed) == "number" and impact.speed == impact.speed and not run.lostParts[impact.part] then
			local speed = math.clamp(impact.speed, 0, MAX_HIT_SPEED)
			local result = InjuryModel.applyImpact(run.report, impact.part, speed, run.bonesPerHit, run.endlessBones)
			if result and impact.kind == nil then -- only real hits set records and roll lucky hits
				specialImpact(player, run, impact.part, speed, number(impact.before, MAX_HIT_SPEED), number(impact.after, MAX_HIT_SPEED))
				rollLucky(player, run, speed, result)
			end
		end
	end
end

local function recordStats(profile, sheet)
	local s = profile.stats
	s.totalRuns += 1
	s.totalDistance += math.floor(sheet.distance)
	s.totalBones += sheet.bonesBroken
	s.totalEarned += sheet.total
	s.highestSpeed = math.max(s.highestSpeed, math.floor(sheet.maxSpeed))
	s.furthestFall = math.max(s.furthestFall, math.floor(sheet.fall))
	s.recordBones = math.max(s.recordBones, sheet.bonesBroken)
	s.recordInjuries = math.max(s.recordInjuries, sheet.injuryCount)
	s.totalMultiplier += sheet.multiplier - 1
	s.bestMultiplier = math.max(s.bestMultiplier, sheet.multiplier)
	s.totalTricks += sheet.tricks
	s.bestTricks = math.max(s.bestTricks, sheet.tricks)
end

-- What a cashed-out run earns besides money (in place): uses for each trick done (trick levels,
-- Logic/TrickLevels), bones broken for the worn biker item (its level, Progression.itemBonesLevel),
-- and the tricks a new player level unlocks go into empty slots. Returns the notes to show.
local function progress(profile, run, sheet, levelBefore, levelAfter)
	local notes = {}
	local before = TrickLevels.of(profile)
	profile.trickUses = if type(profile.trickUses) == "table" then profile.trickUses else {}
	for _, list in { run.tricks, run.ragdollTricks } do
		for id, n in TrickLevels.count(list) do
			profile.trickUses[id] = TrickLevels.uses(profile, id) + n
		end
	end
	for id, level in TrickLevels.of(profile) do
		local def = Abilities.def(id)
		if def and level > (before[id] or 0) then
			table.insert(notes, { "NOTE_TRICK_LEVEL", Localize.get(def.nameKey), level })
		end
	end
	local items = profile.items
	items.bones = if type(items.bones) == "table" then items.bones else {}
	for _, worn in Progression.wornItems(profile) do
		local id = worn.def.id
		items.bones[id] = (tonumber(items.bones[id]) or 0) + (sheet.bonesBroken or 0)
		local level = math.max(worn.level, (Progression.itemBonesLevel(items.bones[id])))
		if level > worn.level then
			items.owned[id] = level
			table.insert(notes, { "NOTE_ITEM_LEVEL", Localize.get(worn.def.nameKey), level })
		end
	end
	if levelAfter > levelBefore then
		for _, set in Abilities.SETS do
			for _, def in Abilities.list(set) do
				if def.level > levelBefore and def.level <= levelAfter then
					Abilities.autoEquip(profile, def)
					table.insert(notes, { "NOTE_TRICK_UNLOCKED", Localize.get(def.nameKey) })
				end
			end
		end
	end
	return notes
end

-- Pays the sheet the player is looking at (once). Returns ok, total.
local function settle(player)
	local run = runs[player]
	if not run or run.phase ~= "Payout" then
		return false
	end
	run.phase = "Done"
	local sheet = run.sheet
	if sheet.event then -- daily event: the score was counted when the sheet was built; nothing is paid
		return true, 0
	end
	local levelBefore, levelAfter
	local notes = {}
	DataService.update(player, function(profile)
		levelBefore = Progression.level(profile.totalEarned)
		if sheet.tutorial then
			profile.tutorialPaid = true
		end
		profile.money += sheet.total
		profile.totalEarned += sheet.total
		levelAfter = Progression.level(profile.totalEarned)
		recordStats(profile, sheet)
		notes = progress(profile, run, sheet, levelBefore, levelAfter)
	end)
	ShopService.resetSpending(player)
	if levelAfter and levelAfter > levelBefore then
		table.insert(notes, 1, { "NOTE_LEVEL_UP", levelAfter })
	end
	-- one toast at a time, a little apart (the HUD shows the latest)
	for i, note in notes do
		task.delay((i - 1) * NOTE_GAP, function()
			if player.Parent then
				Net.event("Notify"):FireClient(player, table.unpack(note))
			end
		end)
	end
	return true, sheet.total
end

local function onCashOut(player)
	local ok, total = settle(player)
	if ok then
		task.defer(player.LoadCharacter, player)
	end
	return ok, total
end

-- Workstream 7: pays a payout sheet that's still open before the player is moved somewhere else
-- (joining the daily event respawns them, which would drop it). Returns ok, total.
RunTracker.settle = settle

-- The 2x MONEY button: doubles the payout on the sheet the player is looking at (once per run).
function RunTracker.doublePayout(player)
	local run = runs[player]
	if not run or run.phase ~= "Payout" or run.sheet.doubled or run.sheet.event or run.sheet.tutorial then
		return false
	end
	run.sheet.doubled = true
	run.sheet.total *= 2
	run.sheet.moneyMult *= 2
	Net.event("PayoutReady"):FireClient(player, run.sheet)
	return true
end

-- The run as others see it on the live minimap (Services/MinimapService): its phase ("Riding",
-- "Ragdoll", "Payout", "Done") and what it would pay right now. nil = no run.
function RunTracker.live(player)
	local run = runs[player]
	if not run then
		return nil, 0
	end
	if run.sheet then
		return run.phase, run.sheet.total
	end
	if run.phase ~= "Ragdoll" or not DataService.get(player) then
		return run.phase, 0
	end
	return run.phase, buildSheet(player, run).total
end

function RunTracker.start()
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			newRun(player)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function()
			newRun(player)
		end)
		if player.Character then
			newRun(player)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
	end)

	-- New ramp height or gear: respawn on a fresh bike (menus are only open before a ride starts).
	ShopService.LoadoutChanged:Connect(function(player)
		local run = runs[player]
		if run and run.phase == "Riding" and Location.of(player) == Location.RAMP then
			player:LoadCharacter()
		end
	end)

	Net.event("Bail").OnServerEvent:Connect(onBail)
	Net.event("Impacts").OnServerEvent:Connect(onImpacts)
	Net.event("RunFinished").OnServerEvent:Connect(finish)
	Net.event("BombUsed").OnServerEvent:Connect(function(player)
		local run = runs[player]
		if run and (run.phase == "Riding" or run.phase == "Ragdoll") then
			GearService.useBomb(player)
		end
	end)
	Net.func("CashOut").OnServerInvoke = onCashOut
end

return RunTracker
