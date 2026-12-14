#!/usr/bin/env python3
"""
sfx_synth.py - sounds made from scratch (no recording) for Ragdoll Biker.

  bass_impact_1..4  a deep sub thump for every hit (falling sine + punch + rumble)
  coins_1..3        a handful of coins dropping onto a pile (cash out)
  magic_receipt     a rising bell arpeggio with sparkles (the payout receipt pops up)
  magic_offer       a shimmer riser into a bright chord (the offer menu pops up)
  trick_landed      a bright metallic 'ting' with a shimmering ring (every trick that scores)
  scratch_flick, scratch_dragback, scratch_tear
                    one short DJ scratch each (the trick bucket thrown away; one is picked at random)

Usage:  python3 sfx_synth.py outdir
        python3 sfx_synth.py muffle in.ogg out.wav [cutoff_hz]   (a recording, low-passed and
        given a little room, as if heard through a wall: the slow-motion hit)
Writes outdir/<name>.wav (44.1 kHz mono, peak -1 dBFS) and outdir/sfx_gen.json, a sheet spec for
sfx_sheet.py:  python3 sfx_sheet.py outdir/sfx_gen.json sheets/
Needs numpy and scipy. Every sound is seeded, so a rerun gives the same files.
"""
import json, subprocess, sys, wave
from pathlib import Path
import numpy as np
from scipy import signal

SR = 44100
TAU = 2 * np.pi


def axis(seconds):
    return np.arange(int(seconds * SR)) / SR


def env(t, decay, attack=0.002):
    rise = np.clip(t / attack, 0, 1) if attack > 0 else 1
    return rise * np.exp(-t / decay)


def filt(x, kind, hz, order=2):
    return signal.sosfilt(signal.butter(order, hz, kind, fs=SR, output="sos"), x)


def peak(x, db=-1.0):
    return x * (10 ** (db / 20) / max(1e-9, np.abs(x).max()))


def fade_out(x, seconds=0.03):
    n = int(seconds * SR)
    x[-n:] *= np.linspace(1, 0, n) ** 2
    return x


def place(out, x, at):
    i = int(at * SR)
    n = min(len(x), len(out) - i)
    out[i:i + n] += x[:n]


def reverb(x, rng, length=1.4, decay=0.35, wet=0.3):
    """A small room: convolve with a burst of decaying, darkened noise."""
    t = axis(length)
    ir = filt(rng.standard_normal(len(t)), "low", 7000) * np.exp(-t / decay)
    tail = signal.fftconvolve(x, ir)[:len(x)]
    tail *= np.sqrt(np.mean(x ** 2) / max(1e-12, np.mean(tail ** 2)))
    return x + wet * tail


# --- bass impact -------------------------------------------------------------------------------
def bass_impact(seed, f0, f1, drop, decay, length, drive, punch, rumble):
    """A sine that falls from f0 to f1 Hz (the 'boom'), its octave for small speakers, a short
    low-passed noise punch for the attack and a sub rumble tail; soft-clipped for weight."""
    rng = np.random.default_rng(seed)
    t = axis(length)
    freq = f1 + (f0 - f1) * np.exp(-t / drop)
    phase = TAU * np.cumsum(freq) / SR
    sub = np.sin(phase) * env(t, decay, 0.0015)
    octave = 0.35 * np.sin(2 * phase + 0.4) * env(t, decay * 0.35, 0.001)
    hit = filt(rng.standard_normal(len(t)), "low", 2200) * env(t, 0.012, 0.0005)
    tail = filt(rng.standard_normal(len(t)), "low", 160, 4)
    tail *= env(t, decay * 1.6, 0.01) / max(1e-9, np.abs(tail).max())
    x = sub + octave + punch * hit / max(1e-9, np.abs(hit).max()) + rumble * tail
    x = np.tanh(drive * x / np.abs(x).max()) / np.tanh(drive)
    x *= np.exp(-np.maximum(t - decay, 0) / decay)  # clipping props the tail up: let it die away
    x = filt(x, "high", 28)
    return peak(fade_out(x, 0.08))


# --- coins -------------------------------------------------------------------------------------
COIN_MODES = [1.0, 1.47, 2.09, 2.56, 3.18, 3.87]  # rough ring modes of a small metal disc


