#!/usr/bin/env python3
"""Draws World 5's six levels (the Forgotten Village) as plain rooms: data/levels/5-*.json.

    python3 tools/dev/make_world5.py [5-1 ...]      # overwrites them, unshaped
    python3 tools/dev/shape_level.py 5-1 ...        # bends trails, adds set pieces and islands
    python3 tools/dev/png_gray.py data/levels/5-1.json ...   # hills (not 5-D and 5-B)

Then run the tests (tests/integration/test_world5.gd). world_map_kit.py explains the characters.
The village stands at h1, so that streets under a `flood` (water, h0) lie one step down.
"""
import sys

import world_map_kit
from world_map_kit import Map

world_map_kit.APPEARS |= {"flood", "sink_stone"}

SOLID_DECOR = ["tile_house", "dark_house", "chapel", "bell_tower", "tomb", "pew", "table", "column"]
OPEN_DECOR = ["sunken_roof", "capiz_lamp", "fishpot"]  # `home` is left out: its cells keep their shape
PLANS = {
    "5-1": {"mood": "blue_hour", "carve": 0.35, "grow": 0.3, "islands": 3, "landmarks": []},
    "5-2": {"mood": "bell_square", "carve": 0.35, "grow": 0.3, "islands": 3, "landmarks": []},
    "5-3": {"mood": "old_homes", "carve": 0.25, "grow": 0.2, "islands": 2, "landmarks": []},
    "5-4": {"mood": "ghost_lake", "carve": 0.3, "grow": 0.25, "islands": 0, "landmarks": []},
    "5-D": {"mood": "sunken_shrine", "pillars": 10, "landmarks": []},
    "5-B": {"mood": "moon_isle", "open_sky": True, "landmarks": []},
}
# Houses and the like, on the wall cells nearest their target: (type, size, col, row[, facing]).
HOUSES = {
    "5-1": [("tile_house", 3, 17, 10), ("dark_house", 3, 22, 11), ("dark_house", 3, 29, 12), ("tile_house", 3, 47, 28, 180),
            ("dark_house", 3, 52, 28, 180), ("tile_house", 3, 58, 28, 180), ("tile_house", 3, 50, 16), ("dark_house", 3, 55, 16),
            ("tile_house", 3, 29, 39, 90), ("chapel", 3, 85, 18, -90), ("tile_house", 3, 5, 13), ("dark_house", 3, 66, 34, 180)],
    "5-2": [("chapel", 3, 11, 14), ("tile_house", 3, 35, 38, 180), ("tile_house", 3, 50, 38, 180), ("dark_house", 3, 61, 22, -90),
            ("dark_house", 3, 24, 31, 90), ("tile_house", 3, 24, 14, 90), ("dark_house", 3, 56, 9), ("tile_house", 3, 66, 42, 180),
            ("tile_house", 3, 76, 42, 180)],
    "5-3": [("tile_house", 3, 12, 35), ("dark_house", 3, 36, 19), ("tile_house", 3, 58, 14), ("dark_house", 3, 36, 30, 180),
            ("dark_house", 3, 78, 27), ("tile_house", 3, 37, 6, 90), ("tile_house", 3, 58, 22, -90), ("dark_house", 3, 85, 34, -90)],
    "5-4": [("tile_house", 3, 4, 10), ("dark_house", 3, 9, 35, 180)],
}
W5 = dict(theme="village")


class Village(Map):
    """A Map whose main trail also goes through mirrors and rides ferries, both ways."""

    def trail(self):
        extra = []
        for m in self.m:
            if m["type"] == "mirror":
                extra.append({"type": "lift", "at": m["at"], "to": next(o["at"] for o in self.m if o["id"] == m["to"])})
            elif m["type"] == "ferry":
                extra += [{"type": "lift", "at": m["at"], "to": m["to"]}, {"type": "lift", "at": m["to"], "to": m["at"]}]
        self.m += extra
        path = super().trail()
        self.m = self.m[: len(self.m) - len(extra)]
        return path

    def flood(self, id, x0, y0, x1, y1, *sources, more=()):
        """Water over a sunken floor, drained by `sources`; `more` adds rectangles."""
        cells = []
        for r in ((x0, y0, x1, y1),) + tuple(more):
            self.room(*r, "~")
            cells += [[x, y] for y in range(r[1], r[3] + 1) for x in range(r[0], r[2] + 1) if [x, y] not in cells]
        self.add("flood", cells[0], id, cells=cells, h=0)
        self.link(*[(s, id) for s in sources])

    def sluice(self, at, id, hint, facing=0, **k):
        self.add("sluice", at, id, facing=facing, **k)
        self.add("hint", hint, "hint_" + id, kind="glow")

    def bells(self, group, hint, *spots):
        """Posts to ring in the order given."""
        for i, at in enumerate(spots):
            self.add("echo_bell", at, "%s_%d" % (group, i + 1), group=group, order=i + 1)
        self.add("hint", hint, "hint_" + group, kind="glow")
        return ["%s_%d" % (group, i + 1) for i in range(len(spots))]

    def mirrors(self, id, sign, a, b, fa=0, fb=0, sources=()):
        self.add("mirror", a, id + "_a", to=id + "_b", sign=sign, facing=fa)
        self.add("mirror", b, id + "_b", to=id + "_a", sign=sign, facing=fb)
        self.link(*[(s, id + e) for s in sources for e in ("_a", "_b")])


    def home(self, id, x0, y0, x1, y1):
        """The inside of a house: boards and plastered walls over this room's floor."""
        cells = [[x, y] for y in range(y0, y1 + 1) for x in range(x0, x1 + 1) if self.g[y][x] not in "#~ "]
        self.add("home", cells[0], id, cells=cells)

    def stand(self, kind, facing, *cells):
        """One-cell pieces that block the way (on wall cells, as the validator asks)."""
        for x, y in cells:
            self.room(x, y, x, y, "#")
            self.add(kind, (x, y), "%s_%d_%d" % (kind, x, y), size=1, facing=facing)

    def houses(self):
        """Stands HOUSES on solid ground beside the ways, looking at the nearest open cell."""
        taken = {(m["at"][0] + x, m["at"][1] + y) for m in self.m if m.get("size") for x in range(m["size"]) for y in range(m["size"])}
        for i, (kind, size, tc, tr, *face) in enumerate(HOUSES.get(self.id, [])):
            best = None
            for r in range(max(1, tr - 6), min(self.h - size, tr + 7)):
                for c in range(max(1, tc - 6), min(self.w - size, tc + 7)):
                    cells = {(c + x, r + y) for x in range(size) for y in range(size)}
                    if cells & taken or any(self.g[y][x] != "#" for x, y in cells):
                        continue
                    ring = [(x, y) for x in range(c - 1, c + size + 1) for y in range(r - 1, r + size + 1)
                            if 0 <= x < self.w and 0 <= y < self.h and self.g[y][x] not in "# "]
                    d = abs(c - tc) + abs(r - tr) + (0 if ring else 5)
                    if best is None or d < best[0]:
                        best = (d, c, r, cells)
            if best is None:
                print("  %s: no room for house %d" % (self.id, i))
                continue
            _, c, r, cells = best
            taken |= cells
            self.add(kind, (c, r), "house_%d" % i, size=size, facing=face[0] if face else 0)

    def write(self):
        self.houses()
        super().write()


