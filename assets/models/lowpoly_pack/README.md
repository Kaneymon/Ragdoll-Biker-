# Low-poly asset pack

118 flat-shaded low-poly assets for building Ragdoll Biker maps, styled on the four reference
images: the colourful town street, the city crossroads, the rocky mountain lake and the pine meadow.
Built procedurally by `tools/lowpoly_pack/` in Blender. Every asset is exported as its own FBX in
`LowPolyPack/<Category>/<Asset>.fbx`.

![Street](previews/Showcase_Street_Level.jpg)
![Meadow](previews/Showcase_Nature_Path.jpg)

## How the colours work: one palette texture

Every mesh uses the same 512×1024 texture, `LowPoly_Palette.png`. Each face's UVs point at one
swatch, and each swatch row is a light-to-dark ramp. This gives the faceted shading and the soft
gradients you see in the previews.

In Roblox Studio:

1. Upload `LowPoly_Palette.png` once (it is also embedded in each FBX). Use that one image as
   `TextureID` (or SurfaceAppearance `ColorMap`) on every MeshPart in the pack.
2. Keep `MeshPart.Color` white, so the palette shows unchanged.
3. Use `Material = SmoothPlastic` (or `Plastic`). With the palette on every part, all the
   assets share one texture, which keeps draw calls and memory low.

## Scale, orientation and pivots

- 1 Blender unit = 1 stud, the same as the repo's other props.
- Each asset's origin is at the centre of its base, on the ground. Put the pivot on the ground and it sits correctly.
- Every asset faces the same way (its front is Blender -Y). Shop fronts, doors, signs, post-box slots
  and bench seats are all on that side, so one rotation lines a whole row of buildings up with the road.

## Assets with several parts

Most assets are a single mesh. The ones below import as a Model whose MeshParts are named
`<Asset>_<Part>`:

| Part name | What to do in Studio |
|---|---|
| `*_Glow` (lamp posts, Belisha beacon) | `Material = Neon`, optionally add a `PointLight` |
| `TrafficLight*_Lens_Red / _Lens_Amber / _Lens_Green` | Switch each lens to Neon when it is "on", or to a dull colour when it is off |
| `*_Water` (streams, pond) | `Transparency ≈ 0.25`, `Reflectance ≈ 0.1`, `CanCollide = false` |
| `BusStop_Glass` | `Transparency ≈ 0.55` |

## Grid and kit sizes (studs)

| Piece | Size | Notes |
|---|---|---|
| Road tiles (Straight, Crossing, Junction, TJunction, Corner) | 32 × 32 | Road surface 0.3 high. UK lane markings (drive on the left). |
| Pavement_Straight | 12 × 32 | Top 0.9 high, kerb on its -X edge (the road side). |
| Pavement_Corner | 12 × 12 | Kerbs on -X and -Y. Place it at a junction corner, and start the straight pavements 12 studs further along. |
| Paving_Plaza | 16 × 16 | Tiles together for squares and forecourts. |
| Kerb_Straight | 32 long | |
| StormDrain | 2.4 × 3.6 | Kerb inlet on +X. Put it against the kerb line. |
| Path_Cobble_Straight / Path_Cobble_Bend | 10 wide, 32 long (bend: 90°, 22-stud radius) | The cobble path from the meadow reference. |
| Stream_Straight / Stream_Wide | 40 long, 9 / 16 wide channel | Water surface 0.72 up. The bed sits on the ground, with nothing below it. |
| Stream_Bend | 90° bend, 26-stud radius | Same channel as Stream_Straight, so the two join end to end. |
| PowerLines_Span | 40 long | Wires between two TelephonePoles 40 studs apart. Place the span at the first pole. |

## Collision

Set small decorative pieces (grass, flowers, ferns, pebbles, petals, wires, aerials) to
`CanCollide = false`, and use `CollisionFidelity = Box` for them. Use `Hull` for rocks, trees and
props. Use `Default` or `PreciseConvexDecomposition` only where the bike rides on the
surface: road tiles, pavements, paths, cliffs, boulders the player can jump.

## Windows, doors and z-fighting

Building windows, doors and shop windows sit in real openings cut into the wall. The glass and door
leaves are set 0.3 studs back inside the opening, so no face lies on top of the wall. Glass, sky
reflection, curtains and shop shelves are tiled side by side in one plane, never stacked. Every other
overlay (frames, sills, shutters, quoins, pipes, AC units, balconies) stands at least about 0.1 studs
clear of any face it covers, so nothing flickers at a distance.

The stand-alone parts (`Part_Window`, `Part_WindowArched`, `Part_FrontDoor`, `Part_Shopfront`) have no
wall of their own. Their glass sits 0.12 studs in front of the part's back plane. Put the part flush
against your wall, not sunk into it.

## Tri counts

All assets are under Roblox's 20,000-triangle MeshPart limit. Biggest: Building_ApartmentGrey
14.9k, Building_CornerTerracotta 13.2k, Building_TownhouseOchre 10.8k. Trees are 0.4k–1.6k, props
mostly under 0.5k. `asset_index.json` lists every asset's category, triangles, size (studs) and parts.

## The assets

