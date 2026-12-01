"""LowPoly asset pack: street props. Light / lens parts are separate meshes (set Material = Neon
in Roblox, or switch the traffic-light lenses on and off from a script)."""

FACE_FRONT = Euler((math.pi / 2, 0, 0)).to_matrix().to_4x4()  # local +Z -> world -Y


def disc(m, centre, r, depth, sides, key, shade=0.0):
    """Flat round plate facing -Y (front) with its back on y = centre.y."""
    m.add_bm(bm_cyl(r, r, depth, sides), key, T=Matrix.Translation(centre) @ FACE_FRONT, shade=shade)


@asset("StreetProps")
def LampPost_Classic():
    m = Mesh(jit=0.03, ao=(1.0, 0.1))
    glow = Mesh("Glow", kind="glow", jit=0.0)
    m.cyl(1.15, 0.95, 1.2, 8, "metal_dark")
    m.cyl(0.85, 0.75, 0.6, 8, "metal_dark", T=TRS((0, 0, 1.2)), shade=0.05)
    m.cyl(0.42, 0.3, 13, 8, "metal_dark", T=TRS((0, 0, 1.8)))
    for z, r in ((2.2, 0.6), (6.5, 0.48), (13.8, 0.55), (14.4, 0.7)):
        m.cyl(r, r, 0.35, 8, "metal_dark", T=TRS((0, 0, z)), shade=0.06)
    for k in range(4):  # scroll brackets under the lantern
        a = k * math.pi / 2 + math.pi / 4
        m.tube((0, 0, 13.0), polar(0.9, a, 14.6), 0.08, 4, "metal_dark")
    m.cyl(0.35, 0.95, 0.6, 4, "metal_dark", T=TRS((0, 0, 14.6)))
    glow.cyl(0.85, 1.15, 2.0, 4, "lamp_glow", T=TRS((0, 0, 15.2)))
    for k in range(4):
        a = k * math.pi / 2
        m.tube(polar(0.92, a, 15.2), polar(1.22, a, 17.2), 0.1, 4, "metal_dark")
    m.cyl(1.25, 1.25, 0.3, 4, "metal_dark", T=TRS((0, 0, 17.2)))
    m.cyl(1.55, 0.0, 1.2, 4, "metal_dark", T=TRS((0, 0, 17.5)), shade=0.05)
    m.cyl(0.18, 0.1, 0.6, 6, "gold", T=TRS((0, 0, 18.6)))
    m.ico(0.22, "gold", T=TRS((0, 0, 19.3)))
    return [m, glow]


@asset("StreetProps")
def LampPost_Modern():
    m = Mesh(jit=0.02, ao=(1.0, 0.1))
    glow = Mesh("Glow", kind="glow", jit=0.0)
    m.cyl(0.8, 0.8, 0.4, 8, "concrete")
    m.cyl(0.42, 0.24, 19, 8, "metal")
    pts = [Vector((0, 0, 18.5)), Vector((0.8, 0, 19.4)), Vector((2.2, 0, 19.9)), Vector((5.0, 0, 20.1))]
    for a, b in zip(pts, pts[1:]):
        m.tube(a, b, 0.2, 6, "metal")
    m.box(4.0, 7.0, -0.6, 0.6, 19.75, 20.3, "metal", shades={"+z": 0.05})
    glow.poly(((4.2, 0.45, 19.74), (6.8, 0.45, 19.74), (6.8, -0.45, 19.74), (4.2, -0.45, 19.74)), "lamp_glow")
    m.box(-0.5, 0.5, -0.65, -0.42, 2.0, 3.6, "metal_light")  # access door
    return [m, glow]


TP_INSULATORS = [(-3.0, 27.95), (-1.2, 27.95), (1.2, 27.95), (3.0, 27.95), (-2.2, 25.45), (2.2, 25.45)]  # (x, z) wire points


