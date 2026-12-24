#!/usr/bin/env python3
"""Draws World 4's six levels (Kapre's Territory) as plain rooms: data/levels/4-*.json.

    python3 tools/dev/make_world4.py [4-1 ...]      # overwrites them, unshaped
    python3 tools/dev/shape_level.py 4-1 ...        # bends trails, adds set pieces and islands
    python3 tools/dev/png_gray.py data/levels/4-1.json ...   # hills (not 4-D and 4-B)

Then run the tests (tests/integration/test_world4.gd). world_map_kit.py explains the characters.
"""
import sys

from world_map_kit import Map

SOLID_DECOR = ["watchtree", "root_totem", "fallen_giant", "charcoal_mound"]
OPEN_DECOR = ["tree_gate", "offering_stump", "root_arbor"]
PLANS = {
    "4-1": {"mood": "tree_gate", "carve": 0.6, "grow": 0.45, "islands": 6, "landmarks": [
        ("lm_totem_a", "root_totem", 2, 36, 22), ("lm_totem_b", "root_totem", 2, 50, 22), ("lm_fallen", "fallen_giant", 3, 14, 27, 20),
        ("lm_balete", "balete", 2, 66, 26), ("lm_fallen_b", "fallen_giant", 2, 62, 10, 70), ("lm_stump_a", "offering_stump", 0, 39, 31),
        ("lm_stump_b", "offering_stump", 0, 15, 14)]},
    "4-2": {"mood": "firefly_dark", "carve": 0.5, "grow": 0.4, "islands": 4, "landmarks": [
        ("lm_balete", "balete", 2, 29, 21), ("lm_totem_a", "root_totem", 2, 67, 15), ("lm_totem_b", "root_totem", 2, 47, 33),
        ("lm_fallen", "fallen_giant", 2, 78, 28), ("lm_fallen_b", "fallen_giant", 2, 24, 39, 15), ("lm_stump_a", "offering_stump", 0, 72, 9)]},
    "4-3": {"mood": "charred", "carve": 0.65, "grow": 0.35, "islands": 5, "landmarks": [
        ("lm_mound_a", "charcoal_mound", 2, 27, 21), ("lm_mound_b", "charcoal_mound", 2, 52, 34), ("lm_fallen", "fallen_giant", 3, 41, 9, 10),
        ("lm_fallen_b", "fallen_giant", 2, 34, 36, 60), ("lm_totem", "root_totem", 2, 70, 27)]},
    "4-4": {"mood": "root_maze", "carve": 0.25, "grow": 0.2, "islands": 0, "landmarks": [
        ("lm_totem_a", "root_totem", 2, 12, 11), ("lm_totem_b", "root_totem", 2, 74, 9), ("lm_fallen", "fallen_giant", 2, 73, 35),
        ("lm_stump_a", "offering_stump", 0, 27, 35)]},
    "4-D": {"mood": "sanctuary", "pillars": 5, "landmarks": []},
    "4-B": {"mood": "heartwood", "open_sky": True, "landmarks": []},
}


def folk(m, at, id, name, look, color, facing, **k):
    m.add("npc", at, id, look=look, npc_id=id, name=name, color=color, dialogue="npc_" + id, facing=facing, **k)


def bridge(m, id, cells, dir, sources, h=0):
    m.add("root_bridge", cells[0], id, cells=[list(c) for c in cells], dir=dir, h=h)
    m.link(*[(s, id) for s in sources])


