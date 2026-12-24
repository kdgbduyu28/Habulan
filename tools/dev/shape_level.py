#!/usr/bin/env python3
"""Turns World 1's rectangular rooms into irregular clearings, in place, once per level.

    python3 tools/dev/shape_level.py            # every level in PLANS
    python3 tools/dev/shape_level.py 1-1 1-3    # some

What it does to data/levels/<id>.json, seeded by the level's own `seed`:
  - trails: long straight stretches of `path` step sideways, so the trail bends;
  - landmarks: the set pieces in PLANS go on the free ground nearest their target cell;
  - edges: room corners fill in, walls bulge into rooms and rooms bite into walls;
  - islands: clumps of trees stand in wide open ground;
  - pillars (the shrine): single wall cells in big halls.
It never touches a cell next to anything that matters (gameplay markers, ramps, ladders, bridges,
water, voids), never cuts a room in two and never leaves a gap one cell wide. The proof is still
LayoutValidator (tests/integration/test_world1.gd): run the tests afterwards.

A shaped level carries `"shaped": true` and is skipped; to redo one, `git checkout` it first.
Then rewrite its hills: python3 tools/dev/png_gray.py data/levels/<id>.json
"""
import importlib
import json
import math
import os
import random
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "levels")
WALK = {"floor", "ramp", "ladder", "crawl", "bridge"}
DECOR = {"rock", "log", "lantern", "fence", "shrine_stone", "grave", "bunting"}
N4 = ((1, 0), (-1, 0), (0, 1), (0, -1))

