#!/usr/bin/env python3
"""Draws World 2's six levels as plain rooms: data/levels/2-*.json.

    python3 tools/dev/make_world2.py [2-1 ...]      # overwrites them, unshaped
    python3 tools/dev/shape_level.py 2-1 ...        # bends trails, adds set pieces and islands
    python3 tools/dev/png_gray.py data/levels/2-1.json ...   # hills (not 2-D and 2-B)

Then run the tests (tests/integration/test_world2.gd). Height characters: . ^ = % @ are floors at
h0..h4, ~ is water, a space is a pit, b/B are plank bridges running n-s / e-w at h1, d/D at h2.
"""
import json
import os
import sys
from collections import deque

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "levels")
LEGEND = {
    "#": {"piece": "wall"}, ".": {"piece": "floor"}, "^": {"piece": "floor", "h": 1},
    "=": {"piece": "floor", "h": 2}, "%": {"piece": "floor", "h": 3}, "@": {"piece": "floor", "h": 4},
    "~": {"piece": "water"},
    "b": {"piece": "bridge", "dir": "n", "h": 1}, "B": {"piece": "bridge", "dir": "e", "h": 1},
    "d": {"piece": "bridge", "dir": "n", "h": 2}, "D": {"piece": "bridge", "dir": "e", "h": 2},
    "o": {"piece": "bridge", "dir": "n", "h": 0}, "O": {"piece": "bridge", "dir": "e", "h": 0},
    " ": None,
}
HERO_GOODS = {"totoy": "wood", "nene": "metal_scraps", "teks": "spirit_dust"}


class Map:
    def __init__(self, mid, name, w, h, seed, mood, objective, intro, level, notes, **keys):
        self.id, self.w, self.h = mid, w, h
        self.g = [["#"] * w for _ in range(h)]
        self.m, self.links, self.way, self.n = [], [], [], {}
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
        e = LEGEND[self.g[y][x]]
        return e.get("h", 0) if e and e["piece"] in ("floor", "bridge") else None

    def trail(self):
        start = next(tuple(m["at"]) for m in self.m if m["type"] == "start")
        end = next(tuple(m["at"]) for m in self.m if m["type"] == "exit")
        hops = {}
        for m in self.m:
            if m["type"] in ("bounce", "lift"):
                hops.setdefault(tuple(m["at"]), []).append(tuple(m["to"]))
            if m["type"] == "hidden" and m.get("trail"):
                for c in m["cells"]:
                    self._extra_cells.add(tuple(c))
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

    _extra_cells = set()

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


def folk(m, at, id, name, dialogue, color, vest, facing, **k):
    m.add("npc", at, id, npc_id=id, name=name, dialogue=dialogue, duwende=True, color=color, vest=vest, facing=facing, **k)


