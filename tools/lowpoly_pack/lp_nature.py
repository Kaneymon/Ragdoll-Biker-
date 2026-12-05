"""LowPoly asset pack: nature set (pines, round trees, bushes, grass, flowers, stumps, logs)."""


# --- trees -----------------------------------------------------------------------------------------
def pine_tier(m, rng, z0, R, H, tips, rot, greens, snow=False):
    """One layer of branches: a star of drooping tips round a peak (closed, faceted)."""
    top = Vector((0, 0, z0 + H))
    under = Vector((0, 0, z0 + H * 0.12))
    tip, ridge, notch = [], [], []
    for i in range(tips):
        a = rot + 2 * math.pi * i / tips + rng.uniform(-0.14, 0.14)
        r = R * rng.uniform(0.88, 1.08)
        droop = R * rng.uniform(0.14, 0.24)
        tip.append(polar(r, a, z0 - droop))
        ridge.append(polar(r * 0.58, a + rng.uniform(-0.06, 0.06), z0 + H * rng.uniform(0.34, 0.42)))
        notch.append(polar(R * rng.uniform(0.68, 0.78), a + math.pi / tips, z0 + H * rng.uniform(0.04, 0.12)))
    light, mid, dark = greens
    for i in range(tips):
        p = notch[i - 1]
        g_top = lambda co: 0.06 if co.z > z0 + H * 0.9 else 0.0
        m.poly((top, p, ridge[i]), "snow" if snow else light, 0.02, gradfn=g_top)
        m.poly((top, ridge[i], notch[i]), "snow" if snow else light, -0.03, gradfn=g_top)
        m.poly((ridge[i], p, tip[i]), mid, 0.04, gradfn=lambda co: 0.1 if co.z < z0 else -0.04)
        m.poly((ridge[i], tip[i], notch[i]), mid, -0.04, gradfn=lambda co: 0.1 if co.z < z0 else -0.04)
        m.poly((under, tip[i], p), dark, -0.12)
        m.poly((under, notch[i], tip[i]), dark, -0.18)


def pine(name, H, R, tiers, greens=("pine_light", "pine", "pine_dark"), snow=False, trunk_r=None):
    rng = rng_for(name)
    m = Mesh(jit=0.05, ao=(3.0, 0.25))
    tr = trunk_r or max(0.6, R * 0.1)
    m.tube((0, 0, -0.6), (0, 0, H * 0.7), tr, 7, "bark", r2=tr * 0.35, shadefn=lambda f: -0.05 if f.normal.x < 0 else 0.04)
    for k in range(5):  # root flare
        a = k * 2 * math.pi / 5 + rng.uniform(-0.3, 0.3)
        m.tube((0, 0, H * 0.035), polar(tr * 2.4, a, -0.3), tr * 0.45, 4, "bark_dark", r2=tr * 0.12)
    z_low = H * 0.17
    for i in range(tiers):
        t = i / (tiers - 1)
        Ri = R * (1 - t * 0.8) * rng.uniform(0.95, 1.05)
        z0 = lerp(z_low, H * 0.85, t ** 0.9)
        Hi = Ri * 0.8 + H * 0.05
        if i == tiers - 1:
            Hi = H - z0
        tips = max(7, int(round(6 + Ri * 0.85)))
        rot = rng.uniform(0, 2 * math.pi)
        pine_tier(m, rng, z0, Ri, Hi, tips, rot, greens, snow and i > 0)
        if i < tiers - 1:  # inner skirt: shorter tips between the main ones, for a fuller look
            pine_tier(m, rng, z0 + Hi * 0.22, Ri * 0.8, Hi * 0.72, tips, rot + math.pi / tips, greens, snow)
    return m


@asset("Nature")
def PineTree_Tall():
    return pine("PineTree_Tall", 50, 11, 11)


@asset("Nature")
def PineTree_Medium():
    return pine("PineTree_Medium", 34, 8.5, 9, greens=("pine_light", "pine", "pine_dark"))


@asset("Nature")
def PineTree_Small():
    return pine("PineTree_Small", 18, 5.5, 6, greens=("leaf_light", "pine_light", "pine"))


