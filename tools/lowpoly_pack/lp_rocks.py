"""LowPoly asset pack: rocks, boulders, cliffs, mountain backdrops, water and stone paths."""


def hull_rock(rng, n, sx, sy, sz, base=0.35, sink=0.15, blocky=0.0, detail=0.0):
    """Big flat facets like the reference boulders: convex hull of points in an ellipsoid.
    blocky pushes the points towards a box (chunkier, flatter tops); detail splits every facet and
    nudges the new points in/out so the rock gets creases and chips instead of a gem shape."""
    pts = []
    for _ in range(n):
        v = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized()
        if blocky:
            v = Vector([math.copysign(abs(c) ** (1 - blocky), c) for c in v])
        r = rng.uniform(0.72, 1.0)
        pts.append(Vector((v.x * sx * r, v.y * sy * r, max(v.z * sz * r, -sz * base))))
    for k in range(6):
        a = k * math.pi / 3 + rng.uniform(-0.3, 0.3)
        pts.append(Vector((math.cos(a) * sx * rng.uniform(0.7, 0.92), math.sin(a) * sy * rng.uniform(0.7, 0.92), -sz * base)))
    bm = bm_hull(pts)
    if detail:
        old = set(bm.verts)
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.normal_update()
        size = min(sx, sy, sz)
        for v in bm.verts:
            if v in old or v.co.z <= -sz * base + 1e-3:
                continue
            v.co += v.normal * rng.uniform(-0.55, 0.3) * detail * size
    bmesh.ops.translate(bm, vec=(0, 0, sz * base - sink), verts=bm.verts)
    return bm


def rock_keys(light, mid, dark, rng, top=0.62, extra=None):
    def keyfn(f):
        if f.normal.z < -0.25:
            return dark
        if f.normal.z > top and rng.random() < 0.7:
            return light
        if extra and rng.random() < extra[1]:
            return extra[0]
        return mid

    def shadefn(f):
        return -0.12 if f.normal.z < -0.25 else (0.04 if f.normal.z > 0.5 else -0.02 * (f.normal.x > 0))
    return keyfn, shadefn


WARM = ("rock_warm_light", "rock_warm", "rock_warm_dark")
COOL = ("snow", "rock_cool", "rock_grey")


def rocks(name, specs, palette=WARM, jit=0.07, snow=False, blocky=0.0, detail=0.12):
    """specs = [(n points, (sx, sy, sz), (x, y, z), z-rotation)]"""
    rng = rng_for(name)
    m = Mesh(jit=jit, ao=(1.0, 0.12))
    kf, sf = rock_keys(*palette, rng)
    if snow:
        base_kf = kf
        kf = lambda f: "snow" if f.normal.z > 0.45 else base_kf(f)
    for n, size, loc, rot in specs:
        d = detail if max(size) > 1.2 else 0.0
        m.add_bm(hull_rock(rng, n, *size, blocky=blocky, detail=d), palette[1], T=TRS(loc, (0, 0, rot)), keyfn=kf, shadefn=sf)
    return m


@asset("Rocks")
def Boulder_Large():
    return rocks("Boulder_Large", [(26, (8, 6.5, 5.5), (0, 0, 0), 0)], blocky=0.3)


@asset("Rocks")
def Boulder_Tall():
    return rocks("Boulder_Tall", [(20, (4.5, 4, 8.5), (0, 0, 0), 0.3)])


@asset("Rocks")
def Boulder_Flat():
    return rocks("Boulder_Flat", [(22, (9, 7, 3), (0, 0, 0), 0)], blocky=0.4)


@asset("Rocks")
def Boulder_Cluster():
    return rocks("Boulder_Cluster", [(24, (7, 6, 5.5), (0, 0, 0), 0), (18, (4.2, 3.6, 3.6), (6.5, 2.5, 0), 0.5),
                                     (16, (3.2, 3, 2.6), (-5.8, -2.2, 0), 1.0), (14, (2.4, 2, 1.8), (2.4, -5.6, 0), 0.2),
                                     (12, (1.4, 1.2, 1.0), (-2.5, -6, 0), 0.0)], blocky=0.3)