def clink(rng, base, length=0.45):
    t = axis(length)
    x = np.zeros(len(t))
    for i, ratio in enumerate(COIN_MODES):
        f = base * ratio * (1 + rng.uniform(-0.02, 0.02))
        if f > 11000:
            continue
        ring = rng.uniform(0.07, 0.2) / (1 + 0.45 * i)
        x += (0.8 ** i) * rng.uniform(0.6, 1.0) * np.sin(TAU * f * t + rng.uniform(0, TAU)) * np.exp(-t / ring)
    tick = filt(rng.standard_normal(len(t)), "high", 3000) * env(t, 0.0025, 0.0002)
    return x / max(1e-9, np.abs(x).max()) + 0.45 * tick / max(1e-9, np.abs(tick).max())


def coins(seed, count, span):
    """A handful of coins onto a pile: one strong first hit, then clinks that thin out and fade."""
    rng = np.random.default_rng(seed)
    out = np.zeros(int((span + 0.55) * SR))
    times = np.sort(np.concatenate([[0.0], span * rng.beta(1.2, 2.6, count - 1)])) + 0.01
    for i, at in enumerate(times):
        loud = 1.0 if i == 0 else rng.uniform(0.25, 0.8) * np.exp(-at / 0.55)
        place(out, loud * clink(rng, rng.uniform(1500, 2900)), at)
        if rng.random() < 0.35:  # two coins touching: a tiny, higher chink right after
            place(out, 0.3 * loud * clink(rng, rng.uniform(3500, 5000), 0.12), at + rng.uniform(0.008, 0.03))
    out = filt(filt(out, "high", 400), "low", 9000)
    return peak(fade_out(reverb(out, rng, 0.6, 0.12, 0.15)))


# --- magical UI --------------------------------------------------------------------------------
def bell(t, f, decay, bright=0.8):
    """Glassy bell: an FM sine whose shimmer fades fast, plus two inharmonic partials."""
    fm = bright * np.sin(TAU * f * t) * np.exp(-t / 0.12)
    x = np.sin(TAU * f * t + fm)
    for ratio, loud, ring in [(2.76, 0.3, 0.4), (5.4, 0.15, 0.2)]:
        if f * ratio < 9000:
            x += loud * np.sin(TAU * f * ratio * t) * np.exp(-t / (decay * ring))
    return fade_out(x * env(t, decay, 0.003), 0.3)  # no click where the note is cut off


def sparkles(rng, out, start, end, count, low=4000, high=8500, loud=0.12):
    for _ in range(count):
        at = start + (end - start) * rng.random() ** 1.6  # thicker at the start
        t = axis(0.12)
        g = np.sin(TAU * rng.uniform(low, high) * t) * env(t, rng.uniform(0.015, 0.045), 0.001)
        place(out, loud * rng.uniform(0.4, 1.0) * g, at)


def magic_receipt(seed=31):
    """Up an E major pentatonic arpeggio over a soft chord, with sparkles and a little room."""
    rng = np.random.default_rng(seed)
    out = np.zeros(int(2.0 * SR))
    t = axis(1.6)
    for i, f in enumerate([1318.5, 1661.2, 1975.5, 2217.5, 2637.0]):  # E6 G#6 B6 C#7 E7
        place(out, (0.55 + 0.1 * i) * bell(t, f, 0.45), 0.02 + 0.055 * i)
    pad = np.zeros(len(t))
    for f in [659.3, 830.6, 987.8]:  # E5 G#5 B5, each a slightly detuned pair
        pad += np.sin(TAU * f * t) + np.sin(TAU * f * 1.004 * t)
    place(out, 0.12 * fade_out(pad * env(t, 0.6, 0.06), 0.3), 0.0)
    sparkles(rng, out, 0.05, 1.1, 34)
    return peak(fade_out(filt(reverb(out, rng), "low", 11000)))


def magic_offer(seed=47):
    """A shimmering riser (noise and glints sweeping up) into a strummed A major bloom."""
    rng = np.random.default_rng(seed)
    rise = 0.32
    out = np.zeros(int(2.0 * SR))
    t = axis(rise + 0.1)
    swell = np.clip(t / rise, 0, 1) ** 2 * np.where(t < rise, 1, np.exp(-(t - rise) / 0.03))
    place(out, 0.1 * filt(rng.standard_normal(len(t)), "band", [2000, 7000]) * swell, 0.0)
    for _ in range(26):  # glints climbing about two octaves
        at = rise * rng.random()
        g_t = axis(0.08)
        f = 1400 * 2 ** (2.2 * at / rise) * rng.uniform(0.9, 1.1)
        place(out, 0.18 * (0.3 + at / rise) * np.sin(TAU * f * g_t) * env(g_t, 0.03, 0.001), at)
    t = axis(1.5)
    for i, f in enumerate([1760.0, 2217.5, 2637.0, 3520.0]):  # A6 C#7 E7 A7
        place(out, 0.6 * bell(t, f, 0.6, 1.1), rise + 0.02 * i)
    place(out, 0.35 * np.sin(TAU * 220 * t) * env(t, 0.18, 0.004), rise)  # soft body under the pop
    sparkles(rng, out, rise, rise + 1.0, 30, 5000, 9000, 0.1)
    return peak(fade_out(filt(reverb(out, rng), "low", 11000)))