@asset("Nature")
def PineTree_Young():
    return pine("PineTree_Young", 10, 3.8, 4, greens=("leaf_light", "pine_light", "pine"), trunk_r=0.45)


@asset("Nature")
def PineTree_Snowy():
    return pine("PineTree_Snowy", 44, 10.5, 10, snow=True)


@asset("Nature")
def PineTree_SnowySmall():
    return pine("PineTree_SnowySmall", 22, 6.5, 6, snow=True)


def canopy(m, rng, centre, R, lumps, keys=("leaf", "leaf_light", "leaf_dark"), squash=0.85):
    c = Vector(centre)
    light, mid, dark = keys[1], keys[0], keys[2]

    def key(f):
        if f.normal.z < -0.35:
            return dark
        return light if f.normal.z > 0.55 and rng.random() < 0.55 else mid

    def shade(f):
        return -0.12 if f.normal.z < -0.35 else (0.05 if f.normal.z > 0.5 else 0.0)

    m.ico(R, mid, T=TRS(c), sub=2, rng=rng, jit_amt=0.14, squash=squash, keyfn=key, shadefn=shade, jit=0.08)
    for k in range(lumps):
        a = k * 2 * math.pi / lumps + rng.uniform(-0.4, 0.4)
        r = R * rng.uniform(0.5, 0.72)
        off = polar(R * rng.uniform(0.55, 0.8), a, rng.uniform(-0.45, 0.35) * R)
        m.ico(r, mid, T=TRS(c + off), sub=2, rng=rng, jit_amt=0.15, squash=squash, keyfn=key, shadefn=shade, jit=0.08)
    top = c + Vector((rng.uniform(-0.2, 0.2) * R, rng.uniform(-0.2, 0.2) * R, R * 0.55))
    m.ico(R * 0.6, mid, T=TRS(top), sub=2, rng=rng, jit_amt=0.15, squash=squash, keyfn=key, shadefn=shade, jit=0.08)


def round_tree(name, H, R, lumps, keys=("leaf", "leaf_light", "leaf_dark"), bark="bark"):
    rng = rng_for(name)
    m = Mesh(ao=(3.0, 0.25))
    c = Vector((0, 0, H - R * 1.05))
    m.tube((0, 0, -0.5), (0, 0, c.z), 1.15, 7, bark, r2=0.7)
    for k in range(3):
        a = k * 2.1 + rng.uniform(-0.3, 0.3)
        m.tube((0, 0, c.z - R * 0.45), c + polar(R * 0.6, a, R * 0.1), 0.5, 5, bark, r2=0.2)
    for k in range(4):
        a = k * math.pi / 2 + rng.uniform(-0.3, 0.3)
        m.tube((0, 0, 1.2), polar(2.2, a, -0.3), 0.5, 4, "bark_dark", r2=0.12)
    canopy(m, rng, c, R, lumps, keys)
    return m


@asset("Nature")
def RoundTree_Large():
    return round_tree("RoundTree_Large", 30, 9, 6)


@asset("Nature")
def RoundTree_Small():
    return round_tree("RoundTree_Small", 18, 5.5, 5)


@asset("Nature")
def RoundTree_Autumn():
    return round_tree("RoundTree_Autumn", 26, 8, 6, keys=("leaf_autumn", "leaf_yellow", "wall_terracotta"))


