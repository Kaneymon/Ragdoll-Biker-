# Biker items

The four biker items from the Biker tab of the Upgrades window: Arm Bands, Baby Oil, Cardboard Wings and the
Aura Farmer Cape. They are built headlessly in Blender by `tools/biker_items_blender.py`:

```powershell
& "C:\Program Files\Blender Foundation\Blender 5.1\blender.exe" -b --factory-startup --python tools/biker_items_blender.py
```

Set `BIKER_ITEMS_FAST=1` for a quick, low-sample build. The script rebuilds everything in this folder.

![Arm Bands](thumbs/ArmBand_Thumb.png) ![Baby Oil](thumbs/BabyOil_Thumb.png)
![Cardboard Wings](thumbs/CardboardWings_Thumb.png) ![Aura Farmer Cape](thumbs/AuraCape_Thumb.png)

## Files

| Item (`Config/BikerItems` id) | Mesh | Textures | Thumbnail | Tris |
|---|---|---|---|---|
| Arm Bands (`armbands`) | `ArmBand.fbx` (one band, worn on both arms) | `ArmBand_Color.png`, `ArmBand_Normal.png` (512) | `thumbs/ArmBand_Thumb.png` | 776 |
| Baby Oil (`babyoil`) | `BabyOil.fbx` | `BabyOil_Color.png`, `BabyOil_Normal.png` (512) | `thumbs/BabyOil_Thumb.png` | 1056 |
| Cardboard Wings (`wings`) | `CardboardWings.fbx` | `CardboardWings_Color.png`, `CardboardWings_Normal.png` (1024) | `thumbs/CardboardWings_Thumb.png` | 1832 |
| Aura Farmer Cape (`cape`) | `AuraCape.fbx`, skinned to the `CapeRig` armature (CapeRoot, Cape1..Cape5) | `AuraCape_Color.png`, `AuraCape_Normal.png` (1024) | `thumbs/AuraCape_Thumb.png` | 1536 |

Also here:

- `manifest.json`: each mesh's size and bounding-box centre in studs, plus the cape's bones. These are already copied
  into `Config/BikerItemModels`.
- `BikerItems.blend`: the scene, for edits.
- `thumbs/`: 512 × 512 PNGs with a transparent background. All four use the same 3/4 back angle and the same lights.

## Scale and axes

- 1 Blender unit = 1 stud. The models are sized for the classic body (R15 UpperTorso 2 × 1.6 × 1). In game they
  scale with the body part they sit on.
- The models are built in "item space": x = the wearer's right, y = up, z = the wearer's back. The origin is the
  point where the item is mounted (`Config/BikerItemModels` mounts). The FBX export (forward −Z, up Y) should make
  an imported item come into Studio with that orientation and need no turning. This hasn't been tried in Studio
  yet.
- Import scale doesn't matter: `World/BikerItems` resizes each mesh (and the cape's bones) to `mesh.size`.
- Roblox recentres a mesh on its bounding box. `World/BikerItems` puts it back using `mesh.centre` from the manifest.

## Uploading (in Studio) and where each id goes

The game works without any of this: until a mesh is set, every item is a placeholder built from parts. Write ids
as `"rbxassetid://<id>"`.

1. **Thumbnails** (4 images). Upload each `thumbs/*_Thumb.png` as an Image and put the id in the item's `thumb`
   in `src/shared/Config/BikerItems.luau`.
2. **Aura Farmer Cape** (it must come with its bones). In Studio, use the 3D Importer to import `AuraCape.fbx`
   with its rig. Check that the import keeps the Cape1..Cape5 bones and that the mesh is skinned. Add a
   SurfaceAppearance (ColorMap = `AuraCape_Color.png`, NormalMap = `AuraCape_Normal.png`) to the MeshPart.
   Rename the result `AuraCape` and put it in **`ServerStorage.Assets.BikerItems`**. It can be a MeshPart or a
   Model holding one. Leave `mesh.meshId` empty.
3. **The other three meshes.** Pick one route per item:
   - **Template (recommended):** import the FBX the same way. Name it after `template` in
     `Config/BikerItemModels` (`ArmBand`, `BabyOil` or `CardboardWings`), give it its SurfaceAppearance and put it
     in `ServerStorage.Assets.BikerItems`. A template there always wins over the ids.
   - **Ids:** upload the FBX as a Mesh, and the two PNGs as Images. Put the ids in
     `Config/BikerItemModels` → `items.<id>.mesh`: `meshId`, `colorMap` and `normalMap`. The server makes the
     MeshPart at runtime with `AssetService:CreateMeshPartAsync` and `CreateSurfaceAppearanceAsync`. The cape's
     bones are added from `bones` if the mesh comes without them, but a runtime mesh may not keep its skinning.
     That is why the cape uses a template.

| File | Goes to |
|---|---|
| `thumbs/ArmBand_Thumb.png` | `Config/BikerItems` armbands `thumb` |
| `thumbs/BabyOil_Thumb.png` | `Config/BikerItems` babyoil `thumb` |
| `thumbs/CardboardWings_Thumb.png` | `Config/BikerItems` wings `thumb` |
| `thumbs/AuraCape_Thumb.png` | `Config/BikerItems` cape `thumb` |
| `AuraCape.fbx` + `AuraCape_Color.png` + `AuraCape_Normal.png` | template `ServerStorage.Assets.BikerItems.AuraCape` (SurfaceAppearance on it) |
| `ArmBand.fbx` + its 2 PNGs | template `ServerStorage.Assets.BikerItems.ArmBand`, or `Config/BikerItemModels` armbands `mesh.meshId` / `colorMap` / `normalMap` |
| `BabyOil.fbx` + its 2 PNGs | template `...BikerItems.BabyOil`, or babyoil `mesh.*` |
| `CardboardWings.fbx` + its 2 PNGs | template `...BikerItems.CardboardWings`, or wings `mesh.*` |

After uploading, check each item on an R15 and an R6 rider: on the bike, in a ragdoll and with a popped limb.
The cape should hang at rest and stream out behind at speed (`Controllers/CapeFlutter`, tuning in
`Config/BikerItemModels` → `Cape`).
