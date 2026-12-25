#!/usr/bin/env python3
"""Draws World 6's six levels (the Realm of Darkness) as plain rooms: data/levels/6-*.json.

    python3 tools/dev/make_world6.py [6-1 ...]      # overwrites them, unshaped
    python3 tools/dev/shape_level.py 6-1 ...        # bends trails, adds set pieces and islands
    python3 tools/dev/png_gray.py data/levels/6-1.json ...   # hills (not 6-D and 6-B)

Then run the tests (tests/integration/test_world6.gd). world_map_kit.py explains the characters.
"""
import sys

from world_map_kit import Map

SOLID_DECOR = ["fallen_king", "barrack_tent", "dark_throne", "citadel_far"]
OPEN_DECOR = ["dark_gate", "war_banner", "spirit_cage", "chain_post", "dark_brazier", "court_ring"]
PLANS = {
    "6-1": {"mood": "ash_plain", "carve": 0.55, "grow": 0.45, "islands": 5, "landmarks": [
        ("lm_king", "fallen_king", 2, 26, 36), ("lm_ruin_a", "ruin", 2, 13, 33), ("lm_ruin_b", "ruin", 2, 72, 30), ("lm_kalesa", "kalesa", 2, 56, 41),
        ("lm_post_a", "chain_post", 0, 33, 37), ("lm_post_b", "chain_post", 0, 57, 35)]},
    "6-2": {"mood": "lava_road", "carve": 0.0, "grow": 0.0, "islands": 0, "landmarks": [
        ("lm_king", "fallen_king", 2, 74, 5), ("lm_ruin", "ruin", 2, 5, 22), ("lm_post_a", "chain_post", 0, 4, 12), ("lm_post_b", "chain_post", 0, 80, 40)]},
    "6-3": {"mood": "six_seals", "carve": 0.4, "grow": 0.3, "islands": 3, "landmarks": [
        ("lm_king", "fallen_king", 2, 50, 30), ("lm_ruin", "ruin", 2, 36, 30)]},
    "6-4": {"mood": "barracks", "carve": 0.3, "grow": 0.25, "islands": 0, "landmarks": [
        ("lm_ruin", "ruin", 2, 80, 28), ("lm_king", "fallen_king", 2, 12, 24, -90)]},
    "6-D": {"mood": "citadel", "pillars": 4, "landmarks": []},
    "6-B": {"mood": "night_throne", "open_sky": True, "landmarks": []},
}


def folk(m, at, id, name, look, color, facing, **k):
    m.add("npc", at, id, look=look, npc_id=id, name=name, color=color, dialogue="npc_" + id, facing=facing, **k)


def rect(x0, y0, x1, y1):
    return [[x, y] for y in range(y0, y1 + 1) for x in range(x0, x1 + 1)]


def tents(m, *spots):
    for i, (x, y, face) in enumerate(spots):
        m.add("barrack_tent", (x, y), "tent_%d" % i, size=2, facing=face)
        m.room(x, y, x + 1, y + 1, "#")


