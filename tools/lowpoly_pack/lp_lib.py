"""LowPoly asset pack: shared helpers (run inside Blender, see build_pack.py).

Units are studs (1 Blender unit = 1 stud), up = +Z, front = -Y, origin = middle of the base.
Every asset uses ONE material with the shared palette texture (LowPoly_Palette.png). Each row of the
palette is one colour as a smooth ramp from shadow (left) to highlight (right). A face's UVs sit on
its colour's row, and the column picks the shade, so faces get facet-to-facet variation and can be
shaded per corner (grass blades dark at the root, light at the tip) without any extra textures.
In Roblox: upload the palette once and use it as every MeshPart's TextureID.
"""
import math
import os
import random
import zlib

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector
from mathutils import noise as mnoise

PACK = r"C:\Users\kgkan\Documents\Blender Exports and Saves\fbx files\Ragdoll Biker\LowPolyPack"

# --- palette ---------------------------------------------------------------------------------------
# (key, sRGB 0-255). Order = row order in the texture (64 rows per column block, 2 blocks).
PALETTE = [
    # nature
    ("grass", (96, 166, 50)), ("grass_light", (150, 198, 66)), ("grass_dark", (50, 110, 40)),
    ("pine", (38, 112, 66)), ("pine_light", (78, 152, 74)), ("pine_dark", (22, 70, 50)),
    ("leaf", (94, 152, 54)), ("leaf_light", (140, 186, 70)), ("leaf_dark", (56, 110, 44)),
    ("leaf_autumn", (214, 128, 46)), ("leaf_yellow", (226, 186, 60)),
    ("bark", (104, 72, 50)), ("bark_dark", (66, 46, 36)), ("bark_grey", (120, 112, 104)),
    ("wood_cut", (226, 190, 136)), ("wood_ring", (178, 128, 80)), ("moss", (118, 146, 52)),
    ("dirt", (142, 108, 76)), ("dirt_dark", (98, 76, 58)), ("ground_dust", (156, 136, 116)),
    ("flower_yellow", (252, 208, 40)), ("flower_white", (246, 246, 240)), ("flower_purple", (150, 98, 214)),
    ("flower_red", (226, 54, 46)), ("flower_pink", (242, 138, 182)), ("flower_blue", (88, 140, 232)),
    ("flower_orange", (246, 140, 40)), ("mushroom_red", (214, 44, 40)),
    # rock / water / snow
    ("rock_warm", (184, 168, 150)), ("rock_warm_light", (214, 200, 182)), ("rock_warm_dark", (128, 116, 106)),
    ("rock_cool", (204, 208, 214)), ("rock_grey", (136, 140, 146)), ("rock_dark", (84, 86, 92)),
    ("snow", (240, 246, 252)), ("ice", (196, 226, 244)),
    ("water", (66, 150, 194)), ("water_deep", (36, 98, 150)), ("water_foam", (214, 240, 250)),
    # building walls
    ("wall_ochre", (234, 170, 58)), ("wall_blue", (52, 104, 196)), ("wall_rose", (180, 104, 100)),
    ("wall_terracotta", (214, 104, 62)), ("wall_cream", (238, 224, 190)), ("wall_brick", (162, 74, 56)),
    ("wall_sage", (138, 172, 142)), ("wall_grey", (170, 174, 180)), ("wall_mint", (150, 206, 190)),
    ("wall_lilac", (176, 150, 200)),
    # roofs / trim / doors
    ("roof_orange", (226, 106, 50)), ("roof_brown", (120, 82, 66)), ("roof_slate", (80, 88, 106)),
    ("roof_red", (178, 62, 50)), ("roof_green", (70, 120, 96)),
    ("trim_white", (244, 240, 232)), ("trim_cream", (226, 210, 176)), ("trim_dark", (70, 64, 62)),
    ("glass", (62, 96, 132)), ("glass_light", (150, 196, 226)), ("glass_lit", (255, 214, 130)),
    ("curtain", (236, 226, 196)),
    ("door_wood", (132, 82, 50)), ("door_green", (40, 102, 72)), ("door_red", (176, 44, 44)),
    ("door_blue", (40, 70, 130)),
    # block 2: street
    ("awning_yellow", (242, 196, 86)), ("awning_red", (212, 60, 56)), ("awning_green", (52, 138, 90)),
    ("awning_blue", (56, 110, 190)),
    ("asphalt", (76, 78, 84)), ("asphalt_dark", (54, 56, 62)), ("asphalt_light", (100, 102, 108)),
    ("road_white", (238, 238, 232)), ("road_yellow", (242, 196, 48)),
    ("paving", (194, 190, 182)), ("paving_dark", (160, 156, 150)), ("curb", (156, 156, 154)),
    ("concrete", (178, 174, 166)), ("cobble", (150, 148, 146)),
    ("metal_dark", (44, 46, 52)), ("metal", (152, 158, 164)), ("metal_light", (204, 208, 212)),
    ("black", (28, 28, 32)), ("gold", (214, 170, 62)), ("rubber", (36, 36, 38)),
    ("red_post", (206, 30, 36)), ("bin_green", (44, 118, 70)), ("bin_blue", (44, 84, 160)),
    ("sign_blue", (30, 90, 190)), ("sign_red", (216, 30, 36)), ("sign_white", (246, 246, 246)),
    ("hazard_yellow", (250, 200, 30)), ("cone_orange", (246, 110, 30)),
    ("light_red", (255, 60, 40)), ("light_amber", (255, 172, 30)), ("light_green", (70, 236, 120)),
    ("lamp_glow", (255, 232, 168)), ("pole_wood", (120, 92, 66)), ("insulator", (232, 232, 226)),
    ("cabinet_green", (40, 86, 64)), ("plastic_grey", (120, 124, 130)),
]
IDX = {k: i for i, (k, _) in enumerate(PALETTE)}
ROWS, BLOCKS, ROW_PX, BLOCK_W = 64, 2, 16, 256
MARGIN = 3.0 / BLOCK_W
FMIN, FMAX = 0.45, 1.5  # shade factor range across a row (1.0 = the colour as listed)
assert len(PALETTE) <= ROWS * BLOCKS, len(PALETTE)


