#!/usr/bin/env python3
"""Synthesises the combat, creature and footstep sounds in assets/audio/sfx/, the fight drums in
assets/audio/music/ and the cave bed in assets/audio/ambience/.

Stdlib only; every sound is generated here, so there is nothing to credit. Takes about a minute.
    python3 tools/dev/make_combat_audio.py [name-prefix ...]
"""
import array
import math
import os
import random
import sys
import wave

RATE = 22050
AUDIO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio")
TAU = 2.0 * math.pi


def blank(sec):
    return [0.0] * int(sec * RATE)


def noise(rng, sec):
    return [rng.uniform(-1.0, 1.0) for _ in range(int(sec * RATE))]


def lowpass(x, hz):
    out, y = [], 0.0
    fixed = None if callable(hz) else 1.0 - math.exp(-TAU * hz / RATE)
    n = len(x)
    for i, v in enumerate(x):
        k = fixed if fixed is not None else 1.0 - math.exp(-TAU * hz(i / n) / RATE)
        y += k * (v - y)
        out.append(y)
    return out


def highpass(x, hz):
    return [a - b for a, b in zip(x, lowpass(x, hz))]


def band(x, hz, q):
    """Two-pole resonant band-pass; `hz` may be a function of progress 0..1."""
    low = bp = 0.0
    out, n = [], len(x)
    for i, v in enumerate(x):
        f = 2.0 * math.sin(math.pi * min(hz(i / n) if callable(hz) else hz, RATE / 6.5) / RATE)
        low += f * bp
        bp += f * (v - low - bp / q)
        out.append(bp)
    return out


def env(x, attack, decay):
    """Linear attack (s), exponential decay (s to 1/e)."""
    a = max(1, int(attack * RATE))
    return [v * (i / a if i < a else math.exp(-(i - a) / (decay * RATE))) for i, v in enumerate(x)]


def tone(sec, hz, attack, decay, shape=math.sin):
    out, ph, n = [], 0.0, int(sec * RATE)
    for i in range(n):
        ph += TAU * (hz(i / RATE) if callable(hz) else hz) / RATE
        out.append(shape(ph))
    return env(out, attack, decay)


def buzz(ph):
    """A throaty, saw-like wave with few harmonics."""
    return 0.55 * math.sin(ph) + 0.3 * math.sin(2 * ph + 0.4) + 0.2 * math.sin(3 * ph) + 0.12 * math.sin(5 * ph)


def add(dst, src, at=0.0, gain=1.0):
    o = int(at * RATE)
    if len(dst) < o + len(src):
        dst.extend([0.0] * (o + len(src) - len(dst)))
    for i, v in enumerate(src):
        dst[o + i] += v * gain
    return dst


def drive(x, k):
    return [math.tanh(v * k) for v in x]


def room(x, tail, wet):
    """A small echo: four feedback combs, for things that sound in a space."""
    out = list(x) + blank(tail)
    dry = list(out)
    for d, g in ((0.0297, 0.72), (0.0371, 0.70), (0.0411, 0.68), (0.0537, 0.66)):
        n, buf = int(d * RATE), list(dry)
        for i in range(n, len(buf)):
            buf[i] += buf[i - n] * g
        for i in range(len(out)):
            out[i] += (buf[i] - dry[i]) * wet
    return out


def modes(rng, sec, parts, spread=0.0):
    """Struck object: [(hz, gain, decay)]."""
    out = blank(sec)
    for hz, g, d in parts:
        add(out, tone(sec, hz * (1 + rng.uniform(-spread, spread)), 0.0005, d), 0, g)
    return out


# --- swings and hits ---------------------------------------------------------------------------

def whoosh(rng, sec, lo, hi, q=1.3):
    bell = lambda p: math.exp(-((p - 0.45) / 0.2) ** 2)
    x = band(noise(rng, sec), lambda p: lo + (hi - lo) * bell(p), q)
    return [v * bell(i / len(x)) ** 1.3 for i, v in enumerate(x)]


def thump(rng, top, bottom, decay, crack):
    out = tone(decay * 4, lambda t: bottom + (top - bottom) * math.exp(-t * 38), 0.001, decay)
    add(out, env(lowpass(noise(rng, 0.09), 3200), 0.0005, 0.014), 0, crack)
    return drive(out, 1.7)


