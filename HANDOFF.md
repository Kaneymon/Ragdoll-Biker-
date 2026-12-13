# Ragdoll Biker: handoff

The one document to read before working on Ragdoll Biker. It covers the game design, the look we've settled on, the
traps we've already hit, what's built, and a map of the code (the API section).

**Last updated:** 2026-12-13 · **Matches:** `mvp` at `b0e5d7e`, open PRs #10 (UI kits) and #11 (low-poly pack),
and the stacked PRs #13 → #14 → #15 → #16 → #17 (impact effects, recorded SFX, map rebuilds, space tube, booster animation)

> **Keeping this up to date**
> - Change it in the same PR as the work it describes. A feature PR that adds a remote, a service, a config file
>   or a new pitfall should also edit the matching section here.
> - Each section has a stable number (§1 to §9). Link to them from PRs and threads (`HANDOFF.md §6.3`).
> - Status tags: **[live]** = on `mvp` and in the Studio place, **[PR #n]** = written but not merged,
>   **[stack]** = in the open PR stack #13–#17 (already applied in the Studio place, not merged into `mvp`),
>   **[planned]** = agreed but not started.
> - Add a line to the change log (§9) whenever you edit this file, and bump "Last updated" above.
> - Numbers (prices, stats, tuning) live in `src/shared/Config/`. This doc gives a summary and points to the file.
>   If the two disagree, the config file is right, so fix the doc.

## Contents

1. [Game design](#1-game-design)
2. [Features and status](#2-features-and-status)
3. [Style guide (settled)](#3-style-guide-settled)
4. [Traps and pitfalls](#4-traps-and-pitfalls)
5. [Workflow: repo, Studio, Blender, Figma](#5-workflow-repo-studio-blender-figma)
6. [API reference](#6-api-reference)
7. [Assets and ids](#7-assets-and-ids)
8. [Open work and backlog](#8-open-work-and-backlog)
9. [Change log](#9-change-log)

---

## 1. Game design

### 1.1 Pitch

Ride a BMX down a mega ramp, launch off the kicker, chain tricks to build a multiplier, then bail and smash into the
landing slope. Every broken bone and injury pays out as **insurance money**. Spend it on upgrades, gear and new maps,
and go again further, faster and harder.

Audience: young Roblox players. Everything is big, readable, cartoonish and funny rather than gory.

### 1.2 Core loop

```
Lobby (ride, hop, shop) --PLAY--> top of your Ramp --W--> ride down, launch off the kicker
   ^                                                          |
   |                                                tricks in the air (multiplier)
   |                                                          |
   +-- respawn on ramp <-- CASH OUT <-- INSURANCE PAYOUT <-- bail (left click) -> ragdoll, hits, injuries, rest
```

Run phases (client `State.phase`, mirrored on the player attribute `RunPhase`):
`Loading -> Ready (on bike, still) -> Riding <-> Air -> Ragdoll -> Resting -> Payout`.
The server keeps its own run per life in `RunTracker`: `Riding -> Ragdoll -> Payout -> Done`.

1. **Ride.** W pedals, S brakes, A/D steer. Ground riding sets the chassis velocity directly (arcade feel);
   air time is real physics. Start Height (Ramp tab) decides how far up your own mega ramp lane you start; riding
   back up the ramp past that point puts you back at your start (`Controllers/RampGuard`, `Ramp.guardDistance`).
2. **Launch.** Kickers (and any part with the `Launch` attribute) throw the bike. Pop scales with entry speed
   (`Bike.LaunchPopPerSpeed`) and the Suspension repair (id `pedals`, `jumpHeight`).
3. **Tricks.** Flips are detected from the bike's real rotation; tailwhip and barspin are button moves; grabs
   score each time their fill bar fills while held. The combo mult rewards unique tricks and punishes spamming (§1.5).
4. **Bail.** Left click (R1 on a gamepad) throws the rider off; a click on a button on screen never does. With an
   exploder equipped the same click is the bomb: the first press is a bail boosted by a blast, and each press after
   that (ragdolled) sets off another bomb (`Controllers/BailButton`). Space only ever jumps.
   Stopping for `Bike.AutoBailIdle` seconds on the ramps bails you automatically. Crashing (bad landing angle or
   sideslip) also bails, and so does landing harder than the Seat repair takes (`landLimit`; never at Seat 5).
   Landing tail first (spun round in the air, within `Bike.SideslipAngle` of straight back) is not a crash: the
   bike rides away backwards until the next landing, with the controls and camera following the way it moves
   (`BikeController.reversed()`).
5. **Ragdoll.** The body is limp and steerable a little (Cardboard Wings = air control, Baby Oil = slide). Hits,
   sliding and blasts hurt bones. The ragdoll set's tricks (Tuck Flip, Superman, Starfish, Jesus Flip) are held
   while flying limp and score their own bonus (`Config/Abilities`). With Cardboard Wings worn the body glides: in
   the air its fall is held at `BikerItems.Glide.MaxFall` (50 studs/s at level 1, the old level 5's glide; 5 less per level past 1) and half the fall
   speed taken off pushes it forward, up to 300 studs/s across the ground (`RagdollController` `wingGlide`).
   **[stack]** Big crashes add drama (`Config/ImpactFx`; concussion and slow-mo unlock at player level 8):
   - **FOV overshoot:** the camera FOV is a spring that kicks wider on a sudden speed gain and narrower on a hit,
     much harder at very high speed (`Fov.Dramatic`, FOV kept within 20–120).
   - **Speed lines** from the screen edges once you're within 35% of your recorded top speed.
   - **Slow motion:** once per run, when the ragdoll beats your top speed, it looks 0.5 s down the flight path;
     if that ends in a hard hit, time slows to 0.25x until the hit and 3 s after (never over 6 s).
   - **Concussion:** a dead stop on the head within 25% of your hardest hit ever (`RecordShare` 0.75, was 5%): bright, black-and-white, swaying
     view with blur and a ringing tone (full 5 s, fades over 7 s). **x3 earnings** for the run, once per run.
   - **Limb hit flash:** a hit (not sliding contact) flashes that limb red: in over 0.1 s, held 0.1 s, out over
     0.1 s (real time), darker red the more that limb is hurt (`ImpactFx.BodyTint`, `Feedback/BodyTint`).
   - **Limb pops:** a hit within 10% of your top speed has a 2.5% chance (server roll) to pop that arm or leg off.
     **x1.5 earnings per limb.** A popped limb stops taking damage.
6. **Payout.** When the body rests (or after `Bike.Rest.MaxTime`), the server builds the payout sheet. CASH OUT adds
   the money and respawns you at the top of your ramp. 2x MONEY (Robux) doubles the sheet once.
7. **Offer popup.** After each cash out, a random Store item at its normal Robux price (no random discounts, because
   Robux prices are fixed per product on the Creator Dashboard).

### 1.3 Locations and rules

Players are always in one of two locations (player attribute `Location`, rules in `Logic/Location`):

| Rule | Lobby | Ramp |
|---|---|---|
| tricks (trick buttons in the air) | yes | yes |
| hop (Space = bunnyhop) | yes | yes |
| bail on purpose / auto-bail when stopped | no | yes |
| gear (boost, explode) | no | yes |
| payout | no (crash and stop = back to lobby middle) | yes |
| bump (riders collide) | yes, always | only once past their kicker |

On the ramps riders are in the `Riders` collision group (pass through each other) until they pass their map's
kicker, then `Slope` (collide with each other, never with ramp riders).

**Private ramps.** Every rider's mega ramp lane sits on the map's centre line, and each client builds only its own
(`Controllers/OwnRamp`, `Workspace.World.OwnLane`, from `Logic/MapGeometry.lane` and the profile's lane upgrades).
Other riders still on their ramp float in the air and look like force-field ghosts (`Controllers/GhostRiders`,
`Palette.Ghost`) until they cross their kicker's lip. The server pins network ownership to the rider at the bail so
the floating ragdoll doesn't hand off. Home Street (location `Tutorial`) is the street hill new players start on
(§1.7).

### 1.4 The Lobby

A round floating chipboard deck in the sky (`Config/Lobby`, centre `(3000, 3000, -1500)`, radius 150) that looks
down the ramps, ringed with mega ramp barriers. Everyone spawns here and rides their bike around.

- **Bunnyhop:** hold Space to crouch (bike sinks up to 0.9 studs), let go to pop. Tap ≈ 7 studs, full 0.35 s crouch
  ≈ 23 studs and about 1 s of air. Hold through a landing to chain hops. Flips spin 2x faster off a hop. Inputs held
  before the crouch (W, A/D) don't count as flips until released and pressed again. Each hop is its own combo.
- **Market stalls (3):** COSMETICS (garage window), UPGRADES (upgrades window), STORE (store window). Ride up and
  press E. On the ground, trick keys pass through so E reaches the prompt.
- **Leaderboards (2):** Top Earners (`totalEarned`) and Most Bones (`totalBones`), top 10, refresh every 60 s.
- **AFK corner:** a small skatepark set (tread plate floor, plywood deck, fences, pipe bench, grind box, 5 seats).
  Staying inside its radius pays `250 + 120 × level` every 60 s.
- **Obby:** a wooden ramp course running east off the deck (slopes, kickers, gaps). Reaching the finish pays
  `1500 + 500 × level` once per ride. Falling off sends you back to the middle.
- PLAY (left menu) takes you to your selected map's ramp; LOBBY brings you back. Arriving closes all menus.

### 1.5 Tricks and the multiplier

Config: `Config/Tricks`. The multiplier starts at 1 and each trick adds its bonus (plus the Wheels upgrade's
`trickBonus`).

| Trick | Kind | Input (PC / pad) | Bonus |
|---|---|---|---|
| Backflip | rotation (pitch +) | S in the air / stick | 0.10 |
| Front flip | rotation (pitch −) | W in the air / stick | 0.12 |
| Side flip (`mvp`) → **360** [stack] | rotation (roll → yaw: spun round flat) | A / D in the air / stick | 0.12 |
| Tailwhip | move (`Whip` joint, 0.7 s) | Q / L1 | 0.10 |
| Barspin | move (`Bars` joint, 0.5 s) | E / R1 | 0.08 |
| Superman | grab (fill bar while held) | R / X | 0.04 per fill |
| Lazy Boy | grab | F / B | 0.04 per fill |
| Can-Can | grab | G / DPad Up | 0.03 per fill |

- A full flip needs 88% of 360° (`FullTurnTolerance`).
- **Combo mult** (`Tricks.Combo`, hidden): every trick's bonus is x the combo mult, which starts at 1 each combo
  (the run; in the lobby, each jump). A trick not done yet in the combo multiplies it by 1.2; the same trick again
  back to back multiplies it by 0.5, straight away for moves, from the 4th in a row for flips and spins
  (`FreeInARow`). Anything else (A B A) leaves it alone. Grab fills repeat the same id, so a grab counts once per
  hold. Clamped to `Min`/`Max`. The HUD multiplier's text colour shows it: red (≤0.25) → green (1) → gold (≥2.5).
- **Grab fill bar** (`Tricks.GrabFill`, `UI/GrabBar`): a held grab or ragdoll pose scores nothing until a bar under
  the middle of the screen fills (0.5 s ÷ trick speed). Then the bar pops, sparks burst off it and off the rider, the
  trick scores, and the bar loops. Each loop is worth +25% of the first fill (up to 3x), recolours the bar and pops
  harder (bigger pop, more and further sparks, a ring, camera shake), topping out at loop 5. Letting go mid-fill
  scores nothing for that fill. The wheelie keeps its own 0.5 s ticks and balance meter. Ragdoll poses score their
  own bonus.
- **Tricks unlock by player level** (`Config/Abilities` `level`, no price). Wheelie and Tuck Flip are free; then
  each set unlocks one every 4 levels: bike Tailwhip 4, Barspin 8, Superman 12, Can-Can 16, Lazy Boy 20; ragdoll
  Rag Superman 4, Starfish 8, Jesus Flip 12. Each set's
  tricks score more the later they unlock. A trick unlocked by a level-up goes into the first empty slot of its set
  at the cash out, with a "NEW TRICK" note. Abilities bought before this change stay owned.
- **Trick levels** (`Tricks.Levels`, `Logic/TrickLevels`): every use of an ability trick (a move finished, a grab or
  wheelie held, however long) counts at the cash out (`profile.trickUses`). 5 / 15 / 40 / 100 / 250 uses make it
  level 1–5, and each level adds 20% to its score (level 5 = x2). Flips have no level. The TRICKS tab shows each
  trick's level, uses and score boost. Not used at the daily event (fair play).
- **Ragdoll air poses [stack]:** while flying limp, R / F / G strikes a random pose (Superman, Jesus Cross, Starfish,
  Ball Tuck; never the same twice running), held while the button is down, scoring like grabs at 25%. While posed the
  stick turns the body on its own axes: W forward roll, S back roll, A/D spin. A tap turns exactly one full turn
  (1.35x faster), holding keeps turning. Ball Tuck spins 2x. Joint limits open up while posed.
- Landing or bailing mid-move or mid-grab loses that move.
- Cap: 400 trick entries per run (`MaxTricksPerRun`).

### 1.6 Injuries and money

Config: `Config/Injuries`, `Config/Bones`. Logic: `Logic/InjuryModel` (pure and deterministic, run on both sides).

- **All 206 bones** are modelled, grouped by Roblox body part. Each hit picks bones pseudo-randomly (seeded by the
  hit number, so client and server pick the same ones). Faster hits reach more bones (`MphPerExtraBone = 120`, and
  Boots multiply it).
- Damage is **cumulative mph per bone**. Hits under 20 mph don't hurt; one hit counts for at most 1000 mph.
  Difficulty curve: up to 500 mph a hit counts ×1.25, above that each extra mph counts ×0.6.
- **Crashes hurt less than bails** (`Injuries.Crash`, `InjuryModel.crashScale`): after crashing off the bike (bad
  landing, too hard for the Seat, sideslip, riding into something, a wheelie loop-out) hits and sliding in the first
  0.3 s (game time) count at 25% of their speed (75% less damage); everything after that counts in full. Blasts
  always count in full; sounds, shake and slow-mo still use the real hit. Bails you choose count in full.
- **Bone statuses** by cumulative mph: contusion 30, fracture 120, break 300, multi-break 700, shattered 1800,
  dust 5000 (darkest red).
- **Easy then hard:** the first 100 hurt bones are easy; after that each hit's bone damage is scaled by
  `(100 / bonesHurt)^2`. The Infinite Bones pass turns this off.
- **Three ways to get hurt** (`Controllers/DamageDetector`): hits (sudden speed change against the world; the reach
  grows with part speed so fast bounces aren't missed), contact (every 0.3 s the fastest part on the ground is hurt at
  15% of its speed if above 60 studs/s), and blasts (hurt as much as the speed they add).
- **Medical injuries** per hit (worst one whose severity is reached): bruise, headache, contusion, sprain, strain,
  tear, concussion, dislocation, internal bleeding, hemorrhage. Language is medical, never gory.
- **Lucky hits** (server-rolled): ×2, ×4 or ×10 money for that hit, with a screen flash (whiter and slower for ×2,
  redder for ×10). Rolled on a record-speed hit (2.5% / 5% / 10%) or a near-record hit (within 85%) after spending
  75% of your cash since the last payout (6.25% / 12.5% / 25%). ×10 needs a 1500+ mph hit. Named after what broke
  ("Spleen Ruptured!", "Skull Fracture!", "Brain Damage!").
- **Breaks x/206 [stack]** counts broken bones only (fracture and worse, `broken = true`), each bone once.
  The `totalBones` / `recordBones` stats and the Most Bones board use the same count.
- **Injury feed badges [stack]:** each medical injury shows a clipboard-kit badge (bruise, skull, bone, cracked,
  broken, bleeding).
- **Crash bonuses [stack]:** concussion x3 and x1.5 per popped limb, listed on the payout with a "Crash bonus" line.
- **Payout total** = injury money × trick multiplier × map multiplier × crash bonus [stack] × money multiplier (2x pass, 2x MONEY button),
  capped at `Economy.MaxPayoutPerRun` (1e12) before the money multiplier. Injury money ×0.9 (`PayoutScale`).

### 1.7 Progression and economy

Config: `Economy`, `Ramp`, `BikeUpgrades`, `BikerUpgrades`, `Boosters`, `Exploders`, `Maps`, `Cosmetics`.
Logic: `Logic/Progression` (the server and the menus use the same maths, so prices always agree).

- **Level** comes from `totalEarned`: level 2 needs $150, each next level ×1.5.
- **Every levelled upgrade goes to level 5** (start height, Steepness, Wideness, bike repairs, boosters,
  exploders). Level 5 is roughly what the old level 10–12 did, not the old top level, and costs grow faster per
  level to match. `Progression.capLevels` caps old saves on load (the levels above 5 aren't refunded).
- **Ramp tab:** Start Height (`Config/Ramp`), plus the lane upgrades Steepness and Wideness and the Flat / High
  launchers (`Config/Lanes`, `UI/RampLaneCards`).
- **Bike repairs** (cost `baseCost × growth^level`, `Config/BikeUpgrades`): Wheels (less wobble), Handlebars
  (`handles`: faster steering, less steering wobble), Frame (faster flips), Suspension (`pedals`: higher jumps),
  Chain (`sprocket`: faster pedalling), Seat (softer landings: `landLimit`, from 260 up to never crashing at 5; a clean landing on Hill and Park measures
  about 145 from the lowest start and about 450 from the top). The
  starter bike's faults (`Config/StarterHandling`) fade as the matching repairs level up.
- **Biker items** (`Config/BikerItems`, Biker tab): Arm Bands (bounce) $12k, Baby Oil (slide) $20k, Cardboard Wings
  (air control and glide) $40k, Aura Farmer Cape (trick multiplier) $150k. Each is bought once (level 1) and only
  one can be worn at a time (wearing one takes the other off; old saves keep the first worn). Items level up to 5
  from bones broken while worn (`profile.items.bones`, counted at the cash out): 500 / 1,500 / 4,000 / 10,000 bones for
  levels 2–5 (`LevelBones`). No money upgrades any more.
- **Boosters** (hold Shift, limited fuel, upgrade to 5): Desk Fan $1k, Propeller $10k, Fireworks $60k,
  Tiny Jet $400k, Turbine $3M, Rocket $25M. Modelled on the bike (turbine and jet are deliberately big).
- **Exploders** (the bail key, one blast per bomb, upgrade to 5): Grenade $7.5k, Landmine $50k, RPG $400k, Nuke $2.5M.
  Up to 3 bombs per run; extra bombs cost 1x, 5x, 25x. Bombs hang on a belt round the rider's hips.
- **Maps** (each ramp is 2x the last, each landing slope 3x):

| Map | Price | Level | Money | Ramp length | Landing length | Ground |
|---|---|---|---|---|---|---|
| Hill & Park | whatever money you have (FREE at $0) | 1 | x1 | 680 | 1,700 | parts, grass; [stack] terrain hills and valleys round it, stream and ponds |
| Skate Park | $75k | 12 | x2 | 1,360 | 5,100 (with 4 roll-in dips) | concrete; [stack] half-pipe walls the whole way down |
| Streets | $2.5M | 20 | x4 | 2,720 | 15,300 | road, pavements, houses |
| Mountain | $25M | 30 | x8 | 5,440 | 45,900 | Roblox terrain; [stack] a deep ravine |
| Space Station | $250M | 40 | x16 | 10,880 | 137,700 | parts; [stack] glass harvesting tube, **0.2x gravity**, moving hazards |

  Maps sit side by side 2000 studs apart on X (Mountain at −2000), each inside a sealed force-field box, so every map
  can see the others (envy and curiosity).
- **Home Street** (`Config/Maps home`, location `Tutorial`, built by `World/TutorialBuilder`) is the first map: a
  short street hill with a skate park kicker. Every player owns it; it's first in the MAPS window and pays x0.5 after
  the tutorial's fixed starter cash. New saves own no mega ramp map, and PLAY takes them to Home Street until they do.
- **Tutorial** (`Config/Tutorial`): the first Home Street run teaches ride, spin, land and bail and pays $250. Then a
  bouncing arrow (`UI/Pointer`) points at UPGRADES, the Bike tab and a repair to buy; then at MAPS and Hill & Park
  (costs what's left); then at its RIDE HERE. Nothing opens by itself, and they can ride Home Street again in
  between. Reaching a mega ramp map finishes it; Skip gives Hill & Park and goes there. The steps come from the save
  (`tutorialPaid`, anything bought, maps owned), so leaving and coming back resumes them.
- **[stack] Space Station hazards** (each player's own, `Controllers/SpaceHazards`): asteroids drifting through the
  tube, cargo ships flying up and down it, and red laser wheels round the pipe junctions (turned by the server clock
  so everyone sees the same angles). Lasers split asteroids and blow up ships; touching any of them throws and hurts
  you through `Blast`.
- **Cosmetics** (in-game money, Cosmetics stall / garage window): 7 paint jobs (Classic free, Midnight, Lime,
  Chrome, Candy, Gold, Neon) and 5 trails (Smoke, Fire, Ocean, Toxic, Rainbow).
- **Playtime rewards** (`Config/DailyRewards`, `Services/DailyRewardService`, `UI/DailyRewards`): a clock box on the
  right (wherever the menu shows) with the most relevant timer and a red badge counting rewards ready; it opens the
  REWARDS window (sized to its content: a 3x2 grid of gift boxes, `tools/ui_gift.py`, white
  outlined timers like "9m 53s", "Ready!" to claim; then a reward popup: blurred world, 360 sunbeam glow, the gift
  pops in, OK or A / Cross / Enter). Rewards for minutes played today: 5 min $5,500, 15 min Bullet Time for 5 min,
  30 min the Barspin trick early (or $15k), 60 min 2x Money until midnight UTC, 2 hr a reward cosmetic (Dedication
  trail, then Grinder paint, then $50k), 3 hr $25,000. Resets at midnight UTC.
  Playtime is saved in `profile.daily` every 30 s; the client reads `DailyStart` / `DailyDay` Player attributes.
- **Bullet Time** (`Store` reward power-up `reward_bullet_time`, `Controllers/SlowMo` kind `bullet`, tuning
  `ImpactFx.BulletTime`): while it runs, the world goes 2x slower whenever you're in the air or flying limp, but
  tricks and spins only 10% slower (`State.trickScale`), so more tricks fit in. Every other slow motion wins over it.
- **Testing mode** (Settings > Effects, only in Studio, for the place owner, or listed user ids): everything is free
  and level locks are skipped. Robux items are granted free too. **Purchases made in test mode stay on the profile.**

### 1.8 Monetisation (Robux)

Config: `Config/Store`. **Real purchases are not wired yet** (`gamePassId` / `productId` are 0); outside test mode
every Robux prompt answers "coming soon". `MonetizationService` is the only place to wire `MarketplaceService`.

- **Passes** (owned forever, switch on/off in Settings): 2x Money (R$299), Infinite Bones (R$199),
  Gravity Controller (R$149, a 0.25x–10x log slider bottom-right).
- **Power-ups** (10 minutes, buying again adds time): 2x gravity, 5x gravity, 3x bike speed, 10x trick speed,
  endless boost fuel.
- **Money packs:** $100k to $10M, plus Infinite Money (a pass: in-game purchases are free).
- **2x MONEY** button on the payout sheet (R$10, `Economy.DoubleMoneyRobux`), once per run.
- Post-cash-out offer popup shows a random Store item.

### 1.9 Settings

Stats (13 lifetime stats, `Config/StatsList`), Passes (buy / toggle), Effects (SFX, VFX, injury effects, test mode),
Controls (read-only list per device). Rebinding and per-device layout changers are not built yet.

### 1.10 Controls

| Action | PC | Gamepad | Touch |
|---|---|---|---|
| Pedal / brake / steer | W / S / A D | left stick | stick |
| Front / back flip (air) | W / S | left stick | stick |
| Side flip (air); 360 in the stack | A / D | left stick | stick |
| Bunnyhop (everywhere) | Space | A | button |
| Bail, then Boom with an exploder (ramps) | Left click | R1 | button |
| Boost | Left Shift | R2 | button |
| Ability slots 1 / 2 / 3 (tricks, `Config/Abilities`) | Q / R / F | X / B / L1 | ability bar slots |
| Swap a slot's ability | 1 / 2 / 3 | DPad Left / Up / Right | ability bar arrow tabs |
| Slow-mo pass (air) | T | DPad Down | button |
| Roll / spin a posed ragdoll (stack) | W S / A D | left stick | stick |
| Look around | hold right mouse | – | – |

---

## 2. Features and status

| Area | Feature | Status | Where |
|---|---|---|---|
| Bike | Ride, brake, steer, slope speed, crash detection | live | `Controllers/BikeController`, `Config/Bike` |
| Bike | Landing bounce (two-stage, never sinks the wheels) | live | `Bike.LandBounce` |
| Bike | Foot-down stop pose, 9° lean | live | `Poses.Stand`, `Bike.Stand` |
| Bike | Textured BMX mesh, 10% bigger, steering about the head tube | live | `World/BikeBuilder`, `tools/bike_template.luau` |
| Bike | Paint jobs tint the paintable BMX; trails | live | `Config/Cosmetics` |
| Bike | Wrecked bike tumbles with hinged wheels after a bail | live | `Logic/BikeWreck` |
| Bike | Bunnyhop (lobby and maps) and tricks | live | `Bike.Hop`, `Logic/Location` |
| Rider | Procedural poses for R6 and R15, hands on grips, feet on pedals | live | `Logic/RiderPose`, `Config/Poses` |
| Rider | Seat fitted to avatar leg length | live | `Poses.PedalReach` |
| Ragdoll | Limp ragdoll for both rig styles, steerable glide | live | `Logic/Ragdoll`, `Controllers/RagdollController` |
| Ragdoll | Grab poses while ragdolled (Motor6D rigs via AlignOrientation) | live | `Ragdoll.drive` |
| Damage | Hits, sliding contact and blast damage, 206 bones, lucky hits | live | `Controllers/DamageDetector`, `Logic/InjuryModel` |
| Gear | Boosters on the bike, bomb belt, hazards (cars explode) | live | `Controllers/GearController`, `HazardController` |
| Maps | Five maps baked into the place, rebuildable from config | live | `World/MapBuilder`, `Config/Maps` |
| Maps | Skate Park roll-in dips, Mountain terrain | live | `MapGeometry`, `World/TerrainBuilder` |
| Maps | Z-fighting clean-up on part-built maps and lobby | live | `World/ZFight` |
| Maps | Street cars from SuperLowPolyCars (45 variants) | live | `Props.car`, `assets/models/cars` |
| Lobby | Deck, 3 market stalls, leaderboards, AFK skatepark, obby | live | `World/LobbyBuilder`, `Config/Lobby` |
| Camera | Chase cam, speed pull, shake, hold-RMB look-around | live | `Controllers/CameraController` |
| World | StreamingEnabled with ride-start pre-streaming | live | `BikeService`, place settings |
| UI | Menus, HUD, payout sheet, offer popup, gravity slider (Basic GUI Bundle look) | live | `src/client/UI` |
| UI | Menu kit v3 on menus and HUD, clipboard kit on the payout, full-body x-ray | PR #10 | `UiKit`, `Config/UiAssets`, `Config/XrayArt` |
| Art | Low-poly map asset pack (118 FBX, one palette texture) | PR #11; uploaded to Studio as 3 GLBs in the stack | `assets/models/lowpoly_pack` |
| Impact | FOV overshoot, speed lines, slow-mo, concussion, limb pops | stack (#13) | `Config/ImpactFx`, `Logic/ImpactRules`, `Controllers/SlowMo`, `Feedback/*` |
| Audio | Recorded bike, impact, surface, trick, wreck and slow-mo sounds on sound sheets; break sounds by body area | stack (#13, #14) | `Config/Sounds`, `Config/SoundSheets`, `Config/Surfaces`, `Feedback/BikeAudio` |
| Ragdoll | Air poses with stick-driven rolls and spins; 360s replace side flips | stack (#14) | `Config/Tricks`, `RagdollController` |
| UI | Injury feed badges, breaks-only bone counter | stack (#14) | `Hud`, `Config/Injuries` |
| Maps | All five maps rebuilt with the low-poly pack; per-map sky, lighting and gravity | stack (#15) | `World/Maps/*`, `World/Dress`, `Config/MapLighting`, `Controllers/MapAmbience` |
| Maps | Space Station: octagonal Blender tube, outside station, asteroids, ships, lasers | stack (#15, #16) | `World/Maps/Space`, `Logic/SpaceTube`, `Controllers/SpaceHazards` |
| Gear | Animated boosters (fans and turbines spin, fireworks and rocket roll) | stack (#17) | `Controllers/BoosterSpin`, `Config/GearModels` |
| Bike | Busted, rusty starter BMX | Blender only (not uploaded yet) | project folder `bmx_bike/starter/` |
| Economy | Data saving, upgrades, maps, cosmetics, test mode | live | `DataService`, `ShopService` |
| Robux | Store catalogue, passes, power-ups, 2x payout (free in test mode only) | live, not wired to Marketplace | `MonetizationService` |
| Audio | 34 sound hooks with uploaded ids | live (greatly extended in the stack) | `Config/Sounds`, `Services/Sfx` |
| VFX | Placeholder particle presets | live (to be replaced) | `Config/VfxPresets`, `Services/Vfx` |
| Ramps | Private centred lanes, ghost riders, climb-back guard | this PR | `Controllers/OwnRamp`, `GhostRiders`, `RampGuard` |
| Gear | Bail and bombs on one key | this PR | `Controllers/BailButton` |
| Bike | Six repairs out of 5, hard landings crash until Seat 5 | this PR | `Config/BikeUpgrades`, `Config/StarterHandling` |
| UI | MAPS plate and window, Tricks as an Upgrades tab | this PR | `UI/MapsWindow`, `UI/TricksTab`, `UI/Hud` |
| Tricks | Unlock by level, trick levels from uses | this PR | `Config/Abilities`, `Logic/TrickLevels`, `RunTracker` |
| Biker | Items bought once, levelled by bones, one worn; wings glide | this PR | `Config/BikerItems`, `ShopService`, `RagdollController` |
| UI | XP bar under the level badge (money toward the next level) | this PR | `UI/Hud` |
| Tutorial | Home Street as a map, arrow-led menu steps | this PR | `UI/Pointer`, `UI/TutorialPrompts`, `Controllers/Tutorial`, `Services/TutorialService` |

---

## 3. Style guide (settled)

### 3.1 Design rules (from the brief)

- Consistent shapes, edges and borders everywhere; consistent font roles for titles, headings, body.
- Kid-friendly colour palette. All colours come from `Config/Palette`.
- Language a young child can read. Medical, not gory ("Skull Fracture!", never blood words).
- Big designs, clear screen. HUD info along the top and right, menus on the left, prompts in the middle, and keep clear
  of Roblox's own buttons (`CoreUISafeInsets`), the phone thumbstick (bottom left) and jump button (bottom right).
- Long menus are a **single-column scroll list**.
- Every string is a key in `Config/Text` (auto-translation). Never hardcode text.

### 3.2 UI: two kits **[PR #10]**

| Kit | Used for | Source | Look |
|---|---|---|---|
| **Menu kit v3** | left menu buttons, HUD, Shop / Upgrades / Cosmetics / Settings windows, offer popup, gravity slider | `gui-kit-v3/` in the project folder (PNGs at 2x, SVGs, Figma board); in repo `assets/ui/v3` | dark slanted plates with coloured trims and icons, cream octagon panels, red ribbon titles, hex tabs (lime glow when active), cream rows with a coloured strip and flag buttons sticking out right, red X burst close button |
| **Clipboard kit** | the INSURANCE PAYOUT (cashout) screen only | `gui-kit/` (v2) in the project folder; in repo `assets/ui/clipboard` | clipboard board with metal clip and creased paper, red torn tape title, masking tape, mono receipt lines (hospital bill red, YOU GET green), green CASH OUT and blue 2x MONEY pills |

- **X-ray:** a navy film with soft tissue, rim light and glow, plus all 206 bones drawn individually (180 sprites,
  the skull's 28 share one) on one sprite sheet. Each bone is tinted by its damage on a log scale: x-ray white →
  bruise orange → hurt red → dust dark red. "Breaks: x/206" is printed on the film under the feet.
  Art and layout are generated by `tools/xray/build_xray.js` → `assets/ui/xray` + `Config/XrayArt` (generated, don't
  hand-edit).
- **Fonts:** the kit is drawn in **Saira**, which Roblox doesn't have. In game:
  - `TitilliumWeb` Bold / SemiBold / Regular for screen UI (`Theme.Face.Title/Heading/Body/Small`)
  - `TitilliumWeb` Heavy Italic with a dark outline for captions ("Press W to ride!", trick names, multiplier)
  - `FredokaOne` for the clipboard kit and for world signs (lobby boards)
  - `RobotoMono` Medium for receipt lines
  - Fixed text that must look exact can use the labelled PNGs from the kit.
- **9-slice:** art is 2x, so `SliceScale = 0.5` (`Theme.KitScale = 0.55` for panel and rows in game).
  Ribbons, tabs, flags and the X are not meant to stretch; pick the nearest width.
- Kit colours are in `Palette` under `Kit*`, `FlagInk*`, `Clip*` and `Xray*`.

On `mvp` today (before #10), the UI uses the older Basic GUI Bundle (9-slice boxes, pills, banners) with FredokaOne.

### 3.3 3D art

- **Cartoonish low-poly with baked materials.** No flat block colours on hero props. Wood has grain, metal has baked
  edge highlights, leaves look like leaves. Each prop gets a baked `_Color` + `_Normal` (and for the bike,
  `_Metalness` + `_Roughness`) as a `SurfaceAppearance`.
- **Textured BMX:** baked metal frame, bars and cranks, fabric seat, crosshatched rubber grips, tyres with white
  sidewall lettering. Classic paint is baked blue frame / pink bars; other paints swap to white-paint maps tinted by
  `SurfaceAppearance.Color` (frame colour on frame + cranks, accent on bars + forks; Neon uses the Neon material).
- **Mega ramps:** chipboard (OSB) panels via `MaterialService.Chipboard`, galvanised metal barriers along the sides,
  metal side walls round the kicker.
- **Maps:** Hill & Park (oak and fir trees, swings, jungle gyms, benches, picnic tables, lamps, brick-lined winding path,
  brick end wall with columns); Skate Park (concrete with grass verges, quarter pipes with steel coping, concrete
  launch ramps with tread plates, wooden jump boxes, concrete grind boxes with L-bars, rails, hip bumps, chain-link
  fence, graffiti decals, brick end wall); Streets (road, pavements, house rows, low-poly cars, house-front end wall);
  Mountain (terrain: ice and snow on top, rock on steep faces, grass and mud on flatter ground, pines and boulders).
- **[stack] Map rebuilds with the low-poly pack** (`World/Maps/<Map>`, laid out by hand rather than scattered):
  - *Hill & Park:* terrain hills round the runway, winding cobble path with lamps and benches, tree avenue, iron
    railings, groves, picnic lawn, playground, plaza, a stream across the middle with ponds and a plank bridge.
    Anything that would clip a slope sits on a wooden deck or concrete pad.
  - *Streets:* four-lane road with markings, tightly packed houses with front gardens (picket fences, railed steps,
    plants, bins), AC units, dishes and drainpipes, lamp posts, telephone cables across the road, junctions with
    signs, zebra crossings, traffic lights, moving and parked cars.
  - *Mountain:* a deep ravine (`sideRise` 640) dressed with pines, snowy pines, boulders, cliffs and scree. The big
    snowy peaks were removed on purpose (they were in the wrong place).
  - *Skate Park:* half-pipe walls up both sides the whole way down to coping and a deck (no fence or grass verges);
    ramps ~2.4x bigger, laid out in sets per flat stretch (launch line, rail garden, quarter-pipe pairs).
  - *Space Station:* octagonal glass tube in a truss frame from the Blender kit, junctions with laser wheels, and a
    station outside (catwalks, robotic arms, tower crane, station tower, feed pipe) with asteroids floating outside.
- **[stack] Skies and lighting per map** (`Config/MapLighting`, client-side, so each rider sees their own map's sky):
  Mountain bright, Streets pre-sunset, Park cloudy and painterly, Skate Park clear noon with wispy clouds, Space a
  starfield with a ringed planet. The Lobby uses the place's own lighting.
- **[stack] Animated boosters:** fans, propellers and the turbine spin (idle, windmill with speed, spool up when
  boosting); fireworks and the rocket roll and rattle; the exhaust ring glows white-hot while boosting.
- **Starter BMX (in progress):** a busted, rusty, dented copy of the BMX for new players (dented tubes, drooped bars,
  tacoed wheels, sagged seat, bent pedals, faded and chipped paint). Same 9 meshes and pivots as the clean bike, so the
  rig works unchanged. Blender and FBX only so far (`bmx_bike/starter/` in the project folder).
- **Low-poly map pack [PR #11]:** 118 flat-shaded assets in the style of the four reference images (town street,
  city crossroads, rocky mountain lake, pine meadow). **One shared 512×1024 palette texture** (`LowPoly_Palette.png`)
  for every mesh: each swatch row is a light-to-dark ramp, so faces get facet shading with no extra textures. In
  Studio keep `MeshPart.Color` white and the material SmoothPlastic. 1 unit = 1 stud, origin at base centre, front
  faces −Y in Blender. Roads are 32-stud tiles, UK markings.
- **Cars:** SuperLowPolyCars pack, flat shaded with UVs snapped to palette swatch centres (no bleeding), scaled 4x.
- **Market stall:** the owner's own Blender model, textured (pine beams, plywood, roof felt with the repeat broken up,
  peeling posters), 1 m = 3.57 studs.

### 3.4 Audio and VFX

- Sounds come from the packs in `assets/sound effects` (JDSherbert UI SFX, a free gore foley pack, Damage Grunt
  (Male), Fantasy Arena SFX). The old constant wind loop was removed on purpose; the stack brings wind back as a
  speed-driven loop (silent standing still, roaring at top speed).
- **[stack] Recorded sounds:** the owner's recordings are split into named clips by the SFX workflow
  (`sfx/` in the project folder: drop recordings in `sfx/inbox`, `sfx_split.py` cuts at silences and names clips,
  `sfx/INDEX.md` lists every clip), then packed into **sound sheets** (`tools/sfx_sheet.py`) and played by region.
  Generated sounds (bass impacts, coins, chimes, risers, muffled boom, concussion ring) come from `tools/sfx_synth.py`.
- **[stack] What plays:** pedalling loop and freewheel ticking that follow speed; tyre pop on jumps; soft / normal /
  heavy landings plus a surface layer; body slams plus a hit for the surface (metal, wood, glass, dirt, hard); a bass
  thump scaled by the hit; bone breaks always high-pitched, flat and loud in their own sound group, with a crunch on
  top at high speed; trick swishes and clunks, flip whooshes, spin whooshes for a spinning ragdoll; bike wreck clatter;
  slow-mo whoosh and muffled boom; coins, chime and shimmer on cash out. Roblox's default character sounds are removed.
- **Trick reward sound:** every trick that scores plays one shared reward sound (`TrickLanded`, our own bright
  metallic 'ting' from `tools/sfx_synth.py` `trick_landed`), flat, the same pitch every time (`PitchStep` can raise it per trick).
  Grabs and the wheelie reward once per hold (`Config/BikeAudio` `TrickReward`, `Feedback/Feedback` `rewardTrick`).
- **Surfaces [stack]:** every prop says what it's made of (`Surface` attribute, else name keywords, else material,
  else `hard`), registry in `Config/Surfaces`.
- VFX are placeholder particle presets until custom VFX are made.

---

## 4. Traps and pitfalls

Things that have already cost time. Read before touching the area.

### 4.1 Process and tools

- **PR stacking.** Several PRs were stacked: #5 was built on #1–#4, and #9 targets #5's branch
  (`claude/project-thread-l4vu1q`), not `mvp`. Merge the base first; GitHub then retargets the child. All of #1–#9
  are now in `mvp` (PR #9 is still open on GitHub but its commit is already in `mvp`, so it can be closed).
  When stacking, say so in the PR body and name the merge order.
- **The current stack.** #13 → #14 → #15 → #16 → #17 each target the previous PR's branch, and #13 already contains
  #10 (merged in to put the crash bonus lines on the new receipt). Merge in that order; merging #13 also lands #10.
  #11 (low-poly source assets) and #12 (this doc) are separate and merge on their own. The Studio place already runs
  the stack's code, so `mvp` is behind the place until the stack merges.
- **Studio is the source of truth for anything not in `src/`.** Baked maps, the lobby, `ServerStorage.Assets`,
  MaterialVariants and place settings live only in the `.rbxl`. Save the place (Ctrl+S) after every change, and say
  which place version a PR was tested against.
- **Rojo can't be used from the Studio MCP** (Studio can't reach localhost there). Sync scripts with
  `tools/studio_patch.py` (builds Luau snippets from a git diff to paste through `execute_luau`) and check with
  `tools/checksums.py` against `tools/studio_checksums.luau` (run in Studio) that Studio matches the repo.
- **Merged is not live.** Nothing syncs `mvp` into the place by itself. A PR that says "not run in Studio" is not in
  the game until someone runs its `studio_patch.py` snippets and saves; on 2026-12-13 #23, #24 and #25 were merged
  but missing from the place, so the owner heard no trick sound and saw no receipt scroll. Before syncing, find the
  commit the place actually matches (it can be a PR branch, not `mvp`) and use that as `studio_patch.py`'s base-ref,
  so you only send what's missing and don't overwrite newer work that's in the place.
- **Squash-merging a PR built on another PR lands the whole stack.** #26 (trails) was branched off #22, the top of the
  #18 → #22 stack, so its squash brought all of #18–#22 into `mvp` as one commit, while those PRs still show as open.
  Commits pushed to a lower PR's branch after the next one branched off (the last 8 playtime rewards commits on #19)
  were left out until they were picked onto `mvp` separately. Branch new work off `mvp`, or say in the PR that it
  carries the stack.
- **Stop the playtest before syncing or saving.** Edits made during play are lost, and some steps (map rebuilds,
  z-fight passes) need edit mode.
- **Rebuilding a map wipes hand edits.** `WorldService` only builds maps that are missing, but any deliberate rebuild
  replaces `Workspace.World.<map>` entirely.
- **Uploading from Studio needs an approved folder.** Studio's Assistant Settings → MCP Permissions → approved upload
  directories must include the folder holding the files. The MCP's `upload_image` refuses other URLs (GitHub raw
  links are "not trusted"), so a cloud session needs a folder on the owner's PC to upload from.
- **The tutorial finds buttons by name.** `UI/Pointer` names: HUD plates `hud.maps` / `hud.upgrades`, window tabs
  `<window>.tab.<id>` (`Window.new{ pointer = ... }`), card buttons via Card's `pointer` field
  (`upgrades.bike.<id>`, `upgrades.bike.buy`, `maps.<id>.buy`, `maps.<id>.ride`). Moving a button is fine; renaming
  or removing one means updating `UI/TutorialPrompts` `target()`.
- **`studio_patch.py` doesn't delete.** A file removed or renamed in git stays in Studio until you destroy it by hand
  (this PR: `Client.UI.AbilitiesWindow`, `Server.Services.LaneService`, `Server.World.LaneBuilder`).
- **Asset moderation.** New sound and image uploads can stay silent / blank until Roblox finishes reviewing them
  (they usually still play for the owner in Studio).
- **Audio uploads are capped per month**, so short clips are packed into sound sheets (one upload each) and played with
  `Sound.PlaybackRegion` / `LoopRegion`. Regenerate `Config/SoundSheets` with `tools/sfx_sheet.py`; don't hand-edit
  offsets.
- **Studio playtests have no profile without API access**, and level-locked content (Space Station is level 40,
  crash effects level 8) can't be reached on a fresh profile. Use test mode, or step controllers from a script.
- **All five maps were rebuilt in the stack (#15)**, so any hand edits made to the old baked maps are gone.
- **Figma free plan has a monthly edit limit** for the connector. The GUI work hit it mid-way; the fallback was to
  draw the kits as SVG/PNG in code (`gui-kit-v3/source.zip`) and drag the SVGs into Figma. Moving the kit into Figma
  through the connector also needed `mcp.figma.com` allowed through the workspace network.
- **Blender files outside the repo.** The bike `.blend` (which also holds the market stall and the starter bike) and
  some exports live on the owner's PC under `Documents\Blender Exports and Saves\...`. The owner hand-fixed the
  low-poly young pine and mushrooms locally after PR #11, so the repo's FBXs for those two may be stale.
- **Low-poly orientation differs between Blender and Studio.** In Blender assets face −Y; in
  `ServerStorage.Assets.LowPoly` each Model faces **+Z**, pivots at its base centre and carries a `Size` attribute.
  The palette texture in Studio is `rbxassetid://92573730532180`.

### 4.2 Roblox engine

- **Slow game start.** With `StreamingEnabled = false` every client downloaded all maps (30k instances) and the
  Mountain's 55M terrain cells before playing. Streaming is now on (min radius 512, target 2048,
  `MinimumRadiusPause`). Because of it: `BikeService` calls `RequestStreamAroundAsync` at a ride start before placing
  the rider, and each bike is `PersistentPerPlayer` for its owner. Riders on far maps are not visible.
- **`LevelOfDetail` on baked maps must be `Disabled`.** `StreamingMesh` showed a grey stand-in for the map you're
  riding (a map is bigger than the streaming radius). Scripts can't set it (needs plugin capability), so it's set by
  hand on the baked maps.
- **Scripts can't set `Workspace.FallenPartsDestroyHeight`** (it's −2000 in the place).
- **Parts max out at 2048 studs**, so big shapes are tiled (`Build.tiled`).
- **`workspace.Gravity` is capped at 1000.** Gravity above that is added to the rider's own parts each physics step
  (`RobuxEffects`). Gravity is set on the client only.
- **MeshParts: 20,000-triangle limit.** Keep phone cost in mind too: the AFK fences were ~46k tris for 7 fences.
- **Uploaded images over 1024 px are shrunk**, which breaks 9-slice rects. Keep UI art ≤ 1024 px, or recompute
  `SliceCenter` for the shrunk size.
- **Back faces are culled.** Inside-out normals look hollow in Roblox (the BMX tyres did). Flip normals in Blender
  and re-bake before export.
- **Z-fighting.** Coplanar overlapping faces flicker, worst on textured materials. `World/ZFight` fixes block/wedge
  parts after every build but skips MeshParts. For meshes, offset the faces in Blender. Depth precision drops with
  distance, so tiny offsets (like windows, frames and sills sitting a hair off a wall) can still flicker far away:
  give them a real gap (several hundredths of a stud or more) or cut the wall behind them. The low-poly building windows
  had this; the fix is commit `316a87a` on PR #11 (check the uploaded `LP_Buildings` model includes it).
- **Alpha textures fringe dark** unless the see-through pixels are filled with nearby colour. Posters need
  `SurfaceAppearance.AlphaMode = Transparency`.
- **Pivots while streamed out:** models with no PrimaryPart keep a correct `WorldPivot` even when parts stream out
  (cars rely on this).
- **DataStore in Studio** fails until Game Settings → Security → Enable Studio Access to API Services is on.
  `DataService` stops retrying on that error and never saves over real data after a failed load. Leaderboards fall
  back to ranking players in the server.
- **No global time scale.** Slow motion scales the rider's own assemblies' velocities and gravity by scale²
  (client-side, ragdoll only, since ground riding sets velocity directly). Anything that reads speeds while slowed must
  divide by `State.timeScale`, or damage, rest detection and money will be wrong.
- **FOV is capped at 120** by Roblox; the dramatic FOV clamps to 20–120.
- **Lighting changed on a client stays on that client**, which is how per-map skies work. Don't set map lighting on
  the server.
- **Default character sounds** (`RbxCharacterSounds`) play footstep and falling-wind loops based on the humanoid state,
  so they played while sitting still on the bike. An empty override in `src/overrides` replaces them (Rojo maps it into
  `StarterPlayerScripts`), and `Feedback/Wind` removes them as a backup.
- **Sounds start ~0.3 s late the first time.** `Sfx.preload()` keeps one silent loaded Sound per id so new sounds
  start within a frame or two.
- **Sound groups crowd out important sounds.** Breaks used to share the injury group with thuds and groans and got
  skipped; give must-hear sounds their own group and play them flat (not from a part) so distance doesn't quieten them.
- **Robux prices can't change in-game.** Each product's price is fixed on the Creator Dashboard, so "random discount"
  deals were dropped.
- **Saira isn't a Roblox font**, and custom font files can't be uploaded. Use TitilliumWeb (§3.2).

### 4.3 Game code

- **Scriptable camera kills the default right-click orbit.** `CameraController` is Scriptable whenever there's a
  rider, so look-around is reimplemented there (hold RMB).
- **Camera stuck on the old body after a respawn** (e.g. falling off the lobby) was fixed; any new respawn path must
  re-target the camera on `CharacterAdded`.
- **Quick respawns and stale bikes.** Buying several things in a row respawns the rider each time. An older spawn
  could destroy the newer bike, or the client waited forever on a destroyed bike. Both sides check the bike still
  belongs to the live character (`isCurrent` in `BikeController.attach`). Keep that check in any new async spawn code.
- **R6 and R15.** Poses use R15 joint names; `Joints.find` maps them to R6 (`LeftHip` → `Left Hip`,
  `Waist` → `RootJoint`). R6 joint frames are turned 90°, so poses are applied in the parent part's space. R6 has no
  knees or elbows, so those angles fold into hips/shoulders and limbs are swung at the pedals and grips (R6 feet drift
  about ±0.45 studs round the stroke). Rigs can be **AnimationConstraint** (Avatar Joint Upgrade, default for new
  places) or **Motor6D**; `Joints` and `Ragdoll` handle both. Test every rider change on R6 and R15.
- **IKControl stops short** on R15 legs (0.3–0.5 studs off the pedal). Legs are solved analytically as two bones
  in `RiderPose`, and the pedal target comes from the Crank motor's live `Transform` so feet don't lag a frame.
- **Steering axis through the angled head tube.** The BMX head tube leans 11.4° back. `Whip` and `Bars` Motor6Ds
  must have their Y axis on that direction (Roblox space `(0, 0.980, 0.198)`, from the `Steer` attachment), because
  barspins set `Transform = CFrame.Angles(0, a, 0)`. The **front wheel must hang on BarsRoot** (`FrontOnBars`), not
  the frame, or it won't steer or barspin with the forks.
- **Wheel spin uses the bike's `WheelRadius` attribute**, not a constant. Change `Bike.WheelRadius` and re-run
  `tools/bike_template.luau`, and check seat fit, grips and pedals still line up.
- **Only the chassis has mass and collision while riding.** Visual parts are massless and non-colliding.
  `BikeWreck.loosen` swaps that after a bail; call it on both client (owner, instant) and server.
- **Landing bounce** reads velocity from the frame *before* touchdown and a share of the fall speed, otherwise slope
  landings don't bounce and fast falls sink into the deck.
- **Fast hits bounce away within one frame.** Hit detection reach grows with part speed. The per-run hurt cap is 400.
- **Keys by place.** Space only ever jumps (Hop, everywhere); left click is Bail on the maps and is unbound in the
  lobby, so clicks there go to the world as usual. A click on an on-screen button stays with the button (Roblox hands
  GUI clicks to the GUI before `ContextActionService`). Keys that double up (`airOnly`, e.g. T) are taken only in
  the air. Bind per location rule, not globally.
- **Menus vs riding.** Starting to ride closes menus; any menu opening closes the offer popup (`Window.Opened`); arriving
  in the lobby closes everything (`Window.AllClosed`). "Press W to ride" sits on its own layer above menus.
- **Loadout changes respawn the rider** on the ramp while still Riding (fresh bike with the new gear).
- **Props on slopes** clip through the ground unless they sit on a level deck or pad (`Dress.pad` / `Dress.onPad`).
- **Surface lookup order matters:** `Logic/Surface` checks `Surface` attributes all the way up the ancestry before
  any name keyword, so a wooden fence's `Rail` part doesn't read as metal.
- **Booster rotors are client-only.** `BoosterSpin` sets `Motor6D.Transform` every frame so nothing replicates.
  Other riders' boost state isn't sent to clients, so their boosters only idle and windmill.
- **The server never trusts client numbers.** Tricks are re-validated, speeds clamped (`Bike.MaxSpeed × 2/×4`),
  impact batches capped at 40, and money only changes on the server.

---

## 5. Workflow: repo, Studio, Blender, Figma

- **Branches.** `mvp` is the default and integration branch. Work happens on `claude/project-thread-*` branches with a
  PR into `mvp` (or onto another PR's branch when stacked; see §4.1).
- **Rojo layout** (`default.project.json`): `src/shared` → `ReplicatedStorage.Shared`, `src/server` →
  `ServerScriptService.Server`, `src/client` → `StarterPlayer.StarterPlayerScripts.Client`, and [stack]
  `src/overrides/RbxCharacterSounds.client.luau` → `StarterPlayerScripts.RbxCharacterSounds`.
- **Studio:** the owner's Ragdoll Biker place is reached through the Roblox Studio MCP on their PC. Sync with
  `tools/studio_patch.py`, verify with `tools/checksums.py`, playtest, stop, save, note the place version in the PR.
- **Place settings the code relies on:** `FallenPartsDestroyHeight = -2000`, mouse lock off, `StreamingEnabled = true`
  (512 / 2048 / MinimumRadiusPause), baked map models `LevelOfDetail = Disabled`, Studio API access on for saves.
- **Blender:** reached through the Blender MCP addon. Props are built by scripts in `tools/*_blender.py` (shared
  helpers in `tools/blender_props_lib.py`; low-poly pack in `tools/lowpoly_pack/`). Bake per prop, export FBX/GLB,
  upload in Studio, then record the asset ids in the folder's README.
- **Figma:** the GUI pack file is "Ragdoll Biker GUI Pack" (menu kit v3 on its own page). Watch the free-plan edit
  limit (§4.1).
- **Project folder** (shared with the Claude project, not in git): kit sources (`gui-kit/`, `gui-kit-v3/`),
  `bmx_bike/`, `afk_skatepark/`, `market_stall/`, `lowpoly_pack/`, `superlowpolycars/`, reference screenshots.

---

## 6. API reference

Code rules (from the owner, keep them):

- Numbers and text live in `Config/`. Logic never hardcodes prices, stats or strings.
- Single-purpose functions and reusable services (Sfx, Vfx, Localize, UiKit). Don't wire effects into gameplay classes.
- Gameplay code fires `State` events. Sounds, particles and shake happen only in `Feedback/Feedback.luau`.
- `Logic/` is pure and shared, so client previews and server results agree.
- Money changes only on the server.

### 6.1 Startup order

**Server** (`src/server/Main.server.luau`): `WorldService, DataService, ShopService, MonetizationService,
LocationService, BikeService, RunTracker, ObbyService, AfkService, LeaderboardService`. Each module's `start()` is
called in that order.

**Client** (`src/client/Main.client.luau`): `Localize.init()`, then controllers `Input, BikeController,
TrickController, RagdollController, DamageDetector, GearController, HazardController, CameraController,
RobuxEffects` (the stack adds `WreckDetector` after `DamageDetector`, and `SlowMo, MapAmbience, SpaceHazards,
BoosterSpin` at the end), then `Feedback.start()`, then windows (`upgrades, store, settings, garage`), `Hud.create(windows)`,
`PayoutSheet`, `OfferPopup`, `GravitySlider`, `ShopPrompts.start(windows)`, and last `Session.start()`.

### 6.2 Remotes

Declared in `Config/Remotes`; `Net.luau` creates them on the server (`ReplicatedStorage.Shared.Remotes`) and finds
them on the client. Use `Net.event(name)` / `Net.func(name)`.

| Remote | Type | Direction | Args → returns | Handler |
|---|---|---|---|---|
| `ProfileChanged` | event | S→C | `(profile)` full snapshot | `Session` → `State.setProfile` |
| `Notify` | event | S→C | `(textKey, ...args)` | `Session` → `State.Notify` |
| `LuckyHit` | event | S→C | `(luckyId, nameKey, extraMoney)` | `Session` → `State.LuckyHit` |
| `PayoutReady` | event | S→C | `(sheet)` (§6.6) | `Session` → `State.Payout` |
| `Status` **[stack]** | event | S→C | `("concussion")` or `("limb", limbId)` | `Session` → `State.Status` |
| `Bail` | event | C→S | `(trickIds, maxSpeed)` | `RunTracker.onBail` |
| `Impacts` | event | C→S | `({ {part, speed, kind, before, after} }, ≤40 per batch)` kind = nil, `"contact"`, `"blast"`; `before`/`after` = part speed either side of the hit [stack] | `RunTracker.onImpacts` |
| `RunFinished` | event | C→S | `(ragdollTrickIds)` | `RunTracker.finish` |
| `BombUsed` | event | C→S | `()` | `GearService.useBomb` |
| `GetProfile` | func | C→S | `() → profile` (waits for load) | `DataService.waitFor` |
| `Purchase` | func | C→S | `(kind, id?) → ok, noteKey` kinds: `bike, biker, charge, ramp, paints, trails, boosters, exploders, map` | `ShopService` |
| `Equip` | func | C→S | `(kind, id) → ok` (toggles; boosters/exploders can unequip) | `ShopService` |
| `SelectMap` | func | C→S | `(mapId) → ok` | `ShopService` |
| `SetSetting` | func | C→S | `(key, value) → ok` (type-checked against the template; gravity clamped) | `ShopService` |
| `CashOut` | func | C→S | `() → ok, total` (then respawns) | `RunTracker` |
| `PromptRobux` | func | C→S | `(storeItemId) → ok, noteKey` | `MonetizationService` |
| `TogglePass` | func | C→S | `(passId) → ok` | `MonetizationService` |
| `Travel` | func | C→S | `("Lobby" \| "Ramp") → ok` (cooldown) | `LocationService` |

To add a remote: add the name to `Config/Remotes`, connect it in one server service, call it through `Net`.

### 6.3 Server services (`src/server/Services`)

| Module | Job | Public API |
|---|---|---|
| `WorldService` | collision groups `Riders` / `Slope`, LocalizationTable, builds missing maps and lobby into `Workspace.World`, lighting/atmosphere | `RIDERS_GROUP`, `SLOPE_GROUP`, `spawnCFrame(mapId, rampLevel, slot)`, `start()` |
| `DataService` | load (3 tries), reconcile with `ProfileTemplate`, autosave every 120 s, save on leave, push snapshots | `get(player)`, `update(player, fn(profile))` (mutate + push), `push(player)`, `waitFor(player)`, `Loaded` signal |
| `ShopService` | in-game money purchases, equip, select map, settings, test mode, spend tracking for lucky hits | `testing(player)`, `spentEnough(player)`, `resetSpending(player)`, `LoadoutChanged` signal |
| `MonetizationService` | Robux store (stub: grants only in test mode), pass toggles, 2x payout | `start()`; wire `MarketplaceService` here and end in `grant()` |
| `LocationService` | Lobby / Ramp location attribute, travel + respawn, ride start CFrame | `travel(player, location)`, `rideStart(player, profile, slot)`, `Moved` signal |
| `BikeService` | puts each character on a bike at its start, streams the area first, collision groups, detaches at bail | `get(player)`, `remove(player)`, `detach(player)` |
| `RunTracker` | server run per life, re-scores tricks and impacts, rolls lucky hits, builds the payout sheet, cash out, stats; [stack] decides concussions and limb pops and fires `Status` | `doublePayout(player)` |
| `GearService` | bomb belt on the rider's hips | `dress(character, profile)`, `useBomb(player)` |
| `ObbyService` | lobby obby finish reward, fall-off reset | `start()` |
| `AfkService` | AFK corner payouts | `start()` |
| `LeaderboardService` | OrderedDataStore per board, falls back to in-server ranking | `start()` |

### 6.4 World builders (`src/server/World`)

| Module | Job | Key functions |
|---|---|---|
| `MapBuilder` | whole map from a `Config/Maps` entry: mega ramp, kicker, landing (with dips), fences, props, path, decals, end wall, force-field box; runs `ZFight` | `build(def, parent, options)` (`options.skipTerrain`) |
| `TerrainBuilder` | Roblox terrain for maps with `terrain` (the Mountain), in row batches; [stack] rolling `surround` terrain round part runways and stream fill | `rows`, `build(def, g, parkLength, rowFrom, rowTo)`, `buildAll`, `buildSkirts`, `groundY`, [stack] `surroundRows`, `buildSurround`, `buildSurroundAll`, `fillStream` |
| `Maps/<Park, Streets, Mountain, Skate, Space>` **[stack]** | hand-laid dressing per map, chosen by `dress = "<Name>"` in `Config/Maps` | `build(def, g, model)` |
| `Dress` **[stack]** | placing low-poly assets on the map geometry | `clone`, `put`, `size`, `ground`, `normal`, `upright`, `flat`, `drop`, `pad`, `onPad`, `face`, `pick`, `yield` |
| `RampKit` | chipboard decks, barrier lines, curved kickers (maps and obby) | `wood`, `barrierLine`, `deck`, `kicker` |
| `Props` | part-built props and mesh props from `ServerStorage.Assets` | `mesh(def, rng)`, `car`, `tree`, `bench`, `launchRamp`, `grindRail`, … |
| `LobbyBuilder` | the lobby from `Config/Lobby` | `build(parent)`; leaves `Window`/`Tab` on stall prompts, `Board` on boards, `AfkZone` part, `ObbyLowestY`, `ObbyFinish` |
| `BikeBuilder` | BMX rig from `ServerStorage.Assets.Bike` (fallback: block bike), paint, booster, trail | `build(gear)` |
| `GearBuilder` | booster and bomb models from `Config/GearModels` | `booster(id, chassisCFrame, strutFrom, parent)`, `bomb(id, slotCFrame, parent)` |
| `ZFight` | pulls back one of each pair of coplanar overlapping faces (blocks/wedges only) | `fix(root, yield?) → count` |
| `Build` | tiny part helpers | `part`, `tiled` (splits >2048), `decor`, `tube`, `model`, `onSurface` |

**Bike rig** (chassis space, −Z forward):

```
Chassis (invisible physics root, the only massive/colliding part while ridden)
  Motor6D "Whip"  -> FrameRoot (frame, seat, rear wheel, booster)        tailwhip turns this about the head tube
    Motor6D "RearSpin" -> rear wheel
    Motor6D "Crank"    -> CrankRoot (sprocket, cranks, pedals; LeftPedal/RightPedal attachments)
  Motor6D "Bars"  -> BarsRoot (bars, forks; LeftGrip/RightGrip)           barspin turns this about the head tube
    Motor6D "FrontSpin" -> front wheel                                    (FrontOnBars = true on the mesh bike)
Chassis attachments: LeftFootDown / RightFootDown (stand pose)
Model attributes: WheelRadius, FrontOnBars, Wrecked (after BikeWreck.loosen)
```

### 6.5 Shared logic (`src/shared/Logic`)

| Module | Job | Key functions |
|---|---|---|
| `Progression` | all upgrade and economy maths | `upgradeCost(def, level)`, `statValue(set, def, level)`, `stats(profile, now)` (bike + biker + Robux effects), `effects(profile, now)`, `gravity`, `rampCost(level)`, `gearCost(kind, def, level)`, `boosterStats`, `exploderForce`, `charges`, `chargeCost`, `equippedBooster/Exploder`, `cosmetic(kind, id)`, `equippedCosmetic`, `storeItem(id)`, `powerupLeft`, `level(totalEarned) → level, into, need`, `map(id)`, `testMode(profile)` |
| `InjuryModel` | hits → bone damage → statuses, injuries, money (pure) | `new()`, `applyImpact(report, partName, speedChange, bonesPerHit, endless)`, `rollLucky(rawMph, record, spentEnough, rng)`, `applyLucky`, `summary(report, multiplier, mapMult)`, `mph`, `rawMph`, `severity`, `boneStatus`, `money`, `crashScale(since)`, `isCrash(reason)` |
| `TrickScore` | trick lookup and multiplier maths | `def(id)`, `newCombo()`, `award(combo, id, trickBonus, ragdoll)`, `multiplier(trickIds, trickBonus, ragdollIds)` |
| `MapGeometry` | ramp, kicker, landing (with dips), spawns (pure) | `def(id)`, `get(def)`, `landPoint(g, along)`, `landNormalAt`, `landSegments`, `startDistance(def, rampLevel)`, `spawnCFrame(def, rampLevel, hover, side)`, `floorY(def)` |
| `Location` | where a player is and the rules there | `of(player)`, `rules(location)`, `LOBBY`, `RAMP`, `ATTRIBUTE` |
| `Joints` | R6/R15 and Motor6D/AnimationConstraint joints | `find(character, r15Name)`, `all`, `byChild`, `isR6`, `usesConstraints`, `pose(joint, rotation)`, `restPoint` |
| `Ragdoll` | limp ragdoll for both rig styles | `setup(character)`, `enable(character, surface)`, `surface(stats)`, `drive(character, jointNames, on)`, `setVelocity`, `addVelocity`, `core(character)` |
| `RiderPose` | poses, hand/foot IK, seat fit | `apply(character, poseName)`, `track(character, weld, poseName, bars)`, `blend(character, poseName)`, `release(character)`, `seat(poseName, fit)` |
| `BikeWreck` | turns the empty bike into a tumbling physics object | `loosen(bike)` (safe to call twice, both sides) |
| `Ground` | what raycasts treat as ground (`workspace.World` + terrain) | `instances()` |
| `ImpactRules` **[stack]** | concussion and limb-pop rules and bonuses (pure; server decides) | `unlocked(profile, effect)`, `isConcussion(partName, rawMph, recordMph, before, after)`, `limbOf`, `limb`, `canPopLimb`, `popLimb(character, id)`, `bonuses(concussed, limbsLost)`, `topSpeed`, `speedLineStrength` |
| `Surface` **[stack]** | what a hit instance is made of, for sounds | `kind(instance, material)`, `sounds(instance, material)` |
| `SpaceTube` **[stack]** | Space Station tube shape and tube coordinates (shared by builder and hazards) | `middle`, `height`, `corners`, `halfWidth(tube, y)`, `frame(g, along)`, `toTube`, `junctions`, `hub`, `laserTurn(tube, i, now)` |

### 6.6 Data shapes

**Profile** (`Config/ProfileTemplate`, saved in DataStore `RagdollBiker_v1`, key `u_<userId>`; new fields are filled in
from the template on load, so add fields there):

```
money, totalEarned, rampLevel
bike   = { handles, frame, pedals, sprocket, wheels, seat }        -- levels
items  = { owned = {id -> level}, equipped = {id -> true} (one), bones = {id -> bones broken worn} }
abilities = { owned = {id -> true} (bought before level unlocks), bike = {3 ids}, ragdoll = {3 ids} }
trickUses = {id -> uses}                                         -- trick levels
boosters  = { owned = {id -> level}, equipped = id | "" }
exploders = { owned = {id -> level}, charges = {id -> bombs}, equipped }
maps   = { owned = {id -> true}, selected = id }
paints = { owned, equipped }   trails = { owned, equipped }
passes = {id -> on}            powerups = {id -> os.time() expiry}
settings = { sfx, vfx, injuryFx, testMode, gravity }
stats = { totalRuns, totalDistance, totalBones, totalEarned, highestSpeed, furthestFall, recordImpact,
          recordBones, recordInjuries, totalMultiplier, bestMultiplier, totalTricks, bestTricks }
```

**Payout sheet** (`RunTracker.buildSheet`, sent with `PayoutReady`): `bones` (per-bone damage), `injuries`
(`{id, count}` in order), `bill`, `impactMoney`, `luckyMoney`, `lucky`, `multiplier`, `mapMult`, `moneyMult`, `total`,
`bonesHurt`, `statuses`, `injuryCount`, `tricks`, `maxSpeed`, `distance`, `fall`, `doubled`, and [stack] `bonuses`
(`{id, mult, count}` for concussion and limb pops).

**Stats** (`Progression.stats`): bike stats (`trickSpeed, spinSpeed, jumpHeight, cycleSpeed, trickBonus, bailForce`),
biker stats (`airControl, slide, bounce, trickMult, bonesPerHit`, `glide` = the Cardboard Wings level while worn), Robux effects (`payoutMult, endlessBones, gravityControl,
gravity, speedMult, trickSpeedMult, endlessBoost, freeShopping`).

### 6.7 Client (`src/client`)

**`State`** is the client event hub. Fields: `phase`, `profile`, `stats`, `gravity`, `character`, `run`
(`tricks, ragdollTricks, combo, multiplier, maxSpeed, trickBusy, report`). Functions: `setPhase`, `location()`,
`rules()`, `isRiding()`, `refreshStats()`, `setProfile()`, `resetRun()`.
[stack] adds fields `mapGravity`, `timeScale` (divide speeds by it), `run.posed`, `run.posedSpin`, and
`recordSpeed()`.

Signals: `PhaseChanged(phase, prev)`, `ProfileChanged(profile)`, `StatsChanged(stats)`, `RunReset`, `Launched`,
`Landed(impactSpeed)`, `Trick(def, bonus, multiplier)`, `RequestBail(reason, extraVelocity?)`, `Bailed(reason)`,
`Impact(part, speedChange, result, kind)`, `Exploded(position, force)`, `BoostChanged(boosting, fuel)`,
`LuckyHit(def, nameKey, extra)`, `Payout(sheet)`, `CashedOut(total)`, `Notify(key, ...)`.
[stack] changes `Launched(how)` (`"hop"`, `"kicker"`, `"edge"`), `Landed(impactSpeed, instance, material)` and
`Impact(..., surface)`, and adds `TrickStarted(def, ragdoll)`, `PosedTurn(axis, core)`, `Status(id, ...)`,
`TimeScaleChanged(scale, prev)`, `SlowMo(on)`, `SlowMoHit(part)`, `BikeHit(part, speedChange, surface)`.

| Controller | Job | Public API |
|---|---|---|
| `Input` | actions from `Config/Controls` (keys, pad, touch buttons) bound per location rule | `move() → Vector3`, `isDown(name)`, `device()`, `setRules(rules)` |
| `BikeController` | riding, hop, air spin, landing, crash | `attach(bike, isCurrent)`, `release()`, `chassis()`, `joint(name)`, `speed()`, `standing()` |
| `TrickController` | detects flips, moves, grabs; picks the pose | `start()` (sets player attribute `RunTricks`) |
| `RagdollController` | bail, glide steering, rest detection | `bail(reason, extraVelocity?)`, `character()` |
| `DamageDetector` | hits, contact, blasts → `State.Impact` + batched `Impacts` | `reset()` |
| `GearController` | boost fuel, bombs | `bombsLeft()` |
| `HazardController` | tagged hazards (`Hazard` tag) blow up on touch | `start()` |
| `Blast` | throws the rider (exploders and hazards) | `launch(origin, force, direction)` |
| `CameraController` | chase cam, look-around, shake | `shake(amount)` |
| `RobuxEffects` | client gravity (incl. >1000), power-up expiry refresh | `start()` |
| `Session` | profile sync, remotes in, travel, cash out | `travel(location)`, `cashOut()` |
| `WreckDetector` **[stack]** | the empty bike hitting the world → `State.BikeHit` | `start()` |
| `SlowMo` **[stack]** | slow-motion impacts | `active()`, `start()` |
| `MapAmbience` **[stack]** | per-map sky, lighting and gravity on this client | `start()` |
| `SpaceHazards` **[stack]** | Space Station asteroids, ships, lasers (client-side) | `start()` |
| `BoosterSpin` **[stack]** | booster rotor animation (`BoosterRotor` / `BoosterGlow` tags) | `start()` |
| `OwnRamp` | builds this player's own lane where they ride (`Workspace.World.OwnLane`) | `ensure()`, `current() → lane, def, rampLevel` |
| `RampGuard` | puts a rider back at their start if they ride up their ramp | `start()` |
| `GhostRiders` | other riders on their ramps look like force-field ghosts | `start()` |
| `BailButton` | the Bail key: bail, boosted by a bomb with an exploder, then more bombs | `press()`, `booms()` |
| `Tutorial` | the tutorial's steps (`State.TutorialStep`) | `step()`, `finish()` (Skip) |

[stack] also adds `BikeController.trueSpeed()` (real distance moved per frame, slow-mo taken out; used by the HUD),
`groundSpeed()`, `pedalling()`, `RagdollController.inAir()`, `CameraController.speed()` and `setWave(weight)`.

`Feedback/Feedback` listens to `State` and plays `Sfx`, `Vfx`, shake and `ScreenFlash.flash(preset)`. [stack] adds
`Feedback/BikeAudio` (bike loops), `Concussion`, `SpeedLines`, `SpinWhoosh` and `Wind`, each with `start()`.

**UI** (`src/client/UI`): `UiKit` (building blocks), `Window` (modal with tabs; `Window.new`, `:open`, `:openTab`,
`:close`, `:toggle`, `Window.closeAll`, signals `Opened` / `AllClosed`), `Card` (menu row), `Shop` (`buy`, `equip`,
`priceButton`), `Hud`, `PayoutSheet`, `Skeleton`, `OfferPopup`, `UpgradesWindow` (tabs Ramp, Bike, Biker,
Boosters, Exploders, Tricks), `MapsWindow`, `TricksTab` (the Tricks tab's renderer), `Pointer` (the tutorial's
arrow: `register(name, button)`, `alias`, `point(name?)`, `create()`), `TutorialPrompts`, `StoreWindow`,
`GarageWindow`, `SettingsWindow`, `GravitySlider`, `ShopPrompts`, `Minimap` (the run's progress, drawn bottom to top:
start at the bottom, landing at the top). `Card` button specs take `pointer = name`. The Ramp, Bike and Biker tabs
use `UpgradeRow.new(parent, spec)` instead of `Card` (picture tile, name, what it does, extra lines, 5 level pips,
stat now > next, flag buttons, which also take `pointer`); `UpgradeThumb.new(kind, id)` draws a Ramp or Bike row's
picture (a ViewportFrame of the player's own bike parts, or a little model; `Config/UpgradeThumbs`) and
`UpgradeStats` gives the stat line from each upgrade's `statKey`.
In PR #10, `UiKit` adds the kit pieces: `image`, `sliced`, `panel`, `plate`, `row`, `ribbon`, `tab` /
`setTabActive`, `button` (flag), `menuButton`, `closeButton`, `caption`, `fit`.

### 6.8 Shared services and utilities

| Module | API | Notes |
|---|---|---|
| `Services/Sfx` | `play(name, parent?)`, `loop(name, parent?) → :set(playing, speed?) / :destroy()`; [stack] `play(name, parent?, {volume, pitch}) → Sound?`, `loop:set(playing, speed?, volume?, pitch?)`, `has(name)`, `preload()`, `fadeOut(sound, seconds)` | names from `Config/Sounds`; empty ids play nothing; [stack] hooks can mix `ids` and sheet `clips` |
| `Services/Vfx` | `burst(name, position, scale?)`, `attach(name, parent) → :set(on) / :destroy()` | presets in `Config/VfxPresets` |
| `Services/Localize` | `init()`, `get(key, ...)`, `publishTable()` | `{1}`, `{2}` placeholders; builds a LocalizationTable from `Config/Text` |
| `Util/Signal` | `new()`, `:Connect`, `:Once`, `:Fire` | |
| `Util/Format` | `number`, `money`, `mult` | |
| `Net` | `event(name)`, `func(name)` | |

### 6.9 Config files (`src/shared/Config`)

| File | Holds |
|---|---|
| `Bike` | handling, hop, landing bounce, stand pose, wreck physics, glide (ragdoll control), rest, base stats |
| `BikeUpgrades`, `BikerUpgrades` | upgrade lists (stat, per level, max, cost curve, `statKey` for the row's stat text) |
| `UpgradeThumbs` | Ramp and Bike upgrade rows' colours and pictures (bike part names, or shapes for a little model) |
| `Boosters`, `Exploders` | gear lists, prices, upgrade curves, bomb charges |
| `Ramp`, `Economy` | ramp start levels; levels, payout cap, autosave, DataStore name, 2x price, test mode access |
| `Maps`, `MegaRamp`, `MeshProps`, `Decals`, `Environment`, `Hazards` | map geometry and dressing |
| `Lobby` | deck, stalls, boards, AFK corner, obby |
| `Tricks`, `Poses`, `Controls` | tricks and bonuses, rider poses, input actions |
| `Injuries`, `Bones` | damage tuning, statuses, lucky hits, medical injuries; the 206 bones |
| `Store`, `Cosmetics`, `StatsList`, `ProfileTemplate` | Robux catalogue, paints and trails, stats list, save shape |
| `Text` | every player-facing string |
| `Palette`, `Theme`, `UiAssets` | colours, fonts and sizes, uploaded UI image ids |
| `Sounds`, `VfxPresets`, `Flashes`, `GearModels` | audio hooks, particles, screen flashes, booster/bomb shapes |
| `Remotes` | remote names |
| `ImpactFx` **[stack]** | FOV, speed lines, slow-mo, concussion, limb pops, wind, bass, spin whoosh tuning and unlock levels |
| `SoundSheets` **[stack]** | clip offsets in the uploaded sound sheets (generated by `tools/sfx_sheet.py`) |
| `Surfaces`, `BreakSounds`, `BikeAudio` **[stack]** | surface kinds and their sounds, break sounds by body area, bike loop tuning |
| `MapLighting` **[stack]** | per-map sky, lighting, atmosphere, clouds, post effects, gravity, backdrop |
| `XrayArt` **[PR #10]** | generated x-ray bone layout (don't hand-edit; run `tools/xray/build_xray.js`) |

### 6.10 Attributes and tags in use

| Name | On | Meaning |
|---|---|---|
| `Location` | Player | `"Lobby"` or `"Ramp"` (server sets) |
| `RunPhase`, `RunTricks`, `BailReason` | Player | client state for tools and tests |
| `CollisionGroup` | rider parts | current group, for parts added later |
| `Ragdolled`, `RagdollReady` | Character | ragdoll on / sockets set up |
| `WheelRadius`, `FrontOnBars`, `Wrecked` | bike Model | see §6.4 |
| `Launch` | Part | the bike flies off it (kickers, launch ramps) |
| `Hazard`, `HazardRadius`, `Variant` | hazard Model (tag `Hazard`) | hazard kind, trigger radius, car variant |
| `Window`, `Tab` | stall ProximityPrompt | which menu to open |
| `Board` | leaderboard frame | board id |
| `ObbyLowestY` | lobby Model | fall-off height |
| `Flame` | booster root | VFX preset for the exhaust |
| `Disabled` | UI button | greyed out, plays the error sound |
| `Surface` **[stack]** | prop Model or Part | `metal`, `wood`, `dirt`, `glass`, `hard`… for impact sounds |
| `Size` **[stack]** | `ServerStorage.Assets.LowPoly` Models | the asset's size in studs |
| tags `BoosterRotor`, `BoosterGlow` **[stack]** | booster parts | animated by `BoosterSpin` |

### 6.11 Tools (`tools/`)

| Tool | Runs in | Does |
|---|---|---|
| `studio_patch.py` | Python | Luau snippets that bring Studio scripts from a base commit to the working tree |
| `checksums.py` | Python | checksum per script, to compare with Studio |
| `studio_checksums.luau` | Studio (`execute_luau`) | the same checksums read from the place, sorted, to `diff` against `checksums.py` |
| `bike_template.luau` | Studio (edit mode) | builds `ServerStorage.Assets.Bike` from the BMX model assets |
| `cars_glb.py` | Python (no Blender) | merges SuperLowPolyCars into one `.glb` |
| `*_props_blender.py`, `blender_props_lib.py` | Blender | park, skate, wall, ramp, lobby, mountain, grass props |
| `park_textures.py`, `skate_textures.py` | Python | painted source textures, graffiti |
| `lowpoly_pack/` **[PR #11]** | Blender | the 118-asset low-poly pack (`build_pack.py`, one function per asset) |
| `xray/build_xray.js` **[PR #10]** | Node | x-ray film, bone sprite sheet, `Config/XrayArt` |
| `sfx_sheet.py`, `sfx_sheets/` **[stack]** | Python | packs clips into sound sheets and writes `Config/SoundSheets` |
| `sfx_synth.py` **[stack]** | Python | generated sounds (bass impacts, coins, chimes, risers) and `muffle` |
| `sfx/tools/sfx_split.py` (project folder) | Python | splits recordings into named clips at silences |

---

## 7. Assets and ids

`ServerStorage.Assets` folders: `Bike`, `Cars`, `Lobby` (`MarketStall`, `AfkSkatepark`, `BoardFrame`), `Park`,
`Skate`, `Walls`, `Ramp` (`RampBarrier`), `Mountain`, and [stack] `LowPoly` (118 Models) and `SpaceTube`;
`ReplicatedStorage.SpaceKit` holds the client-side asteroids, ship and laser blade. `MaterialService.Chipboard` is the ramp MaterialVariant.
Baked maps: `Workspace.World.<mapId>` and `Workspace.World.Lobby`.

| Asset | Id | Notes |
|---|---|---|
| BMX (baked, classic paint) | 114250752689287 | `assets/models/bmx/README.md` |
| BMX (white paint, for tints) | 82969279611374 | |
| SuperLowPolyCars `.glb` | 83500622778156 | palette TextureID 119449447630634 |
| Market stall | 92442242039796 | 1 m = 3.57 studs |
| Lobby props (`LobbyProps.fbx`) | 80335186748838 | |
| Park props | 94644543724985 | per-prop maps in `assets/models/park/README.md` |
| Ramp barrier mesh | 136949180967727 | chipboard maps in `assets/models/ramp/README.md` |
| UI images | see `Config/UiAssets` | 47 uploaded for the kits (PR #10) |
| Sounds | see `Config/Sounds` | |
| Low-poly pack (stack) | 80469002207654 (nature/water), 113172075852312 (buildings), 73343082483451 (street) | palette TextureID 92573730532180 |
| Space tube kit (stack) | 125822395459006 | `assets/models/space_tube/README.md` |
| Sound sheets (stack) | 112691613641100, 123052181798334, 92268819659918, 95230860297714, 75308733851124 (`sfx_gen`) | `Config/SoundSheets` |
| Concussion ring / muffled slow-mo boom (stack) | 101422431566945 / 106824763869727 | |

Each asset folder under `assets/models/` has a README with its texture ids. Add new ids there and in this table.
The Studio place was at version 153 after PR #16, 215 after #26, and 216 after #23, #24 and #25 were synced
(2026-12-13; all 203 scripts and the `RbxCharacterSounds` override match `mvp`).

---

## 8. Open work and backlog

As of 2026-12-01. Move items to §2 when they ship.

**Open PRs** (merge order)
- #10 Both UI kits. Included in #13, so merging #13 lands it too.
- #13 → #14 → #15 → #16 → #17: impact effects, recorded SFX and ragdoll poses, map rebuilds and lighting, space tube,
  booster animation. Each targets the one before; GitHub retargets the next to `mvp` as each merges.
- #11 Low-poly pack source assets (with the window z-fight fix). Independent.
- #12 This handoff doc. Independent.
- #9 Textured BMX: already in `mvp`, can be closed.

**Known issues / not yet tested**
- Repo FBXs for the low-poly young pine and mushrooms may not include the owner's local fixes, and the Studio
  `LP_Buildings` upload should be checked for the window fix.
- Boosters' live fill on the new HUD meter wasn't tested (test account owned no booster).
- Slow motion hasn't been seen to trigger in a real playtest yet.
- Nobody has done a full ride through the Space Station (level 40 lock).
- Grinding isn't implemented (rails and boxes are just obstacles).
- The big turbine booster can block the chase camera's view of the rider (asked, not decided).
- The gold MAPS plate (`assets/ui/v3/menu_gold.png`) and map icon (`icon_map.png`) aren't uploaded yet: the MAPS
  plate shows blue with no icon until their ids go in `Config/UiAssets` (`V3.menu.gold`, `V3.icons.map`).
  `tools/make_map_art.py` redraws them.
- Hard landings: Seat `landLimit` values are set from measured clean landings but not from long play; ghosts haven't
  been checked with two players.

**In progress**
- Busted starter BMX: modelled and textured in Blender (`bmx_bike/starter/`); still to upload, add to
  `tools/bike_template.luau`, and wire in as the new players' bike.

**Planned / requested, not started**
- Lobby redesign with VFX glow areas, particles and text.
- A Power Ups stall for premium items, and server-wide power-ups (2x cash, double gravity, half gravity, 5x trick speed).
- Custom VFX to replace the placeholder particles.
- Remaining SFX: UI hover, multiplier count (big / medium / small), upgrade, Robux and new-gear purchase sounds.
- Wire real Robux: create passes and products on the Creator Dashboard, fill `gamePassId` / `productId` in
  `Config/Store`, and process receipts in `MonetizationService`.
- Settings: control rebinding and per-device layout changers.

---

## 9. Change log

| Date | Change | By |
|---|---|---|
| 2026-12-01 | First version: design, features, style, pitfalls, workflow, API, assets, backlog | handoff thread |
| 2026-12-05 | Added the PR #13–#17 stack (impact effects, recorded SFX, ragdoll poses, 360s, map rebuilds, per-map lighting, space tube, booster animation), the starter bike, new pitfalls, API entries and asset ids; window z-fight marked fixed in #11 | handoff thread |
| 2026-12-07 | Private centred ramps with ghost riders and a climb-back guard; bail and bombs on one key; six bike repairs out of 5 and every upgrade capped at 5; MAPS plate and window; Tricks moved into Upgrades; Home Street and the arrow-led tutorial; Hill & Park costs what's left; Ramp and Bike upgrades in the Biker row look (picture, level pips, stat now > next), bike repairs always say what they do; minimap runs bottom to top | ramp and tutorial thread |
| 2026-12-08 | Seat about three times stronger (260 at level 0, clean landings no longer crash); landing tail first rides away backwards; limb hit flash fades in, holds and fades out over 0.3 s instead of staying red; Space is jump only (now on the maps too) and left click / R1 bails and booms; the crash hit itself does 75% less damage; bailed-out flips (Tuck Flip, Jesus Flip) score 6x | ramp and tutorial thread |
| 2026-12-08 | Tricks unlock by player level (no price) and score more the later they unlock; trick levels from uses (+20% score a level); biker items bought once, levelled by bones broken while worn, one worn at a time; Cardboard Wings glide; XP bar under the level badge; concussions about 5x as often (within 25% of the record hit) | ramp and tutorial thread |
| 2026-12-13 | Trick reward sound (§5 audio): one shared sound for every trick | trick sound thread |
| 2026-12-13 | §4.1: "merged is not live" and "squash-merging a stacked PR" pitfalls; `tools/studio_checksums.luau`; place version 216 has #23–#26 and the latest playtime rewards, and so does `mvp` | Studio sync thread |
