"""LowPoly asset pack: preview scene (sky, sun, ground) and per-asset thumbnail renders."""


def setup_preview(ground_rgb=(0.13, 0.3, 0.055), haze=0.0):
    sc = bpy.context.scene
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = eng
            break
        except TypeError:
            pass
    pc = bpy.data.collections.get("Preview") or bpy.data.collections.new("Preview")
    if pc.name not in sc.collection.children:
        sc.collection.children.link(pc)
    w = bpy.data.worlds.get("LP_World") or bpy.data.worlds.new("LP_World")
    sc.world = w
    try:
        w.use_nodes = True
    except Exception:
        pass
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    # light from a soft blue sky, but the camera sees a brighter gradient
    light = nt.nodes.new("ShaderNodeBackground")
    light.inputs[0].default_value = (0.55, 0.68, 0.9, 1)
    light.inputs[1].default_value = 0.9
    cam_bg = nt.nodes.new("ShaderNodeBackground")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(tc.outputs["Window"], sep.inputs[0])
    nt.links.new(sep.outputs["Y"], ramp.inputs[0])
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[0].color = (0.78, 0.86, 0.95, 1)
    ramp.color_ramp.elements[1].position = 1.0
    ramp.color_ramp.elements[1].color = (0.36, 0.6, 0.95, 1)
    nt.links.new(ramp.outputs[0], cam_bg.inputs[0])
    lp_ = nt.nodes.new("ShaderNodeLightPath")
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(lp_.outputs["Is Camera Ray"], mix.inputs[0])
    nt.links.new(light.outputs[0], mix.inputs[1])
    nt.links.new(cam_bg.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs[0])
    if haze > 0:  # thin aerial haze so distant mountains fall back
        vol = nt.nodes.new("ShaderNodeVolumeScatter")
        vol.inputs["Color"].default_value = (0.75, 0.84, 1.0, 1)
        vol.inputs["Density"].default_value = haze
        nt.links.new(vol.outputs[0], out.inputs["Volume"])
        try:
            sc.eevee.volumetric_end = 4000
            sc.eevee.volumetric_start = 1
        except Exception:
            pass
    sun = bpy.data.objects.get("LP_Sun")
    if not sun:
        sun = bpy.data.objects.new("LP_Sun", bpy.data.lights.new("LP_Sun", "SUN"))
        pc.objects.link(sun)
    sun.data.energy = 4.2
    sun.data.angle = math.radians(5)
    sun.data.color = (1.0, 0.95, 0.86)
    sun.rotation_euler = (math.radians(50), 0, math.radians(-38))
    g = bpy.data.objects.get("LP_Ground")
    if not g:
        me = bpy.data.meshes.new("LP_Ground")
        me.from_pydata([(-9000, -9000, 0), (9000, -9000, 0), (9000, 9000, 0), (-9000, 9000, 0)], [], [(0, 1, 2, 3)])
        g = bpy.data.objects.new("LP_Ground", me)
        pc.objects.link(g)
        me.materials.append(bpy.data.materials.new("LP_GroundMat"))
    gm = g.data.materials[0]
    try:
        gm.use_nodes = True
    except Exception:
        pass
    b = next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*ground_rgb, 1)
    b.inputs["Roughness"].default_value = 1.0
    g.location.z = -0.03
    sc.view_settings.view_transform = "AgX"
    try:
        sc.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    try:
        sc.eevee.taa_render_samples = 48
    except Exception:
        pass
    for attr in ("use_shadows", "use_raytracing", "use_gtao"):
        try:
            setattr(sc.eevee, attr, True)
        except Exception:
            pass
    cam = bpy.data.objects.get("LP_Camera")
    if not cam:
        cam = bpy.data.objects.new("LP_Camera", bpy.data.cameras.new("LP_Camera"))
        pc.objects.link(cam)
    sc.camera = cam
    return cam


def frame_camera(cam, lo, hi, direction=(0.55, -1.0, 0.42), lens=40, aspect=1.0, pad=1.08):
    centre = (lo + hi) / 2
    radius = max((hi - lo).length / 2, 0.5)
    d = Vector(direction).normalized()
    cam.data.lens = lens
    cam.data.sensor_fit = "AUTO"
    fov = 2 * math.atan(cam.data.sensor_width / 2 / lens)
    if aspect < 1:
        fov *= aspect
    dist = radius * pad / math.sin(fov / 2)
    cam.location = centre + d * dist
    cam.rotation_mode = "QUATERNION"
    cam.rotation_quaternion = (-d).to_track_quat("-Z", "Y")
    cam.data.clip_start = max(0.05, dist / 500)
    cam.data.clip_end = dist * 20


def world_bounds(root):
    lo = Vector((1e9, 1e9, 1e9))
    hi = -lo
    for o in [root] + list(root.children_recursive):
        if o.type != "MESH":
            continue
        mw = o.matrix_world
        for c in o.bound_box:
            w = mw @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    return lo, hi


