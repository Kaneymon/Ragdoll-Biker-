# Ragdoll Biker: handoff

The one document to read before working on Ragdoll Biker. It covers the game design, the look we've settled on, the
traps we've already hit, what's built, and a map of the code (the API section).

**Last updated:** 2026-12-01 · **Matches:** `mvp` at `b0e5d7e`, plus open PRs #10 (UI kits) and #11 (low-poly pack)

> **Keeping this up to date**
> - Change it in the same PR as the work it describes. A feature PR that adds a remote, a service, a config file
>   or a new pitfall should also edit the matching section here.
> - Each section has a stable number (§1 to §9). Link to them from PRs and threads (`HANDOFF.md §6.3`).
> - Status tags: **[live]** = on `mvp` and in the Studio place, **[PR #n]** = written but not merged,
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
   +-- respawn on ramp <-- CASH OUT <-- INSURANCE PAYOUT <-- bail (Space) -> ragdoll, hits, injuries, rest
```

Run phases (client `State.phase`, mirrored on the player attribute `RunPhase`):
`Loading -> Ready (on bike, still) -> Riding <-> Air -> Ragdoll -> Resting -> Payout`.
The server keeps its own run per life in `RunTracker`: `Riding -> Ragdoll -> Payout -> Done`.

1. **Ride.** W pedals, S brakes, A/D steer. Ground riding sets the chassis velocity directly (arcade feel);
   air time is real physics. Ramp level decides how far up the mega ramp you start.
2. **Launch.** Kickers (and any part with the `Launch` attribute) throw the bike. Pop scales with entry speed
   (`Bike.LaunchPopPerSpeed`) and the Pedals upgrade (`jumpHeight`).
3. **Tricks.** Flips are detected from the bike's real rotation; tailwhip and barspin are button moves; grabs
   tick the multiplier while held. Variety bonuses reward switching tricks (§1.5).
4. **Bail.** Space throws the rider off (Seat upgrade = `bailForce`). Exploders can blast you off or further.
   Stopping for `Bike.AutoBailIdle` seconds on the ramps bails you automatically. Crashing (bad landing angle or
   sideslip) also bails.
5. **Ragdoll.** The body is limp and steerable a little (Helmet = air control, Kneepads = slide). Hits, sliding and
   blasts hurt bones. Grabs can still be posed for 25% of their score.
6. **Payout.** When the body rests (or after `Bike.Rest.MaxTime`), the server builds the payout sheet. CASH OUT adds
   the money and respawns you at the top of your ramp. 2x MONEY (Robux) doubles the sheet once.
7. **Offer popup.** After each cash out, a random Store item at its normal Robux price (no random discounts, because
   Robux prices are fixed per product on the Creator Dashboard).

### 1.3 Locations and rules

Players are always in one of two locations (player attribute `Location`, rules in `Logic/Location`):

| Rule | Lobby | Ramp |
|---|---|---|
| tricks (trick buttons in the air) | yes | yes |
| hop (Space = bunnyhop) | yes | no (Space = bail) |
| bail on purpose / auto-bail when stopped | no | yes |
| gear (boost, explode) | no | yes |
| payout | no (crash and stop = back to lobby middle) | yes |
| bump (riders collide) | yes, always | only once past their kicker |

On the ramps riders are in the `Riders` collision group (pass through each other) until they pass their map's
kicker, then `Slope` (collide with each other, never with ramp riders).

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
| Side flip | rotation (roll) | A / D in the air / stick | 0.12 |
| Tailwhip | move (`Whip` joint, 0.7 s) | Q / L1 | 0.10 |
| Barspin | move (`Bars` joint, 0.5 s) | E / R1 | 0.08 |
| Superman | grab (ticks while held) | R / X | 0.04 per tick |
| Lazy Boy | grab | F / B | 0.04 per tick |
| Can-Can | grab | G / DPad Up | 0.03 per tick |

- A full flip needs 88% of 360° (`FullTurnTolerance`).
- **Variety:** a move or grab is worth 1.3x when it differs from the previous trick; a flip is worth 1.75x when it
  differs from the previous flip. Grab ticks repeat the same id, so only the first tick gets variety.
- Grab tick = 0.25 s ÷ trick speed. Grabs while ragdolling count 25%.
- Landing or bailing mid-move or mid-grab loses that move.
- Cap: 400 trick entries per run (`MaxTricksPerRun`).

### 1.6 Injuries and money

Config: `Config/Injuries`, `Config/Bones`. Logic: `Logic/InjuryModel` (pure and deterministic, run on both sides).

- **All 206 bones** are modelled, grouped by Roblox body part. Each hit picks bones pseudo-randomly (seeded by the
  hit number, so client and server pick the same ones). Faster hits reach more bones (`MphPerExtraBone = 120`, and
  Boots multiply it).
- Damage is **cumulative mph per bone**. Hits under 20 mph don't hurt; one hit counts for at most 1000 mph.
  Difficulty curve: up to 500 mph a hit counts ×1.25, above that each extra mph counts ×0.6.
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
- **Payout total** = injury money × trick multiplier × map multiplier × money multiplier (2x pass, 2x MONEY button),
  capped at `Economy.MaxPayoutPerRun` (1e12) before the money multiplier. Injury money ×0.9 (`PayoutScale`).

### 1.7 Progression and economy

Config: `Economy`, `Ramp`, `BikeUpgrades`, `BikerUpgrades`, `Boosters`, `Exploders`, `Maps`, `Cosmetics`.
Logic: `Logic/Progression` (the server and the menus use the same maths, so prices always agree).

- **Level** comes from `totalEarned`: level 2 needs $150, each next level ×1.5.
- **Ramp start height:** 30 levels, from 10% to 99% of the selected map's ramp length. Cost `120 × 1.45^level`.
- **Bike upgrades** (to level 50, cost `baseCost × growth^level`): Handles (trick speed), Frame (spin speed),
  Pedals (jump height off ramps), Sprocket (cycle speed), Wheels (trick bonus), Seat (bail force).
- **Biker upgrades** (to level 50): Helmet (air control while ragdolled), Kneepads (slide), Body Armour (bounce),
  Boots (bones per hit). Level ~20 Helmet / Kneepads feels like the original ragdoll control.
- **Boosters** (hold Shift, limited fuel, upgrade to 10): Desk Fan $1k, Propeller $10k, Fireworks $60k,
  Tiny Jet $400k, Turbine $3M, Rocket $25M. Modelled on the bike (turbine and jet are deliberately big).
- **Exploders** (X, one blast per bomb, upgrade to 10): Grenade $7.5k, Landmine $50k, RPG $400k, Nuke $2.5M.
  Up to 3 bombs per run; extra bombs cost 1x, 5x, 25x. Bombs hang on a belt round the rider's hips.
- **Maps** (each ramp is 2x the last, each landing slope 3x):

| Map | Price | Level | Money | Ramp length | Landing length | Ground |
|---|---|---|---|---|---|---|
| Hill & Park | free | 1 | x1 | 680 | 1,700 | parts, grass |
| Skate Park | $75k | 12 | x2 | 1,360 | 5,100 (with 4 roll-in dips) | concrete + grass verges |
| Streets | $2.5M | 20 | x4 | 2,720 | 15,300 | road, pavements, houses |
| Mountain | $25M | 30 | x8 | 5,440 | 45,900 | Roblox terrain |
| Space Station | $250M | 40 | x16 | 10,880 | 137,700 | parts |

  Maps sit side by side 2000 studs apart on X (Mountain at −2000), each inside a sealed force-field box, so every map
  can see the others (envy and curiosity).
- **Cosmetics** (in-game money, Cosmetics stall / garage window): 7 paint jobs (Classic free, Midnight, Lime,
  Chrome, Candy, Gold, Neon) and 5 trails (Smoke, Fire, Ocean, Toxic, Rainbow).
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
| Side flip (air) | A / D | left stick | stick |
| Bunnyhop (lobby) / Bail (ramps) | Space | A | button |
| Boost | Left Shift | R2 | button |
| Explode | X | Y | button |
| Tailwhip / Barspin | Q / E | L1 / R1 | buttons |
| Superman / Lazy Boy / Can-Can | R / F / G | X / B / DPad Up | buttons |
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
| Bike | Bunnyhop and tricks in the lobby | live | `Bike.Hop`, `Logic/Location` |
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
| Art | Low-poly map asset pack (118 FBX, one palette texture) | PR #11 (not in Studio yet) | `assets/models/lowpoly_pack` |
| Economy | Data saving, upgrades, maps, cosmetics, test mode | live | `DataService`, `ShopService` |
| Robux | Store catalogue, passes, power-ups, 2x payout (free in test mode only) | live, not wired to Marketplace | `MonetizationService` |
| Audio | 34 sound hooks with uploaded ids | live (some ids may still be in moderation) | `Config/Sounds`, `Services/Sfx` |
| VFX | Placeholder particle presets | live (to be replaced) | `Config/VfxPresets`, `Services/Vfx` |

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
  (Male), Fantasy Arena SFX). The constant wind loop was removed on purpose.
- VFX are placeholder particle presets until custom VFX are made.

---

## 4. Traps and pitfalls

Things that have already cost time. Read before touching the area.

### 4.1 Process and tools

- **PR stacking.** Several PRs were stacked: #5 was built on #1–#4, and #9 targets #5's branch
  (`claude/project-thread-l4vu1q`), not `mvp`. Merge the base first; GitHub then retargets the child. All of #1–#9
  are now in `mvp` (PR #9 is still open on GitHub but its commit is already in `mvp`, so it can be closed).
  When stacking, say so in the PR body and name the merge order.
- **Studio is the source of truth for anything not in `src/`.** Baked maps, the lobby, `ServerStorage.Assets`,
  MaterialVariants and place settings live only in the `.rbxl`. Save the place (Ctrl+S) after every change, and say
  which place version a PR was tested against.
- **Rojo can't be used from the Studio MCP** (Studio can't reach localhost there). Sync scripts with
  `tools/studio_patch.py` (builds Luau snippets from a git diff to paste through `execute_luau`) and check with
  `tools/checksums.py` that Studio matches the repo.
- **Stop the playtest before syncing or saving.** Edits made during play are lost, and some steps (map rebuilds,
  z-fight passes) need edit mode.
- **Rebuilding a map wipes hand edits.** `WorldService` only builds maps that are missing, but any deliberate rebuild
  replaces `Workspace.World.<map>` entirely.
- **Uploading from Studio needs an approved folder.** Studio's Assistant Settings → MCP Permissions → approved upload
  directories must include the folder holding the files.
- **Asset moderation.** New sound and image uploads can stay silent / blank until Roblox finishes reviewing them.
- **Figma free plan has a monthly edit limit** for the connector. The GUI work hit it mid-way; the fallback was to
  draw the kits as SVG/PNG in code (`gui-kit-v3/source.zip`) and drag the SVGs into Figma. Moving the kit into Figma
  through the connector also needed `mcp.figma.com` allowed through the workspace network.
- **Blender files outside the repo.** The bike `.blend` and some exports live on the owner's PC under
  `Documents\Blender Exports and Saves\...`. The owner hand-fixed the low-poly young pine and mushrooms locally after
  PR #11, so the repo's FBXs for those two may be stale.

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
  give them a real gap (several hundredths of a stud or more) or cut the wall behind them. This is still open on the
  low-poly building windows (§8).
- **Alpha textures fringe dark** unless the see-through pixels are filled with nearby colour. Posters need
  `SurfaceAppearance.AlphaMode = Transparency`.
- **Pivots while streamed out:** models with no PrimaryPart keep a correct `WorldPivot` even when parts stream out
  (cars rely on this).
- **DataStore in Studio** fails until Game Settings → Security → Enable Studio Access to API Services is on.
  `DataService` stops retrying on that error and never saves over real data after a failed load. Leaderboards fall
  back to ranking players in the server.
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
- **Shared keys.** Space is Hop in the lobby and Bail on ramps; E is barspin in the air and the shop prompt on the
  ground (`airOnly`). Bind per location rule, not globally.
- **Menus vs riding.** Starting to ride closes menus; any menu opening closes the offer popup (`Window.Opened`); arriving
  in the lobby closes everything (`Window.AllClosed`). "Press W to ride" sits on its own layer above menus.
- **Loadout changes respawn the rider** on the ramp while still Riding (fresh bike with the new gear).
- **The server never trusts client numbers.** Tricks are re-validated, speeds clamped (`Bike.MaxSpeed × 2/×4`),
  impact batches capped at 40, and money only changes on the server.

---

## 5. Workflow: repo, Studio, Blender, Figma

- **Branches.** `mvp` is the default and integration branch. Work happens on `claude/project-thread-*` branches with a
  PR into `mvp` (or onto another PR's branch when stacked; see §4.1).
- **Rojo layout** (`default.project.json`): `src/shared` → `ReplicatedStorage.Shared`, `src/server` →
  `ServerScriptService.Server`, `src/client` → `StarterPlayer.StarterPlayerScripts.Client`.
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
RobuxEffects`, then `Feedback.start()`, then windows (`upgrades, store, settings, garage`), `Hud.create(windows)`,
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
| `Bail` | event | C→S | `(trickIds, maxSpeed)` | `RunTracker.onBail` |
| `Impacts` | event | C→S | `({ {part, speed, kind} }, ≤40 per batch)` kind = nil, `"contact"`, `"blast"` | `RunTracker.onImpacts` |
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
| `RunTracker` | server run per life, re-scores tricks and impacts, rolls lucky hits, builds the payout sheet, cash out, stats | `doublePayout(player)` |
| `GearService` | bomb belt on the rider's hips | `dress(character, profile)`, `useBomb(player)` |
| `ObbyService` | lobby obby finish reward, fall-off reset | `start()` |
| `AfkService` | AFK corner payouts | `start()` |
| `LeaderboardService` | OrderedDataStore per board, falls back to in-server ranking | `start()` |

### 6.4 World builders (`src/server/World`)

| Module | Job | Key functions |
|---|---|---|
| `MapBuilder` | whole map from a `Config/Maps` entry: mega ramp, kicker, landing (with dips), fences, props, path, decals, end wall, force-field box; runs `ZFight` | `build(def, parent, options)` (`options.skipTerrain`) |
| `TerrainBuilder` | Roblox terrain for maps with `terrain` (the Mountain), in row batches | `rows`, `build(def, g, parkLength, rowFrom, rowTo)`, `buildAll`, `buildSkirts`, `groundY` |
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
| `InjuryModel` | hits → bone damage → statuses, injuries, money (pure) | `new()`, `applyImpact(report, partName, speedChange, bonesPerHit, endless)`, `rollLucky(rawMph, record, spentEnough, rng)`, `applyLucky`, `summary(report, multiplier, mapMult)`, `mph`, `rawMph`, `severity`, `boneStatus`, `money` |
| `TrickScore` | trick lookup and multiplier maths | `def(id)`, `newCombo()`, `award(combo, id, trickBonus, ragdoll)`, `multiplier(trickIds, trickBonus, ragdollIds)` |
| `MapGeometry` | ramp, kicker, landing (with dips), spawns (pure) | `def(id)`, `get(def)`, `landPoint(g, along)`, `landNormalAt`, `landSegments`, `startDistance(def, rampLevel)`, `spawnCFrame(def, rampLevel, hover, side)`, `floorY(def)` |
| `Location` | where a player is and the rules there | `of(player)`, `rules(location)`, `LOBBY`, `RAMP`, `ATTRIBUTE` |
| `Joints` | R6/R15 and Motor6D/AnimationConstraint joints | `find(character, r15Name)`, `all`, `byChild`, `isR6`, `usesConstraints`, `pose(joint, rotation)`, `restPoint` |
| `Ragdoll` | limp ragdoll for both rig styles | `setup(character)`, `enable(character, surface)`, `surface(stats)`, `drive(character, jointNames, on)`, `setVelocity`, `addVelocity`, `core(character)` |
| `RiderPose` | poses, hand/foot IK, seat fit | `apply(character, poseName)`, `track(character, weld, poseName, bars)`, `blend(character, poseName)`, `release(character)`, `seat(poseName, fit)` |
| `BikeWreck` | turns the empty bike into a tumbling physics object | `loosen(bike)` (safe to call twice, both sides) |
| `Ground` | what raycasts treat as ground (`workspace.World` + terrain) | `instances()` |

### 6.6 Data shapes

**Profile** (`Config/ProfileTemplate`, saved in DataStore `RagdollBiker_v1`, key `u_<userId>`; new fields are filled in
from the template on load, so add fields there):

```
money, totalEarned, rampLevel
bike   = { handles, frame, pedals, sprocket, wheels, seat }        -- levels
biker  = { helmet, kneepads, bodyarmour, boots }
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
`bonesHurt`, `statuses`, `injuryCount`, `tricks`, `maxSpeed`, `distance`, `fall`, `doubled`.

**Stats** (`Progression.stats`): bike stats (`trickSpeed, spinSpeed, jumpHeight, cycleSpeed, trickBonus, bailForce`),
biker stats (`airControl, slide, bounce, bonesPerHit`), Robux effects (`payoutMult, endlessBones, gravityControl,
gravity, speedMult, trickSpeedMult, endlessBoost, freeShopping`).

### 6.7 Client (`src/client`)

**`State`** is the client event hub. Fields: `phase`, `profile`, `stats`, `gravity`, `character`, `run`
(`tricks, ragdollTricks, combo, multiplier, maxSpeed, trickBusy, report`). Functions: `setPhase`, `location()`,
`rules()`, `isRiding()`, `refreshStats()`, `setProfile()`, `resetRun()`.

Signals: `PhaseChanged(phase, prev)`, `ProfileChanged(profile)`, `StatsChanged(stats)`, `RunReset`, `Launched`,
`Landed(impactSpeed)`, `Trick(def, bonus, multiplier)`, `RequestBail(reason, extraVelocity?)`, `Bailed(reason)`,
`Impact(part, speedChange, result, kind)`, `Exploded(position, force)`, `BoostChanged(boosting, fuel)`,
`LuckyHit(def, nameKey, extra)`, `Payout(sheet)`, `CashedOut(total)`, `Notify(key, ...)`.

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

`Feedback/Feedback` listens to `State` and plays `Sfx`, `Vfx`, shake and `ScreenFlash.flash(preset)`.

**UI** (`src/client/UI`): `UiKit` (building blocks), `Window` (modal with tabs; `Window.new`, `:open`, `:openTab`,
`:close`, `:toggle`, `Window.closeAll`, signals `Opened` / `AllClosed`), `Card` (menu row), `Shop` (`buy`, `equip`,
`priceButton`), `Hud`, `PayoutSheet`, `Skeleton`, `OfferPopup`, `UpgradesWindow`, `StoreWindow`, `GarageWindow`,
`SettingsWindow`, `GravitySlider`, `ShopPrompts`.
In PR #10, `UiKit` adds the kit pieces: `image`, `sliced`, `panel`, `plate`, `row`, `ribbon`, `tab` /
`setTabActive`, `button` (flag), `menuButton`, `closeButton`, `caption`, `fit`.

### 6.8 Shared services and utilities

| Module | API | Notes |
|---|---|---|
| `Services/Sfx` | `play(name, parent?)`, `loop(name, parent?) → :set(playing, speed?) / :destroy()` | names from `Config/Sounds`; empty ids play nothing |
| `Services/Vfx` | `burst(name, position, scale?)`, `attach(name, parent) → :set(on) / :destroy()` | presets in `Config/VfxPresets` |
| `Services/Localize` | `init()`, `get(key, ...)`, `publishTable()` | `{1}`, `{2}` placeholders; builds a LocalizationTable from `Config/Text` |
| `Util/Signal` | `new()`, `:Connect`, `:Once`, `:Fire` | |
| `Util/Format` | `number`, `money`, `mult` | |
| `Net` | `event(name)`, `func(name)` | |

### 6.9 Config files (`src/shared/Config`)

| File | Holds |
|---|---|
| `Bike` | handling, hop, landing bounce, stand pose, wreck physics, glide (ragdoll control), rest, base stats |
| `BikeUpgrades`, `BikerUpgrades` | upgrade lists (stat, per level, max, cost curve) |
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

### 6.11 Tools (`tools/`)

| Tool | Runs in | Does |
|---|---|---|
| `studio_patch.py` | Python | Luau snippets that bring Studio scripts from a base commit to the working tree |
| `checksums.py` | Python | checksum per script, to compare with Studio |
| `bike_template.luau` | Studio (edit mode) | builds `ServerStorage.Assets.Bike` from the BMX model assets |
| `cars_glb.py` | Python (no Blender) | merges SuperLowPolyCars into one `.glb` |
| `*_props_blender.py`, `blender_props_lib.py` | Blender | park, skate, wall, ramp, lobby, mountain, grass props |
| `park_textures.py`, `skate_textures.py` | Python | painted source textures, graffiti |
| `lowpoly_pack/` **[PR #11]** | Blender | the 118-asset low-poly pack (`build_pack.py`, one function per asset) |
| `xray/build_xray.js` **[PR #10]** | Node | x-ray film, bone sprite sheet, `Config/XrayArt` |

---

## 7. Assets and ids

`ServerStorage.Assets` folders: `Bike`, `Cars`, `Lobby` (`MarketStall`, `AfkSkatepark`, `BoardFrame`), `Park`,
`Skate`, `Walls`, `Ramp` (`RampBarrier`), `Mountain`. `MaterialService.Chipboard` is the ramp MaterialVariant.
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
| Low-poly pack | not uploaded yet | `assets/models/lowpoly_pack` (PR #11) |

Each asset folder under `assets/models/` has a README with its texture ids. Add new ids there and in this table.

---

## 8. Open work and backlog

As of 2026-12-01. Move items to §2 when they ship.

**Open PRs**
- #10 Put both UI kits into the game (menu kit v3, clipboard payout, full-body x-ray). Merges cleanly into `mvp`.
- #11 Low-poly asset pack (source assets only; nothing in `src/` uses it yet). Merges cleanly into `mvp`.
- #9 Textured BMX: already in `mvp`, can be closed.

**Known issues**
- Z-fighting on the low-poly building windows at some distances (being fixed in the asset pack thread).
- Repo FBXs for the low-poly young pine and mushrooms may not include the owner's local fixes.
- Boosters' live fill on the new HUD meter wasn't tested (test account owned no booster).
- Grinding isn't implemented (rails and boxes are just obstacles).
- The big turbine booster can block the chase camera's view of the rider (asked, not decided).

**Planned / requested, not started**
- Import the low-poly pack into Studio and build maps with it.
- Injury icons (Figma / generated references).
- Organise and wire more SFX: cycling, wheels on the floor, jump, land, 4 trick sounds, gore, impacts, sliding,
  multiplier count (big / medium / small), upgrade purchase, Robux purchase, new gear purchase, button hover.
- Lobby redesign with VFX glow areas, particles and text.
- A Power Ups stall for premium items, and server-wide power-ups (2x cash, double gravity, half gravity, 5x trick speed).
- Custom VFX to replace the placeholder particles.
- Wire real Robux: create passes and products on the Creator Dashboard, fill `gamePassId` / `productId` in
  `Config/Store`, and process receipts in `MonetizationService`.
- Settings: control rebinding and per-device layout changers.
- Space Station map dressing (it exists as geometry; check it before launch).

---

## 9. Change log

| Date | Change | By |
|---|---|---|
| 2026-12-01 | First version: design, features, style, pitfalls, workflow, API, assets, backlog | handoff thread |