def folk(m, at, id, name, color, facing, **k):
    m.add("npc", at, id, look=id, npc_id=id, name=name, color=color, dialogue="npc_" + id, facing=facing, **k)


def lamps(m, *spots):
    for at in spots:
        m.add("capiz_lamp", at)


def level_5_1():
    m = Village("5-1", "Flooded Main Street", 88, 48, 5101, "blue_hour", "Drain the main street", "intro_5_1", 17,
                "One street, west to east, that has to be uncovered a stretch at a time. The first sluice stands at the end of the north "
                "walk; behind the drained stretch is the market (gated fight). The second stretch needs two sluices: over the rooftops to "
                "the north, and round the canal court to the south (elite). Side quest: the postman's letter behind the market. Extras: "
                "Totoy's cracked wall by the post room, Nene's far switch off the north walk, Teks's hidden slabs south of the last square. "
                "Secrets: a roof chest, a folklore page in the back lane, a yard behind an echo door.", heightmap="5-1_height.png", **W5)
    F = "^"
    m.room(3, 18, 13, 29, F); m.room(14, 18, 26, 20, F); m.room(17, 27, 33, 29, F)
    m.add("start", (5, 24), "start", facing=-90)
    folk(m, (10, 20), "mang_ambo", "Mang Ambo", "#4a6a9c", 0, offers=["s_letter"], claims=["s_letter"])
    m.add("fishpot", (5, 28)); m.add("bangka", (9, 28), "boat_a", facing=30)
    m.goal("Follow the north walk to the sluice", (16, 19)); m.add("checkpoint", (12, 23), "cp1")
    m.foe("mist_shade", (20, 19), (24, 20))
    m.sluice((25, 18), "sluice_a", (23, 18)); m.goal("Turn the sluice wheel", (25, 19))
    m.flood("street_a", 14, 21, 34, 26, "sluice_a")
    m.goal("Walk down the drained street", (30, 23)); m.foe("drowned_husk", (22, 28), (30, 28))
    # Behind the market: the post room.
    m.room(20, 30, 20, 31, F); m.room(15, 32, 27, 38, F)
    m.add("quest_item", (16, 37), "letter", item="last_letter", quest="s_letter", name="the last letter")
    m.foe("drowned_husk", (23, 36)); m.foe("mist_shade", (18, 34))
    m.room(28, 35, 28, 35, F); m.add("barrier", (28, 35), "bar_totoy", material="cracked"); m.room(29, 33, 32, 37, F); m.extra("totoy", (31, 35), 100)
    m.add("hint", (27, 34), "hint_bar", kind="scratch", dir="e")
    m.room(27, 18, 28, 20, "~"); m.room(29, 18, 31, 19, F); m.add("switch", (30, 18), "sw_nene", accepts=["shot"]); m.add("hint", (29, 18), "hint_sw", kind="glow")
    m.room(18, 17, 18, 17, F); m.add("gate", (18, 17), "gate_nene"); m.room(15, 14, 20, 16, F); m.extra("nene", (16, 15), 100); m.link(("sw_nene", "gate_nene"))
    m.stand("table", 90, (18, 36), (24, 34), (24, 37))
    m.home("home_post", 15, 32, 27, 38)
    # The market.
    m.room(35, 23, 35, 24, F); m.room(36, 15, 46, 32, F)
    m.add("gate", (35, 23), "mk_in_a"); m.add("gate", (35, 24), "mk_in_b")
    m.room(40, 14, 40, 14, F); m.add("gate", (40, 14), "mk_north"); m.room(46, 13, 46, 14, F); m.add("gate", (46, 14), "mk_lane")
    m.room(40, 33, 40, 34, F); m.add("gate", (40, 33), "mk_south")
    m.goal("Clear the old market", (38, 23))
    g = m.foe("drowned_husk", (43, 19), (43, 28)) + m.foe("mist_shade", (40, 18), (39, 29)) + m.foe("bell_wraith", (45, 24))
    m.add("encounter", (37, 24), "market_fight", enemies=g, gates=["mk_in_a", "mk_in_b", "mk_north", "mk_lane", "mk_south"])
    m.add("checkpoint", (41, 23), "cp2"); lamps(m, (37, 16), (45, 31)); m.add("fishpot", (44, 16)); m.room(38, 30, 38, 30, "#"); m.add("well", (38, 30), "well")
    # Over the roofs.
    m.room(40, 13, 40, 13, "="); m.room(40, 12, 40, 12, "%"); m.room(28, 5, 65, 11, "~")
    m.room(37, 7, 44, 11, "%"); m.room(48, 6, 54, 11, "%"); m.room(58, 6, 64, 11, "%"); m.room(29, 6, 33, 10, "%")
    m.room(45, 9, 47, 9, "V"); m.room(55, 8, 57, 8, "V"); m.room(34, 8, 36, 8, "V")
    m.goal("Cross the rooftops", (43, 9)); m.foe("mist_shade", (50, 8), (60, 10)); m.foe("bell_wraith", (53, 10))
    m.sluice((62, 7), "sluice_b", (60, 7)); m.goal("Turn the rooftop sluice", (62, 8))
    m.add("chest", (31, 7), "sec_roof", secret=True, contents={"gold": 70, "echo_fragments": 3})
    m.room(47, 12, 64, 13, F); m.room(61, 14, 63, 15, F); m.add("folklore", (62, 15), "sec_page", page="page_plate", secret=True); m.foe("drowned_husk", (55, 13))
    m.goal("Drop into the back lane", (50, 12)); m.way.append((46, 13))
    # The canal court.
    m.room(34, 35, 62, 45, "~"); m.room(36, 35, 44, 39, F); m.room(35, 42, 43, 45, F); m.room(47, 40, 56, 45, F); m.room(59, 40, 62, 45, F); m.room(56, 35, 62, 37, F)
    m.room(39, 40, 39, 41, "b"); m.room(44, 43, 46, 43, "B"); m.room(57, 42, 58, 42, "B"); m.room(60, 38, 60, 39, "b"); m.room(45, 37, 55, 37, "B")
    m.goal("Go round the canal court", (40, 37)); m.add("checkpoint", (41, 36), "cp3"); m.way.append((41, 43))
    m.foe("drowned_husk", (52, 42), prefix="elite", elite=True); m.foe("mist_shade", (49, 44), (55, 41)); m.foe("bell_wraith", (59, 36))
    m.sluice((61, 44), "sluice_c", (59, 44)); m.goal("Turn the canal sluice", (61, 43)); m.way.append((58, 36))
    m.add("bangka", (37, 44), "boat_b", facing=70); lamps(m, (56, 45))
    # The second stretch, and the last square.
    m.flood("street_b", 47, 21, 64, 26, "sluice_b", "sluice_c")
    m.goal("Follow the street to its end", (56, 23)); m.room(65, 15, 84, 32, F); m.add("checkpoint", (66, 23), "cp4")
    m.foe("drowned_husk", (73, 27), (78, 19)); m.foe("mist_shade", (74, 21), (79, 28)); m.foe("bell_wraith", (77, 24))
    m.add("memory", (69, 17), "memory", dialogue="memory_5_1", target="village_memory", people=3, facing=0)
    lamps(m, (67, 20), (67, 27), (80, 22)); m.goal("Go on to the bell tower", (76, 24))
    m.add("echo_door", (78, 16), "door", to=[77, 11], facing=0, to_facing=180); m.room(73, 7, 82, 12, F); m.add("chest", (75, 8), "sec_door", secret=True, contents={"gold": 130, "heart_piece": 1})
    m.room(71, 33, 79, 42, "~"); m.add("hidden", (75, 33), "hid_teks", cells=[[75, y] for y in range(33, 38)], h=1); m.room(73, 38, 77, 40, F); m.extra("teks", (75, 39), 100)
    m.add("exit", (83, 24), "exit"); m.write()