@asset("StreetProps")
def TelephonePole():
    """Wooden utility pole: crossarms with insulators, transformer, step pegs. Wires run along Y."""
    rng = rng_for("TelephonePole")
    m = Mesh(jit=0.05, ao=(1.5, 0.15))
    bm = bm_cyl(0.6, 0.42, 29, 8)
    for v in bm.verts:
        v.co.x += math.sin(v.co.z * 0.7) * 0.02
    m.add_bm(bm, "pole_wood", shadefn=lambda f: -0.06 if f.normal.x < -0.3 else 0.02)
    m.cyl(0.62, 0.48, 0.12, 8, "bark_dark", T=TRS((0, 0, 29)))
    for z, half in ((27.2, 3.8), (24.7, 3.0)):
        m.box(-half, half, -0.25, 0.25, z, z + 0.45, "pole_wood", shades={"+z": 0.05})
        for s in (-1, 1):
            m.tube((0, -0.2 if s > 0 else 0.2, z - 2.0), (s * half * 0.6, 0, z), 0.07, 4, "metal")
    for x, z in TP_INSULATORS:
        m.cyl(0.08, 0.08, 0.35, 4, "metal", T=TRS((x, 0, z - 0.45)))
        for k in range(3):
            m.cyl(0.22, 0.16, 0.16, 6, "insulator", T=TRS((x, 0, z - 0.35 + k * 0.16)), shade=0.04 * k)
    # transformer can on brackets
    m.box(-0.2, 0.2, -1.0, -0.4, 19.0, 19.3, "metal_dark")
    m.box(-0.2, 0.2, -1.0, -0.4, 21.6, 21.9, "metal_dark")
    m.cyl(1.1, 1.1, 3.0, 10, "plastic_grey", T=TRS((0, -1.75, 18.8)))
    m.cyl(1.2, 1.0, 0.35, 10, "plastic_grey", T=TRS((0, -1.75, 21.8)), shade=0.06)
    for k in range(2):
        m.cyl(0.14, 0.14, 0.6, 6, "insulator", T=TRS((-0.4 + k * 0.8, -1.75, 22.15)))
        m.tube((-0.4 + k * 0.8, -1.75, 22.75), (-1.2 + k * 2.4, 0, 25.0), 0.04, 3, "black")
    for k in range(9):  # step pegs
        z = 8 + k * 1.6
        a = math.pi / 2 if k % 2 else -math.pi / 2
        m.tube(polar(0.4, a + 0.2, z), polar(1.05, a + 0.2, z + 0.1), 0.07, 4, "metal")
    m.box(-0.55, 0.55, -0.62, -0.5, 9.5, 10.2, "sign_white")  # pole number tag
    m.tube((0, -0.6, 1.0), (0, -0.6, 14), 0.12, 4, "black")  # cable up the pole
    return m


@asset("StreetProps")
def PowerLines_Span():
    """Sagging wires between two TelephonePoles 40 studs apart (both facing the same way, the
    second at +40 on Y). Place this at the first pole's position."""
    m = Mesh(jit=0.0)
    L, sag, n = 40.0, 1.6, 10
    for x, z in TP_INSULATORS:
        pts = [Vector((x, L * k / n, z + 0.15 - sag * 4 * (k / n) * (1 - k / n))) for k in range(n + 1)]
        for a, b in zip(pts, pts[1:]):
            m.tube(a, b, 0.05, 3, "black", caps=False)
    return m


def signal_head(m, lenses, origin, facing=FACE_FRONT, backboard=True):
    """UK-style three-aspect signal head facing -Y at `origin` (bottom centre)."""
    o = Vector(origin)
    T = Matrix.Translation(o)
    m.box(-0.65, 0.65, -0.5, 0.5, 0, 3.6, "black", T=T, shades={"-y": 0.03})
    if backboard:
        m.box(-1.15, 1.15, 0.5, 0.62, -0.45, 4.05, "sign_white", T=T)
        m.box(-1.0, 1.0, 0.5, 0.65, -0.3, 3.9, "black", T=T, skip=("-y",))
    for k, key in enumerate(("light_green", "light_amber", "light_red")):
        z = 0.6 + k * 1.2
        lenses[key].add_bm(bm_cyl(0.42, 0.42, 0.06, 10), key, T=T @ Matrix.Translation((0, -0.5, z)) @ FACE_FRONT)
        m.box(-0.55, 0.55, -1.15, -0.5, z + 0.42, z + 0.5, "black", T=T, shades={"+z": 0.05})
        for s in (-1, 1):
            m.poly([T @ Vector(p) for p in ((s * 0.55, -0.5, z + 0.42), (s * 0.55, -1.15, z + 0.42), (s * 0.55, -0.5, z - 0.1))][:: (1 if s > 0 else -1)], "black")
            m.poly([T @ Vector(p) for p in ((s * 0.55, -0.5, z + 0.42), (s * 0.55, -1.15, z + 0.42), (s * 0.55, -0.5, z - 0.1))][:: (-1 if s > 0 else 1)], "black", -0.2)
    m.box(-0.3, 0.3, -0.3, 0.3, 3.6, 3.75, "black", T=T)