# --- trick reward ------------------------------------------------------------------------------
# A small struck piece of metal: partials as ratios of the lowest ring, (ratio, level, decay s).
TING_RING = [(1.0, 0.5, 0.28), (1.49, 0.35, 0.22), (2.38, 0.3, 0.24), (2.405, 0.28, 0.24), (3.06, 0.2, 0.18)]
TING_TAP = [(0.74, 0.6, 0.03), (1.21, 0.8, 0.035), (1.33, 0.7, 0.03), (1.86, 0.6, 0.025),
            (2.05, 0.5, 0.025), (3.4, 0.4, 0.02)]


def trick_landed(seed=73, base=2900.0):
    """A bright metallic 'ting' for every trick that scores: a click, a hiss of noise and a cluster
    of short, clashing partials for the strike, then a thin ring (two partials a few Hz apart, so
    it shimmers) that dies away over about a second. Loud only for the first 0.1 s, so it can fire
    on every trick without piling up."""
    rng = np.random.default_rng(seed)
    t = axis(1.3)
    x = np.zeros(len(t))
    for ratio, loud, decay in TING_RING + TING_TAP:
        f = base * ratio * (1 + rng.uniform(-0.003, 0.003))
        if f < 14000:
            x += loud * np.sin(TAU * f * t + rng.uniform(0, TAU)) * env(t, decay, 0.0008)
    # the strike: a bright 'tsh' of noise (2-10 kHz) that smears the attack, plus a hard click
    tsh = filt(rng.standard_normal(len(t)), "band", [2000, 10000]) * env(t, 0.025, 0.001)
    click = filt(rng.standard_normal(len(t)), "high", 2500) * env(t, 0.004, 0.0002)
    x = x / np.abs(x).max() + 0.8 * tsh / max(1e-9, np.abs(tsh).max()) + 0.5 * click / max(1e-9, np.abs(click).max())
    x = reverb(x, rng, 0.5, 0.1, 0.12)
    x = filt(filt(x, "high", 900), "low", 13000)
    return peak(fade_out(x, 0.15))


def ahh(seed, seconds=1.6, f0=165.0):
    """The scratch record's sample, a sung 'ahh': a sawtooth with a little drift and vibrato through
    ah formants, plus breath."""
    rng = np.random.default_rng(seed)
    t = axis(seconds)
    drift = np.cumsum(rng.standard_normal(len(t))) / SR * 3
    f = f0 * (1 + 0.012 * np.sin(TAU * 5.3 * t) + 0.02 * drift)
    saw = 2 * ((np.cumsum(f) / SR) % 1) - 1
    x = np.zeros(len(t))
    for fc, q, g in ((750, 6, 1.0), (1150, 8, 0.7), (2500, 10, 0.35), (3400, 12, 0.18)):
        b, a = signal.iirpeak(fc, q, fs=SR)
        x += g * signal.lfilter(b, a, saw)
    breath = filt(rng.standard_normal(len(t)), "band", [1500, 6000]) * 0.06
    return x / np.abs(x).max() + breath


def hand_speed(n, rate, strokes):
    """The record's speed (x normal) under the hand, from (seconds, peak speed, skew) strokes laid end
    to end: each rises from 0 to its peak and back; skew < 0.5 peaks early (a flick), > 0.5 late
    (a drag). Negative speeds run the record backwards."""
    v = np.zeros(n)
    i = 0
    for seconds, speed, skew in strokes:
        m = int(seconds * rate)
        u = np.linspace(0, 1, m, endpoint=False)
        hump = np.where(u < skew, np.sin(0.5 * np.pi * u / skew), np.cos(0.5 * np.pi * (u - skew) / (1 - skew)))
        v[i:i + m] = speed * np.clip(hump, 0, 1) ** 1.3
        i += m
    return v[:n]


SCRATCH_OVERSAMPLE = 4  # the playhead is read at 4x and decimated, so fast strokes don't alias


