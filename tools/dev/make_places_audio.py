#!/usr/bin/env python3
"""Synthesises what a place sounds like: the layered beds and the fire in assets/audio/ambience/,
and the calls heard now and then in assets/audio/sfx/. Stdlib only, built from make_combat_audio's
parts. The beds have different lengths, so a mix of them never repeats as a whole.
    python3 tools/dev/make_places_audio.py [name-prefix ...]
"""
import math
import random
import sys

from make_combat_audio import (RATE, TAU, add, band, blank, buzz, clack, clang, drive, env, highpass, loop, lowpass,
                               modes, noise, room, thump, tone, write)


def seamless(make, sec, over=1.5):
    """`make(seconds)` cross-faded into its own start, so it loops without a seam."""
    n, f = int(sec * RATE), int(over * RATE)
    x = make(sec + over + 0.01)
    for i in range(f):
        w = i / f
        x[i] = x[i] * math.sqrt(w) + x[n + i] * math.sqrt(1 - w)
    return x[:n]


def swell(rng, sec, low, waves=3):
    """A slow loudness curve, low..1, that ends where it starts."""
    parts = [(k + 1, rng.uniform(0, TAU), 1.0 / (k + 1)) for k in range(waves)]
    top = sum(p[2] for p in parts)
    n = int(sec * RATE)
    return [low + (1 - low) * (0.5 + 0.5 * sum(g * math.sin(TAU * k * i / n + a) for k, a, g in parts) / top)
            for i in range(n)]


def mix(*layers):
    return [sum(v) for v in zip(*layers)]


def shaped(x, curve, gain=1.0):
    return [a * b * gain for a, b in zip(x, curve)]


# --- beds ---------------------------------------------------------------------------------------

def canopy(rng, sec=17):
    """Wind going through leaves: a hiss that swells and passes, and a softer one behind it."""
    near = seamless(lambda s: highpass(lowpass(noise(rng, s), 5200), 1500), sec)
    far = seamless(lambda s: band(noise(rng, s), 620, 0.8), sec)
    gust = [v ** 2.2 for v in swell(rng, sec, 0.12, 4)]
    flecks = [(rng.uniform(0, sec), env(highpass(noise(rng, 0.05), 2600), 0.004, 0.012), rng.uniform(0.05, 0.25)) for _ in range(70)]
    return mix(shaped(near, gust, 0.9), shaped(far, swell(rng, sec, 0.35), 0.5), loop(sec, flecks))


def kuliglig(rng, hz, chirps, rate):
    """One cricket phrase: `chirps` pulses at `rate` a second."""
    out = blank(0.01)
    for k in range(chirps):
        add(out, tone(0.05, hz * rng.uniform(0.995, 1.005), 0.008, 0.012), k / rate, rng.uniform(0.8, 1.0))
    return out


def insects(rng, sec=13):
    """Many kuliglig at different distances, over a thin cicada shimmer."""
    ev = []
    for _ in range(9):
        hz, rate, chirps = rng.uniform(2700, 4700), rng.uniform(15, 30), rng.randint(3, 9)
        gain, at, gap = rng.uniform(0.08, 0.4), rng.uniform(0, 2), rng.uniform(0.7, 2.2)
        takes = [kuliglig(rng, hz, chirps, rate) for _ in range(2)]
        while at < sec - 0.4:
            ev.append((at, rng.choice(takes), gain * rng.uniform(0.7, 1.0)))
            at += gap * rng.uniform(0.85, 1.25)
    air = seamless(lambda s: band(noise(rng, s), 5200 if RATE > 40000 else 3300, 14), sec)
    n = int(sec * RATE)
    buzzing = [0.6 + 0.4 * math.sin(TAU * 46 * sec * i / n) for i in range(n)]
    return mix(loop(sec, ev), shaped(shaped(air, buzzing), swell(rng, sec, 0.1), 0.05))


def frog_call(rng, hz, pulses):
    out = blank(0.01)
    for k in range(pulses):
        add(out, band(tone(0.06, hz * (1 + 0.03 * k), 0.004, 0.018, buzz), hz * 3.1, 3), k * 0.034, 0.6 + 0.4 * k / pulses)
    return room(out, 0.35, 0.08)


def frogs(rng, sec=19):
    """A paddy's worth of frogs that answer each other, with gaps."""
    ev = []
    for _ in range(6):
        hz, gain = rng.uniform(150, 420), rng.uniform(0.2, 0.8)
        calls = [frog_call(rng, hz, rng.randint(4, 8)) for _ in range(2)]
        at = rng.uniform(0, 4)
        while at < sec - 1:
            for k in range(rng.randint(2, 5)):
                ev.append((at + k * rng.uniform(0.42, 0.5), rng.choice(calls), gain * rng.uniform(0.7, 1.0)))
            at += rng.uniform(3.0, 7.0)
    return loop(sec, ev)