@asset("Nature")
def BirchTree():
    rng = rng_for("BirchTree")
    m = Mesh(ao=(3.0, 0.2))
    pts = [Vector((0, 0, -0.5)), Vector((0.4, 0.2, 9)), Vector((-0.3, 0.3, 18)), Vector((0.2, -0.2, 27))]
    for i in range(3):
        a, b = pts[i], pts[i + 1]
        m.tube(a, b, 0.75 - i * 0.18, 6, "trim_white", r2=0.6 - i * 0.18)
        for k in range(3):  # black birch marks
            t = rng.uniform(0.15, 0.85)
            p = a.lerp(b, t)
            r = 0.78 - i * 0.18
            m.tube(p - Vector((0, 0, 0.2)), p + Vector((0, 0, 0.2)), r, 6, "black", r2=r, jit=0.02)
    for k, z in enumerate((12, 16, 20, 23)):
        a = k * 2.4
        m.tube((0, 0, z), polar(4.5, a, z + 4), 0.3, 4, "trim_white", r2=0.12)
    for (x, y, z, r) in ((0, 0, 23, 5.0), (3.2, 1.0, 19.5, 3.6), (-3.0, -1.4, 18.5, 3.4), (0.8, -2.8, 21, 3.2), (-1.5, 2.6, 25, 3.0)):
        m.ico(r, "leaf_light", T=TRS((x, y, z)), sub=2, rng=rng, jit_amt=0.14, squash=1.15,
              keyfn=lambda f: "leaf" if f.normal.z < 0.1 else ("leaf_yellow" if rng.random() < 0.15 else None),
              shadefn=lambda f: -0.12 if f.normal.z < -0.35 else 0, jit=0.09)
    return m


def branchy(m, rng, a, b, r, depth, key, spread=0.7):
    m.tube(a, b, r, 5 if r > 0.25 else 4, key, r2=r * 0.6)
    if depth == 0:
        return
    d = (b - a)
    for k in range(rng.choice((2, 2, 3))):
        dirn = (d.normalized() + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.2, 0.6))) * spread).normalized()
        nb = b + dirn * d.length * rng.uniform(0.55, 0.8)
        branchy(m, rng, b, nb, r * 0.6, depth - 1, key, spread)


@asset("Nature")
def DeadTree():
    rng = rng_for("DeadTree")
    m = Mesh(ao=(2.0, 0.15))
    top = Vector((0.4, 0.2, 5.5))
    m.tube((0, 0, -0.4), top, 0.8, 6, "bark_dark", r2=0.5)
    for k in range(4):
        m.tube((0, 0, 0.6), polar(1.6, k * 1.57 + 0.4, -0.3), 0.35, 4, "bark_dark", r2=0.08)
    for k in range(3):
        a = k * 2.1 + rng.uniform(-0.3, 0.3)
        b = top + polar(rng.uniform(1.8, 2.6), a, rng.uniform(2.5, 4.0))
        branchy(m, rng, top, b, 0.42, 2, "bark_dark", 0.6)
    m.tube(top, top + Vector((-0.3, 0.1, 3.5)), 0.4, 5, "bark_dark", r2=0.1)
    return m


@asset("Nature")
def DeadShrub():
    rng = rng_for("DeadShrub")
    m = Mesh()
    for k in range(4):
        a = k * 1.6
        branchy(m, rng, Vector((0, 0, -0.2)), polar(0.8, a, 2.2), 0.22, 2, "bark_dark", 0.9)
    return m


# --- bushes / hedges -------------------------------------------------------------------------------
def bush(name, R, lumps, keys=("leaf", "leaf_light", "leaf_dark"), flowers=None):
    rng = rng_for(name)
    m = Mesh(ao=(R * 0.6, 0.3))
    surface = []
    for k in range(lumps):
        a = k * 2 * math.pi / lumps + rng.uniform(-0.4, 0.4)
        r = R * rng.uniform(0.55, 0.8) if k else R
        c = polar(0 if k == 0 else R * rng.uniform(0.5, 0.8), a, r * 0.55)
        m.ico(r, keys[0], T=TRS(c), sub=2, rng=rng, jit_amt=0.12, squash=0.8, floor=-r * 0.5,
              keyfn=lambda f: keys[2] if f.normal.z < -0.3 else (keys[1] if f.normal.z > 0.6 and rng.random() < 0.5 else None),
              shadefn=lambda f: -0.1 if f.normal.z < -0.3 else 0, jit=0.09)
        surface.append((c, r))
    if flowers:
        for _ in range(int(R * 9)):
            c, r = rng.choice(surface)
            d = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(0.0, 1))).normalized()
            p = c + Vector((d.x, d.y, d.z * 0.8)) * r * 0.95
            if p.z < 0.5:
                continue
            T, _ = aim(p - d * 0.1, p + d)
            m.add_bm(bm_cyl(0.32, 0.0, 0.35, 5), rng.choice(flowers), T=T, shade=0.05)
    return m