def level_2_1():
    m = Map("2-1", "Giant Root Arch", 88, 48, 2101, "burrow", "Find the way into the burrow", "intro_2_1", 5,
            "Shrunk to duwende size. Arch, slipper hollow (mites), the shelf stairs up to the high shelf (gated fight), a "
            "bounce over the ravine, the elite beetle, planks over the south ravine, the button hollow (block and plate), "
            "the last fight and the hole to the mushroom field. Extras: Totoy's cracked wall south of the slipper, Nene's "
            "far switch east of the beetle, Teks's hidden slabs west of the button hollow. Secrets: the folklore page, a "
            "chest above the last fight, and a root tunnel for a later visit with the Burrow Charm.",
            heightmap="2-1_height.png")
    m.room(4, 29, 16, 41); m.room(17, 34, 22, 36); m.room(23, 26, 40, 42)
    m.room(33, 26, 40, 28, "^"); m.room(34, 22, 40, 25, "="); m.room(36, 17, 38, 21, "="); m.room(28, 6, 46, 16, "=")
    m.room(47, 5, 50, 18, " "); m.room(51, 6, 64, 18, "="); m.room(50, 19, 66, 23, " "); m.room(56, 19, 57, 23, "d")
    m.room(50, 24, 66, 26, "="); m.room(50, 27, 66, 28, "^"); m.room(50, 29, 66, 41)
    m.add("start", (6, 36), "start", facing=-90)
    folk(m, (10, 33), "kisap", "Kisap", "npc_kisap", "#3a78b8", "#5a4a30", 150)
    m.add("root_arch", (18, 35), "arch", facing=90)
    m.add("lantern", (15, 32), "lamp_a", lit=True)
    m.goal("Go in under the giant root arch", (17, 35))
    m.add("checkpoint", (24, 35), "cp1")
    m.foe("burrow_mite", (29, 31), (31, 37), (35, 32), (37, 35))
    m.add("barrier", (30, 43), "bar_totoy", material="cracked"); m.room(30, 43, 30, 43); m.room(28, 44, 32, 45)
    m.add("hint", (29, 42), "hint_bar", kind="scratch", dir="s"); m.extra("totoy", (30, 45), 45)
    m.room(23, 22, 26, 25); m.add("folklore", (24, 23), "sec_page", page="page_shoes", secret=True)
    m.goal("Climb the shelf stairs", (37, 25))
    m.add("checkpoint", (37, 19), "cp2")
    m.goal("Clear the high shelf", (37, 14))
    g = m.foe("burrow_mite", (32, 10), (41, 9), (33, 13)) + m.foe("shadow_bat", (36, 9), (43, 13)) + m.foe("crystal_beetle", (30, 8))
    m.room(28, 17, 35, 17, "#"); m.add("gate", (36, 18), "shelf_a"); m.add("gate", (37, 18), "shelf_b"); m.add("gate", (38, 18), "shelf_c")
    m.room(45, 6, 45, 16, "#"); m.room(45, 11, 45, 11, "="); m.add("gate", (45, 11), "shelf_out")
    m.add("encounter", (37, 15), "shelf_fight", enemies=g, gates=["shelf_a", "shelf_b", "shelf_c", "shelf_out"])
    m.goal("Bounce over the ravine", (46, 11))
    m.add("bounce", (46, 11), "cap_ravine", to=[52, 11]); m.add("bounce", (52, 14), "cap_back", to=[46, 14])
    m.add("checkpoint", (53, 10), "cp3")
    m.foe("crystal_beetle", (59, 12), prefix="elite", elite=True); m.foe("burrow_mite", (57, 14), (61, 10), (58, 9))
    m.room(65, 9, 68, 15, " "); m.room(69, 10, 71, 14, "=")
    m.add("switch", (70, 12), "sw_nene", accepts=["shot"]); m.add("hint", (70, 11), "hint_sw", kind="glow")
    m.room(56, 2, 60, 4, "="); m.room(58, 5, 58, 5, "="); m.add("gate", (58, 5), "gate_nene"); m.extra("nene", (58, 3), 45)
    m.link(("sw_nene", "gate_nene"))
    m.goal("Cross the planks to the button hollow", (57, 21))
    m.goal("Weigh down the plate to open the way", (58, 34))
    m.add("checkpoint", (57, 30), "cp4")
    m.foe("burrow_mite", (54, 36), (62, 37)); m.foe("shadow_bat", (60, 35))
    m.add("block", (61, 32), "block_a", weight="light"); m.add("plate", (61, 36), "plate_a", block="block_a")
    m.room(67, 34, 71, 34); m.add("gate", (67, 34), "gate_hollow"); m.link(("plate_a", "gate_hollow"))
    m.room(44, 35, 49, 37, " "); m.room(42, 35, 43, 37)
    m.add("hidden", (49, 36), "hid_teks", cells=[[x, 36] for x in range(49, 43, -1)], h=0); m.extra("teks", (42, 36), 45)
    m.room(72, 27, 84, 42)
    m.goal("Clear the last hollow", (74, 34))
    g = m.foe("burrow_mite", (77, 31), (80, 33), (76, 38)) + m.foe("crystal_beetle", (80, 37)) + m.foe("shadow_bat", (78, 35), (75, 30))
    m.add("gate", (71, 34), "last_in"); m.room(77, 22, 77, 26); m.add("gate", (77, 26), "last_out")
    m.add("encounter", (73, 34), "last_fight", enemies=g, gates=["last_in", "last_out"])
    m.room(81, 38, 84, 42, "%"); m.add("bounce", (79, 40), "cap_ledge", to=[82, 40])
    m.add("chest", (83, 41), "sec_ledge", secret=True, contents={"gold": 45, "crystal_shards": 2})
    m.room(72, 15, 83, 21); m.goal("Take the hole to the mushroom field", (77, 20)); m.add("exit", (77, 17), "exit")
    m.room(6, 20, 13, 25); m.add("root_tunnel", (5, 30), "tun_a", to="tun_b", facing=0); m.add("root_tunnel", (8, 24), "tun_b", to="tun_a", facing=180)
    m.add("chest", (11, 22), "sec_tunnel", secret=True, contents={"gold": 60, "crystal_shards": 3})
    for c in ((26, 28), (39, 40), (30, 15), (55, 25), (65, 40), (73, 28), (80, 18)):
        m.add("lantern", c, lit=True)
    m.write()