def lens_meshes():
    return {k: Mesh("Lens_" + k.split("_")[1].capitalize(), kind="glow", jit=0.0) for k in ("light_red", "light_amber", "light_green")}


@asset("StreetProps")
def TrafficLight():
    m = Mesh(jit=0.02, ao=(1.0, 0.1))
    lenses = lens_meshes()
    m.cyl(0.55, 0.5, 0.3, 8, "metal_dark")
    m.cyl(0.32, 0.3, 11.5, 8, "metal_dark")
    m.cyl(0.36, 0.36, 0.3, 8, "metal_dark", T=TRS((0, 0, 11.5)))
    signal_head(m, lenses, (0, -0.35, 7.4))
    # pedestrian push-button unit
    m.box(-0.55, 0.55, -1.0, -0.3, 3.4, 4.8, "metal_light", shades={"+z": 0.05})
    m.box(-0.3, 0.3, -1.05, -1.0, 4.1, 4.5, "black")
    m.box(-0.12, 0.12, -1.1, -1.05, 3.7, 3.95, "hazard_yellow")
    return [m] + list(lenses.values())


@asset("StreetProps")
def TrafficLight_Arm():
    """Tall pole with an arm over the road and two hanging signal heads (like the traffic reference)."""
    m = Mesh(jit=0.02, ao=(1.0, 0.1))
    lenses = lens_meshes()
    m.cyl(1.0, 0.9, 0.5, 8, "concrete")
    m.cyl(0.5, 0.38, 17, 8, "metal_dark")
    m.tube((0, 0, 15.6), (13, 0, 16.2), 0.3, 6, "metal_dark", r2=0.18)
    m.tube((0, 0, 13.2), (4.5, 0, 15.75), 0.12, 5, "metal_dark")
    for x in (7.0, 11.5):
        m.tube((x, 0, 15.9), (x, 0, 15.0), 0.08, 4, "metal_dark")
        signal_head(m, lenses, (x, 0, 11.3), backboard=False)
    m.box(-0.8, 0.8, -0.55, -0.4, 9.0, 10.2, "sign_white")  # street name plate
    m.box(-0.7, 0.7, -0.57, -0.55, 9.2, 10.0, "sign_blue")
    return [m] + list(lenses.values())


@asset("StreetProps")
def BelishaBeacon():
    """UK zebra-crossing beacon: striped pole with an amber globe (Glow part)."""
    m = Mesh(jit=0.02)
    glow = Mesh("Glow", kind="glow", jit=0.0)
    m.cyl(0.4, 0.35, 0.3, 8, "black")
    for k in range(14):
        m.cyl(0.18, 0.18, 0.55, 8, "black" if k % 2 == 0 else "sign_white", T=TRS((0, 0, 0.3 + k * 0.55)), caps=k in (0, 13))
    m.cyl(0.3, 0.3, 0.3, 8, "black", T=TRS((0, 0, 8.0)))
    glow.ico(0.78, "light_amber", T=TRS((0, 0, 8.95)), sub=2)
    m.cyl(0.3, 0.12, 0.3, 8, "black", T=TRS((0, 0, 9.65)))
    return [m, glow]


@asset("StreetProps")
def PostBox_Pillar():
    """UK red pillar box."""
    m = Mesh(jit=0.02, ao=(0.8, 0.1))
    m.cyl(1.25, 1.2, 0.3, 14, "black")
    m.cyl(1.05, 1.05, 4.3, 14, "red_post", T=TRS((0, 0, 0.3)))
    m.cyl(1.12, 1.12, 0.25, 14, "red_post", T=TRS((0, 0, 3.55)), shade=0.05)
    m.cyl(1.32, 1.22, 0.3, 14, "red_post", T=TRS((0, 0, 4.6)), shade=0.06)
    m.cyl(1.15, 0.35, 0.85, 14, "red_post", T=TRS((0, 0, 4.9)), shade=0.08)
    m.cyl(0.35, 0.2, 0.25, 8, "red_post", T=TRS((0, 0, 5.75)), shade=0.1)
    m.box(-0.7, 0.7, -1.17, -0.95, 3.85, 4.35, "red_post", 0.06)  # slot hood
    m.box(-0.6, 0.6, -1.0, -0.92, 3.7, 3.9, "black")  # slot
    m.box(-0.38, 0.38, -1.08, -0.98, 2.75, 3.35, "sign_white")  # collection plate
    m.box(-0.25, 0.25, -1.09, -0.99, 2.2, 2.55, "gold")  # cypher
    m.box(-0.75, 0.75, -1.08, -1.0, 0.7, 3.5, "red_post", -0.05)  # door
    return m


