"""Biker gear items (Arm Bands, Baby Oil, Cardboard Wings, Aura Farmer Cape). Run headless:

    blender -b --python tools/biker_items_blender.py
    (set BIKER_ITEMS_FAST=1 for a quick low-sample test run)

Writes assets/models/biker_items/:
  <Item>.fbx                    one mesh per item; AuraCape.fbx also holds its bone chain (CapeRig)
  <Item>_Color.png / _Normal.png  baked albedo (AO + edge highlights) and tangent-space normals
  thumbs/<Item>_Thumb.png       512 px menu thumbnails: transparent, same 3/4 camera and lights
  manifest.json                 size, centre and triangles per item, and the cape's bone frames,
                                all in Roblox studs and Roblox axes (copied into Config/BikerItemModels)
  BikerItems.blend              the built scene, for touch-ups

Same pipeline as the prop scripts (tools/blender_props_lib.py: procedural materials baked per prop).
Modelling frame, 1 unit = 1 stud: the wearer faces +Y, their right is +X, up is +Z. The FBX exporter
(forward -Z, up Y) turns that into Roblox space as (x, z, -y), so an imported item already faces the
way the character does (Roblox -Z forward, +Z = the wearer's back). Each item's origin is its mount
point on the body (Config/BikerItemModels says which body part and where).
"""
import json
import math
import os
import random
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else os.path.join(os.getcwd(), "tools")
REPO = os.path.dirname(HERE)
ROOT = os.path.join(REPO, "assets", "models", "biker_items")
SRC = ROOT
THUMBS = os.path.join(ROOT, "thumbs")
FAST = os.environ.get("BIKER_ITEMS_FAST") == "1"
os.makedirs(THUMBS, exist_ok=True)

exec(open(os.path.join(HERE, "blender_props_lib.py"), encoding="utf-8").read())
if FAST:
    SAMPLES = 4
reset_scene()
bpy.context.preferences.filepaths.save_version = 0
random.seed(606)

FONT = r"C:\Windows\Fonts\impact.ttf"
CAPE_LENGTH = 4.4  # shoulder line to hem, studs (R15 classic: about knee to mid-calf)
CAPE_BONES = 5  # Cape1..Cape5 hang down the back from CapeRoot


# --- materials ---------------------------------------------------------------------------------------
def lighter(colour, k=1.15, add=0.0):
    return tuple(min(1.0, c * k + add) for c in colour)


def vinyl(name, colour):
    """Glossy inflatable vinyl: soft crinkles and bright edge highlights."""
    def build(g):
        co = g.coords((1, 1, 1))
        crinkle = g.add("ShaderNodeTexNoise")
        crinkle.inputs["Scale"].default_value = 9.0
        crinkle.inputs["Detail"].default_value = 3.0
        g.link(co[0], co[1], crinkle, "Vector")
        col = g.mix(g.math("MULTIPLY", (crinkle, "Fac"), 0.25), colour, lighter(colour, 1.12))
        g.finish(shaded(g, col, ao_distance=0.5, edge=0.35, edge_colour=lighter(colour, 0.5, 0.5)), height=(crinkle, "Fac"), bump=0.06, roughness=0.28, bevel=0.03)
    return material(name, build)


def cardboard():
    """Brown corrugated cardboard: faint flute stripes, water stains, dark cut edges."""
    def build(g):
        co = g.coords((1, 1, 1))
        flutes = g.add("ShaderNodeTexWave", wave_type="BANDS", bands_direction="Z")
        flutes.inputs["Scale"].default_value = 28.0
        flutes.inputs["Distortion"].default_value = 0.4
        g.link(co[0], co[1], flutes, "Vector")
        stain = g.add("ShaderNodeTexNoise")
        stain.inputs["Scale"].default_value = 2.4
        stain.inputs["Detail"].default_value = 5.0
        g.link(co[0], co[1], stain, "Vector")
        speck = g.add("ShaderNodeTexNoise")
        speck.inputs["Scale"].default_value = 70.0
        g.link(co[0], co[1], speck, "Vector")
        tone = g.math("ADD", g.math("MULTIPLY", (stain, "Fac"), 0.8), g.math("MULTIPLY", (speck, "Fac"), 0.2))
        col = g.ramp(tone, [(0.25, (0.5, 0.33, 0.18)), (0.55, (0.7, 0.5, 0.3)), (0.85, (0.79, 0.6, 0.38))])
        col = g.mix(g.math("MULTIPLY", (flutes, "Fac"), 0.12), col, (0.42, 0.28, 0.15))
        cut = g.edge_mask(0.03, 12)
        col = g.mix(g.math("MULTIPLY", cut, 0.75), col, (0.3, 0.19, 0.1))
        g.finish(shaded(g, col, ao_distance=0.8), height=(flutes, "Fac"), bump=0.05, roughness=0.9, bevel=0.015)
    return material("Cardboard", build)


