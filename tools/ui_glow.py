"""Draws assets/ui/v3/glow.png: a soft white radial glow (bright core, long smooth falloff),
tinted in game; the playtime reward reveal puts it under the sunbeams (UI/DailyRewards).
Usage: python tools/ui_glow.py"""
import math
from PIL import Image

SIZE = 512


def main():
    c = (SIZE - 1) / 2
    alpha = Image.new("L", (SIZE, SIZE), 0)
    px = alpha.load()
    for y in range(SIZE):
        for x in range(SIZE):
            r = math.hypot(x - c, y - c) / c  # 0 centre .. 1 edge
            if r >= 1:
                continue
            core = max(0.0, 1 - r / 0.22) ** 1.5  # hot centre
            halo = (1 - r) ** 2.4  # long falloff, zero at the edge
            px[x, y] = int(255 * min(1.0, 0.75 * halo + 0.6 * core))
    out = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
    out.putalpha(alpha)
    out.save("assets/ui/v3/glow.png")


if __name__ == "__main__":
    main()
