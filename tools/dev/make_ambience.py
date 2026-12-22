#!/usr/bin/env python3
"""Synthesises the ambient loops in assets/audio/ambience/ (night, wind, river).

Stdlib only; every sound is generated here, so there is nothing to credit. Each loop is
rendered longer than needed and its tail cross-faded into its head, so it repeats without a click.
    python3 tools/dev/make_ambience.py
"""
import array
import math
import os
import random
import wave

RATE = 22050
FADE = 1.5
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio", "ambience")


def noise(rng, n):
    return [rng.uniform(-1.0, 1.0) for _ in range(n)]


def lowpass(x, hz):
    """One-pole low-pass; `hz` is a number or a function of time."""
    out, y = [], 0.0
    fixed = None if callable(hz) else 1.0 - math.exp(-2.0 * math.pi * hz / RATE)
    for i, v in enumerate(x):
        k = fixed if fixed is not None else 1.0 - math.exp(-2.0 * math.pi * hz(i / RATE) / RATE)
        y += k * (v - y)
        out.append(y)
    return out


def highpass(x, hz):
    return [a - b for a, b in zip(x, lowpass(x, hz))]


def night(rng, n):
    """Crickets in three places, a slow insect hum, frogs, and a far-off kuwago (owl)."""
    out = [0.0] * n
    for pitch, rate, pulses, gain in [(4300, 0.62, 4, 0.16), (4950, 0.47, 3, 0.10), (3700, 0.9, 5, 0.07)]:
        t = rng.random() * rate
        while t < n / RATE:
            for p in range(pulses):
                a = int((t + p * 0.034) * RATE)
                for i in range(int(0.024 * RATE)):
                    if a + i < n:
                        env = math.sin(math.pi * i / (0.024 * RATE))
                        out[a + i] += gain * env * math.sin(2 * math.pi * pitch * i / RATE)
            t += rate * rng.uniform(0.85, 1.25)
    hum = lowpass(highpass(noise(rng, n), 3000), 6000)
    for i in range(n):
        out[i] += hum[i] * 0.05 * (0.7 + 0.3 * math.sin(2 * math.pi * 0.21 * i / RATE))
    for _ in range(9):  # frogs
        a, base = rng.randrange(n), rng.uniform(190, 300)
        for k in range(rng.randint(2, 5)):
            for i in range(int(0.09 * RATE)):
                j = a + int(k * 0.17 * RATE) + i
                if j < n:
                    env = math.sin(math.pi * i / (0.09 * RATE)) ** 2
                    buzz = 0.5 + 0.5 * math.sin(2 * math.pi * 62 * i / RATE)
                    out[j] += 0.13 * env * buzz * math.sin(2 * math.pi * base * (1 + 0.6 * i / (0.09 * RATE)) * i / RATE)
    for start in (3.1, 9.4):  # owl: two soft notes
        for off, dur, hz in ((0.0, 0.32, 392), (0.52, 0.6, 349)):
            for i in range(int(dur * RATE)):
                j = int((start + off) * RATE) + i
                if j < n:
                    env = math.sin(math.pi * i / (dur * RATE)) ** 1.5
                    out[j] += 0.10 * env * math.sin(2 * math.pi * hz * i / RATE)
    return out


def wind(rng, n):
    a, b = rng.random() * 6, rng.random() * 6
    swell = lambda t: 0.5 + 0.3 * math.sin(0.55 * t + a) + 0.2 * math.sin(1.3 * t + b)
    low = lowpass(lowpass(noise(rng, n), lambda t: 180 + 420 * swell(t)), 900)
    leaves = lowpass(highpass(noise(rng, n), 1800), 5000)
    return [low[i] * 3.0 * swell(i / RATE) + leaves[i] * 0.16 * swell(i / RATE) ** 2 for i in range(n)]


def river(rng, n):
    bed = lowpass(highpass(noise(rng, n), 250), 1300)
    fizz = lowpass(highpass(noise(rng, n), 2200), 6000)
    out = [bed[i] * 0.9 + fizz[i] * 0.14 for i in range(n)]
    t = 0.0
    while t < n / RATE:  # bubbles: short rising blips
        a, hz, dur, g = int(t * RATE), rng.uniform(420, 1100), rng.uniform(0.03, 0.08), rng.uniform(0.03, 0.12)
        for i in range(int(dur * RATE)):
            if a + i < n:
                f = i / (dur * RATE)
                out[a + i] += g * math.sin(math.pi * f) * math.sin(2 * math.pi * hz * (1 + 0.5 * f) * i / RATE)
        t += rng.expovariate(14)
    return out


def write(name, make, seconds, peak):
    rng = random.Random(name)
    n, f = int(seconds * RATE), int(FADE * RATE)
    x = make(rng, n + f)
    for i in range(f):  # the tail runs into the head
        w = i / f
        x[i] = x[i] * math.sqrt(w) + x[n + i] * math.sqrt(1.0 - w)
    x = x[:n]
    top = max(abs(v) for v in x)
    data = array.array("h", (int(v / top * peak * 32767) for v in x))
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())
    print(name, seconds, "s")


if __name__ == "__main__":
    write("night", night, 14, 0.7)
    write("wind", wind, 12, 0.7)
    write("river", river, 10, 0.7)