def duct_tape():
    def build(g):
        co = g.coords((1, 1, 1))
        weave = g.add("ShaderNodeTexWave", wave_type="BANDS", bands_direction="X")
        weave.inputs["Scale"].default_value = 140.0
        g.link(co[0], co[1], weave, "Vector")
        crinkle = g.add("ShaderNodeTexNoise")
        crinkle.inputs["Scale"].default_value = 16.0
        crinkle.inputs["Detail"].default_value = 4.0
        g.link(co[0], co[1], crinkle, "Vector")
        tone = g.math("ADD", g.math("MULTIPLY", (weave, "Fac"), 0.15), g.math("MULTIPLY", (crinkle, "Fac"), 0.6))
        col = g.ramp(tone, [(0.2, (0.42, 0.44, 0.48)), (0.6, (0.66, 0.68, 0.72)), (0.95, (0.85, 0.86, 0.9))])
        g.finish(shaded(g, col, ao_distance=0.4, edge=0.3), height=(crinkle, "Fac"), bump=0.15, roughness=0.45, bevel=0.01)
    return material("DuctTape", build)


def fabric(name, colour, fold_scale=1.6):
    """Woven cloth with soft folds (the cape)."""
    def build(g):
        co = g.coords((1, 1, 1))
        weave = g.add("ShaderNodeTexWave", wave_type="BANDS", bands_direction="DIAGONAL")
        weave.inputs["Scale"].default_value = 90.0
        g.link(co[0], co[1], weave, "Vector")
        folds = g.add("ShaderNodeTexWave", wave_type="BANDS", bands_direction="X")
        folds.inputs["Scale"].default_value = fold_scale
        folds.inputs["Distortion"].default_value = 2.0
        folds.inputs["Detail"].default_value = 2.0
        g.link(co[0], co[1], folds, "Vector")
        col = g.mix(g.math("MULTIPLY", (folds, "Fac"), 0.16), colour, tuple(c * 0.78 for c in colour))
        col = g.mix(g.math("MULTIPLY", (weave, "Fac"), 0.06), col, (1, 1, 1))
        g.finish(shaded(g, col, ao_distance=0.8), height=(folds, "Fac"), bump=0.12, roughness=0.85, bevel=0.02)
    return material(name, build)


def gilded(name, colour):
    """Painted gold trim: warm base, pale shine on the edges."""
    def build(g):
        noise = g.add("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 30.0
        col = g.mix(g.math("MULTIPLY", (noise, "Fac"), 0.15), colour, tuple(c * 0.82 for c in colour))
        g.finish(shaded(g, col, ao_distance=0.5, edge=0.6, edge_colour=(1.0, 0.95, 0.75)), roughness=0.35, bevel=0.03)
    return material(name, build)


def bottle_plastic():
    """See-through-looking pink oil bottle: deeper at the bottom, a bright liquid line, glossy."""
    def build(g):
        tc = g.add("ShaderNodeTexCoord")
        sep = g.add("ShaderNodeSeparateXYZ")
        g.link(tc, "Generated", sep, 0)
        col = g.ramp((sep, 2), [(0.0, (0.84, 0.36, 0.38)), (0.7, (0.98, 0.6, 0.56)), (0.73, (1.0, 0.86, 0.8)), (1.0, (0.98, 0.8, 0.82))])
        g.finish(shaded(g, col, ao_distance=0.4, edge=0.55, edge_colour=(1, 1, 1)), roughness=0.15, bevel=0.03)
    return material("OilBottle", build)


# --- geometry helpers ----------------------------------------------------------------------------------
def torus(mat, major, minor, location, rotation=(0, 0, 0), segs=16, ring=8):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=segs, minor_segments=ring)
    return finish(bpy.context.object, mat, location, rotation)


