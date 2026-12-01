"""LowPoly asset pack: street set. Buildings (from the street references), building parts, road kit.

Facade helpers work in a facade frame: u = along the wall (left to right seen from outside),
z = height, d = distance out from the wall. Boxes stuck on a wall leave out their back face.
"""


class Facade:
    def __init__(self, origin, right, out):
        r, n, o = Vector(right).normalized(), Vector(out).normalized(), Vector(origin)
        self.T = Matrix(((r.x, 0, n.x, o.x), (r.y, 0, n.y, o.y), (r.z, 1, n.z, o.z), (0, 0, 0, 1)))

    def at(self, u, z, d):
        return self.T @ Vector((u, z, d))


def facades(W, D):
    """front (-Y), right (+X), back (+Y), left (-X); returns (facade, width) pairs."""
    return {
        "front": (Facade((0, -D / 2, 0), (1, 0, 0), (0, -1, 0)), W),
        "right": (Facade((W / 2, 0, 0), (0, 1, 0), (1, 0, 0)), D),
        "back": (Facade((0, D / 2, 0), (-1, 0, 0), (0, 1, 0)), W),
        "left": (Facade((-W / 2, 0, 0), (0, -1, 0), (-1, 0, 0)), D),
    }


def fbox(m, F, u0, u1, z0, z1, d0, d1, key, shade=0.0, back=False, **kw):
    m.box(u0, u1, z0, z1, d0, d1, key, shade, T=F.T, skip=() if back else ("-z",), **kw)


def fquad(m, F, u0, u1, z0, z1, d, key, shade=0.0, **kw):
    m.poly(((u0, z0, d), (u1, z0, d), (u1, z1, d), (u0, z1, d)), key, shade, T=F.T, **kw)


def slab(m, top, thick, key, shade=0.0, **kw):
    """Closed slab from 4 top corners pushed down/back by `thick` along the face normal."""
    top = [Vector(p) for p in top]
    n = (top[1] - top[0]).cross(top[2] - top[1]).normalized()
    bm = bmesh.new()
    a = [bm.verts.new(p) for p in top]
    b = [bm.verts.new(p - n * thick) for p in top]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((b[i], b[j], a[j], a[i]))
    m.add_bm(bm, key, shade=shade, **kw)


def lquad(m, F, pts, want, key, shade=0.0, **kw):
    """Quad in facade coordinates, wound so its normal points along `want` (u, z, d)."""
    p = [Vector(q) for q in pts]
    if (p[1] - p[0]).cross(p[2] - p[1]).dot(Vector(want)) < 0:
        pts = list(reversed(pts))
    m.poly(pts, key, shade, T=F.T, **kw)


def tile_rect(m, F, rect, d, base, inserts=(), holes=(), jit=0.0):
    """Covers rect (u0, u1, z0, z1) at depth d with quads that never overlap: `inserts` [(rect, key, shade)]
    are painted in (first match wins), `holes` are left open and `base` (key, shade) fills the rest.
    Every quad sits on one shared grid, so there are no stacked faces (no z-fighting) and no T-junctions."""
    u0, u1, z0, z1 = rect
    us, zs = {round(u0, 5), round(u1, 5)}, {round(z0, 5), round(z1, 5)}
    for r in [i[0] for i in inserts] + list(holes):
        us.update(round(min(max(v, u0), u1), 5) for v in r[:2])
        zs.update(round(min(max(v, z0), z1), 5) for v in r[2:])
    us, zs = sorted(us), sorted(zs)
    for a, b in zip(us, us[1:]):
        for c, e in zip(zs, zs[1:]):
            cu, cz = (a + b) / 2, (c + e) / 2
            if any(h[0] < cu < h[1] and h[2] < cz < h[3] for h in holes):
                continue
            key, shade = base
            for r, k, sh in inserts:
                if r[0] < cu < r[1] and r[2] < cz < r[3]:
                    key, shade = k, sh
                    break
            m.poly(((a, c, d), (b, c, d), (b, e, d), (a, e, d)), key, shade, T=F.T, jit=jit)


REVEAL = 0.3  # how far glass and doors sit back inside the wall opening


def opening(m, F, r, holes, key, depth=REVEAL):
    """Registers r as a hole in the wall and lines its sides (the reveal) back to the recessed pane."""
    holes.append(r)
    u0, u1, z0, z1 = r
    d = -depth
    lquad(m, F, [(u0, z0, d), (u0, z0, 0), (u0, z1, 0), (u0, z1, d)], (1, 0, 0), key, -0.06)
    lquad(m, F, [(u1, z0, d), (u1, z0, 0), (u1, z1, 0), (u1, z1, d)], (-1, 0, 0), key, -0.06)
    lquad(m, F, [(u0, z0, d), (u1, z0, d), (u1, z0, 0), (u0, z0, 0)], (0, 1, 0), key, 0.04)
    lquad(m, F, [(u0, z1, d), (u1, z1, d), (u1, z1, 0), (u0, z1, 0)], (0, -1, 0), key, -0.14)
    return d


PANE = 0.12  # stand-alone parts (no wall to cut): pane distance in front of the wall they are stuck on


# --- facade parts ----------------------------------------------------------------------------------
class WinStyle:
    def __init__(self, frame="trim_white", sill="trim_white", lintel="trim_white", shutter=None, bars="cross",
                 curtain=0.5, planter=0.0, glass="glass", pediment=False):
        self.frame, self.sill, self.lintel, self.shutter, self.bars = frame, sill, lintel, shutter, bars
        self.curtain, self.planter, self.glass, self.pediment = curtain, planter, glass, pediment


def window(m, rng, F, u, z0, w, h, st, holes=None):
    """Window centred at u. With `holes` (a list) the wall gets an opening and the glass sits REVEAL back
    inside it; without (stand-alone part) the glass sits PANE in front of whatever wall it is put on.
    Glass, sky reflection and curtain are tiled side by side in one plane, never stacked."""
    t, fd = 0.28, 0.3
    r = (u - w / 2, u + w / 2, z0, z0 + h)
    dg = opening(m, F, r, holes, st.frame) if holes is not None else PANE
    inserts = [((u - w / 2 + 0.15, u - w / 2 + w * 0.35, z0 + h * 0.55, z0 + h - 0.15), "glass_light", -0.15)]  # sky reflection
    glass_shade = rng.uniform(-0.08, 0.08)
    if rng.random() < st.curtain:
        cz = z0 + h * rng.uniform(0.55, 0.75)
        inserts.append(((u - w / 2, u + w / 2, cz, z0 + h), "curtain", -0.1))
    tile_rect(m, F, r, dg, (st.glass, glass_shade), inserts)
    fk = st.frame
    fbox(m, F, u - w / 2 - t, u - w / 2, z0 - t, z0 + h + t, 0, fd, fk)
    fbox(m, F, u + w / 2, u + w / 2 + t, z0 - t, z0 + h + t, 0, fd, fk)
    fbox(m, F, u - w / 2, u + w / 2, z0 + h, z0 + h + t, 0, fd, fk)
    fbox(m, F, u - w / 2, u + w / 2, z0 - t, z0, 0, fd, fk)
    zt = z0 + h * (0.62 if st.bars == "cross" else 0.5)
    if st.bars in ("cross", "vert"):  # glazing bars stand on the glass; the upright stops at the cross bar
        spans = ((z0, zt - 0.09), (zt + 0.09, z0 + h)) if st.bars == "cross" else ((z0, z0 + h),)
        for a, b in spans:
            fbox(m, F, u - 0.08, u + 0.08, a, b, dg, dg + 0.14, fk)
    if st.bars in ("cross", "sash"):
        fbox(m, F, u - w / 2, u + w / 2, zt - 0.09, zt + 0.09, dg, dg + 0.16, fk)
    fbox(m, F, u - w / 2 - 0.55, u + w / 2 + 0.55, z0 - t - 0.32, z0 - t, 0, 0.62, st.sill, shades={"+y": 0.08})
    if st.pediment:
        top = z0 + h + t
        pd = 0.6
        m.poly(((u - w / 2 - 0.7, top, pd), (u + w / 2 + 0.7, top, pd), (u, top + 1.1, pd)), st.lintel, 0.05, T=F.T)
        fbox(m, F, u - w / 2 - 0.7, u + w / 2 + 0.7, top - 0.05, top + 0.1, 0, 0.72, st.lintel)
        for side in (-1, 1):
            p0, p1 = (u + side * (w / 2 + 0.7), top, pd), (u, top + 1.1, pd)
            q0, q1 = (p0[0], p0[1], 0.0), (p1[0], p1[1], 0.0)
            pts = (p0, p1, q1, q0) if side < 0 else (p1, p0, q0, q1)
            m.poly(pts, st.lintel, 0.1, T=F.T)
    elif st.lintel:
        fbox(m, F, u - w / 2 - 0.45, u + w / 2 + 0.45, z0 + h + t, z0 + h + t + 0.5, 0, 0.42, st.lintel, shades={"+y": 0.06})
    if st.shutter:
        sw = w * 0.5
        for side in (-1, 1):
            a = u + side * (w / 2 + t)
            u0, u1 = (a - sw, a) if side < 0 else (a, a + sw)
            n = 6
            for k in range(n):  # louvres: alternating steps
                fbox(m, F, u0, u1, z0 + h * k / n, z0 + h * (k + 1) / n, 0, 0.26 if k % 2 else 0.34, st.shutter, -0.04 * (k % 2))
    if st.planter and rng.random() < st.planter:
        pz = z0 - t - 0.32
        fbox(m, F, u - w / 2, u + w / 2, pz - 0.85, pz, 0.05, 0.85, "roof_orange", -0.05)
        for k in range(int(w / 0.55)):
            pu = u - w / 2 + 0.3 + k * 0.55
            key = rng.choice(("leaf", "leaf_dark", "flower_red", "flower_pink", "leaf", "flower_yellow"))
            c = F.at(pu, pz + 0.25, 0.45)
            m.ico(rng.uniform(0.3, 0.42), key, T=TRS(c), rng=rng, jit_amt=0.15, squash=0.9)