def level_2_2():
    m = Map("2-2", "Mushroom Field", 88, 48, 2202, "mushroom", "Cross the mushroom field", "intro_2_2", 6,
            "Bounce caps are the roads here. Tanglaw's camp, the wide field (three glowbugs), a throw over the ravine to the "
            "ring terrace (decoys; gated fight), planks to the stem hall with the root-top chain up to the cache, down to "
            "the two-switch hollow (both switches stand on caps you bounce onto) with an elite, then the last fight. "
            "Extras: Totoy's heavy lever on the terrace, Nene's vine in the stem hall, Teks's unseen bundle in the hollow.",
            heightmap="2-2_height.png")
    m.room(3, 35, 14, 45); m.room(15, 39, 18, 41); m.room(19, 28, 44, 45); m.room(28, 37, 33, 39, "~")
    m.room(19, 23, 44, 27, " "); m.room(19, 11, 43, 22, "^")
    m.add("start", (5, 40), "start", facing=-90)
    folk(m, (10, 37), "tanglaw", "Tanglaw", "npc_tanglaw", "#4f9a4a", "#4a5a3a", 180, offers=["s_glowbugs"], claims=["s_glowbugs"], prop="lantern")
    m.goal("Go out into the mushroom field", (17, 40)); m.add("checkpoint", (20, 40), "cp1")
    for c in ((24, 31), (37, 43), (40, 32)):
        m.add("glowbug", c, quest="s_glowbugs")
    m.foe("burrow_mite", (25, 36), (35, 34), (38, 41), (30, 42)); m.foe("decoy_spirit", (33, 31))
    m.goal("Step on a springy cap to cross", (30, 29))
    m.add("bounce", (30, 29), "cap_up", to=[30, 22]); m.add("bounce", (34, 22), "cap_down", to=[34, 28])
    m.add("hint", (31, 30), "hint_cap", kind="glow")
    m.add("checkpoint", (28, 21), "cp2")
    g = m.foe("decoy_spirit", (27, 14), (37, 15)) + m.foe("burrow_mite", (32, 13), (24, 17), (39, 18)) + m.foe("crystal_beetle", (34, 18))
    m.goal("Clear the mushroom ring", (33, 17))
    m.room(44, 11, 44, 22, "#"); m.room(44, 17, 44, 17, "^"); m.add("gate", (44, 17), "ring_out")
    m.add("encounter", (32, 19), "ring_fight", enemies=g, gates=["ring_out"])
    m.add("lever", (20, 15), "lev_totoy", weight="heavy"); m.add("hint", (21, 14), "hint_lev", kind="scratch", dir="w")
    m.room(22, 10, 22, 10, "^"); m.add("gate", (22, 10), "gate_totoy"); m.room(20, 7, 24, 9, "^"); m.extra("totoy", (22, 8), 50)
    m.link(("lev_totoy", "gate_totoy"))
    m.add("folklore", (40, 12), "sec_page", page="page_ring", secret=True)
    m.room(45, 11, 49, 22, " "); m.room(45, 17, 49, 17, "B"); m.room(50, 10, 64, 24, "^")
    m.goal("Cross the planks to the stem hall", (51, 17)); m.add("checkpoint", (52, 17), "cp3")
    m.foe("shadow_bat", (57, 14), (60, 19)); m.foe("burrow_mite", (59, 16), (56, 21))
    m.room(50, 10, 53, 12, "%"); m.add("seed_spot", (52, 13), "seed_nene", top=2, dir="n"); m.extra("nene", (51, 11), 50)
    m.room(58, 3, 74, 9, " "); m.room(58, 4, 60, 6, "%"); m.room(65, 4, 67, 6, "@"); m.room(71, 4, 73, 6, "@")
    m.add("bounce", (61, 11), "cap_r1", to=[59, 6]); m.add("bounce", (60, 5), "cap_r2", to=[66, 5]); m.add("bounce", (67, 5), "cap_r3", to=[72, 5])
    m.add("chest", (73, 4), "sec_cache", secret=True, contents={"gold": 60, "crystal_shards": 4, "spirit_dust": 2})
    m.add("bounce", (71, 6), "cap_r4", to=[66, 6]); m.add("bounce", (65, 6), "cap_r5", to=[62, 11])
    m.room(55, 25, 57, 29, "^"); m.room(48, 30, 70, 45)
    m.goal("Bounce up to both switches", (57, 34)); m.add("checkpoint", (56, 31), "cp4")
    m.room(49, 40, 51, 42, "="); m.add("switch", (50, 41), "sw_a"); m.add("bounce", (54, 41), "cap_a", to=[51, 41]); m.add("hint", (52, 43), "hint_a", kind="glow")
    m.room(67, 31, 69, 33, "="); m.add("switch", (68, 32), "sw_b"); m.add("bounce", (64, 32), "cap_b", to=[67, 32]); m.add("hint", (66, 34), "hint_b", kind="glow")
    m.foe("crystal_beetle", (62, 38), prefix="elite", elite=True); m.foe("burrow_mite", (60, 40), (64, 40)); m.foe("decoy_spirit", (57, 41))
    m.extra("teks", (69, 44), 50, hidden=True)
    m.room(71, 38, 74, 38); m.add("gate", (71, 38), "gate_hollow", mode="all"); m.link(("sw_a", "gate_hollow"), ("sw_b", "gate_hollow"))
    m.room(75, 28, 85, 45); m.goal("Clear the way to the market door", (77, 38))
    g = m.foe("decoy_spirit", (80, 33)) + m.foe("burrow_mite", (79, 41), (82, 37), (81, 42)) + m.foe("shadow_bat", (78, 34), (83, 40))
    m.add("gate", (74, 38), "last_in"); m.room(80, 23, 80, 27); m.add("gate", (80, 27), "last_out")
    m.add("encounter", (76, 38), "last_fight", enemies=g, gates=["last_in", "last_out"])
    m.room(76, 16, 85, 22); m.goal("Knock on the hidden door", (80, 21)); m.add("exit", (80, 18), "exit")
    m.room(4, 24, 11, 30); m.add("root_tunnel", (4, 36), "tun_a", to="tun_b", facing=0); m.add("root_tunnel", (6, 29), "tun_b", to="tun_a", facing=180)
    m.add("chest", (9, 26), "sec_tunnel", secret=True, contents={"gold": 60, "crystal_shards": 3})
    for c in ((13, 36), (22, 29), (42, 44), (20, 21), (42, 13), (63, 23), (49, 31), (84, 29), (84, 17)):
        m.add("lantern", c, lit=True)
    m.write()