@asset("Nature")
def Bush_Large():
    return bush("Bush_Large", 3.6, 5)


@asset("Nature")
def Bush_Small():
    return bush("Bush_Small", 2.2, 3)


@asset("Nature")
def Bush_Flowering():
    return bush("Bush_Flowering", 3.0, 4, flowers=("flower_pink", "flower_white", "flower_pink"))


@asset("Nature")
def Bush_Berry():
    return bush("Bush_Berry", 2.6, 4, keys=("leaf_dark", "leaf", "pine_dark"), flowers=("flower_red", "mushroom_red"))


@asset("Nature")
def Hedge_Straight():
    """16-stud hedge section: lumpy boxy foliage on a flat base (ends match so they tile)."""
    rng = rng_for("Hedge_Straight")
    m = Mesh(ao=(1.5, 0.3))
    for k in range(5):
        x = -6.4 + k * 3.2
        bm = bm_ico(1.0, 2)
        jitter(bm, rng, 0.1)
        for v in bm.verts:
            v.co.x = max(-1.0, min(1.0, v.co.x * 1.45))
            v.co.y = max(-1.0, min(1.0, v.co.y * 1.3))
            v.co.z = max(-1.0, min(1.0, v.co.z * 1.35))
        T = TRS((x, 0, 2.3 + rng.uniform(-0.15, 0.15)), (0, 0, rng.uniform(-0.1, 0.1)), (2.5, 1.8, 2.3))
        m.add_bm(bm, "leaf", T=T, jit=0.09,
                 keyfn=lambda f: "leaf_light" if f.normal.z > 0.7 and rng.random() < 0.6 else ("leaf_dark" if f.normal.z < -0.2 or rng.random() < 0.2 else None),
                 shadefn=lambda f: -0.08 if f.normal.z < -0.2 else 0)
    return m


# --- grass / flowers -------------------------------------------------------------------------------
def blade(m, rng, base, h, lean_dir, lean, w, key):
    side = Vector((-lean_dir.y, lean_dir.x, 0))
    b = [base + side * w, base - side * w, base + lean_dir * w * 0.9]
    for p in b:
        p.z = -0.08
    mid_c = base + lean_dir * lean * 0.35 + Vector((0, 0, h * 0.55))
    mid = [mid_c + (p - base) * 0.55 for p in b]
    for p in mid:
        p.z = mid_c.z
    tip = base + lean_dir * lean + Vector((0, 0, h))
    grad = lambda co: -0.42 + 0.62 * max(0.0, co.z) / h
    for i in range(3):
        j = (i + 1) % 3
        m.poly((b[i], b[j], mid[j], mid[i]), key, gradfn=grad, jit=0.03)
        m.poly((mid[i], mid[j], tip), key, gradfn=grad, jit=0.03)


def tuft(m, rng, centre, n, radius, hmin, hmax, keys=("grass", "grass_light", "grass"), w=0.16):
    c = Vector(centre)
    for _ in range(n):
        a = rng.uniform(0, 2 * math.pi)
        r = radius * math.sqrt(rng.random())
        base = c + polar(r, a)
        out = polar(1, a + rng.uniform(-0.8, 0.8)) if r > 0.05 else polar(1, rng.uniform(0, 6.3))
        h = rng.uniform(hmin, hmax)
        blade(m, rng, base, h, out, h * rng.uniform(0.12, 0.5) * (0.4 + r / max(radius, 0.01)), w * rng.uniform(0.8, 1.25), rng.choice(keys))


@asset("Nature")
def Grass_Tuft():
    rng = rng_for("Grass_Tuft")
    m = Mesh()
    tuft(m, rng, (0, 0, 0), 16, 0.9, 1.0, 2.0)
    return m


