# Textured BMX

The bike every rider gets. It was modelled and textured in Blender: baked metallic PBR on the
frame, bars and cranks, a fabric seat, crosshatched rubber grips, and tyres with white sidewall
lettering. It was exported as separate parts, so the game can spin the wheels, cranks and bars.

![riding](BMX_ingame_riding.jpg)

## Files

- `BMX_Bike.fbx` has the textures embedded, with the baked colours (the free "classic" paint, blue
  frame and pink bars). Model asset **114250752689287**.
- `BMX_Bike_Paintable.fbx` holds the same frame, bars/forks and crank in white paint, which shop
  paints tint. Model asset **82969279611374**.
- `BMX_preview.jpg` is the Blender render. `BMX_ingame_*.jpg` are screenshots from the game.

The Blender source is in the `BMX_Baked` and `BMX_Paintable` collections of the bike .blend file,
which is not in the repo. Each part has its own `_Color`, `_Metalness`, `_Roughness` and
`_Normal` (OpenGL) PNGs. They are embedded in the FBX files. The tyre and rim faces were
inside out in the source model (Roblox hides back faces), so they were flipped and the wheel maps
re-baked.

## In Roblox

`tools/bike_template.luau` builds `ServerStorage.Assets.Bike` from the two model assets. Run it in
Studio edit mode, then save the place. It does three things:

- It scales the meshes so the tyres have radius `Config/Bike.WheelRadius` (1.17 studs, about 0.69
  studs per Blender metre). That gives a 4.3-stud wheelbase, about 10% bigger than the old block bike,
  and the rider's seat fit, hand IK and foot IK still reach the grips and pedals.
- It places the meshes in chassis space, with -Z forward and the tyres touching the ground
  `Bike.Hover` below the chassis centre.
- It adds the rig points as attachments:

| Part | Attachments |
|---|---|
| FrontWheel, RearWheel | `Hub` (the wheel spins about X here) |
| Crank | `Axle`, `LeftPedal`, `RightPedal` (the rider's feet) |
| BarsForks | `LeftGrip`, `RightGrip` (the rider's hands), `Steer` |
| Frame | `SeatTop`, `Strut` (where the booster's support bar meets the frame) |

`Steer` sits in the middle of the head tube, with its Y axis along the head tube (leaning back
11.4 degrees). The angle comes from a fit of the head-tube loop in the mesh. Barspins and tailwhips
turn about this axis.

`World/BikeBuilder` clones the template for every bike and rigs it the same way as the old block
bike. FrameRoot (frame and seat) hangs on the `Whip` joint. BarsRoot (bars and forks) hangs on
`Bars`. Both joints sit on the steering axis. The front wheel hangs on BarsRoot (the
`FrontOnBars` attribute), so it steers and barspins with the forks. During a tailwhip the frame
swings round the head tube while the bars and front wheel stay with the rider. If the template is
missing, BikeBuilder falls back to the old block bike.

### Paints

On the classic paint, the bike keeps its baked colours (`baked = true` in `Config/Cosmetics`).
Other paints swap the Frame, Crank and BarsForks SurfaceAppearances for the white ones in the
template's `PaintMaps` folder. They tint `SurfaceAppearance.Color` with the paint's frame colour
(frame and cranks) and accent colour (bars and forks). Neon drops the SurfaceAppearance and uses
the Neon material.

| Part | Mesh | Color | Metalness | Roughness | Normal |
|---|---|---|---|---|---|
| Frame | 86591173687800 | 78552767770178 | 74303335086781 | 72415415637944 | 82865522466605 |
| BarsForks | 72481342455057 | 101359046452383 | 72030300787888 | 138810441772596 | 78473282753191 |
| Crank | 137359881231998 | 136157108931099 | 123342942358485 | 125429148038626 | 118052383765126 |
| Seat | 108085638787707 | 110612652111604 | 104651080601027 | 114730337039139 | 111819301424806 |
| FrontWheel | 88492984069637 | 129851934289460 | 102619287199127 | 130397671366770 | 118770474903474 |
| RearWheel | 127874452590525 | 129851934289460 | 102619287199127 | 130397671366770 | 118770474903474 |
| RearCog | 97715354255241 | 126331320589314 | 94222500728819 | 134108439923912 | 111324474542384 |
| PedalLeft | 119658995403309 | 131097805467571 | 99112019267624 | 123704756362922 | 132722064159613 |
| PedalRight | 93416488695901 | 131097805467571 | 99112019267624 | 123704756362922 | 132722064159613 |
| Frame (paint) | | 125942590392261 | 74303335086781 | 72415415637944 | 82865522466605 |
| BarsForks (paint) | | 108587817876970 | 72030300787888 | 138810441772596 | 78473282753191 |
| Crank (paint) | | 82213964387115 | 123342942358485 | 125429148038626 | 118052383765126 |

## Busted starter bike

Every new player starts on a busted, rusty version of the same BMX: dented, buckled tubes, bent
bars and fork legs, out-of-true wheels, a crooked seat and bent pedals, with rust, chipped paint
and grime baked over the clean textures. `BMX_Bike_Starter.fbx` (not in the repo; in the project
files under `bmx_bike/starter/`) holds the 9 parts with the same names (prefixed `BMX_Starter_`)
and the same pivots as `BMX_Bike.fbx`. Model asset **105678045318737**.

`tools/bike_starter_template.luau` builds `ServerStorage.Assets.BikeStarter` from it, the same way
as the clean template. The grips sit on the bent bars, and the pedals carry a `Foot` attachment
where the bent pedal is.

Each bike repair (Config/BikeUpgrades) fixes its own parts (Config/StarterHandling `Parts`). Until a
repair has done its fixing (`FixLevels` levels), World/BikeBuilder takes its parts from
BikeStarter and doesn't paint them. After that it uses the clean, painted parts:

| Repair | Parts |
|---|---|
| Straighten Bars (`handles`) | BarsForks |
| Weld Frame (`frame`) | Frame |
| Fix Pedals (`pedals`) | PedalLeft, PedalRight |
| Oil Chain (`sprocket`) | Crank, RearCog |
| True Wheels (`wheels`) | FrontWheel, RearWheel |
| New Seat (`seat`) | Seat |

The look always follows the rider's own repairs, so the tutorial shows the busted bike too, even
though it lends repaired handling. A repair bought on the ramp respawns the bike straight away.
Anywhere else, the fixed parts show from the next spawn.
