"""Draws the playtime rewards' gift icons, assets/ui/v3/gift_<colour>.png (256 px): a chunky cartoon
present, front-on with a slight 3/4 side, thick dark navy outline, a gold ribbon band and bow,
glossy highlights.
Usage: python tools/ui_gift.py"""
from PIL import Image, ImageDraw

SS = 4  # drawn 4x and shrunk for smooth edges
SIZE = 256
INK = (24, 28, 52, 255)  # dark navy outline
GOLD = ((255, 205, 40), (255, 232, 120), (214, 150, 10))  # base, light, shade
COLOURS = {
    # name: body base, light (highlight), shade (side face / lid underside)
    "red": ((232, 52, 52), (255, 120, 110), (170, 26, 40)),
    "green": ((70, 196, 64), (140, 232, 120), (36, 140, 44)),
    "purple": ((122, 84, 232), (176, 150, 255), (82, 50, 176)),
}
LINE = 9  # outline, in 256 px units


def s(v):
    return round(v * SS)


def poly(d, pts, fill, outline=True):
    p = [(s(x), s(y)) for x, y in pts]
    if outline:
        d.line(p + [p[0], p[1]], fill=INK, width=s(LINE), joint="curve")
    d.polygon(p, fill=fill)


def outlined(d, draw_fn):
    """draw_fn(d, grow, colour): draws the shape grown by `grow`; we draw it fat in ink, then in colour"""
    draw_fn(d, LINE / 2, INK)