def level_6_1():
    m = Map("6-1", "Ashen Border", 88, 48, 6101, "ash_plain", "Break the hearts that keep the ground sick", "intro_6_1", 21,
            "A ring road round a black chasm, with the king's fallen statue on the isle in the middle. Three hearts of corruption, west, "
            "north (up the ridge, gated fight, then a drop) and east (elite husk); each broken one frees a chain, and all three swing the "
            "bridge to the isle for the last fight. The ring can be walked either way as far as the drop. Extras: Totoy's cracked wall in "
            "the west field, Nene's switch out in the chasm, Teks's hidden slabs off the east hollow. A caged spirit guide in the west, a "
            "journal page in the east, the folklore page on the ridge.", theme="ash", heightmap="6-1_height.png")
    m.room(36, 40, 52, 45); m.room(24, 34, 66, 39); m.room(12, 14, 30, 39)
    m.add("start", (44, 44), "start", facing=0)
    folk(m, (39, 42), "kuya_tomas", "Kuya Tomas", "kuya_tomas", "#7a8a4a", -90, offers=["s_guides"], claims=["s_guides"])
    folk(m, (49, 42), "apo_sinag", "Apo Sinag", "apo_sinag", "#c8743a", 90, offers=["s_journal"], claims=["s_journal"])
    m.add("campfire", (42, 42), "fire"); m.add("dark_gate", (44, 40), "gate_a", facing=0)
    m.goal("Take the ring road west", (44, 38)); m.add("checkpoint", (44, 39), "cp1")
    m.foe("corrupted_imp", (34, 36), (31, 38), (56, 36)); m.foe("void_archer", (62, 37))
    # West field: the first heart, and a cage it holds shut.
    m.goal("Break the heart in the west field", (22, 30))
    m.add("corruption", (21, 25), "heart_west", cells=rect(15, 21, 27, 28), heart=[21, 24])
    m.foe("corrupted_imp", (18, 31), (25, 31), (17, 19), (26, 19), (15, 36)); m.foe("void_archer", (28, 17)); m.foe("corrupted_husk", (22, 20))
    m.add("guide", (14, 16), "guide_west", target="spirit_guide", name="The spirit", text="The small light circles you twice and goes north."); m.link(("heart_west", "guide_west"))
    m.room(11, 34, 11, 34); m.add("barrier", (11, 34), "bar_totoy", material="cracked"); m.room(6, 32, 10, 36); m.extra("totoy", (7, 34), 110)
    m.add("hint", (12, 33), "hint_bar", kind="scratch", dir="w")
    # The ridge: up in the west, down for good in the east.
    m.room(22, 12, 27, 13, "^"); m.room(20, 4, 27, 11, "="); m.room(28, 6, 30, 8, "="); m.room(31, 3, 58, 11, "=")
    m.goal("Climb to the ridge", (24, 9)); m.add("checkpoint", (24, 10), "cp2"); m.add("folklore", (21, 5), "sec_page", page="page_ash", secret=True)
    m.goal("Break the heart on the ridge", (45, 7))
    g = m.foe("corrupted_imp", (40, 5), (50, 9), (43, 10)) + m.foe("void_archer", (53, 5), (55, 10)) + m.foe("corrupted_husk", (48, 6))
    m.room(28, 6, 30, 8, "#"); m.room(28, 7, 30, 7, "="); m.add("gate", (29, 7), "ridge_in"); m.room(59, 7, 61, 7, "="); m.add("gate", (59, 7), "ridge_out")
    m.add("encounter", (32, 7), "ridge_fight", enemies=g, gates=["ridge_in", "ridge_out"])
    m.add("corruption", (45, 7), "heart_north", cells=rect(41, 4, 49, 9), heart=[45, 6])
    m.add("war_banner", (34, 4), "banner_a", facing=180); m.add("war_banner", (56, 4), "banner_b", facing=180)
    # East hollow.
    m.room(62, 5, 78, 36); m.room(62, 5, 66, 9, "=")
    m.goal("Drop down to the east hollow", (69, 12)); m.add("checkpoint", (70, 12), "cp3")
    m.goal("Break the heart in the east hollow", (70, 22))
    m.add("corruption", (70, 23), "heart_east", cells=rect(65, 19, 75, 26), heart=[70, 23])
    m.foe("corrupted_husk", (70, 18), prefix="elite", elite=True); m.foe("corrupted_imp", (67, 17), (73, 17), (66, 30)); m.foe("void_archer", (76, 28))
    m.add("relic", (77, 14), "page_1", target="journal_page", look="page", text="'...he asked for one more. He always asked for one more.'")
    m.room(79, 20, 82, 22, " "); m.add("hidden", (79, 21), "hid_teks", cells=[[x, 21] for x in range(79, 83)], h=0); m.room(83, 19, 85, 23); m.extra("teks", (84, 21), 110)
    m.add("chest", (76, 6), "sec_corner", secret=True, contents={"gold": 90, "sacred_sap": 4})
    # The chasm and its isle.
    m.room(33, 14, 59, 32, " "); m.room(39, 19, 51, 27); m.room(44, 28, 46, 29, "#"); m.room(45, 28, 45, 29); m.room(44, 17, 46, 18, "#"); m.room(45, 17, 45, 18)
    m.room(41, 14, 49, 16); m.room(24, 33, 66, 33)
    m.add("swing_bridge", (45, 32), "isle_bridge", cells=[[45, 32], [45, 31], [45, 30]], dir="n", h=0, mode="all")
    m.link(("heart_west", "isle_bridge"), ("heart_north", "isle_bridge"), ("heart_east", "isle_bridge"))
    m.goal("Cross to the isle", (45, 33)); m.add("checkpoint", (47, 35), "cp4"); m.goal("Hold the isle", (45, 26))
    g = m.foe("shadow_guard", (42, 22), (48, 22)) + m.foe("void_archer", (40, 20), (50, 20)) + m.foe("corrupted_imp", (45, 21), (43, 25), (48, 25))
    m.add("gate", (45, 28), "isle_in"); m.add("gate", (45, 18), "isle_out")
    m.add("encounter", (45, 26), "isle_fight", enemies=g, gates=["isle_in", "isle_out"])
    m.add("dark_brazier", (40, 26), "br_a"); m.add("dark_brazier", (50, 26), "br_b")
    m.goal("Take the king's road", (45, 16)); m.add("exit", (45, 15), "exit")
    m.room(35, 24, 36, 25); m.add("switch", (35, 24), "sw_nene", accepts=["shot"]); m.add("hint", (36, 25), "hint_sw", kind="glow")
    m.room(63, 40, 63, 41); m.add("gate", (63, 40), "gate_nene"); m.room(60, 42, 67, 45); m.extra("nene", (62, 44), 110); m.link(("sw_nene", "gate_nene"))
    m.write()


