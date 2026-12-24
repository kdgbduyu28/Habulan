#!/usr/bin/env python3
"""Synthesises World 5's sounds into assets/audio/sfx/ (WorldPack.sounds() lists the takes).

Stdlib only, on top of make_combat_audio.py's building blocks. Takes about ten seconds.
    python3 tools/dev/make_world5_audio.py [name-prefix ...]
"""
import math
import random
import sys

from make_combat_audio import RATE, add, blank, band, env, highpass, lowpass, modes, noise, room, thump, tone, write


def swell(x, power=1.3, peak=0.5):
    """Rises to `peak` (0..1 of its length) and falls away again."""
    n = len(x)
    return [v * (min(1.0, i / (peak * n)) * min(1.0, (n - i) / ((1 - peak) * n))) ** power for i, v in enumerate(x)]


def echo_bell(r):
    f = r.uniform(520, 530)
    x = modes(r, 2.4, [(f, 1.0, 1.0), (f * 2.0, 0.5, 0.7), (f * 2.4, 0.35, 0.5), (f * 3.0, 0.3, 0.4), (f * 4.5, 0.15, 0.15)])
    out = blank(2.4)
    for k, g in enumerate((1.0, 0.4, 0.18)):  # its own echo, twice
        add(out, x[: int((2.3 - 0.38 * k) * RATE)], 0.38 * k, g)
    return room(out, 0.4, 0.15)


def bell_dull(r):
    return modes(r, 0.6, [(233, 1.0, 0.12), (371, 0.6, 0.08), (640, 0.4, 0.05)])


def drain(r):
    sec = 2.4
    x = band(noise(r, sec), lambda p: 900 - 640 * p + 60 * math.sin(p * 70), 1.4)
    out = swell(x, 1.1, 0.15)
    for i in range(16):  # the last of it gulps
        at = 0.9 + 0.09 * i + r.uniform(0, 0.03)
        add(out, tone(0.09, lambda p, b=r.uniform(170, 330): b * (1 + 0.8 * p), 0.01, 0.035), at, 0.5)
    return room(out[: int(sec * RATE)], 0.4, 0.15)


def splash(r):
    x = env(band(noise(r, 0.7), lambda p: 2200 - 1500 * p, 0.9), 0.004, 0.16)
    add(x, thump(r, 210, 80, 0.05, 0.1), 0.0, 0.6)
    for _ in range(7):
        add(x, tone(0.05, r.uniform(500, 1300), 0.004, 0.014), r.uniform(0.12, 0.55), 0.18)
    return x


def mirror(r):
    out = blank(1.3)
    base = r.uniform(1180, 1230)
    for i, m in enumerate((1.0, 1.26, 1.5, 2.0, 2.52)):
        add(out, modes(r, 0.7, [(base * m, 1.0, 0.25), (base * m * 2.76, 0.25, 0.08)]), 0.06 * i, 0.5)
    return room(out, 0.4, 0.2)


def spirit_burst(r):
    x = env(band(noise(r, 0.6), lambda p: 500 + 1900 * p, 1.6), 0.03, 0.15)
    add(x, tone(0.5, lambda p: 330 + 420 * p, 0.02, 0.14), 0.0, 0.5)
    return room(x, 0.35, 0.15)


def wave_rise(r):
    return swell(band(noise(r, 1.7), lambda p: 160 + 420 * p, 0.9), 1.5, 0.85)


def wave_break(r):
    x = swell(band(noise(r, 1.9), lambda p: 700 - 380 * p, 0.7), 1.0, 0.12)
    y = swell(highpass(noise(r, 1.9), 2600), 1.2, 0.2)
    return [a + 0.22 * b for a, b in zip(x, y)]


def voice_drowned(r):
    """A groan with water in it."""
    sec, ph, out = 0.75, 0.0, []
    f0 = r.uniform(88, 104)
    for i in range(int(sec * RATE)):
        p = i / (sec * RATE)
        ph += 2 * math.pi * f0 * (1.15 - 0.3 * p) / RATE
        wob = 0.6 + 0.4 * math.sin(2 * math.pi * (9 + 6 * p) * p * sec)
        out.append((math.sin(ph) + 0.5 * math.sin(2 * ph) + 0.3 * math.sin(3.01 * ph)) * wob * math.sin(math.pi * p) ** 0.6)
    for _ in range(6):
        add(out, tone(0.07, lambda p, b=r.uniform(240, 420): b * (1 + 0.7 * p), 0.01, 0.025), r.uniform(0.05, 0.6), 0.6)
    return lowpass(out, 1500)


def hum(r, notes, each):
    """A voice humming, breathy and far away."""
    sec = each * len(notes)
    out, ph = [], 0.0
    n = int(sec * RATE)
    air = band(noise(r, sec), 1100, 1.2)
    for i in range(n):
        t = i / RATE
        k = min(len(notes) - 1, int(t / each))
        q = t / each - k
        f = notes[k] if q > 0.12 or k == 0 else notes[k - 1] + (notes[k] - notes[k - 1]) * q / 0.12
        ph += 2 * math.pi * f * (1 + 0.008 * math.sin(2 * math.pi * 5.2 * t)) / RATE
        a = min(1.0, t / 0.12) * min(1.0, (sec - t) / 0.3) * (0.7 + 0.3 * math.sin(math.pi * min(1.0, q)))
        out.append((math.sin(ph) + 0.22 * math.sin(2 * ph) + 0.08 * math.sin(3 * ph) + 0.12 * air[i]) * a)
    return room(out, 0.6, 0.25)


def voice_lady(r):
    b = r.uniform(430, 450)
    return hum(r, [b, b * 1.19, b * 0.89], 0.32)


def lullaby(r):
    """A plain rocking tune, written for this game."""
    b = 392.0
    return hum(r, [b, b * 1.2, b, b * 0.9, b * 0.8, b * 0.9, b], 0.55)


SFX = {"echo_bell": (2, echo_bell, 0.7), "bell_dull": (1, bell_dull, 0.6), "drain": (1, drain, 0.7), "splash": (3, splash, 0.65),
       "mirror": (2, mirror, 0.55), "spirit_burst": (2, spirit_burst, 0.6), "wave_rise": (1, wave_rise, 0.65), "wave_break": (1, wave_break, 0.8),
       "voice_drowned": (2, voice_drowned, 0.75), "voice_lady": (2, voice_lady, 0.6), "lullaby": (1, lullaby, 0.6)}

if __name__ == "__main__":
    want = tuple(sys.argv[1:])
    for name, (count, make, peak) in SFX.items():
        for i in range(count):
            full = "%s_%d" % (name, i + 1)
            if not want or full.startswith(want):
                write("sfx", full, make(random.Random(full)), peak)