def level_4_1():
    m = Map("4-1", "Ancient Tree Gate", 88, 48, 4101, "tree_gate", "Open the tree gate", "intro_4_1", 13,
            "The gate itself is the first thing in sight: a plaza under two giants grown together. It opens for two green lamps, in "
            "either order: west through a gated fight and up the root shelf (which drops back to the plaza), east through a bramble, past an elite and over the first root bridge. "
            "Beyond the gate, an avenue and the way out. Two lost woodcutters follow the hero back to the plaza lamp. "
            "Extras: Totoy's cracked wall in the first glade, Nene's vine in the east grove, Teks's hidden slabs off the avenue. "
            "Secrets: the page on the shelf, a corner chest, a ledge for the Root Sigil.", theme="kapre_wood", heightmap="4-1_height.png")
    m.room(36, 38, 50, 45); m.room(42, 34, 44, 37)
    m.add("start", (43, 44), "start", facing=0)
    folk(m, (40, 42), "aling_nara", "Aling Nara", "aling_nara", "#b8842e", -90, offers=["s_woodcutters"], claims=["s_woodcutters"])
    m.room(35, 41, 35, 41); m.add("barrier", (35, 41), "bar_totoy", material="cracked"); m.room(30, 39, 34, 43); m.extra("totoy", (31, 41), 95)
    m.add("hint", (36, 42), "hint_bar", kind="scratch", dir="w")
    m.goal("Go up to the tree gate", (43, 35)); m.add("checkpoint", (43, 36), "cp1")
    # The plaza.
    m.room(30, 20, 56, 33); m.add("firefly_lamp", (46, 31), "lamp_fork", lit=True); m.add("root_arbor", (43, 34), "arbor", facing=0)
    m.add("tree_gate", (42, 18), "the_gate", size=3, facing=0); m.room(43, 18, 43, 19); m.add("gate", (43, 19), "wood_gate", mode="all")
    m.foe("forest_imp", (35, 28), (52, 27)); m.foe("bark_mask", (47, 24))
    m.goal("The gate wants two green lamps", (43, 24))
    # West: the gated grove, then the shelf.
    m.room(27, 27, 29, 27); m.add("gate", (28, 27), "west_in"); m.room(6, 19, 27, 34)
    m.goal("Wake the west lamp", (25, 27))
    g = m.foe("bark_mask", (17, 24), (19, 31), (12, 25)) + m.foe("thorn_crawler", (12, 30)) + m.foe("ember_sprite", (9, 24))
    m.add("encounter", (26, 27), "west_fight", enemies=g, gates=["west_in"])
    m.room(10, 35, 11, 35); m.room(6, 36, 18, 43); m.foe("bark_mask", (13, 40), (10, 38)); m.foe("ember_sprite", (15, 38))
    m.add("lost_folk", (8, 41), "totong", look="totong", name="Totong", color="#6a9a5a", to=[45, 31], quest="s_woodcutters", target="woodcutter", facing=-90)
    m.add("chest", (17, 42), "sec_corner", secret=True, contents={"gold": 60, "wood": 6})
    m.room(8, 8, 24, 18, "^"); m.room(6, 7, 7, 11, "="); m.add("folklore", (6, 8), "sec_page", page="page_tabi", secret=True)
    m.goal("Wake the west lamp", (13, 10)); m.add("firefly_lamp", (12, 9), "lamp_west")
    m.foe("thorn_crawler", (20, 11), (12, 15)); m.foe("bark_mask", (16, 15))
    m.room(25, 10, 33, 12, "^"); m.room(32, 13, 33, 19, "^"); m.way.append((32, 14))
    m.add("sigil_root", (31, 31), "sigil_ledge", to=[26, 39]); m.room(21, 37, 27, 43, "%")
    m.add("chest", (23, 41), "sec_sigil", secret=True, contents={"gold": 110, "sacred_sap": 6})
    # East: the bramble, the grove, the creek.
    m.room(57, 28, 60, 29); m.goal("Cut through the bramble", (56, 28))
    m.add("thorn_wall", (58, 28), "thorn_east", cells=[[58, 28], [58, 29]]); m.add("hint", (56, 30), "hint_thorn", kind="scratch", dir="e")
    m.room(61, 18, 71, 36); m.room(72, 26, 82, 36); m.add("checkpoint", (61, 29), "cp3")
    m.foe("thorn_crawler", (67, 30), prefix="elite", elite=True); m.foe("bark_mask", (70, 32), (65, 33)); m.foe("ember_sprite", (72, 29))
    m.room(76, 37, 77, 38); m.room(72, 39, 83, 44); m.foe("thorn_crawler", (77, 41)); m.foe("bark_mask", (75, 42))
    m.add("lost_folk", (81, 42), "kuya_ambo", look="kuya_ambo", name="Kuya Ambo", color="#a8482e", to=[47, 32], quest="s_woodcutters", target="woodcutter", facing=90)
    m.room(72, 18, 75, 24, "~"); m.room(76, 17, 83, 23)
    m.goal("Wake the lamp by the creek", (70, 21)); m.add("firefly_lamp", (70, 19), "lamp_creek", path=[[72, 21], [75, 21]])
    bridge(m, "creek_roots", [(x, 21) for x in range(72, 76)], "e", ["lamp_creek"])
    m.goal("Wake the east lamp", (79, 20)); m.add("firefly_lamp", (80, 19), "lamp_east")
    m.link(("lamp_west", "wood_gate"), ("lamp_east", "wood_gate"))
    m.add("switch", (82, 35), "rope_nene", style="rope"); m.add("hint", (81, 34), "hint_rope", kind="glow")
    m.room(83, 32, 83, 32); m.add("gate", (83, 32), "gate_nene"); m.room(84, 30, 86, 35); m.extra("nene", (85, 33), 95); m.link(("rope_nene", "gate_nene"))
    # Beyond the gate.
    m.goal("Go through the tree gate", (43, 20)); m.add("checkpoint", (42, 27), "cp2")
    m.room(39, 7, 49, 17); m.add("checkpoint", (43, 15), "cp4"); m.foe("bark_mask", (46, 10)); m.foe("thorn_crawler", (44, 8))
    m.room(36, 9, 38, 11, " "); m.room(35, 8, 35, 10); m.add("hidden", (38, 10), "hid_teks", cells=[[x, 10] for x in range(38, 35, -1)], h=0); m.extra("teks", (35, 9), 95)
    m.room(50, 10, 55, 12); m.room(56, 4, 72, 15)
    m.foe("bark_mask", (60, 7), (67, 13)); m.foe("ember_sprite", (69, 6), (64, 5)); m.foe("thorn_crawler", (66, 9))
    m.goal("Follow the avenue out", (58, 11)); m.room(73, 7, 82, 11); m.add("exit", (80, 9), "exit")
    m.write()