@asset("StreetProps")
def Mailbox_Post():
    """Curbside mailbox on a post (like the street reference)."""
    m = Mesh(jit=0.03)
    m.box(-0.22, 0.22, -0.22, 0.22, 0, 3.4, "door_wood")
    m.box(-0.45, 0.45, -1.1, 1.1, 3.4, 4.1, "red_post")
    m.add_bm(bm_cyl(0.45, 0.45, 2.2, 8), "red_post", T=Matrix.Translation((0, 1.1, 4.1)) @ Euler((math.pi / 2, 0, 0)).to_matrix().to_4x4(), shade=0.04)
    m.box(-0.5, 0.5, -1.18, -1.1, 3.35, 4.45, "red_post", -0.08)
    m.box(0.45, 0.55, 0.3, 0.42, 3.8, 5.0, "metal")
    m.box(0.45, 0.6, 0.3, 0.9, 4.6, 5.0, "hazard_yellow")
    return m


@asset("StreetProps")
def PhoneBox_Red():
    """Red telephone kiosk with glazing bars, crown roof and sign band."""
    m = Mesh(jit=0.02, ao=(0.8, 0.1))
    m.box(-2.1, 2.1, -2.1, 2.1, 0, 0.35, "concrete")
    s, H = 1.75, 8.4
    for x in (-1, 1):
        for y in (-1, 1):
            m.box(x * s - 0.3 * (x > 0) - 0.0, x * s + 0.3 * (x < 0), y * s - 0.3 * (y > 0), y * s + 0.3 * (y < 0), 0.35, H, "red_post")
    for face, (F, w) in facades(3.0, 3.0).items():
        fbox(m, F, -1.5, 1.5, 0.35, 1.6, -0.02, 0.1, "red_post", 0.03)
        fquad(m, F, -1.45, 1.45, 1.6, H - 1.4, -0.15, "glass", 0.1)
        for k in (-0.5, 0.5):
            fbox(m, F, k - 0.06, k + 0.06, 1.6, H - 1.4, -0.15, 0.05, "red_post")
        for k in range(8):
            z = 1.6 + (H - 3.0) * k / 7
            fbox(m, F, -1.5, 1.5, z - 0.06, z + 0.06, -0.15, 0.05, "red_post")
        fbox(m, F, -1.5, 1.5, H - 1.4, H, -0.02, 0.12, "red_post")
        fbox(m, F, -1.1, 1.1, H - 1.15, H - 0.45, 0.12, 0.18, "sign_white")
        for k in range(7):  # "TELEPHONE" lettering
            fbox(m, F, -0.95 + k * 0.28, -0.8 + k * 0.28, H - 0.95, H - 0.65, 0.18, 0.21, "black")
    m.box(-1.95, 1.95, -1.95, 1.95, H, H + 0.35, "red_post", 0.05)
    m.box(-1.75, 1.75, -1.75, 1.75, H + 0.35, H + 0.75, "red_post", 0.08)
    m.add_bm(bm_cyl(2.3, 0.5, 0.9, 4), "red_post", T=TRS((0, 0, H + 0.75), (0, 0, math.pi / 4)), shade=0.1)
    m.box(-0.35, 0.35, -0.35, 0.35, H + 1.6, H + 1.95, "red_post", 0.1)
    m.box(1.0, 1.15, -1.82, -1.72, 3.6, 4.6, "gold")  # door handle
    return m


def wheelie(name, key):
    m = Mesh(jit=0.03, ao=(0.6, 0.12))
    bm = bmesh.new()
    lo = [bm.verts.new(p) for p in ((-0.9, -1.0, 0.35), (0.9, -1.0, 0.35), (0.9, 1.0, 0.35), (-0.9, 1.0, 0.35))]
    hi = [bm.verts.new(p) for p in ((-1.05, -1.25, 3.7), (1.05, -1.25, 3.7), (1.05, 1.15, 3.7), (-1.05, 1.15, 3.7))]
    bm.faces.new(list(reversed(lo)))
    bm.faces.new(hi)
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    m.add_bm(bm, key, shadefn=lambda f: -0.04 if f.normal.x > 0.5 else 0)
    m.box(-1.12, 1.12, -1.38, 1.25, 3.7, 3.95, key, -0.12, shades={"+z": 0.05})
    m.box(-0.9, 0.9, 1.25, 1.55, 3.4, 3.65, "black")  # handle
    for s in (-1, 1):
        m.add_bm(bm_cyl(0.45, 0.45, 0.3, 10), "rubber", T=Matrix.Translation((0.75 if s > 0 else -1.05, 1.05, 0.45)) @ Euler((0, math.pi / 2, 0)).to_matrix().to_4x4())
        m.box(s * 0.7 - 0.08, s * 0.7 + 0.08, -0.9, -0.75, 0.0, 0.4, "black")
    for k in range(3):
        m.box(-1.0 - 0.02 * k, 1.0 + 0.02 * k, -1.12 - 0.02 * k, -1.08, 1.0 + k * 0.9, 1.15 + k * 0.9, key, 0.05, skip=("+y",))
    return m


