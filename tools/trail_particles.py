"""Draws the particle textures for the bike trails (Config/TrailFx), all white/grey so the
ParticleEmitter's Color tints them:

  flame_4x4.png   1024 x 1024, 4x4 looping flipbook: a ragged flame tongue licking upward (the
                  jet flame; with Orientation VelocityParallel the top of the image points along
                  the particle's motion, so the tip trails away from the nozzle)
  spark.png       a thin glowing streak with a white-hot head (grinder sparks; stretched by Squash)
  glow.png        a soft round glow with a hot centre (flashes, orbs, heat)
  star.png        a fat 4-point cartoon sparkle (embers, sparkles)
  drop.png        a cartoon droplet with a highlight (water, blood, acid)
  bubble.png      a ring bubble with a highlight (acid)
  pixel.png       a glowing square (light-cycle bits)
  *_side.png      spark, drop and flame turned a quarter turn clockwise (the tip/head points right):
                  with Orientation VelocityParallel Roblox lays the image's width along the motion, so
                  these are the ones Config/TrailFx uses

Transparent pixels carry white so there are no dark fringes. Usage:
  python tools/trail_particles.py OUT_DIR
"""
import math
import sys

import numpy as np
from PIL import Image

TAU = 2 * math.pi


def save(lum, alpha, path):
    """lum, alpha: float arrays 0..1 (lum 1 = white)."""
    lum = np.clip(lum, 0, 1)
    alpha = np.clip(alpha, 0, 1)
    v = (lum * 255).astype(np.uint8)
    a = (alpha * 255).astype(np.uint8)
    # bleed: fully transparent pixels white so filtering never pulls in black
    v[a == 0] = 255
    Image.fromarray(np.dstack([v, v, v, a]), "RGBA").save(path)


def grid(n):
    c = (np.arange(n) + 0.5) / n
    return np.meshgrid(c, c)  # x right, y down, 0..1


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def loop_noise(x, y, phase, seed, octaves=5):
    """Sum of travelling waves. Time enters only as whole turns of phase, so frame 16 == frame 0."""
    rng = np.random.default_rng(seed)
    out = np.zeros_like(x)
    amp_total = 0
    for octave in range(octaves):
        for _ in range(3):
            fx = rng.uniform(1.5, 3.5) * (1.8**octave)
            fy = rng.uniform(2.0, 4.0) * (1.8**octave)
            off = rng.uniform(0, TAU)
            k = int(rng.integers(1, 3)) * (1 if octave < 3 else 2)  # whole cycles per loop
            amp = 0.55**octave
            out += amp * np.sin(TAU * (fx * x + fy * y) + off + k * phase)
            out += amp * np.sin(TAU * (-fx * 0.7 * x + fy * y) + off * 1.7 + k * phase)
            amp_total += 2 * amp
    return out / amp_total  # about -1..1


def flame_frame(n, t):
    """One frame of the flame tongue, t in 0..1 around the loop."""
    x, y = grid(n)
    up = 1 - y  # 0 at the bottom (nozzle end), 1 at the tip
    phase = TAU * t
    # licks travel toward the tip: sample noise lower down as time goes on
    warp = loop_noise(x * 0.8, y * 1.1, phase, 7, octaves=2)
    xs = x - 0.5 + 0.12 * warp * (0.15 + up)
    # body: round base low down, a long smooth taper to the tip
    half = 0.24 * np.clip(1 - up, 0, 1) ** 0.9 * smoothstep(0.0, 0.18, up) + 0.02
    body = 1 - np.abs(xs) / half
    detail = loop_noise(x * 1.1, y * 1.5, phase, 11, octaves=3)
    # long licks: the field splits into separate tongues toward the tip
    split = np.sin(TAU * (xs * 3.0) + 2.5 * warp) * smoothstep(0.35, 0.9, up)
    field = body + 0.45 * detail * (0.2 + up) + 0.25 * split - 0.3 * smoothstep(0.6, 1.0, up)
    # toon bands with soft edges: outer flame, body, hot core
    outer = smoothstep(0.0, 0.08, field)
    mid = smoothstep(0.30, 0.38, field)
    core = smoothstep(0.62, 0.70, field)
    lum = 0.55 + 0.25 * mid + 0.20 * core
    alpha = outer * (0.75 + 0.25 * mid)
    # fade the very bottom so the base melts into the nozzle glow
    alpha *= smoothstep(0.0, 0.10, up)
    return lum, alpha


def flame_sheet(path, cell=256):
    lum_sheet = np.ones((cell * 4, cell * 4))
    a_sheet = np.zeros((cell * 4, cell * 4))
    for i in range(16):
        lum, a = flame_frame(cell, i / 16)
        r, c = divmod(i, 4)
        lum_sheet[r * cell:(r + 1) * cell, c * cell:(c + 1) * cell] = lum
        a_sheet[r * cell:(r + 1) * cell, c * cell:(c + 1) * cell] = a
    save(lum_sheet, a_sheet, path)