def level_5_2():
    m = Village("5-2", "Bell Tower Square", 88, 48, 5202, "bell_square", "Ring the four bells in order", "intro_5_2", 17,
                "A square with a bell at each corner, two of them cut off by water. West, the chapel yard (gated fight) holds the sluice for "
                "one; east, the school terraces climb four steps to the other (elite wraith and its helpers). Four bells in the order "
                "they show open the way north, up through the tower yard and out over the roofs. Side quest: Lola Auring's star on the "
                "roofs. Extras: Totoy's heavy block in the square, Nene's rope in the yard, Teks's hidden slabs off the top terrace. "
                "Secrets: a page behind the chapel, a yard behind an echo door.", heightmap="5-2_height.png", **W5)
    F = "^"
    m.room(39, 41, 48, 46, F); m.room(43, 37, 44, 40, F); m.room(28, 14, 59, 36, F); m.room(42, 21, 44, 23, "#")
    m.add("bell_tower", (42, 21), "tower", size=3, facing=0)
    m.add("start", (44, 45), "start", facing=0); folk(m, (40, 34), "lola_auring", "Lola Auring", "#8a62b8", 180, offers=["s_lantern"], claims=["s_lantern"])
    m.goal("Look round the square", (43, 35)); m.add("checkpoint", (45, 35), "cp1")
    square = m.bells("square", (32, 32), (33, 33), (55, 16), (31, 16), (55, 33))
    m.flood("moat_w", 28, 20, 37, 21, "sluice_w", more=((36, 14, 37, 19),)); m.flood("moat_e", 50, 20, 59, 21, "sluice_e", more=((50, 14, 51, 19),))
    m.foe("mist_shade", (38, 30), (50, 29)); m.foe("drowned_husk", (47, 18), (57, 25))
    lamps(m, (39, 27), (48, 27), (39, 18), (48, 33)); m.add("bunting", (43, 31), "bunting", facing=0)
    # The chapel yard.
    m.room(22, 27, 27, 28, F); m.room(6, 19, 21, 38, F); m.add("gate", (22, 27), "yard_a"); m.add("gate", (22, 28), "yard_b")
    m.goal("Clear the chapel yard", (18, 28))
    g = m.foe("drowned_husk", (12, 26), (15, 34)) + m.foe("mist_shade", (10, 30), (17, 23)) + m.foe("bell_wraith", (9, 34), (13, 22))
    m.add("encounter", (20, 28), "yard_fight", enemies=g, gates=["yard_a", "yard_b"])
    m.add("checkpoint", (19, 30), "cp2"); m.sluice((8, 21), "sluice_w", (10, 21)); m.goal("Turn the chapel sluice", (9, 22))
    for i, at in enumerate(((8, 26), (8, 28), (11, 28), (14, 30), (11, 32))):
        m.add("grave", at, "grave_%d" % i, facing=90)
    m.add("memory", (18, 36), "memory", dialogue="memory_5_2", target="village_memory", people=3, facing=180)
    m.add("switch", (7, 37), "rope_nene", style="rope"); m.add("hint", (8, 37), "hint_rope", kind="glow")
    m.room(14, 39, 14, 39, F); m.add("gate", (14, 39), "gate_nene"); m.room(11, 40, 18, 43, F); m.extra("nene", (13, 42), 100); m.link(("rope_nene", "gate_nene"))
    m.room(4, 24, 5, 24, F); m.room(2, 21, 4, 25, F); m.add("folklore", (3, 22), "sec_page", page="page_underbell", secret=True)
    # The school terraces.
    m.room(60, 27, 64, 28, F); m.room(65, 33, 82, 39, F); m.room(65, 28, 65, 32, F); m.room(66, 27, 82, 32, "="); m.room(66, 21, 82, 26, "%"); m.room(66, 15, 82, 20, "@")
    for x0, y, x1 in ((66, 32, 76), (71, 26, 82), (66, 20, 77)):  # each step is climbed at its own end
        m.room(x0, y, x1, y, "#")
    m.goal("Climb the school terraces", (67, 35)); m.way.append((80, 30)); m.add("checkpoint", (70, 36), "cp3")
    m.foe("mist_shade", (74, 36), (74, 29)); m.foe("drowned_husk", (78, 37)); m.foe("bell_wraith", (74, 23), prefix="elite", elite=True); m.foe("mist_shade", (71, 24), (77, 23)); m.foe("drowned_husk", (70, 17))
    m.way.append((68, 24)); m.sluice((68, 16), "sluice_e", (70, 16)); m.goal("Turn the terrace sluice", (69, 17)); lamps(m, (81, 34), (67, 29), (81, 22), (72, 16))
    m.room(83, 17, 84, 17, "~"); m.room(70, 5, 80, 14, "~"); m.room(73, 6, 77, 8, "@"); m.add("hidden", (75, 14), "hid_teks", cells=[[75, y] for y in range(14, 8, -1)], h=4); m.extra("teks", (75, 7), 100)
    # Ring them, and up through the tower yard.
    m.goal("Ring the four bells in the order they show", (55, 33)); m.way += [(33, 33), (55, 16), (31, 16), (55, 33)]
    m.room(43, 13, 44, 13, F); m.add("gate", (43, 13), "north_a", mode="all"); m.add("gate", (44, 13), "north_b", mode="all")
    m.link(*[(b, "north_" + s) for b in square for s in "ab"])
    m.room(39, 9, 47, 12, F); m.room(48, 7, 54, 12, "="); m.room(46, 3, 54, 6, "%"); m.room(34, 3, 45, 7, "@")
    m.goal("Go up through the tower yard", (43, 11)); m.add("checkpoint", (41, 11), "cp4")
    m.foe("bell_wraith", (52, 9)); m.foe("mist_shade", (50, 5), (38, 5)); m.foe("drowned_husk", (47, 4))
    m.room(22, 2, 33, 9, "~"); m.room(29, 5, 33, 5, "W"); m.room(23, 3, 28, 8, "@"); m.room(19, 5, 22, 5, "W"); m.room(8, 3, 18, 8, "@")
    m.goal("Cross the roofs", (27, 5)); m.add("quest_item", (24, 8), "star", item="capiz_star", quest="s_lantern", name="the capiz star")
    m.foe("bell_wraith", (13, 5)); m.goal("Go down to the old homes", (12, 6)); m.add("exit", (9, 4), "exit"); lamps(m, (17, 7))
    m.add("block", (34, 27), "blk_totoy", weight="heavy"); m.add("plate", (34, 30), "plate_totoy", block="blk_totoy")
    m.room(30, 37, 30, 37, F); m.add("gate", (30, 37), "gate_totoy"); m.room(27, 38, 33, 41, F); m.extra("totoy", (29, 40), 100); m.link(("plate_totoy", "gate_totoy"))
    m.add("echo_door", (58, 35), "door", to=[61, 40], facing=180, to_facing=0); m.room(57, 39, 63, 44, F); m.add("chest", (59, 43), "sec_door", secret=True, contents={"gold": 130, "echo_fragments": 6})
    m.write()


