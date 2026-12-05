"""Builds the lobby FOUNTAIN: a 12-sided sandstone basin, a pedestal of stacked blue-grey boulders
and, on top, a gold trophy statue of a biker doing a "Superman" on the BMX.

Run headless from the repo root (Blender 5.1 or newer):
    blender -b --python tools/fountain_blender.py
(on the dev PC: "C:\\Program Files\\Blender Foundation\\Blender 5.1\\blender.exe" -b --python ...)

It only reads repo files:
  assets/models/BMX.blend                           the game's BMX (the statue's bike)
  assets/models/lowpoly_pack/LowPolyAssetPack.blend  the pack's rock meshes (the pedestal)
  assets/models/lowpoly_pack/LowPoly_Palette.png     the shared palette texture
  tools/lowpoly_pack/lp_lib.py, lp_rocks.py          the pack's palette-UV and rock helpers
and writes assets/models/fountain/:
  Fountain.blend, Fountain.glb, Fountain.fbx   exactly three meshes: Basin, Plinth, Statue
  Fountain_preview.png, Fountain_side.png      Eevee previews (back faces culled, like Roblox)

Like the low-poly pack, every face's UVs sit on one swatch of LowPoly_Palette.png (a row = one
colour, the column = the shade), so in Studio each MeshPart uses the already-uploaded palette
(rbxassetid://92573730532180), Color white, SmoothPlastic, and no new texture is needed.
Units are studs (1 Blender unit = 1 stud), up = +Z, front = -Y (Roblox +Z after import), and all
three meshes have their origin at (0, 0, 0) = the fountain's base centre on the deck.
The sizes below are mirrored in src/shared/Config/Event.luau (fountain): keep the two in step.
"""
import math
import os
import types

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
OUT = os.path.join(REPO, "assets", "models", "fountain")
PACK = os.path.join(REPO, "assets", "models", "lowpoly_pack")
BMX_BLEND = os.path.join(REPO, "assets", "models", "BMX.blend")

# --- sizes (studs) -----------------------------------------------------------------------------------
SIDES = 12            # basin: 12-sided ring, radii measured to the corners (flats are cos 15 deg = 0.966 of that)
RADIUS = 18.0         # outer
RIM_TOP = 2.6
RIM_WIDTH = 2.2
INNER = RADIUS - RIM_WIDTH  # 15.8
FLOOR_TOP = 0.4       # solid floor inside the rim; the water (z = 2.0) is an in-game part, not in the mesh
NOZZLE_RADIUS = 13.5  # 8 jet nozzles on the floor at 0, 45, ... 315 degrees
NOZZLE_TILT = 28.0    # degrees in from straight up (Config/Event jets.tilt)
PLINTH_TOP = 8.0      # flat top of the boulder pedestal; the bike's tyres stand on it
PLINTH_TOP_R = 6.0
PLINTH_BASE_R = 7.0
BIKE_SCALE = 7.7      # BMX.blend metres -> studs: about 12.5 studs long (2.2x the in-game bike)
RIDER_SCALE = 2.1     # R15 studs -> statue studs (about the same 2.2x as the bike)
TYRE_SINK = 0.12      # the tyres sit this far into the plinth top (no touching coplanar faces)
STATUE_MAX_Z = 22.0   # the countdown sign hovers at z = 30 in game

# Superman pose (src/shared/Config/Poses.luau): body off the seat and pitched forward to nearly flat,
# hands on the grips, legs straight out behind and slightly apart.
TORSO_PITCH = 75.0    # degrees forward from upright (Poses: -75 about X)
ARM_DROP = 28.0       # the straight arms point this far below level, from the shoulders to the grips
LEG_SPREAD = 8.0      # degrees out to each side (Poses: hips z = -8 / 8)
HEAD_TILT = 40.0      # head tipped back so the face looks forward along the bike
TOE_POINT = 60.0      # 0 = R15 rest (toes along the belly), 90 = toes pointed straight back