def level_2_3():
    m = Map("2-3", "Hidden Market", 88, 48, 2303, "burrow", "Bring back the elders' three tools", "intro_2_3", 6,
            "A village hub. Four villagers want help and Tao keeps a stall. The three stolen tools are in three wings, any "
            "order: the adze up on the pantry shelf (bounce up from the square), the saw in the mite warren to the south "
            "(gated fight), the awl over the plank bridge to the east. All three open the east road, guarded by an elite. "
            "Extras: Totoy's cracked wall by the houses, Nene's rope in the warren, Teks's hidden slabs off the awl ledge. "
            "The acorn badge is on the pantry shelf; Pukpok's hammer is in the warren chest.", heightmap="2-3_height.png")
    m.room(3, 19, 10, 26); m.room(11, 22, 13, 23); m.room(14, 13, 44, 35)
    m.add("start", (5, 23), "start", facing=-90)
    m.goal("Speak with Apo Nuno in the square", (27, 21)); m.add("checkpoint", (15, 23), "cp1")
    folk(m, (28, 20), "apo_nuno", "Apo Nuno", "npc_apo_nuno", "#d8a93a", "#6a3a2a", 0, beard=True, prop="cane")
    folk(m, (19, 17), "mang_pukpok", "Mang Pukpok", "npc_mang_pukpok", "#c8372d", "#5a4a3a", 0, offers=["s_hammer"], claims=["s_hammer"])
    folk(m, (35, 17), "aling_luya", "Aling Luya", "npc_aling_luya", "#d86a8a", "#7a4a5a", 0, offers=["s_medicine"], claims=["s_medicine"], bun=True, prop="ladle")
    folk(m, (41, 31), "lolo_butil", "Lolo Butil", "npc_lolo_butil", "#5a7ab8", "#4a4a5a", 180, beard=True, prop="cane", receives="medicine", receives_quest="s_medicine")
    folk(m, (22, 28), "tingting", "Tingting", "npc_tingting", "#5aa84a", "#8a6a3a", 90, offers=["s_acorn_badge"], claims=["s_acorn_badge"])
    m.add("npc", (33, 27), "tao", look="tao", npc_id="tao", name="Misteryosong Tao", color="#3c4a6b", dialogue="npc_tao_stall", tao_stall=True, facing=0)
    for at, size, face, kind in (((18, 14), 2, 0, "duwende_house"), ((34, 14), 2, 0, "duwende_house"), ((42, 32), 2, 180, "duwende_house"),
                                 ((25, 14), 2, 0, "duwende_house"), ((23, 24), 1, 90, "stall"), ((30, 24), 1, -90, "stall"),
                                 ((33, 25), 1, 0, "stall"), ((37, 26), 1, 0, "stall"), ((28, 32), 2, 180, "duwende_house")):
        m.add(kind, at, size=size, facing=face)
        m.room(at[0], at[1], at[0] + size - 1, at[1] + size - 1, "#")
    # Pantry shelf (adze): bounce up from the square.
    m.room(20, 3, 40, 10, "="); m.room(20, 11, 40, 12, "#"); m.room(29, 11, 32, 12, "=")
    m.add("bounce", (30, 16), "cap_shelf", to=[30, 11]); m.add("hint", (31, 17), "hint_shelf", kind="glow")
    m.goal("Get the adze from the pantry shelf", (36, 5)); m.add("tool", (36, 5), "adze", look="adze", name="the elder's adze")
    m.foe("burrow_mite", (24, 6), (33, 8), (37, 8)); m.foe("crystal_beetle", (34, 5)); m.foe("shadow_bat", (28, 7))
    m.add("quest_item", (21, 4), "badge", item="acorn_badge", quest="s_acorn_badge", name="Acorn badge")
    m.add("folklore", (39, 4), "sec_page", page="page_bargain", secret=True)
    # Mite warren (saw): south.
    m.room(20, 36, 20, 38); m.add("gate", (20, 38), "warren_in"); m.room(8, 39, 34, 46)
    m.goal("Win the saw from the mite warren", (20, 41)); m.add("checkpoint", (20, 34), "cp2")
    g = m.foe("burrow_mite", (13, 41), (26, 42), (15, 44), (24, 45)) + m.foe("decoy_spirit", (28, 41)) + m.foe("crystal_beetle", (12, 44))
    m.add("encounter", (20, 40), "warren_fight", enemies=g, gates=["warren_in"])
    m.add("tool", (30, 43), "saw", look="saw", name="the elder's saw"); m.way.append((30, 43))
    m.add("chest", (9, 45), "hammer_chest", item="pukpok_hammer", contents={"gold": 15})
    m.add("switch", (33, 45), "rope_nene", style="rope"); m.add("hint", (32, 44), "hint_rope", kind="glow")
    m.room(35, 41, 39, 41); m.add("gate", (35, 41), "gate_nene"); m.extra("nene", (38, 41), 55); m.link(("rope_nene", "gate_nene"))
    # Awl ledge: east over the planks.
    m.room(45, 18, 47, 18); m.room(48, 8, 52, 22, " "); m.room(48, 18, 52, 18, "O"); m.room(53, 7, 66, 22)
    m.room(60, 7, 66, 12, "^"); m.room(62, 7, 66, 10, "=")
    m.goal("Fetch the awl from over the planks", (64, 8)); m.add("tool", (64, 8), "awl", look="awl", name="the elder's awl")
    m.foe("burrow_mite", (57, 17), (62, 18), (58, 12)); m.foe("shadow_bat", (60, 14), (63, 11)); m.foe("lantern_wisp", (56, 10))
    m.add("hidden", (52, 10), "hid_teks", cells=[[x, 10] for x in range(52, 47, -1)], h=0); m.room(46, 9, 47, 11); m.extra("teks", (46, 10), 55)
    m.add("checkpoint", (54, 18), "cp3")
    # Totoy: a cracked wall by the west houses.
    m.room(13, 17, 13, 17); m.add("barrier", (13, 17), "bar_totoy", material="cracked"); m.room(9, 15, 12, 17); m.extra("totoy", (10, 16), 55)
    m.add("hint", (14, 18), "hint_bar", kind="scratch", dir="w")
    # East road.
    m.room(45, 28, 49, 28); m.add("gate", (46, 28), "gate_road", mode="all"); m.link(("adze", "gate_road"), ("saw", "gate_road"), ("awl", "gate_road"))
    m.goal("Take the east road", (45, 28)); m.room(50, 27, 58, 31); m.room(59, 25, 63, 45, " "); m.room(59, 29, 63, 29, "O")
    m.room(64, 26, 84, 45); m.add("checkpoint", (52, 29), "cp4")
    m.goal("Beat the road's guard", (72, 34))
    m.foe("crystal_beetle", (73, 33), prefix="elite", elite=True); m.foe("burrow_mite", (70, 32), (75, 35), (72, 36)); m.foe("decoy_spirit", (78, 32))
    m.goal("Go down to the crystal burrows", (80, 25)); m.room(80, 21, 80, 25); m.room(75, 13, 85, 20); m.add("exit", (80, 15), "exit")
    m.room(68, 11, 72, 18); m.add("root_tunnel", (82, 44), "tun_a", to="tun_b", facing=180); m.add("root_tunnel", (70, 17), "tun_b", to="tun_a", facing=180)
    m.add("chest", (70, 13), "sec_tunnel", secret=True, contents={"gold": 70, "crystal_shards": 3})
    for c in ((8, 20), (16, 20), (38, 20), (32, 30), (24, 20), (43, 14), (22, 45), (54, 21), (52, 31), (66, 28), (83, 19)):
        m.add("lantern", c, lit=True)
    m.add("bunting", (27, 18), facing=0); m.add("bunting", (27, 27), facing=0)
    m.write()


