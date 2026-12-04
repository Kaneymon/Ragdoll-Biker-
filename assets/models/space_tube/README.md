# Space tube kit (Space Station map)

Modelled in Blender (`Space Tube.blend`) from the space station reference image. It is a glass tube in an
octagonal truss frame, with pipe junctions and hatched red laser blades. Outside the tube there are catwalks
with robotic arms, tower cranes, station towers, a feed pipe, asteroids and a cargo ship.

![Inside](SpaceTube_preview_inside.png)
![Outside](SpaceTube_preview_outside.png)

Uploaded as one GLB, **Model asset 125822395459006**, at 1 Blender unit = 1 stud.
In the place, every piece is its own Model in `ServerStorage.Assets.SpaceTube`:

- Each pivot is its Blender origin, and the tube runs along +Z.
- Parts are named `<Asset>_<Material>`. Colour and material are set from that suffix: Metal, MetalLight,
  MetalDark, Grating, Accent (orange), Yellow, Red, White, Rock, Glass, Laser and LaserSheet (Neon),
  LampRed/LampWhite and EngineGlow (Neon).
- Every part is anchored, with CanCollide, CanQuery and CanTouch off. It is decoration only, and the
  hazards do their own hit tests.

| Model | Pivot / use |
|---|---|
| `SpaceTube_Bay` | Floor centre at the frame ring. One every `tube.bay` (300) studs down `SpaceTube.frame`. Includes the glass, the frame, the roof truss and the floor rails. |
| `SpaceTube_Junction` | Floor centre. Includes the twin orange rings, the pipe across at hub height (507 studs up), the hub and the feed pipes outside. |
| `SpaceTube_LaserBlade` | Hub centre. A sheet 420 wide that runs radially along +Y from 26 to 372 studs. The client stretches it to `laser.reach`. |
| `RoboticArm` | Base. Joints in the rest pose: turret (yaw) 30 up, shoulder 74 up, elbow 184 up, wrist 100 out along -Z. `World/Maps/Space` poses it. |
| `TowerCrane`, `StationTower`, `CatwalkPlatform`, `ExternalPipe` | The base or deck. The crane's jib runs along -X. |
| `Asteroid_A`–`F`, `Debris_A`–`C`, `CargoShip`, `SpaceTube_Bay_Floor`, `Backdrop_Planet` | These are spares. The rocks and the ship are copied into `ReplicatedStorage.SpaceKit`. |

The cross-section is a regular octagon with sides of `tube.floor` (420). That makes the apothem 507, and
the tube 1014 wide and 1014 tall. `Logic/SpaceTube` (`corners`, `middle`, `halfWidth`) uses the same shape.