# --- the pack's helpers --------------------------------------------------------------------------------
lp = types.ModuleType("lp_fountain")
for _mod in ("lp_lib.py", "lp_rocks.py"):
    _path = os.path.join(HERE, "lowpoly_pack", _mod)
    exec(compile(open(_path, encoding="utf-8").read(), _path, "exec"), lp.__dict__)

BLUE_GREY = ("wall_grey", "rock_grey", "rock_dark")  # pedestal: light tops, mid sides, dark undersides
ROCK_REMAP = {  # the pack's rocks are warm (or snow-capped): their palette rows move to blue-grey
    "rock_warm_light": "wall_grey", "rock_warm": "rock_grey", "rock_warm_dark": "rock_dark",
    "snow": "wall_grey", "rock_cool": "wall_grey", "rock_grey": "rock_grey",
}
BIKE_SHADE = {"BMX_Tire": -0.3, "BMX_Frame": -0.04, "BMX_Accent": 0.04, "BMX_Metal": -0.1, "BMX_Seat": -0.2}
LIGHT = Vector((0.35, -0.5, 0.8)).normalized()


def metal(n):
    """Extra shade for a gold face from its normal: bright tops, darker undersides (a polished look)."""
    return 0.14 * n.z + 0.06 * n.dot(LIGHT)


# --- scene -------------------------------------------------------------------------------------------
def reset_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for block in (bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.cameras, bpy.data.lights,
                  bpy.data.collections, bpy.data.node_groups):
        for item in list(block):
            block.remove(item)
    for lib in list(bpy.data.libraries):
        bpy.data.libraries.remove(lib)


class Src:
    """Geometry copied out of another .blend (object transform applied): verts, faces, UVs, materials."""

    def __init__(self, me, matrix):
        self.verts = [matrix @ v.co for v in me.vertices]
        self.faces = [tuple(p.vertices) for p in me.polygons]
        uv = me.uv_layers.active
        self.uvs = [[tuple(uv.data[li].uv) for li in p.loop_indices] for p in me.polygons] if uv else None
        names = [m.name.split(".")[0] if m else "" for m in me.materials]
        self.mats = [names[p.material_index] if p.material_index < len(names) else "" for p in me.polygons]

    def bounds(self, faces=None):
        idx = {j for i in (faces if faces is not None else range(len(self.faces))) for j in self.faces[i]}
        lo = Vector([min(self.verts[j][a] for j in idx) for a in range(3)])
        hi = Vector([max(self.verts[j][a] for j in idx) for a in range(3)])
        return lo, hi


def read_blend(path, objects=(), meshes=()):
    """{name: Src} for the named objects / meshes of another .blend. Everything it appended (objects,
    meshes, their materials and images) is removed again, so none of it reaches Fountain.blend."""
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in objects if n in src.objects]
        dst.meshes = [n for n in meshes if n in src.meshes]
    out = {}
    for ob in dst.objects:
        out[ob.name] = Src(ob.data, ob.matrix_basis.copy())
    for me in dst.meshes:
        out[me.name] = Src(me, Matrix())
    missing = [n for n in list(objects) + list(meshes) if n not in out]
    assert not missing, f"not found in {path}: {missing}"
    reset_scene()
    return out


def face_normal(pts):
    n = Vector()
    for a, b in zip(pts, pts[1:] + pts[:1]):
        n += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
    return n.normalized()


def add_src(m, src, T, style, jit=None):
    """Merge copied geometry into a pack Mesh. style(face index, world normal) -> (key, shade, grad)."""
    base = len(m.V)
    pts = [T @ v for v in src.verts]
    m.V.extend(pts)
    for i, f in enumerate(src.faces):
        key, shade, grad = style(i, face_normal([pts[j] for j in f]))
        m.face([base + j for j in f], key, shade, grad, jit)
    return base, len(m.V)