def smash(rng):
    out = thump(rng, 170, 40, 0.13, 1.5)
    add(out, env(lowpass(noise(rng, 0.4), 900), 0.002, 0.08), 0.005, 1.6)
    for _ in range(7):
        add(out, env(band(noise(rng, 0.05), rng.uniform(700, 2200), 4), 0.001, 0.01), rng.uniform(0.05, 0.3), 0.35)
    return out


def clack(rng, base):
    """Rattan on something hard."""
    out = modes(rng, 0.16, [(base, 0.8, 0.018), (base * 1.83, 0.5, 0.012), (base * 2.9, 0.3, 0.008)], 0.03)
    return add(out, env(highpass(noise(rng, 0.02), 1500), 0.0005, 0.004), 0, 0.5)


def clang(rng, base, decay):
    """A trash-can lid: thin, inharmonic sheet metal."""
    parts = [(base * r, g, decay * d) for r, g, d in (
        (1.0, 0.6, 1.0), (1.48, 0.5, 0.8), (2.11, 0.45, 0.7), (2.83, 0.35, 0.5), (3.71, 0.3, 0.35), (5.2, 0.2, 0.2))]
    out = modes(rng, decay * 4, parts, 0.02)
    return add(out, env(noise(rng, 0.03), 0.0005, 0.006), 0, 0.7)


def twang(rng, hz):
    """Slingshot: the rubber's snap and flutter, then air."""
    out = tone(0.22, lambda t: hz * (1 + 0.5 * math.exp(-t * 45)), 0.001, 0.045, buzz)
    add(out, env(highpass(noise(rng, 0.03), 1200), 0.0005, 0.005), 0, 0.9)
    return add(out, whoosh(rng, 0.2, 700, 2600), 0.01, 1.1)


def flick(rng):
    out = env(highpass(noise(rng, 0.05), 2500), 0.001, 0.009)
    add(out, env(band(noise(rng, 0.03), 1700, 3), 0.0005, 0.005), 0.018, 0.8)
    return add(out, whoosh(rng, 0.16, 1500, 4000), 0.01, 0.8)


# --- spells --------------------------------------------------------------------------------------

def reveal(rng):
    out = blank(0.9)
    for i, hz in enumerate((523, 659, 784, 1047, 1319)):
        add(out, modes(rng, 0.7, [(hz, 0.5, 0.2), (hz * 2.76, 0.18, 0.08)]), i * 0.06, 0.6)
    return room(out, 0.4, 0.15)


def gust(rng):
    x = band(noise(rng, 0.85), lambda p: 250 + 1300 * math.sin(math.pi * p) ** 2, 1.1)
    return [v * math.sin(math.pi * min(1.0, (i / len(x)) ** 0.6)) for i, v in enumerate(x)]


def spark(rng):
    out = tone(0.35, lambda t: 1500 * math.exp(-t * 9) + 180, 0.001, 0.09, buzz)
    for _ in range(16):
        add(out, env(highpass(noise(rng, 0.015), 2500), 0.0005, 0.003), rng.uniform(0, 0.28), 0.9)
    return out


def ward(rng):
    out = blank(0.9)
    for hz in (220, 330, 440, 554):
        add(out, tone(0.9, lambda t, h=hz: h * (1 + 0.004 * math.sin(TAU * 6 * t)), 0.12, 0.3), 0, 0.3)
    return room(out, 0.4, 0.12)


# --- creature voices: one per kind; the game pitches them for the wind-up, the hurt and the death --

def imp(rng):
    a, w = rng.uniform(560, 700), rng.uniform(24, 34)
    out = blank(0.02)
    for k in range(rng.randint(2, 3)):
        add(out, tone(0.12, lambda t: a * (1 + 2.6 * t + 0.10 * math.sin(TAU * w * t)), 0.008, 0.045, buzz), k * 0.085, 0.8)
    return add(out, env(band(noise(rng, 0.2), 1900, 2), 0.01, 0.05), 0, 0.35)


def husk(rng):
    out, t = blank(0.02), 0.0
    while t < 0.6:  # a creak is a run of slowing clicks through hollow wood
        add(out, modes(rng, 0.07, [(210, 1, 0.02), (370, 0.7, 0.014), (640, 0.4, 0.009)], 0.08), t, 0.6)
        t += 0.018 + 0.05 * (t / 0.6) ** 2 * rng.uniform(0.7, 1.4)
    return add(out, tone(0.7, lambda t: 72 - 18 * t, 0.06, 0.25, buzz), 0, 0.9)