def scratch(seed, strokes, start=0.45, hiss=0.05, room=0.12):
    """One short DJ scratch: the 'ahh' record read at a playhead the hand speeds up, stops and runs
    backwards (hand_speed), so pitch and vowel slide with it; surface hiss that brightens with speed;
    silent while the record is stopped. start = where on the record (seconds) the hand starts."""
    rng = np.random.default_rng(seed)
    src = ahh(seed)
    rate = SR * SCRATCH_OVERSAMPLE
    n = int((sum(s[0] for s in strokes) + 0.05) * rate)
    v = hand_speed(n, rate, strokes)
    wobble = signal.sosfilt(signal.butter(2, 30, "low", fs=rate, output="sos"), rng.standard_normal(n))
    v *= 1 + 0.08 * wobble / 0.3  # a hand isn't a motor
    pos = np.clip(start * SR + np.cumsum(v) / SCRATCH_OVERSAMPLE, 0, len(src) - 2)  # in source samples
    y = np.interp(pos, np.arange(len(src)), src)
    speed = np.abs(v)
    surface = signal.sosfilt(signal.butter(2, [2500, 9000], "band", fs=rate, output="sos"), rng.standard_normal(n))
    y += hiss * surface * np.clip(speed / 2, 0, 1)
    y *= np.clip(speed / 0.35, 0, 1) ** 0.7
    y = signal.decimate(y, SCRATCH_OVERSAMPLE, ftype="fir")
    y = filt(filt(y, "high", 120), "low", 12000)
    y = reverb(y, rng, 0.35, 0.06, room)
    return peak(fade_out(y, 0.02))


def muffle(path, cutoff=420.0):
    """Low-pass a recording hard (24 dB/oct at cutoff Hz), keep a trace of the mids so the hit
    still reads, and add a dark room tail; as if heard underwater or through a wall."""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-vn", "-ac", "1", "-ar", str(SR),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, dtype=np.float32).astype(np.float64)
    low = filt(x, "low", cutoff, 4)
    mids = filt(filt(x, "band", [cutoff, cutoff * 4], 2), "low", cutoff * 4, 2)
    y = low + 0.12 * mids
    y = reverb(y, np.random.default_rng(5), 1.8, 0.5, 0.25)
    y = filt(y, "high", 25)
    return peak(fade_out(y, 0.4))


SOUNDS = {
    "bass_impact_1": lambda: bass_impact(1, 140, 42, 0.04, 0.24, 1.0, 1.6, 0.35, 0.12),
    "bass_impact_2": lambda: bass_impact(2, 120, 38, 0.05, 0.3, 1.2, 1.8, 0.25, 0.15),
    "bass_impact_3": lambda: bass_impact(3, 160, 46, 0.03, 0.2, 0.9, 1.4, 0.45, 0.1),
    "bass_impact_4": lambda: bass_impact(4, 110, 36, 0.06, 0.36, 1.4, 2.0, 0.3, 0.18),
    "coins_1": lambda: coins(11, 14, 0.7),
    "coins_2": lambda: coins(12, 18, 0.85),
    "coins_3": lambda: coins(13, 11, 0.6),
    "magic_receipt": magic_receipt,
    "magic_offer": magic_offer,
    "trick_landed": trick_landed,
    # a quick flick forward and a slightly longer drag back: 'wik-wuhh'
    "scratch_flick": lambda: scratch(3, [(0.11, 2.8, 0.35), (0.015, 0, 0.5), (0.16, -2.3, 0.6)]),
    # one drag back that slows to a stop, like the record pulled out from under the music
    "scratch_dragback": lambda: scratch(5, [(0.05, 0.9, 0.5), (0.24, -3.2, 0.25)], start=0.8),
    # an uneven double push forward (a 'tear'), then one long pull back: 'wi-wik-wuhhh'
    "scratch_tear": lambda: scratch(8, [(0.06, 2.2, 0.4), (0.05, 3.0, 0.45), (0.02, 0, 0.5), (0.2, -2.6, 0.7)]),
}


def write_wav(path, x):
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    if sys.argv[1] == "muffle":
        write_wav(sys.argv[3], muffle(sys.argv[2], float(sys.argv[4]) if len(sys.argv) > 4 else 420.0))
        sys.exit()
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    clips = []
    for name, make in SOUNDS.items():
        x = make()
        write_wav(out / f"{name}.wav", x)
        clips.append({"name": name, "file": str(out / f"{name}.wav"), "fade_out": 0.01})
        print(f"{name}: {len(x) / SR:.2f} s")
    spec = {"sheet": "sfx_gen", "gap": 0.3, "peak_db": -1, "clips": clips}
    (out / "sfx_gen.json").write_text(json.dumps(spec, indent=1))
