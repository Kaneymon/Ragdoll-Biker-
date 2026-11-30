# Lobby props

Built by `tools/lobby_props_blender.py` (shared pipeline in `tools/blender_props_lib.py`), kept in
Studio as `ServerStorage.Assets.Lobby.<Prop>` (one MeshPart named `Mesh` + SurfaceAppearance).
Mesh model asset: rbxassetid://80335186748838 (LobbyProps.fbx).

| Prop       | ColorMap                     | NormalMap                     |
|------------|------------------------------|-------------------------------|
| BoardFrame | rbxassetid://129387143090082 | rbxassetid://135190308151494  |
| Beanbag    | rbxassetid://107753182437622 | rbxassetid://94297978739451   |

## MarketStall

The lobby shop stall (Upgrades, Cosmetics, Store) is the user's own textured Blender model
(`Market Stall.blend`, sources in the project's `market_stall/` folder), exported as GLB
(`MarketStall.glb`, all 9 meshes, BakeUV first) and uploaded as Model asset rbxassetid://92442242039796.
In Studio it is `ServerStorage.Assets.Lobby.MarketStall`: one Model of anchored MeshParts with
SurfaceAppearances (colour, normal, roughness), scaled 1 m = 3.57 studs (about 23 x 21 x 20 studs),
pivot at the base centre, counter facing -Z. Posters and shelving don't collide. It replaced the
old procedural ShopStall prop, which is no longer used.

`src/server/World/LobbyBuilder.luau` places them from `src/shared/Config/Lobby.luau`. Shop names,
board titles and leaderboard rows are SurfaceGui text drawn on in Roblox.