**Nature (35):** PineTree_Tall, PineTree_Medium, PineTree_Small, PineTree_Young, PineTree_Snowy,
PineTree_SnowySmall, RoundTree_Large, RoundTree_Small, RoundTree_Autumn, BirchTree, DeadTree,
DeadShrub, Bush_Large, Bush_Small, Bush_Flowering, Bush_Berry, Hedge_Straight, Grass_Tuft,
Grass_TuftTall, Grass_Patch, Grass_Dry, Reeds, Flower_Daisy, Flower_Buttercup, Flower_Tulip,
Flower_Bluebell, FlowerPatch_Mixed, Mushrooms, Fern, TreeStump, TreeStump_Mossy, Log_Long,
Log_Short, Log_Mossy, LogPile

**Rocks (16):** Boulder_Large, Boulder_Tall, Boulder_Flat, Boulder_Cluster, Boulder_Snowy,
RockCliff, RockCliff_Snowy, RockPile_Scree, Rock_Meadow_A/B/C, Rock_Meadow_Big, Pebbles,
Pebbles_Warm, MountainPeak_Snowy (420 × 360 backdrop), MountainRange_Snowy (800 × 300 backdrop)

**Water (4):** Stream_Straight, Stream_Bend, Stream_Wide, Pond

**Paths (3):** Path_Cobble_Straight, Path_Cobble_Bend, Path_SteppingStones

**Buildings (8):** Building_TownhouseOchre, Building_NarrowBlue, Building_RoseShop,
Building_CornerTerracotta, Building_TerraceCream, Building_BrickTerrace, Building_CornerShop,
Building_ApartmentGrey

**BuildingParts (11), for dressing your own buildings:** Part_TVAerial, Part_SatelliteDish,
Part_ACUnit, Part_Chimney, Part_Window, Part_WindowArched, Part_FrontDoor, Part_Balcony,
Part_Awning, Part_Shopfront, Part_Drainpipe

**Roads (11):** Road_Straight, Road_Crossing, Road_Junction, Road_TJunction, Road_Corner,
Pavement_Straight, Pavement_Corner, Paving_Plaza, Kerb_Straight, StormDrain, ManholeCover

**StreetProps (30):** LampPost_Classic, LampPost_Modern, TelephonePole, PowerLines_Span,
TrafficLight, TrafficLight_Arm, BelishaBeacon, PostBox_Pillar, Mailbox_Post, PhoneBox_Red,
Bin_Wheelie, Bin_WheelieBlue, Bin_Litter, Dumpster, FireHydrant, Bench_Street, Sign_NoEntry,
Sign_GiveWay, Sign_AheadOnly, Sign_StreetName, Bollard, TrafficCone, RoadBarrier, BusStop,
StreetCabinet, GritBin, Planter_Street, BikeRack, Railing_Iron, Fence_Picket

Preview sheets for every category are in `previews/Sheet_*.jpg`.

## Rebuilding or changing assets

Open `LowPolyAssetPack.blend` from this folder (built and tested in Blender 5.3) and run this in the Python console:

```python
P = r"<repo>\tools\lowpoly_pack\build_pack.py"
exec(compile(open(P, encoding="utf-8").read(), P, "exec"), {"__file__": P, "__name__": "lp_build"})
import sys; lp = sys.modules["lp"]
lp.build()                 # or lp.build("Nature"), lp.build(names=["PineTree_Tall"])
lp.export_all()            # FBX per asset into lp.PACK/<Category>/
lp.street_scene(); lp.nature_scene()   # the showcase dioramas
```

`lp.PACK` (in `lp_lib.py`) is the output folder. It points at `Documents\Blender Exports and Saves\fbx files\Ragdoll Biker\LowPolyPack`. Colours live in `PALETTE` in `lp_lib.py`. Each
asset is a small function decorated with `@asset("<Category>")` in `lp_nature.py`, `lp_rocks.py`,
`lp_street.py` or `lp_props.py`. Add a new function and it joins the pack.

## In the place (uploaded sets)


Modelled in Blender ("LowPoly Asset Pack.blend"), exported as three GLBs and uploaded to Roblox:

| Set | Model asset id |
|---|---|
| LP_NatureWater (trees, bushes, rocks, flowers, ponds, streams, cliffs, mountain peaks) | 80469002207654 |
| LP_Buildings (terraced houses, corner shops, house parts: AC units, dishes, drainpipes...) | 113172075852312 |
| LP_Street (lamps, benches, bins, signs, fences, railings, road and pavement pieces, poles...) | 73343082483451 |

In the place every asset is its own Model in `ServerStorage.Assets.LowPoly` (118 of them):

- pivot at the middle of its base, front facing +Z, a `Size` attribute = its size in studs;
- parts are named `Mesh`, or `Main` / `Water` / `Glow` / `Glass` / `Lens_*`;
- one palette texture for everything: TextureID `rbxassetid://92573730532180`, Color white, SmoothPlastic;
- `Water` parts are Glass at 0.25 transparency, `Glow` parts Neon; small decorations don't collide.

The map dressers in `src/server/World/Maps` place them (helpers in `src/server/World/Dress.luau`).
The Space Station has its own kit now (`assets/models/space_tube`).
