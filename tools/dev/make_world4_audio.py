#!/usr/bin/env python3
"""Synthesises World 4's sounds into assets/audio/sfx/ (WorldPack.sounds() lists the takes).

Stdlib only, on top of make_combat_audio.py's building blocks. Takes about ten seconds.
    python3 tools/dev/make_world4_audio.py [name-prefix ...]
"""
import math
import random
import sys

from make_combat_audio import RATE, add, band, buzz, env, highpass, lowpass, modes, noise, room, thump, write


def swell(x, k=1.0):
    return [v * math.sin(math.pi * i / len(x)) ** k for i, v in enumerate(x)]


def voiced(r, sec, pitch, colour, width=2.0, breath=0.15, k=0.7):
    """A throat: a buzz following `pitch(p)`, shaped by a band following `colour(p)`."""
    out, ph = [], 0.0
    n = int(sec * RATE)
    for i in range(n):
        ph += 2 * math.pi * pitch(i / n) / RATE
        out.append(buzz(ph))
    x = band(out, colour, width)
    air = band(noise(r, sec), colour, 1.0)
    return swell([a + breath * b for a, b in zip(x, air)], k)


def crackle(r, x, count, gain):
    for _ in range(count):
        add(x, env(band(noise(r, 0.03), r.uniform(1400, 3600), 2.0), 0.001, 0.008), r.uniform(0.05, len(x) / RATE - 0.1), gain * r.uniform(0.4, 1.0))
    return x


def whoosh(r):
    n = noise(r, 0.9)
    x = band(n, lambda p: 180 + 900 * math.sin(math.pi * min(1.0, p * 1.6)), 1.1)
    x = [v * min(1.0, i / (0.06 * RATE)) * (1.0 - i / len(x)) ** 1.3 for i, v in enumerate(x)]
    add(x, thump(r, 150, 60, 0.12, 0.8), 0.02, 0.7)
    return crackle(r, x, 14, 0.8)


def hiss(r):
    x = highpass(noise(r, 0.75), 2600)
    x = [v * min(1.0, i / (0.03 * RATE)) * (1.0 - i / len(x)) ** 2.0 * (0.8 + 0.2 * math.sin(i / RATE * 150)) for i, v in enumerate(x)]
    return crackle(r, x, 5, 0.5)


def grow(r):
    """Wood under strain: slow creaks that climb, and earth moving below them."""
    sec = 1.1
    x = [v * 0.5 for v in lowpass(noise(r, sec), 260)]
    t = 0.0
    while t < sec - 0.2:
        f = 190 + 260 * t + r.uniform(-30, 30)
        add(x, env(modes(r, 0.16, [(f, 1.0, 0.05), (f * 2.3, 0.6, 0.03), (f * 3.9, 0.3, 0.02)]), 0.002, 0.06), t, r.uniform(0.5, 1.0))
        t += r.uniform(0.045, 0.1)
    return swell(x, 0.5)


def firefly(r):
    x = [0.0] * int(1.0 * RATE)
    for i, f in enumerate([1318, 1568, 1976, 2637]):
        add(x, env(modes(r, 0.6, [(f * r.uniform(0.997, 1.003), 1.0, 0.25), (f * 2.0, 0.25, 0.1)]), 0.004, 0.2), 0.07 * i, 0.6)
    return room(x, 0.4, 0.15)


def giant(r):
    """The Kapre: a very low, slow voice, more puzzled than cruel."""
    f = r.uniform(58, 64)
    return room(voiced(r, 1.3, lambda p: f * (1.0 + 0.25 * math.sin(math.pi * p)) * (1.0 + 0.03 * math.sin(60 * p)),
                       lambda p: 260 + 260 * math.sin(math.pi * p), 1.6, 0.2), 0.4, 0.15)


def puff(r):
    x = band(noise(r, 1.4), lambda p: 700 + 700 * p, 1.4)
    x = [v * (i / len(x)) ** 0.8 * min(1.0, (len(x) - i) / (0.12 * RATE)) for i, v in enumerate(x)]
    return crackle(r, x, 18, 0.7)


def cough(r):
    x = [0.0] * int(0.75 * RATE)
    for i, t in enumerate([0.0, 0.3]):
        f = r.uniform(190, 230)
        c = voiced(r, 0.2, lambda p: f * (1.15 - 0.4 * p), lambda p: 950 - 300 * p, 1.2, 0.9, 0.6)
        add(x, c, t, 1.0 - 0.25 * i)
    return x


def mask(r):
    x = [0.0] * int(0.5 * RATE)
    t = 0.0
    for _ in range(6):
        f = r.uniform(420, 760)
        add(x, env(modes(r, 0.09, [(f, 1.0, 0.03), (f * 2.7, 0.5, 0.015)]), 0.001, 0.03), t, r.uniform(0.6, 1.0))
        t += r.uniform(0.05, 0.085)
    return x


def crawler(r):
    x = band(noise(r, 0.6), lambda p: 1500 + 700 * math.sin(p * 30), 1.5)
    return swell([v * (0.5 + 0.5 * math.sin(i / RATE * 2 * math.pi * 31)) for i, v in enumerate(x)], 0.8)


def ember(r):
    f = r.uniform(620, 700)
    x = voiced(r, 0.4, lambda p: f * (1.0 + 0.5 * p + 0.05 * math.sin(90 * p)), lambda p: 1500 + 900 * p, 1.4, 0.5)
    return crackle(r, x, 7, 0.6)


def guardian(r):
    x = voiced(r, 0.95, lambda p: 82 - 22 * p, lambda p: 420 - 160 * p, 1.6, 0.35)
    add(x, grow(r), 0.0, 0.5)
    return x


SFX = {"fire_whoosh": (3, whoosh, 0.7), "fire_hiss": (3, hiss, 0.45), "root_grow": (3, grow, 0.7), "firefly": (2, firefly, 0.45),
       "kapre_voice": (2, giant, 0.85), "kapre_puff": (1, puff, 0.6), "cough": (2, cough, 0.6), "voice_mask": (2, mask, 0.6),
       "voice_crawler": (2, crawler, 0.45), "voice_ember": (2, ember, 0.45), "voice_guardian": (2, guardian, 0.75)}

if __name__ == "__main__":
    want = tuple(sys.argv[1:])
    for name, (count, make, peak) in SFX.items():
        for i in range(count):
            full = "%s_%d" % (name, i + 1)
            if not want or full.startswith(want):
                write("sfx", full, make(random.Random(full)), peak)
