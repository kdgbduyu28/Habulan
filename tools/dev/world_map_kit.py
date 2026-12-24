"""Draws levels as plain rooms on a character grid; the make_worldN.py scripts use it.

Height characters: . ^ = % @ are floors at h0..h4, ~ is water, a space is a pit. Plank bridges run
n-s / e-w: o/O at h0, b/B h1, d/D h2, v/V h3, w/W h4. Order of work for a level: make_worldN.py,
shape_level.py (outdoor levels), png_gray.py (levels with a heightmap), then the tests.
"""
import json
import os
from collections import deque

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "levels")
LEGEND = {
    "#": {"piece": "wall"}, ".": {"piece": "floor"}, "^": {"piece": "floor", "h": 1},
    "=": {"piece": "floor", "h": 2}, "%": {"piece": "floor", "h": 3}, "@": {"piece": "floor", "h": 4},
    "~": {"piece": "water"},
    "b": {"piece": "bridge", "dir": "n", "h": 1}, "B": {"piece": "bridge", "dir": "e", "h": 1},
    "d": {"piece": "bridge", "dir": "n", "h": 2}, "D": {"piece": "bridge", "dir": "e", "h": 2},
    "o": {"piece": "bridge", "dir": "n", "h": 0}, "O": {"piece": "bridge", "dir": "e", "h": 0},
    "v": {"piece": "bridge", "dir": "n", "h": 3}, "V": {"piece": "bridge", "dir": "e", "h": 3},
    "w": {"piece": "bridge", "dir": "n", "h": 4}, "W": {"piece": "bridge", "dir": "e", "h": 4},
    " ": None,
}
HERO_GOODS = {"totoy": "wood", "nene": "metal_scraps", "teks": "spirit_dust"}


# Marker types whose `cells` become floor (at `h`) once their puzzle is solved.
APPEARS = {"swing_bridge", "crumble", "seal_floor", "root_bridge", "water_floor"}