@asset("StreetProps")
def Bin_Wheelie():
    return wheelie("Bin_Wheelie", "bin_green")


@asset("StreetProps")
def Bin_WheelieBlue():
    return wheelie("Bin_WheelieBlue", "bin_blue")


@asset("StreetProps")
def Bin_Litter():
    m = Mesh(jit=0.02, ao=(0.6, 0.1))
    m.cyl(0.95, 0.95, 0.3, 10, "black")
    m.cyl(0.85, 0.9, 3.0, 10, "black", T=TRS((0, 0, 0.3)))
    m.cyl(0.93, 0.93, 0.3, 10, "gold", T=TRS((0, 0, 2.6)))
    m.cyl(0.95, 0.4, 0.6, 10, "black", T=TRS((0, 0, 3.3)), shade=0.05)
    m.box(-0.45, 0.45, -0.95, -0.7, 2.75, 3.3, "rubber")
    m.box(-0.25, 0.25, -0.93, -0.88, 1.4, 1.7, "gold")
    return m


@asset("StreetProps")
def Dumpster():
    """Big trade-waste container with lids (the green bin in the street reference)."""
    m = Mesh(jit=0.03, ao=(0.8, 0.12))
    bm = bm_prism([(-2.3, 0.6), (2.3, 0.6), (2.6, 4.6), (-2.6, 4.6)], 7.0)
    m.add_bm(bm, "bin_green", T=Matrix.Translation((-3.5, 0, 0)) @ Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1))))
    for s in (-1, 1):  # lids
        x0, x1 = (-3.55, -0.05) if s < 0 else (0.05, 3.55)
        slab(m, [(x0, -2.75, 4.5), (x1, -2.75, 4.5), (x1, 2.75, 4.85), (x0, 2.75, 4.85)], 0.2, "rubber", jit=0.02)
    for x in (-3.6, 3.6):
        m.box(x - 0.2 if x > 0 else x - 0.4, x + 0.4 if x > 0 else x + 0.2, -0.8, 0.8, 2.6, 3.2, "metal_dark")
    for x in (-2.8, 2.8):
        for y in (-1.8, 1.8):
            m.cyl(0.3, 0.3, 0.5, 6, "metal_dark", T=TRS((x, y, 0)))
    for k in range(3):
        m.box(-3.52 + k * 2.6, -3.38 + k * 2.6 + 1.5, -2.42, -2.3, 1.4, 3.8, "bin_green", 0.05)
    return m


@asset("StreetProps")
def FireHydrant():
    m = Mesh(jit=0.02, ao=(0.5, 0.1))
    m.cyl(0.7, 0.7, 0.2, 8, "red_post", shade=-0.05)
    m.cyl(0.48, 0.45, 2.0, 8, "red_post", T=TRS((0, 0, 0.2)))
    m.cyl(0.58, 0.58, 0.2, 8, "red_post", T=TRS((0, 0, 1.9)), shade=0.05)
    m.cyl(0.5, 0.15, 0.55, 8, "red_post", T=TRS((0, 0, 2.1)), shade=0.08)
    m.cyl(0.15, 0.15, 0.3, 5, "red_post", T=TRS((0, 0, 2.6)))
    for a in (0, math.pi):
        T, _ = aim(polar(0.4, a, 1.3), polar(0.85, a, 1.3))
        m.add_bm(bm_cyl(0.22, 0.22, 0.45, 8), "red_post", T=T)
    T, _ = aim((0, -0.4, 1.2), (0, -0.85, 1.2))
    m.add_bm(bm_cyl(0.3, 0.3, 0.45, 8), "red_post", T=T, shade=0.04)
    return m


