"""Builds the LowPoly asset pack inside Blender.

In Blender's Python console / Text Editor:
    exec(open(r"<this folder>\\build_pack.py", encoding="utf-8").read())
    lp.build("Nature")          # one category (or lp.build() for everything)
    lp.export_all()             # FBX per asset into LowPolyPack/<Category>/
The modules are loaded into one shared namespace `lp` so they can be re-run after edits.
"""
import os
import sys
import types

import bpy

SCRIPTS = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else \
    r"C:\Users\kgkan\Documents\Blender Exports and Saves\fbx files\Ragdoll Biker\LowPolyPack\scripts"
MODULES = ["lp_lib.py", "lp_nature.py", "lp_rocks.py", "lp_street.py", "lp_props.py", "lp_scene.py", "lp_showcase.py"]

lp = types.ModuleType("lp")
sys.modules["lp"] = lp
for mod in MODULES:
    path = os.path.join(SCRIPTS, mod)
    if os.path.exists(path):
        exec(compile(open(path, encoding="utf-8").read(), path, "exec"), lp.__dict__)


def _build(category=None, names=None):
    mats = lp.materials()
    built = []
    for name, (cat, _) in list(lp.ASSETS.items()):
        if (category and cat != category) or (names and name not in names):
            continue
        built.append(lp.build_asset(name, mats))
    return built


def _export_all(category=None):
    out = []
    for name, (cat, _) in lp.ASSETS.items():
        if category and cat != category:
            continue
        obj = bpy.data.objects.get(name)
        if obj:
            lp.export_asset(obj, cat)
            out.append(name)
    return out


lp.build = _build
lp.export_all = _export_all
lp.make_palette()
