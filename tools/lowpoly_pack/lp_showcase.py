"""LowPoly asset pack: two showcase dioramas built from linked copies of the assets."""

STREET_O = Vector((-2000, 0, 0))
NATURE_O = Vector((-2000, -1600, 0))


def street_scene():
    c = showcase_collection("Showcase_Street")
    O = STREET_O

    def P(name, x, y, rot=0.0, s=1.0):
        return place(c, name, O + Vector((x, y, 0)), rot, s)

    # roads: crossroads with a zebra on the south arm
    P("Road_Junction", 0, 0)
    for y in (32, 64, 96, 128, 160):
        P("Road_Straight", 0, y)
    P("Road_Crossing", 0, -32)
    for y in (-64, -96):
        P("Road_Straight", 0, y)
    for x in (32, 64, 96, 128, 160, -32, -64, -96, -128, -160):
        P("Road_Straight", x, 0, 90)
    # pavements: corner pieces at the junction, straights start 12 studs further along
    for (x, y, r) in ((22, 22, 0), (-22, 22, 90), (-22, -22, 180), (22, -22, -90)):
        P("Pavement_Corner", x, y, r)
    for k in range(5):
        d = 44 + 32 * k
        P("Pavement_Straight", 22, d)
        P("Pavement_Straight", -22, d, 180)
        P("Pavement_Straight", d, 22, 90)
        P("Pavement_Straight", d, -22, -90)
        P("Pavement_Straight", -d, 22, 90)
        P("Pavement_Straight", -d, -22, -90)
        if k < 3:
            P("Pavement_Straight", 22, -d, 0)
            P("Pavement_Straight", -22, -d, 180)
    # buildings: north side faces the road (-Y), south side turned round
    x = 30
    for name, w, d in (("Building_TownhouseOchre", 24, 20), ("Building_NarrowBlue", 13, 18), ("Building_RoseShop", 22, 18),
                       ("Building_ApartmentGrey", 26, 20), ("Building_TownhouseOchre", 24, 20)):
        P(name, x + w / 2, 28 + d / 2 + 0.3)
        x += w + 0.4
    x = -30
    for name, w, d in (("Building_CornerTerracotta", 30, 26), ("Building_NarrowBlue", 13, 18), ("Building_ApartmentGrey", 26, 20)):
        P(name, x - w / 2, 28 + d / 2 + 0.3)
        x -= w + 0.4
    x = 30
    for name, w, d in (("Building_TerraceCream", 18, 16), ("Building_BrickTerrace", 18, 16), ("Building_TerraceCream", 18, 16),
                       ("Building_BrickTerrace", 18, 16), ("Building_RoseShop", 22, 18)):
        P(name, x + w / 2, -28 - d / 2 - 0.3, 180)
        x += w + 0.4
    x = -30
    for name, w, d in (("Building_CornerShop", 20, 16), ("Building_BrickTerrace", 18, 16), ("Building_TerraceCream", 18, 16)):
        P(name, x - w / 2, -28 - d / 2 - 0.3, 180)
        x -= w + 0.4
    # junction furniture
    P("TrafficLight_Arm", -21, -21, 90)
    P("TrafficLight", 21, 21, 180)
    P("TrafficLight", 21, -21, -90)
    P("TrafficLight", -21, 21, 90)
    for x in (-19.5, 19.5):
        P("BelishaBeacon", x, -32)
    for x in (37, 79, 121):
        P("LampPost_Classic", x, 18.5)
    for x in (45, 105):
        P("LampPost_Modern", x, -18.5, 90)
    P("LampPost_Classic", -45, 18.5)
    P("LampPost_Modern", -60, -18.5, 90)
    for y in (60, 100, 140):
        P("TelephonePole", -25, y)
    P("PowerLines_Span", -25, 60)
    P("PowerLines_Span", -25, 100)
    P("PostBox_Pillar", 50, 24)
    P("PhoneBox_Red", -38, 22.5)
    P("Bin_Wheelie", 61, 26)
    P("Bin_WheelieBlue", 63.8, 26)
    P("Bin_Litter", 30, 18.5)
    P("Dumpster", 98, 32, 0)
    P("Bench_Street", 70, 24)
    P("BusStop", 70, -23.5, 180)
    P("FireHydrant", 57, 18.5)
    P("Bollard", 18.8, 30)
    P("Bollard", 18.8, 34)
    P("Bollard", 30, 18.8)
    P("Sign_NoEntry", -18.6, 34, 0)
    P("Sign_GiveWay", 18.6, -50, 180)
    P("Sign_AheadOnly", -18.6, -48, 180)
    P("Sign_StreetName", 34, 26.5)
    P("StreetCabinet", -36, -24.5, 180)
    P("GritBin", -47, -25, 180)
    P("Planter_Street", 90, 22.5)
    P("Planter_Street", -70, 22.5)
    P("Mailbox_Post", 112, -19, 180)
    P("BikeRack", 128, 24)
    P("StormDrain", 52, 14.6, 90)
    P("StormDrain", -52, -14.6, -90)
    P("ManholeCover", 0, 48)
    P("ManholeCover", 72, -4)
    P("RoadBarrier", 112, -9, 0)
    for (x, y) in ((106, -11), (118, -11), (104, -6), (120, -6)):
        P("TrafficCone", x, y)
    for (x, y) in ((140, 22), (-100, -22), (-22, 110)):
        P("RoundTree_Small", x, y)
    P("Railing_Iron", 39, -26.5)
    P("Railing_Iron", 57.4, -26.5)
    P("Fence_Picket", 75.8, -26.8)
    for (x, y) in ((150, 60), (-130, 70), (160, -60), (-140, -60), (-60, 120), (60, 120)):
        P("RoundTree_Large", x, y)
    for (x, y) in ((40, 90), (100, 80), (-90, 90)):
        P("PineTree_Medium", x, y)
    for (x, y) in ((28, -60), (-28, -64)):
        P("Hedge_Straight", x + 8, y, 90)
    return c