def door(m, rng, F, u, w, h, key, frame="trim_white", z0=1.0, fanlight=True, canopy=None, step="concrete", holes=None):
    r = (u - w / 2, u + w / 2, z0, z0 + h)
    dd = opening(m, F, r, holes, frame) if holes is not None else PANE
    fquad(m, F, *r, dd, key)
    pw, ph = w * 0.32, h * 0.32
    for i in (-1, 1):  # raised panels
        for j, (pz0, pz1) in enumerate(((z0 + h * 0.1, z0 + h * 0.42), (z0 + h * 0.52, z0 + h * 0.9))):
            fbox(m, F, u + i * w * 0.25 - pw / 2, u + i * w * 0.25 + pw / 2, pz0, pz1, dd, dd + 0.12, key, 0.05)
    fbox(m, F, u + w * 0.32, u + w * 0.42, z0 + h * 0.46, z0 + h * 0.52, dd, dd + 0.24, "gold", 0.1)
    t = 0.35
    top = z0 + h
    if fanlight:
        fr = (u - w / 2, u + w / 2, top + t, top + t + 1.1)
        fl = opening(m, F, fr, holes, frame) if holes is not None else PANE
        fquad(m, F, *fr, fl, "glass")
        fbox(m, F, u - w / 2, u + w / 2, top, top + t, 0, 0.3, frame)
        top += t + 1.1
    fbox(m, F, u - w / 2 - t, u - w / 2, z0, top, 0, 0.3, frame)  # posts stop under the head
    fbox(m, F, u + w / 2, u + w / 2 + t, z0, top, 0, 0.3, frame)
    fbox(m, F, u - w / 2 - t - 0.2, u + w / 2 + t + 0.2, top, top + t + 0.2, 0, 0.4, frame)
    if step:  # on a building the step starts at the plinth face, so its top never lies on the plinth top
        s0 = 0.3 if holes is not None else 0.0
        fbox(m, F, u - w / 2 - 0.7, u + w / 2 + 0.7, 0, z0, s0, 1.5, step, shades={"+y": 0.05})
        if z0 > 0.6:
            fbox(m, F, u - w / 2 - 0.5, u + w / 2 + 0.5, 0, z0 * 0.5, 1.5, 2.3, step, shades={"+y": 0.05})
    if canopy:
        cz = top + t + 0.3
        m.poly(((u - w / 2 - 1.1, cz + 0.8, 0), (u + w / 2 + 1.1, cz + 0.8, 0), (u + w / 2 + 1.1, cz, 2.0), (u - w / 2 - 1.1, cz, 2.0)), canopy, 0.05, T=F.T)
        m.poly(((u - w / 2 - 1.1, cz, 2.0), (u + w / 2 + 1.1, cz, 2.0), (u + w / 2 + 1.1, cz + 0.8, 0), (u - w / 2 - 1.1, cz + 0.8, 0)), canopy, -0.2, T=F.T)
        fbox(m, F, u - w / 2 - 1.1, u + w / 2 + 1.1, cz - 0.25, cz, 1.8, 2.05, canopy, back=True)
        for side in (-1, 1):
            fbox(m, F, u + side * (w / 2 + 0.8) - 0.12, u + side * (w / 2 + 0.8) + 0.12, cz - 1.0, cz, 0, 1.6, "trim_dark")
    return top + t + 0.2


def awning(m, F, u0, u1, z_top, drop=2.0, out=4.0, keys=("awning_yellow", "trim_white"), stripe=1.4, valance=0.7):
    n = max(1, int(round((u1 - u0) / stripe)))
    sw = (u1 - u0) / n
    for i in range(n):
        key = keys[i % len(keys)]
        a, b = u0 + i * sw, u0 + (i + 1) * sw
        m.card(((a, z_top, 0.0), (b, z_top, 0.0), (b, z_top - drop, out), (a, z_top - drop, out)), key, 0.04, T=F.T, back_shade=-0.25)
        m.card(((a, z_top - drop, out), (b, z_top - drop, out), (b, z_top - drop - valance, out), (a, z_top - drop - valance, out)), key, -0.02, T=F.T, back_shade=-0.2)
    for side, u in ((-1, u0), (1, u1)):  # side cheeks
        pts = [(u, z_top, 0.0), (u, z_top - drop, out), (u, z_top - drop - valance, out), (u, z_top - drop - valance * 0.5, 0.0)]
        m.card(pts if side > 0 else list(reversed(pts)), keys[0], -0.08, T=F.T)
    for u in (u0 + 0.3, u1 - 0.3):  # support arms
        m.tube(F.at(u, z_top - drop - 0.6, 0.0), F.at(u, z_top - drop + 0.05, out - 0.15), 0.07, 4, "metal_dark")