def level_4_2():
    m = Map("4-2", "Firefly Hollow", 88, 48, 4202, "firefly_dark", "Follow the lamps through the dark", "intro_4_2", 13,
            "One path winding inward like a snail shell, almost black, with holes in the floor beside it. Each lamp wakes when a hero stands by it and strings "
            "fireflies to the next one. North run, a gated fight round one lamp, the bog (two lamps grow a long root bridge), the first root guardian, the south run, and the great "
            "balete in the middle with the elite. Three shrine lamps wait off the path. Extras: Totoy's cracked wall in the guardian's "
            "hollow, Nene's vine in the bog, Teks's hidden slabs in the south. Secrets: the firefly grotto behind a bramble, a page, a ledge for the Root Sigil.",
            theme="kapre_wood", heightmap="4-2_height.png")
    lamp = lambda at, id, *path, **k: m.add("firefly_lamp", at, id, **({"path": [list(p) for p in path]} if path else {}), **k)
    m.room(3, 3, 12, 11); m.add("start", (5, 7), "start", facing=-90)
    folk(m, (9, 5), "lola_alita", "Lola Alita", "lola_alita", "#4a7a8a", 180, offers=["s_shrine"], claims=["s_shrine"])
    m.room(13, 4, 60, 11); m.add("checkpoint", (11, 8), "cp1")
    for x0, y0, x1, y1 in ((21, 3, 25, 6), (31, 9, 36, 12), (43, 3, 47, 6), (52, 10, 56, 12)):
        m.room(x0, y0, x1, y1, " ")
    m.goal("Follow the lamps", (17, 8)); lamp((16, 7), "lamp_1", (22, 9), (28, 6), lit=True)
    m.way.append((28, 7)); lamp((29, 5), "lamp_2", (34, 6), (40, 9)); m.way.append((40, 9)); lamp((40, 10), "lamp_3", (45, 9), (51, 7))
    m.way.append((51, 7)); lamp((52, 5), "lamp_4", (57, 7), (61, 7))
    m.foe("bark_mask", (24, 9), (45, 9), (57, 5)); m.foe("lantern_wisp", (36, 6)); m.foe("thorn_crawler", (48, 9)); m.foe("shadow_bat", (33, 7), (50, 5))
    m.room(38, 2, 40, 3); lamp((39, 2), "shrine_a", quest="s_shrine", target="shrine_lamp")
    # The clearing.
    m.add("checkpoint", (59, 7), "cp2"); m.room(61, 7, 61, 7); m.add("gate", (61, 7), "clear_in"); m.room(62, 3, 84, 19)
    m.goal("Hold the lit ground", (65, 8)); lamp((73, 11), "lamp_5", (75, 16), (75, 20))
    g = m.foe("bark_mask", (70, 6), (79, 9), (72, 16)) + m.foe("ember_sprite", (77, 14), (80, 5)) + m.foe("thorn_crawler", (68, 12))
    m.room(75, 20, 75, 21); m.add("gate", (75, 20), "clear_out"); m.add("encounter", (64, 7), "clear_fight", enemies=g, gates=["clear_in", "clear_out"])
    # The bog.
    m.room(67, 22, 84, 35); m.add("checkpoint", (75, 23), "cp3"); m.room(55, 23, 66, 34, "~")
    m.goal("Wake both lamps in the bog", (70, 25)); lamp((69, 24), "lamp_bog_a", (67, 27)); m.way.append((81, 32)); lamp((82, 31), "lamp_bog_b", (75, 31), (67, 29))
    m.foe("thorn_crawler", (79, 27)); m.foe("bark_mask", (72, 32)); m.foe("lantern_wisp", (80, 34))
    bridge(m, "bog_roots", [(x, 28) for x in range(66, 54, -1)], "w", ["lamp_bog_a", "lamp_bog_b"])
    m.room(82, 36, 84, 38); lamp((83, 38), "shrine_b", quest="s_shrine", target="shrine_lamp")
    m.add("switch", (68, 34), "rope_nene", style="rope"); m.add("hint", (69, 33), "hint_rope", kind="glow")
    m.room(72, 36, 72, 36); m.add("gate", (72, 36), "gate_nene"); m.room(70, 37, 75, 40); m.extra("nene", (72, 39), 95); m.link(("rope_nene", "gate_nene"))
    # The guardian's hollow.
    m.goal("Cross the grown roots", (66, 28)); m.room(40, 24, 54, 41); m.add("checkpoint", (53, 27), "cp4"); lamp((51, 25), "lamp_6", (47, 31), (42, 37))
    m.foe("root_guardian", (46, 31)); m.foe("ember_sprite", (43, 27)); m.foe("bark_mask", (50, 37))
    m.room(55, 38, 55, 38); m.add("barrier", (55, 38), "bar_totoy", material="cracked"); m.room(56, 37, 61, 41); m.extra("totoy", (59, 39), 95)
    m.add("hint", (54, 37), "hint_bar", kind="scratch", dir="e")
    m.room(46, 21, 47, 23); m.add("thorn_wall", (46, 23), "thorn_grotto", cells=[[46, 23], [47, 23]], secret=True); m.room(43, 15, 52, 20)
    lamp((47, 17), "lamp_grotto"); m.add("chest", (50, 16), "sec_grotto", secret=True, contents={"gold": 80, "spirit_dust": 6})
    # The south run and the way in.
    m.goal("Follow the south lamps", (42, 38)); m.room(8, 36, 39, 45); m.room(28, 36, 32, 39, " "); m.room(16, 43, 21, 46, " ")
    lamp((38, 40), "lamp_7", (32, 42), (25, 41)); m.way.append((25, 41)); lamp((25, 43), "lamp_8", (18, 40), (11, 38)); m.way.append((11, 38)); lamp((13, 37), "lamp_9", (11, 32), (11, 24))
    m.foe("thorn_crawler", (33, 42), (19, 39)); m.foe("bark_mask", (22, 41)); m.foe("lantern_wisp", (15, 41))
    m.room(8, 44, 11, 45); lamp((9, 45), "shrine_c", quest="s_shrine", target="shrine_lamp")
    m.room(2, 38, 7, 42, " "); m.add("hidden", (7, 40), "hid_teks", cells=[[x, 40] for x in range(7, 3, -1)], h=0); m.room(2, 39, 3, 41); m.extra("teks", (2, 40), 95)
    m.room(8, 18, 14, 35); m.add("checkpoint", (11, 28), "cp5"); m.foe("bark_mask", (10, 23)); m.foe("thorn_crawler", (12, 31)); m.add("folklore", (13, 34), "sec_page", page="page_embers", secret=True)
    lamp((9, 20), "lamp_10", (14, 21), (20, 21)); m.way.append((11, 21)); m.room(15, 20, 20, 22); m.room(21, 14, 38, 32)
    m.goal("Wake the great balete", (24, 21)); m.foe("bark_mask", (31, 26), prefix="elite", elite=True); m.foe("bark_mask", (27, 27)); m.foe("ember_sprite", (33, 19)); m.foe("thorn_crawler", (33, 28))
    lamp((28, 25), "lamp_heart", (33, 23)); m.room(39, 22, 40, 23); m.goal("Leave by the lit door", (35, 23)); m.add("exit", (36, 23), "exit")
    m.add("sigil_root", (50, 10), "sigil_ledge", to=[57, 15]); m.room(54, 14, 59, 18, "="); m.add("chest", (56, 17), "sec_sigil", secret=True, contents={"gold": 110, "sacred_sap": 6})
    m.write()