def dread(rng, sec=23):
    """A low chord that beats against itself, breath, and something bowed far off."""
    n = int(sec * RATE)
    hz = [round(h * sec) / sec for h in (41.0, 41.35, 61.8, 82.3, 87.1)]  # whole turns, so it loops
    curves = [swell(rng, sec, 0.2) for _ in hz]
    low = [sum(c[i] * g * math.sin(TAU * h * i / RATE) for h, c, g in zip(hz, curves, (0.5, 0.5, 0.35, 0.22, 0.16))) for i in range(n)]
    breath = shaped(seamless(lambda s: band(noise(rng, s), 260, 1.6), sec), [v ** 3 for v in swell(rng, sec, 0.0, 4)], 0.7)
    ev = []
    for _ in range(4):
        a = rng.choice((311.0, 329.6, 466.2))
        bow = band(tone(3.2, lambda t: a * (1 + 0.004 * math.sin(TAU * 5 * t) - 0.012 * t), 1.4, 0.7, buzz), a * 2, 4)
        ev.append((rng.uniform(0, sec), room(bow, 0.8, 0.15), rng.uniform(0.03, 0.07)))
    return mix(low, breath, loop(sec, ev))


def shimmer(rng, sec=21):
    """Crystals ringing by themselves: long glassy notes over a hollow air."""
    scale = (523.3, 587.3, 698.5, 784.0, 880.0, 1046.5, 1174.7, 1396.9)
    ev = []
    for _ in range(16):
        h = rng.choice(scale)
        note = mix(tone(4.0, h, 0.9, 1.0), tone(4.0, h * 1.003, 0.9, 1.0))
        ev.append((rng.uniform(0, sec), note, rng.uniform(0.06, 0.16)))
    for _ in range(9):
        h = rng.choice(scale) * 2
        ev.append((rng.uniform(0, sec), room(modes(rng, 0.9, [(h, 0.7, 0.25), (h * 2.76, 0.25, 0.1)]), 0.6, 0.12), rng.uniform(0.05, 0.14)))
    air = shaped(seamless(lambda s: band(noise(rng, s), 900, 2.5), sec), swell(rng, sec, 0.2), 0.2)
    return mix(loop(sec, ev), air)


def machine(rng, sec=16):
    """The duwende workshop next door: a turning wheel, ratchets, a far hammer and a low hum."""
    ev = []
    wheel = [lowpass(thump(rng, 120, 60, 0.07, 0.2), 500) for _ in range(3)]
    tick = [clack(rng, h) for h in (1300, 1500, 1750)]
    creak = [env(band(tone(0.5, lambda t: 210 + 90 * t + 12 * math.sin(TAU * 11 * t), 0.1, 0.2, buzz), 900, 3), 0.05, 0.2) for _ in range(2)]
    hammer = room(lowpass(clang(rng, 620, 0.16), 1800), 0.7, 0.14)
    for k in range(int(sec)):
        ev += [(k, rng.choice(wheel), 0.5), (k + 0.52, rng.choice(wheel), 0.3)]
        if k % 4 == 1:
            ev += [(k + j * 0.085, rng.choice(tick), 0.12 + 0.02 * j) for j in range(6)]
        if k % 8 in (3, 4):
            ev.append((k + 0.25, hammer, 0.2 if k % 8 == 3 else 0.14))
        if k % 5 == 2:
            ev.append((k + 0.1, rng.choice(creak), 0.14))
    n = int(sec * RATE)
    hum = [0.09 * math.sin(TAU * 55 * i / RATE) + 0.05 * math.sin(TAU * 110 * i / RATE) + 0.02 * math.sin(TAU * 165 * i / RATE) for i in range(n)]
    steam = shaped(seamless(lambda s: highpass(lowpass(noise(rng, s), 3000), 900), sec), [v ** 5 for v in swell(rng, sec, 0.0, 4)], 0.25)
    return mix(loop(sec, ev), hum, steam)


def fire(rng, sec=11):
    """A wood fire: a soft roar with crackles in little runs and the odd pop."""
    roar = shaped(seamless(lambda s: lowpass(lowpass(noise(rng, s), 260), 500), sec), swell(rng, sec, 0.5, 5), 1.5)
    ev = []
    at = 0.0
    while at < sec:
        for _ in range(rng.randint(1, 7)):
            ev.append((at, env(band(noise(rng, 0.03), rng.uniform(1200, 3300), 1.5), 0.0006, rng.uniform(0.002, 0.007)), rng.uniform(0.1, 0.6)))
            at += rng.uniform(0.012, 0.09)
        at += rng.expovariate(4.5)
    ev += [(rng.uniform(0, sec), thump(rng, 300, 120, 0.02, 1.0), 0.45) for _ in range(5)]
    return mix(roar, loop(sec, ev))


# --- calls --------------------------------------------------------------------------------------

def owl(rng):
    """Kuwago: a short hoot and a long falling one."""
    a = rng.uniform(330, 400)
    out = tone(0.5, lambda t: a * (1 + 0.05 * math.sin(min(t / 0.18, 1) * math.pi)), 0.05, 0.08)
    add(out, tone(1.0, lambda t: a * (1.03 - 0.09 * t), 0.09, 0.22), 0.42, 1.0)
    return room(add(out, lowpass(noise(rng, 0.9), 500), 0, 0.02), 1.3, 0.2)