def shopfront(m, rng, F, u0, u1, z0, z1, awn_keys, sign_key="trim_dark", frame="trim_dark", holes=None):
    """Two display windows either side of a glazed door. Panes are recessed into wall openings
    when `holes` is given, otherwise they sit PANE in front (stand-alone part)."""
    door_u = (u0 + u1) / 2
    dl, dr = door_u - 2.0, door_u + 2.0  # outer edges of the door posts
    for a, b in ((u0, dl), (dr, u1)):
        fbox(m, F, a, b, z0, z0 + 1.3, 0, 0.35, frame, shades={"+y": 0.05})  # stall riser
        r = (a, b, z0 + 1.3, z1)
        dg = opening(m, F, r, holes, frame) if holes is not None else PANE
        shelves = [((a + 0.5, b - 0.5, z0 + 2.2 + k * 1.5, z0 + 2.35 + k * 1.5), "trim_cream", -0.2) for k in range(3)]
        tile_rect(m, F, r, dg, ("glass", 0.04), shelves)  # goods shelves tiled into the glass, not over it
        n = max(1, int((b - a) / 3.5))
        for k in range(1, n):
            u = a + (b - a) * k / n
            fbox(m, F, u - 0.18, u + 0.18, z0 + 1.3, z1, dg, 0.3, frame)
    dr_ = (door_u - 1.6, door_u + 1.6, z0, z1 - 1.0)
    dd = opening(m, F, dr_, holes, frame) if holes is not None else PANE
    fquad(m, F, *dr_, dd, "glass_light", -0.1)
    tr = (door_u - 1.6, door_u + 1.6, z1 - 0.7, z1)
    dt = opening(m, F, tr, holes, frame) if holes is not None else PANE
    fquad(m, F, *tr, dt, "glass", 0.04)
    for s in (-1, 1):  # door posts, just outside the door opening
        a, b = (dl, door_u - 1.6) if s < 0 else (door_u + 1.6, dr)
        fbox(m, F, a, b, z0, z1, 0, 0.36, frame)
    fbox(m, F, door_u - 1.6, door_u + 1.6, z1 - 1.0, z1 - 0.7, 0, 0.36, frame)
    fbox(m, F, u0 - 0.9, u0, z0 - 1.0, z1 + 2.4, 0, 0.55, frame, shades={"+y": 0.05})
    fbox(m, F, u1, u1 + 0.9, z0 - 1.0, z1 + 2.4, 0, 0.55, frame, shades={"+y": 0.05})
    fbox(m, F, u0, u1, z1, z1 + 2.4, 0, 0.5, sign_key, shades={"+y": 0.05})
    fbox(m, F, u0 - 1.1, u1 + 1.1, z1 + 2.4, z1 + 2.8, 0, 0.75, frame, shades={"+y": 0.08})
    x = u0 + 1.5
    while x < u1 - 2.5:  # abstract sign lettering
        lw = rng.uniform(0.6, 1.2)
        fbox(m, F, x, x + lw, z1 + 0.7, z1 + 1.7, 0.5, 0.66, rng.choice(("trim_white", "awning_yellow")), 0.1)
        x += lw + 0.35
    awning(m, F, u0 + 0.2, u1 - 0.2, z1 - 0.2, keys=awn_keys)


def balcony(m, F, u, z, w, depth=2.4, key="concrete", rail="metal_dark"):
    fbox(m, F, u - w / 2, u + w / 2, z - 0.45, z, 0, depth, key, shades={"+y": 0.05, "-y": -0.15})
    rh = 2.4
    fbox(m, F, u - w / 2 + 0.2, u + w / 2 - 0.2, z + rh - 0.15, z + rh, depth - 0.25, depth - 0.05, rail, back=True)
    fbox(m, F, u - w / 2 + 0.2, u + w / 2 - 0.2, z + 0.25, z + 0.4, depth - 0.22, depth - 0.08, rail, back=True)
    n = max(3, int(w / 0.7))
    for k in range(1, n):  # balusters between the rails, not through them
        pu = u - w / 2 + 0.1 + (w - 0.2) * k / n
        for a, b in ((z, z + 0.25), (z + 0.4, z + rh - 0.15)):
            fbox(m, F, pu - 0.06, pu + 0.06, a, b, depth - 0.2, depth - 0.1, rail, back=True)
    for s in (-1, 1):
        su = u + s * (w / 2 - 0.1)
        fbox(m, F, su - 0.1, su + 0.1, z + rh - 0.15, z + rh + 0.12, 0, depth, rail)
        for k in range(2, 5):  # (none near the wall, where window sills stick out)
            pd = depth * k / 4 - (0.1 if k == 4 else 0.0)
            fbox(m, F, su - 0.06, su + 0.06, z, z + rh - 0.15, pd - 0.05, pd + 0.05, rail, back=True)
    for k, x in enumerate((-0.25, 0.25)):  # potted plants
        c = F.at(u + x * w, z + 0.5, depth * 0.55)
        m.cyl(0.4, 0.3, 0.7, 6, "roof_orange", T=TRS(c - Vector((0, 0, 0.5))))
        m.ico(0.55, "leaf", T=TRS(c + Vector((0, 0, 0.55))), squash=0.9)


def ac_unit(m, F, u, z, d0=0.25):
    fbox(m, F, u - 1.25, u + 1.25, z, z + 1.55, d0, d0 + 1.05, "metal_light", shades={"+y": 0.05, "-x": -0.05})
    T = F.T @ Matrix.Translation((u + 0.35, z + 0.78, d0 + 0.95))
    m.cyl(0.6, 0.6, 0.22, 10, "metal_dark", T=T)  # fan face 0.12 proud of the casing
    for k in range(4):  # grille bars 0.1 in front of the fan
        fbox(m, F, u - 0.3, u + 1.0, z + 0.3 + k * 0.33, z + 0.36 + k * 0.33, d0 + 1.05, d0 + 1.35, "metal")
    for k in range(3):
        fbox(m, F, u - 1.1, u - 0.55, z + 0.35 + k * 0.35, z + 0.45 + k * 0.35, d0 + 1.05, d0 + 1.2, "metal_dark")
    for s in (-0.9, 0.9):
        fbox(m, F, u + s - 0.08, u + s + 0.08, z - 0.4, z, 0, d0 + 1.0, "metal_dark")
    fbox(m, F, u - 1.45, u - 1.3, z - 1.2, z + 0.5, 0, 0.4, "trim_white")  # short drip pipe, stops above the window below


def drainpipe(m, F, u, z_top, key="metal_dark"):
    """Pipe in lengths between brackets (no face runs inside another), hopper on top, shoe at the foot."""
    fbox(m, F, u - 0.32, u + 0.32, z_top - 0.6, z_top + 0.1, 0.05, 0.62, key)  # hopper
    fbox(m, F, u - 0.3, u + 0.3, 0.0, 0.45, 0.12, 0.9, key)  # shoe
    z, cuts = 2.5, [0.45]
    while z < z_top - 1:
        fbox(m, F, u - 0.21, u + 0.21, z, z + 0.18, 0.0, 0.6, key, 0.05)
        cuts += [z, z + 0.18]
        z += 3.5
    cuts.append(z_top - 0.6)
    for a, b in zip(cuts[0::2], cuts[1::2]):
        fbox(m, F, u - 0.17, u + 0.17, a, b, 0.12, 0.46, key)


def sat_dish(m, T, r=1.3):
    """Dish facing local +Z (tilted by T), on a short arm reaching back to local origin."""
    bm = bmesh.new()
    n = 12
    rim = [bm.verts.new((r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), 0.45 * r)) for i in range(n)]
    back = [bm.verts.new((0.55 * r * math.cos(2 * math.pi * i / n), 0.55 * r * math.sin(2 * math.pi * i / n), 0.12 * r)) for i in range(n)]
    cf = bm.verts.new((0, 0, 0.2 * r))
    cb = bm.verts.new((0, 0, 0.0))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((cf, rim[i], rim[j]))
        bm.faces.new((rim[j], rim[i], back[i], back[j]))
        bm.faces.new((cb, back[j], back[i]))
    m.add_bm(bm, "trim_white", T=T, keyfn=lambda f: None, shadefn=lambda f: 0.0, jit=0.03)
    focal = T @ Vector((0, 0, 1.25 * r))
    m.tube(T @ Vector((0, -r * 0.95, 0.42 * r)), focal, 0.05, 4, "metal")
    m.add_bm(bm_cube(0.22 * r, 0.22 * r, 0.42 * r), "metal_dark", T=T @ Matrix.Translation((0, 0, 1.3 * r)))
    m.tube(T @ Vector((0, 0, 0.0)), T @ Vector((0, 0, -0.9 * r)), 0.09, 5, "metal")