def nature_scene():
    c = showcase_collection("Showcase_Nature")
    O = NATURE_O
    rng = random.Random(7)

    def P(name, x, y, rot=None, s=1.0):
        return place(c, name, O + Vector((x, y, 0)), rng.uniform(0, 360) if rot is None else rot, s)

    # winding cobble path, stepping stones over the stream, path continues
    for y in (-72, -40, -8):
        P("Path_Cobble_Straight", 0, y, 0)
    P("Path_SteppingStones", 0, 40, 0)
    for y in (72, 104, 136, 168, 200, 232):
        P("Path_Cobble_Straight", 0, y, 0)
    for x in (-120, -80, -40, 0, 40, 80, 120):
        P("Stream_Straight", x, 40, 90)
    P("Pond", -46, -30, 0)
    # path-side white rocks like the meadow reference
    for k in range(26):
        y = -84 + k * 7.2 + rng.uniform(-2, 2)
        if 26 < y < 54:
            continue
        side = 1 if k % 2 else -1
        P(rng.choice(("Rock_Meadow_A", "Rock_Meadow_B", "Rock_Meadow_C", "Rock_Meadow_B")), side * rng.uniform(6.8, 9), y, None, rng.uniform(0.7, 1.2))
    # pines and trees, kept off the path and stream
    trees = []
    for k in range(70):
        for _ in range(20):
            x, y = rng.uniform(-160, 160), rng.uniform(-60, 240)
            if abs(x) < 16 or 22 < y < 58 or math.hypot(x + 46, y + 30) < 18:
                continue
            if all(math.hypot(x - a, y - b) > 14 for a, b in trees):
                break
        trees.append((x, y))
        name = rng.choice(("PineTree_Tall", "PineTree_Tall", "PineTree_Medium", "PineTree_Medium", "PineTree_Small"))
        if y > 170:
            name = rng.choice(("PineTree_Tall", "PineTree_Snowy"))
        P(name, x, y, None, rng.uniform(0.85, 1.2))
    for (x, y) in ((-20, -60), (26, -50), (-30, 10), (34, 4)):
        P("PineTree_Young", x, y)
    # boulders, cliff, mountains behind
    for (name, x, y) in (("Boulder_Large", 48, -20), ("Boulder_Cluster", -60, 90), ("Boulder_Flat", 70, 75), ("Boulder_Tall", -35, 140),
                         ("RockPile_Scree", 90, 140), ("Rock_Meadow_Big", -22, -40), ("Rock_Meadow_Big", 25, 12), ("Boulder_Snowy", 30, 230)):
        P(name, x, y)
    for (x, y, r) in ((-110, 260, 10), (-60, 275, -5), (60, 270, 8), (120, 255, -12)):
        P("RockCliff_Snowy", x, y, r, 1.6)
    P("MountainRange_Snowy", 0, 1150, 0, 1.25)
    P("MountainPeak_Snowy", -620, 1000, 30, 1.15)
    P("MountainPeak_Snowy", 660, 1050, 200, 1.25)
    # ground cover near the camera
    for k in range(160):
        x, y = rng.uniform(-70, 70), rng.uniform(-95, 30)
        if abs(x) < 6.5 or math.hypot(x + 46, y + 30) < 15:
            continue
        P(rng.choice(("Grass_Tuft", "Grass_Tuft", "Grass_TuftTall", "Grass_Patch")), x, y, None, rng.uniform(0.9, 1.5))
    for k in range(45):
        x, y = rng.uniform(-60, 60), rng.uniform(-95, 20)
        if abs(x) < 7.5 or math.hypot(x + 46, y + 30) < 15:
            continue
        P(rng.choice(("Flower_Daisy", "Flower_Buttercup", "Flower_Tulip", "Flower_Bluebell", "FlowerPatch_Mixed")), x, y, None, rng.uniform(1.0, 1.4))
    for (name, x, y) in (("Log_Mossy", 30, -30), ("TreeStump_Mossy", -24, -14), ("TreeStump", 40, 20), ("Mushrooms", 27, -26),
                         ("Fern", -18, -8), ("Fern", 20, -64), ("Fern", -26, 16), ("Bush_Large", 52, -50), ("Bush_Berry", -36, -70),
                         ("Bush_Flowering", 38, -78), ("Reeds", -58, -24), ("Reeds", -34, -38), ("LogPile", 60, 5),
                         ("Pebbles", 9, 30), ("Pebbles", -12, 52), ("DeadShrub", 70, 110), ("Bush_Small", -14, -86), ("Grass_Dry", 16, -88)):
        P(name, x, y)
    return c