def shade_rgb(rgb, f):
    if f <= 1.0:
        return tuple(c * f for c in rgb)
    t = (f - 1.0) / (FMAX - 1.0) * 0.6
    return tuple(c + (255 - c) * t for c in rgb)


def uv_of(key, f):
    i = IDX[key]
    blk, row = divmod(i, ROWS)
    t = (min(max(f, FMIN), FMAX) - FMIN) / (FMAX - FMIN)
    return ((blk + MARGIN + t * (1 - 2 * MARGIN)) / BLOCKS, 1.0 - (row + 0.5) / ROWS)


def make_palette():
    import numpy as np
    w, h = BLOCK_W * BLOCKS, ROW_PX * ROWS
    arr = np.full((h, w, 4), 0.5, dtype=np.float32)
    arr[..., 3] = 1.0
    xs = (np.arange(BLOCK_W) + 0.5) / BLOCK_W
    fs = FMIN + np.clip((xs - MARGIN) / (1 - 2 * MARGIN), 0, 1) * (FMAX - FMIN)
    for i, (_, rgb) in enumerate(PALETTE):
        blk, row = divmod(i, ROWS)
        cols = np.clip(np.array([shade_rgb(rgb, f) for f in fs]) / 255.0, 0, 1)
        y0 = h - (row + 1) * ROW_PX  # Blender pixel rows start at the bottom
        arr[y0:y0 + ROW_PX, blk * BLOCK_W:(blk + 1) * BLOCK_W, :3] = cols[None, :, :]
    os.makedirs(PACK, exist_ok=True)
    path = os.path.join(PACK, "LowPoly_Palette.png")
    tmp = bpy.data.images.new("LowPoly_Palette_gen", w, h, alpha=False)
    tmp.pixels.foreach_set(arr.ravel())
    tmp.filepath_raw = path
    tmp.file_format = "PNG"
    tmp.save()
    bpy.data.images.remove(tmp)
    img = bpy.data.images.get("LowPoly_Palette.png")
    if img:
        img.filepath = path
        img.reload()
    else:
        img = bpy.data.images.load(path)
    return img