def level_4_3():
    m = Map("4-3", "Charred Clearing", 88, 48, 4303, "charred", "Cross the burnt clearing", "intro_4_3", 14,
            "One wide open field of burnt ground, taken in any order, played from east to west. Two great vents hold the ember gate shut; "
            "strips of ground burn in turns (smoke first, then fire). An elite root guardian walks the middle. Past the gate, a "
            "gated fight up the charcoal terraces. Mang Uling's four vents have white stones; Tao has a stall. Extras: "
            "Totoy's cracked wall in the north, Nene's vine in the south, Teks's hidden slabs by the camp. Secrets: a page behind "
            "a bramble, a corner chest, a ledge for the Root Sigil.", theme="kapre_wood", heightmap="4-3_height.png")
    m.room(3, 19, 14, 30); m.add("start", (5, 24), "start", facing=-90)
    folk(m, (9, 21), "mang_uling", "Mang Uling", "mang_uling", "#6a625c", 180, offers=["s_vents"], claims=["s_vents"])
    m.add("npc", (11, 28), "tao", look="tao", npc_id="tao", name="Misteryosong Tao", color="#3c4a6b", dialogue="npc_tao_stall", tao_stall=True, facing=0)
    m.add("campfire", (7, 27), "fire"); m.add("hut", (4, 20), "hut_0", size=2, facing=0); m.room(4, 20, 5, 21, "#")
    m.room(15, 24, 17, 25); m.goal("Cut through the bramble", (14, 24)); m.add("checkpoint", (13, 25), "cp1")
    m.add("thorn_wall", (16, 24), "thorn_camp", cells=[[16, 24], [16, 25]]); m.add("hint", (14, 23), "hint_thorn", kind="scratch", dir="e")
    m.room(18, 6, 60, 42)
    for x0, y0, x1, y1 in ((31, 13, 34, 17), (44, 29, 48, 32), (25, 30, 28, 34), (50, 12, 52, 16)):
        m.room(x0, y0, x1, y1, "#")
    m.room(36, 22, 41, 26, " ")
    vent = lambda at, id, cells=None, **k: m.add("fire_vent", at, id, **({"cells": [list(c) for c in cells]} if cells else {}), **k)
    m.add("checkpoint", (20, 25), "cp2")
    m.goal("Put out the great vent in the south", (24, 39)); vent((23, 39), "vent_south", [(23, 39), (22, 39), (23, 38), (23, 40)], off=2.4, on=1.8)
    m.goal("Put out the great vent in the north", (55, 9)); vent((56, 9), "vent_north", [(56, 9), (57, 9), (56, 8), (56, 10)], off=2.4, on=1.8, shift=1.5)
    for i, (x, y0, y1) in enumerate(((21, 32, 34), (30, 36, 39), (35, 28, 31), (43, 18, 21), (47, 7, 10), (54, 17, 20))):
        vent((x, y0), "strip_%d" % (i + 1), [(x, y) for y in range(y0, y1 + 1)], off=3.0, on=1.5, shift=1.3 * i)
    for i, at in enumerate(((21, 9), (39, 40), (58, 39), (46, 24))):
        vent(at, "root_vent_%d" % (i + 1), off=2.2, on=1.4, shift=0.9 * i, quest="s_vents", target="root_vent")
    m.foe("ember_sprite", (27, 38), (53, 11), (24, 13), (42, 36)); m.foe("bark_mask", (20, 37), (57, 12), (37, 12), (55, 37)); m.foe("thorn_crawler", (27, 26), (40, 18))
    m.foe("root_guardian", (53, 24), prefix="elite", elite=True); m.foe("ember_sprite", (50, 21)); m.foe("bark_mask", (51, 27)); m.foe("thorn_crawler", (36, 38), (48, 37)); m.foe("bark_mask", (29, 9), (33, 24)); m.foe("ember_sprite", (28, 22))
    m.add("npc", (58, 21), "carving", npc_id="burnt_carving", name="Burnt carving", dialogue="npc_burnt_carving", sign=True, facing=90)
    m.room(23, 5, 23, 5); m.add("thorn_wall", (23, 5), "thorn_page", secret=True); m.room(20, 2, 26, 4); m.add("folklore", (21, 3), "sec_page", page="page_upstairs", secret=True)
    m.room(45, 5, 45, 5); m.add("barrier", (45, 5), "bar_totoy", material="cracked"); m.room(42, 2, 48, 4); m.extra("totoy", (43, 3), 100); m.add("hint", (46, 6), "hint_bar", kind="scratch", dir="n")
    m.add("switch", (59, 32), "rope_nene", style="rope"); m.add("hint", (58, 33), "hint_rope", kind="glow")
    m.room(61, 41, 61, 41); m.add("gate", (61, 41), "gate_nene"); m.room(62, 39, 65, 44); m.extra("nene", (64, 42), 100); m.link(("rope_nene", "gate_nene"))
    m.room(12, 35, 17, 39, " "); m.add("hidden", (17, 37), "hid_teks", cells=[[x, 37] for x in range(17, 11, -1)], h=0); m.room(9, 36, 11, 38); m.extra("teks", (10, 37), 100)
    m.add("chest", (59, 7), "sec_corner", secret=True, contents={"gold": 60, "metal_scraps": 6})
    # The ember gate and the terraces.
    m.goal("Go through the ember gate", (59, 25)); m.add("checkpoint", (59, 26), "cp3"); m.room(61, 25, 65, 25); m.add("gate", (61, 25), "ember_gate", mode="all")
    m.link(("vent_south", "ember_gate"), ("vent_north", "ember_gate")); m.add("gate", (65, 25), "terrace_in")
    m.room(66, 16, 84, 36); m.room(72, 16, 84, 23, "^"); m.room(77, 16, 84, 20, "=")
    m.goal("Clear the terraces", (68, 25))
    g = m.foe("ember_sprite", (74, 21), (80, 18)) + m.foe("bark_mask", (72, 30), (76, 33), (79, 27)) + m.foe("thorn_crawler", (70, 32), (75, 26), (79, 30))
    m.room(82, 14, 82, 15, "="); m.add("gate", (82, 14), "terrace_out"); m.add("encounter", (67, 25), "terrace_fight", enemies=g, gates=["terrace_in", "terrace_out"])
    vent((78, 24), "strip_t", [(x, 24) for x in range(76, 82)], off=3.0, on=1.5)
    m.room(76, 5, 85, 13, "="); m.add("checkpoint", (82, 12), "cp4"); m.goal("Leave the clearing", (82, 11)); m.add("exit", (78, 8), "exit")
    m.add("sigil_root", (70, 35), "sigil_ledge", to=[71, 41]); m.room(68, 39, 77, 44, "%"); m.add("chest", (75, 42), "sec_sigil", secret=True, contents={"gold": 110, "sacred_sap": 6})
    m.mirror(); m.write()