def sphere(mat, radius, location, scale=(1, 1, 1), segments=12, rings=6):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=radius)
    obj = bpy.context.object
    obj.scale = scale
    return finish(obj, mat, location)


def text(mat, body, size, location, rotation, extrude=0.006):
    """Raised print: a text object turned into a thin solid mesh (reads along +X, faces its local +Z)."""
    bpy.ops.object.text_add()
    obj = bpy.context.object
    curve = obj.data
    curve.body = body
    if os.path.exists(FONT):
        curve.font = bpy.data.fonts.load(FONT, check_existing=True)
    curve.size = size
    curve.extrude = extrude
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.resolution_u = 2
    curve.space_line = 0.85
    obj.location = location
    obj.rotation_euler = rotation
    bpy.ops.object.convert(target="MESH")
    obj = bpy.context.object
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


BACK = (math.radians(90), 0, 0)  # text facing -Y (the wearer's back)


def back_text(mat, body, size, x, y, z, spin=0.0, extrude=0.006):
    return text(mat, body, size, (x, y - extrude, z), (math.radians(90), math.radians(spin), 0), extrude)


def apply_modifier(obj, kind, **props):
    mod = obj.modifiers.new(kind.lower(), kind)
    for key, value in props.items():
        setattr(mod, key, value)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj


def polygon(mat, points, thickness, name="Poly"):
    """Flat outline in the XZ plane (points = (x, z)), made solid `thickness` thick along Y."""
    mesh = bpy.data.meshes.new(name)
    verts = [(x, 0.0, z) for x, z in points]
    mesh.from_pydata(verts, [], [list(range(len(verts)))])
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    apply_modifier(obj, "TRIANGULATE", quad_method="BEAUTY", ngon_method="BEAUTY")
    apply_modifier(obj, "SOLIDIFY", thickness=thickness, offset=0.0, use_even_offset=True)
    return obj


def smooth(obj, angle=40):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle))
    return obj


# --- items --------------------------------------------------------------------------------------------
def arm_band():
    """Inflatable swim arm band: two puffy orange chambers round the upper arm, a white welded seam,
    a valve nub and a little printed star. Ring axis = Z (the arm); inner hole fits a 1 x 1 arm."""
    orange = vinyl("Vinyl", (1.0, 0.45, 0.08))
    white = vinyl("VinylWhite", (0.95, 0.95, 0.92))
    blue = vinyl("VinylBlue", (0.18, 0.55, 0.95))
    parts = [
        torus(orange, 0.84, 0.27, (0, 0, 0.17)),
        torus(orange, 0.84, 0.27, (0, 0, -0.17)),
        torus(white, 0.86, 0.13, (0, 0, 0), segs=16, ring=6),  # welded seam between the chambers
        cylinder(white, 0.07, 0.16, (0, -1.1, 0.2), rotation=(math.radians(90), 0, 0), sides=8),  # valve
        cylinder(white, 0.1, 0.04, (0, -1.16, 0.2), rotation=(math.radians(90), 0, 0), sides=8),
    ]
    star = cylinder(blue, 0.15, 0.04, (0.64, -0.92, -0.17), sides=5)  # a printed star on the lower chamber
    star.rotation_euler = (math.radians(90), 0, math.radians(35))
    parts.append(star)
    return smooth(join("ArmBand", parts), 50)