def level_5_3():
    m = Village("5-3", "Old Homes", 88, 48, 5303, "old_homes", "Find a way through the old homes", "intro_5_3", 18,
                "Houses with no road between them, joined by mirrors: step into one, come out of the one with its colour and sign. The first "
                "mirror crosses to a house in the water, whose sluice drains the lane to the courtyard (gated fight with mirror doubles). "
                "Three garden bells (elite) clear the glass in the grandmother's house; two more mirrors and a last sluice reach the lower "
                "yard. Side quest: the lady's name, first half on the family portrait. Extras: Totoy's cracked wall in the first "
                "house, Nene's far switch west of the second, Teks's hidden slabs east of the fifth. Secrets: a balcony by mirror, "
                "a shed behind an echo door.", heightmap="5-3_height.png", **W5)
    F = "^"
    m.room(3, 37, 10, 45, F); m.room(11, 39, 20, 42, F); m.room(21, 34, 31, 45, F); m.room(20, 34, 20, 38, "#"); m.room(20, 43, 20, 45, "#")
    m.add("start", (5, 43), "start", facing=-90); folk(m, (8, 39), "ate_perla", "Ate Perla", "#3aa8a0", 0, offers=["s_true_name"], claims=["s_true_name"])
    m.goal("Go into the first house", (17, 41)); m.add("checkpoint", (12, 41), "cp1")
    m.foe("drowned_husk", (17, 40)); m.foe("mist_shade", (14, 40), (26, 38), (28, 43)); m.room(24, 40, 26, 40, "#"); m.room(26, 34, 26, 35, "#")
    m.goal("Step into the blue mirror", (29, 36)); m.mirrors("moon", 0, (29, 36), (31, 24)); m.add("hint", (28, 37), "hint_moon", kind="glow")
    m.room(32, 43, 32, 43, F); m.add("barrier", (32, 43), "bar_totoy", material="cracked"); m.room(33, 41, 37, 45, F); m.extra("totoy", (35, 43), 110); m.add("hint", (31, 42), "hint_bar", kind="scratch", dir="e")
    # The house in the water.
    m.room(12, 20, 21, 31, "~"); m.room(22, 22, 33, 30, F); m.room(26, 26, 28, 26, "#"); m.foe("mirror_double", (28, 28)); m.foe("mist_shade", (24, 28))
    m.sluice((23, 23), "sluice_lane", (25, 23)); m.goal("Turn the sluice in the second house", (24, 24))
    m.room(14, 24, 16, 26, F); m.add("switch", (15, 25), "sw_nene", accepts=["shot"]); m.add("hint", (15, 24), "hint_sw", kind="glow")
    m.flood("lane", 34, 25, 41, 28, "sluice_lane"); m.goal("Follow the drained lane", (38, 26))
    # The courtyard.
    m.room(42, 26, 42, 27, F); m.room(43, 18, 55, 32, F); m.add("gate", (42, 26), "yard_a"); m.add("gate", (42, 27), "yard_b")
    m.room(48, 14, 48, 17, F); m.add("gate", (48, 17), "yard_n"); m.room(48, 33, 48, 35, F); m.add("gate", (48, 33), "yard_s")
    m.goal("Clear the courtyard", (45, 26)); g = m.foe("mirror_double", (52, 22), (52, 30)) + m.foe("mist_shade", (47, 20), (47, 30)) + m.foe("bell_wraith", (54, 26))
    m.add("encounter", (44, 26), "yard_fight", enemies=g, gates=["yard_a", "yard_b", "yard_n", "yard_s"]); m.add("checkpoint", (48, 25), "cp2")
    m.room(50, 25, 50, 25, "#"); m.add("well", (50, 25), "well"); lamps(m, (44, 19), (54, 19), (44, 31))
    m.room(56, 29, 56, 29, F); m.add("gate", (56, 29), "gate_nene"); m.room(57, 28, 60, 30, F); m.extra("nene", (59, 29), 110); m.link(("sw_nene", "gate_nene"))
    # The garden and its three bells.
    m.room(38, 36, 58, 45, "~"); m.room(44, 36, 53, 40, F); m.room(39, 41, 47, 45, F); m.room(50, 42, 57, 45, F); m.room(48, 43, 49, 43, "B"); m.room(55, 38, 57, 40, F); m.room(54, 39, 54, 39, "B"); m.room(56, 41, 56, 41, "b")
    m.goal("Ring the garden's three bells", (48, 38)); garden = m.bells("garden", (50, 39), (51, 38), (41, 43), (56, 43)); m.way += [(51, 38), (41, 43), (56, 43)]
    m.foe("mirror_double", (45, 42), prefix="elite", elite=True); m.foe("mist_shade", (42, 45), (46, 39)); m.foe("drowned_husk", (53, 44)); m.add("checkpoint", (47, 37), "cp3")
    # The grandmother's house.
    m.room(42, 4, 56, 13, F); m.room(50, 4, 50, 8, "#"); m.room(51, 4, 56, 7, "="); m.room(46, 9, 47, 10, "#"); m.foe("bell_wraith", (53, 11)); m.foe("mist_shade", (45, 11))
    m.goal("Go through the grandmother's house", (48, 12)); m.add("memory", (54, 5), "portrait", dialogue="name_portrait", target="true_name", people=0, look="portrait", facing=0)
    m.add("memory", (44, 12), "memory", dialogue="memory_5_3", target="village_memory", people=2, facing=90)
    m.goal("Step into the amber mirror", (44, 6)); m.mirrors("ray", 1, (44, 6), (66, 6), sources=garden); m.add("hint", (45, 7), "hint_ray", kind="glow")
    # Two houses and the lower yard.
    m.room(64, 4, 74, 13, F); m.room(69, 9, 70, 10, "#"); m.foe("mirror_double", (70, 7)); m.add("checkpoint", (67, 8), "cp4")
    m.goal("Step into the violet mirror", (72, 6)); m.mirrors("wave", 2, (72, 6), (66, 20)); m.mirrors("leaf", 3, (65, 12), (81, 6), 90)
    m.room(78, 5, 84, 10, "="); m.add("folklore", (83, 9), "sec_page", page="page_mirror", secret=True); m.add("chest", (79, 9), "sec_leaf", secret=True, contents={"gold": 80, "echo_fragments": 4})
    m.room(64, 18, 76, 26, F); m.room(70, 21, 71, 23, "#"); m.foe("mirror_double", (69, 24), (74, 24)); m.sluice((74, 19), "sluice_yard", (72, 19)); m.goal("Turn the last sluice", (74, 20))
    m.flood("yard_steps", 67, 27, 71, 31, "sluice_yard"); m.room(60, 32, 84, 45, F); m.goal("Go down to the lower yard", (69, 33)); m.add("checkpoint", (67, 34), "cp5")
    m.foe("drowned_husk", (72, 38), (78, 41), (66, 42)); m.foe("bell_wraith", (76, 36)); m.foe("mist_shade", (80, 36)); lamps(m, (63, 33), (74, 34), (82, 40))
    m.room(77, 22, 80, 22, "~"); m.room(77, 19, 80, 25, "~"); m.add("hidden", (77, 22), "hid_teks", cells=[[x, 22] for x in range(77, 81)], h=1); m.room(81, 20, 84, 24, F); m.extra("teks", (83, 22), 110)
    m.goal("Go on to the lake", (76, 42)); m.add("exit", (82, 43), "exit")
    m.stand("table", 90, (23, 36), (29, 40), (24, 43), (31, 29), (53, 9), (44, 10), (67, 11), (72, 11), (67, 22), (74, 22))
    for i, r in enumerate(((21, 34, 31, 45), (22, 22, 33, 30), (42, 4, 56, 13), (64, 4, 74, 13), (64, 18, 76, 26))):
        m.home("home_%d" % i, *r)
    m.add("echo_door", (6, 38), "door", to=[9, 31], facing=0, to_facing=180); m.room(4, 26, 10, 32, F); m.add("chest", (6, 28), "sec_door", secret=True, contents={"gold": 100, "crystal_shards": 6})
    m.write()