def level_6_2():
    m = Map("6-2", "Broken Causeway", 88, 48, 6202, "lava_road", "Cross the broken causeway", "intro_6_2", 21,
            "Three stretches of the old royal road, one above the next, over a lake of lava: east along the top (cracked slabs, a bell that "
            "swings the missing span, an elite guard), down the tower stairs, back west along the middle in a cross wind (gated fight on the "
            "bridgehead), and east again at the bottom by updrafts to the last fight. Every stretch looks out over the ones to come. "
            "Extras: Totoy's cracked wall in the east tower, Nene's vine on the middle road, Teks's hidden slabs off the bottom road. "
            "Secrets: a page, a chest on the islet, a journal page.", theme="ash", heightmap="6-2_height.png")
    m.room(2, 3, 85, 45, " ")
    # Top road, h2, east.
    m.room(2, 5, 11, 13, "="); m.room(12, 8, 21, 11, "="); m.room(26, 6, 37, 13, "="); m.room(44, 6, 56, 13, "="); m.room(61, 3, 82, 14, "=")
    m.add("start", (4, 9), "start", facing=-90); m.add("checkpoint", (9, 9), "cp1"); m.add("dark_gate", (11, 9), "arch_a", facing=90)
    m.foe("corrupted_imp", (17, 9), (19, 10))
    for x in range(22, 26):
        m.add("crumble", (x, 9), "slab_a%d" % x, cells=[[x, 9], [x, 10]], h=2)
    m.goal("Ring the bell to swing the span", (33, 8)); m.add("switch", (34, 6), "bell_span", style="bell"); m.add("hint", (33, 7), "hint_bell", kind="glow")
    m.foe("void_archer", (36, 12), (31, 6)); m.foe("corrupted_imp", (29, 11), (32, 11))
    m.add("swing_bridge", (38, 9), "span", cells=[[x, 9] for x in range(38, 44)], dir="e", h=2); m.link(("bell_span", "span"))
    m.goal("Get past the guard on the road", (50, 9)); m.foe("shadow_guard", (50, 9), prefix="elite", elite=True); m.foe("corrupted_imp", (48, 7), (48, 12)); m.foe("void_archer", (55, 12))
    m.add("war_banner", (46, 6), "ban_a", facing=180); m.add("war_banner", (54, 6), "ban_b", facing=180)
    for x in range(57, 61):
        m.add("crumble", (x, 9), "slab_b%d" % x, cells=[[x, 9], [x, 10]], h=2)
    m.goal("Reach the east tower", (64, 9)); m.add("checkpoint", (64, 10), "cp2")
    m.add("corruption", (75, 9), "tower_heart", cells=rect(71, 7, 79, 12), heart=[76, 9]); m.foe("corrupted_husk", (72, 5))
    m.add("guide", (80, 5), "guide_road", target="spirit_guide", name="The spirit", text="The light runs ahead down the road, stops, and waits for you."); m.link(("tower_heart", "guide_road"))
    m.room(83, 11, 83, 11, "="); m.add("barrier", (83, 11), "bar_totoy", material="cracked"); m.room(84, 9, 86, 13, "="); m.extra("totoy", (85, 10), 115)
    m.add("hint", (82, 12), "hint_bar", kind="scratch", dir="e"); m.room(83, 3, 83, 10, "#"); m.room(83, 12, 83, 14, "#")
    # Down, and the middle road, h0, west, in the wind.
    m.room(64, 15, 68, 16, "^"); m.room(62, 17, 82, 27); m.goal("Go down to the middle road", (66, 20)); m.add("checkpoint", (66, 19), "cp3")
    m.foe("void_archer", (78, 25)); m.foe("corrupted_imp", (70, 24), (74, 20)); m.add("relic", (81, 26), "page_2", target="journal_page", look="page", text="'...a thousand and four nights. My voice was going.'")
    m.room(50, 21, 61, 24)
    for x, y in ((52, 21), (56, 24), (59, 21)):
        m.room(x, y, x, y, "#")
    m.add("wind", (56, 22), "wind_mid", cells=m.cells(50, 19, 61, 26), dir="s", speed=4.8, on=1.8, off=2.6)
    m.goal("Cross the bridgehead", (40, 22)); m.room(32, 17, 48, 28); m.room(49, 21, 49, 24, "#"); m.room(49, 22, 49, 22); m.room(31, 21, 31, 24, "#"); m.room(31, 22, 31, 22)
    g = m.foe("shadow_guard", (38, 20), (38, 25)) + m.foe("void_archer", (34, 18), (34, 27)) + m.foe("corrupted_imp", (42, 19), (42, 26), (36, 22))
    m.add("gate", (49, 22), "mid_in"); m.add("gate", (31, 22), "mid_out"); m.add("encounter", (47, 22), "mid_fight", enemies=g, gates=["mid_in", "mid_out"])
    m.add("switch", (46, 28), "rope_nene", style="rope"); m.add("hint", (45, 27), "hint_rope", kind="glow")
    m.room(40, 29, 40, 29); m.add("gate", (40, 29), "gate_nene"); m.room(39, 29, 39, 29, "#"); m.room(41, 29, 41, 29, "#"); m.room(38, 30, 43, 32); m.extra("nene", (41, 31), 115); m.link(("rope_nene", "gate_nene"))
    m.room(20, 21, 30, 24)
    for x in range(16, 20):
        m.add("crumble", (x, 22), "slab_c%d" % x, cells=[[x, 22], [x, 23]], h=0)
    m.foe("corrupted_husk", (24, 22)); m.room(3, 18, 15, 30); m.goal("Reach the west tower", (13, 23)); m.add("checkpoint", (12, 24), "cp4")
    m.foe("corrupted_imp", (7, 21), (9, 27)); m.add("folklore", (4, 19), "sec_page", page="page_santelmo", secret=True)
    # Bottom road, by updraft, east.
    m.room(6, 31, 10, 34); m.room(3, 35, 16, 43); m.goal("Ride the updrafts east", (14, 39))
    m.add("bounce", (15, 39), "draft_a", to=[22, 39], look="updraft"); m.room(21, 36, 27, 42)
    m.add("bounce", (26, 39), "draft_b", to=[33, 39], look="updraft"); m.room(32, 36, 38, 42); m.foe("void_archer", (37, 37)); m.foe("corrupted_imp", (24, 37), (35, 41))
    m.add("bounce", (22, 41), "draft_back", to=[15, 41], look="updraft"); m.add("bounce", (33, 41), "draft_back2", to=[26, 41], look="updraft")
    m.room(24, 32, 28, 33, "%"); m.add("bounce", (24, 36), "draft_islet", to=[26, 33], look="updraft"); m.add("bounce", (24, 32), "draft_islet_back", to=[21, 38], look="updraft"); m.add("chest", (28, 32), "sec_islet", secret=True, contents={"gold": 95, "echo_fragments": 4})
    m.room(39, 39, 47, 39, "O"); m.room(48, 34, 66, 44); m.room(47, 38, 47, 40, "#"); m.room(47, 39, 47, 39); m.goal("Win the far bank", (50, 39))
    g = m.foe("shadow_guard", (57, 37), (57, 41)) + m.foe("corrupted_husk", (61, 39)) + m.foe("void_archer", (64, 35), (64, 43)) + m.foe("corrupted_imp", (54, 36), (54, 42))
    m.add("gate", (47, 39), "far_in"); m.room(67, 38, 67, 40, "#"); m.room(67, 39, 67, 39); m.add("gate", (67, 39), "far_out"); m.add("encounter", (49, 39), "far_fight", enemies=g, gates=["far_in", "far_out"])
    m.room(56, 33, 59, 33, " "); m.add("hidden", (57, 33), "hid_teks", cells=[[57, 33], [57, 32], [57, 31], [57, 30]], h=0); m.room(55, 28, 59, 29); m.extra("teks", (56, 28), 115)
    m.room(68, 35, 83, 43); m.goal("Go on to the courtyard", (70, 39)); m.add("dark_gate", (74, 39), "arch_b", facing=90); m.add("exit", (80, 39), "exit")
    for y in range(3, 46):
        for x in (0, 1, 86, 87):
            if m.g[y][x] == " ":
                m.g[y][x] = "#"
    lake = [[x, y] for y in range(m.h) for x in range(m.w) if m.g[y][x] == " "]
    held = {tuple(c) for k in m.m if k["type"] in ("crumble", "swing_bridge", "hidden") for c in k["cells"]}
    m.add("lava", (44, 30) if m.g[30][44] == " " else (30, 30), "lake", cells=lake, h=0)
    m.write()