@asset("StreetProps")
def Bench_Street():
    m = Mesh(jit=0.04, ao=(0.5, 0.1))
    for x in (-2.6, 2.6):
        m.box(x - 0.15, x + 0.15, -0.9, 0.9, 0, 0.25, "metal_dark")
        m.box(x - 0.15, x + 0.15, -0.6, -0.4, 0, 1.8, "metal_dark")
        m.box(x - 0.15, x + 0.15, 0.55, 0.75, 0, 3.6, "metal_dark")
        m.box(x - 0.15, x + 0.15, -0.8, 0.75, 1.65, 1.85, "metal_dark")
        m.box(x - 0.15, x + 0.15, -0.6, 0.8, 2.3, 2.5, "metal_dark")
    for k in range(4):
        m.box(-3.2, 3.2, -0.85 + k * 0.42, -0.5 + k * 0.42, 1.85, 2.0, "awning_yellow", 0.03 * k)
    for k in range(3):
        m.box(-3.2, 3.2, 0.75, 0.9, 2.3 + k * 0.45, 2.65 + k * 0.45, "awning_yellow", 0.04 * k)
    return m


def sign_post(m, h=8.0):
    m.cyl(0.16, 0.16, h, 6, "metal")
    m.cyl(0.2, 0.2, 0.15, 6, "metal", T=TRS((0, 0, h)))


@asset("StreetProps")
def Sign_NoEntry():
    m = Mesh(jit=0.02)
    sign_post(m)
    disc(m, (0, -0.18, 7.0), 1.4, 0.1, 16, "sign_red")
    m.box(-0.95, 0.95, -0.32, -0.27, 6.78, 7.22, "sign_white")
    return m


@asset("StreetProps")
def Sign_GiveWay():
    m = Mesh(jit=0.02)
    sign_post(m, 7.6)
    tri = [(-1.6, 7.9), (1.6, 7.9), (0, 5.2)]
    bm = bm_prism(tri, 0.1)
    m.add_bm(bm, "sign_red", T=Matrix.Translation((0, -0.18, 0)) @ FACE_FRONT)
    inner = [(-1.05, 7.55), (1.05, 7.55), (0, 5.85)]
    m.poly([(x, -0.3, z) for (x, z) in inner][::-1], "sign_white")
    return m


@asset("StreetProps")
def Sign_AheadOnly():
    m = Mesh(jit=0.02)
    sign_post(m)
    disc(m, (0, -0.18, 7.0), 1.4, 0.1, 16, "sign_blue")
    m.box(-0.18, 0.18, -0.32, -0.27, 6.0, 7.3, "sign_white")
    m.poly(((-0.6, -0.3, 7.25), (0.6, -0.3, 7.25), (0, -0.3, 8.0)), "sign_white")
    return m


@asset("StreetProps")
def Sign_StreetName():
    m = Mesh(jit=0.02)
    for x in (-2.4, 2.4):
        m.box(x - 0.12, x + 0.12, -0.12, 0.12, 0, 3.6, "metal_dark")
    m.box(-2.7, 2.7, -0.08, 0.08, 2.2, 3.6, "black")
    m.box(-2.55, 2.55, -0.14, -0.08, 2.32, 3.48, "sign_white")
    x = -2.2
    rng = rng_for("Sign_StreetName")
    while x < 2.0:  # lettering
        w = rng.uniform(0.25, 0.45)
        m.box(x, x + w, -0.17, -0.14, 2.65, 3.15, "black")
        x += w + 0.12
    return m


@asset("StreetProps")
def Bollard():
    m = Mesh(jit=0.02)
    m.cyl(0.48, 0.42, 3.0, 8, "black")
    m.cyl(0.46, 0.46, 0.3, 8, "gold", T=TRS((0, 0, 2.3)))
    m.cyl(0.44, 0.2, 0.35, 8, "black", T=TRS((0, 0, 3.0)), shade=0.06)
    m.cyl(0.55, 0.55, 0.25, 8, "black", shade=-0.04)
    return m


@asset("StreetProps")
def TrafficCone():
    m = Mesh(jit=0.02)
    m.box(-0.85, 0.85, -0.85, 0.85, 0, 0.18, "black")
    m.cyl(0.62, 0.12, 2.5, 10, "cone_orange", T=TRS((0, 0, 0.18)))
    for z0, z1 in ((0.8, 1.2), (1.5, 1.8)):
        t0, t1 = (z0 - 0.18) / 2.5, (z1 - 0.18) / 2.5
        m.cyl(lerp(0.62, 0.12, t0) + 0.02, lerp(0.62, 0.12, t1) + 0.02, z1 - z0, 10, "sign_white", T=TRS((0, 0, z0)), caps=False)
    return m