def level_5_4():
    m = Village("5-4", "Ghost Lake Pier", 88, 48, 5404, "ghost_lake", "Cross the lake and find the locket", "intro_5_4", 19,
                "Islands on a moonlit lake. A ferry from the pier to the old boats; a sluice there lifts the water off a causeway north to "
                "the graveyard; its three bells open the tomb gate (gated fight, the shrine locket); a second ferry goes south to the last "
                "island (elite) and the shrine's mouth. Side quests: Kuya Dodong's little ferry (rope on the boats' island, pulley among "
                "the stones) to the secret landing, and the second half of the lady's name on the lake stone. Extras: Totoy's block in the "
                "graveyard, Nene's far switch off the boats' island, Teks's hidden slabs north of the shore.", heightmap="5-4_height.png", **W5)
    F = "^"
    m.room(12, 2, 85, 45, "~"); m.room(3, 14, 13, 34, F)
    m.add("start", (5, 30), "start", facing=-90); folk(m, (10, 22), "kuya_dodong", "Kuya Dodong", "#d8953a", -90, offers=["s_ferry"], claims=["s_ferry"])
    m.goal("Walk out on the pier", (12, 24)); m.add("checkpoint", (11, 26), "cp1"); lamps(m, (12, 20), (12, 28)); m.add("fishpot", (7, 33)); m.add("bangka", (6, 17), "boat_a", facing=-40)
    m.room(14, 24, 20, 25, "B"); m.room(21, 21, 27, 28, F); m.foe("mist_shade", (22, 22), (25, 27)); m.foe("bell_wraith", (26, 23))
    m.goal("Ride the ferry to the old boats", (26, 26)); m.add("ferry", (26, 26), "ferry_a", to=[35, 33], via=[[30, 28]])
    m.room(8, 9, 8, 13, "~"); m.room(4, 4, 12, 13, "~"); m.room(5, 4, 11, 8, F); m.add("hidden", (8, 13), "hid_teks", cells=[[8, y] for y in range(13, 8, -1)], h=1); m.extra("teks", (8, 6), 120)
    # The old boats.
    m.room(34, 27, 50, 40, F); m.room(41, 33, 43, 35, "~"); m.goal("Search the old boats", (38, 32)); m.add("checkpoint", (36, 31), "cp2")
    m.foe("drowned_husk", (40, 30), (46, 37), (38, 38)); m.foe("mist_shade", (45, 31), (48, 34)); m.foe("mirror_double", (47, 38))
    m.sluice((49, 39), "sluice_road", (47, 40)); m.goal("Turn the sluice by the boats", (48, 38))
    for i, (at, f) in enumerate((((36, 36), 20), ((44, 29), 80), ((40, 39), -30))):
        m.add("bangka", at, "wreck_%d" % i, facing=f)
    m.add("tool", (35, 39), "ferry_rope", look="rope", name="the ferry rope")
    m.room(52, 43, 54, 44, F); m.add("switch", (53, 43), "sw_nene", accepts=["shot"]); m.add("hint", (52, 43), "hint_sw", kind="glow"); m.room(30, 38, 33, 38, F); m.add("gate", (33, 38), "gate_nene"); m.room(28, 36, 31, 41, F); m.extra("nene", (29, 39), 120); m.link(("sw_nene", "gate_nene"))
    m.flood("causeway", 44, 17, 46, 26, "sluice_road"); m.goal("Walk the road out of the lake", (45, 22))
    # The graveyard.
    m.room(33, 5, 56, 16, F); m.goal("Ring the graveyard bells", (45, 14)); m.add("checkpoint", (44, 15), "cp3")
    bells = m.bells("lake", (50, 13), (51, 14), (36, 7), (53, 7)); m.way += [(51, 14), (36, 7), (53, 7)]
    m.foe("bell_wraith", (40, 8), (49, 9)); m.foe("mist_shade", (37, 13), (47, 6)); m.foe("drowned_husk", (42, 11), (54, 12)); lamps(m, (43, 6), (34, 15), (55, 15))
    for i, (x, y) in enumerate(((39, 11), (44, 8), (50, 10))):
        m.room(x, y, x + 1, y + 1, "#"); m.add("tomb", (x, y), "tomb_%d" % i, size=2, facing=0)
    for i, at in enumerate(((36, 10), (36, 12), (47, 12), (41, 6), (52, 11))):
        m.add("grave", at, "grave_%d" % i, facing=0)
    m.add("memory", (39, 15), "stone", dialogue="name_stone", target="true_name", people=0, look="stone", facing=180)
    m.add("tool", (55, 6), "ferry_pulley", look="pulley", name="the ferry pulley")
    m.add("ferry", (34, 14), "ferry_old", to=[22, 14], needs="It wants a rope and a pulley", target="old_ferry"); m.link(("ferry_rope", "ferry_old"), ("ferry_pulley", "ferry_old"))
    m.room(17, 9, 23, 16, F); m.add("chest", (19, 11), "sec_landing", secret=True, contents={"gold": 80, "echo_fragments": 6}); m.add("folklore", (18, 14), "sec_page", page="page_whitelady", secret=True)
    m.add("block", (47, 14), "blk_totoy", weight="heavy"); m.add("plate", (47, 16), "plate_totoy", block="blk_totoy"); m.room(38, 3, 38, 4, F); m.add("gate", (38, 4), "gate_totoy"); m.room(36, 1, 41, 3, F); m.extra("totoy", (40, 2), 120); m.link(("plate_totoy", "gate_totoy"))
    # The tomb island and the locket.
    m.room(57, 10, 60, 11, F); m.add("gate", (57, 10), "tomb_a", mode="all"); m.add("gate", (57, 11), "tomb_b", mode="all"); m.link(*[(b, "tomb_" + s) for b in bells for s in "ab"])
    m.room(61, 4, 76, 17, F); m.add("gate", (60, 10), "isle_a"); m.add("gate", (60, 11), "isle_b"); m.goal("Clear the tomb island", (63, 11))
    g = m.foe("mirror_double", (69, 7), (70, 15)) + m.foe("mist_shade", (66, 6), (66, 15)) + m.foe("bell_wraith", (73, 11)) + m.foe("drowned_husk", (70, 11))
    m.room(77, 10, 79, 11, F); m.add("gate", (77, 10), "isle_c"); m.add("gate", (77, 11), "isle_d"); m.add("encounter", (62, 11), "isle_fight", enemies=g, gates=["isle_a", "isle_b", "isle_c", "isle_d"])
    m.room(64, 9, 65, 10, "#"); m.add("tomb", (64, 9), "tomb_big", size=2, facing=90)
    m.room(80, 7, 84, 14, F); m.goal("Take the shrine locket", (78, 10)); m.room(78, 11, 78, 11, "#"); m.add("key_item", (78, 10), "locket", item="shrine_locket"); m.add("checkpoint", (81, 9), "cp4")
    # South, to the shrine's mouth.
    m.goal("Ride the last ferry", (82, 13)); m.add("ferry", (82, 13), "ferry_b", to=[80, 29], via=[[83, 21]])
    m.room(64, 28, 84, 44, F); m.goal("Beat the guard at the shrine's mouth", (76, 34)); m.add("checkpoint", (79, 31), "cp5")
    m.foe("drowned_husk", (74, 36), prefix="elite", elite=True); m.foe("mist_shade", (71, 34), (77, 38)); m.foe("bell_wraith", (70, 39))
    m.add("memory", (82, 32), "memory", dialogue="memory_5_4", target="village_memory", people=3, facing=90); lamps(m, (78, 29), (66, 42), (83, 38))
    m.add("echo_door", (74, 29), "door", to=[60, 22], facing=0, to_facing=0); m.room(56, 21, 63, 25, F); m.add("chest", (57, 24), "sec_door", secret=True, contents={"gold": 90, "heart_piece": 1})
    m.goal("Go down to the shrine", (68, 41)); m.add("exit", (66, 40), "exit")
    for i, (at, f) in enumerate((((30, 21), 20), ((27, 33), 70), ((54, 33), -30), ((55, 29), 45), ((58, 40), 100), ((29, 8), 10), ((70, 22), 60))):
        m.add("sunken_roof", at, "roof_%d" % i, size=2, facing=f)
    m.write()


