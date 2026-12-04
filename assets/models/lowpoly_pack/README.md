# Low-poly asset pack (maps)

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
The Space Station's asteroids are copies of the boulders, kept with its cargo ship in
`ReplicatedStorage.SpaceKit` so clients can spawn them (`World/Maps/Space` makes it if it's missing).