@asset("Nature")
def Grass_TuftTall():
    rng = rng_for("Grass_TuftTall")
    m = Mesh()
    tuft(m, rng, (0, 0, 0), 26, 1.3, 2.0, 3.6, keys=("grass", "grass_light", "grass_dark"), w=0.17)
    return m


@asset("Nature")
def Grass_Patch():
    rng = rng_for("Grass_Patch")
    m = Mesh()
    for k in range(7):
        tuft(m, rng, polar(rng.uniform(0, 3.2), rng.uniform(0, 6.3)), 12, 1.0, 0.9, 2.2)
    return m


@asset("Nature")
def Grass_Dry():
    rng = rng_for("Grass_Dry")
    m = Mesh()
    tuft(m, rng, (0, 0, 0), 22, 1.2, 1.4, 3.0, keys=("leaf_yellow", "wood_cut", "dirt"), w=0.13)
    return m


@asset("Nature")
def Reeds():
    rng = rng_for("Reeds")
    m = Mesh()
    tuft(m, rng, (0, 0, 0), 14, 1.0, 3.5, 6.0, keys=("grass_dark", "grass"), w=0.14)
    for k in range(5):  # bulrush heads
        p = polar(rng.uniform(0, 0.8), rng.uniform(0, 6.3))
        h = rng.uniform(4.5, 6.5)
        m.tube(p, p + Vector((0, 0, h)), 0.06, 4, "grass_dark")
        m.tube(p + Vector((0, 0, h - 1.4)), p + Vector((0, 0, h - 0.2)), 0.22, 6, "bark")
    return m


def stem(m, rng, base, h, bend):
    mid = base + Vector((bend.x * 0.4, bend.y * 0.4, h * 0.5))
    top = base + Vector((bend.x, bend.y, h))
    m.tube(base - Vector((0, 0, 0.1)), mid, 0.07, 4, "grass_dark", r2=0.06, caps=False)
    m.tube(mid, top, 0.06, 4, "grass", r2=0.05)
    for k in range(2):  # leaves
        a = rng.uniform(0, 6.3)
        p = base + (mid - base) * rng.uniform(0.2, 0.7)
        d = polar(1, a)
        tip = p + d * 0.75 + Vector((0, 0, 0.35))
        sd = Vector((-d.y, d.x, 0)) * 0.13
        m.card((p, p + d * 0.35 + sd + Vector((0, 0, 0.12)), tip, p + d * 0.35 - sd + Vector((0, 0, 0.12))), "grass")
    return top


def petals(m, rng, centre, n, length, width, key, tilt=0.25, centre_key="flower_yellow", centre_r=0.22):
    c = Vector(centre)
    rot = rng.uniform(0, 6.3)
    for i in range(n):
        a = rot + 2 * math.pi * i / n
        d = polar(1, a)
        sd = Vector((-d.y, d.x, 0))
        up = Vector((0, 0, tilt))
        p0 = c + d * centre_r * 0.6
        p1 = c + (d * 0.5 + up * 0.4) * length + sd * width
        p2 = c + (d + up) * length
        p3 = c + (d * 0.5 + up * 0.4) * length - sd * width
        m.card((p0, p1, p2, p3), key, gradfn=lambda co, c=c: 0.12 * min(1.0, (co - c).length / length) - 0.05)
    m.cyl(centre_r, centre_r * 0.7, 0.16, 6, centre_key, T=TRS(c - Vector((0, 0, 0.05))), shade=0.05)


def cup(m, rng, centre, r, h, key, n=6):
    """Tulip-like cup: pointed petals round an open bowl, double-sided."""
    c = Vector(centre)
    rot = rng.uniform(0, 6.3)
    base = [c + polar(r * 0.35, rot + 2 * math.pi * i / n) for i in range(n)]
    rim = [c + polar(r, rot + 2 * math.pi * (i + 0.5) / n, h * 0.55) for i in range(n)]
    tips = [c + polar(r * 0.85, rot + 2 * math.pi * i / n, h) for i in range(n)]
    bottom = c - Vector((0, 0, h * 0.15))
    for i in range(n):
        j = (i + 1) % n
        m.poly((bottom, base[j], base[i]), key, -0.15)
        m.card((base[i], base[j], rim[i]), key, 0.0, back_shade=-0.2)
        m.card((rim[i - 1], base[i], rim[i], tips[i]), key, 0.06, back_shade=-0.25)