def baby_oil():
    """Pink baby oil bottle in a leather holster loop with a belt clip. Label faces -Y (outward,
    away from the hip); the clip (+Y) sits against the body."""
    bottle = bottle_plastic()
    cap = vinyl("CapPink", (1.0, 0.55, 0.7))
    label = plain("Label", (0.97, 0.95, 0.88), roughness=0.6)
    ink = plain("LabelInk", (0.88, 0.2, 0.45), roughness=0.5)
    sky = plain("LabelDrop", (0.35, 0.7, 1.0), roughness=0.4)
    leather = plain("Leather", (0.3, 0.17, 0.09), roughness=0.7, edge=0.3)
    steel = iron("Steel", (0.5, 0.52, 0.56))
    body = box(bottle, (0.4, 0.24, 0.66), (0, 0, -0.05))
    apply_modifier(body, "BEVEL", width=0.06, segments=2, limit_method="ANGLE")
    shoulder = cylinder(bottle, 0.19, 0.12, (0, 0, 0.34), sides=10, radius2=0.08)
    shoulder.scale = (1, 0.62, 1)
    parts = [
        body,
        shoulder,
        cylinder(bottle, 0.075, 0.08, (0, 0, 0.44), sides=10),  # neck
        cylinder(cap, 0.1, 0.15, (0, 0, 0.55), sides=10),  # flip cap
        box(cap, (0.07, 0.05, 0.05), (0, -0.1, 0.62)),  # flip lid tab
        box(label, (0.42, 0.26, 0.27), (0, 0, -0.1)),  # label wrapped round the middle
        back_text(ink, "BABY\nOIL", 0.1, -0.03, -0.13, -0.1),
        sphere(sky, 0.04, (0.15, -0.135, -0.1), scale=(1, 0.3, 1.25), segments=8, rings=4),  # oil drop
        box(leather, (0.45, 0.29, 0.07), (0, 0, -0.3)),  # holster loop
        box(leather, (0.16, 0.05, 0.42), (0, 0.16, -0.12)),  # belt clip
        cylinder(steel, 0.035, 0.03, (0, 0.19, 0.04), rotation=(math.radians(90), 0, 0), sides=8),  # rivet
    ]
    return smooth(join("BabyOil", parts), 35)


WING_OUTLINE = [  # right wing, (x, z) from the root's top round the leading edge and the feathers
    (0.0, 0.42), (0.55, 0.8), (1.25, 1.14), (1.95, 1.44), (2.7, 1.66),
    (2.66, 1.32), (2.22, 1.2),
    (2.5, 0.84), (2.36, 0.66), (1.92, 0.8),
    (2.0, 0.32), (1.82, 0.2), (1.42, 0.44),
    (1.42, -0.08), (1.22, -0.2), (0.88, 0.1),
    (0.72, -0.36), (0.52, -0.44), (0.22, -0.12),
    (0.0, -0.26),
]


def wing(side, mats):
    """One cardboard wing, taped to the back plate. side = 1 (right) or -1 (left)."""
    card, tape, red, black = mats
    outline = [(x * side, z) for x, z in WING_OUTLINE]
    if side < 0:
        outline.reverse()
    parts = [polygon(card, outline, 0.07, "Wing")]
    face = -0.035  # the wing's back face (y), facing the camera behind the rider
    # duct tape patches holding a torn bit together
    parts.append(box(tape, (0.5, 0.016, 0.15), (1.55 * side, face - 0.008, 0.95), rotation=(0, math.radians(-25 * side), 0)))
    parts.append(box(tape, (0.4, 0.016, 0.14), (0.85 * side, face - 0.008, 0.25), rotation=(0, math.radians(18 * side), 0)))
    if side > 0:
        parts.append(back_text(red, "FRAGILE", 0.34, 1.4, face, 0.6, spin=-8))
    else:
        parts.append(back_text(black, "THIS\nSIDE UP", 0.24, -1.5, face, 0.62, spin=6))
        for dx in (-0.62, 0.62):  # two printed "up" arrows
            arrow = cylinder(black, 0.11, 0.012, (-1.5 + dx, face - 0.008, 0.92), rotation=(math.radians(90), 0, 0), sides=3)
            arrow.rotation_euler = (math.radians(90), math.radians(30), 0)
            parts.append(arrow)
            parts.append(box(black, (0.06, 0.012, 0.2), (-1.5 + dx, face - 0.008, 0.76)))
    obj = join("Wing", parts)
    # swept back (tips behind the rider) and tilted up a little
    obj.rotation_euler = (0, math.radians(-8 * side), math.radians(-22 * side))
    obj.location = (0.38 * side, -0.13, 0.05)
    return obj


