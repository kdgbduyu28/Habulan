#!/usr/bin/env python3
"""Synthesises World 3's sounds into assets/audio/sfx/ (WorldPack.sounds() lists the takes).

Stdlib only, on top of make_combat_audio.py's building blocks. Takes about ten seconds.
    python3 tools/dev/make_world3_audio.py [name-prefix ...]
"""
import math
import random
import sys

from make_combat_audio import RATE, add, blank, band, env, highpass, lowpass, modes, noise, room, thump, tone, buzz, write


def gust(r):
    n = noise(r, 1.1)
    lo, hi = r.uniform(240, 300), r.uniform(900, 1200)
    x = band(n, lambda p: lo + (hi - lo) * math.sin(math.pi * min(1.0, p * 1.15)), 1.6)
    return [v * math.sin(math.pi * i / len(x)) ** 1.4 for i, v in enumerate(x)]


def bell(r):
    f = r.uniform(410, 420)
    return room(modes(r, 2.2, [(f, 1.0, 0.9), (f * 2.0, 0.6, 0.6), (f * 2.76, 0.45, 0.35), (f * 5.4, 0.25, 0.12)]), 0.5, 0.12)


def neigh(r):
    """A horse that is not quite a horse: a falling, shaking whinny with breath over it."""
    sec = r.uniform(1.0, 1.25)
    out, ph = [], 0.0
    top = r.uniform(780, 860)
    for i in range(int(sec * RATE)):
        p = i / (sec * RATE)
        f = top * (1.0 - 0.55 * p) * (1.0 + 0.11 * math.sin(2 * math.pi * 11.0 * p * sec))
        ph += 2 * math.pi * f / RATE
        out.append(buzz(ph) * math.sin(math.pi * min(1.0, p * 1.05)) ** 0.6)
    air = band(noise(r, sec), 1500, 1.4)
    return room([a * 0.8 + 0.25 * b * (1.0 - i / len(out)) for i, (a, b) in enumerate(zip(out, air))], 0.35, 0.12)


def hoof(r):
    x = thump(r, r.uniform(320, 380), r.uniform(120, 150), 0.03, 0.8)
    add(x, env(band(noise(r, 0.05), 1900, 2.0), 0.001, 0.012), 0.0, 0.7)
    return x


def hawk(r):
    sec = 0.6
    out, ph = [], 0.0
    for i in range(int(sec * RATE)):
        p = i / (sec * RATE)
        ph += 2 * math.pi * (2700 - 1100 * p + 60 * math.sin(90 * p)) / RATE
        out.append(math.sin(ph) * math.sin(math.pi * p) ** 0.7)
    air = highpass(noise(r, sec), 2500)
    return [a + 0.18 * b * math.sin(math.pi * i / len(out)) for i, (a, b) in enumerate(zip(out, air))]


def grind(r):
    x = band(noise(r, 0.7), lambda p: 260 + 160 * math.sin(p * 40), 1.2)
    x = [v * (0.55 + 0.45 * math.sin(i / RATE * 2 * math.pi * 17)) for i, v in enumerate(x)]
    return env(x, 0.05, 0.35)


SFX = {"gust_blow": (3, gust, 0.6), "bell": (2, bell, 0.75), "neigh": (2, neigh, 0.85), "hoof": (4, hoof, 0.6),
       "voice_harrier": (2, hawk, 0.5), "voice_sentry": (2, grind, 0.75)}

if __name__ == "__main__":
    want = tuple(sys.argv[1:])
    for name, (count, make, peak) in SFX.items():
        for i in range(count):
            full = "%s_%d" % (name, i + 1)
            if not want or full.startswith(want):
                write("sfx", full, make(random.Random(full)), peak)