def flower(m, rng, base, kind, colour):
    h = rng.uniform(1.4, 2.3)
    top = stem(m, rng, Vector(base), h, Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0)))
    if kind == "daisy":
        petals(m, rng, top, 9, 0.62, 0.15, colour, 0.15)
    elif kind == "buttercup":
        petals(m, rng, top, 5, 0.45, 0.24, colour, 0.5, centre_key="flower_orange", centre_r=0.14)
    elif kind == "tulip":
        cup(m, rng, top, 0.42, 0.85, colour)
    elif kind == "bell":
        for k in range(5):
            p = top - Vector((0, 0, 0.3 * k)) + polar(0.12, k * 2.4)
            m.add_bm(bm_cyl(0.2 - k * 0.01, 0.06, 0.32, 5), colour, T=TRS(p - Vector((0, 0, 0.1))), shade=0.04 * (2 - k))
        m.tube(top, top + Vector((0, 0, 0.3)), 0.12, 5, colour, r2=0.0)


FLOWER_KINDS = {
    "Flower_Daisy": ("daisy", ("flower_white",)),
    "Flower_Buttercup": ("buttercup", ("flower_yellow",)),
    "Flower_Tulip": ("tulip", ("flower_red", "flower_pink", "flower_orange")),
    "Flower_Bluebell": ("bell", ("flower_purple", "flower_blue")),
}


def flower_clump(name, count, kinds, spread=1.2, grass=8):
    rng = rng_for(name)
    m = Mesh()
    for i in range(count):
        kind, cols = kinds[i % len(kinds)]
        flower(m, rng, polar(spread * math.sqrt(rng.random()), rng.uniform(0, 6.3)), kind, rng.choice(cols))
    if grass:
        tuft(m, rng, (0, 0, 0), grass, spread, 0.8, 1.6)
    return m


@asset("Nature")
def Flower_Daisy():
    return flower_clump("Flower_Daisy", 4, [FLOWER_KINDS["Flower_Daisy"]])


@asset("Nature")
def Flower_Buttercup():
    return flower_clump("Flower_Buttercup", 5, [FLOWER_KINDS["Flower_Buttercup"]])


@asset("Nature")
def Flower_Tulip():
    return flower_clump("Flower_Tulip", 4, [FLOWER_KINDS["Flower_Tulip"]], spread=1.0)


@asset("Nature")
def Flower_Bluebell():
    return flower_clump("Flower_Bluebell", 5, [FLOWER_KINDS["Flower_Bluebell"]], spread=1.0)


@asset("Nature")
def FlowerPatch_Mixed():
    return flower_clump("FlowerPatch_Mixed", 14, list(FLOWER_KINDS.values()), spread=3.0, grass=30)


@asset("Nature")
def Mushrooms():
    rng = rng_for("Mushrooms")
    m = Mesh()
    for k, (x, y, h, r) in enumerate(((0, 0, 1.2, 0.8), (0.9, 0.5, 0.8, 0.55), (-0.7, 0.6, 0.6, 0.42), (0.3, -0.8, 0.5, 0.35))):
        p = Vector((x, y, 0))
        m.cyl(r * 0.32, r * 0.26, h, 6, "trim_cream", T=TRS(p - Vector((0, 0, 0.1))))
        m.cyl(r, r * 0.3, r * 0.45, 8, "mushroom_red", T=TRS(p + Vector((0, 0, h - 0.1))), shadefn=lambda f: -0.25 if f.normal.z < -0.5 else 0)
        m.cyl(r * 0.3, 0.0, r * 0.25, 8, "mushroom_red", T=TRS(p + Vector((0, 0, h + r * 0.35))), shade=0.05)
        for s in range(5):  # white spots
            a = s * 1.3 + k
            q = p + polar(r * 0.62, a, h + r * 0.2)
            m.cyl(r * 0.12, r * 0.1, 0.12, 5, "flower_white", T=TRS(q))
    return m