def tv_aerial(m, base, h=4.2, rot=0.0):
    """Fishbone TV aerial on a mast from `base` (world point)."""
    b = Vector(base)
    m.tube(b, b + Vector((0, 0, h)), 0.08, 4, "metal")
    R = Matrix.Rotation(rot, 4, "Z")
    top = b + Vector((0, 0, h - 0.35))
    m.add_bm(bm_cube(3.8, 0.1, 0.1), "metal", T=Matrix.Translation(top) @ R)
    for k in range(9):
        x = -1.7 + k * 0.42
        L = 1.9 - k * 0.12
        m.add_bm(bm_cube(0.07, L, 0.07), "metal_light", T=Matrix.Translation(top) @ R @ Matrix.Translation((x, 0, 0.02)))
    m.add_bm(bm_cube(0.08, 1.6, 1.0), "metal_dark", T=Matrix.Translation(top) @ R @ Matrix.Translation((-1.95, 0, 0)))
    low = b + Vector((0, 0, h * 0.62))
    m.add_bm(bm_cube(2.2, 0.08, 0.08), "metal", T=Matrix.Translation(low) @ Matrix.Rotation(rot + 0.6, 4, "Z"))
    for k in range(5):
        m.add_bm(bm_cube(0.06, 1.1 - k * 0.12, 0.06), "metal_light", T=Matrix.Translation(low) @ Matrix.Rotation(rot + 0.6, 4, "Z") @ Matrix.Translation((-0.9 + k * 0.45, 0, 0)))


def chimney(m, x, y, z0, z1, w=2.4, d=1.7, key="wall_brick", pots=2, cap="concrete"):
    m.box(x - w / 2, x + w / 2, y - d / 2, y + d / 2, z0, z1, key, shades={"+x": -0.05, "-y": 0.02})
    m.box(x - w / 2 - 0.15, x + w / 2 + 0.15, y - d / 2 - 0.15, y + d / 2 + 0.15, z1 - 0.9, z1 - 0.6, key, 0.06)
    m.box(x - w / 2 - 0.25, x + w / 2 + 0.25, y - d / 2 - 0.25, y + d / 2 + 0.25, z1, z1 + 0.35, cap, 0.05)
    for k in range(pots):
        px = x + (k - (pots - 1) / 2) * (w / max(pots, 1)) * 0.9
        up = 0.25 * (k % 2)  # neighbouring pots at different heights: rims never share a plane
        m.cyl(0.36, 0.3, 1.0 + up, 7, "roof_orange", T=TRS((px, y, z1 + 0.35)))  # top hidden inside the rim
        m.cyl(0.4, 0.4, 0.18, 7, "roof_orange", T=TRS((px, y, z1 + 1.3 + up)), shade=0.05)
    return Vector((x, y, z1 + 0.35))


# --- roofs -----------------------------------------------------------------------------------------
def banded(fc_z0, band):
    def shade(f):
        if f.normal.z < 0.15:
            return -0.05
        c = f.calc_center_median().z
        return -0.07 if int((c - fc_z0) / band) % 2 else 0.0
    return shade


def hip_roof(m, W, D, z0, h, o, key, fascia="trim_white", band=1.1):
    X, Y = W / 2 + o, D / 2 + o
    rx = max(0.0, X - Y)
    bm = bmesh.new()
    lo = [bm.verts.new(p) for p in ((-X, -Y, z0 - 0.5), (X, -Y, z0 - 0.5), (X, Y, z0 - 0.5), (-X, Y, z0 - 0.5))]
    ev = [bm.verts.new(p) for p in ((-X, -Y, z0), (X, -Y, z0), (X, Y, z0), (-X, Y, z0))]
    if rx > 0.01:
        r0, r1 = bm.verts.new((-rx, 0, z0 + h)), bm.verts.new((rx, 0, z0 + h))
        bm.faces.new((ev[0], ev[1], r1, r0))
        bm.faces.new((ev[2], ev[3], r0, r1))
        bm.faces.new((ev[1], ev[2], r1))
        bm.faces.new((ev[3], ev[0], r0))
    else:
        apex = bm.verts.new((0, 0, z0 + h))
        for i in range(4):
            bm.faces.new((ev[i], ev[(i + 1) % 4], apex))
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((lo[i], lo[j], ev[j], ev[i]))
    bm.faces.new(list(reversed(lo)))
    bands(bm, (0, 0, 1), z0 + band, band, int(h / band))
    m.add_bm(bm, key, keyfn=lambda f: fascia if abs(f.normal.z) < 0.15 else None, shadefn=banded(z0, band), jit=0.03)
    if rx > 0.01:
        m.tube((-rx - 0.1, 0, z0 + h + 0.05), (rx + 0.1, 0, z0 + h + 0.05), 0.35, 4, key, shade=-0.1)
    return lambda y: z0 + h * (y + Y) / Y  # roof height over the front slope


def gable_roof(m, W, D, z0, h, o, key, wall_key, fascia="trim_white", band=1.1, side_o=0.8):
    X, Y = W / 2 + side_o, D / 2 + o
    thick = 0.5
    for sgn in (-1, 1):  # front and back slopes (back one 0.12 longer each end: end faces never coplanar)
        Xs = X + (0.12 if sgn > 0 else 0.0)
        pts = [(-Xs, sgn * Y, z0), (Xs, sgn * Y, z0), (Xs, 0, z0 + h), (-Xs, 0, z0 + h)]
        if sgn > 0:
            pts = [pts[1], pts[0], pts[3], pts[2]]
        bm = bmesh.new()
        top = [Vector(p) for p in pts]
        nrm = (top[1] - top[0]).cross(top[2] - top[1]).normalized()
        a = [bm.verts.new(p) for p in top]
        b = [bm.verts.new(p - nrm * thick) for p in top]
        bm.faces.new(a)
        bm.faces.new(list(reversed(b)))
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((b[i], b[j], a[j], a[i]))
        bands(bm, (0, 0, 1), z0 + band, band, int(h / band))
        m.add_bm(bm, key, keyfn=lambda f: fascia if f.normal.z < 0.3 and abs(f.normal.x) < 0.5 else None, shadefn=banded(z0, band), jit=0.03)
    m.tube((-X - 0.3, 0, z0 + h + 0.1), (X + 0.3, 0, z0 + h + 0.1), 0.35, 4, key, shade=-0.1)
    gh = h * (D / 2) / Y
    for sx in (-1, 1):  # gable end walls
        x = sx * W / 2
        pts = [(0, -D / 2), (0, D / 2), (0, 0)]
        bm = bm_prism([(-D / 2, 0), (D / 2, 0), (0, gh)], 0.3)
        T = Matrix.Translation((x - (0.3 if sx > 0 else 0), 0, z0)) @ Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
        m.add_bm(bm, wall_key, T=T)
    return lambda y: z0 + h * (y + Y) / Y


def flat_roof(m, rng, W, D, z0, wall_key, coping="trim_white", parapet=1.4, extras=True):
    m.box(-W / 2 + 0.3, W / 2 - 0.3, -D / 2 + 0.3, D / 2 - 0.3, z0 - 0.2, z0 + 0.4, "roof_slate", skip=("-z",))  # well clear of the wall top
    t = 0.6
    for (x0, x1, y0, y1) in ((-W / 2, W / 2, -D / 2, -D / 2 + t), (-W / 2, W / 2, D / 2 - t, D / 2), (-W / 2, -W / 2 + t, -D / 2 + t, D / 2 - t), (W / 2 - t, W / 2, -D / 2 + t, D / 2 - t)):
        m.box(x0, x1, y0, y1, z0, z0 + parapet, wall_key, skip=("-z",))
    m.box(-W / 2 - 0.2, W / 2 + 0.2, -D / 2 - 0.2, -D / 2 + t + 0.1, z0 + parapet, z0 + parapet + 0.3, coping, 0.05)
    m.box(-W / 2 - 0.2, W / 2 + 0.2, D / 2 - t - 0.1, D / 2 + 0.2, z0 + parapet, z0 + parapet + 0.3, coping, 0.05)
    m.box(-W / 2 - 0.2, -W / 2 + t + 0.1, -D / 2 + t + 0.1, D / 2 - t - 0.1, z0 + parapet, z0 + parapet + 0.3, coping, 0.05)
    m.box(W / 2 - t - 0.1, W / 2 + 0.2, -D / 2 + t + 0.1, D / 2 - t - 0.1, z0 + parapet, z0 + parapet + 0.3, coping, 0.05)
    if extras:
        hx, hy = W * 0.18, D * 0.15
        m.box(hx - 2.2, hx + 2.2, hy - 1.8, hy + 1.8, z0, z0 + 4.2, wall_key, skip=("-z",))  # stair hut
        m.box(hx - 2.5, hx + 2.5, hy - 2.1, hy + 2.1, z0 + 4.2, z0 + 4.6, coping, 0.05)
        F = Facade((hx, hy - 1.8, 0), (1, 0, 0), (0, -1, 0))
        fbox(m, F, -0.9, 0.9, z0 + 0.1, z0 + 3.2, 0, 0.15, "door_wood", -0.05)
        for k in range(2):  # vents
            vx, vy = -W * 0.25 + k * 3, -D * 0.1
            m.cyl(0.35, 0.35, 1.6, 6, "metal", T=TRS((vx, vy, z0)))
            m.cyl(0.6, 0.0, 0.5, 6, "metal_dark", T=TRS((vx, vy, z0 + 1.6)))
    return z0