def level_6_3():
    m = Map("6-3", "Six-Seal Courtyard", 88, 48, 6303, "six_seals", "Break the six seals", "intro_6_3", 22,
            "A round court with the citadel road shut behind six chains, and six yards off it, one seal and one small trial each, in any "
            "order: a fight (south-west), four stones to remember (west, over cracked slabs), a circle to hold (north-west, up the steps), "
            "runaway lights (north-east, through the wind), a pulse to jump (east, past bad ground), turning arms (south-east, up an updraft). "
            "A seal warden walks the court. Then the road opens for one last fight. Extras: Totoy's block and plate in the south-west yard, "
            "Nene's far switch over the north gap, Teks's hidden bundle in the east yard. A guard with no orders and his lost tag.",
            theme="ash", heightmap="6-3_height.png")
    m.room(38, 38, 50, 45); m.room(43, 35, 45, 37); m.room(32, 16, 56, 34)
    m.add("start", (44, 43), "start", facing=0); m.add("checkpoint", (44, 36), "cp1"); m.add("dark_gate", (44, 37), "arch_s", facing=0)
    folk(m, (39, 40), "bantay", "Guard", "bantay", "#6a6088", -90, offers=["s_name"], claims=["s_name"])
    m.goal("Look round the courtyard", (44, 32)); m.add("campfire", (47, 41), "fire")
    m.foe("seal_warden", (44, 21), prefix="elite", elite=True); m.foe("shadow_guard", (41, 22), (47, 22)); m.foe("corrupted_imp", (36, 26), (52, 26)); m.foe("void_archer", (35, 18))
    for i, at in enumerate(((34, 24), (54, 24), (40, 30), (48, 30))):
        m.add("dark_brazier", at, "br_%d" % i)
    # South-west: the fight.
    m.room(28, 32, 31, 33); m.room(12, 33, 27, 45); m.goal("Break the seal in the south-west yard", (20, 38))
    m.add("seal", (19, 39), "seal_fight", trial="fight", r=6.0, foes=[["corrupted_imp", "corrupted_imp", "corrupted_imp"], ["shadow_guard", "void_archer"]])
    m.foe("corrupted_imp", (25, 35))
    m.add("block", (24, 41), "blk_totoy", weight="heavy"); m.add("plate", (24, 44), "plate_totoy", block="blk_totoy")
    m.room(11, 42, 11, 42); m.add("gate", (11, 42), "gate_totoy"); m.room(6, 40, 10, 44); m.extra("totoy", (8, 42), 120); m.link(("plate_totoy", "gate_totoy"))
    # West: the order, over cracked slabs.
    m.room(24, 21, 31, 27, " "); m.room(9, 17, 23, 30); m.goal("Break the seal in the west yard", (16, 23)); m.add("checkpoint", (22, 25), "cp2")
    for x in range(24, 32):
        m.add("crumble", (x, 24), "slab_%d" % x, cells=[[x, 24], [x, 25]], h=0)
    m.add("seal", (15, 24), "seal_order", trial="order"); m.foe("corrupted_husk", (21, 19)); m.foe("void_archer", (11, 28))
    m.add("quest_item", (10, 18), "tag", item="ambo_tag", quest="s_name", name="a polished name tag")
    # North-west: the circle, up the steps.
    m.room(30, 12, 33, 15, "^"); m.room(27, 10, 30, 13, "="); m.room(10, 3, 26, 14, "="); m.room(27, 14, 30, 15, "^"); m.goal("Break the seal in the north-west yard", (20, 8)); m.add("checkpoint", (28, 11), "cp3")
    m.add("seal", (18, 8), "seal_hold", trial="hold"); m.foe("corrupted_imp", (24, 5), (24, 12)); m.add("folklore", (11, 4), "sec_page", page="page_patintero", secret=True)
    # North-east: the lights, through the wind.
    m.room(57, 17, 64, 20); m.room(62, 13, 65, 16); m.room(57, 11, 61, 16, " "); m.room(62, 3, 80, 12); m.goal("Break the seal in the north-east yard", (72, 8))
    m.add("wind", (60, 18), "wind_ne", cells=m.cells(57, 11, 64, 20), dir="n", speed=4.8, on=1.8, off=2.6)
    m.room(59, 17, 59, 17, "#"); m.room(63, 17, 63, 17, "#")
    m.add("seal", (72, 7), "seal_motes", trial="motes"); m.foe("void_archer", (78, 4)); m.foe("corrupted_imp", (66, 10)); m.add("checkpoint", (64, 11), "cp4")
    m.add("relic", (79, 11), "page_3", target="journal_page", look="page", text="'...I said there were no more. God forgive me, he believed it.'")
    # East: the pulse, past bad ground.
    m.room(57, 25, 63, 28); m.room(64, 18, 80, 30); m.goal("Break the seal in the east yard", (72, 24))
    m.add("corruption", (65, 26), "bad_ground", cells=rect(59, 25, 68, 28), heart=[66, 26]); m.add("seal", (74, 24), "seal_pulse", trial="pulse")
    m.foe("corrupted_imp", (70, 20), (78, 28)); m.extra("teks", (79, 19), 120, hidden=True)
    # South-east: the arms, up an updraft.
    m.room(57, 32, 63, 36); m.room(64, 33, 82, 45, "%"); m.goal("Break the seal in the south-east yard", (62, 35)); m.add("bounce", (62, 34), "draft_se", to=[66, 34], look="updraft")
    m.add("seal", (74, 39), "seal_sweep", trial="sweep"); m.way.append((73, 38)); m.foe("corrupted_husk", (80, 35)); m.foe("corrupted_imp", (68, 43)); m.add("chest", (81, 44), "sec_corner", secret=True, contents={"gold": 95, "crystal_shards": 5})
    # The citadel road.
    m.room(43, 13, 45, 15); m.room(43, 13, 43, 14, "#"); m.room(45, 13, 45, 14, "#"); m.goal("Take the citadel road", (44, 15)); m.add("gate", (44, 14), "six_gate", mode="all")
    m.link(*[("seal_" + t, "six_gate") for t in ("fight", "order", "hold", "motes", "pulse", "sweep")])
    m.room(36, 3, 52, 12); m.add("checkpoint", (44, 16), "cp5")
    g = m.foe("shadow_guard", (40, 7), (48, 7)) + m.foe("void_archer", (37, 4), (51, 4)) + m.foe("corrupted_husk", (44, 6))
    m.room(53, 6, 55, 6); m.add("gate", (44, 13), "road_in"); m.add("gate", (53, 6), "road_out"); m.add("encounter", (44, 11), "road_fight", enemies=g, gates=["road_in", "road_out"])
    m.goal("Win the citadel road", (44, 10)); m.room(56, 3, 60, 8); m.add("exit", (58, 5), "exit")
    m.room(33, 6, 35, 6, " "); m.room(31, 5, 32, 7); m.add("switch", (32, 6), "sw_nene", accepts=["shot"]); m.add("hint", (31, 5), "hint_sw", kind="glow")
    m.room(52, 13, 52, 13); m.room(49, 14, 55, 14, "#"); m.room(50, 13, 54, 13, "#"); m.room(37, 13, 37, 13); m.add("gate", (37, 13), "gate_nene"); m.room(35, 14, 39, 14); m.extra("nene", (36, 14), 120); m.link(("sw_nene", "gate_nene"))
    m.write()


