# Usage: python3 tools/make_map_art.py <repo root>  (writes assets/ui/v3/menu_gold.png and icon_map.png)
# Map plate (gold recolour of the blue plate) and a folded-map icon in the v3 kit's style.
import sys
from PIL import Image, ImageDraw

repo = sys.argv[1]
v3 = repo + "/assets/ui/v3/"

# --- plate: unmix the blue trim from the dark plate and swap in gold
TRIM = (62, 110, 158)
GOLD = (232, 182, 44)
plate = Image.open(v3 + "menu_blue.png").convert("RGBA")
px = plate.load()
w, h = plate.size
for y in range(h):
    for x in range(w):
        r, g, b, a = px[x, y]
        if a == 0:
            continue
        t = ((b - r) - 15) / (96 - 15)
        if t <= 0:
            continue
        t = min(1.0, t)
        nr, ng, nb = (max(0, min(255, round(c + t * (gc - tc)))) for c, gc, tc in zip((r, g, b), GOLD, TRIM))
        px[x, y] = (nr, ng, nb, a)
plate.save(v3 + "menu_gold.png")

# --- icon: drawn at 4x, then scaled down to 128
K = 4
LIGHT = (228, 227, 223, 255)
FOLD = (196, 195, 190, 255)
DARK = (21, 24, 31, 255)
S = 6 * K  # outline half width
icon = Image.new("RGBA", (128 * K, 128 * K), (0, 0, 0, 0))
d = ImageDraw.Draw(icon)

def P(pts, dx=0, dy=0):
    return [((x + dx) * K, (y + dy) * K) for x, y in pts]

outline = [(16, 30), (48, 20), (80, 30), (112, 20), (112, 98), (80, 108), (48, 98), (16, 108)]

def silhouette(pts, color, grow):
    d.polygon(pts, fill=color)
    d.line(pts + [pts[0]], fill=color, width=2 * grow, joint="curve")
    for x, y in pts:
        d.ellipse((x - grow, y - grow, x + grow, y + grow), fill=color)

silhouette(P(outline, 3, 4), DARK, S)  # drop shadow
silhouette(P(outline), DARK, S)  # outline
left = [(16, 30), (48, 20), (48, 98), (16, 108)]
mid = [(48, 20), (80, 30), (80, 108), (48, 98)]
right = [(80, 30), (112, 20), (112, 98), (80, 108)]
d.polygon(P(left), fill=LIGHT)
d.polygon(P(mid), fill=FOLD)
d.polygon(P(right), fill=LIGHT)
for x0, y0, x1, y1 in ((48, 20, 48, 98), (80, 30, 80, 108)):
    d.line(P([(x0, y0), (x1, y1)]), fill=DARK, width=3 * K)

# dashed trail from bottom left to the X
trail = [(26, 92), (34, 80), (44, 74), (56, 76), (66, 70), (72, 58), (82, 50)]
for (x0, y0), (x1, y1) in zip(trail[::2], trail[1::2]):
    d.line(P([(x0, y0), (x1, y1)]), fill=DARK, width=5 * K)
    for x, y in ((x0, y0), (x1, y1)):
        r = 2 * K
        d.ellipse((x * K - r, y * K - r, x * K + r, y * K + r), fill=DARK)
cx, cy, a = 94, 42, 9
for (x0, y0), (x1, y1) in (((cx - a, cy - a), (cx + a, cy + a)), ((cx - a, cy + a), (cx + a, cy - a))):
    d.line(P([(x0, y0), (x1, y1)]), fill=DARK, width=6 * K)
    for x, y in ((x0, y0), (x1, y1)):
        r = 3 * K
        d.ellipse((x * K - r, y * K - r, x * K + r, y * K + r), fill=DARK)

icon = icon.resize((128, 128), Image.LANCZOS)
icon.save(v3 + "icon_map.png")