# landmarks: (id, type, size, target col, target row[, facing]); size 0 = stands on open ground.
PLANS = {
    "1-1": {"mood": "dusk", "carve": 0.62, "grow": 0.45, "islands": 7, "landmarks": [
        ("lm_fire", "campfire", 0, 5, 7), ("lm_anito", "anito", 1, 21, 6),
        ("lm_kalesa", "kalesa", 2, 49, 24), ("lm_ruin", "ruin", 2, 67, 24),
        ("lm_balete", "balete", 3, 12, 28), ("lm_look_anito", "anito", 1, 65, 5),
        ("lm_bale_glade", "balete", 2, 50, 9)]},
    "1-2": {"mood": "river_mist", "carve": 0.62, "grow": 0.45, "islands": 6, "landmarks": [
        ("lm_balete", "balete", 2, 7, 31), ("lm_bangka_a", "bangka", 0, 25, 20, 20),
        ("lm_bangka_b", "bangka", 0, 37, 15, -12), ("lm_kalesa", "kalesa", 2, 41, 24),
        ("lm_ruin", "ruin", 2, 51, 18), ("lm_anito", "anito", 1, 74, 4),
        ("lm_fire", "campfire", 0, 18, 24)]},
    "1-3": {"mood": "deep_night", "carve": 0.62, "grow": 0.45, "islands": 9, "landmarks": [
        ("lm_balete", "balete", 3, 22, 20), ("lm_bangka", "bangka", 0, 37, 23, 75),
        ("lm_anito", "anito", 1, 13, 18), ("lm_ruin_e", "ruin", 2, 50, 22),
        ("lm_ruin_n", "ruin", 2, 26, 7), ("lm_kalesa", "kalesa", 2, 66, 39),
        ("lm_balete_s", "balete", 2, 39, 26)]},
    "1-4": {"mood": "blood_moon", "carve": 0.5, "grow": 0.4, "islands": 6, "landmarks": [
        ("lm_anito", "anito", 1, 4, 18), ("lm_kalesa", "kalesa", 2, 22, 22),
        ("lm_bunting_a", "bunting", 0, 24, 18, 0), ("lm_bunting_b", "bunting", 0, 32, 20, 90),
        ("lm_ruin", "ruin", 2, 55, 21), ("lm_balete", "balete", 3, 70, 28),
        ("lm_fire", "campfire", 0, 30, 31), ("lm_anito_rim", "anito", 1, 71, 5)]},
    "1-D": {"mood": "shrine", "pillars": 7, "landmarks": []},
    "1-B": {"mood": "blood_moon", "open_sky": True, "landmarks": []},
    # World 2 (tools/dev/make_world2.py writes the unshaped levels).
    "2-1": {"mood": "burrow", "carve": 0.55, "grow": 0.4, "islands": 5, "landmarks": [
        ("lm_acorn", "acorn", 1, 6, 31), ("lm_shroom", "giant_mushroom", 1, 14, 38),
        ("lm_slipper", "slipper", 3, 30, 33), ("lm_spool", "spool", 2, 37, 39),
        ("lm_match", "matchbox", 2, 26, 39), ("lm_button", "button", 0, 27, 29),
        ("lm_spoon", "spoon", 2, 33, 12), ("lm_acorn_b", "acorn", 1, 55, 9),
        ("lm_spool_b", "spool", 2, 53, 35), ("lm_crystal", "crystals", 1, 62, 31),
        ("lm_match_b", "matchbox", 2, 74, 34), ("lm_button_b", "button", 0, 79, 30)]},
    "2-2": {"mood": "mushroom", "carve": 0.55, "grow": 0.4, "islands": 7, "landmarks": [
        ("lm_sh_a", "giant_mushroom", 2, 7, 40), ("lm_sh_b", "giant_mushroom", 3, 26, 34),
        ("lm_sh_c", "giant_mushroom", 2, 38, 38), ("lm_sh_d", "giant_mushroom", 3, 31, 16),
        ("lm_sh_e", "giant_mushroom", 2, 56, 18), ("lm_sh_f", "giant_mushroom", 3, 59, 36),
        ("lm_sh_g", "giant_mushroom", 2, 79, 34), ("lm_acorn", "acorn", 1, 22, 41),
        ("lm_button", "button", 0, 40, 20), ("lm_crystal", "crystals", 1, 66, 40)]},
    "2-3": {"mood": "burrow", "carve": 0.45, "grow": 0.35, "islands": 4, "landmarks": [
        ("lm_acorn", "acorn", 1, 6, 21), ("lm_shroom", "giant_mushroom", 2, 17, 32),
        ("lm_spool", "spool", 2, 24, 5), ("lm_match", "matchbox", 2, 18, 42),
        ("lm_slipper", "slipper", 3, 72, 34), ("lm_crystal", "crystals", 1, 57, 11),
        ("lm_spoon", "spoon", 2, 78, 40), ("lm_button", "button", 0, 27, 30),
        ("lm_fire", "campfire", 0, 25, 25)]},
    "2-4": {"mood": "crystal", "carve": 0.55, "grow": 0.4, "islands": 6, "landmarks": [
        ("lm_cr_a", "crystals", 2, 6, 22), ("lm_cr_b", "crystals", 2, 20, 28),
        ("lm_cr_c", "crystals", 2, 30, 22), ("lm_cr_d", "crystals", 3, 24, 42),
        ("lm_cr_e", "crystals", 2, 48, 18), ("lm_cr_f", "crystals", 2, 46, 40),
        ("lm_cr_g", "crystals", 2, 58, 34), ("lm_shroom", "giant_mushroom", 1, 24, 9),
        ("lm_cr_h", "crystals", 2, 56, 7), ("lm_acorn", "acorn", 1, 31, 31)]},
    "2-D": {"mood": "workshop", "pillars": 4, "landmarks": []},
    "2-B": {"mood": "workshop", "landmarks": []},
}

# Later worlds keep their plans beside their maps: PLANS (as above) and OPEN_DECOR (decor that isn't solid).
for _n in range(3, 7):
    if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_world%d.py" % _n)):
        _world = importlib.import_module("make_world%d" % _n)
        PLANS.update(_world.PLANS)
        DECOR |= set(_world.OPEN_DECOR)


