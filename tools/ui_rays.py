"""Draws assets/ui/v3/rays.png: a white sunburst (16 rays) fading out from the middle, tinted in
game (the playtime reward popup spins it behind the reward, UI/DailyRewards).
Usage: python tools/ui_rays.py"""
import math
from PIL import Image, ImageDraw, ImageFilter

SIZE, SS, RAYS = 512, 2, 16


def main():
    n = SIZE * SS
    c = n / 2
    rays = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(rays)
    for i in range(RAYS):
        a0 = (i / RAYS) * 2 * math.pi
        a1 = a0 + (2 * math.pi / RAYS) * 0.5
        r = n
        d.polygon([(c, c), (c + math.cos(a0) * r, c + math.sin(a0) * r), (c + math.cos(a1) * r, c + math.sin(a1) * r)], fill=255)
    # fade: full near the middle, gone at the edge
    fade = Image.new("L", (n, n), 0)
    fd = ImageDraw.Draw(fade)
    steps = 128
    for k in range(steps, 0, -1):
        rad = c * k / steps
        fd.ellipse([c - rad, c - rad, c + rad, c + rad], fill=int(255 * (1 - (k / steps)) ** 1.2))
    alpha = Image.composite(rays, Image.new("L", (n, n), 0), fade)
    alpha = Image.eval(alpha, lambda v: v)
    from PIL import ImageChops
    alpha = ImageChops.multiply(rays, fade)
    alpha = alpha.filter(ImageFilter.GaussianBlur(SS * 1.5)).resize((SIZE, SIZE), Image.LANCZOS)
    out = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
    out.putalpha(alpha)
    out.save("assets/ui/v3/rays.png")


if __name__ == "__main__":
    main()