def bat(rng):
    out = blank(0.02)
    for k in range(rng.randint(3, 5)):
        hz = rng.uniform(2400, 3300)
        add(out, tone(0.05, lambda t, h=hz: h * (1.35 - 7 * t), 0.003, 0.014), k * 0.052, 0.8)
    return add(out, env(band(noise(rng, 0.24), 3000, 2), 0.01, 0.06), 0, 0.3)


def wisp(rng):
    a = rng.choice((830, 932, 1109))
    out = modes(rng, 0.8, [(a, 0.6, 0.2), (a * 1.5, 0.4, 0.16), (a * 2.02, 0.25, 0.1)])
    n = len(out)
    return room([v * (0.7 + 0.3 * math.sin(TAU * 9 * i / RATE)) * min(1.0, i / (0.05 * RATE)) for i, v in enumerate(out[:n])], 0.3, 0.12)


def mite(rng):
    out, t = blank(0.02), 0.0
    while t < 0.3:
        add(out, env(band(noise(rng, 0.02), rng.uniform(1500, 2600), 6), 0.0005, 0.004), t, 1.0)
        t += rng.uniform(0.014, 0.03)
    return add(out, tone(0.3, lambda t: 420 + 300 * math.sin(TAU * 11 * t), 0.02, 0.09, buzz), 0, 0.25)


def beetle(rng):
    out = tone(0.6, lambda t: 96 + 14 * math.sin(TAU * 3 * t), 0.05, 0.2, buzz)
    out = [v * (0.55 + 0.45 * math.sin(TAU * 41 * i / RATE)) for i, v in enumerate(out)]
    return add(out, modes(rng, 0.4, [(1870, 0.3, 0.09), (2650, 0.2, 0.06)], 0.02), 0.03, 0.6)


def soldier(rng):
    out = blank(0.02)
    for k in range(rng.randint(6, 8)):  # a key being wound
        add(out, modes(rng, 0.05, [(1450, 0.6, 0.008), (2300, 0.5, 0.006), (3600, 0.3, 0.004)], 0.05), k * 0.043, 0.8)
    return add(out, modes(rng, 0.35, [(780, 0.4, 0.09), (1190, 0.3, 0.07)], 0.02), 0.3, 0.6)


def brute(rng):
    out = tone(0.8, lambda t: 82 + 24 * math.sin(math.pi * min(t / 0.6, 1)) + 5 * math.sin(TAU * 23 * t), 0.05, 0.28, buzz)
    add(out, env(band(noise(rng, 0.7), 420, 1.6), 0.04, 0.2), 0, 1.1)
    return drive(out, 2.2)


def roar(rng):
    out = tone(1.5, lambda t: 130 * math.exp(-t * 0.7) + 40 * math.sin(math.pi * min(t / 0.9, 1)) + 7 * math.sin(TAU * 27 * t), 0.07, 0.55, buzz)
    add(out, env(band(noise(rng, 1.4), lambda p: 900 - 500 * p, 1.4), 0.06, 0.45), 0, 1.3)
    return room(drive(out, 2.6), 0.5, 0.14)


def shriek(rng):
    out = tone(1.0, lambda t: 1250 - 500 * t + 90 * math.sin(TAU * 31 * t), 0.03, 0.4, buzz)
    add(out, env(band(noise(rng, 1.0), lambda p: 2800 - 1200 * p, 2.5), 0.03, 0.35), 0, 1.4)
    return room(drive(out, 1.6), 0.5, 0.14)


def poof(rng):
    x = lowpass(noise(rng, 0.5), lambda p: 2600 * (1 - p) ** 2 + 150)
    return add(env(x, 0.006, 0.12), tone(0.3, lambda t: 240 * math.exp(-t * 9) + 45, 0.002, 0.08), 0, 0.5)


# --- the body: steps, landings, heart ----------------------------------------------------------------

def step(rng, kind):
    if kind == "grass":
        out = env(band(noise(rng, 0.16), rng.uniform(2200, 3400), 0.9), 0.02, 0.03)
        return add(out, tone(0.1, 85, 0.002, 0.02), 0, 0.7)
    if kind == "dirt":
        out = tone(0.12, 95, 0.001, 0.022)
        for _ in range(9):
            add(out, env(band(noise(rng, 0.02), rng.uniform(800, 2400), 2), 0.0005, 0.005), rng.uniform(0, 0.07), 0.5)
        return out
    if kind == "wood":
        out = modes(rng, 0.2, [(165, 1.0, 0.035), (310, 0.5, 0.022), (720, 0.2, 0.01)], 0.06)
        return add(out, env(lowpass(noise(rng, 0.03), 2000), 0.0005, 0.006), 0, 0.5)
    out = tone(0.12, 120, 0.0008, 0.016)  # stone
    return room(add(out, env(band(noise(rng, 0.04), rng.uniform(1300, 1900), 2), 0.0005, 0.007), 0, 0.9), 0.18, 0.1)