def palette_at(u, v):
    """(palette key, shade factor) of a UV on LowPoly_Palette.png (the inverse of lp.uv_of)."""
    blk = min(int(u * lp.BLOCKS), lp.BLOCKS - 1)
    row = min(int((1.0 - v) * lp.ROWS), lp.ROWS - 1)
    t = (u * lp.BLOCKS - blk - lp.MARGIN) / (1 - 2 * lp.MARGIN)
    return lp.PALETTE[blk * lp.ROWS + row][0], lp.FMIN + min(max(t, 0.0), 1.0) * (lp.FMAX - lp.FMIN)


# --- basin ---------------------------------------------------------------------------------------------
def ngon_ring(r, z):
    """The 12 corners (radius r, corners at 15 + 30k degrees so a flat faces each axis) and the middle
    of each side between them: 24 points, anticlockwise from above."""
    pts = []
    for k in range(SIDES):
        a0 = math.pi / SIDES + 2 * math.pi * k / SIDES
        a1 = a0 + 2 * math.pi / SIDES
        c0 = Vector((r * math.cos(a0), r * math.sin(a0), z))
        c1 = Vector((r * math.cos(a1), r * math.sin(a1), z))
        pts += [c0, (c0 + c1) / 2]
    return pts


# The basin's cross-section, walked anticlockwise round the solid (outside up, over the rim, down the
# inside, in along the floor), so every face points out. (corner radius, z, style of the band from this
# point to the next): (palette key, shade) or "blocks" (two courses of staggered stone blocks).
PROFILE = [
    (17.7, 0.0, ("ground_dust", -0.04)),    # base step, side
    (17.7, 0.5, ("ground_dust", 0.06)),     # base step, top
    (17.3, 0.5, "blocks"),                  # outer wall, lower course
    (17.3, 1.32, "blocks"),                 # outer wall, upper course
    (17.3, 2.15, ("trim_cream", -0.32)),    # coping underside
    (RADIUS, 2.15, ("trim_cream", -0.12)),  # coping, outer face
    (RADIUS, 2.42, ("trim_cream", -0.04)),  # coping, outer chamfer
    (17.82, RIM_TOP, ("trim_cream", -0.02)),  # rim top (kids sit here)
    (15.75, RIM_TOP, ("trim_cream", -0.08)),  # coping, inner chamfer
    (15.6, 2.47, ("trim_cream", -0.16)),    # coping, inner face
    (15.6, 2.15, ("trim_cream", -0.32)),    # lip underside (just above the water at 2.0)
    (INNER, 2.15, ("wood_cut", -0.22)),     # inner wall, under water
    (INNER, FLOOR_TOP, ("rock_warm", -0.1)),  # floor, outer ring
    (9.0, FLOOR_TOP, None),                 # floor centre: a fan to the middle
]


def basin(mats):
    m = lp.Mesh("Basin", jit=0.035)
    rings = [[m.v(p) for p in ngon_ring(r, z)] for r, z, _ in PROFILE]
    n = len(rings[0])
    for i in range(len(PROFILE) - 1):
        style = PROFILE[i][2]
        for k in range(n):
            k1 = (k + 1) % n
            if style == "blocks":
                key, shade = "wood_cut", (-0.1 if (k + i) % 2 else -0.2)
            else:
                key, shade = style
            m.face((rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k]), key, shade)
    bottom, floor = m.v((0, 0, PROFILE[0][1])), m.v((0, 0, PROFILE[-1][1]))
    for k in range(n):
        k1 = (k + 1) % n
        m.face((bottom, rings[0][k1], rings[0][k]), "rock_warm", -0.3)
        m.face((floor, rings[-1][k], rings[-1][k1]), "rock_warm", -0.12)

    # jet nozzles: a stone collar with a gold nozzle tilted in towards the statue (tips below z = 1.9)
    tops = lambda f: 0.1 if f.normal.z > 0.5 else (-0.12 if f.normal.z < -0.5 else 0.0)
    for j in range(8):
        a = math.radians(45 * j)
        out = Vector((math.cos(a), math.sin(a), 0))
        base = out * NOZZLE_RADIUS
        m.cyl(0.85, 0.65, 0.75, 8, "wood_cut", T=lp.TRS(base + Vector((0, 0, 0.2)), (0, 0, a)), shadefn=tops)
        tilt = math.radians(NOZZLE_TILT)
        d = Vector((0, 0, math.cos(tilt))) - out * math.sin(tilt)
        root = base + Vector((0, 0, 0.75))
        m.tube(root, root + d * 0.72, 0.3, 6, "gold", r2=0.24, shadefn=lambda f: metal(f.normal))
        m.tube(root + d * 0.6, root + d * 0.82, 0.34, 6, "gold", shadefn=lambda f: metal(f.normal) + 0.08)
    return m