def level_4_4():
    m = Map("4-4", "Root Maze", 88, 48, 4404, "root_maze", "Reach the Watchtree", "intro_4_4", 15,
            "The Watchtree stands in the middle of a pit and shows over the low roots from nearly everywhere. The way to it is seen first: the bridge has not grown. "
            "One big loop round the tree wakes its two lamps (north-west and south-east), through a gated fight in the north-east and an elite guardian, then smoke in the south "
            "passage; a bramble cuts the loop short on the way back. The grown bridge leads to the root heart, and a last bridge to the way out. "
            "Up in the canopy: a spirit nest and a chest (updraft). Extras: Totoy's cracked wall in the north passage, Nene's vine in "
            "the east, Teks's hidden slabs in the north-west. A dead end hides the carved token.", theme="kapre_wood", heightmap="4-4_height.png")
    m.room(3, 39, 12, 45); m.add("start", (5, 42), "start", facing=-90)
    folk(m, (9, 40), "kuya_banoy", "Kuya Banoy", "kuya_banoy", "#3a6a5a", 180, offers=["s_token"], claims=["s_token"])
    m.room(13, 41, 30, 42); m.add("checkpoint", (13, 42), "cp1"); m.room(28, 24, 29, 40); m.room(26, 22, 33, 25)
    # The pit, the island, the tree.
    m.room(34, 14, 53, 33, " "); m.room(38, 18, 49, 29); m.room(42, 20, 45, 23, "#"); m.add("watchtree", (42, 20), "the_watchtree", size=3)
    m.room(43, 18, 43, 19, "#"); m.room(43, 24, 43, 25, "#"); m.room(43, 27, 43, 29, "#")  # the only way round is over the heart
    m.goal("Look at the Watchtree", (32, 23)); m.add("root_totem", (26, 21), "totem_lip", size=1); m.room(26, 21, 26, 21, "#")
    m.foe("bark_mask", (22, 41), (29, 31)); m.foe("thorn_crawler", (28, 36))
    # West side up to the north-west chamber.
    m.room(9, 33, 27, 34); m.room(9, 19, 10, 32); m.room(5, 5, 18, 18); m.foe("thorn_crawler", (17, 33), (9, 26)); m.foe("ember_sprite", (10, 22))
    m.room(11, 27, 21, 28); m.add("quest_item", (20, 27), "token", item="carved_token", quest="s_token", name="the carved token"); m.foe("bark_mask", (16, 27))
    m.goal("Wake the lamp in the north-west", (8, 9)); m.add("firefly_lamp", (7, 8), "lamp_nw"); m.add("checkpoint", (10, 17), "cp2")
    m.foe("bark_mask", (14, 8)); m.foe("ember_sprite", (15, 14))
    # North passage.
    m.room(19, 8, 65, 9); m.room(20, 10, 24, 14, " "); m.add("hidden", (22, 10), "hid_teks", cells=[[22, y] for y in range(10, 14)], h=0); m.room(20, 14, 24, 17); m.extra("teks", (22, 16), 105)
    m.foe("bark_mask", (30, 8), (45, 9)); m.foe("thorn_crawler", (37, 8)); m.foe("lantern_wisp", (52, 8))
    m.room(33, 7, 33, 7); m.add("barrier", (33, 7), "bar_totoy", material="cracked"); m.room(30, 3, 36, 6); m.extra("totoy", (32, 4), 105); m.add("hint", (34, 8), "hint_bar", kind="scratch", dir="n")
    m.room(50, 2, 63, 5, "@"); m.add("bounce", (56, 8), "draft_up", to=[56, 5], look="updraft"); m.add("bounce", (61, 5), "draft_down", to=[61, 8], look="updraft")
    m.add("nest", (59, 3), "canopy_nest", kind="spirit_nest", hp=260, open_time=7, waves=[["shadow_bat", "shadow_bat"], ["bark_mask", "shadow_bat"]]); m.add("chest", (51, 3), "sec_canopy", secret=True, contents={"gold": 80, "sacred_sap": 5})
    # North-east chamber: the gated fight.
    m.add("checkpoint", (64, 8), "cp3"); m.room(66, 8, 66, 8); m.add("gate", (66, 8), "ne_in"); m.room(67, 4, 83, 17); m.goal("Fight through the north-east", (69, 8))
    g = m.foe("bark_mask", (74, 6), (79, 12)) + m.foe("ember_sprite", (80, 7), (72, 14)) + m.foe("thorn_crawler", (77, 9)) + m.foe("root_guardian", (76, 13))
    m.room(75, 18, 75, 18); m.add("gate", (75, 18), "ne_out"); m.add("encounter", (68, 8), "ne_fight", enemies=g, gates=["ne_in", "ne_out"])
    m.room(74, 19, 76, 28); m.foe("bark_mask", (75, 25))
    m.add("switch", (74, 27), "rope_nene", style="rope"); m.add("hint", (75, 26), "hint_rope", kind="glow"); m.room(77, 22, 77, 22); m.add("gate", (77, 22), "gate_nene"); m.room(78, 20, 84, 25); m.extra("nene", (82, 22), 105); m.link(("rope_nene", "gate_nene"))
    # South-east chamber: the elite.
    m.room(66, 29, 83, 44); m.goal("Wake the lamp in the south-east", (80, 41)); m.add("firefly_lamp", (81, 42), "lamp_se"); m.add("checkpoint", (75, 28), "cp4")
    m.foe("root_guardian", (76, 38), prefix="elite", elite=True); m.foe("bark_mask", (71, 34)); m.foe("ember_sprite", (80, 33)); m.foe("thorn_crawler", (70, 40))
    m.add("folklore", (82, 30), "sec_page", page="page_friend", secret=True)
    # South passage: smoke, then the bramble back to the loop's start.
    m.room(35, 40, 65, 42); m.add("smoke", (50, 41), "south_smoke", cells=m.cells(40, 40, 62, 42), near=9.0); m.foe("bark_mask", (56, 41)); m.foe("thorn_crawler", (46, 41))
    m.room(31, 41, 34, 42); m.way.append((36, 41)); m.add("thorn_wall", (33, 41), "thorn_loop", cells=[[33, 41], [33, 42]]); m.add("hint", (35, 40), "hint_thorn", kind="scratch", dir="w")
    m.add("sigil_root", (60, 40), "sigil_ledge", to=[60, 35]); m.room(57, 31, 63, 36, "="); m.add("chest", (58, 32), "sec_sigil", secret=True, contents={"gold": 110, "sacred_sap": 6})
    # The bridges.
    bridge(m, "tree_roots", [(x, 23) for x in range(34, 38)], "e", ["lamp_nw", "lamp_se"])
    m.goal("Cross the grown bridge to the Watchtree", (33, 23)); m.goal("Take the root heart", (43, 26)); m.add("key_item", (43, 26), "heart", item="root_heart")
    m.add("checkpoint", (39, 22), "cp5"); m.add("firefly_lamp", (48, 27), "lamp_isle", path=[[49, 25], [53, 25]])
    bridge(m, "out_roots", [(x, 25) for x in range(50, 54)], "e", ["lamp_isle"]); m.room(54, 22, 62, 28); m.foe("bark_mask", (58, 24)); m.foe("ember_sprite", (59, 27))
    m.goal("Leave by the last bridge", (48, 25)); m.add("exit", (61, 25), "exit")
    m.write()