@asset("Nature")
def Fern():
    rng = rng_for("Fern")
    m = Mesh(jit=0.06)
    count = 9
    for k in range(count):
        a = k * 2 * math.pi / count + rng.uniform(-0.2, 0.2)
        d = polar(1, a)
        sd = Vector((-d.y, d.x, 0))
        L = rng.uniform(2.8, 3.8)
        rise = rng.uniform(2.0, 2.8)
        spine = [d * L * (s / 7) + Vector((0, 0, rise * math.sin(s / 7 * 2.4) * (1 - s / 14))) for s in range(8)]
        m.tube(spine[0] - Vector((0, 0, 0.2)), spine[2], 0.07, 3, "grass_dark", r2=0.05)
        for s in range(1, 7):  # pairs of leaflets along the frond, shrinking to the tip
            p, q = spine[s], spine[s + 1]
            fw = (q - p).normalized()
            w = 1.0 * (1 - s / 8) + 0.2
            for side in (-1, 1):
                tip = p + sd * side * w + fw * 0.35 + Vector((0, 0, -0.12))
                m.card((p, p + fw * 0.45, tip), "leaf" if (s + k) % 2 else "grass", gradfn=lambda co: -0.25 + 0.12 * co.z)
        m.card((spine[6], spine[7] + sd * 0.12, spine[7] + d * 0.4, spine[7] - sd * 0.12), "grass_light")
    return m


# --- stumps / logs ---------------------------------------------------------------------------------
def rings_disc(m, rng, rim, normal):
    """Cut end of a log/stump on the rim points: bark edge, pale wood with growth rings."""
    rim = [Vector(p) for p in rim]
    nrm = Vector(normal).normalized()
    c = sum(rim, Vector()) / len(rim)
    newell = Vector()
    for i in range(len(rim)):
        a, b = rim[i], rim[(i + 1) % len(rim)]
        newell += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
    if newell.dot(nrm) < 0:
        rim.reverse()
    radii = [(0.86, "bark"), (0.62, "wood_cut"), (0.55, "wood_ring"), (0.3, "wood_cut"), (0.24, "wood_ring")]
    rings = [rim]
    for rf, _ in radii:
        lift = nrm * (0.06 + rng.uniform(-0.03, 0.03))
        rings.append([c + (p - c) * rf + lift for p in rim])
    n = len(rim)
    for k, (_, key) in enumerate(radii):
        for i in range(n):
            j = (i + 1) % n
            m.poly((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]), key, 0.05 if k else -0.05)
    centre = c + nrm * 0.1
    for i in range(n):
        m.poly((rings[-1][i], rings[-1][(i + 1) % n], centre), "wood_cut", 0.08)


def log_body(m, rng, length, r, T, sides=9, ring_count=4):
    jitr = [rng.uniform(0.9, 1.08) for _ in range(sides)]
    rings = []
    for k in range(ring_count):
        t = k / (ring_count - 1)
        rr = [j * rng.uniform(0.95, 1.04) for j in jitr]
        rings.append([T @ Vector((-length / 2 + length * t, r * rr[i] * math.cos(2 * math.pi * i / sides), r * rr[i] * math.sin(2 * math.pi * i / sides))) for i in range(sides)])
    for k in range(ring_count - 1):
        for i in range(sides):
            j = (i + 1) % sides
            m.poly((rings[k][i], rings[k + 1][i], rings[k + 1][j], rings[k][j]), "bark", shade=-0.08 if i % 3 == 0 else 0.0, jit=0.07)
    axis = (T.to_3x3() @ Vector((1, 0, 0))).normalized()
    rings_disc(m, rng, rings[0], -axis)
    rings_disc(m, rng, rings[-1], axis)