class Map:
    def __init__(self, mid, name, w, h, seed, mood, objective, intro, level, notes, **keys):
        self.id, self.w, self.h = mid, w, h
        self.g = [["#"] * w for _ in range(h)]
        self.m, self.links, self.way, self.n, self.over = [], [], [], {}, {}
        self.head = {"id": mid, "name": name, "cell": 2.0, "kill_y": -10.0, "theme": "burrow", "seed": seed,
                     "extras_required": True, "hints_required": True}
        if intro:
            self.head["intro_dialogue"] = intro
        self.head["objective"] = objective
        self.head["notes"] = "%s, %dx%d, recommended level %d. %s" % (name, w, h, level, notes)
        self.head.update(keys)

    def room(self, x0, y0, x1, y1, ch="."):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.g[y][x] = ch

    def add(self, type_, at, id=None, **k):
        if id is None:
            self.n[type_] = self.n.get(type_, 0) + 1
            id = "%s_%d" % (type_, self.n[type_])
        self.m.append({"id": id, "type": type_, **k, "at": list(at)})
        return id

    def foe(self, kind, *cells, prefix=None, **k):
        out = []
        for c in cells:
            key = prefix or kind.split("_")[-1]
            self.n[key] = self.n.get(key, 0) + 1
            out.append(self.add("enemy", c, "%s_%d" % (key, self.n[key]), kind=kind, **k))
        return out

    def goal(self, text, at):
        """The next objective; the main trail (`path`) runs through these."""
        self.n["goal"] = self.n.get("goal", 0) + 1
        self.add("objective", at, "obj_%d" % self.n["goal"], order=self.n["goal"], text=text)
        self.way.append(tuple(at))

    def extra(self, hero, at, gold, **k):
        self.add("extra", at, "extra_" + hero, hero=hero, **k, reward={"gold": gold, HERO_GOODS[hero]: 3})

    def link(self, *pairs):
        self.links += [list(p) for p in pairs]

    def _h(self, c):
        x, y = c
        if not (0 <= x < self.w and 0 <= y < self.h):
            return None
        gate = next((m for m in self.m if m["type"] == "gate" and m["at"] == [x, y]), None)
        if gate and gate.get("style") == "bridge":
            return 0
        if (x, y) in self.over:
            return self.over[(x, y)]
        e = LEGEND[self.g[y][x]]
        return e.get("h", 0) if e and e["piece"] in ("floor", "bridge") else None

    def trail(self):
        start = next(tuple(m["at"]) for m in self.m if m["type"] == "start")
        end = next(tuple(m["at"]) for m in self.m if m["type"] == "exit")
        hops = {}
        for m in self.m:
            if m["type"] in ("bounce", "lift"):
                hops.setdefault(tuple(m["at"]), []).append(tuple(m["to"]))
            if m["type"] in APPEARS or (m["type"] == "hidden" and m.get("trail")):
                for c in m["cells"]:
                    self.over[tuple(c)] = m.get("h", 0)
        path = [start]
        for goal in self.way + [end]:
            here, came, todo = path[-1], {path[-1]: None}, deque([path[-1]])
            while todo and goal not in came:
                c = todo.popleft()
                near = [(c[0] + x, c[1] + y) for x, y in ((1, 0), (-1, 0), (0, 1), (0, -1))]
                for q in hops.get(c, []) + near:
                    if q in came or self._h(q) is None:
                        continue
                    if q in near and self._h(q) > self._h(c) + 1:
                        continue
                    came[q] = c
                    todo.append(q)
            if goal not in came:
                print("  %s: no way from %s to %s" % (self.id, here, goal))
                continue
            leg = []
            while goal != here:
                leg.append(goal)
                goal = came[goal]
            path += leg[::-1]
        seen = []
        for c in path:
            if c not in seen and self.g[c[1]][c[0]] in ".^=%@":
                seen.append(c)
        return seen

    def cells(self, x0, y0, x1, y1):
        """The open cells of a rectangle: what wind, fog and the like lie over."""
        return [[x, y] for y in range(y0, y1 + 1) for x in range(x0, x1 + 1) if self._h((x, y)) is not None or self.g[y][x] in " ~"]

    def mirror(self):
        """Flips the whole level left to right, so a familiar plan plays as a new place."""
        flip = lambda c, s=1: [self.w - s - c[0], c[1]]
        self.g = [row[::-1] for row in self.g]
        self.way = [tuple(flip(c)) for c in self.way]
        for m in self.m:
            m["at"] = flip(m["at"], max(1, m.get("size", 1)))
            if isinstance(m.get("to"), list):
                m["to"] = flip(m["to"])
            if "cells" in m:
                m["cells"] = [flip(c) for c in m["cells"]]
            if "facing" in m:
                m["facing"] = -m["facing"]
            if m.get("dir") in ("e", "w"):
                m["dir"] = "w" if m["dir"] == "e" else "e"

    def write(self):
        path = [list(c) for c in self.trail()]
        c = lambda v: json.dumps(v, ensure_ascii=False)
        body = ["\t%s: %s" % (c(k), c(v)) for k, v in self.head.items()]
        used = {ch for row in self.g for ch in row}
        body.append('\t"legend": ' + c({k: v for k, v in LEGEND.items() if k in used}))
        body.append('\t"grid": [\n' + ",\n".join("\t\t" + c("".join(r)) for r in self.g) + "\n\t]")
        body.append('\t"path": ' + c(path))
        body.append('\t"markers": [\n' + ",\n".join("\t\t" + c(m) for m in self.m) + "\n\t]")
        body.append('\t"links": ' + c(self.links))
        text = "{\n" + ",\n".join(body) + "\n}\n"
        json.loads(text)
        open(os.path.join(ROOT, self.id + ".json"), "w").write(text)
        print(self.id, "path", len(path), "markers", len(self.m))