# --- buildings -------------------------------------------------------------------------------------
def quoins(m, F, width, z0, z1, key, size=1.0, keepout=()):
    """Corner stones up both edges; blocks are trimmed back from `keepout` rects (shutters) so they never sit inside them."""
    z, k = z0, 0
    while z + size * 0.6 < z1:
        long = k % 2 == 0
        for side in (-1, 1):
            u = side * width / 2
            u0, u1 = (u - (1.6 if long else 1.0), u) if side > 0 else (u, u + (1.6 if long else 1.0))
            for (a, b, c, e) in keepout:
                if c < z + size * 0.85 and e > z and a < u1 and b > u0:
                    u0, u1 = (max(u0, b + 0.15), u1) if side > 0 else (u0, min(u1, a - 0.15))
            if u1 - u0 > 0.3:
                fbox(m, F, u0, u1, z, z + size * 0.85, 0, 0.12, key, 0.03 * (k % 2))
        z += size
        k += 1


def building(name, W, D, floors, fh, wall, trim, roof, roof_key, *, roof_h=8.0, overhang=1.0, win=(3.0, 5.0),
             front_n=3, side_n=2, back_n=3, style=None, side_style=None, ground="door", door_key="door_wood",
             door_u=0.0, awn=("awning_yellow", "trim_white"), sign="trim_dark", balconies=(), balcony_w=None,
             balcony_cols=None, dormers=0, chimneys=(), aerial=None, dishes=(), acs=(), drainpipes=(), cornice=True, dentils=True,
             quoin=None, courses=True, plinth_key="concrete", door_canopy=None, blank_sides=False, roof_extras=True):
    rng = rng_for(name)
    m = Mesh(jit=0.03)
    style = style or WinStyle(trim, trim, trim)
    side_style = side_style or WinStyle(style.frame, style.sill, style.lintel, None, style.bars, style.curtain, 0.0, style.glass)
    plinth = 1.0
    H = plinth + floors * fh
    m.box(-W / 2 - 0.3, W / 2 + 0.3, -D / 2 - 0.3, D / 2 + 0.3, 0, plinth, plinth_key, skip=("-z", "+z"))
    for (x0, x1, y0, y1) in ((-W / 2 - 0.3, W / 2 + 0.3, -D / 2 - 0.3, -D / 2), (-W / 2 - 0.3, W / 2 + 0.3, D / 2, D / 2 + 0.3),
                             (-W / 2 - 0.3, -W / 2, -D / 2, D / 2), (W / 2, W / 2 + 0.3, -D / 2, D / 2)):  # plinth top: a ring round the walls
        m.poly(((x0, y0, plinth), (x1, y0, plinth), (x1, y1, plinth), (x0, y1, plinth)), plinth_key, 0.0)
    m.box(-W / 2, W / 2, -D / 2, D / 2, plinth, H, wall, skip=("-z", "-x", "+x", "-y", "+y"))  # top; sides tiled below
    F = facades(W, D)
    holes = {face: [] for face in F}
    if courses:
        for k in range(1, floors):
            z = plinth + k * fh
            m.box(-W / 2 - 0.25, W / 2 + 0.25, -D / 2 - 0.25, D / 2 + 0.25, z - 0.25, z + 0.25, trim, skip=("-z",), shades={"+z": 0.06})
    if cornice:
        m.box(-W / 2 - 0.5, W / 2 + 0.5, -D / 2 - 0.5, D / 2 + 0.5, H - 0.9, H - 0.4, trim, shades={"+z": 0.06, "-z": -0.15})
        m.box(-W / 2 - 0.8, W / 2 + 0.8, -D / 2 - 0.8, D / 2 + 0.8, H - 0.4, H, trim, shades={"+z": 0.06, "-z": -0.15})
        if dentils:
            for face in ("front", "right", "back", "left"):
                Fc, width = F[face]
                n = int(width / 1.3)
                for k in range(n):
                    u = -width / 2 + 0.7 + k * (width - 1.4) / max(n - 1, 1)
                    fbox(m, Fc, u - 0.28, u + 0.28, H - 1.5, H - 0.9, 0, 0.4, trim, -0.03)
    ww, wh = win
    shutters = {face: [] for face in F}
    # windows on every floor
    for face, (Fc, width) in F.items():
        n = {"front": front_n, "back": back_n}.get(face, 0 if blank_sides else side_n)
        if n == 0:
            continue
        st = style if face == "front" else side_style
        for f in range(floors):
            z0 = plinth + f * fh + fh * 0.25
            for k in range(n):
                u = -width / 2 + width * (k + 0.5) / n
                if face == "front" and f == 0 and ground != "windows":
                    continue
                if face == "back" and f == 0 and abs(u) < ww:
                    door(m, rng, Fc, u, 3.4, 6.8, "door_wood", trim, z0=plinth, fanlight=False, holes=holes[face])
                    continue
                hh = wh * (0.85 if f == 0 and face == "front" else 1.0)
                window(m, rng, Fc, u, z0, ww, hh, st, holes=holes[face])
                if st.shutter:
                    shutters[face].append((u - ww - 0.28, u + ww + 0.28, z0, z0 + hh))
    Ff, _ = F["front"]
    if ground == "door":
        door(m, rng, Ff, door_u, 3.6, 7.0, door_key, trim, z0=plinth, canopy=door_canopy, holes=holes["front"])
        for k in range(front_n):
            u = -W / 2 + W * (k + 0.5) / front_n
            if abs(u - door_u) > ww:
                window(m, rng, Ff, u, plinth + fh * 0.25, ww, wh * 0.85, style, holes=holes["front"])
    elif ground == "shop":
        shopfront(m, rng, Ff, -W / 2 + 1.6, W / 2 - 1.6, plinth, plinth + fh * 0.72, awn, sign, holes=holes["front"])
    if quoin:
        for face in ("front", "back"):
            Fc, width = F[face]
            q0 = plinth + fh if (face == "front" and ground == "shop") else plinth  # not through the shop pilasters
            quoins(m, Fc, width, q0, H - 1.0, quoin, keepout=shutters[face])
    face_shade = {"front": 0.0, "right": -0.04, "back": -0.06, "left": -0.02}
    for face, (Fc, width) in F.items():  # walls: one plane per side with the openings cut out
        tile_rect(m, Fc, (-width / 2, width / 2, plinth, H), 0.0, (wall, face_shade[face]), holes=holes[face])
    for f in balconies:
        bw = balcony_w or (ww + 2.6)
        for k in range(front_n):
            if balcony_cols is not None and k not in balcony_cols:
                continue
            u = -W / 2 + W * (k + 0.5) / front_n
            balcony(m, Ff, u, plinth + f * fh + fh * 0.25 - 0.62, bw)
    for (face, f, u) in acs:
        Fc, _ = F[face]
        ac_unit(m, Fc, u, plinth + f * fh + fh * 0.12)
    for (face, u) in drainpipes:
        Fc, width = F[face]
        drainpipe(m, Fc, u * width / 2, H - (1.7 if cornice else 0.5))  # hopper below the cornice
    for (face, f, u) in dishes:
        if face == "roof":
            continue
        Fc, _ = F[face]
        base = Fc.T @ Matrix.Translation((u, plinth + f * fh + fh * 0.6, 0.0))
        m.add_bm(bm_cube(0.8, 0.8, 0.25), "metal", T=base @ Matrix.Translation((0, 0, 0.12)))
        sat_dish(m, base @ Matrix.Translation((0, 0, 1.1)) @ Euler((math.radians(-22), math.radians(25), 0)).to_matrix().to_4x4(), 1.25)
    # roof
    if roof == "hip":
        zfront = hip_roof(m, W, D, H, roof_h, overhang, roof_key, trim)
    elif roof == "gable":
        zfront = gable_roof(m, W, D, H, roof_h, overhang, roof_key, wall, trim)
    else:
        flat_roof(m, rng, W, D, H, wall, trim, extras=roof_extras)
        zfront = None
    if dormers and zfront:
        Y = D / 2 + overhang
        pitch = roof_h / Y
        dw, dh = 4.4, 4.0
        yf = -D / 2 + 1.2
        zb = zfront(yf) - 0.3
        depth = (dh + 2.0 + 0.6) / pitch + 0.5
        for k in range(dormers):
            x = (k - (dormers - 1) / 2) * (W / (dormers + 0.6))
            m.box(x - dw / 2, x + dw / 2, yf, yf + depth, zb, zb + dh, wall, skip=("-z", "-y"))
            Fd = Facade((x, yf, 0), (1, 0, 0), (0, -1, 0))
            dholes = []
            window(m, rng, Fd, 0, zb + 0.9, 2.2, 2.6, WinStyle(style.frame, style.sill, None, None, "vert", 0.4, 0.0, style.glass), holes=dholes)
            tile_rect(m, Fd, (-dw / 2, dw / 2, zb, zb + dh), 0.0, (wall, 0.0), holes=dholes)
            rz = zb + dh
            for s in (-1, 1):
                e = 0.5 if s < 0 else 0.62  # stagger the two slab ends so they never share a plane
                pts = [(x + s * (dw / 2 + 0.5), yf - e, rz - 0.1), (x + s * (dw / 2 + 0.5), yf + depth + e - 0.5, rz - 0.1), (x, yf + depth + e - 0.5, rz + 2.0), (x, yf - e, rz + 2.0)]
                if s < 0:
                    pts = [pts[1], pts[0], pts[3], pts[2]]
                slab(m, pts, 0.35, roof_key, jit=0.03)
            m.poly(((x - dw / 2, yf, rz), (x + dw / 2, yf, rz), (x, yf, rz + 1.9)), wall)
    tops = []
    for (cx, cy, pots) in chimneys:
        tops.append(chimney(m, cx, cy, H - 1.0, H + roof_h * (0.9 if roof != "flat" else 0) + 3.5, key="wall_brick" if wall != "wall_brick" else "trim_cream", pots=pots))
    if aerial is not None:
        if aerial == "chimney" and tops:
            tv_aerial(m, tops[0], 4.5, 0.4)
        else:
            ax, ay = aerial
            tv_aerial(m, (ax, ay, H + (0.0 if roof == "flat" else roof_h * 0.6)), 5.0, 0.4)
    for (face, x, y) in dishes:
        if face != "roof":
            continue
        z = H + (0.0 if roof == "flat" else roof_h * 0.5)
        m.tube((x, y, z - 0.5), (x, y, z + 1.6), 0.12, 5, "metal")
        sat_dish(m, Matrix.Translation((x, y, z + 2.2)) @ Euler((math.radians(65), 0, math.radians(200))).to_matrix().to_4x4(), 1.3)
    return m


