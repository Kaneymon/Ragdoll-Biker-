# Lobby fountain

The fountain in the middle of the lobby deck, which counts down to the daily free buff event
(`src/shared/Config/Event.luau`, `fountain`). It has three parts:

- **Basin**: a 12-sided sandstone ring with a coping you can sit on, a solid floor and 8 gold jet
  nozzles.
- **Plinth**: a pedestal of stacked blue-grey boulders (the low-poly pack's rocks round a faceted
  core) with a flat top slab.
- **Statue**: a gold trophy statue of a blocky R15 biker doing a **Superman** on the game's BMX. The
  body is lifted off the seat and lies nearly flat (pitched 75° forward, as in `Poses.Superman`), the
  straight arms reach down to the grips with the fists closed round them, the legs stretch out behind
  the rear wheel slightly apart with the toes pointed, and the head is tipped up to look ahead past
  the bars. The rider wears a helmet with a visor.

![preview](Fountain_preview.png)
![side](Fountain_side.png)

Low-poly and flat-shaded like the low-poly pack (`assets/models/lowpoly_pack`). Every face's UVs sit
on one swatch of the pack's `LowPoly_Palette.png`, so there is **no new texture to upload**:
sandstone uses the `trim_cream` / `wood_cut` / `ground_dust` / `rock_warm` rows, the boulders
`wall_grey` / `rock_grey` / `rock_dark`, and the statue and nozzles `gold` / `awning_yellow`.

## Files

| File | What |
|---|---|
| `Fountain.blend` | Built by the script: the three meshes (plus a preview camera and sun) |
| `Fountain.glb` | For the Studio importer. Three meshes, no embedded image |
| `Fountain.fbx` | The same three meshes as FBX |
| `Fountain_preview.png`, `Fountain_side.png` | Eevee renders, with back faces culled as in Roblox. The deck and water are stand-ins added for the render only |

## Rebuild

From the repo root:

```
"C:\Program Files\Blender Foundation\Blender 5.1\blender.exe" -b --python tools/fountain_blender.py
```

`tools/fountain_blender.py` builds everything from scratch, with the same result every run (the GLB
is byte-identical). It reads only repo files: the BMX meshes from `assets/models/BMX.blend`, the rock
meshes and palette from `assets/models/lowpoly_pack/`, and the palette-UV and rock helpers from
`tools/lowpoly_pack/lp_lib.py` and `lp_rocks.py`. It prints the triangle counts and runs some checks:
inside-out islands, whether the rider's body touches the bike (only the fists may), floating rocks,
and the statue's top height.

## Triangles

| Mesh | Triangles |
|---|---|
| Basin | 1,216 |
| Plinth | 2,472 |
| Statue | 4,168 |
| **Total** | **7,856** |

## Dimensions (studs)