def level_4_d():
    m = Map("4-D", "Rootbound Sanctuary", 48, 48, 4505, "sanctuary", "Go down to the heartwood", "intro_4_d", 16,
            "Up and round, clockwise. The root door (root heart), the Sap Chamber (two lamps round a sap pit; Teks's safe growth crosses it), the "
            "Ember Gallery (five strips of fire in turns), the lift room with its elite and a block for the lift's plate, Guardian's Rest (the Keeper, "
            "a mini-boss whose bark takes little; only its knots take full damage) and the Heartwood Chamber (two lamps grow the last bridge under attack). "
            "Extras: Teks's growth in the pit, Totoy's cracked wall in the gallery, Nene's vine in the lift room. Secret: a memory of the Kapre behind a bramble.", theme="sanctuary")
    m.room(4, 41, 13, 46); m.add("start", (8, 45), "start", facing=0); m.add("checkpoint", (8, 43), "cp1")
    m.room(8, 40, 8, 40); m.goal("Open the root door", (8, 42)); m.add("gate", (8, 40), "root_door", requires_item="root_heart")
    # Sap Chamber.
    m.room(3, 27, 16, 39); m.room(6, 30, 12, 36, " "); m.room(8, 33, 10, 34); m.add("hidden", (9, 36), "hid_teks", cells=[[9, 36], [9, 35]], h=0); m.extra("teks", (9, 33), 110)
    m.goal("Wake both lamps in the sap chamber", (4, 29)); m.add("firefly_lamp", (4, 28), "lamp_sap_a"); m.way.append((14, 28)); m.add("firefly_lamp", (15, 28), "lamp_sap_b")
    m.foe("bark_mask", (4, 33), (12, 28)); m.foe("thorn_crawler", (14, 35)); m.foe("ember_sprite", (8, 28))
    m.room(17, 33, 18, 33); m.add("gate", (17, 33), "sap_gate", mode="all"); m.link(("lamp_sap_a", "sap_gate"), ("lamp_sap_b", "sap_gate"))
    # Ember Gallery.
    m.room(19, 30, 32, 36); m.add("checkpoint", (19, 34), "cp2"); m.goal("Cross the ember gallery", (31, 33))
    for i, x in enumerate((21, 23, 25, 27, 29)):
        m.add("fire_vent", (x, 33), "strip_%d" % (i + 1), cells=[[x, y] for y in range(30, 37)], off=2.8, on=1.4, shift=1.1 * i)
    m.foe("ember_sprite", (26, 31), (28, 35)); m.foe("bark_mask", (30, 31))
    m.room(24, 37, 24, 37); m.add("barrier", (24, 37), "bar_totoy", material="cracked"); m.room(21, 38, 27, 42); m.extra("totoy", (22, 40), 110); m.add("hint", (24, 36), "hint_bar", kind="scratch", dir="s")
    m.room(33, 33, 34, 33)
    # The branch lift.
    m.room(35, 28, 45, 41); m.add("checkpoint", (35, 34), "cp3"); m.goal("Set the block on the plate", (38, 37))
    m.foe("bark_mask", (41, 32), prefix="elite", elite=True); m.foe("bark_mask", (43, 35)); m.foe("ember_sprite", (38, 30)); m.foe("thorn_crawler", (42, 39))
    m.add("block", (38, 36), "lift_block", weight="light"); m.add("plate", (42, 36), "lift_plate", block="lift_block"); m.add("lift", (43, 29), "branch_lift", to=[43, 25], mode="all", look="cliff")
    m.link(("lift_plate", "branch_lift")); m.add("hint", (42, 30), "hint_lift", kind="glow")
    m.add("switch", (45, 41), "rope_nene", style="rope"); m.add("hint", (44, 40), "hint_rope", kind="glow"); m.room(37, 42, 37, 42); m.add("gate", (37, 42), "gate_nene"); m.room(34, 43, 41, 45); m.extra("nene", (35, 44), 110); m.link(("rope_nene", "gate_nene"))
    # Guardian's Rest.
    m.room(31, 12, 45, 25, "%"); m.goal("Ride the branch lift", (43, 29)); m.add("checkpoint", (43, 24), "cp4"); m.goal("Quiet the Keeper of the Rest", (39, 19))
    keeper = m.foe("root_guardian", (37, 17), prefix="keeper", rest=True)
    m.room(29, 17, 30, 17, "%"); m.add("gate", (30, 17), "rest_out"); m.add("encounter", (41, 22), "rest_fight", enemies=keeper, gates=["rest_out"])
    # Heartwood Chamber.
    m.room(12, 8, 28, 25, "%"); m.room(17, 8, 21, 25, " "); m.goal("Wake the heartwood lamps", (26, 11)); m.add("firefly_lamp", (27, 9), "lamp_hw_a"); m.way.append((26, 23)); m.add("firefly_lamp", (27, 24), "lamp_hw_b")
    m.foe("thorn_crawler", (25, 13)); m.foe("bark_mask", (24, 21)); m.foe("ember_sprite", (15, 11), (15, 22))
    bridge(m, "heart_roots", [(x, 17) for x in range(21, 16, -1)], "w", ["lamp_hw_a", "lamp_hw_b"], h=3)
    m.room(24, 7, 24, 7, "%"); m.add("thorn_wall", (24, 7), "thorn_memory", secret=True); m.room(20, 2, 28, 6, "%"); m.add("npc", (22, 4), "memory", npc_id="guardian_memory", name="Old memory", dialogue="npc_guardian_memory", sign=True, facing=-90)
    m.add("chest", (27, 3), "sec_memory", secret=True, contents={"gold": 90, "sacred_sap": 5})
    m.room(10, 17, 11, 17, "%"); m.room(3, 12, 9, 22, "%"); m.goal("Cross to the heartwood stair", (13, 17)); m.add("checkpoint", (8, 18), "cp5"); m.add("exit", (5, 15), "exit")
    for i, (at, face) in enumerate((((8, 41), 0), ((18, 33), 90), ((34, 33), 90), ((29, 17), 90), ((11, 17), 90))):
        m.add("root_arbor", at, "arbor_%d" % i, facing=face)
    for i, (at, face) in enumerate((((10, 39), 180), ((33, 27), 90), ((39, 10), 180), ((44, 10), 180), ((10, 10), 180))):
        m.add("root_totem", at, "totem_%d" % i, size=2, facing=face); m.room(at[0], at[1], at[0] + 1, at[1] + 1, "#")
    for c in ((5, 45), (12, 45), (3, 38), (16, 38), (3, 31), (16, 30), (32, 30), (32, 36), (45, 32), (35, 40), (31, 12), (45, 13), (31, 25), (28, 14), (12, 9), (12, 25), (3, 12), (3, 22)):
        m.add("lantern", c, lit=True)
    m.write()