def nightbird(rng):
    a = rng.uniform(1300, 1900)
    out = blank(0.01)
    for k in range(rng.randint(2, 4)):
        add(out, tone(0.3, lambda t: a * (1 + 0.5 * t) + 60 * math.sin(TAU * 24 * t), 0.03, 0.06), k * 0.27, 1.0 - 0.18 * k)
    return room(out, 1.0, 0.18)


def creak(rng):
    """A branch or an old post taking weight: clicks that crowd together and slow again."""
    out, at, n = blank(0.01), 0.0, rng.randint(26, 38)
    for k in range(n):
        p = k / n
        add(out, env(band(noise(rng, 0.03), 420 + 380 * math.sin(p * math.pi), 6), 0.001, 0.006), at, math.sin(p * math.pi))
        at += 0.012 + 0.05 * abs(p - 0.5) * rng.uniform(0.7, 1.3)
    return room(out, 0.6, 0.14)


def whisper(rng):
    """Words that aren't quite words."""
    out = blank(0.01)
    at = 0.0
    for _ in range(rng.randint(5, 8)):
        d = rng.uniform(0.08, 0.2)
        a, b = rng.uniform(900, 2600), rng.uniform(900, 2600)
        syl = mix(band(noise(rng, d * 2), lambda p: a + (b - a) * p, 5), band(noise(rng, d * 2), rng.uniform(400, 700), 5))
        add(out, env(syl, d * 0.4, d * 0.5), at, rng.uniform(0.5, 1.0))
        at += d * rng.uniform(0.9, 1.5)
    return room(out, 1.4, 0.2)


def rumble(rng):
    """Earth settling somewhere behind the wall, and a little dirt after it."""
    out = env(lowpass(lowpass(noise(rng, 2.4), 90), 140), 0.5, 0.6)
    out = [v * 7 for v in out]
    for _ in range(14):
        add(out, env(band(noise(rng, 0.03), rng.uniform(900, 2400), 3), 0.001, 0.006), rng.uniform(0.7, 2.0), rng.uniform(0.03, 0.12))
    return out


def pebbles(rng):
    out, at, gap = blank(0.01), 0.0, rng.uniform(0.17, 0.24)
    for k in range(rng.randint(5, 8)):
        add(out, clack(rng, rng.uniform(1500, 2300)), at, 0.8 ** k)
        at += gap
        gap *= rng.uniform(0.6, 0.95)
    return room(out, 0.8, 0.2)


def chime(rng):
    out = blank(0.01)
    for k in range(rng.randint(1, 3)):
        h = rng.choice((1046.5, 1174.7, 1396.9, 1568.0, 1760.0))
        add(out, modes(rng, 1.8, [(h, 0.7, 0.5), (h * 2.76, 0.2, 0.2), (h * 1.004, 0.4, 0.6)]), k * rng.uniform(0.12, 0.3), 0.8 ** k)
    return room(out, 1.0, 0.16)


def ratchet(rng):
    out, gap, at = blank(0.01), 0.05, 0.0
    for k in range(rng.randint(8, 13)):
        add(out, clack(rng, 1250 + 25 * k), at, 0.5 + 0.03 * k)
        at += gap
        gap *= 1.06
    add(out, lowpass(clang(rng, 520, 0.12), 2400), at + 0.06, 0.5)
    return room(out, 0.7, 0.16)


def howl(rng):
    """A dog, far away, that has noticed something."""
    a = rng.uniform(360, 430)
    out = band(tone(2.4, lambda t: a * (1 + 0.45 * math.sin(min(t / 1.5, 1.0) * math.pi * 0.62)) + 5 * math.sin(TAU * 5 * t), 0.35, 0.6, buzz), 800, 1.2)
    return lowpass(room(out, 1.6, 0.25), 1500)


BEDS = {"canopy": canopy, "insects": insects, "frogs": frogs, "dread": dread, "shimmer": shimmer, "machine": machine, "fire": fire}
CALLS = {
    "owl": (2, owl, 0.5), "nightbird": (3, nightbird, 0.4), "creak": (3, creak, 0.5), "whisper": (3, whisper, 0.4),
    "rumble": (2, rumble, 0.8), "pebbles": (3, pebbles, 0.4), "chime": (3, chime, 0.4), "ratchet": (2, ratchet, 0.45),
    "howl": (2, howl, 0.5),
}

if __name__ == "__main__":
    want = tuple(sys.argv[1:])
    for name, make in BEDS.items():
        if not want or name.startswith(want):
            write("ambience", name, make(random.Random(name)), 0.6, False)
    for name, (count, make, peak) in CALLS.items():
        for i in range(count):
            full = "%s_%d" % (name, i + 1)
            if not want or full.startswith(want):
                write("sfx", full, make(random.Random(full)), peak)
