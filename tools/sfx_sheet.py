#!/usr/bin/env python3
"""
sfx_sheet.py - pack many short sounds into one audio "sheet" for Roblox.

Roblox limits how many audio files you can upload a month, so instead of one upload per
clip, clips are laid end to end (with a gap of silence) in one .ogg. The game plays a
clip with Sound.PlaybackRegion (and LoopRegion for loops) using the offsets this writes.

Usage:  python3 sfx_sheet.py spec.json outdir
spec.json:
{
  "sheet": "sfx_bike",                       # output name
  "mono": true, "gap": 0.3, "peak_db": -1,   # optional
  "clips": [
    {"name": "land_1", "file": "/path/clip.ogg"},                              # a whole file
    {"name": "takeoff_1", "src": "/path/rec.mp4", "start": 6.82, "end": 7.12,  # a stretch
     "fade_out": 0.08},
    {"name": "tick_a", "src": "/path/rec.mp4", "start": 106.0, "end": 107.9,   # seamless loop
     "loop": true, "crossfade": 0.15}
  ]
}
Writes outdir/<sheet>.ogg and outdir/<sheet>.json ({name: [start, end, loop]}), and prints
a Luau table of the same.
"""
import json, subprocess, sys
from pathlib import Path
import numpy as np

SR = 44100


def decode(path, start=None, end=None, mono=True):
    cmd = ["ffmpeg", "-v", "error"]
    if start is not None:
        cmd += ["-ss", f"{start:.4f}"]
    if end is not None:
        cmd += ["-t", f"{end - (start or 0):.4f}"]
    cmd += ["-i", str(path), "-vn", "-ac", "1" if mono else "2", "-ar", str(SR), "-f", "f32le", "-"]
    raw = subprocess.run(cmd, capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).copy()


def fade(x, fin, fout):
    n_in, n_out = int(fin * SR), int(fout * SR)
    if n_in:
        x[:n_in] *= np.linspace(0, 1, n_in)
    if n_out:
        x[-n_out:] *= np.linspace(1, 0, n_out) ** 2
    return x


def seamless(x, crossfade):
    """Blend the tail into the head so the clip loops with no click."""
    n = int(crossfade * SR)
    body, tail = x[:-n], x[-n:]
    t = np.linspace(0, 1, n)
    body[:n] = body[:n] * np.sqrt(t) + tail * np.sqrt(1 - t)
    return body


def build(spec, outdir):
    gap = spec.get("gap", 0.3)
    peak = 10 ** (spec.get("peak_db", -1) / 20)
    parts, table, pos = [np.zeros(int(0.05 * SR), np.float32)], {}, 0.05
    for c in spec["clips"]:
        if "file" in c:
            x = decode(c["file"])
        else:
            extra = c.get("crossfade", 0) if c.get("loop") else 0
            x = decode(c["src"], c["start"], c["end"] + extra)
        if c.get("loop"):
            x = seamless(x, c.get("crossfade", 0.15))
        else:
            x = fade(x, c.get("fade_in", 0.003), c.get("fade_out", 0.02))
        if c.get("normalize", True):
            x = x * (peak / max(1e-6, np.abs(x).max()))
        x = x * (10 ** (c.get("gain_db", 0) / 20))
        start = pos
        parts.append(x.astype(np.float32))
        pos += len(x) / SR
        table[c["name"]] = [round(start, 4), round(pos, 4), bool(c.get("loop"))]
        parts.append(np.zeros(int(gap * SR), np.float32))
        pos += gap
    audio = np.concatenate(parts)
    outdir = Path(outdir)
    outdir.mkdir(parents=True, exist_ok=True)
    ogg = outdir / f"{spec['sheet']}.ogg"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "6", str(ogg)], input=audio.tobytes(), check=True)
    (outdir / f"{spec['sheet']}.json").write_text(json.dumps(table, indent=1))
    print(f"-- {spec['sheet']}.ogg, {pos:.2f} s, {len(table)} clips")
    for name, (s, e, loop) in table.items():
        print(f'\t{name} = {{ {s}, {e}{", loop = true" if loop else ""} }},')
    return ogg, table


if __name__ == "__main__":
    build(json.load(open(sys.argv[1])), sys.argv[2])