def level_6_4():
    m = Map("6-4", "Corrupted Barracks", 88, 48, 6404, "barracks", "Get the citadel key", "intro_6_4", 23,
            "A fort entered from the east gate. Lanes between rows of empty tents, a parade ground where the whole company wakes (gated "
            "fight), the armoury with its iron rollers (off the south side, a lever at the end opens the keep), then the keep itself: up by "
            "lift, along the wall in the wind, and the key at the top, with the captain in front of it. A quiet shrine to rest at before the "
            "citadel. Three stolen banners for Kapitan Dario, a caged guide. Extras: Totoy's heavy lever in the armoury, Nene's vine on "
            "the parade ground, Teks's hidden slabs on the wall.", theme="ash", heightmap="6-4_height.png")
    m.room(72, 18, 85, 29); m.add("start", (82, 23), "start", facing=90)
    folk(m, (77, 20), "kapitan_dario", "Kapitan Dario", "kapitan_dario", "#c8372d", 0, offers=["s_banners"], claims=["s_banners"])
    m.add("npc", (77, 27), "tao", look="tao", npc_id="tao", name="Misteryosong Tao", color="#3c4a6b", dialogue="npc_tao_stall", tao_stall=True, facing=180)
    m.add("checkpoint", (74, 23), "cp1"); m.goal("Sneak or fight through the tents", (73, 24)); m.room(69, 22, 71, 25); m.add("dark_gate", (70, 24), "arch_e", facing=90)
    # The tent rows.
    m.room(50, 9, 68, 40)
    tents(m, (53, 12, 180), (58, 12, 180), (63, 12, 180), (53, 19, 180), (58, 19, 180), (63, 19, 180), (53, 28, 0), (58, 28, 0), (63, 28, 0), (53, 35, 0), (58, 35, 0), (63, 35, 0))
    m.foe("shadow_guard", (61, 16), (55, 24), (61, 32)); m.foe("corrupted_imp", (56, 16), (66, 26), (56, 32), (66, 10)); m.foe("void_archer", (51, 10), (51, 39)); m.foe("corrupted_husk", (61, 39))
    m.add("relic", (67, 10), "ban_red", target="village_banner", text="The red one. It smells of smoke and barbecue.")
    m.add("relic", (67, 39), "ban_blue", target="village_banner", text="The blue one. Somebody mended this corner many times.")
    m.add("corruption", (54, 38), "tent_heart", cells=rect(51, 37, 57, 40), heart=[53, 39]); m.add("guide", (51, 34), "guide_tents", target="spirit_guide", name="The spirit", text="The last light bows, very politely, and is gone."); m.link(("tent_heart", "guide_tents"))
    # Parade ground.
    m.room(47, 24, 49, 24); m.room(24, 14, 46, 34); m.goal("Cross the parade ground", (45, 24)); m.add("checkpoint", (51, 24), "cp2")
    g = m.foe("shadow_guard", (30, 20), (30, 28)) + m.foe("void_archer", (26, 16), (26, 32)) + m.foe("corrupted_imp", (36, 18), (36, 30), (33, 24)) + m.foe("corrupted_husk", (29, 24))
    m.add("gate", (48, 24), "parade_in"); m.room(33, 35, 33, 36); m.add("gate", (33, 35), "parade_south"); m.add("encounter", (44, 24), "parade_fight", enemies=g, gates=["parade_in", "parade_south"])
    for i, (x, f) in enumerate(((27, 180), (32, 180), (37, 180), (42, 180))):
        m.add("war_banner", (x, 14), "ban_%d" % i, facing=f)
    m.add("switch", (45, 33), "rope_nene", style="rope"); m.add("hint", (44, 32), "hint_rope", kind="glow"); m.room(43, 13, 43, 13); m.add("gate", (43, 13), "gate_nene"); m.room(40, 10, 46, 12); m.extra("nene", (42, 11), 125); m.link(("rope_nene", "gate_nene"))
    # Armoury: rollers down a long hall.
    m.room(20, 37, 46, 45); m.goal("Find the keep's lever in the armoury", (33, 38)); m.room(20, 40, 38, 42, "#")
    for i, (x, t) in enumerate(((44, 0.0), (41, 1.4))):
        m.add("roller", (x, 37), "roll_%d" % i, to=[x, 45], speed=5.0, delay=t)
    m.add("roller", (20, 44), "roll_2", to=[38, 44], speed=5.5)
    m.foe("shadow_guard", (30, 44)); m.foe("corrupted_imp", (36, 45), (25, 43)); m.way += [(46, 41), (21, 43)]
    m.add("lever", (20, 45), "lev_keep"); m.add("hint", (21, 45), "hint_keep", kind="glow")
    m.add("lever", (46, 45), "lev_totoy", weight="heavy"); m.add("hint", (45, 44), "hint_lev", kind="scratch", dir="e"); m.room(47, 41, 47, 41); m.add("gate", (47, 41), "gate_totoy"); m.room(48, 42, 48, 42); m.room(48, 41, 48, 45); m.extra("totoy", (48, 44), 125); m.link(("lev_totoy", "gate_totoy"))
    m.add("relic", (21, 38), "ban_rooster", target="village_banner", text="The rooster. It is definitely a rooster.")
    # The keep.
    m.room(23, 24, 23, 24); m.add("gate", (23, 24), "keep_gate"); m.link(("lev_keep", "keep_gate"), ("lev_keep", "lift")); m.room(10, 18, 22, 30); m.goal("Ride up into the keep", (16, 22)); m.add("checkpoint", (20, 24), "cp3")
    m.foe("corrupted_husk", (14, 27)); m.foe("void_archer", (12, 20)); m.room(4, 24, 9, 24); m.room(3, 22, 7, 27); m.add("folklore", (4, 23), "sec_shrine", page="page_dinner", secret=True); m.add("anito", (3, 25), "shrine", facing=-90); m.room(3, 25, 3, 25, "#"); m.add("chest", (6, 27), "sec_prep", secret=True, contents={"gold": 100, "sacred_sap": 5})
    m.room(8, 5, 38, 13, " "); m.room(12, 9, 21, 13, "@"); m.add("lift", (16, 19), "lift", to=[16, 13], look="cliff"); m.room(16, 14, 16, 17, "#")
    m.room(22, 10, 28, 10, "W"); m.room(29, 8, 33, 12, "@"); m.add("wind", (24, 10), "wind_wall", cells=m.cells(21, 8, 30, 12), dir="n", speed=4.4, on=1.6, off=3.0)
    m.goal("Take the citadel key", (18, 11)); m.add("checkpoint", (19, 12), "cp4"); m.way.append((31, 10)); m.room(29, 3, 46, 7, "@")
    m.foe("shadow_guard", (38, 5), prefix="elite", elite=True); m.foe("void_archer", (44, 3)); m.foe("corrupted_imp", (36, 4), (36, 7))
    m.add("key_item", (47, 5), "key", item="citadel_key", dialogue="got_citadel_key"); m.way.append((47, 5))
    m.room(5, 10, 11, 10, " "); m.add("hidden", (11, 11), "hid_teks", cells=[[x, 11] for x in range(11, 7, -1)], h=4); m.room(4, 9, 7, 13, "@"); m.extra("teks", (5, 11), 125)
    m.room(47, 5, 49, 5, "@"); m.add("gate", (49, 5), "key_gate", requires_item="citadel_key"); m.goal("Leave by the wall road", (49, 5)); m.room(50, 2, 58, 6, "@"); m.add("exit", (56, 4), "exit")
    m.mirror(); m.write()