def _material(name, emission=0.0, alpha=1.0):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    try:
        mat.use_nodes = True
    except Exception:
        pass
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.get("LowPoly_Palette.png")
    tex.interpolation = "Linear"
    nt.links.new(tex.outputs[0], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs[0], out.inputs[0])
    bsdf.inputs["Roughness"].default_value = 0.2 if alpha < 1 else 0.85
    for nm, val in (("Specular IOR Level", 0.25), ("Specular", 0.25)):
        if nm in bsdf.inputs:
            bsdf.inputs[nm].default_value = val
    if emission > 0:
        nt.links.new(tex.outputs[0], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission
    if alpha < 1:
        bsdf.inputs["Alpha"].default_value = alpha
        try:
            mat.surface_render_method = "BLENDED"
        except Exception:
            pass
    tex.location, bsdf.location, out.location = (-400, 0), (-100, 0), (250, 0)
    return mat


def materials():
    return {
        "palette": _material("LowPolyPalette"),
        "glow": _material("LowPolyPalette_Glow", emission=4.0),
        "water": _material("LowPolyPalette_Water", alpha=0.78),
        "glass": _material("LowPolyPalette_Glass", alpha=0.45),
    }


# --- maths helpers ---------------------------------------------------------------------------------
def rng_for(name):
    return random.Random(zlib.crc32(name.encode()))


def TRS(loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    s = Vector(scale) if hasattr(scale, "__len__") else Vector((scale, scale, scale))
    return Matrix.LocRotScale(Vector(loc), Euler(rot), s)


def aim(a, b):
    """Matrix putting local +Z on the line a->b (origin at a) and the line's length."""
    a, b = Vector(a), Vector(b)
    d = b - a
    q = d.normalized().to_track_quat("Z", "Y" if abs(d.normalized().y) < 0.99 else "X")
    return Matrix.Translation(a) @ q.to_matrix().to_4x4(), d.length


def lerp(a, b, t):
    return a + (b - a) * t


def polar(r, a, z=0.0):
    return Vector((r * math.cos(a), r * math.sin(a), z))


# --- bmesh primitives ------------------------------------------------------------------------------
def bm_cube(sx, sy, sz):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    return bm


def bm_cyl(r1, r2, h, sides, caps=True, base=True):
    """Cylinder / cone along +Z; base=True puts its bottom at z=0."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=caps, cap_tris=False, segments=sides, radius1=r1, radius2=max(r2, 0.0), depth=h)
    if base:
        bmesh.ops.translate(bm, vec=(0, 0, h / 2), verts=bm.verts)
    if r2 <= 0:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    return bm


def bm_ico(r, sub=1):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    return bm


def bm_hull(points):
    bm = bmesh.new()
    for p in points:
        bm.verts.new(p)
    bmesh.ops.convex_hull(bm, input=bm.verts[:])
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    return bm


def bm_grid(nx, ny, sx, sy):
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=nx, y_segments=ny, size=1.0)
    bmesh.ops.scale(bm, vec=(sx / 2, sy / 2, 1), verts=bm.verts)
    return bm


def bm_prism(pts, h):
    """Extrude a CCW 2D polygon (seen from above) from z=0 to z=h."""
    bm = bmesh.new()
    bot = [bm.verts.new((p[0], p[1], 0)) for p in pts]
    top = [bm.verts.new((p[0], p[1], h)) for p in pts]
    bm.faces.new(top)
    bm.faces.new(list(reversed(bot)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    return bm


def jitter(bm, rng, amount, keep_base=None):
    for v in bm.verts:
        if keep_base is not None and v.co.z <= keep_base:
            continue
        v.co += Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * amount


def bands(bm, normal, start, step, count):
    """Slice every face with parallel planes (used for roof tile courses / paving rows)."""
    n = Vector(normal).normalized()
    for i in range(count):
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=n * (start + i * step), plane_no=n)


# --- mesh builder ----------------------------------------------------------------------------------
_BOX_FACES = {  # local-axis box faces, wound CCW from outside (see Mesh.box)
    "-x": ((0, 0, 0), (0, 0, 1), (0, 1, 1), (0, 1, 0)),
    "+x": ((1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)),
    "-y": ((0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)),
    "+y": ((0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)),
    "-z": ((0, 0, 0), (0, 1, 0), (1, 1, 0), (1, 0, 0)),
    "+z": ((0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)),
}


class Mesh:
    """Collects faces with a palette key + shade per face (and optional shade per corner).

    kind: 'palette' (default), 'glow' (lights: set Material = Neon in Roblox), 'water', 'glass'.
    ao=(height, strength): corners near z=0 get darker (cheap ground contact shadow).
    """

    def __init__(self, part="Main", kind="palette", jit=0.05, ao=None):
        self.part, self.kind, self.jit, self.ao = part, kind, jit, ao
        self.V, self.F = [], []

    # raw
    def v(self, co):
        self.V.append(Vector(co))
        return len(self.V) - 1

    def face(self, idx, key, shade=0.0, grad=None, jit=None):
        assert key in IDX, key
        self.F.append((tuple(idx), key, shade, grad, self.jit if jit is None else jit))

    def poly(self, pts, key, shade=0.0, T=None, gradfn=None, jit=None):
        cos = [(T @ Vector(p)) if T is not None else Vector(p) for p in pts]
        idx = [self.v(c) for c in cos]
        self.face(idx, key, shade, [gradfn(c) for c in cos] if gradfn else None, jit)

    def card(self, pts, key, shade=0.0, T=None, back_shade=-0.08, gradfn=None, jit=None):
        """Double-sided flat polygon (Roblox culls back faces)."""
        self.poly(pts, key, shade, T, gradfn, jit)
        self.poly(list(reversed(pts)), key, shade + back_shade, T, gradfn, jit)

    def box(self, x0, x1, y0, y1, z0, z1, key, shade=0.0, T=None, skip=(), jit=None, shades=None, gradfn=None):
        """Axis box in local space (T maps local->world). skip = faces to leave out ('-z', '+y', ...).
        shades = {'+z': 0.05, ...} extra shade per side."""
        xs, ys, zs = (x0, x1), (y0, y1), (z0, z1)
        for side, corners in _BOX_FACES.items():
            if side in skip:
                continue
            pts = [(xs[i], ys[j], zs[k]) for (i, j, k) in corners]
            s = shade + (shades.get(side, 0.0) if shades else 0.0)
            self.poly(pts, key, s, T, gradfn, jit)

    def add_bm(self, bm, key, T=None, shade=0.0, jit=None, keyfn=None, shadefn=None, gradfn=None, recalc=True):
        """Merge a bmesh. keyfn/shadefn(face) -> key / extra shade (None = default); gradfn(co) per corner."""
        if T is not None:
            bmesh.ops.transform(bm, matrix=T, verts=bm.verts)
        if recalc:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.verts.index_update()
        bm.normal_update()
        base = len(self.V)
        self.V.extend(v.co.copy() for v in bm.verts)
        for f in bm.faces:
            k = (keyfn(f) if keyfn else None) or key
            s = shade + ((shadefn(f) or 0.0) if shadefn else 0.0)
            g = [gradfn(v.co) for v in f.verts] if gradfn else None
            self.face([base + v.index for v in f.verts], k, s, g, jit)
        bm.free()

    # common parts
    def cyl(self, r1, r2, h, sides, key, T=None, caps=True, **kw):
        self.add_bm(bm_cyl(r1, r2, h, sides, caps), key, T=T, **kw)

    def tube(self, a, b, r, sides, key, r2=None, caps=True, **kw):
        T, L = aim(a, b)
        self.add_bm(bm_cyl(r, r if r2 is None else r2, L, sides, caps), key, T=T, **kw)

    def ico(self, r, key, T=None, sub=1, rng=None, jit_amt=0.0, squash=1.0, floor=None, **kw):
        bm = bm_ico(r, sub)
        if rng and jit_amt:
            jitter(bm, rng, jit_amt * r)
        for v in bm.verts:
            v.co.z *= squash
            if floor is not None and v.co.z < floor:
                v.co.z = floor
        self.add_bm(bm, key, T=T, **kw)

    # result
    def build(self, name, coll, mats, seed=0):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(v) for v in self.V], [], [f[0] for f in self.F])
        uv = me.uv_layers.new(name="UVMap")
        rng = random.Random(seed)
        ao_h, ao_s = self.ao if self.ao else (1.0, 0.0)
        for poly, (idx, key, shade, grad, jit) in zip(me.polygons, self.F):
            fj = rng.uniform(-jit, jit)
            for n, li in enumerate(poly.loop_indices):
                f = 1.0 + shade + fj + (grad[n] if grad else 0.0)
                if ao_s:
                    z = self.V[idx[n]].z
                    f -= ao_s * max(0.0, 1.0 - max(z, 0.0) / ao_h)
                uv.data[li].uv = uv_of(key, f)
        me.validate(clean_customdata=False)
        try:
            me.shade_flat()
        except AttributeError:
            for p in me.polygons:
                p.use_smooth = False
        me.materials.append(mats[self.kind])
        obj = bpy.data.objects.new(name, me)
        coll.objects.link(obj)
        tri = obj.modifiers.new("Triangulate", "TRIANGULATE")
        tri.quad_method = "BEAUTY"
        return obj


# --- asset registry / scene ------------------------------------------------------------------------
ASSETS = {}  # name -> (category, fn)
CATEGORIES = ["Nature", "Rocks", "Water", "Paths", "Buildings", "BuildingParts", "Roads", "StreetProps"]


def asset(category):
    def deco(fn):
        ASSETS[fn.__name__] = (category, fn)
        return fn
    return deco


def category_collection(cat):
    root = bpy.data.collections.get("LowPolyPack")
    if root is None:
        root = bpy.data.collections.new("LowPolyPack")
        bpy.context.scene.collection.children.link(root)
    c = bpy.data.collections.get("LP_" + cat)
    if c is None:
        c = bpy.data.collections.new("LP_" + cat)
        root.children.link(c)
    return c


def remove_asset(name):
    obj = bpy.data.objects.get(name)
    if obj is None:
        return
    for o in [obj] + list(obj.children_recursive):
        me = o.data if o.type == "MESH" else None
        bpy.data.objects.remove(o, do_unlink=True)
        if me is not None and me.users == 0:
            bpy.data.meshes.remove(me)


def tri_count(obj):
    n = 0
    for o in [obj] + list(obj.children_recursive):
        if o.type == "MESH":
            n += sum(len(p.vertices) - 2 for p in o.data.polygons)
    return n


def build_asset(name, mats):
    cat, fn = ASSETS[name]
    old = bpy.data.objects.get(name)
    loc = old.location.copy() if old else Vector()
    remove_asset(name)
    res = fn()
    parts = list(res) if isinstance(res, (list, tuple)) else [res]
    coll = category_collection(cat)
    seed = zlib.crc32(name.encode())
    if len(parts) == 1:
        root = parts[0].build(name, coll, mats, seed)
    else:
        root = bpy.data.objects.new(name, None)
        root.empty_display_size = 2
        coll.objects.link(root)
        for i, p in enumerate(parts):
            o = p.build(f"{name}_{p.part}", coll, mats, seed + i)
            o.parent = root
    root.location = loc
    root["lp_category"] = cat
    root["lp_tris"] = tri_count(root)
    return root


def bounds(root):
    lo = Vector((1e9, 1e9, 1e9))
    hi = -lo
    for o in [root] + list(root.children_recursive):
        if o.type != "MESH":
            continue
        for v in o.data.vertices:
            w = o.matrix_local @ v.co if o.parent else v.co
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    return lo, hi


def layout(cat, y0, gap=6.0, row_width=420.0):
    """Lay a category's assets out in rows starting at y0 (front row nearest -Y)."""
    names = [n for n, (c, _) in ASSETS.items() if c == cat and bpy.data.objects.get(n)]
    x, y, row_depth = 0.0, y0, 0.0
    for n in names:
        root = bpy.data.objects[n]
        lo, hi = bounds(root)
        w, d = hi.x - lo.x, hi.y - lo.y
        if x > 0 and x + w > row_width:
            x, y, row_depth = 0.0, y + row_depth + gap, 0.0
        root.location = (x - lo.x, y - lo.y, 0)
        x += w + gap
        row_depth = max(row_depth, d)
    return y + row_depth + gap * 3


def export_asset(root, folder):
    path = os.path.join(PACK, folder)
    os.makedirs(path, exist_ok=True)
    objs = [root] + list(root.children_recursive)
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = root
    old = root.location.copy()
    root.location = (0, 0, 0)
    bpy.context.view_layer.update()
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(path, root.name + ".fbx"), use_selection=True,
        object_types={"MESH", "EMPTY"}, apply_unit_scale=True, use_mesh_modifiers=True,
        mesh_smooth_type="FACE", path_mode="COPY", embed_textures=True, bake_anim=False,
        add_leaf_bones=False)
    root.location = old
    for o in objs:
        o.select_set(False)
