#!/usr/bin/env python3
"""Writes a level's visual heightmap, data/levels/<id>_height.png, from its layout JSON.

One 8-bit greyscale pixel per grid cell: black is 0 m, white is HeightField.MAX_M (8 m).
  - walkable, void and water cells are 0 (the builder snaps path edges to the floor anyway);
  - a wall cell is min(8, 1.2 x its Chebyshev distance in cells to the nearest walkable cell)
    plus seeded value noise of +-1.5 m (seed = the layout's `seed`), clamped to 0..8;
  - hut cells and every cell within 1 of a hut are 0, so huts stand on flat ground.
Visual only: collision, the solver and the navmesh never read it.

Stdlib only (zlib + struct), no Godot needed:
    python3 tools/dev/png_gray.py data/levels/1-1.json [more layouts...]

A NEW heightmap must be imported as Image, not as a texture (HeightField loads it with
`load(path) as Image`; a Texture2D would need a GPU readback on GLES exports). After the first
Godot import, edit data/levels/<id>_height.png.import so its [remap] section reads
    importer="image"
    type="Image"
(keep the uid line, delete path/dest_files and the [params] keys), then run
    Godot --headless --path . --import
to regenerate it (or pick Import As: Image in the editor's Import dock). Godot has no per-folder
import default; re-running this script on an existing PNG keeps its .import as is.
"""
import importlib
import json
import math
import os
import random
import struct
import sys
import zlib

MAX_M = 8.0
SLOPE = 1.2
NOISE_M = 1.5
NOISE_STEP = 4  # cells between value-noise lattice points
SOLID = {"hut", "balete", "well", "kalesa", "anito", "ruin", "giant_mushroom", "crystals", "acorn", "slipper",
         "matchbox", "spool", "spoon", "stall", "duwende_house", "music_box", "gears"}  # LevelLayout.solid_decor()
for _n in range(3, 7):  # later worlds name theirs beside their maps
    if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_world%d.py" % _n)):
        SOLID |= set(getattr(importlib.import_module("make_world%d" % _n), "SOLID_DECOR", []))
WALKABLE = {"floor", "ramp", "ladder", "crawl", "bridge"}


def write_png(path, width, height, pixels):
    """8-bit greyscale PNG; `pixels` is a list of rows of ints 0..255."""
    raw = b"".join(b"\x00" + bytes(row) for row in pixels)

    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 0, 0, 0, 0)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", ihdr))
        f.write(chunk(b"IDAT", zlib.compress(raw, 9)))
        f.write(chunk(b"IEND", b""))


def read_png_gray(path):
    """Reads back a PNG written by write_png: (width, height, rows)."""
    data = open(path, "rb").read()
    pos = 8
    width = height = 0
    idat = b""
    while pos < len(data):
        n = struct.unpack(">I", data[pos:pos + 4])[0]
        kind = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + n]
        if kind == b"IHDR":
            width, height = struct.unpack(">II", body[:8])
        elif kind == b"IDAT":
            idat += body
        pos += 12 + n
    raw = zlib.decompress(idat)
    rows = []
    for r in range(height):
        start = r * (width + 1)
        assert raw[start] == 0, "only filter 0 is supported"
        rows.append(list(raw[start + 1:start + 1 + width]))
    return width, height, rows


def _cells(layout):
    legend = layout["legend"]
    grid = layout["grid"]
    width = max(len(r) for r in grid)
    pieces = []
    for line in grid:
        row = []
        for c in range(width):
            entry = legend.get(line[c]) if c < len(line) else None
            row.append(entry["piece"] if isinstance(entry, dict) else "void")
        pieces.append(row)
    return width, len(grid), pieces


def _distances(width, depth, pieces):
    """Chebyshev distance (cells) from every cell to the nearest walkable cell (8-way BFS)."""
    inf = width + depth
    dist = [[inf] * width for _ in range(depth)]
    queue = []
    for r in range(depth):
        for c in range(width):
            if pieces[r][c] in WALKABLE:
                dist[r][c] = 0
                queue.append((c, r))
    head = 0
    while head < len(queue):
        c, r = queue[head]
        head += 1
        for dr in (-1, 0, 1):
            for dc in (-1, 0, 1):
                nc, nr = c + dc, r + dr
                if 0 <= nc < width and 0 <= nr < depth and dist[nr][nc] > dist[r][c] + 1:
                    dist[nr][nc] = dist[r][c] + 1
                    queue.append((nc, nr))
    return dist


def _noise(width, depth, seed):
    """Smooth value noise in -NOISE_M..NOISE_M: random lattice values, smoothstep-blended."""
    rng = random.Random(seed)
    gw = width // NOISE_STEP + 2
    gd = depth // NOISE_STEP + 2
    lattice = [[rng.uniform(-NOISE_M, NOISE_M) for _ in range(gw)] for _ in range(gd)]

    def at(c, r):
        x = c / NOISE_STEP
        y = r / NOISE_STEP
        x0, y0 = int(math.floor(x)), int(math.floor(y))
        tx, ty = x - x0, y - y0
        sx, sy = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
        a = lattice[y0][x0] + (lattice[y0][x0 + 1] - lattice[y0][x0]) * sx
        b = lattice[y0 + 1][x0] + (lattice[y0 + 1][x0 + 1] - lattice[y0 + 1][x0]) * sx
        return a + (b - a) * sy

    return at


def heights(layout):
    """Rows of metres (0..MAX_M), one per grid cell."""
    width, depth, pieces = _cells(layout)
    dist = _distances(width, depth, pieces)
    seed = layout.get("seed")
    noise = _noise(width, depth, int(seed) if isinstance(seed, (int, float)) else layout.get("id", ""))
    flat = set()
    for m in layout.get("markers", []):
        if m.get("type") not in SOLID:
            continue
        col, row = int(math.floor(m["at"][0])), int(math.floor(m["at"][1]))
        size = max(1, min(3, int(m.get("size", 1))))
        for r in range(row - 1, row + size + 1):
            for c in range(col - 1, col + size + 1):
                flat.add((c, r))
    out = []
    for r in range(depth):
        row = []
        for c in range(width):
            h = 0.0
            if pieces[r][c] == "wall" and (c, r) not in flat:
                h = min(MAX_M, SLOPE * dist[r][c]) + noise(c, r)
                h = max(0.0, min(MAX_M, h))
            row.append(h)
        out.append(row)
    return out


def write_for(layout_path):
    layout = json.load(open(layout_path))
    hs = heights(layout)
    pixels = [[int(round(h / MAX_M * 255)) for h in row] for row in hs]
    name = layout.get("heightmap") or "%s_height.png" % layout["id"]
    out = os.path.join(os.path.dirname(os.path.abspath(layout_path)), name)
    write_png(out, len(pixels[0]), len(pixels), pixels)
    return out


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    for p in sys.argv[1:]:
        print(write_for(p))