def render_thumbs(names, size=480, direction=(0.55, -1.0, 0.42), folder="previews/thumbs"):
    sc = bpy.context.scene
    cam = setup_preview()
    out_dir = os.path.join(PACK, folder)
    os.makedirs(out_dir, exist_ok=True)
    roots = {n: bpy.data.objects[n] for n in names if bpy.data.objects.get(n)}
    pack_objs = [o for c in bpy.data.collections if c.name.startswith("LP_") for o in c.all_objects]
    saved = {o.name: o.hide_render for o in pack_objs}
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.film_transparent = False
    done = []
    first = True
    shows = [c for c in bpy.data.collections if c.name.startswith("Showcase")]
    shows_saved = {c.name: c.hide_render for c in shows}
    for c in shows:
        c.hide_render = True
    try:
        for n, root in roots.items():
            keep = {root.name} | {c.name for c in root.children_recursive}
            for o in pack_objs:
                o.hide_render = o.name not in keep
            lo, hi = world_bounds(root)
            frame_camera(cam, lo, hi, direction)
            bpy.context.view_layer.update()
            sc.render.filepath = os.path.join(out_dir, n + ".png")
            if first:  # the first render after changing visibility can come out stale
                bpy.ops.render.render(write_still=False)
                first = False
            bpy.ops.render.render(write_still=True)
            done.append(n)
    finally:
        for o in pack_objs:
            o.hide_render = saved.get(o.name, False)
        for c in shows:
            c.hide_render = shows_saved[c.name]
    return done


def contact_sheet(names, folder="previews/_wip", cols=6, out="previews/_wip/_sheet.png"):
    """Tiles the thumbnails (same size) into one PNG, row by row in the order given."""
    import numpy as np
    imgs = []
    for n in names:
        p = os.path.join(PACK, folder, n + ".png")
        if os.path.exists(p):
            im = bpy.data.images.load(p, check_existing=False)
            w, h = im.size
            a = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
            imgs.append(a)
            bpy.data.images.remove(im)
    if not imgs:
        return None
    h, w = imgs[0].shape[:2]
    rows = (len(imgs) + cols - 1) // cols
    sheet = np.ones((rows * h, cols * w, 4), dtype=np.float32) * 0.12
    sheet[..., 3] = 1
    for i, a in enumerate(imgs):
        r, c = divmod(i, cols)
        y0 = (rows - 1 - r) * h  # pixel rows start at the bottom
        sheet[y0:y0 + h, c * w:(c + 1) * w] = a
    img = bpy.data.images.new("_sheet", cols * w, rows * h, alpha=False)
    img.pixels.foreach_set(sheet.ravel())
    img.filepath_raw = os.path.join(PACK, out)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    return os.path.join(PACK, out)


# --- showcase dioramas -----------------------------------------------------------------------------
def showcase_collection(name):
    c = bpy.data.collections.get(name)
    if c is None:
        c = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(c)
    for o in list(c.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    return c


def place(coll, name, loc, rot=0.0, scale=1.0):
    """Linked copy of an asset (shares its mesh data) at loc, turned rot degrees about Z."""
    src = bpy.data.objects[name]
    root = src.copy()
    coll.objects.link(root)
    for ch in src.children:
        c = ch.copy()
        c.parent = root
        coll.objects.link(c)
    root.location = Vector(loc)
    root.rotation_euler = (0, 0, math.radians(rot))
    root.scale = (scale, scale, scale)
    return root


def render_view(path, cam_loc, target, lens=35, res=(1920, 1080), samples=64, dof=None, hide_pack=True, ground=(0.13, 0.3, 0.055), haze=0.0):
    sc = bpy.context.scene
    cam = setup_preview(ground, haze)
    cam.location = Vector(cam_loc)
    cam.rotation_mode = "QUATERNION"
    cam.rotation_quaternion = (Vector(target) - Vector(cam_loc)).to_track_quat("-Z", "Y")
    cam.data.lens = lens
    cam.data.clip_start = 0.5
    cam.data.clip_end = 6000
    cam.data.dof.use_dof = dof is not None
    if dof:
        cam.data.dof.focus_distance = (Vector(target) - Vector(cam_loc)).length
        cam.data.dof.aperture_fstop = dof
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    try:
        sc.eevee.taa_render_samples = samples
    except Exception:
        pass
    saved = {}
    if hide_pack:
        for c in bpy.data.collections:
            if c.name.startswith("LP_") or c.name.startswith("Showcase"):
                saved[c.name] = c.hide_render
                c.hide_render = c.name.startswith("LP_")
    try:
        bpy.context.view_layer.update()
        sc.render.filepath = path
        bpy.ops.render.render(write_still=True)
    finally:
        for n, v in saved.items():
            bpy.data.collections[n].hide_render = v
        cam.data.dof.use_dof = False
    return path