@asset("Rocks")
def Boulder_Snowy():
    return rocks("Boulder_Snowy", [(24, (7.5, 6, 5.5), (0, 0, 0), 0), (16, (3.5, 3, 3), (6, 2, 0), 0.4)], snow=True, blocky=0.3)


def cliff_specs(rng, tall=(9, 15)):
    specs = []
    x = -18.0
    while x <= 18:  # back row: big blocky chunks, a second chunk stacked on some
        w, d, h = rng.uniform(5, 7.5), rng.uniform(5, 6.5), rng.uniform(*tall)
        specs.append((26, (w, d, h * 0.62), (x, rng.uniform(-1, 1.5), 0), rng.uniform(-0.4, 0.4)))
        if rng.random() < 0.7:
            specs.append((20, (w * 0.75, d * 0.8, h * 0.4), (x + rng.uniform(-1.5, 1.5), rng.uniform(0, 2), h * 0.75), rng.uniform(-0.6, 0.6)))
        x += rng.uniform(6.0, 8.0)
    for k in range(7):  # fallen chunks at the foot
        s_ = rng.uniform(1.8, 3.8)
        specs.append((16, (s_ * 1.2, s_, s_ * 0.8), (rng.uniform(-19, 19), rng.uniform(-8, -5), 0), rng.uniform(0, 3)))
    return specs


@asset("Rocks")
def RockCliff():
    """Wide rock wall like the back of the mountain reference (about 48 x 18 x 22 studs)."""
    return rocks("RockCliff", cliff_specs(rng_for("RockCliff")), blocky=0.45)


@asset("Rocks")
def RockCliff_Snowy():
    return rocks("RockCliff_Snowy", cliff_specs(rng_for("RockCliff_Snowy"), (11, 18)), snow=True, blocky=0.45)


@asset("Rocks")
def RockPile_Scree():
    rng = rng_for("RockPile_Scree")
    specs = []
    for k in range(16):
        r = 6 * math.sqrt(rng.random())
        s = rng.uniform(0.8, 2.2) * (1.2 - r / 8)
        specs.append((12, (s * 1.2, s, s * 0.8), polar(r, rng.uniform(0, 6.3), max(0, (6 - r) * 0.35)), rng.uniform(0, 3)))
    return rocks("RockPile_Scree", specs)


@asset("Rocks")
def Rock_Meadow_A():
    return rocks("Rock_Meadow_A", [(11, (2.6, 2.1, 1.8), (0, 0, 0), 0)], COOL, 0.06)


@asset("Rocks")
def Rock_Meadow_B():
    return rocks("Rock_Meadow_B", [(10, (1.6, 1.4, 1.5), (0, 0, 0), 0.4)], COOL, 0.06)


@asset("Rocks")
def Rock_Meadow_C():
    return rocks("Rock_Meadow_C", [(12, (3.4, 2.6, 1.6), (0, 0, 0), 0.9), (9, (1.3, 1.1, 1.0), (3.4, 1.4, 0), 0)], COOL, 0.06)


@asset("Rocks")
def Rock_Meadow_Big():
    return rocks("Rock_Meadow_Big", [(14, (5.5, 4.6, 3.6), (0, 0, 0), 0)], COOL, 0.06)


@asset("Rocks")
def Pebbles():
    rng = rng_for("Pebbles")
    specs = [(8, (s * 1.3, s, s * 0.7), polar(2.6 * math.sqrt(rng.random()), rng.uniform(0, 6.3)), rng.uniform(0, 3))
             for s in [rng.uniform(0.25, 0.7) for _ in range(12)]]
    return rocks("Pebbles", specs, COOL, 0.08)