def land(rng):
    out = thump(rng, 130, 52, 0.06, 0.6)
    return add(out, env(lowpass(noise(rng, 0.2), 1500), 0.005, 0.045), 0, 0.8)


def skid(rng):
    out = env(band(noise(rng, 0.4), lambda p: 1500 - 700 * p, 1.2), 0.03, 0.11)
    return [v * rng.uniform(0.5, 1.0) for v in out]


def heart(rng):
    out = tone(0.2, lambda t: 58 + 30 * math.exp(-t * 40), 0.004, 0.05)
    return add(out, tone(0.2, lambda t: 50 + 24 * math.exp(-t * 40), 0.004, 0.06), 0.19, 0.75)


def tuko(rng):
    """The gecko that says its own name."""
    out = blank(0.02)
    for k in range(4):
        add(out, tone(0.13, lambda t: 640 - 500 * t, 0.01, 0.05, buzz), k * 0.62, 0.7)
        add(out, tone(0.22, lambda t: 430 - 260 * t + 14 * math.sin(TAU * 40 * t), 0.01, 0.08, buzz), k * 0.62 + 0.2, 0.9)
    return room(out, 0.5, 0.12)


def twig(rng):
    out = clack(rng, 1100)
    add(out, clack(rng, 1500), 0.045, 0.6)
    return room(add(out, step(rng, "grass"), 0.12, 0.5), 0.3, 0.1)


def drip(rng):
    a = rng.uniform(900, 1500)
    return room(tone(0.12, lambda t: a * (1 + 3.5 * t), 0.002, 0.025), 0.9, 0.22)


# --- drums and gongs ---------------------------------------------------------------------------------

def gong(rng, hz, decay):
    return modes(rng, decay * 3, [(hz, 0.9, decay), (hz * 2.0, 0.35, decay * 0.6), (hz * 2.74, 0.3, decay * 0.4), (hz * 4.1, 0.15, decay * 0.2)], 0.004)


def loop(sec, events):
    """Renders [(time, sound, gain)] into exactly `sec` seconds; tails wrap to the start."""
    n = int(sec * RATE)
    out = [0.0] * n
    for at, snd, g in events:
        o = int(at * RATE)
        for i, v in enumerate(snd):
            out[(o + i) % n] += v * g
    return out


def drums(rng, bpm, bars, boss):
    beat = 60.0 / bpm
    big = [room(thump(rng, 118, 47, 0.17, 0.5), 0.35, 0.1) for _ in range(3)]
    mid = [thump(rng, 210, 92, 0.08, 0.6) for _ in range(3)]
    tick = [clack(rng, 760 + 60 * i) for i in range(3)]
    low = gong(rng, 98, 0.9)
    bells = [gong(rng, h, 0.28) for h in (392, 440, 523, 587, 659)]
    ev = []
    for b in range(bars):
        s = b * 4 * beat
        ev += [(s + k * beat, rng.choice(big), g) for k, g in ((0, 1.0), (1.5, 0.7), (2.5, 0.85))]
        ev += [(s + k * beat, rng.choice(mid), g) for k, g in ((1, 0.5), (2, 0.35), (3, 0.55), (3.5, 0.45))]
        ev += [(s + k * 0.5 * beat, rng.choice(tick), 0.2 if k % 2 else 0.12) for k in range(8)]
        if b % 4 == 3:
            ev += [(s + (3 + k * 0.25) * beat, rng.choice(mid), 0.35 + 0.12 * k) for k in range(4)]
        if b % 2 == 0:
            ev.append((s, low, 0.5))
        if boss:  # a kulintang figure over the top, and a doubled low drum
            ev += [(s + k * beat, bells[i], 0.2) for k, i in zip((0, 0.75, 1.5, 2, 2.75, 3.5), ((0, 2, 3, 2, 1, 0), (0, 2, 4, 3, 2, 1))[b % 2])]
            ev += [(s + k * beat, rng.choice(big), 0.5) for k in (0.5, 3.25)]
    return drive(loop(bars * 4 * beat, ev), 0.9)