def level_5_d():
    m = Village("5-D", "Sunken Shrine", 48, 48, 5505, "sunken_shrine", "Follow the echoes down to the crypt", "intro_5_d", 20,
                "The locket door, the flood gate, the reflection hall (three mirrors: one leads on, one to the archive under the chapel, one to a "
                "trap with a chest), the echo corridor (three bells), the submerged gallery (two sluices, elite), the crypt and its keeper, "
                "and the lake chamber. Extras: Teks's hidden slabs west of the flood gate, Totoy's cracked wall and Nene's rope in the corridor.",
                theme="sunken")
    F = "^"
    m.room(18, 42, 28, 46, F); m.room(23, 41, 23, 41, F); m.add("start", (23, 45), "start", facing=0); m.add("checkpoint", (21, 44), "cp1")
    m.goal("Open the shrine with the locket", (23, 42)); m.add("gate", (23, 41), "entry_gate", requires_item="shrine_locket")
    m.room(14, 31, 31, 40, F); m.goal("Open the flood gate", (17, 38)); m.sluice((15, 39), "sluice_hall", (17, 39)); m.flood("hall", 14, 34, 31, 36, "sluice_hall")
    m.foe("mist_shade", (27, 38)); m.foe("drowned_husk", (18, 32)); m.foe("mist_shade", (28, 32))
    m.room(9, 37, 13, 39, "~"); m.add("hidden", (13, 38), "hid_teks", cells=[[x, 38] for x in range(13, 8, -1)], h=1); m.room(4, 36, 8, 40, F); m.extra("teks", (6, 38), 120)
    m.room(23, 30, 23, 30, F); m.room(19, 25, 29, 29, F); m.goal("Go up to the reflection hall", (23, 28)); m.add("checkpoint", (25, 27), "cp2")
    # Reflection hall.
    m.room(18, 27, 18, 27, F); m.room(4, 19, 17, 30, F); m.foe("mirror_double", (11, 25)); m.foe("mist_shade", (7, 28)); m.add("hint", (10, 22), "hint_ray", kind="glow")
    m.goal("Find the mirror that leads on", (10, 21)); m.mirrors("ray", 1, (10, 20), (6, 12), 0, 180); m.way.append((10, 20))
    m.mirrors("moon", 0, (6, 20), (21, 16)); m.room(20, 15, 29, 21, F); m.add("memory", (25, 16), "archive", dialogue="memory_5_d_archive", target="village_memory", people=0, look="book", facing=0)
    m.add("chest", (28, 20), "sec_archive", secret=True, contents={"gold": 90, "echo_fragments": 5})
    m.mirrors("wave", 2, (14, 20), (5, 3)); m.room(4, 2, 10, 6, F); m.foe("bell_wraith", (9, 5)); m.add("chest", (9, 3), "trap_chest", contents={"gold": 60, "echo_fragments": 3})
    m.stand("pew", 0, (8, 24), (9, 24), (13, 24), (14, 24), (8, 26), (9, 26), (13, 26), (14, 26), (20, 44), (26, 44), (27, 44))
    # Echo corridor.
    m.room(4, 9, 30, 13, F); m.goal("Follow the echoes", (9, 11)); m.add("checkpoint", (8, 10), "cp3")
    bells = m.bells("corridor", (18, 11), (19, 12), (12, 10), (26, 10)); m.way += [(19, 12), (12, 10), (26, 10)]; m.foe("bell_wraith", (16, 10), (28, 12)); m.foe("mist_shade", (22, 11))
    m.room(16, 8, 16, 8, F); m.add("barrier", (16, 8), "bar_totoy", material="cracked"); m.room(13, 3, 19, 7, F); m.extra("totoy", (15, 5), 120); m.add("hint", (17, 9), "hint_bar", kind="scratch", dir="n")
    m.add("switch", (30, 13), "rope_nene", style="rope"); m.add("hint", (29, 13), "hint_rope", kind="glow"); m.room(25, 8, 25, 8, F); m.add("gate", (25, 8), "gate_nene"); m.room(22, 3, 28, 7, F); m.extra("nene", (24, 5), 120); m.link(("rope_nene", "gate_nene"))
    m.room(31, 11, 31, 11, F); m.add("gate", (31, 11), "echo_gate", mode="all"); m.link(*[(b, "echo_gate") for b in bells])
    # Submerged gallery.
    m.room(32, 3, 45, 20, F); m.goal("Drain the gallery", (35, 11)); m.add("checkpoint", (33, 12), "cp4"); m.foe("mist_shade", (40, 12))
    m.sluice((43, 5), "sluice_low", (41, 5)); m.goal("Turn the upper sluice", (42, 6)); m.sluice((44, 12), "sluice_up", (42, 13))
    m.flood("pool_a", 32, 8, 45, 9, "sluice_up"); m.flood("pool_b", 32, 14, 45, 15, "sluice_low"); m.way.insert(-1, (44, 11))
    m.foe("drowned_husk", (38, 5), prefix="elite", elite=True); m.foe("mist_shade", (35, 5), (41, 4)); m.foe("drowned_husk", (35, 18))
    m.stand("column", 0, (7, 13), (15, 13), (23, 13), (21, 9), (35, 7), (41, 7), (36, 17), (42, 17), (16, 33), (29, 38))
    # The crypt and the lake chamber.
    m.room(39, 21, 39, 22, F); m.add("gate", (39, 22), "crypt_in"); m.goal("Beat the crypt keeper", (39, 24)); m.add("checkpoint", (39, 18), "cp5")
    m.room(32, 23, 45, 34, F); g = m.foe("crypt_keeper", (39, 30)); m.room(39, 35, 39, 36, F); m.add("gate", (39, 35), "crypt_out"); m.add("encounter", (39, 25), "crypt_fight", enemies=g, gates=["crypt_in", "crypt_out"])
    m.room(33, 37, 45, 45, F); m.room(40, 40, 45, 45, "~"); m.stand("column", 0, (34, 41), (37, 40)); m.goal("Go out to the lake", (38, 38)); m.add("memory", (35, 38), "memory", dialogue="memory_5_d", target="village_memory", people=1, facing=90); m.add("exit", (36, 43), "exit")
    for i, (x, y) in enumerate(((33, 24), (43, 24), (33, 32), (43, 32))):
        m.room(x, y, x + 1, y + 1, "#"); m.add("tomb", (x, y), "tomb_%d" % i, size=2, facing=0 if y < 28 else 180)
    for c in ((19, 45), (27, 45), (15, 31), (30, 31), (30, 40), (20, 25), (28, 25), (4, 30), (17, 30), (4, 9), (21, 13), (30, 9), (32, 3), (45, 3), (32, 20), (45, 20), (36, 23), (42, 34), (33, 45), (39, 37)):
        m.add("lantern", c, lit=True)
    m.write()