def level_6_d():
    m = Map("6-D", "Shadow Citadel", 48, 48, 6505, "citadel", "Climb the Shadow Citadel", "intro_6_d", 24,
            "Rooms taken from every world, going round and up. The key door; the seal hall (stones to remember); the gear bridge (rollers and "
            "a bounce over the works); the wind stair, up in a side wind; the root furnace (lava, bad ground and its heart); the echo vault "
            "(three bells inside one breath); the trial of three (any one of a rope, a heavy stone or a hidden switch, or beat its guards); the "
            "warden; the throne stair. Extras: Totoy in the seal hall, Nene over the gears, Teks in the furnace.", theme="citadel")
    m.room(18, 42, 28, 46); m.room(23, 40, 23, 41); m.add("start", (23, 45), "start", facing=0); m.add("checkpoint", (23, 43), "cp1")
    m.goal("Open the citadel", (23, 42)); m.add("gate", (23, 41), "entry_gate", requires_item="citadel_key")
    m.add("npc", (20, 43), "citadel_echo", npc_id="citadel_echo", name="A voice in the wind", dialogue="npc_citadel_echo", sign=True, facing=90)
    # Seal hall.
    m.room(16, 28, 30, 39); m.goal("Break the seal in the hall", (23, 38)); m.add("seal", (23, 33), "hall_seal", trial="order", r=5.0)
    m.way.append((21, 34)); m.foe("corrupted_imp", (18, 30), (28, 30)); m.foe("void_archer", (17, 29))
    m.room(31, 34, 31, 34); m.add("gate", (31, 34), "hall_door"); m.link(("hall_seal", "hall_door"))
    m.room(15, 36, 15, 36); m.add("barrier", (15, 36), "bar_totoy", material="cracked"); m.room(11, 34, 14, 38); m.extra("totoy", (12, 36), 130); m.add("hint", (16, 37), "hint_bar", kind="scratch", dir="w")
    # Gear bridge.
    m.room(32, 26, 45, 44); m.goal("Cross the gear bridge", (33, 34)); m.add("checkpoint", (33, 36), "cp2"); m.room(35, 27, 42, 33, " ")
    m.room(32, 26, 45, 26); m.room(36, 38, 41, 41, " "); m.add("roller", (43, 44), "roll_a", to=[43, 34], speed=4.6); m.add("roller", (32, 43), "roll_b", to=[42, 43], speed=4.6)
    m.room(37, 34, 40, 37); m.foe("shadow_guard", (44, 40)); m.foe("corrupted_imp", (34, 44))
    m.add("bounce", (39, 34), "cap_works", to=[39, 28]); m.room(38, 27, 40, 29); m.add("bounce", (40, 28), "cap_out", to=[44, 27]); m.way.append((44, 27))
    m.add("switch", (45, 44), "rope_nene", style="rope"); m.add("hint", (44, 42), "hint_rope", kind="glow"); m.room(36, 45, 36, 45); m.add("gate", (36, 45), "gate_nene"); m.room(35, 46, 42, 46); m.extra("nene", (41, 46), 130); m.link(("rope_nene", "gate_nene"))
    # Wind stair.
    m.room(43, 20, 46, 25); m.room(43, 20, 46, 21, "^"); m.room(43, 17, 46, 19, "="); m.room(43, 14, 46, 16, "%"); m.room(41, 4, 46, 13, "@"); m.room(40, 14, 42, 24, " ")
    m.add("wind", (44, 19), "wind_stair", cells=m.cells(40, 14, 46, 24), dir="w", speed=4.6, on=1.6, off=2.6); m.room(46, 23, 46, 23, "#"); m.room(43, 18, 43, 18, "#")
    m.goal("Climb the wind stair", (44, 12)); m.add("checkpoint", (44, 11), "cp3"); m.foe("void_archer", (42, 5)); m.foe("corrupted_imp", (45, 6), (42, 9))
    # Root furnace.
    m.room(39, 8, 40, 8, "@"); m.room(26, 3, 38, 14, "@"); m.room(29, 6, 35, 11, " "); m.goal("Break the furnace's heart", (36, 4)); m.way.append((27, 4))
    m.add("lava", (32, 8), "furnace", cells=rect(29, 6, 35, 11), h=4); m.add("corruption", (28, 5), "furnace_heart", cells=rect(26, 3, 30, 5) + rect(26, 6, 28, 8), heart=[27, 4])
    m.foe("corrupted_husk", (32, 13)); m.foe("corrupted_imp", (37, 13)); m.extra("teks", (38, 14), 130, hidden=True)
    m.room(25, 10, 25, 10, "@"); m.add("gate", (25, 10), "furnace_door"); m.link(("furnace_heart", "furnace_door"))
    # Echo vault.
    m.room(12, 3, 24, 14, "@"); m.goal("Ring the three echoes together", (23, 10)); m.add("checkpoint", (23, 12), "cp4")
    for i, at in enumerate(((22, 4), (13, 4), (13, 13))):
        m.add("switch", at, "echo_%d" % i, style="bell", hold=15); m.add("hint", (at[0] + (-1 if i == 0 else 1), at[1]), "hint_echo_%d" % i, kind="glow")
    m.way += [(21, 4), (14, 4), (14, 12)]; m.foe("shadow_guard", (18, 8)); m.foe("void_archer", (18, 4))
    m.add("folklore", (24, 3), "sec_page", page="page_king", secret=True)
    m.room(11, 8, 11, 8, "@"); m.add("gate", (11, 8), "echo_gate", mode="all"); m.link(*[("echo_%d" % i, "echo_gate") for i in range(3)])
    # Trial of three.
    m.room(2, 3, 10, 13, "@"); m.goal("Pass the trial of three", (8, 8))
    g = m.foe("corrupted_imp", (4, 5), (4, 11)) + m.foe("shadow_guard", (5, 8)); m.add("encounter", (9, 8), "trial_fight", enemies=g, gates=["trial_gate"])
    m.room(4, 14, 5, 15, "%"); m.room(5, 14, 5, 14, "#"); m.add("gate", (4, 14), "trial_gate"); m.room(4, 16, 4, 17, "="); m.room(4, 18, 4, 19, "^")
    # The warden, and the stair to the throne.
    m.room(2, 20, 14, 32); m.goal("Beat the warden", (5, 22)); m.add("checkpoint", (4, 21), "cp5")
    g = m.foe("seal_warden", (8, 27), prefix="elite", elite=True) + m.foe("void_archer", (3, 31), (13, 31)); m.add("gate", (4, 19), "warden_in"); m.room(8, 33, 8, 35); m.add("gate", (8, 34), "warden_out")
    m.add("encounter", (6, 23), "warden_fight", enemies=g, gates=["warden_in", "warden_out"])
    m.room(2, 36, 9, 45); m.goal("Climb to the throne", (8, 36)); m.add("exit", (5, 42), "exit"); m.add("chest", (3, 45), "sec_prep", secret=True, contents={"gold": 110, "spirit_dust": 6, "heart_piece": 1})
    for c in ((19, 45), (27, 45), (16, 28), (30, 39), (32, 44), (45, 33), (41, 4), (38, 3), (26, 14), (12, 14), (24, 14), (2, 3), (10, 13), (2, 20), (14, 20), (2, 32), (14, 32), (9, 40)):
        m.add("dark_brazier", c)
    for i, c in enumerate(((19, 39), (27, 39), (2, 36), (9, 45))):
        m.add("war_banner", c, "ban_%d" % i, facing=0)
    m.write()