def cardboard_wings():
    """Two feathered wings cut from a cardboard box, duct-taped onto a cardboard back plate.
    Origin = the middle of the wearer's back (plate against it, wings out to the sides)."""
    card = cardboard()
    tape = duct_tape()
    red = plain("StampRed", (0.75, 0.12, 0.1), roughness=0.8)
    black = plain("StampBlack", (0.12, 0.1, 0.09), roughness=0.8)
    mats = (card, tape, red, black)
    parts = [
        box(card, (1.12, 0.07, 1.0), (0, -0.05, 0)),  # back plate
        box(tape, (1.3, 0.016, 0.17), (0, -0.093, 0.0), rotation=(0, math.radians(38), 0)),  # X of tape
        box(tape, (1.3, 0.016, 0.17), (0, -0.115, 0.0), rotation=(0, math.radians(-38), 0)),  # (on top: no coplanar faces)
        wing(1, mats),
        wing(-1, mats),
    ]
    for side in (1, -1):  # tape over each wing root
        parts.append(box(tape, (0.2, 0.02, 0.95), (0.47 * side, -0.185, 0.1), rotation=(0, 0, math.radians(-22 * side))))
    return smooth(join("CardboardWings", parts), 30)


def cape_cloth(mats):
    """The cape sheet: wraps forward to the shoulder pads at the top, falls straight and widens to
    the hem, with soft folds. Faces: navy collar row, white body, gold hem row."""
    white_i, navy_i, gold_i = 0, 1, 2
    cols, rows = 10, 16
    rows_v = [0.0, 0.035] + [0.035 + (0.93 - 0.035) * i / (rows - 3) for i in range(1, rows - 2)] + [0.95, 1.0]
    verts, faces = [], []
    for v in rows_v:
        for c in range(cols + 1):
            u = -1 + 2 * c / cols
            half = 1.02 + (1.55 - 1.02) * v
            top = max(0.0, 1 - v / 0.12)  # the top wraps forward to the pads, then the sheet flattens
            y = -0.05 - 0.06 * (1 - u * u) + top * 0.32 * u ** 4
            y -= 0.1 * v * math.sin(u * math.pi * 2.5 + 0.6) * (1 - top)  # folds, deeper towards the hem
            z = -v * CAPE_LENGTH + 0.04 * math.cos(u * math.pi * 3) * v  # a slightly wavy hem
            verts.append((u * half, y, z))
    for r in range(len(rows_v) - 1):
        for c in range(cols):
            a = r * (cols + 1) + c
            faces.append((a, a + 1, a + cols + 2, a + cols + 1))
    mesh = bpy.data.meshes.new("Cape")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new("Cape", mesh)
    bpy.context.collection.objects.link(obj)
    for mat in mats:
        obj.data.materials.append(mat)
    for poly in mesh.polygons:
        row = poly.index // cols
        poly.material_index = navy_i if row == 0 else (gold_i if row == len(rows_v) - 2 else white_i)
    apply_modifier(obj, "SOLIDIFY", thickness=0.05, offset=0.0, use_even_offset=True)
    return obj


def aura_cape():
    """Long white cape on big rounded shoulder pads (pale gold domes with a navy rim and a white
    rivet), a navy collar and a gold hem. Origin = top middle of the wearer's back."""
    white = fabric("CapeWhite", (0.95, 0.94, 0.9))
    navy = plain("CapeNavy", (0.1, 0.13, 0.3), roughness=0.6, edge=0.25)
    gold = gilded("CapeGold", (0.95, 0.72, 0.24))
    pad = gilded("PadGold", (0.98, 0.84, 0.45))
    rivet = vinyl("Rivet", (0.96, 0.96, 0.94))
    parts = [cape_cloth((white, navy, gold))]
    for side in (1, -1):
        x = 1.12 * side
        pieces = [
            sphere(pad, 0.62, (x, 0.42, 0.0), scale=(1.0, 0.95, 0.6), segments=14, rings=7),
            torus(navy, 0.6, 0.075, (x, 0.42, -0.04), segs=16, ring=6),
            cylinder(rivet, 0.13, 0.07, (x, 0.42, 0.36), sides=10),
        ]
        for piece in pieces:  # the pads never bend: all on the root bone (rig_cape)
            piece.vertex_groups.new(name="CapeRoot").add(list(range(len(piece.data.vertices))), 1.0, "REPLACE")
        parts += pieces
    return smooth(join("AuraCape", parts), 50)