1 Blender unit = 1 stud. Up is +Z, and the front (the statue's front wheel) faces −Y in Blender,
which is +Z after import. All three meshes have their origin at (0, 0, 0), the fountain's base centre
on the deck surface, so they line up when imported as one Model.

**Basin**: a 12-sided ring. Radii are measured to the corners, which sit at 15° + 30°·k, so a flat
side faces each axis. The flats are cos 15° = 0.966 of the corner radius.

| | |
|---|---|
| Outer radius | 18 (17.39 across the flats). The bottom sits at z = 0 |
| Rim top (coping) | z = 2.6 |
| Rim wall width | 2.2. The inner wall is at radius 15.8 (15.26 at the flats) from the floor up to z = 2.15 |
| Coping lip | Overhangs the inner wall by 0.2 (radius 15.6) between z = 2.15 and 2.6 |
| Base step | Radius 17.7, z = 0 to 0.5. The wall above it is at radius 17.3 |
| Floor | Solid, top at z = 0.4 |
| Water | **Not in the mesh**: an in-game part with its surface at z = 2.0, which leaves 0.15 of clearance under the lip. A water disc of radius 15.8 to 16.5 has its edge hidden inside the rim wall all the way round |
| Nozzles | 8, at radius 13.5 and angles 0°, 45°, … 315°. Each is a stone collar (radius 0.85, top at z = 0.95) with a gold nozzle tilted 28° in towards the centre, and the tip at about z = 1.5. The set looks the same under any 90° turn or mirror, so it lines up whichever way the axes map |

**Plinth**:

| | |
|---|---|
| Base radius | About 7 (extents ±7.4). Sits on the basin floor, with the rock bottoms sunk to z ≈ 0.15 |
| Top | One flat face at z = 8.0, radius 5.6–6.0 (an irregular 12-gon) |

**Statue**:

| | |
|---|---|
| Bike | `BMX.blend` × 7.7: 12.5 long along Y, tyre radius 2.6, front wheel towards −Y |
| Tyre contacts | y = ±3.7 on the plinth top. The tyres sink 0.12 into it, so no faces touch flat |
| Rider | R15 proportions × 2.1 (about 11 tall if standing) |
| Grips (fists) | (±2.31, −1.54, 16.16) |
| Pelvis | y = 5.55, z = 17.4, about 3.5 above the seat top |
| Extents | x ±4.2, y −6.3 (front tyre) to +11.5 (toes, out over the water), z 7.88 to **21.38**, under the countdown sign at z = 30 |

## Studio

1. Import `Fountain.glb` with the 3D importer. Turn off texture/material import if offered: the
   GLB carries no image.
2. Make **`ServerStorage.Assets.Lobby.Fountain`**, a Model holding three MeshParts named **Basin**,
   **Plinth** and **Statue**, kept in the positions the importer gives them relative to each other.
3. On all three, set:
   - `TextureID = rbxassetid://92573730532180` (the low-poly palette, already uploaded)
   - `Color` = white (255, 255, 255)
   - `Material = SmoothPlastic`
   - `Anchored = true`
4. Collision:
   - `Statue.CanCollide = true`
   - `CollisionFidelity = Hull` on the Plinth and Statue
   - `CollisionFidelity = PreciseConvexDecomposition` on the Basin, so players can stand in the
     bowl and on the rim. Use `Default` if that turns out too costly
5. Pivot and facing:
   - Turn the Model so the statue's front wheel points along **+Z**, the low-poly convention.
   - Set `Model.WorldPivot` to the base centre, which is the bottom middle of the Basin's box:
     `CFrame.new(Basin.Position - Vector3.new(0, Basin.Size.Y / 2, 0))` with no rotation.
   - `World/FountainBuilder` then places it, and `Config/Event` `fountain.statueYaw` turns it.
6. Save the place, then record the uploaded Model asset id here.

### In game

`World/FountainBuilder` (called by `LobbyBuilder` and, for a lobby baked before the fountain existed,
by `Services/EventService`) clones `ServerStorage.Assets.Lobby.Fountain` into
`Workspace.World.Lobby.Fountain` when it finds it, and otherwise builds a placeholder from parts of the
same size. Either way it adds:

- the water surface: a Glass cylinder of radius 15.95 (`radius - rimWidth + 0.15`) at z = 2.0, with
  its edge inside the rim wall
- 8 jets (particles) at radius 13.5, just above the water, tilted 28° in, plus 4 splashes round
  the plinth
- the countdown sign at z = 30, with its text filled in by each client (`UI/EventBoard`)

Two things to know:

- It only builds when the lobby has no `Fountain` yet. If you bake a placeholder fountain into the
  place and upload the mesh later, delete `Workspace.World.Lobby.Fountain` so the mesh version gets
  built.
- The statue's front faces −Z (`statueYaw = 180`, towards the title sign). Set `statueYaw = 0` to turn
  it towards the ramps.

| Upload | Model asset id |
|---|---|
| Fountain (Basin / Plinth / Statue) | *(not uploaded yet)* |