def level_2_4():
    m = Map("2-4", "Crystal Burrows", 88, 48, 2404, "crystal", "Mend the crystal lift", "intro_2_4", 7,
            "A hub with a dead lift and three crystal burrows, any order: the south burrow (gated beetle fight), the ravine "
            "island (planks, then a cap), and the brute's den (elite; make it charge the walls). The lift carries the hero "
            "up to the ledge, where the workshop key lies on the only way out; a last gated fight guards the exit. Extras: "
            "Totoy's heavy block in the hub, Nene's far switch across the ravine, Teks's hidden slabs above the lift.",
            heightmap="2-4_height.png")
    m.room(3, 19, 12, 28); m.room(13, 23, 15, 24); m.room(16, 14, 34, 34)
    m.room(18, 5, 34, 13, "@")
    m.add("start", (5, 23), "start", facing=-90)
    m.goal("Find the crystal lift", (24, 18)); m.add("checkpoint", (17, 23), "cp1")
    m.add("lift", (25, 15), "lift", to=[25, 11], mode="all"); m.add("hint", (26, 16), "hint_lift", kind="glow")
    m.foe("burrow_mite", (22, 26), (29, 20), (30, 29)); m.foe("lantern_wisp", (20, 18))
    # South burrow.
    m.room(24, 35, 24, 37); m.add("gate", (24, 37), "south_in"); m.room(12, 38, 34, 46)
    m.goal("Take the crystal in the south burrow", (24, 40))
    g = m.foe("crystal_beetle", (17, 41), (30, 42)) + m.foe("burrow_mite", (20, 44), (27, 44)) + m.foe("decoy_spirit", (23, 43))
    m.add("encounter", (24, 39), "south_fight", enemies=g, gates=["south_in"])
    m.add("tool", (14, 44), "gem_south", look="crystal", name="a lift crystal"); m.way.append((14, 44))
    # Ravine island.
    m.room(35, 18, 37, 18); m.room(38, 14, 62, 25, " "); m.room(38, 18, 42, 18, "O"); m.room(43, 16, 48, 21)
    m.room(53, 17, 57, 21, "^")
    m.goal("Take the crystal on the ravine island", (47, 19)); m.add("checkpoint", (44, 18), "cp2")
    m.add("bounce", (48, 19), "cap_isle", to=[53, 19]); m.add("bounce", (54, 21), "cap_home", to=[48, 21])
    m.add("tool", (56, 19), "gem_isle", look="crystal", name="a lift crystal"); m.way.append((56, 19))
    m.foe("shadow_bat", (47, 17), (55, 18)); m.foe("lantern_wisp", (57, 21))
    m.room(63, 18, 65, 20); m.add("switch", (64, 19), "sw_nene", accepts=["shot"]); m.add("hint", (64, 18), "hint_sw", kind="glow")
    m.room(45, 22, 45, 22); m.add("gate", (45, 22), "gate_nene"); m.room(43, 23, 47, 25); m.extra("nene", (45, 24), 60); m.link(("sw_nene", "gate_nene"))
    # Brute's den.
    m.room(35, 30, 39, 31); m.room(40, 28, 62, 45)
    m.goal("Take the crystal from the brute's den", (42, 31)); m.add("checkpoint", (37, 31), "cp3")
    m.foe("tunnel_brute", (52, 36), prefix="elite", elite=True); m.foe("burrow_mite", (50, 34), (54, 38), (53, 33))
    m.foe("crystal_beetle", (58, 41))
    m.add("tool", (60, 43), "gem_den", look="crystal", name="a lift crystal"); m.way.append((60, 43))
    m.link(("gem_south", "lift"), ("gem_isle", "lift"), ("gem_den", "lift"))
    # Hub extra for Totoy.
    m.add("block", (31, 24), "blk_totoy", weight="heavy"); m.add("plate", (31, 27), "plate_totoy", block="blk_totoy")
    m.room(15, 31, 15, 31); m.add("gate", (15, 31), "gate_totoy"); m.room(11, 30, 14, 33); m.extra("totoy", (12, 32), 60)
    m.link(("plate_totoy", "gate_totoy"))
    # Up the lift.
    m.goal("Ride the lift", (25, 15)); m.add("checkpoint", (27, 10), "cp4")
    m.foe("decoy_spirit", (31, 7)); m.foe("burrow_mite", (30, 10), (22, 7))
    m.room(10, 7, 17, 9, " "); m.add("hidden", (17, 8), "hid_teks", cells=[[x, 8] for x in range(17, 9, -1)], h=4)
    m.room(6, 7, 9, 9, "@"); m.extra("teks", (7, 8), 60)
    m.add("folklore", (19, 6), "sec_page", page="page_hum", secret=True)
    m.room(35, 9, 41, 9, "@"); m.goal("Take the workshop key", (38, 9)); m.add("key_item", (38, 9), "key", item="workshop_key")
    m.room(42, 3, 64, 11, "@"); m.goal("Clear the lamp gallery", (45, 8))
    g = m.foe("crystal_beetle", (52, 6)) + m.foe("decoy_spirit", (57, 8)) + m.foe("burrow_mite", (50, 9), (55, 5), (60, 7))
    m.add("gate", (41, 9), "gal_in"); m.room(65, 7, 68, 7, "@"); m.add("gate", (65, 7), "gal_out")
    m.add("encounter", (43, 9), "gal_fight", enemies=g, gates=["gal_in", "gal_out"])
    m.room(69, 4, 82, 11, "@"); m.goal("Go on to the workshop door", (72, 7)); m.add("exit", (79, 7), "exit")
    m.room(66, 28, 74, 35); m.add("root_tunnel", (61, 29), "tun_a", to="tun_b", facing=-90); m.add("root_tunnel", (67, 32), "tun_b", to="tun_a", facing=90)
    m.add("chest", (72, 31), "sec_tunnel", secret=True, contents={"gold": 80, "crystal_shards": 4})
    for c in ((10, 20), (18, 32), (33, 15), (33, 45), (41, 44), (20, 12), (62, 4), (81, 5)):
        m.add("lantern", c, lit=True)
    m.write()


