#!/usr/bin/env python3
"""Adds a come-back-later ledge to a finished level: a 3x3 shelf cut into the rocks, out of
jumping reach, with a chest, and an anchor on the ground in front of it that needs a world reward.

    python3 tools/dev/add_ledge.py 1-2 hook '{"gold": 90, "wood": 4}' [skip]

`skip` passes over that many of the best spots. Then run png_gray.py on outdoor levels and
check_levels.gd. Prints the spot it chose; does nothing if the level has an anchor of that type.
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
H = 3
DOORS = ("echo_door",)


def write(path, text, d, char):
    """Rewrites only the grid, the markers and (if needed) the legend, so the file keeps its form."""
    one = lambda v: json.dumps(v, ensure_ascii=False)
    rows = lambda key, vals: re.compile(r'\n\t"%s": \[.*?\n\t\]' % key, re.S).sub(
        lambda _: '\n\t"%s": [\n' % key + ",\n".join("\t\t" + one(v) for v in vals) + "\n\t]", text, count=1)
    text = rows("grid", d["grid"])
    text = rows("markers", d["markers"])
    if char not in json.loads(text)["legend"]:
        text = re.sub(r'(\n\t"legend": \{)', lambda m: m.group(1) + '\n\t\t%s: {"piece": "floor", "h": %d},' % (one(char), H), text, count=1)
    after = json.loads(text)
    assert after["grid"] == d["grid"] and after["markers"] == d["markers"] and after["legend"] == d["legend"]
    open(path, "w").write(text)


def main(level, kind, contents, skip=0):
    path = os.path.join(ROOT, "data/levels/%s.json" % level)
    text = open(path).read()
    d = json.loads(text)
    if any(m["type"] == kind for m in d["markers"]):
        return print(level, "already has a", kind)
    g = [list(r) for r in d["grid"]]
    w, h = len(g[0]), len(g)
    low = {c for c, e in d["legend"].items() if e and e.get("piece") == "floor" and not e.get("h")}
    wall = {c for c, e in d["legend"].items() if e and e.get("piece") == "wall"}
    busy = []
    for m in d["markers"]:
        s = max(1, int(m.get("size", 1)))
        for c in [m.get("at"), m.get("to"), *(m.get("cells") or [])]:
            if isinstance(c, list):
                busy += [(c[0] + i, c[1] + j) for i in range(s) for j in range(s)]
    path_cells = [tuple(c["at"] if isinstance(c, dict) else c) for c in d.get("path", [])]
    at = lambda x, y: g[y][x] if 0 <= x < w and 0 <= y < h else "?"
    far = lambda c, cells: min([max(abs(c[0] - a), abs(c[1] - b)) for a, b in cells] or [99])
    spots = []
    for cy in range(2, h - 2):
        for cx in range(2, w - 2):
            if any(at(cx + i, cy + j) not in wall for i in (-1, 0, 1) for j in (-1, 0, 1)):
                continue
            for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                sx, sy = -dy, dx
                # Rock on the other three sides (so it can't be walked onto), open ground in front.
                ring = [(cx + i, cy + j) for i in range(-2, 3) for j in range(-2, 3) if max(abs(i), abs(j)) == 2]
                front = [(cx + 2 * dx + k * sx, cy + 2 * dy + k * sy) for k in (-1, 0, 1)]
                if any(at(*c) not in wall for c in ring if c not in front) or any(at(*c) not in low for c in front):
                    continue
                for reach in (5, 4):
                    lane = [(cx + n * dx, cy + n * dy) for n in range(2, reach + 1)]
                    if all(at(*c) in low for c in lane) and far(lane[-1], busy) >= 2 and far((cx, cy), busy) >= 3:
                        spots.append((min(far(lane[-1], path_cells), 6), reach, -cy, cx, (cx, cy), lane[-1], (dx, dy)))
                        break
    spots.sort(reverse=True)
    if len(spots) <= skip:
        return print(level, "has no room")
    (cx, cy), anchor, (dx, dy) = spots[skip][4:]
    char = next((c for c, e in d["legend"].items() if e and e.get("piece") == "floor" and e.get("h") == H), "%")
    d["legend"][char] = {"piece": "floor", "h": H}
    for j in (-1, 0, 1):
        for i in (-1, 0, 1):
            g[cy + j][cx + i] = char
    d["grid"] = ["".join(r) for r in g]
    way = {"id": "%s_ledge" % kind, "type": kind, "at": list(anchor), "to": [cx + dx, cy + dy]}
    if kind in DOORS:
        # A door stands against the rock and faces out; its twin on the shelf faces in.
        turn = {(0, 1): 0, (0, -1): 180, (1, 0): 90, (-1, 0): 270}[(dx, dy)]
        way.update(at=[cx + 2 * dx, cy + 2 * dy], facing=turn, to_facing=(turn + 180) % 360)
    d["markers"] += [
        way,
        {"id": "sec_%s" % kind, "type": "chest", "at": [cx - dx, cy - dy], "secret": True, "contents": contents}]
    write(path, text, d, char)
    print(level, kind, "from", anchor, "to", (cx, cy))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], json.loads(sys.argv[3]), int(sys.argv[4]) if len(sys.argv) > 4 else 0)