@asset("Rocks")
def Pebbles_Warm():
    rng = rng_for("Pebbles_Warm")
    specs = [(8, (s * 1.3, s, s * 0.7), polar(2.6 * math.sqrt(rng.random()), rng.uniform(0, 6.3)), rng.uniform(0, 3))
             for s in [rng.uniform(0.25, 0.8) for _ in range(12)]]
    return rocks("Pebbles_Warm", specs, WARM, 0.08)


def mountain(name, sx, sy, nx, ny, peaks, snowline):
    """Backdrop mountain from a height field. peaks = [(x, y, height, radius)]."""
    rng = rng_for(name)
    m = Mesh(jit=0.06)
    bm = bm_grid(nx, ny, sx, sy)
    off = Vector((rng.uniform(0, 100), rng.uniform(0, 100), 0))
    top = max(p[2] for p in peaks)
    for v in bm.verts:
        x, y = v.co.x, v.co.y
        h = 0.0
        for (px, py, ph, pr) in peaks:
            d = math.hypot(x - px, y - py) / pr
            h = max(h, ph * max(0.0, 1.0 - d) ** 1.25)
        edge = min(1.0, (sx / 2 - abs(x)) / (sx * 0.08), (sy / 2 - abs(y)) / (sy * 0.08))
        n = mnoise.fractal(Vector((x / sx * 4, y / sy * 4, 0)) + off, 0.55, 2.0, 4)
        h += n * top * 0.1 * min(1.0, h / (top * 0.15))
        v.co.z = max(0.0, h) * max(0.0, edge) - 2.0
        if 0 < edge:
            v.co.x += rng.uniform(-0.3, 0.3) * sx / nx
            v.co.y += rng.uniform(-0.3, 0.3) * sy / ny
    bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="ALTERNATE")
    flat = [f for f in bm.faces if all(v.co.z < -1.0 for v in f.verts)]
    bmesh.ops.delete(bm, geom=flat, context="FACES")
    line = top * snowline

    def keyfn(f):
        c = f.calc_center_median()
        wob = mnoise.noise(c / 25 + off) * top * 0.08
        if c.z > line + wob and f.normal.z > 0.35:
            return "snow"
        if c.z > line * 1.25 + wob:
            return "snow" if f.normal.z > 0.2 else "rock_grey"
        if f.normal.z > 0.82:
            return "rock_warm" if c.z < line * 0.5 else "rock_cool"
        return "rock_grey" if c.z > line * 0.45 else "rock_warm_dark"

    m.add_bm(bm, "rock_grey", keyfn=keyfn, shadefn=lambda f: 0.06 if f.normal.z > 0.6 else (-0.06 if f.normal.x < 0 else 0), recalc=False)
    return m


@asset("Rocks")
def MountainPeak_Snowy():
    return mountain("MountainPeak_Snowy", 420, 360, 30, 26, [(0, 0, 260, 200), (-90, 40, 170, 130), (100, 60, 150, 120), (40, -70, 120, 110)], 0.5)


@asset("Rocks")
def MountainRange_Snowy():
    return mountain("MountainRange_Snowy", 800, 300, 48, 18,
                    [(-280, 0, 200, 150), (-120, 20, 260, 170), (40, -10, 220, 160), (190, 30, 280, 170), (320, 0, 170, 130)], 0.5)