class Shaper:
    def __init__(self, d):
        self.d = d
        self.legend = d["legend"]
        self.w = max(len(r) for r in d["grid"])
        self.g = [list(r.ljust(self.w)) for r in d["grid"]]
        self.h = len(self.g)
        self.rng = random.Random(int(d.get("seed", 1)))
        self.path = [tuple(p) for p in d.get("path", [])]
        self.keep = set()  # never change these
        self.near = set()  # markers' surroundings: no walls here
        self.phase = [self.rng.uniform(0, 6.3) for _ in range(4)]
        self._protect()

    def piece(self, c, r):
        if not (0 <= c < self.w and 0 <= r < self.h):
            return "out"
        e = self.legend.get(self.g[r][c])
        return e["piece"] if isinstance(e, dict) else "void"

    def walk(self, c, r):
        return self.piece(c, r) in WALK

    def _ring(self, c, r, k):
        return {(c + x, r + y) for x in range(-k, k + 1) for y in range(-k, k + 1)}

    def _protect(self):
        for m in self.d["markers"]:
            c, r = int(math.floor(m["at"][0])), int(math.floor(m["at"][1]))
            if m["type"] in DECOR:
                self.near.add((c, r))
                continue
            k = 2 if m["type"] in ("block", "plate", "encounter", "npc", "switch") else 1
            if m["type"] in ("gate", "barrier"):  # never bite a second way in beside a closed one
                self.keep |= self._ring(c, r, 5)
            size = int(m.get("size", 1))
            for x in range(size):
                for y in range(size):
                    self.near |= self._ring(c + x, r + y, k)
                    self.keep |= self._ring(c + x, r + y, 2)
            if isinstance(m.get("to"), list):  # bounce and lift landings; a roller's whole run
                (c2, r2) = m["to"]
                run = [(c2, r2)]
                if m["type"] == "roller":
                    run = [(x, y) for x in range(min(c, c2), max(c, c2) + 1) for y in range(min(r, r2), max(r, r2) + 1)]
                for x, y in run:
                    self.near |= self._ring(x, y, 1)
                    self.keep |= self._ring(x, y, 2)
            for cell in m.get("cells", []):
                self.near |= self._ring(cell[0], cell[1], 1)
                self.keep |= self._ring(cell[0], cell[1], 2)
        # A block's whole run to its plate stays open.
        blocks = [m["at"] for m in self.d["markers"] if m["type"] == "block"]
        plates = [m["at"] for m in self.d["markers"] if m["type"] == "plate"]
        for b in blocks:
            for p in plates:
                if abs(b[0] - p[0]) + abs(b[1] - p[1]) <= 8:
                    for c in range(min(b[0], p[0]) - 1, max(b[0], p[0]) + 2):
                        for r in range(min(b[1], p[1]) - 1, max(b[1], p[1]) + 2):
                            self.near.add((c, r))
        for r in range(self.h):
            for c in range(self.w):
                if self.piece(c, r) in ("ramp", "ladder", "bridge", "crawl", "water", "void"):
                    self.near |= self._ring(c, r, 1)
                    self.keep |= self._ring(c, r, 2)

    def noise(self, c, r):
        a, b, e, f = self.phase
        return (math.sin(c * 0.61 + a) * math.cos(r * 0.53 + b)
                + 0.6 * math.sin(c * 1.27 + r * 0.9 + e) + 0.4 * math.cos(r * 1.7 - c * 0.4 + f)) / 2.0

    # --- rules ---------------------------------------------------------------------------------

    def plain(self, c, r):
        """Open floor that may become a wall."""
        return self.piece(c, r) == "floor" and (c, r) not in self.near

    def no_squeeze(self, cells):
        """With `cells` made walls, no gap beside them is exactly one cell wide."""
        cells = set(cells)
        for c, r in cells:
            for dx, dy in N4:
                x, y, run = c + dx, r + dy, 0
                if (x, y) in cells:
                    continue
                while run < 3 and self.walk(x, y) and (x, y) not in cells:
                    run += 1
                    x, y = x + dx, y + dy
                if run == 1:
                    return False
            for dx in (-1, 1):  # diagonal pinches
                for dy in (-1, 1):
                    q = (c + dx, r + dy)
                    if q not in cells and not self.walk(*q) and (c + dx, r) not in cells \
                            and (c, r + dy) not in cells and self.walk(c + dx, r) and self.walk(c, r + dy):
                        return False
        return True

    def whole(self, cells):
        """With `cells` made walls, the ground around them is still in one piece."""
        cells = set(cells)
        ring = set()
        for c, r in cells:
            ring |= {q for q in self._ring(c, r, 2) if q not in cells and self.walk(*q)}
        if not ring:
            return False
        todo = [next(iter(ring))]
        seen = set(todo)
        while todo:
            c, r = todo.pop()
            for dx, dy in N4:
                q = (c + dx, r + dy)
                if q in ring and q not in seen:
                    seen.add(q)
                    todo.append(q)
        return seen == ring

    def fill(self, cells):
        if all(self.plain(c, r) and (c, r) not in self.on_path for c, r in cells) \
                and self.no_squeeze(cells) and self.whole(cells):
            for c, r in cells:
                self.g[r][c] = "#"
            return True
        return False

    # --- passes --------------------------------------------------------------------------------

    def bend_trails(self):
        path = set(self.path)
        for horizontal in (True, False):
            at = (lambda a, b: (a, b)) if horizontal else (lambda a, b: (b, a))
            long, wide = (self.w, self.h) if horizontal else (self.h, self.w)
            for b in range(wide):
                a = 0
                while a < long:
                    n = 0
                    while a + n < long and at(a + n, b) in path and not (
                            at(a + n, b - 1) in path or at(a + n, b + 1) in path):
                        n += 1
                    start, a = a, a + n + 1
                    while n >= 7:
                        size = min(n, 10)
                        self._bend(path, at, start + 2, start + size - 3, b)
                        start, n = start + size, n - size
        self.on_path = path

    def _bend(self, path, at, a0, a1, b):
        if a1 - a0 < 2:
            return
        ch = self.g[at(a0, b)[1]][at(a0, b)[0]]
        for s in self.rng.sample([-1, 1], 2):
            for reach in (2, 1):
                rows = range(1, reach + 1)
                cells = [at(a, b + s * k) for a in range(a0, a1 + 1) for k in rows]
                if all(0 <= c < self.w and 0 <= r < self.h and self.g[r][c] == ch and (c, r) not in path
                       for c, r in cells) and self.piece(*at(a0, b)) == "floor":
                    for a in range(a0 + 1, a1):
                        path.discard(at(a, b))
                    for k in rows:
                        path.add(at(a0, b + s * k))
                        path.add(at(a1, b + s * k))
                    for a in range(a0, a1 + 1):
                        path.add(at(a, b + s * reach))
                    return

    def landmarks(self, plan):
        for lm in plan:
            mid, kind, size, tc, tr = lm[:5]
            best = None
            for r in range(self.h):
                for c in range(self.w):
                    dist = math.hypot(c + max(size - 1, 0) / 2 - tc, r + max(size - 1, 0) / 2 - tr)
                    if dist > 7 or (best and dist >= best[0]):
                        continue
                    if size == 0:
                        ok = self.piece(c, r) == "floor" and (c, r) not in self.on_path \
                            and not any(m["at"] == [c, r] for m in self.d["markers"])
                    else:
                        cells = [(c + x, r + y) for x in range(size) for y in range(size)]
                        ok = all(self.plain(*q) and q not in self.on_path for q in cells) \
                            and self.no_squeeze(cells) and self.whole(cells)
                    if ok:
                        best = (dist, c, r)
            if best is None:
                print("   no room for", mid)
                continue
            _, c, r = best
            m = {"id": mid, "type": kind}
            if size > 1:
                m["size"] = size
            if len(lm) > 5:
                m["facing"] = lm[5]
            elif self.on_path:  # fronts look at the trail
                pc, pr = min(self.on_path, key=lambda q: (q[0] - c) ** 2 + (q[1] - r) ** 2)
                m["facing"] = int(round(math.degrees(math.atan2(pc - c - (size - 1) / 2, pr - r - (size - 1) / 2))))
            m["at"] = [c, r]
            self.d["markers"].append(m)
            for x in range(max(size, 1)):
                for y in range(max(size, 1)):
                    if size:
                        self.g[r + y][c + x] = "#"
                    self.near |= self._ring(c + x, r + y, 1)
                    self.keep |= self._ring(c + x, r + y, 1)

    def edges(self, carve, grow):
        order = [(c, r) for r in range(self.h) for c in range(self.w)]
        for step in range(3):
            self.rng.shuffle(order)
            for c, r in order:
                if not self.plain(c, r) or (c, r) in self.on_path:
                    continue
                walls = sum(self.piece(c + x, r + y) == "wall" for x, y in N4)
                if walls >= 2 and self.rng.random() < carve + 0.2:
                    self.fill([(c, r)])
                elif walls == 1 and step > 0 and self.noise(c, r) > 0.62 - carve * 0.5:
                    self.fill([(c, r)])
        for step in range(2):
            self.rng.shuffle(order)
            for c, r in order:
                if self.piece(c, r) == "wall" and (c, r) not in self.keep and self.noise(c + 31, r) > 0.55 - grow \
                        and self.rng.random() < 0.6:
                    self._bite(c, r)

    def _bite(self, c, r):
        if not (2 <= c < self.w - 2 and 2 <= r < self.h - 2):
            return
        around = [q for q in self._ring(c, r, 2) if self.walk(*q)]
        beside = [(c + x, r + y) for x, y in N4 if self.walk(c + x, r + y)]
        if not beside or len({self.g[q[1]][q[0]] for q in around}) != 1:
            return
        ch = self.g[beside[0][1]][beside[0][0]]
        if self.piece(*beside[0]) != "floor":
            return
        area = {q for q in self._ring(c, r, 3) if self.walk(*q)}
        todo, seen = [beside[0]], {beside[0]}
        while todo:
            x, y = todo.pop()
            for dx, dy in N4:
                q = (x + dx, y + dy)
                if q in area and q not in seen:
                    seen.add(q)
                    todo.append(q)
        if all(q in seen for q in around):
            self.g[r][c] = ch

    def islands(self, count, shapes):
        spots = [(c, r) for r in range(self.h) for c in range(self.w) if self.plain(c, r)]
        self.rng.shuffle(spots)
        done = []
        for c, r in spots:
            if len(done) >= count:
                break
            if any(math.hypot(c - x, r - y) < 6 for x, y in done):
                continue
            for shape in self.rng.sample(shapes, len(shapes)):
                if self.fill([(c + x, r + y) for x, y in shape]):
                    done.append((c, r))
                    break
        return len(done)


