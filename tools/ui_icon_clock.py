"""Draws assets/ui/v3/icon_clock.png in the v3 menu kit's icon style (128 px, warm-white fill,
5 px near-black outline, a 4 px drop shadow down and right), for the playtime rewards button.
Usage: python tools/ui_icon_clock.py"""
import math
from PIL import Image, ImageDraw

SS = 4  # drawn 4x and shrunk for smooth edges
SIZE = 128
INK = (21, 24, 31, 255)
FILL = (228, 227, 223, 255)


def s(v):
    return v * SS


def main():
    im = Image.new("RGBA", (s(SIZE), s(SIZE)), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy, r = 62, 62, 46
    # drop shadow, then outline, then face
    d.ellipse([s(cx - r + 4), s(cy - r + 5), s(cx + r + 4), s(cy + r + 5)], fill=INK)
    d.ellipse([s(cx - r), s(cy - r), s(cx + r), s(cy + r)], fill=INK)
    ri = r - 6
    d.ellipse([s(cx - ri), s(cy - ri), s(cx + ri), s(cy + ri)], fill=FILL)
    # hour ticks (long at 12/3/6/9)
    for i in range(12):
        a = math.radians(i * 30)
        outer = ri - 4
        inner = ri - (12 if i % 3 == 0 else 8)
        w = 5 if i % 3 == 0 else 3
        d.line([s(cx + math.sin(a) * inner), s(cy - math.cos(a) * inner), s(cx + math.sin(a) * outer), s(cy - math.cos(a) * outer)], fill=INK, width=s(w))
    # hands: minute to 12, hour to about 4
    def hand(angle, length, width):
        a = math.radians(angle)
        ex, ey = cx + math.sin(a) * length, cy - math.cos(a) * length
        d.line([s(cx), s(cy), s(ex), s(ey)], fill=INK, width=s(width))
        d.ellipse([s(ex - width / 2), s(ey - width / 2), s(ex + width / 2), s(ey + width / 2)], fill=INK)
    hand(0, 26, 7)
    hand(120, 18, 7)
    d.ellipse([s(cx - 6), s(cy - 6), s(cx + 6), s(cy + 6)], fill=INK)
    im = im.resize((SIZE, SIZE), Image.LANCZOS)
    im.save("assets/ui/v3/icon_clock.png")


if __name__ == "__main__":
    main()