# --- the cape's bone chain ---------------------------------------------------------------------------
def smoothstep(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def rig_cape(obj):
    """CapeRoot (the pads and collar) and Cape1..CapeN hanging down the back. Weights blend over the
    lower half of each segment into the next bone, so the sheet bends smoothly at every joint."""
    arm_data = bpy.data.armatures.new("CapeRig")
    rig = bpy.data.objects.new("CapeRig", arm_data)
    bpy.context.collection.objects.link(rig)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    seg = CAPE_LENGTH / CAPE_BONES
    pivot_y = -0.06
    root = arm_data.edit_bones.new("CapeRoot")
    root.head, root.tail = (0, 0.3, 0), (0, 0.3, 0.4)
    parent = root
    names = []
    for i in range(CAPE_BONES):
        bone = arm_data.edit_bones.new(f"Cape{i + 1}")
        bone.head = (0, pivot_y, -seg * i)
        bone.tail = (0, pivot_y, -seg * (i + 1))
        bone.parent = parent
        bone.use_connect = i > 0
        parent = bone
        names.append(bone.name)
    bpy.ops.object.mode_set(mode="OBJECT")

    groups = {name: obj.vertex_groups.new(name=name) for name in names}
    groups["CapeRoot"] = obj.vertex_groups.get("CapeRoot") or obj.vertex_groups.new(name="CapeRoot")
    root_index = groups["CapeRoot"].index
    for v in obj.data.vertices:
        co = v.co
        if any(g.group == root_index and g.weight > 0.99 for g in v.groups):  # pads, rims, rivets
            continue
        if co.y > 0.2:  # the sheet's top corners, tucked under the pads
            groups["CapeRoot"].add([v.index], 1.0, "REPLACE")
            continue
        d = max(0.0, -co.z)
        root_w = 1 - smoothstep(d / 0.35)  # the collar stays put
        s = min(d / seg, CAPE_BONES - 1e-6)
        k = int(s)
        t = s - k
        weights = {names[k]: 1.0}
        if t < 0.5 and k > 0:
            prev = 0.5 * (1 - smoothstep(t / 0.5))
            weights = {names[k]: 1 - prev, names[k - 1]: prev}
        elif t >= 0.5 and k + 1 < CAPE_BONES:
            nxt = 0.5 * smoothstep((t - 0.5) / 0.5)
            weights = {names[k]: 1 - nxt, names[k + 1]: nxt}
        if root_w > 0:
            weights = {n: w * (1 - root_w) for n, w in weights.items()}
            weights["CapeRoot"] = root_w
        for n, w in weights.items():
            if w > 1e-4:
                groups[n].add([v.index], w, "REPLACE")
    obj.parent = rig
    mod = obj.modifiers.new("CapeRig", "ARMATURE")
    mod.object = rig
    return rig, names


# --- bake, export, manifest ------------------------------------------------------------------------------
def roblox(v):
    """Blender (x right, y forward, z up) -> Roblox item space (x right, y up, z back)."""
    return [round(v[0], 4), round(v[2], 4), round(-v[1], 4)]


def bounds(obj):
    pts = [obj.matrix_world @ v.co for v in obj.data.vertices]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


def triangles(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def bake_item(obj, size):
    unwrap_for_bake(obj)
    colour = bake(obj, "Color", size)
    save_png(colour, os.path.join(ROOT, f"{obj.name}_Color.png"))
    normal = bake(obj, "Normal", size, "Non-Color")
    save_png(normal, os.path.join(ROOT, f"{obj.name}_Normal.png"))
    mesh = obj.data  # export with the bake UVs only
    for layer in [l for l in mesh.uv_layers if l.name != "Bake"]:
        mesh.uv_layers.remove(layer)
    print("baked", obj.name, triangles(obj), "tris")


def export(objs, name, armature=False):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(ROOT, name + ".fbx"),
        use_selection=True,
        object_types={"MESH", "ARMATURE"} if armature else {"MESH"},
        apply_unit_scale=True,
        add_leaf_bones=False,
        bake_anim=False,
        mesh_smooth_type="FACE",
    )


# --- thumbnails ------------------------------------------------------------------------------------
CAMERA_DIR = Vector((0.78, -1.0, 0.55)).normalized()  # 3/4 view from behind the wearer's right, above


def setup_studio():
    scene = bpy.context.scene
    scene.render.resolution_x = scene.render.resolution_y = 512
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.cycles.samples = 16 if FAST else 96
    scene.cycles.use_denoising = True
    try:
        scene.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.62, 0.66, 0.78, 1)
    bg.inputs[1].default_value = 0.55
    cam_data = bpy.data.cameras.new("ThumbCam")
    cam_data.lens = 50
    cam = bpy.data.objects.new("ThumbCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    for name, direction, energy, colour in (
        ("Key", (-0.5, -0.9, 1.0), 3.6, (1.0, 0.97, 0.92)),
        ("Fill", (1.0, -0.2, 0.3), 1.2, (0.85, 0.9, 1.0)),
        ("Rim", (-0.2, 1.0, 0.6), 2.6, (1.0, 1.0, 1.0)),
    ):
        light = bpy.data.lights.new(name, "SUN")
        light.energy = energy
        light.color = colour
        light.angle = math.radians(8)
        obj = bpy.data.objects.new(name, light)
        scene.collection.objects.link(obj)
        obj.rotation_euler = Vector(direction).normalized().to_track_quat("Z", "Y").to_euler()
    return cam