@asset("StreetProps")
def RoadBarrier():
    m = Mesh(jit=0.02)
    for x in (-3.2, 3.2):
        for s in (-1, 1):
            m.tube((x, s * 0.8, 0), (x, 0, 3.2), 0.12, 4, "metal_dark")
        m.box(x - 0.3, x + 0.3, -1.0, 1.0, 0, 0.15, "rubber")
    n = 8
    for k in range(n):
        x0 = -4 + 8 * k / n
        m.box(x0, x0 + 8 / n, -0.12, 0.12, 2.3, 3.0, "sign_red" if k % 2 == 0 else "sign_white")
    m.box(-4, 4, -0.1, 0.1, 1.2, 1.5, "sign_white")
    return m


@asset("StreetProps")
def BusStop():
    m = Mesh(jit=0.02, ao=(0.6, 0.1))
    glass = Mesh("Glass", kind="glass", jit=0.0)
    W, D, H = 10.0, 3.6, 8.0
    for x in (-W / 2, W / 2):
        for y in (-D / 2, D / 2):
            m.box(x - 0.15, x + 0.15, y - 0.15, y + 0.15, 0, H, "metal_dark")
    slab(m, [(-W / 2 - 0.5, -D / 2 - 0.9, H + 0.1), (W / 2 + 0.5, -D / 2 - 0.9, H + 0.1), (W / 2 + 0.5, D / 2 + 0.4, H + 0.6), (-W / 2 - 0.5, D / 2 + 0.4, H + 0.6)], 0.35, "metal_dark")
    glass.card([(-W / 2, D / 2, 0.6), (W / 2, D / 2, 0.6), (W / 2, D / 2, H - 0.3), (-W / 2, D / 2, H - 0.3)], "glass_light", 0.1)
    for x in (-W / 2, W / 2):
        glass.card([(x, -D / 2 + 0.6, 0.6), (x, D / 2, 0.6), (x, D / 2, H - 0.3), (x, -D / 2 + 0.6, H - 0.3)], "glass_light", 0.1)
    m.box(-W / 2, W / 2, D / 2 - 0.1, D / 2 + 0.1, 0.4, 0.7, "metal_dark")
    m.box(-W / 2, W / 2, D / 2 - 0.1, D / 2 + 0.1, H - 0.4, H - 0.1, "metal_dark")
    m.box(-3.5, 3.5, 0.6, 1.6, 1.8, 2.05, "metal")  # bench
    for x in (-3, 3):
        m.box(x - 0.1, x + 0.1, 1.0, 1.2, 0, 1.8, "metal_dark")
    m.box(W / 2 - 0.2, W / 2 + 0.2, -D / 2 + 0.6, D / 2 - 0.3, 1.2, 6.5, "metal_dark")  # advert panel
    m.box(W / 2 + 0.2, W / 2 + 0.25, -D / 2 + 0.8, D / 2 - 0.5, 1.4, 6.3, "awning_blue", 0.1)
    m.box(-W / 2 - 0.25, -W / 2 - 0.2, -D / 2 + 0.8, D / 2 - 0.5, 1.4, 6.3, "flower_orange", 0.1)
    m.cyl(0.15, 0.15, 10.5, 6, "metal", T=TRS((-W / 2 - 1.5, -D / 2 - 0.6, 0)))  # stop flag
    disc(m, (-W / 2 - 1.5, -D / 2 - 0.75, 9.3), 0.95, 0.1, 14, "sign_white")
    disc(m, (-W / 2 - 1.5, -D / 2 - 0.86, 9.3), 0.6, 0.06, 14, "sign_red")
    m.box(-W / 2 - 1.8, -W / 2 - 1.2, -D / 2 - 0.85, -D / 2 - 0.7, 4.5, 6.5, "sign_white")
    return [m, glass]


@asset("StreetProps")
def StreetCabinet():
    """Green street telecoms cabinet."""
    m = Mesh(jit=0.02, ao=(0.5, 0.1))
    m.box(-1.8, 1.8, -0.8, 0.8, 0, 0.35, "concrete")
    m.box(-1.6, 1.6, -0.65, 0.65, 0.35, 4.0, "cabinet_green")
    m.box(-1.75, 1.75, -0.8, 0.8, 4.0, 4.3, "cabinet_green", 0.06)
    m.box(-0.03, 0.03, -0.68, -0.64, 0.5, 3.8, "black")
    for x in (-0.4, 0.4):
        m.box(x - 0.08, x + 0.08, -0.72, -0.65, 2.0, 2.4, "metal")
    for k in range(4):
        m.box(-1.3, -0.6, -0.68, -0.65, 3.2 - k * 0.2, 3.28 - k * 0.2, "black")
    m.box(0.5, 1.3, -0.68, -0.65, 3.0, 3.4, "sign_white")
    return m