# --- water -----------------------------------------------------------------------------------------
def stream(name, path, samples, w, bank, closed_ends=True):
    """Stream bed + separate water surface along path(t) -> (point, tangent), t in [0, 1]."""
    rng = rng_for(name)
    bed = Mesh(jit=0.06)
    water = Mesh("Water", kind="water", jit=0.05)
    cols = [-(w / 2 + bank), -(w / 2 + bank * 0.45), -w / 2, -w * 0.28, 0.0, w * 0.28, w / 2, w / 2 + bank * 0.45, w / 2 + bank]
    zs = [0.0, 1.3, 0.9, 0.25, 0.08, 0.25, 0.9, 1.3, 0.0]
    keys = ["grass", "grass_dark", "dirt", "rock_grey", "rock_grey", "dirt", "grass_dark", "grass"]
    wcols = [-w / 2 + 0.3, -w * 0.25, 0.0, w * 0.25, w / 2 - 0.3]
    zw = 0.72
    rows, wrows = [], []
    for s in range(samples + 1):
        t = s / samples
        p, tan = path(t)
        side = Vector((tan.y, -tan.x, 0)).normalized()
        inner = 0 < s < samples
        row = []
        for c, (o, z) in enumerate(zip(cols, zs)):
            jo = rng.uniform(-0.35, 0.35) if inner and 0 < c < len(cols) - 1 else 0.0
            jz = rng.uniform(-0.12, 0.12) if inner and 0 < c < len(cols) - 1 else 0.0
            row.append(p + side * (o + jo) + Vector((0, 0, z + jz)))
        rows.append(row)
        wrow = []
        for c, o in enumerate(wcols):
            jz = rng.uniform(-0.07, 0.07) if inner and 0 < c < len(wcols) - 1 else 0.0
            wrow.append(p + side * o + Vector((0, 0, zw + jz)))
        wrows.append(wrow)
    for s in range(samples):
        for c in range(len(cols) - 1):
            a, b = rows[s], rows[s + 1]
            bed.poly((a[c], a[c + 1], b[c + 1], b[c]), keys[c])
        for c in range(len(wcols) - 1):
            a, b = wrows[s], wrows[s + 1]
            centre = c in (1, 2)
            water.poly((a[c], a[c + 1], b[c + 1], b[c]), "water_deep" if centre else "water", 0.12 if centre else 0.05)
    if closed_ends:  # cap the ends of the bed so the piece looks solid from the side
        for s, flip in ((0, True), (samples, False)):
            r = rows[s]
            bottom = [Vector((v.x, v.y, 0.0)) for v in r]
            for c in range(len(cols) - 1):
                quad = [r[c], r[c + 1], bottom[c + 1], bottom[c]]
                bed.poly(list(reversed(quad)) if flip else quad, "dirt_dark", -0.1)
    # stones along the banks, foam where water meets them, pebbles on the bed
    for k in range(int(samples * 2.2)):
        t = rng.uniform(0.04, 0.96)
        p, tan = path(t)
        side = Vector((tan.y, -tan.x, 0)).normalized()
        sgn = rng.choice((-1, 1))
        o = sgn * (w / 2 + rng.uniform(-0.6, 0.9))
        s = rng.uniform(0.5, 1.4)
        c = p + side * o + Vector((0, 0, 0.6))
        bed.add_bm(hull_rock(rng, 10, s * 1.3, s, s * 0.9, sink=0.0), "rock_cool", T=TRS(c, (0, 0, rng.uniform(0, 3))),
                   keyfn=rock_keys(*COOL, rng)[0], jit=0.06)
        if rng.random() < 0.7:
            f0 = c - side * sgn * (s * 1.2) + tan * rng.uniform(-0.5, 0.5)
            fz = Vector((0, 0, zw + 0.1))
            fl = Vector((f0.x, f0.y, 0)) + fz
            water.poly((fl + tan * 1.1, fl - side * sgn * 0.3, fl - tan * 1.1), "water_foam", 0.1)
            water.poly((fl - tan * 1.1, fl - side * sgn * 0.3, fl + tan * 1.1), "water_foam", 0.1)
    return [bed, water]


def straight_path(L):
    return lambda t: (Vector((0, -L / 2 + L * t, 0)), Vector((0, 1, 0)))


def arc_path(R, angle=math.pi / 2):
    def path(t):
        a = angle * t
        p = Vector((R - R * math.cos(a), R * math.sin(a), 0)) - Vector((R / 2, R / 2, 0))
        return p, Vector((math.sin(a), math.cos(a), 0))
    return path


@asset("Water")
def Stream_Straight():
    return stream("Stream_Straight", straight_path(40), 8, 9, 4)


