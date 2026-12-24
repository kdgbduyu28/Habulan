#!/usr/bin/env python3
"""Synthesises World 6's sounds into assets/audio/sfx/ (WorldPack.sounds() lists the takes).

Stdlib only, on top of make_combat_audio.py's building blocks. Takes about ten seconds.
    python3 tools/dev/make_world6_audio.py [name-prefix ...]
"""
import math
import random
import sys

from make_combat_audio import RATE, add, band, env, highpass, modes, noise, room, thump, buzz, write


def glide(sec, freq, wave=math.sin, shape=lambda p: math.sin(math.pi * p) ** 0.7):
    """A note whose pitch follows freq(p) and loudness shape(p), p from 0 to 1."""
    out, ph, n = [], 0.0, int(sec * RATE)
    for i in range(n):
        p = i / n
        ph += 2 * math.pi * freq(p) / RATE
        out.append(wave(ph) * shape(p))
    return out


def dark_burst(r):
    x = thump(r, r.uniform(170, 200), 42, 0.16, 1.0)
    add(x, env(band(noise(r, 0.5), lambda p: 1500 - 1200 * p, 1.3), 0.002, 0.16), 0.0, 0.8)
    add(x, glide(0.4, lambda p: 330 - 210 * p, buzz, lambda p: (1 - p) ** 2), 0.0, 0.25)
    return room(x, 0.3, 0.14)


def lava_hiss(r):
    x = env(highpass(noise(r, 0.7), 2200), 0.004, 0.22)
    for _ in range(4):
        add(x, thump(r, r.uniform(240, 420), r.uniform(90, 130), 0.03, 0.4), r.uniform(0.02, 0.4), 0.6)
    return x


def heart_hit(r):
    x = thump(r, r.uniform(120, 140), 58, 0.09, 1.0)
    add(x, env(band(noise(r, 0.14), 520, 1.4), 0.002, 0.04), 0.0, 0.9)
    return x


def wither(r):
    x = band(noise(r, 0.9), lambda p: 2100 * (1 - p) + 180, 1.6)
    x = [v * (1 - i / len(x)) ** 1.3 * (0.6 + 0.4 * math.sin(i / RATE * 2 * math.pi * 23)) for i, v in enumerate(x)]
    add(x, glide(0.8, lambda p: 440 - 260 * p), 0.0, 0.3)
    return room(x, 0.35, 0.1)


def seal_wake(r):
    x = modes(r, 1.5, [(146.8, 1.0, 0.8), (220.0, 0.7, 0.6), (311.1, 0.5, 0.5)])
    add(x, glide(0.9, lambda p: 90 + 160 * p, buzz, lambda p: p * (1 - p) * 3), 0.0, 0.3)
    return room(x, 0.45, 0.14)


def seal_hit(r):
    f = r.uniform(515, 530)
    return room(modes(r, 0.6, [(f, 1.0, 0.18), (f * 2.41, 0.5, 0.1), (f * 3.9, 0.25, 0.05)]), 0.25, 0.08)


def seal_break(r):
    x = thump(r, 210, 48, 0.2, 1.0)
    for _ in range(9):
        f = r.uniform(900, 3400)
        add(x, modes(r, 0.5, [(f, 1.0, 0.09), (f * 1.52, 0.5, 0.05)]), r.uniform(0.0, 0.32), r.uniform(0.2, 0.45))
    add(x, modes(r, 1.8, [(293.7, 1.0, 0.8), (440.0, 0.8, 0.7), (587.3, 0.6, 0.6)]), 0.16, 0.5)
    return room(x, 0.5, 0.15)


def arrow(r):
    x = env(band(noise(r, 0.3), lambda p: 3600 - 2400 * p, 2.2), 0.004, 0.08)
    add(x, glide(0.1, lambda p: 190 - 60 * p, buzz, lambda p: (1 - p) ** 2), 0.0, 0.5)
    return x


def shield(r):
    f = r.uniform(300, 345)
    x = modes(r, 0.5, [(f, 1.0, 0.11), (f * 1.87, 0.7, 0.08), (f * 3.3, 0.5, 0.04)])
    add(x, env(band(noise(r, 0.05), 2600, 1.6), 0.001, 0.012), 0.0, 0.8)
    return x


def corrupt(r):
    top = r.uniform(250, 300)
    x = glide(0.5, lambda p: top * (1 - 0.35 * p) * (1 + 0.2 * math.sin(p * 60)), buzz)
    add(x, band(noise(r, 0.5), 900, 1.4), 0.0, 0.5)
    return x


def void(r):
    sec, f = 0.7, r.uniform(410, 450)
    x = glide(sec, lambda p: f + 170 * p * p)
    add(x, glide(sec, lambda p: f * 1.06 + 170 * p * p), 0.0, 0.8)
    add(x, highpass(noise(r, sec), 3000), 0.0, 0.08)
    return room(x, 0.4, 0.12)


def guard(r):
    f = r.uniform(92, 108)
    x = band(glide(0.45, lambda p: f * (1 - 0.2 * p), buzz), 420, 1.0)
    add(x, modes(r, 0.4, [(690, 0.5, 0.06), (1130, 0.4, 0.04)]), 0.0, 0.5)
    return room(x, 0.4, 0.06)


def king(r):
    """A low voice with the same word said a little late behind it: he is never quite where he is."""
    f, sec = r.uniform(74, 82), 0.95
    x = glide(sec, lambda p: f * (1 + 0.25 * math.sin(math.pi * p)), buzz)
    x = band(x, lambda p: 380 + 320 * math.sin(p * 9), 1.1)
    out = list(x) + [0.0] * int(0.16 * RATE)
    add(out, x, 0.13, 0.55)
    add(out, band(noise(r, sec), 1400, 1.2), 0.0, 0.12)
    return room(out, 0.5, 0.15)


SFX = {"dark_burst": (3, dark_burst, 0.8), "lava_hiss": (2, lava_hiss, 0.7), "heart_hit": (2, heart_hit, 0.8), "wither": (2, wither, 0.6),
       "seal_wake": (1, seal_wake, 0.75), "seal_hit": (2, seal_hit, 0.65), "seal_break": (2, seal_break, 0.85), "arrow": (3, arrow, 0.6),
       "shield": (3, shield, 0.65), "voice_corrupt": (2, corrupt, 0.6), "voice_void": (2, void, 0.5), "voice_guard": (2, guard, 0.7),
       "voice_hari": (2, king, 0.85)}

if __name__ == "__main__":
    want = tuple(sys.argv[1:])
    for name, (count, make, peak) in SFX.items():
        for i in range(count):
            full = "%s_%d" % (name, i + 1)
            if not want or full.startswith(want):
                write("sfx", full, make(random.Random(full)), peak)