def render_thumb(cam, objs, name):
    scene = bpy.context.scene
    for obj in scene.objects:
        if obj.type in ("MESH", "ARMATURE"):
            obj.hide_render = obj not in objs
    pts = []
    for obj in objs:
        deps = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
        pts += [obj.matrix_world @ v.co for v in deps.to_mesh().vertices]
        deps.to_mesh_clear()
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    centre = (lo + hi) / 2
    # back the camera off until every vertex fits inside 88% of the frame
    forward = -CAMERA_DIR
    right = forward.cross(Vector((0, 0, 1))).normalized()
    up = right.cross(forward)
    reach = math.tan(math.atan(cam.data.sensor_width / 2 / cam.data.lens)) * 0.88
    distance = max(max(abs((p - centre).dot(right)), abs((p - centre).dot(up))) / reach - (p - centre).dot(forward) for p in pts)
    cam.location = centre + CAMERA_DIR * distance
    cam.rotation_euler = (-CAMERA_DIR).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(THUMBS, f"{name}_Thumb.png")
    bpy.ops.render.render(write_still=True)
    print("thumb", name)


# --- run -----------------------------------------------------------------------------------------------
ITEMS = [  # (builder, texture size)
    (arm_band, 512),
    (baby_oil, 512),
    (cardboard_wings, 1024),
    (aura_cape, 1024),
]

manifest = {"units": "studs", "axes": "Roblox item space: x = wearer's right, y = up, z = wearer's back", "items": {}}
built = {}
for builder, size in ITEMS:
    obj = builder()
    bake_item(obj, size)
    lo, hi = bounds(obj)
    entry = {
        "fbx": obj.name + ".fbx",
        "size": [round(abs(c), 4) for c in roblox(hi - lo)],
        "centre": roblox((lo + hi) / 2),
        "triangles": triangles(obj),
        "textures": [obj.name + "_Color.png", obj.name + "_Normal.png"],
        "thumbnail": f"thumbs/{obj.name}_Thumb.png",
    }
    if obj.name == "AuraCape":
        rig, names = rig_cape(obj)
        entry["bones"] = []
        for bone in rig.data.bones:
            entry["bones"].append({
                "name": bone.name,
                "parent": bone.parent.name if bone.parent else None,
                "head": roblox(bone.head_local),
                "tail": roblox(bone.tail_local),
            })
        export([obj, rig], obj.name, armature=True)
        built[obj.name] = [obj]
    else:
        export([obj], obj.name)
        built[obj.name] = [obj]
    manifest["items"][obj.name] = entry
    print("exported", obj.name, entry["size"])

with open(os.path.join(ROOT, "manifest.json"), "w", encoding="utf-8") as f:
    json.dump(manifest, f, indent=2)

# thumbnails: the same camera direction, lights and fill for every item
cam = setup_studio()
band = built["ArmBand"][0]
band_copy = band.copy()  # the pair, side by side
band_copy.data = band.data
bpy.context.scene.collection.objects.link(band_copy)
band_copy.location = (2.5, 0.9, 0)
band_copy.rotation_euler = (math.radians(12), 0, math.radians(40))
render_thumb(cam, [band, band_copy], "ArmBand")
bpy.data.objects.remove(band_copy, do_unlink=True)
for name in ("BabyOil", "CardboardWings", "AuraCape"):
    render_thumb(cam, built[name], name)

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "BikerItems.blend"))
print("done")