# --- plinth --------------------------------------------------------------------------------------------
# Pack rocks round a faceted core: (mesh, angle deg, centre radius, base z, scale, extra turn deg).
ROCKS = [
    # bottom ring, sitting on (sunk into) the basin floor
    ("Boulder_Large", 8, 5.0, 0.25, 0.34, 10),
    ("Rock_Meadow_Big", 52, 5.3, 0.25, 0.56, -20),
    ("Boulder_Tall", 92, 5.3, 0.25, 0.42, 30),
    ("Boulder_Large", 135, 5.0, 0.25, 0.33, 80),
    ("Rock_Meadow_Big", 178, 5.3, 0.25, 0.55, 15),
    ("Boulder_Large", 222, 5.0, 0.25, 0.35, -40),
    ("Boulder_Tall", 268, 5.3, 0.25, 0.4, 70),
    ("Rock_Meadow_Big", 312, 5.3, 0.25, 0.58, 45),
    ("Rock_Meadow_B", 30, 6.6, 0.3, 0.9, 0),
    ("Rock_Meadow_A", 200, 6.5, 0.3, 0.75, 60),
    ("Rock_Meadow_B", 290, 6.6, 0.3, 0.8, 120),
    # second tier, resting on the core and the boulders below
    ("Rock_Meadow_Big", 30, 4.6, 2.6, 0.5, 30),
    ("Boulder_Large", 110, 4.5, 2.9, 0.28, -10),
    ("Rock_Meadow_Big", 160, 4.6, 2.6, 0.48, 60),
    ("Boulder_Large", 245, 4.5, 2.9, 0.29, 20),
    ("Rock_Meadow_Big", 330, 4.6, 2.7, 0.5, -30),
    # third tier, just under the top slab
    ("Boulder_Flat", 70, 4.4, 5.0, 0.3, 0),
    ("Boulder_Flat", 200, 4.4, 5.0, 0.28, 40),
    ("Rock_Meadow_A", 285, 4.8, 5.0, 0.95, 10),
    ("Rock_Meadow_A", 0, 4.8, 5.1, 0.9, 80),
]


def plinth(mats, rocks):
    m = lp.Mesh("Plinth", jit=0.07)
    rng = lp.rng_for("FountainPlinth")
    kf, sf = lp.rock_keys(*BLUE_GREY, rng)
    parts = {}

    # core: a faceted frustum the boulders lean on
    pts = []
    for z, r, n, zj in ((0.15, 5.9, 11, 0.0), (3.6, 6.0, 10, 0.4), (6.6, 5.5, 10, 0.3)):
        for i in range(n):
            a = 2 * math.pi * (i + rng.uniform(-0.25, 0.25)) / n
            pts.append(lp.polar(r * rng.uniform(0.9, 1.0), a, z + rng.uniform(-zj, zj)))
    s = len(m.V)
    m.add_bm(lp.bm_hull(pts), "rock_grey", keyfn=kf, shadefn=sf)
    parts["core"] = (s, len(m.V))

    # top slab: a flat-topped boulder, its top one flat face at PLINTH_TOP for the tyres
    pts = []
    for z, f, n in ((PLINTH_TOP, 1.0, 12), (PLINTH_TOP - 0.45, 1.05, 12), (PLINTH_TOP - 1.9, 0.94, 10)):
        for i in range(n):
            a = 2 * math.pi * (i + rng.uniform(-0.2, 0.2)) / n
            pts.append(lp.polar(PLINTH_TOP_R * f * rng.uniform(0.94, 1.0), a, z))
    s = len(m.V)
    cap_kf = lambda f: "wall_grey" if f.normal.z > 0.9 else kf(f)
    m.add_bm(lp.bm_hull(pts), "rock_grey", keyfn=cap_kf, shadefn=sf)
    parts["cap"] = (s, len(m.V))

    def style_for(src):
        def style(i, n):
            uvs = src.uvs[i]
            key = palette_at(*uvs[0])[0]
            fs = [palette_at(*uv)[1] for uv in uvs]
            mean = sum(fs) / len(fs)
            return ROCK_REMAP.get(key, key), mean - 1.0, [f - mean for f in fs]
        return style

    for j, (name, ang, r, z, scale, turn) in enumerate(ROCKS):
        a = math.radians(ang)
        T = lp.TRS(lp.polar(r, a, z), (0, 0, a + math.radians(90 + turn)), scale)
        parts[f"rock{j}_{name}"] = add_src(m, rocks[name], T, style_for(rocks[name]), jit=0.0)
    return m, parts