def gift(colour):
    base, light, shade = COLOURS[colour]
    im = Image.new("RGBA", (s(SIZE), s(SIZE)), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    # geometry (256 px space): body front, a narrow side face on the right, the lid on top
    bx0, bx1, by0, by1 = 44, 182, 120, 228  # body front
    side = 26  # side face width (3/4 view)
    rise = 14  # how far the side recedes upward
    lx0, lx1, ly0, ly1 = 34, 192, 88, 124  # lid front
    band = 26  # ribbon band width
    cx = (bx0 + bx1) / 2

    def body(d, g, c):
        d.polygon([(s(bx0 - g), s(by0 - g)), (s(bx1 + g), s(by0 - g)), (s(bx1 + g), s(by1 + g)), (s(bx0 - g), s(by1 + g))], fill=c)
        d.polygon([(s(bx1 - g), s(by0 - g)), (s(bx1 + side + g), s(by0 - rise - g)), (s(bx1 + side + g), s(by1 - rise + g)), (s(bx1 - g), s(by1 + g))], fill=c)

    def lid(d, g, c):
        d.rounded_rectangle([s(lx0 - g), s(ly0 - g), s(lx1 + g), s(ly1 + g)], radius=s(6 + g), fill=c)
        d.polygon([(s(lx1 - 4 - g), s(ly0 - g)), (s(lx1 + side + 2 + g), s(ly0 - rise - g)), (s(lx1 + side + 2 + g), s(ly1 - rise + g)), (s(lx1 - 4 - g), s(ly1 + g))], fill=c)
        # lid top (receding strip)
        d.polygon([(s(lx0 - g), s(ly0 + 2)), (s(lx0 + side - g), s(ly0 - rise - g)), (s(lx1 + side + 2 + g), s(ly0 - rise - g)), (s(lx1 + g), s(ly0 + 2))], fill=c)

    # bow: two loops and a knot, sitting on the lid
    def bow(d, g, c):
        ky = ly0 - rise / 2 - 6
        # left loop
        d.polygon([(s(cx + 6), s(ky + 6)), (s(cx - 52 - g), s(ky - 40 - g)), (s(cx - 62 - g), s(ky - 8)), (s(cx - 40 - g), s(ky + 18 + g))], fill=c)
        d.ellipse([s(cx - 66 - g), s(ky - 46 - g), s(cx - 30 + g), s(ky + 14 + g)], fill=c)
        # right loop
        d.polygon([(s(cx - 6), s(ky + 6)), (s(cx + 52 + g), s(ky - 40 - g)), (s(cx + 62 + g), s(ky - 8)), (s(cx + 40 + g), s(ky + 18 + g))], fill=c)
        d.ellipse([s(cx + 30 - g), s(ky - 46 - g), s(cx + 66 + g), s(ky + 14 + g)], fill=c)
        # tails
        d.polygon([(s(cx - 8 - g), s(ky)), (s(cx - 30 - g), s(ky + 40 + g)), (s(cx - 12), s(ky + 34 + g)), (s(cx + 2 + g), s(ky))], fill=c)
        d.polygon([(s(cx + 8 + g), s(ky)), (s(cx + 30 + g), s(ky + 40 + g)), (s(cx + 12), s(ky + 34 + g)), (s(cx - 2 - g), s(ky))], fill=c)
        d.ellipse([s(cx - 16 - g), s(ky - 14 - g), s(cx + 16 + g), s(ky + 14 + g)], fill=c)

    # drop shadow + outlines (everything fat in ink first), then the fills
    shadow = Image.new("RGBA", im.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    for f in (body, lid, bow):
        f(sd, LINE / 2, (0, 0, 0, 90))
    im.alpha_composite(shadow, (s(5), s(7)))
    for f in (body, lid, bow):
        f(d, LINE / 2, INK)

    # body: front, side (shade), ribbon band down the front and the side
    d.polygon([(s(bx0), s(by0)), (s(bx1), s(by0)), (s(bx1), s(by1)), (s(bx0), s(by1))], fill=base)
    d.polygon([(s(bx1), s(by0)), (s(bx1 + side), s(by0 - rise)), (s(bx1 + side), s(by1 - rise)), (s(bx1), s(by1))], fill=shade)
    d.rectangle([s(cx - band / 2), s(by0), s(cx + band / 2), s(by1)], fill=GOLD[0])
    d.rectangle([s(cx + band / 2 - 6), s(by0), s(cx + band / 2), s(by1)], fill=GOLD[2])
    sb = bx1 + side / 2
    d.polygon([(s(sb - 6), s(by0 - rise / 2 - 2)), (s(sb + 6), s(by0 - rise / 2 - 6)), (s(sb + 6), s(by1 - rise / 2 - 6)), (s(sb - 6), s(by1 - rise / 2 - 2))], fill=GOLD[2])
    # gloss on the body's front (top-left)
    d.rounded_rectangle([s(bx0 + 10), s(by0 + 10), s(bx0 + 22), s(by1 - 30)], radius=s(6), fill=light)
    d.ellipse([s(bx0 + 10), s(by1 - 24), s(bx0 + 22), s(by1 - 12)], fill=light)
    # shade under the lid
    d.rectangle([s(bx0), s(by0), s(bx1), s(by0 + 8)], fill=shade)
    # inner outline lines (front/side edge, band edges)
    d.line([(s(bx1), s(by0)), (s(bx1), s(by1))], fill=INK, width=s(4))
    d.line([(s(cx - band / 2), s(by0)), (s(cx - band / 2), s(by1))], fill=INK, width=s(4))
    d.line([(s(cx + band / 2), s(by0)), (s(cx + band / 2), s(by1))], fill=INK, width=s(4))

    # lid: top strip (light), front, side, band
    d.polygon([(s(lx0), s(ly0 + 2)), (s(lx0 + side), s(ly0 - rise)), (s(lx1 + side + 2), s(ly0 - rise)), (s(lx1), s(ly0 + 2))], fill=light)
    d.polygon([(s(lx1 - 4), s(ly0)), (s(lx1 + side + 2), s(ly0 - rise)), (s(lx1 + side + 2), s(ly1 - rise)), (s(lx1 - 4), s(ly1))], fill=shade)
    d.rounded_rectangle([s(lx0), s(ly0), s(lx1), s(ly1)], radius=s(6), fill=base)
    d.rectangle([s(cx - band / 2), s(ly0), s(cx + band / 2), s(ly1)], fill=GOLD[0])
    d.polygon([(s(cx - band / 2), s(ly0 + 2)), (s(cx - band / 2 + side * 0.5), s(ly0 - rise)), (s(cx + band / 2 + side * 0.5), s(ly0 - rise)), (s(cx + band / 2), s(ly0 + 2))], fill=GOLD[1])
    d.rounded_rectangle([s(lx0 + 8), s(ly0 + 6), s(cx - band / 2 - 10), s(ly0 + 14)], radius=s(4), fill=light)
    d.line([(s(lx0), s(ly0 + 1)), (s(lx1), s(ly0 + 1))], fill=INK, width=s(4))
    d.line([(s(lx1 - 4), s(ly0)), (s(lx1 - 4), s(ly1))], fill=INK, width=s(4))
    d.line([(s(cx - band / 2), s(ly0)), (s(cx - band / 2), s(ly1))], fill=INK, width=s(4))
    d.line([(s(cx + band / 2), s(ly0)), (s(cx + band / 2), s(ly1))], fill=INK, width=s(4))

    # bow fill: gold loops with a lighter inner and a shaded knot
    bow(d, 0, GOLD[0])
    ky = ly0 - rise / 2 - 6
    d.ellipse([s(cx - 56), s(ky - 36), s(cx - 38), s(ky - 4)], fill=GOLD[2])
    d.ellipse([s(cx + 38), s(ky - 36), s(cx + 56), s(ky - 4)], fill=GOLD[2])
    d.ellipse([s(cx - 60), s(ky - 42), s(cx - 48), s(ky - 30)], fill=GOLD[1])
    d.ellipse([s(cx + 44), s(ky - 42), s(cx + 56), s(ky - 30)], fill=GOLD[1])
    d.ellipse([s(cx - 16), s(ky - 14), s(cx + 16), s(ky + 14)], fill=INK)
    d.ellipse([s(cx - 12), s(ky - 10), s(cx + 12), s(ky + 10)], fill=GOLD[0])
    d.ellipse([s(cx - 8), s(ky - 8), s(cx + 1), s(ky - 1)], fill=GOLD[1])

    im = im.resize((SIZE, SIZE), Image.LANCZOS)
    im.save(f"assets/ui/v3/gift_{colour}.png")


if __name__ == "__main__":
    for c in COLOURS:
        gift(c)