@asset("Buildings")
def Building_TownhouseOchre():
    return building("Building_TownhouseOchre", 24, 20, 4, 10.5, "wall_ochre", "trim_white", "hip", "roof_orange",
                    roof_h=9, win=(3.2, 5.2), front_n=3, side_n=2,
                    style=WinStyle("trim_white", "trim_white", "trim_white", "door_green", "cross", 0.5, 0.5),
                    door_key="door_green", dormers=2, chimneys=((-7, 2, 3), (7.5, 4, 2)), aerial="chimney",
                    acs=(("right", 1, 2.0),), drainpipes=(("front", 0.97),), quoin="trim_cream", door_canopy="trim_white")


@asset("Buildings")
def Building_NarrowBlue():
    return building("Building_NarrowBlue", 13, 18, 5, 9.5, "wall_blue", "trim_white", "flat", "roof_slate",
                    win=(2.8, 4.8), front_n=2, side_n=2, back_n=2, door_key="trim_white", door_u=-2.6,
                    style=WinStyle("trim_white", "trim_white", "trim_white", None, "vert", 0.6),
                    balconies=(2,), balcony_w=4.4, dishes=(("front", 3, 3.4), ("roof", -3, 4)), aerial=(2.5, 5),
                    acs=(("front", 1, 3.4), ("left", 2, -2.0), ("left", 3, 3.0)), dentils=False, courses=True)


@asset("Buildings")
def Building_RoseShop():
    return building("Building_RoseShop", 22, 18, 3, 10.5, "wall_rose", "trim_cream", "hip", "roof_brown",
                    roof_h=8, win=(3.0, 5.0), front_n=3, side_n=2, ground="shop", awn=("awning_yellow", "awning_yellow", "trim_cream"),
                    sign="awning_yellow", style=WinStyle("trim_cream", "trim_cream", "trim_cream", "roof_brown", "cross", 0.9, 0.3),
                    dormers=2, chimneys=((-6, 1, 2), (0, 3, 2), (6.5, 1, 3)), aerial="chimney", acs=(("right", 1, -3),),
                    drainpipes=(("front", -0.97),), dentils=False)


@asset("Buildings")
def Building_CornerTerracotta():
    return building("Building_CornerTerracotta", 30, 26, 4, 10.5, "wall_terracotta", "trim_cream", "hip", "roof_slate",
                    roof_h=10, win=(3.0, 5.4), front_n=4, side_n=4, ground="shop", awn=("awning_red", "trim_white"),
                    sign="awning_green", style=WinStyle("trim_cream", "trim_cream", "trim_cream", None, "cross", 0.6, 0.2, pediment=True),
                    balconies=(1, 2), balcony_w=5.2, balcony_cols=(1, 2), chimneys=((-9, 3, 3), (9, -2, 3)), dishes=(("roof", 4, 6),),
                    aerial=(-3, 4), acs=(("right", 1, 6), ("right", 2, -6), ("back", 2, 0)), quoin="trim_cream")


@asset("Buildings")
def Building_TerraceCream():
    return building("Building_TerraceCream", 18, 16, 2, 10, "wall_cream", "trim_white", "gable", "roof_red",
                    roof_h=7, win=(3.0, 5.0), front_n=2, side_n=0, back_n=2, door_key="door_red", door_u=-4.5,
                    style=WinStyle("trim_white", "trim_white", "trim_white", None, "sash", 0.6, 0.4),
                    chimneys=((-8.4, 0, 3), (8.4, 0, 3)), aerial="chimney", dishes=(("front", 1, 7.4),),
                    drainpipes=(("front", 0.98),), dentils=False, cornice=False, door_canopy="roof_red", blank_sides=True)


@asset("Buildings")
def Building_BrickTerrace():
    return building("Building_BrickTerrace", 18, 16, 3, 10, "wall_brick", "trim_white", "gable", "roof_slate",
                    roof_h=7.5, win=(3.0, 5.4), front_n=2, side_n=0, back_n=2, door_key="door_blue", door_u=4.5,
                    style=WinStyle("trim_white", "trim_white", "trim_cream", None, "sash", 0.7, 0.0),
                    chimneys=((-8.4, 0, 4),), aerial="chimney", drainpipes=(("front", -0.98),), dentils=False,
                    cornice=False, blank_sides=True, quoin=None)


@asset("Buildings")
def Building_CornerShop():
    return building("Building_CornerShop", 20, 16, 1, 12, "wall_mint", "trim_white", "flat", "roof_slate",
                    win=(3.0, 4.8), front_n=3, side_n=2, back_n=2, ground="shop", awn=("awning_green", "trim_white"),
                    sign="awning_green", acs=(("right", 0, 0.0),), dentils=False, courses=False, roof_extras=False,
                    dishes=(("roof", 5, 3),))