ISLANDS = [
    [(0, 0), (1, 0), (0, 1), (1, 1)], [(0, 0), (1, 0), (1, 1)], [(0, 0), (0, 1), (1, 1)],
    [(0, 0), (1, 0)], [(0, 0), (0, 1)], [(0, 0), (1, 0), (2, 0), (1, 1)],
]


def compact(v):
    return json.dumps(v, ensure_ascii=False)


def save(path, text, s, plan):
    """Rewrites only what changed, so the file keeps its layout."""
    d = s.d
    text = re.sub(r'\n\t"grid": \[.*?\n\t\]', lambda _: '\n\t"grid": [\n' + ",\n".join(
        "\t\t" + compact("".join(row)) for row in s.g) + "\n\t]", text, count=1, flags=re.S)
    text = re.sub(r'\n\t"path": \[\[.*?\]\]', lambda _: '\n\t"path": ' + compact([list(p) for p in s.new_path]),
                  text, count=1, flags=re.S)
    text = re.sub(r'\n\t"markers": \[.*?\n\t\]', lambda _: '\n\t"markers": [\n' + ",\n".join(
        "\t\t" + compact(m) for m in d["markers"]) + "\n\t]", text, count=1, flags=re.S)
    extra = '\t"mood": %s,\n\t"shaped": true,\n' % compact(plan["mood"])
    if plan.get("open_sky"):
        extra += '\t"open_sky": true,\n'
    text = text.replace('\t"theme":', extra + '\t"theme":', 1)
    after = json.loads(text)
    assert after["grid"] == ["".join(r) for r in s.g] and after["markers"] == d["markers"]
    assert after["mood"] == plan["mood"]
    open(path, "w").write(text)