def spark(path, n=128):
    x, y = grid(n)
    dx = np.abs(x - 0.5)
    # a streak along the image's height: bright head at the top, thin tail fading down
    along = 1 - y
    tail = smoothstep(0.02, 0.75, along)  # 0 at the bottom, 1 near the head
    head = np.exp(-(((y - 0.18) / 0.08) ** 2 + (dx / 0.10) ** 2))
    width = 0.025 + 0.05 * tail
    line = np.exp(-((dx / width) ** 2)) * tail
    halo = np.exp(-((dx / (width * 2.5)) ** 2)) * tail * 0.25
    alpha = np.clip(line + halo + head, 0, 1) * smoothstep(0.0, 0.06, y) * smoothstep(0.0, 0.06, 1 - y)
    lum = 0.8 + 0.2 * np.clip(line + head, 0, 1)
    save(lum, alpha, path)


def glow(path, n=256):
    x, y = grid(n)
    r = np.hypot(x - 0.5, y - 0.5) / 0.5
    halo = np.clip(1 - r, 0, 1) ** 2.4
    core = np.clip(1 - r / 0.25, 0, 1) ** 1.5
    save(np.ones_like(r), np.clip(0.75 * halo + 0.6 * core, 0, 1), path)


def star(path, n=256):
    x, y = grid(n)
    dx, dy = np.abs(x - 0.5) / 0.5, np.abs(y - 0.5) / 0.5
    # 4-point star: astroid-like |x|^p + |y|^p < 1 with p < 1, plus a round glow behind
    p = 0.55
    shape = dx**p + dy**p
    body = 1 - smoothstep(0.92, 1.0, shape)
    r = np.hypot(dx, dy)
    halo = np.clip(1 - r, 0, 1) ** 3 * 0.45
    centre = 1 - smoothstep(0.15, 0.35, r)
    save(0.85 + 0.15 * centre, np.clip(body + halo, 0, 1), path)


def drop(path, n=256):
    x, y = grid(n)
    # teardrop pointing up: circle at the bottom, cone to a point at the top
    cx, cy, rad = 0.5, 0.62, 0.26
    d = np.hypot(x - cx, y - cy)
    circle = d < rad
    cone_half = rad * np.clip((y - 0.12) / (cy - 0.12), 0, 1) ** 0.9
    cone = (y < cy) & (np.abs(x - cx) < cone_half)
    inside = (circle | cone).astype(float)
    # soften the edge with a small box blur
    k = 3
    pad = np.pad(inside, k, mode="edge")
    soft = sum(pad[k + i:k + i + n, k + j:k + j + n] for i in range(-k, k + 1) for j in range(-k, k + 1)) / (2 * k + 1) ** 2
    lum = 0.78 + 0.0 * x
    lum -= 0.18 * smoothstep(0.0, 0.25, (x - 0.5))  # shade the right side
    hl = np.exp(-(((x - 0.41) / 0.05) ** 2 + ((y - 0.56) / 0.09) ** 2))
    lum = np.clip(lum + hl, 0, 1)
    save(lum, soft, path)


def bubble(path, n=256):
    x, y = grid(n)
    r = np.hypot(x - 0.5, y - 0.5) / 0.42
    ring = smoothstep(0.78, 0.86, r) * (1 - smoothstep(0.96, 1.02, r))
    fill = (1 - smoothstep(0.96, 1.02, r)) * 0.28
    hl = np.exp(-(((x - 0.37) / 0.07) ** 2 + ((y - 0.35) / 0.05) ** 2))
    save(np.ones_like(r), np.clip(ring + fill + hl, 0, 1), path)


def pixel(path, n=128):
    x, y = grid(n)
    d = np.maximum(np.abs(x - 0.5), np.abs(y - 0.5)) / 0.5
    square = 1 - smoothstep(0.42, 0.48, d)
    halo = np.clip(1 - d, 0, 1) ** 2 * 0.6
    centre = 1 - smoothstep(0.2, 0.42, d)
    save(0.8 + 0.2 * centre, np.clip(square + halo, 0, 1), path)


def side(path, cells=1):
    """Turn a sprite (each cell of a flipbook) a quarter turn clockwise, so what pointed up points
    right: a VelocityParallel particle lays the image's width (X) along its velocity."""
    im = Image.open(path)
    out = Image.new("RGBA", im.size)
    w = im.size[0] // cells
    for r in range(cells):
        for c in range(cells):
            cell = im.crop((c * w, r * w, (c + 1) * w, (r + 1) * w)).rotate(-90)
            out.paste(cell, (c * w, r * w))
    out.save(path.replace(".png", "_side.png").replace("_4x4_side", "_side_4x4"))


def main(out):
    import os

    os.makedirs(out, exist_ok=True)
    flame_sheet(os.path.join(out, "flame_4x4.png"))
    spark(os.path.join(out, "spark.png"))
    glow(os.path.join(out, "glow.png"))
    star(os.path.join(out, "star.png"))
    drop(os.path.join(out, "drop.png"))
    bubble(os.path.join(out, "bubble.png"))
    pixel(os.path.join(out, "pixel.png"))
    # streak sprites used with Orientation VelocityParallel (spark, drop, flame) also come turned on their side
    side(os.path.join(out, "spark.png"))
    side(os.path.join(out, "drop.png"))
    side(os.path.join(out, "flame_4x4.png"), cells=4)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "out")