@asset("Buildings")
def Building_ApartmentGrey():
    return building("Building_ApartmentGrey", 26, 20, 7, 9, "wall_grey", "trim_white", "flat", "roof_slate",
                    win=(3.4, 4.6), front_n=4, side_n=3, back_n=4, door_key="glass_light", door_canopy="trim_dark",
                    style=WinStyle("trim_dark", "trim_white", None, None, "vert", 0.5), balconies=(1, 2, 3, 4, 5, 6), balcony_w=4.6, balcony_cols=(0, 3),
                    dishes=(("roof", -6, 5), ("roof", 6, 6), ("front", 4, 11.5)), aerial=(-2, -5),
                    acs=(("right", 1, 3), ("right", 3, -4), ("right", 5, 2), ("left", 2, 0)), dentils=False, courses=True)


# --- building parts (to decorate your own buildings) ---------------------------------------------
WALL = Facade((0, 0, 0), (1, 0, 0), (0, -1, 0))  # parts stick out of a wall on the XZ plane towards -Y


@asset("BuildingParts")
def Part_TVAerial():
    m = Mesh(jit=0.02)
    m.box(-0.5, 0.5, -0.5, 0.5, 0, 0.3, "metal_dark")
    tv_aerial(m, (0, 0, 0.3), 5.0, 0.4)
    return m


@asset("BuildingParts")
def Part_SatelliteDish():
    m = Mesh(jit=0.02)
    m.box(-0.5, 0.5, 0, 0.25, 0.2, 1.4, "metal")
    sat_dish(m, WALL.T @ Matrix.Translation((0, 0.8, 1.1)) @ Euler((math.radians(-22), math.radians(25), 0)).to_matrix().to_4x4(), 1.25)
    return m


@asset("BuildingParts")
def Part_ACUnit():
    m = Mesh(jit=0.02)
    ac_unit(m, WALL, 0, 3.0)
    return m


@asset("BuildingParts")
def Part_Chimney():
    m = Mesh(jit=0.03)
    chimney(m, 0, 0, 0, 5, pots=3)
    return m


@asset("BuildingParts")
def Part_Window():
    m = Mesh(jit=0.03)
    window(m, rng_for("Part_Window"), WALL, 0, 1.5, 3.2, 5.2, WinStyle("trim_white", "trim_white", "trim_white", "door_green", "cross", 1.0, 1.0))
    return m


@asset("BuildingParts")
def Part_WindowArched():
    m = Mesh(jit=0.03)
    window(m, rng_for("Part_WindowArched"), WALL, 0, 1.5, 3.0, 5.4, WinStyle("trim_cream", "trim_cream", "trim_cream", None, "cross", 0.0, 0.0, pediment=True))
    return m


@asset("BuildingParts")
def Part_FrontDoor():
    m = Mesh(jit=0.03)
    door(m, rng_for("Part_FrontDoor"), WALL, 0, 3.6, 7.0, "door_red", "trim_white", z0=1.0, canopy="trim_white")
    return m


@asset("BuildingParts")
def Part_Balcony():
    m = Mesh(jit=0.03)
    balcony(m, WALL, 0, 0.5, 5.0)
    return m


@asset("BuildingParts")
def Part_Awning():
    m = Mesh(jit=0.03)
    awning(m, WALL, -5, 5, 8.0, keys=("awning_red", "trim_white"))
    return m


@asset("BuildingParts")
def Part_Shopfront():
    m = Mesh(jit=0.03)
    shopfront(m, rng_for("Part_Shopfront"), WALL, -8, 8, 1.0, 8.5, ("awning_blue", "trim_white"), "awning_blue")
    return m


@asset("BuildingParts")
def Part_Drainpipe():
    m = Mesh(jit=0.02)
    drainpipe(m, WALL, 0, 20)
    return m


# --- road kit --------------------------------------------------------------------------------------
ROAD_T = 0.3      # road surface height (sits on the ground)
KERB_T = 0.9      # pavement height
TILE = 32.0


def road_base(m, rng, size=TILE, patches=3):
    """Asphalt slab with subtle mottling, repair patches and cracks."""
    n = 8
    s = size / n
    for i in range(n):
        for j in range(n):
            x0, y0 = -size / 2 + i * s, -size / 2 + j * s
            m.poly(((x0, y0, ROAD_T), (x0 + s, y0, ROAD_T), (x0 + s, y0 + s, ROAD_T), (x0, y0 + s, ROAD_T)), "asphalt", rng.uniform(-0.025, 0.025), jit=0.0)
    h = size / 2
    for (a, b) in (((-h, -h), (h, -h)), ((h, -h), (h, h)), ((h, h), (-h, h)), ((-h, h), (-h, -h))):
        m.poly(((a[0], a[1], 0), (b[0], b[1], 0), (b[0], b[1], ROAD_T), (a[0], a[1], ROAD_T)), "asphalt_dark")
    for k in range(patches):
        cx, cy = rng.uniform(-h + 4, h - 4), rng.uniform(-h + 4, h - 4)
        w, d = rng.uniform(2, 5), rng.uniform(1.5, 4)
        m.poly(((cx - w, cy - d, ROAD_T + 0.01), (cx + w, cy - d, ROAD_T + 0.01), (cx + w, cy + d, ROAD_T + 0.01), (cx - w, cy + d, ROAD_T + 0.01)), "asphalt", rng.uniform(-0.1, -0.06))
    for k in range(4):  # cracks: thin zigzags
        p = Vector((rng.uniform(-h + 3, h - 3), rng.uniform(-h + 3, h - 3), ROAD_T + 0.015))
        for s_ in range(4):
            q = p + Vector((rng.uniform(-1.6, 1.6), rng.uniform(-1.6, 1.6), 0))
            d = (q - p).normalized().cross(Vector((0, 0, 1))) * 0.07
            m.poly((p - d, q - d, q + d, p + d), "asphalt_dark", -0.15)
            p = q


def strip(m, p, q, half, key="road_white"):
    """Flat painted line from p to q (facing up)."""
    n = (q - p).normalized().cross(Vector((0, 0, 1))) * half
    pts = [p + n, q + n, q - n, p - n]
    if (pts[1] - pts[0]).cross(pts[2] - pts[1]).z < 0:
        pts.reverse()
    m.poly(pts, key, 0.02, jit=0.02)


def mark(m, x0, x1, y0, y1, key="road_white", z=ROAD_T + 0.02):
    m.poly(((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)), key, 0.02, jit=0.02)


def centre_dashes(m, axis="y", length=TILE, dash=4.0, gap=4.0, offset=0.0):
    n = int(length / (dash + gap))
    for k in range(n):
        a = -length / 2 + gap / 2 + k * (dash + gap) + offset
        if axis == "y":
            mark(m, -0.2, 0.2, a, a + dash)
        else:
            mark(m, a, a + dash, -0.2, 0.2)


@asset("Roads")
def Road_Straight():
    rng = rng_for("Road_Straight")
    m = Mesh(jit=0.0)
    road_base(m, rng)
    centre_dashes(m)
    return m


@asset("Roads")
def Road_Crossing():
    """Zebra crossing with the zigzag lines either side (pair it with the Belisha beacons)."""
    rng = rng_for("Road_Crossing")
    m = Mesh(jit=0.0)
    road_base(m, rng, patches=1)
    for k in range(8):
        x0 = -15 + k * 3.9
        mark(m, x0, x0 + 2.2, -3.5, 3.5)
    for sy in (-1, 1):
        mark(m, -15.5, 15.5, sy * 4.6 - 0.2, sy * 4.6 + 0.2)
        for side in (-1, 1):  # zigzags along the kerbs
            x = side * 14.6
            y = sy * 5.5
            for k in range(6):
                y1 = y + sy * 1.7
                xa, xb = x + (0.5 if k % 2 else -0.5), x + (-0.5 if k % 2 else 0.5)
                strip(m, Vector((xa, y, ROAD_T + 0.02)), Vector((xb, y1, ROAD_T + 0.02)), 0.18)
                y = y1
    return m