def shape(level_id):
    path = os.path.join(ROOT, level_id + ".json")
    text = open(path).read()
    d = json.loads(text)
    if d.get("shaped"):
        print(level_id, "is already shaped")
        return
    plan = PLANS[level_id]
    if level_id == "1-4":
        # The square's 2x2 block becomes one real well with room to walk round it.
        rows = [list(r) for r in d["grid"]]
        for c, r in ((27, 19), (28, 19), (27, 20)):
            rows[r][c] = "."
        d["grid"] = ["".join(r) for r in rows]
        d["markers"] = [m for m in d["markers"] if m["id"] != "well_stone"]
        d["markers"].append({"id": "lm_well", "type": "well", "at": [28, 20]})
    s = Shaper(d)
    before = sum(s.walk(c, r) for r in range(s.h) for c in range(s.w))
    s.on_path = set(s.path)
    n = 0
    if "carve" in plan:
        s.bend_trails()
        s.landmarks(plan["landmarks"])
        s.edges(plan["carve"], plan["grow"])
        n = s.islands(plan["islands"], ISLANDS)
    elif "pillars" in plan:
        n = s.islands(plan["pillars"], [[(0, 0)]])
    kept = [p for p in s.path if p in s.on_path]
    s.new_path = kept + sorted(s.on_path - set(kept))
    after = sum(s.walk(c, r) for r in range(s.h) for c in range(s.w))
    save(path, text, s, plan)
    print("%s: walkable %d -> %d, path %d -> %d, %d islands" % (level_id, before, after, len(s.path), len(s.new_path), n))
    for r in range(s.h):
        print("".join("+" if (c, r) in s.on_path and s.piece(c, r) == "floor" else s.g[r][c] for c in range(s.w)))


if __name__ == "__main__":
    for level in sys.argv[1:] or list(PLANS):
        shape(level)