@asset("Nature")
def TreeStump():
    rng = rng_for("TreeStump")
    m = Mesh(ao=(1.5, 0.25))
    n, r, h = 10, 2.2, 2.6
    jitr = [rng.uniform(0.9, 1.1) for _ in range(n)]
    bot = [polar(r * 1.12 * jitr[i], 2 * math.pi * i / n, -0.2) for i in range(n)]
    mid = [polar(r * 1.0 * jitr[i], 2 * math.pi * i / n, h * 0.45) for i in range(n)]
    top = [polar(r * 0.97 * jitr[i], 2 * math.pi * i / n, h + rng.uniform(-0.15, 0.15)) for i in range(n)]
    for ra, rb in ((bot, mid), (mid, top)):
        for i in range(n):
            j = (i + 1) % n
            m.poly((ra[i], ra[j], rb[j], rb[i]), "bark", -0.07 if i % 2 else 0.02, jit=0.07)
    rings_disc(m, rng, top, (0, 0, 1))
    for k in range(5):
        a = k * 2 * math.pi / 5 + rng.uniform(-0.3, 0.3)
        m.tube(polar(r * 0.7, a, h * 0.35), polar(r * 1.9, a, -0.25), r * 0.33, 5, "bark", r2=0.15)
    return m


@asset("Nature")
def TreeStump_Mossy():
    rng = rng_for("TreeStump_Mossy")
    m = TreeStump()
    for k in range(4):
        a = rng.uniform(0, 6.3)
        m.ico(0.9, "moss", T=TRS(polar(2.1, a, rng.uniform(0.3, 2.0))), rng=rng, jit_amt=0.2, squash=0.6, jit=0.08)
    m.ico(1.0, "moss", T=TRS((0.6, 0.3, 2.75)), rng=rng, jit_amt=0.2, squash=0.35, jit=0.08)
    return m


@asset("Nature")
def Log_Long():
    rng = rng_for("Log_Long")
    m = Mesh(ao=(1.2, 0.25))
    log_body(m, rng, 14, 1.25, Matrix.Translation((0, 0, 1.1)), ring_count=5)
    m.tube((2, 0.3, 1.9), (3, -1.2, 3.4), 0.35, 5, "bark", r2=0.2)
    m.tube((-3.5, 0.6, 1.8), (-4.2, 1.9, 2.6), 0.28, 5, "bark", r2=0.15)
    return m


@asset("Nature")
def Log_Short():
    rng = rng_for("Log_Short")
    m = Mesh(ao=(1.2, 0.25))
    log_body(m, rng, 6, 1.5, Matrix.Translation((0, 0, 1.35)))
    return m


@asset("Nature")
def Log_Mossy():
    rng = rng_for("Log_Mossy")
    m = Mesh(ao=(1.2, 0.25))
    log_body(m, rng, 11, 1.4, Matrix.Translation((0, 0, 1.2)), ring_count=5)
    for k in range(5):
        m.ico(1.0, "moss", T=TRS((-4 + k * 2 + rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), 2.4)), rng=rng, jit_amt=0.2, squash=0.4, jit=0.08)
    for k in range(3):
        p = Vector((rng.uniform(-4, 4), -1.2, 0.3))
        m.cyl(0.25, 0.2, 0.6, 5, "trim_cream", T=TRS(p))
        m.cyl(0.55, 0.15, 0.3, 7, "mushroom_red", T=TRS(p + Vector((0, 0, 0.55))))
    return m


@asset("Nature")
def LogPile():
    rng = rng_for("LogPile")
    m = Mesh(ao=(1.2, 0.25))
    r = 1.0
    for row, count in enumerate((4, 3, 2, 1)):
        for i in range(count):
            x = (i - (count - 1) / 2) * r * 2.05
            z = r + row * r * 1.75
            T = Matrix.Translation((x, rng.uniform(-0.4, 0.4), z)) @ Euler((0, 0, math.pi / 2 + rng.uniform(-0.05, 0.05))).to_matrix().to_4x4()
            log_body(m, rng, 9, r * rng.uniform(0.92, 1.05), T, sides=8, ring_count=2)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.tube((sx * 4.7, sy * 3.0, -0.5), (sx * 4.5, sy * 3.0, 6.0), 0.3, 5, "bark")
    return m