# --- statue --------------------------------------------------------------------------------------------
def frame_matrix(centre, axis, front):
    """Matrix whose local Z runs along axis, Y towards front (made square to axis), at centre."""
    A = axis.normalized()
    F = (front - A * front.dot(A)).normalized()
    M = Matrix((F.cross(A), F, A)).transposed().to_4x4()
    M.translation = centre
    return M


def block(m, T, centre, axis, front, size, key, shade=0.0, bevel=0.14):
    """A slightly bevelled box: size = (side to side, front to back, along axis)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel * min(size), segments=1, affect="EDGES", profile=0.5,
                    clamp_overlap=True)
    m.add_bm(bm, key, T=T @ frame_matrix(centre, axis, front), shade=shade, shadefn=lambda f: metal(f.normal))


def limb(m, T, a, b, front, w, d, key, shade=0.0):
    block(m, T, (a + b) / 2, b - a, front, (w, d, (b - a).length), key, shade)


def superman(m, T, grip_l, grip_r):
    """A blocky R15-proportioned rider (studs x RIDER_SCALE) in the Superman, in bike space (x forward,
    y left, z up from the tyres' contact). Returns the (start, end) vertex ranges of body and fists."""
    R = RIDER_SCALE
    p = math.radians(TORSO_PITCH)
    U = Vector((math.sin(p), 0, math.cos(p)))    # torso up (towards the head)
    F = Vector((math.cos(p), 0, -math.sin(p)))   # chest / belly side
    Y = Vector((0, 1, 0))
    gy = (grip_l.y - grip_r.y) / 2
    grip_c = (grip_l + grip_r) / 2

    # Solve where the shoulders go: straight arms of a fixed length from the grips, ARM_DROP below level.
    arm_len, shoulder_u, shoulder_y = 2.15 * R, 1.55 * R, 1.42 * R
    flat = math.sqrt(arm_len ** 2 - (shoulder_y - gy) ** 2)
    drop = math.radians(ARM_DROP)
    shoulders = Vector((grip_c.x - flat * math.cos(drop), 0, grip_c.z + flat * math.sin(drop)))
    P = shoulders - U * shoulder_u  # pelvis: bottom middle of the lower torso, where the legs hinge
    neck = P + U * 2.0 * R

    s0 = len(m.V)
    block(m, T, P + U * 0.3 * R, U, F, (1.9 * R, 0.95 * R, 0.6 * R), "gold", -0.1)        # lower torso
    block(m, T, P + U * 1.225 * R, U, F, (2.0 * R, 1.0 * R, 1.55 * R), "gold", 0.0)        # upper torso
    t = math.radians(HEAD_TILT)
    Uh, Fh = U * math.cos(t) - F * math.sin(t), F * math.cos(t) + U * math.sin(t)
    head = neck + Uh * 0.5 * R
    block(m, T, head, Uh, Fh, (1.3 * R, 1.3 * R, 1.3 * R), "gold", 0.06, bevel=0.2)          # head
    block(m, T, head + Uh * 0.335 * R - Fh * 0.01 * R, Uh, Fh, (1.54 * R, 1.52 * R, 0.87 * R),
          "awning_yellow", 0.04, bevel=0.22)                                                         # helmet
    block(m, T, head + Uh * 0.26 * R + Fh * 0.86 * R, Uh, Fh, (1.12 * R, 0.5 * R, 0.16 * R),
          "gold", -0.06, bevel=0.2)                                                         # visor

    fists = []
    for side, grip in ((1, grip_l), (-1, grip_r)):
        sh = shoulders + Y * side * shoulder_y
        d = (grip - sh).normalized()
        elbow = sh + d * 1.1 * R
        limb(m, T, sh - d * 0.5 * R, elbow, F, 0.95 * R, 0.95 * R, "gold", 0.0)              # upper arm
        limb(m, T, elbow - d * 0.12 * R, grip - d * 0.3 * R, F, 0.86 * R, 0.86 * R, "gold", 0.02)  # lower arm
        fists.append((grip + d * 0.05 * R, d))

        hip = P + Y * side * 0.5 * R
        s = math.radians(LEG_SPREAD)
        leg = (-U * math.cos(s) + Y * side * math.sin(s)).normalized()
        knee = hip + leg * 1.2 * R
        ankle = hip + leg * 2.1 * R
        limb(m, T, hip - leg * 0.45 * R, knee, F, 0.96 * R, 0.96 * R, "gold", -0.1)        # upper leg
        limb(m, T, knee - leg * 0.1 * R, ankle, F, 0.86 * R, 0.86 * R, "gold", -0.1)       # lower leg
        a = math.radians(TOE_POINT)
        toe = (F * math.cos(a) + leg * math.sin(a)).normalized()
        sole = leg - toe * leg.dot(toe)
        block(m, T, ankle + toe * 0.3 * R + sole * 0.05 * R, toe, sole, (0.92 * R, 0.5 * R, 1.15 * R),
              "gold", -0.24)                                                                # shoe
    body = (s0, len(m.V))
    for c, d in fists:  # chunky fists closed round the grips
        block(m, T, c, d, F, (0.8 * R, 0.8 * R, 0.72 * R), "awning_yellow", 0.0, bevel=0.2)
    return {"body": body, "fists": (body[1], len(m.V)), "pelvis": P, "head": head}


def statue(mats, bmx):
    m = lp.Mesh("Statue", jit=0.035)
    wheels = [bmx["BMX_FrontWheel"].bounds(), bmx["BMX_RearWheel"].bounds()]
    x_mid = sum((lo.x + hi.x) / 2 for lo, hi in wheels) / 2
    z_min = min(lo.z for lo, _ in wheels)
    S = BIKE_SCALE
    to_bike = Matrix.Scale(S, 4) @ Matrix.Translation((-x_mid, 0, -z_min))  # BMX.blend -> bike space studs
    # bike space (x forward, front wheel first) -> fountain: turn so the front faces -Y, stand on the plinth
    T = Matrix.Translation((0, 0, PLINTH_TOP - TYRE_SINK)) @ Matrix.Rotation(-math.pi / 2, 4, "Z")

    s0 = len(m.V)
    for name in ("BMX_Frame", "BMX_Bars", "BMX_FrontWheel", "BMX_RearWheel"):
        src = bmx[name]
        add_src(m, src, T @ to_bike,
                lambda i, n, src=src: ("gold", BIKE_SHADE.get(src.mats[i], 0.0) + metal(n), None))
    bike = (s0, len(m.V))

    bars = bmx["BMX_Bars"]
    grips = {}
    for side in (1, -1):
        faces = [i for i, f in enumerate(bars.faces) if bars.mats[i] == "BMX_Seat"
                 and side * sum(bars.verts[j].y for j in f) > 0]
        lo, hi = bars.bounds(faces)
        grips[side] = to_bike @ ((lo + hi) / 2)
    rider = superman(m, T, grips[1], grips[-1])
    hubs = [to_bike @ Vector(((lo.x + hi.x) / 2, 0, 0)) for lo, hi in wheels]
    info = {"bike": bike, "contacts": [T @ h for h in hubs], "grips": [T @ g for g in grips.values()],
            "pelvis": T @ rider["pelvis"], **{k: rider[k] for k in ("body", "fists")}}
    return m, info


# --- checks --------------------------------------------------------------------------------------------
def bvh(m, rng):
    s, e = rng
    faces = [list(i - s for i in f[0]) for f in m.F if all(s <= i < e for i in f[0])]
    return BVHTree.FromPolygons([tuple(v) for v in m.V[s:e]], faces)


def tri_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def inside_out_islands(obj):
    """Closed islands whose faces point inwards (negative signed volume): Roblox would show them hollow."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bm.faces.index_update()
    bad, seen = 0, set()
    for f in bm.faces:
        if f.index in seen:
            continue
        stack, vol, edges = [f], 0.0, set()
        seen.add(f.index)
        while stack:
            g = stack.pop()
            vs = [v.co for v in g.verts]
            vol += sum(vs[0].dot(vs[i].cross(vs[i + 1])) for i in range(1, len(vs) - 1)) / 6
            for e in g.edges:
                edges.add(e)
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index)
                        stack.append(h)
        closed = all(len(e.link_faces) == 2 for e in edges)
        if closed and vol < 0:
            bad += 1
    bm.free()
    return bad


# --- build ---------------------------------------------------------------------------------------------
def finish(mesh, name, coll, mats, seed):
    obj = mesh.build(name, coll, mats, seed)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))  # bake the pack's Triangulate modifier
    old = obj.data
    obj.modifiers.clear()
    obj.data = me
    bpy.data.meshes.remove(old)
    me.name = name
    return obj


def build():
    reset_scene()
    bmx = read_blend(BMX_BLEND, objects=("BMX_Frame", "BMX_Bars", "BMX_FrontWheel", "BMX_RearWheel"))
    rocks = read_blend(os.path.join(PACK, "LowPolyAssetPack.blend"),
                       meshes=sorted({r[0] for r in ROCKS}))

    img = bpy.data.images.load(os.path.join(PACK, "LowPoly_Palette.png"))
    img.name = "LowPoly_Palette.png"
    mat = lp._material("LowPolyPalette")
    mat.use_backface_culling = True  # Roblox culls back faces: the previews do too
    mats = {"palette": mat}
    coll = bpy.data.collections.new("Fountain")
    bpy.context.scene.collection.children.link(coll)

    m_basin = basin(mats)
    m_plinth, rock_parts = plinth(mats, rocks)
    m_statue, info = statue(mats, bmx)

    # Report: the rider's body must not touch the bike (only the fists grip the bars), every rock must
    # rest on the floor or on another piece, and nothing may stick up past STATUE_MAX_Z.
    body_hits = len(bvh(m_statue, info["body"]).overlap(bvh(m_statue, info["bike"])))
    fist_hits = len(bvh(m_statue, info["fists"]).overlap(bvh(m_statue, info["bike"])))
    floating = []
    for name, rng in rock_parts.items():
        if min(v.z for v in m_plinth.V[rng[0]:rng[1]]) <= FLOOR_TOP:
            continue
        tree = bvh(m_plinth, rng)
        if not any(tree.overlap(bvh(m_plinth, other)) for n2, other in rock_parts.items() if n2 != name):
            floating.append(name)

    objs = [finish(m_basin, "Basin", coll, mats, 11), finish(m_plinth, "Plinth", coll, mats, 23),
            finish(m_statue, "Statue", coll, mats, 37)]
    for o in objs:
        lo = Vector([min(v.co[a] for v in o.data.vertices) for a in range(3)])
        hi = Vector([max(v.co[a] for v in o.data.vertices) for a in range(3)])
        print(f"[fountain] {o.name:7s} tris {tri_count(o):5d}  min {tuple(round(c, 2) for c in lo)}  "
              f"max {tuple(round(c, 2) for c in hi)}  inside-out islands {inside_out_islands(o)}")
        assert tri_count(o) < 10000, o.name
    top = max(v.co.z for v in objs[2].data.vertices)
    print(f"[fountain] total tris {sum(tri_count(o) for o in objs)}; statue top z {top:.2f}")
    print("[fountain] tyre contacts", [tuple(round(c, 2) for c in p) for p in info["contacts"]],
          "grips", [tuple(round(c, 2) for c in p) for p in info["grips"]],
          "pelvis", tuple(round(c, 2) for c in info["pelvis"]))
    print(f"[fountain] rider body/bike overlaps {body_hits} (want 0); fist/bike overlaps {fist_hits} (want > 0); "
          f"floating rocks {floating or 'none'}")
    assert top < STATUE_MAX_Z, top
    assert sum(tri_count(o) for o in objs) < 15000
    return objs


def export(objs):
    os.makedirs(OUT, exist_ok=True)
    for o in bpy.context.view_layer.objects:
        o.select_set(o in objs)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "Fountain.glb"), export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_image_format="NONE",
                              export_animations=False)
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, "Fountain.fbx"), use_selection=True, object_types={"MESH"},
                             apply_unit_scale=True, use_mesh_modifiers=True, mesh_smooth_type="FACE",
                             path_mode="AUTO", embed_textures=False, bake_anim=False, add_leaf_bones=False)


# --- previews ------------------------------------------------------------------------------------------
def look_at(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def camera(name, loc, target, lens):
    cam = bpy.data.objects.new(name, bpy.data.cameras.new(name))
    cam.data.lens = lens
    cam.data.clip_end = 500
    cam.location = loc
    look_at(cam, target)
    bpy.context.scene.collection.objects.link(cam)
    return cam


def setup_lighting():
    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE"
    except TypeError:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.eevee.taa_render_samples = 32
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 1200, 900, 100
    scene.view_settings.view_transform = "Standard"
    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    bg = world.node_tree.nodes.get("Background") or world.node_tree.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.55, 0.7, 0.88, 1)
    bg.inputs["Strength"].default_value = 0.9
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 2.6
    sun.data.angle = math.radians(8)
    sun.rotation_euler = (math.radians(40), math.radians(12), math.radians(-35))
    scene.collection.objects.link(sun)


def plain(name, rgba, alpha=1.0):
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:  # older Blender: node trees are opt-in
        mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = 0.4 if alpha < 1 else 0.9
    if alpha < 1:
        bsdf.inputs["Alpha"].default_value = alpha
    return mat


def stand_ins():
    """Render-only context (added after Fountain.blend is saved): the lobby deck and the in-game water."""
    for name, r, z0, z1, mat in (("Deck", 70, -0.6, -0.02, plain("Deck", (0.42, 0.44, 0.47, 1))),
                                 ("Water", INNER + 0.2, 1.2, 2.0, plain("Water", (0.25, 0.62, 0.95, 1), 0.55))):
        bm = lp.bm_cyl(r, r, z1 - z0, 48)
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(mat)
        obj = bpy.data.objects.new(name, me)
        obj.location.z = z0
        bpy.context.scene.collection.objects.link(obj)


def render(cam, filename):
    scene = bpy.context.scene
    scene.camera = cam
    scene.render.filepath = os.path.join(OUT, filename)
    bpy.ops.render.render(write_still=True)


def main():
    objs = build()
    export(objs)
    setup_lighting()
    cams = [camera("Cam_Preview", (34, -40, 22), (0, 0, 8.5), 36),
            camera("Cam_Side", (44, 2.5, 15.5), (0, 2.5, 14.2), 70)]
    blend = os.path.join(OUT, "Fountain.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend, relative_remap=True, compress=True)
    if os.path.exists(blend + "1"):  # Blender's backup of the previous build
        os.remove(blend + "1")
    stand_ins()
    render(cams[0], "Fountain_preview.png")
    render(cams[1], "Fountain_side.png")
    print("[fountain] wrote", OUT)


main()