@asset("Water")
def Stream_Bend():
    return stream("Stream_Bend", arc_path(26), 10, 9, 4)


@asset("Water")
def Stream_Wide():
    return stream("Stream_Wide", straight_path(40), 8, 16, 5)


@asset("Water")
def Pond():
    rng = rng_for("Pond")
    bed = Mesh(jit=0.06)
    water = Mesh("Water", kind="water", jit=0.05)
    n = 18
    phase = rng.uniform(0, 6.3)
    R = [11 * (1 + 0.14 * math.sin(3 * a + phase) + 0.07 * math.sin(5 * a)) for a in (2 * math.pi * i / n for i in range(n))]
    prof = [(0.0, 0.08, None), (0.5, 0.15, "rock_grey"), (0.82, 0.55, "dirt"), (1.0, 1.2, "grass_dark"), (1.3, 0.0, "grass")]
    rings = []
    for k, (rf, z, _) in enumerate(prof):
        ring = []
        for i in range(n):
            a = 2 * math.pi * i / n
            j = rng.uniform(-0.3, 0.3) if 0 < k < len(prof) - 1 else 0
            ring.append(polar(R[i] * rf + j, a, z + (rng.uniform(-0.1, 0.1) if 0 < k < len(prof) - 1 else 0)))
        rings.append(ring)
    centre = Vector((0, 0, 0.08))
    for i in range(n):
        j = (i + 1) % n
        bed.poly((centre, rings[1][i], rings[1][j]), "rock_grey")
        for k in range(1, len(prof) - 1):
            bed.poly((rings[k][i], rings[k + 1][i], rings[k + 1][j], rings[k][j]), prof[k + 1][2] if k < len(prof) - 2 else "grass")
    wr = [polar(R[i] * 0.9, 2 * math.pi * i / n, 0.72) for i in range(n)]
    mid = [polar(R[i] * 0.5, 2 * math.pi * (i + 0.5) / n, 0.72 + rng.uniform(-0.06, 0.06)) for i in range(n)]
    wc = Vector((0, 0, 0.72))
    for i in range(n):
        j = (i + 1) % n
        water.poly((wc, mid[i - 1], mid[i]), "water_deep", 0.1)
        water.poly((mid[i - 1], wr[i], mid[i]), "water", 0.04)
        water.poly((mid[i], wr[i], wr[j]), "water", 0.06)
    for k in range(14):  # rim stones
        a = rng.uniform(0, 6.3)
        i = int(a / (2 * math.pi) * n) % n
        s = rng.uniform(0.6, 1.6)
        bed.add_bm(hull_rock(rng, 10, s * 1.3, s, s * 0.9, sink=0.1), "rock_cool", T=TRS(polar(R[i] * rng.uniform(0.92, 1.1), a, 0.7)),
                   keyfn=rock_keys(*COOL, rng)[0], jit=0.06)
    for k in range(4):  # lily pads with a flower
        p = polar(rng.uniform(3, 7), rng.uniform(0, 6.3), 0.82)
        r = rng.uniform(0.9, 1.4)
        notch = rng.uniform(0, 6.3)
        pts = [p + polar(r, notch + 0.5 + 5.6 * q / 7) for q in range(8)]
        bed.poly([p] + pts, "leaf", 0.05)
        bed.poly(list(reversed([p] + pts)), "leaf_dark")
        if k % 2 == 0:
            petals(bed, rng, p + Vector((0, 0, 0.15)), 7, 0.5, 0.18, "flower_pink", 0.5, centre_key="flower_yellow", centre_r=0.15)
    return [bed, water]