@asset("Roads")
def Road_Junction():
    """Crossroads: give-way lines at all four entries."""
    rng = rng_for("Road_Junction")
    m = Mesh(jit=0.0)
    road_base(m, rng, patches=2)
    for rot in range(4):
        R = Matrix.Rotation(rot * math.pi / 2, 4, "Z")
        for k in range(7):  # give way: double dashed line across the incoming lane
            x0 = -15.2 + k * 2.2
            for dy in (0.0, 0.8):
                pts = [R @ Vector(p) for p in ((x0, -15 + dy, 0), (x0 + 1.3, -15 + dy, 0), (x0 + 1.3, -14.6 + dy, 0), (x0, -14.6 + dy, 0))]
                m.poly([Vector((p.x, p.y, ROAD_T + 0.02)) for p in pts], "road_white", 0.02)
    return m


@asset("Roads")
def Road_TJunction():
    rng = rng_for("Road_TJunction")
    m = Mesh(jit=0.0)
    road_base(m, rng, patches=2)
    centre_dashes(m)
    for k in range(7):  # give way where the side road (+X) joins
        y0 = -15 + k * 2.2
        for dx in (0.0, 0.8):
            mark(m, 14.2 + dx, 14.6 + dx, y0, y0 + 1.3)
    for k in range(2):
        mark(m, 4 + k * 5, 7 + k * 5, -0.2, 0.2)
    return m


@asset("Roads")
def Road_Corner():
    """90 degree bend: the road comes in at -Y and leaves at +X."""
    rng = rng_for("Road_Corner")
    m = Mesh(jit=0.0)
    road_base(m, rng, patches=1)
    R = 16.0
    c = Vector((16, -16, 0))
    for k in range(5):  # dashed centre arc
        a0 = math.pi / 2 + (k + 0.25) / 5 * (math.pi / 2)
        a1 = a0 + 0.5 / 5 * (math.pi / 2)
        for s_ in range(3):
            b0 = a0 + (a1 - a0) * s_ / 3
            b1 = a0 + (a1 - a0) * (s_ + 1) / 3
            p0, p1 = c + polar(R - 0.2, b0, ROAD_T + 0.02), c + polar(R - 0.2, b1, ROAD_T + 0.02)
            strip(m, p0, p1, 0.2)
    return m


def kerb(m, rng, x0, x1, y0, y1, axis, key="curb"):
    """Granite kerb stones along an edge (axis = 'x' or 'y'), from road level to just above the paving."""
    L = (x1 - x0) if axis == "x" else (y1 - y0)
    n = max(1, int(round(L / 4.0)))
    for k in range(n):
        if axis == "x":
            a, b = x0 + L * k / n + 0.03, x0 + L * (k + 1) / n - 0.03
            box = (a, b, y0, y1)
        else:
            a, b = y0 + L * k / n + 0.03, y0 + L * (k + 1) / n - 0.03
            box = (x0, x1, a, b)
        h = KERB_T + 0.05 + rng.uniform(-0.02, 0.02)
        m.box(box[0], box[1], box[2], box[3], 0, h, key, rng.uniform(-0.06, 0.06), skip=("-z",), shades={"+z": 0.06})


def paving(m, rng, x0, x1, y0, y1, slab=(3.0, 4.0), key="paving"):
    m.box(x0, x1, y0, y1, 0, KERB_T - 0.08, "paving_dark", skip=("-z",))
    nx, ny = max(1, int(round((x1 - x0) / slab[0]))), max(1, int(round((y1 - y0) / slab[1])))
    sx, sy = (x1 - x0) / nx, (y1 - y0) / ny
    g = 0.06
    for i in range(nx):
        for j in range(ny):
            a, b = x0 + i * sx + g, x0 + (i + 1) * sx - g
            c, d = y0 + j * sy + g, y0 + (j + 1) * sy - g
            top = KERB_T + rng.uniform(-0.03, 0.02)
            ch = 0.1
            sh = rng.uniform(-0.07, 0.07)
            T = [Vector((a + ch, c + ch, top)), Vector((b - ch, c + ch, top)), Vector((b - ch, d - ch, top)), Vector((a + ch, d - ch, top))]
            B = [Vector((a, c, KERB_T - 0.1)), Vector((b, c, KERB_T - 0.1)), Vector((b, d, KERB_T - 0.1)), Vector((a, d, KERB_T - 0.1))]
            k = key if rng.random() > 0.08 else "paving_dark"
            m.poly(T, k, sh)
            for q in range(4):
                r = (q + 1) % 4
                m.poly((B[q], B[r], T[r], T[q]), k, sh - 0.08)


@asset("Roads")
def Pavement_Straight():
    """12 x 32 pavement with kerb on the road side (-X), sits next to a Road tile."""
    rng = rng_for("Pavement_Straight")
    m = Mesh(jit=0.0)
    kerb(m, rng, -6, -5.2, -16, 16, "y")
    paving(m, rng, -5.2, 6, -16, 16)
    return m


@asset("Roads")
def Pavement_Corner():
    """12 x 12 outside corner: kerbs on the -X and -Y sides."""
    rng = rng_for("Pavement_Corner")
    m = Mesh(jit=0.0)
    kerb(m, rng, -6, -5.2, -5.2, 6, "y")
    kerb(m, rng, -6, 6, -6, -5.2, "x")
    paving(m, rng, -5.2, 6, -5.2, 6)
    return m


@asset("Roads")
def Paving_Plaza():
    """16 x 16 square of paving slabs (no kerb) for squares and forecourts."""
    rng = rng_for("Paving_Plaza")
    m = Mesh(jit=0.0)
    paving(m, rng, -8, 8, -8, 8, slab=(4.0, 4.0))
    return m


@asset("Roads")
def Kerb_Straight():
    rng = rng_for("Kerb_Straight")
    m = Mesh(jit=0.0)
    kerb(m, rng, -0.4, 0.4, -16, 16, "y")
    return m


@asset("Roads")
def StormDrain():
    """Road gully grate with a kerb inlet; put it against a kerb (kerb face on +X)."""
    m = Mesh(jit=0.02)
    z = ROAD_T
    m.box(-1.0, 1.0, -1.6, 1.6, z, z + 0.08, "metal_dark", skip=("-z",))
    m.poly(((-0.8, -1.4, z + 0.081), (0.8, -1.4, z + 0.081), (0.8, 1.4, z + 0.081), (-0.8, 1.4, z + 0.081)), "black")
    for k in range(7):
        y = -1.3 + k * 0.43
        m.box(-0.8, 0.8, y, y + 0.18, z + 0.08, z + 0.14, "metal_dark", 0.05, skip=("-z",))
    m.box(-0.1, 0.1, -1.4, 1.4, z + 0.08, z + 0.15, "metal_dark", 0.05, skip=("-z",))
    m.box(1.0, 1.4, -1.8, 1.8, 0, KERB_T + 0.05, "curb", skip=("-z",))
    m.poly(((0.99, -1.3, z + 0.45), (0.99, 1.3, z + 0.45), (0.99, 1.3, z + 0.12), (0.99, -1.3, z + 0.12)), "black")
    return m


@asset("Roads")
def ManholeCover():
    m = Mesh(jit=0.02)
    z = ROAD_T
    m.cyl(1.5, 1.45, 0.06, 16, "metal_dark", T=TRS((0, 0, z)))
    for k in range(-2, 3):  # raised grid pattern
        m.box(k * 0.5 - 0.08, k * 0.5 + 0.08, -1.1 + abs(k) * 0.15, 1.1 - abs(k) * 0.15, z + 0.06, z + 0.11, "metal", -0.1, skip=("-z",))
        m.box(-1.1 + abs(k) * 0.15, 1.1 - abs(k) * 0.15, k * 0.5 - 0.08, k * 0.5 + 0.08, z + 0.06, z + 0.11, "metal", -0.1, skip=("-z",))
    return m