def level_5_b():
    m = Village("5-B", "White Lady", 24, 24, 5606, "moon_isle", "Help the White Lady rest", "pre_boss_5", 20,
                "A checkpoint terrace, a plank walk, and a round island under the moon. The middle of the island never moves; the ring round it "
                "sinks in phase 3. Rewards (heart, Echo Bell, exit) appear when she is at rest. Extras are on the terrace. BALANCE NOTE: 1050 "
                "hp; she comes down within reach after every attack, three bells break her ward (3.6 s at 1.5x damage), a timed block on "
                "her sleeve does the same.", **W5)
    F = "^"
    rim = {}
    for y in range(24):
        for x in range(24):
            d2 = (x - 12) ** 2 + (y - 9) ** 2
            if d2 <= 3.8 ** 2 or (x == 12 and 3 <= y <= 14):
                m.g[y][x] = F
            elif d2 <= 5.6 ** 2:
                m.g[y][x] = "~"
                rim.setdefault(("n" if y < 9 else "s") + ("w" if x < 12 else "e"), []).append([x, y])
            elif d2 <= 11.6 ** 2 and y < 19:
                m.g[y][x] = "~"
    for side, cells in rim.items():
        m.add("sink_stone", cells[0], "rim_" + side, cells=cells, h=1)
    m.room(12, 15, 12, 18, "b"); m.room(8, 19, 16, 21, F); m.room(11, 22, 13, 22, F)
    m.add("start", (12, 21), "start", facing=0); m.add("checkpoint", (12, 19), "cp"); m.goal("Meet the White Lady", (12, 13))
    m.add("enemy", (12, 9), "multo", kind="multo", radius=11.0)
    m.add("heart", (13, 7), "boss_heart", hidden_until_boss=True)
    m.add("key_item", (10, 9), "bell_gift", item="echo_bell", dialogue="after_multo", hidden_until_boss=True)
    m.add("exit", (12, 4), "exit", hidden_until_boss=True)
    m.room(7, 20, 7, 20, F); m.room(4, 19, 6, 21, F); m.add("barrier", (7, 20), "bar_totoy", material="cracked"); m.extra("totoy", (5, 20), 140); m.add("hint", (8, 20), "hint_bar", kind="scratch", dir="w")
    m.add("switch", (16, 21), "rope_nene", style="rope"); m.room(17, 20, 17, 20, F); m.room(18, 19, 20, 21, F); m.add("gate", (17, 20), "gate_nene"); m.add("hint", (15, 21), "hint_rope", kind="glow")
    m.extra("nene", (19, 20), 140); m.link(("rope_nene", "gate_nene")); m.extra("teks", (11, 22), 140, hidden=True); lamps(m, (9, 19), (15, 19))
    m.write()


LEVELS = {"5-1": level_5_1, "5-2": level_5_2, "5-3": level_5_3, "5-4": level_5_4, "5-D": level_5_d, "5-B": level_5_b}

if __name__ == "__main__":
    for level in sys.argv[1:] or LEVELS:
        LEVELS[level]()