def level_4_b():
    m = Map("4-B", "Kapre", 24, 24, 4606, "heartwood", "Clear the smoke from the Kapre's eyes", "pre_boss_4", 16,
            "A checkpoint glade, a short climb between roots, and the heartwood: a round clearing under the Watchtree. P1 stomps, P2 smoke "
            "with a clear lane, three root knots and falling branches, P3 the low sweep. Beaten, he walks to the west side and sits. "
            "Rewards (heart, Root Sigil, exit) appear then. Extras are in the glade. BALANCE NOTE: 950 hp; knots cut damage to 0.35 until all three "
            "break, which stuns him for 3.6 s at 1.6x, as do a turned branch or sweep; about 3-6 minutes at level 16.", theme="kapre_wood")
    for y in range(24):
        for x in range(24):
            if (x - 12) ** 2 + (y - 9) ** 2 <= 7.2 ** 2:
                m.g[y][x] = "."
    m.room(12, 16, 12, 18); m.room(9, 19, 15, 21); m.room(11, 22, 13, 22)
    m.add("start", (12, 21), "start", facing=0); m.add("checkpoint", (12, 19), "cp"); m.goal("Face the Kapre", (12, 15))
    m.add("enemy", (12, 8), "kapre", kind="kapre", radius=12.0, rest=[6, 9])
    m.add("heart", (12, 6), "boss_heart", hidden_until_boss=True)
    m.add("key_item", (14, 9), "sigil_gift", item="root_sigil", dialogue="after_kapre", hidden_until_boss=True)
    m.add("exit", (12, 3), "exit", hidden_until_boss=True)
    m.room(8, 20, 8, 20); m.room(5, 19, 7, 21); m.add("barrier", (8, 20), "bar_totoy", material="cracked"); m.extra("totoy", (6, 20), 120); m.add("hint", (9, 20), "hint_bar", kind="scratch", dir="w")
    m.add("switch", (15, 21), "rope_nene", style="rope"); m.room(16, 20, 16, 20); m.room(17, 19, 19, 21); m.add("gate", (16, 20), "gate_nene")
    m.add("hint", (14, 21), "hint_rope", kind="glow"); m.extra("nene", (18, 20), 120); m.link(("rope_nene", "gate_nene"))
    m.extra("teks", (11, 22), 120, hidden=True)
    m.add("offering_stump", (10, 19), "stump_a"); m.add("root_arbor", (12, 17), "arbor", facing=0); m.add("watchtree", (19, 0), "the_watchtree", size=3)
    m.write()


LEVELS = {"4-1": level_4_1, "4-2": level_4_2, "4-3": level_4_3, "4-4": level_4_4, "4-D": level_4_d, "4-B": level_4_b}

if __name__ == "__main__":
    for level in sys.argv[1:] or LEVELS:
        LEVELS[level]()