def level_2_d():
    m = Map("2-D", "Buried Workshop", 48, 48, 2505, "workshop", "Stop the Workshop Core", "intro_2_d", 7,
            "The key door, the belt hall (belts drag at the feet during the first soldier fight), the gear run (four rolling "
            "cogs; walk the lanes between them), the weight room (a block and plate, and a timed switch), the assembly line "
            "with its elite, the Workshop Core (sealed while its soldiers stand), and the King's door. Extras: Totoy's "
            "cracked wall and Nene's rope in the gear run, Teks's hidden slabs west of the belt hall.")
    m.room(19, 42, 27, 46); m.room(23, 41, 23, 41); m.room(15, 33, 32, 40)
    m.add("start", (23, 45), "start", facing=0); m.add("checkpoint", (23, 43), "cp1")
    m.goal("Open the workshop with the key", (23, 42)); m.add("gate", (23, 41), "entry_gate", requires_item="workshop_key")
    m.add("npc", (20, 43), "note", npc_id="workshop_note", name="Scratched note", dialogue="npc_workshop_note", duwende=True, color="#7a7a86", vest="#4a4a52", facing=90)
    g = m.foe("tin_soldier", (19, 36), (28, 36), (24, 35)) + m.foe("lantern_wisp", (30, 34)) + m.foe("burrow_mite", (17, 38))
    m.add("encounter", (23, 40), "hall_fight", enemies=g, gates=["hall_door"]); m.goal("Clear the belt hall", (23, 36))
    m.add("conveyor", (16, 37), "belt_w", cells=[[x, 37] for x in range(16, 23)], dir="w", speed=2.2)
    m.add("conveyor", (24, 37), "belt_e", cells=[[x, 37] for x in range(24, 31)], dir="e", speed=2.2)
    m.room(23, 32, 23, 32); m.add("gate", (23, 32), "hall_door"); m.room(19, 28, 27, 31); m.add("checkpoint", (23, 30), "cp2")
    m.room(7, 35, 14, 37, " "); m.add("hidden", (14, 36), "hid_teks", cells=[[x, 36] for x in range(14, 6, -1)], h=0); m.room(4, 35, 6, 37); m.extra("teks", (5, 36), 65)
    m.room(23, 27, 23, 27); m.room(12, 17, 34, 26); m.goal("Walk the gear run", (23, 26))
    for i, y in enumerate((25, 23, 21, 19)):
        a, b = (13, 33) if i % 2 == 0 else (33, 13)
        m.add("roller", (a, y), "cog_%d" % i, to=[b, y], speed=6.0 + 0.5 * i)
    m.room(11, 22, 11, 22); m.add("barrier", (11, 22), "bar_totoy", material="cracked"); m.room(7, 20, 10, 24); m.extra("totoy", (8, 22), 65)
    m.add("hint", (12, 20), "hint_bar", kind="scratch", dir="w")
    m.add("switch", (34, 17), "rope_nene", style="rope"); m.add("hint", (33, 18), "hint_rope", kind="glow")
    m.room(25, 14, 25, 16); m.room(23, 16, 23, 16); m.room(12, 5, 32, 15)
    m.room(33, 7, 33, 7); m.add("gate", (33, 7), "gate_nene"); m.room(34, 3, 35, 8); m.extra("nene", (35, 4), 65); m.link(("rope_nene", "gate_nene"))
    m.add("switch", (23, 17), "sw_run"); m.add("hint", (22, 18), "hint_run", kind="glow")
    m.room(25, 16, 25, 16, "#"); m.add("gate", (23, 16), "gate_run"); m.link(("sw_run", "gate_run"))
    m.goal("Set the weights", (23, 14)); m.add("checkpoint", (23, 14), "cp3")
    m.add("block", (16, 12), "wt_block", weight="light"); m.add("plate", (16, 8), "wt_plate", block="wt_block")
    m.add("switch", (28, 7), "wt_switch", hold=10); m.add("hint", (27, 7), "hint_wt", kind="glow")
    m.room(12, 5, 14, 6, "^"); m.room(12, 5, 13, 5, "="); m.add("chest", (12, 5), "sec_shelf", secret=True, contents={"gold": 50, "metal_scraps": 3})
    m.foe("tin_soldier", (20, 9), (26, 11)); m.add("conveyor", (18, 7), "belt_n", cells=[[x, 10] for x in range(22, 31)], dir="w", speed=2.4)
    m.room(33, 10, 36, 10); m.add("gate", (33, 10), "wt_gate", mode="all"); m.link(("wt_plate", "wt_gate"), ("wt_switch", "wt_gate"))
    m.room(37, 6, 45, 16); m.goal("Break the assembly line", (40, 11))
    m.foe("tin_soldier", (42, 11), prefix="elite", elite=True); m.foe("tin_soldier", (40, 8), (43, 14)); m.foe("decoy_spirit", (44, 8))
    m.room(41, 17, 41, 18); m.add("checkpoint", (41, 17), "cp4"); m.room(35, 19, 46, 31); m.room(35, 19, 35, 31, "#")
    m.goal("Stop the Workshop Core", (41, 21))
    m.add("nest", (41, 25), "core", kind="workshop_core", hp=320, open_time=7, waves=[["tin_soldier", "tin_soldier"], ["burrow_mite", "burrow_mite", "decoy_spirit"], ["tin_soldier", "tin_soldier", "burrow_mite"]])
    m.room(41, 32, 41, 34); m.add("gate", (41, 32), "core_gate"); m.link(("core", "core_gate")); m.room(37, 35, 45, 42)
    m.add("checkpoint", (41, 36), "cp5"); m.goal("Go through the King's door", (41, 37)); m.add("exit", (41, 40), "exit")
    for at, s in (((37, 6), 2), ((44, 30), 2), ((31, 14), 2), ((15, 33), 1), ((45, 42), 1)):
        m.add("gears", at, size=s); m.room(at[0], at[1], at[0] + s - 1, at[1] + s - 1, "#")
    m.add("music_box", (12, 14), size=2, facing=45); m.room(12, 14, 13, 15, "#")
    for c in ((20, 44), (26, 44), (31, 39), (20, 29), (26, 29), (18, 15), (30, 6), (38, 15), (37, 20), (45, 20), (38, 41), (44, 41)):
        if m.g[c[1]][c[0]] != "#":
            m.add("lantern", c, lit=True)
    m.write()