def cave(rng, sec=16):
    air = lowpass(lowpass(noise(rng, sec + 1.5), 320), 420)
    n, f = int(sec * RATE), int(1.5 * RATE)
    for i in range(f):
        w = i / f
        air[i] = air[i] * math.sqrt(w) + air[n + i] * math.sqrt(1 - w)
    ev = [(rng.uniform(0, sec), drip(rng), rng.uniform(0.05, 0.2)) for _ in range(9)]
    hum = [0.05 * math.sin(TAU * 55 * i / RATE) * (0.6 + 0.4 * math.sin(TAU * 2 * i / n)) for i in range(n)]
    return [a * 2.4 + d + h for a, d, h in zip(air[:n], loop(sec, ev), hum)]


SFX = {
    "whoosh": (4, lambda r: whoosh(r, r.uniform(0.2, 0.26), 350, r.uniform(1500, 2300)), 0.62),
    "whoosh_big": (3, lambda r: whoosh(r, 0.4, 160, r.uniform(850, 1200)), 0.8),
    "thump": (4, lambda r: thump(r, r.uniform(200, 260), r.uniform(62, 78), 0.05, 0.9), 0.8),
    "smash": (3, smash, 0.95),
    "clack": (4, lambda r: clack(r, r.uniform(820, 1100)), 0.6),
    "clang": (3, lambda r: clang(r, r.uniform(380, 460), 0.13), 0.7),
    "ring": (2, lambda r: room(clang(r, r.uniform(1150, 1250), 0.4), 0.3, 0.1), 0.75),
    "twang": (3, lambda r: twang(r, r.uniform(170, 215)), 0.7),
    "flick": (4, flick, 0.55),
    "spell_reveal": (1, reveal, 0.6), "spell_gust": (1, gust, 0.8),
    "spell_spark": (2, spark, 0.7), "spell_ward": (1, ward, 0.6),
    "voice_imp": (3, imp, 0.6), "voice_husk": (2, husk, 0.8), "voice_bat": (2, bat, 0.5),
    "voice_wisp": (2, wisp, 0.5), "voice_mite": (2, mite, 0.6), "voice_beetle": (2, beetle, 0.7),
    "voice_soldier": (2, soldier, 0.6), "voice_brute": (2, brute, 0.85),
    "roar": (2, roar, 0.95), "shriek": (2, shriek, 0.8), "poof": (2, poof, 0.7),
    "step_grass": (4, lambda r: step(r, "grass"), 0.42), "step_dirt": (4, lambda r: step(r, "dirt"), 0.42),
    "step_wood": (4, lambda r: step(r, "wood"), 0.5), "step_stone": (4, lambda r: step(r, "stone"), 0.42),
    "land": (2, land, 0.7), "skid": (2, skid, 0.5), "heart": (1, heart, 0.8),
    "tuko": (1, tuko, 0.5), "twig": (2, twig, 0.45), "drip": (3, drip, 0.4),
    "gong": (1, lambda r: room(gong(r, 196, 0.7), 0.4, 0.08), 0.7),
}


def write(folder, name, x, peak, fade=True):
    if fade:  # trim the silent tail and end on zero
        top = max(abs(v) for v in x)
        while len(x) > 200 and abs(x[-1]) < top * 0.004:
            x.pop()
        k = min(len(x) // 4, int(0.02 * RATE))
        for i in range(k):
            x[-1 - i] *= i / k
    mean = sum(x) / len(x)
    top = max(abs(v - mean) for v in x) if not fade else max(abs(v) for v in x)
    data = array.array("h", (int(max(-1.0, min(1.0, v / top * peak)) * 32767) for v in x))
    path = os.path.join(AUDIO, folder, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())
    print("%-18s %5.2f s" % (name, len(x) / RATE))


if __name__ == "__main__":
    want = tuple(sys.argv[1:])
    for name, (count, make, peak) in SFX.items():
        for i in range(count):
            full = "%s_%d" % (name, i + 1)
            if not want or full.startswith(want):
                write("sfx", full, make(random.Random(full)), peak)
    if not want or "fight".startswith(want):
        write("music", "fight", drums(random.Random("fight"), 104, 4, False), 0.8, False)
    if not want or "boss".startswith(want):
        write("music", "boss", drums(random.Random("boss"), 126, 8, True), 0.8, False)
    if not want or "cave".startswith(want):
        write("ambience", "cave", cave(random.Random("cave")), 0.6, False)
