# Ragdoll Biker 💀🦴

Roblox game: ride down a mega ramp, launch off the kicker, do tricks, bail, break bones, cash the insurance payout, upgrade, repeat.

**New here? Read [HANDOFF.md](HANDOFF.md) first:** game design, settled style, traps and pitfalls, and an API map of the code.

## Layout (Rojo)

```
src/shared  -> ReplicatedStorage.Shared
  Config/    all game data: prices, upgrades, boosters, exploders, injuries, tricks, maps, text, sounds, VFX, palette
  Logic/     pure shared rules: Progression (prices/stats), InjuryModel (damage -> money), TrickScore, Ragdoll, RiderPose, Joints
  Services/  reusable services: Localize (text keys), Sfx (sound hooks), Vfx (particles)
  Util/      Signal, Format
  Net.luau   remotes listed in Config/Remotes
src/server  -> ServerScriptService.Server
  Services/  DataService, ShopService, MonetizationService (Robux stub), WorldService, BikeService, RunTracker
  World/     MapBuilder, TerrainBuilder, Props, BikeBuilder, Build helpers; Maps/ = each map's hand-laid dressing (Dress helpers)
src/client  -> StarterPlayer.StarterPlayerScripts.Client
  State.luau         client event hub (controllers fire, UI/Feedback listen)
  Controllers/       Input, BikeController, TrickController, RagdollController, DamageDetector, GearController, CameraController, Session
  Feedback/          the only place gameplay events become sounds, particles and camera shake
  UI/                UiKit + Window + Card building blocks, Hud, PayoutSheet, Upgrades/Store/Settings windows, OfferPopup
assets/models       lowpoly_pack/ = the low-poly map assets (ids, how they're stored in the place); Blender BMX (BMX.blend, BMX.fbx, preview) for when the mesh is imported; cars/ = SuperLowPolyCars street cars
tools/cars_glb.py   builds assets/models/cars/SuperLowPolyCars.glb from the pack (no Blender needed)
tools/checksums.py  prints a checksum per script, used to check Studio matches the repo
```

## Rules of the codebase

- Numbers and text live in `Config/`. Logic never hardcodes prices, stats or strings.
- UI text is always a key from `Config/Text.luau` (Localize builds a LocalizationTable for auto-translation).
- Gameplay code fires `State` events. Sounds/VFX/shake are only in `Feedback/Feedback.luau`.
- Sounds are hooks: put `rbxassetid://` ids into `Config/Sounds.luau`; empty ids play nothing.
- The server re-scores tricks and impacts from reports with sanity caps; money only changes on the server.

## Syncing to Studio

Install Rojo and run `rojo serve`, then connect from the Rojo Studio plugin. The Hill & Park map is baked
into the place (`Workspace.World.hill_park`); if it is deleted, `WorldService` rebuilds it from `Config/Maps.luau`.

Place settings the code relies on: `Workspace.FallenPartsDestroyHeight = -2000`, mouse lock off,
`Workspace.StreamingEnabled = true` (min radius 512, target 2048, MinimumRadiusPause). Without streaming
every client downloads all six maps and the Mountain's terrain before a playtest can start.
The baked map models (`Workspace.World.<map>`) need `LevelOfDetail = Disabled`: with StreamingMesh the
map you're riding shows as a grey stand-in, because a map is bigger than the streaming radius.
Skies and lighting are per player: `Controllers/MapAmbience` applies `Config/MapLighting` for the map you
have loaded (and the Space Station's 0.2x gravity). The Space Station's asteroids, ships and lasers are
each client's own (`Controllers/SpaceHazards`).
Booster fans, propellers and turbines spin on each client (`Controllers/BoosterSpin`), set by each booster's
`rotor` in `Config/GearModels`: idle spin, windmilling with speed, and a spool-up, shake and hot glow while you boost.
To keep progress in Studio tests, turn on Game Settings > Security > Enable Studio Access to API Services.

## Controls

| Action | PC | Gamepad |
|---|---|---|
| Pedal / brake / steer | W / S / A D | Left stick |
| Flip (air) | W front flip, S backflip | Left stick |
| Side flip (air) | A / D | Left stick |
| Bunnyhop (lobby: hold to crouch, let go to pop) / Bail (ramps) | Space | A |
| Boost | Left Shift | R2 |
| Explode | X | Y |
| Trick slots 1 / 2 / 3 (hold) | Q / R / F | X / B / L1 |
| Swap what's in slot 1 / 2 / 3 | 1 / 2 / 3 | D-pad left / up / right |

Phones get on-screen buttons for every action; the trick slots are the ability bar at the bottom of the screen.

The three trick slots (`Config/Abilities`) hold one set of abilities on the bike and another while
flying limp. A new player has the Wheelie (hold on the ground, keep the balance needle in the green)
and the Tuck Flip; the rest (tailwhip, barspin, superman, can-can, lazy boy, ragdoll poses) unlock
with in-game money at level gates in the Tricks window (EDIT on the bar).