def level_6_b():
    m = Map("6-B", "Hari ng Kadiliman", 24, 24, 6606, "night_throne", "Defeat Hari ng Kadiliman", "pre_boss_6", 24,
            "A terrace, a stair, and the throne room with its roof gone: a round floor over nothing, the throne at the far side, three "
            "seal points (brace, sigil, order) and four patches that turn bad in phase 2 and leave lanes between them. Everything he does "
            "to the floor is undone when he falls or the hero does. Rewards (heart, Dawn Seal, exit) appear when he falls. BALANCE NOTE: "
            "1300 hp; he cannot be beaten before the veil has come down, which floors him 5 s at 1.5x; every phase 3 chain ends in a 2.7 s rest.",
            theme="ash")
    for y in range(24):
        for x in range(24):
            d2 = (x - 12) ** 2 + (y - 9) ** 2
            if d2 <= 7.4 ** 2:
                m.g[y][x] = "."
            elif d2 <= 9.6 ** 2 and y < 17:
                m.g[y][x] = " "
    m.room(12, 16, 12, 18); m.room(9, 19, 15, 21); m.room(11, 22, 13, 22)
    m.add("start", (12, 21), "start", facing=0); m.add("checkpoint", (12, 19), "cp"); m.goal("Face the king", (12, 15))
    m.add("enemy", (12, 6), "hari", kind="hari", radius=13.0)
    m.add("court_ring", (12, 9), "court")
    m.room(11, 0, 13, 1, "#"); m.add("dark_throne", (11, 0), "throne", size=2, facing=180)
    for at, style in (((7, 10), "brace"), ((12, 3), "sigil"), ((17, 10), "order")):
        m.add("seal_point", at, "point_" + style, style=style)
    for i, (x0, y0, x1, y1) in enumerate(((8, 5, 10, 7), (14, 5, 16, 7), (8, 12, 10, 14), (14, 12, 16, 14))):
        m.add("corruption", (x0 + 1, y0 + 1), "patch_%d" % i, cells=[c for c in rect(x0, y0, x1, y1) if m.g[c[1]][c[0]] == "."], boss=True)
    m.add("heart", (12, 7), "boss_heart", hidden_until_boss=True)
    m.add("key_item", (10, 9), "seal_gift", item="dawn_seal", dialogue="after_hari", hidden_until_boss=True); m.add("exit", (12, 4), "exit", hidden_until_boss=True)
    m.room(8, 20, 8, 20); m.room(5, 19, 7, 21); m.add("barrier", (8, 20), "bar_totoy", material="cracked"); m.extra("totoy", (6, 20), 150); m.add("hint", (9, 20), "hint_bar", kind="scratch", dir="w")
    m.add("switch", (15, 21), "rope_nene", style="rope"); m.room(16, 20, 16, 20); m.room(17, 19, 19, 21); m.add("gate", (16, 20), "gate_nene")
    m.add("hint", (14, 21), "hint_rope", kind="glow"); m.extra("nene", (18, 20), 150); m.link(("rope_nene", "gate_nene")); m.extra("teks", (11, 22), 150, hidden=True)
    m.add("dark_brazier", (10, 19), "br_a"); m.add("dark_brazier", (14, 19), "br_b")
    m.write()


LEVELS = {"6-1": level_6_1, "6-2": level_6_2, "6-3": level_6_3, "6-4": level_6_4, "6-D": level_6_d, "6-B": level_6_b}

if __name__ == "__main__":
    for level in sys.argv[1:] or LEVELS:
        LEVELS[level]()