def level_2_b():
    m = Map("2-B", "Duwende King", 24, 24, 2606, "workshop", "Defeat the Duwende King", "pre_boss_2", 8,
            "The antechamber with the checkpoint, a short corridor, and an open round arena (radius 7 cells) with no cover: "
            "his cogs cross it wall to wall. Rewards (heart, Burrow Charm, exit) appear when he falls. Extras are in the "
            "antechamber. BALANCE NOTE: 700 hp, but the crystal pack takes triple while he is spent, stunned or pulsing "
            "and his front only a quarter, so at level 8 a hero who goes round behind him needs about nine openings "
            "(3-5 minutes); a hero who only trades in front needs several times that.")
    for y in range(24):
        for x in range(24):
            if (x - 12) ** 2 + (y - 9) ** 2 <= 7.4 ** 2:
                m.g[y][x] = "."
    m.room(12, 16, 12, 18); m.room(9, 19, 15, 21); m.room(11, 22, 13, 22)
    m.add("start", (12, 21), "start", facing=0); m.add("checkpoint", (12, 19), "cp"); m.goal("Face the Duwende King", (12, 15))
    m.add("enemy", (12, 9), "duwende_king", kind="duwende_king", radius=13.0)
    m.add("heart", (12, 6), "boss_heart", hidden_until_boss=True)
    m.add("key_item", (10, 9), "charm_gift", item="burrow_charm", dialogue="after_king", hidden_until_boss=True)
    m.add("exit", (12, 3), "exit", hidden_until_boss=True)
    m.room(8, 20, 8, 20); m.room(5, 19, 7, 21); m.add("barrier", (8, 20), "bar_totoy", material="cracked"); m.extra("totoy", (6, 20), 80)
    m.add("hint", (9, 20), "hint_bar", kind="scratch", dir="w")
    m.add("switch", (15, 21), "rope_nene", style="rope"); m.room(16, 20, 16, 20); m.room(17, 19, 19, 21); m.add("gate", (16, 20), "gate_nene")
    m.add("hint", (14, 21), "hint_rope", kind="glow"); m.extra("nene", (18, 20), 80); m.link(("rope_nene", "gate_nene"))
    m.extra("teks", (11, 22), 80, hidden=True)
    for c in ((9, 19), (15, 19), (12, 2), (5, 9), (19, 9)):
        m.add("lantern", c, lit=True)
    m.write()


LEVELS = {"2-1": level_2_1, "2-2": level_2_2, "2-3": level_2_3, "2-4": level_2_4, "2-D": level_2_d, "2-B": level_2_b}

if __name__ == "__main__":
    for level in sys.argv[1:] or LEVELS:
        LEVELS[level]()