# --- stone paths -----------------------------------------------------------------------------------
def stone_path(name, mapping, width, length, cell=(1.45, 1.25), keys=("cobble", "rock_cool", "rock_grey")):
    """Irregular cobbles over a dark grout bed. mapping(u, v) -> world point (u across, v along)."""
    rng = rng_for(name)
    m = Mesh(jit=0.1)
    nu = int(width / cell[0])
    nv = int(length / cell[1])
    cu, cv = width / nu, length / nv
    # grout bed
    bed_rows = []
    for j in range(nv + 1):
        v = -length / 2 + j * cv
        bed_rows.append([mapping(-width / 2 - 0.3, v) + Vector((0, 0, 0.05)), mapping(width / 2 + 0.3, v) + Vector((0, 0, 0.05))])
    for j in range(nv):
        a, b = bed_rows[j], bed_rows[j + 1]
        m.poly((a[0], a[1], b[1], b[0]), "rock_dark", -0.1)
    for j in range(nv):
        off = (cu / 2) if j % 2 else 0.0
        for i in range(-1, nu + 1):
            u0 = -width / 2 + i * cu + off
            u1 = u0 + cu
            u0, u1 = max(u0, -width / 2), min(u1, width / 2)
            if u1 - u0 < cu * 0.3:
                continue
            v0 = -length / 2 + j * cv
            v1 = v0 + cv
            g = 0.09
            corners = [(u0 + g, v0 + g), (u1 - g, v0 + g), (u1 - g, v1 - g), (u0 + g, v1 - g)]
            pts = []
            for k, (cu_, cv_) in enumerate(corners):
                pts.append((cu_ + rng.uniform(-0.12, 0.12) * (u1 - u0 > cu * 0.6), cv_ + rng.uniform(-0.1, 0.1)))
                if rng.random() < 0.4:  # extra corner for an irregular outline
                    nx_, ny_ = corners[(k + 1) % 4]
                    t = rng.uniform(0.35, 0.65)
                    mx, my = lerp(cu_, nx_, t), lerp(cv_, ny_, t)
                    pts.append((mx + rng.uniform(-0.1, 0.1), my + rng.uniform(-0.1, 0.1)))
            c = (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))
            h = 0.3 + rng.uniform(-0.06, 0.08)
            key = rng.choice(keys)
            shade = rng.uniform(-0.1, 0.1)
            top = [mapping(lerp(c[0], p[0], 0.78), lerp(c[1], p[1], 0.78)) + Vector((0, 0, h)) for p in pts]
            low = [mapping(p[0], p[1]) + Vector((0, 0, 0.06)) for p in pts]
            m.poly(top, key, shade + 0.05)
            n = len(pts)
            for k in range(n):
                q = (k + 1) % n
                m.poly((low[k], low[q], top[q], top[k]), key, shade - 0.06)
    return m


@asset("Paths")
def Path_Cobble_Straight():
    return stone_path("Path_Cobble_Straight", lambda u, v: Vector((u, v, 0)), 10, 32)


@asset("Paths")
def Path_Cobble_Bend():
    R = 22.0

    def mapping(u, v):
        a = (v + 16) / 32 * (math.pi / 2)
        r = R - u
        return Vector((R - r * math.cos(a), r * math.sin(a), 0)) - Vector((R / 2, R / 2, 0))
    return stone_path("Path_Cobble_Bend", mapping, 10, 32)


@asset("Paths")
def Path_SteppingStones():
    rng = rng_for("Path_SteppingStones")
    m = Mesh(jit=0.08)
    for k in range(6):
        p = Vector((math.sin(k * 0.8) * 2.5, -12 + k * 4.8, 0))
        r = rng.uniform(1.4, 1.9)
        n = 7
        pts = [p + polar(r * rng.uniform(0.85, 1.1), 2 * math.pi * q / n + k) for q in range(n)]
        top = [p + (q - p) * 0.82 + Vector((0, 0, 0.45)) for q in pts]
        low = [q + Vector((0, 0, -0.05)) for q in pts]
        m.poly(top, "rock_cool", rng.uniform(-0.05, 0.08))
        for q in range(n):
            j = (q + 1) % n
            m.poly((low[q], low[j], top[j], top[q]), "rock_grey", rng.uniform(-0.05, 0.05))
    return m