@asset("StreetProps")
def GritBin():
    """Yellow road-salt bin."""
    m = Mesh(jit=0.03)
    bm = bm_prism([(-1.3, 0), (1.3, 0), (1.5, 2.3), (-1.5, 2.3)], 2.6)
    m.add_bm(bm, "hazard_yellow", T=Matrix.Translation((0, 1.3, 0)) @ Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))))
    slab(m, [(-1.65, -1.5, 2.3), (1.65, -1.5, 2.3), (1.65, 1.5, 2.8), (-1.65, 1.5, 2.8)], 0.25, "hazard_yellow", shade=0.08)
    m.box(-0.8, 0.8, -1.42, -1.3, 1.2, 1.7, "black")
    return m


@asset("StreetProps")
def Planter_Street():
    rng = rng_for("Planter_Street")
    m = Mesh(jit=0.04, ao=(0.6, 0.12))
    m.box(-2.5, 2.5, -1.4, 1.4, 0, 2.0, "door_wood", shades={"+z": 0.05})
    for k in range(5):
        m.box(-2.55, 2.55, -1.45, 1.45, 0.3 + k * 0.38, 0.38 + k * 0.38, "bark", -0.05)
    m.box(-2.3, 2.3, -1.2, 1.2, 1.8, 2.05, "dirt_dark")
    canopy(m, rng, (0, 0, 3.1), 1.5, 4, squash=0.8)
    for k in range(10):
        p = Vector((rng.uniform(-2.0, 2.0), rng.choice((-0.95, 0.95)), 2.25))
        m.ico(0.32, rng.choice(("flower_red", "flower_yellow", "flower_white", "flower_purple")), T=TRS(p), squash=0.8)
    return m


@asset("StreetProps")
def BikeRack():
    m = Mesh(jit=0.02)
    for k in range(3):
        x = -3 + k * 3
        pts = [Vector((x, -1.4, 0)), Vector((x, -1.4, 2.4)), Vector((x, -1.0, 2.9)), Vector((x, 1.0, 2.9)), Vector((x, 1.4, 2.4)), Vector((x, 1.4, 0))]
        for a, b in zip(pts, pts[1:]):
            m.tube(a, b, 0.14, 6, "metal")
    return m


@asset("StreetProps")
def Railing_Iron():
    """8-stud section of black iron railings with spear tops (tiles along X)."""
    m = Mesh(jit=0.02)
    for z in (0.6, 3.4):
        m.box(-4, 4, -0.1, 0.1, z, z + 0.18, "black")
    for k in range(16):
        x = -3.75 + k * 0.5
        m.box(x - 0.06, x + 0.06, -0.06, 0.06, 0, 4.0, "black")
        m.cyl(0.14, 0.0, 0.4, 4, "gold" if k % 4 == 0 else "black", T=TRS((x, 0, 4.0)))
    for x in (-4, 4):
        m.box(x - 0.18, x + 0.18, -0.18, 0.18, 0, 4.2, "black")
    return m


@asset("StreetProps")
def Fence_Picket():
    """8-stud white picket fence section (tiles along X)."""
    m = Mesh(jit=0.03)
    for z in (0.8, 2.3):
        m.box(-4, 4, 0.05, 0.25, z, z + 0.3, "trim_white", -0.05)
    for k in range(11):
        x = -3.65 + k * 0.73
        m.box(x - 0.22, x + 0.22, -0.1, 0.05, 0, 3.0, "trim_white", 0.02 * (k % 2))
        m.poly(((x - 0.22, -0.1, 3.0), (x + 0.22, -0.1, 3.0), (x, -0.1, 3.4)), "trim_white")
        m.poly(((x + 0.22, 0.05, 3.0), (x - 0.22, 0.05, 3.0), (x, 0.05, 3.4)), "trim_white", -0.06)
        m.poly(((x - 0.22, -0.1, 3.0), (x, -0.1, 3.4), (x, 0.05, 3.4), (x - 0.22, 0.05, 3.0)), "trim_white", 0.04)
        m.poly(((x + 0.22, 0.05, 3.0), (x, 0.05, 3.4), (x, -0.1, 3.4), (x + 0.22, -0.1, 3.0)), "trim_white", -0.02)
    for x in (-4, 4):
        m.box(x - 0.25, x + 0.25, -0.15, 0.35, 0, 3.4, "trim_white")
    return m
