#!/usr/bin/env python3
"""Draws World 3's six levels (the Tikbalang Mountains) as plain rooms: data/levels/3-*.json.

    python3 tools/dev/make_world3.py [3-1 ...]      # overwrites them, unshaped
    python3 tools/dev/shape_level.py 3-1 ...        # bends trails, adds set pieces and islands
    python3 tools/dev/png_gray.py data/levels/3-1.json ...   # hills (not 3-D and 3-B)

Then run the tests (tests/integration/test_world3.gd). world_map_kit.py explains the characters.
"""
import sys

from world_map_kit import Map

SOLID_DECOR = ["menhir", "horse_statue", "waterfall"]
OPEN_DECOR = ["cairn", "prayer_flags", "stone_arch"]
PLANS = {
    "3-1": {"mood": "dawn_peaks", "carve": 0.6, "grow": 0.45, "islands": 6, "landmarks": [
        ("lm_menhir_a", "menhir", 1, 12, 34), ("lm_kalesa", "kalesa", 2, 24, 42), ("lm_menhir_b", "menhir", 1, 34, 35),
        ("lm_statue", "horse_statue", 2, 39, 9), ("lm_menhir_c", "menhir", 1, 72, 16), ("lm_balete", "balete", 2, 66, 32),
        ("lm_statue_b", "horse_statue", 2, 46, 40), ("lm_cairn_a", "cairn", 0, 18, 39), ("lm_cairn_b", "cairn", 0, 34, 28),
        ("lm_cairn_c", "cairn", 0, 63, 23)]},
    "3-2": {"mood": "falls", "carve": 0.6, "grow": 0.45, "islands": 6, "landmarks": [
        ("lm_menhir_a", "menhir", 1, 18, 26), ("lm_bangka", "bangka", 0, 27, 34, 20), ("lm_balete", "balete", 2, 45, 34),
        ("lm_statue", "horse_statue", 2, 58, 13), ("lm_menhir_b", "menhir", 1, 78, 26), ("lm_ruin", "ruin", 2, 80, 38),
        ("lm_cairn_a", "cairn", 0, 14, 23), ("lm_cairn_b", "cairn", 0, 38, 23), ("lm_cairn_c", "cairn", 0, 58, 25)]},
    "3-3": {"mood": "high_camp", "carve": 0.45, "grow": 0.35, "islands": 4, "landmarks": [
        ("lm_menhir_a", "menhir", 1, 63, 8), ("lm_statue", "horse_statue", 2, 14, 40), ("lm_menhir_b", "menhir", 1, 27, 17),
        ("lm_kalesa", "kalesa", 2, 22, 30), ("lm_ruin", "ruin", 2, 6, 32), ("lm_cairn_a", "cairn", 0, 67, 41),
        ("lm_cairn_b", "cairn", 0, 62, 43), ("lm_cairn_c", "cairn", 0, 72, 42)]},
    "3-4": {"mood": "gale", "carve": 0.55, "grow": 0.4, "islands": 5, "landmarks": [
        ("lm_statue_a", "horse_statue", 2, 66, 28), ("lm_menhir_a", "menhir", 1, 80, 22), ("lm_menhir_b", "menhir", 1, 58, 22),
        ("lm_ruin", "ruin", 2, 62, 42), ("lm_menhir_c", "menhir", 1, 40, 18), ("lm_statue_b", "horse_statue", 2, 38, 40),
        ("lm_menhir_d", "menhir", 1, 63, 9), ("lm_menhir_e", "menhir", 1, 30, 7), ("lm_cairn_a", "cairn", 0, 73, 23)]},
    "3-D": {"mood": "summit", "pillars": 5, "landmarks": []},
    "3-B": {"mood": "storm_peak", "open_sky": True, "landmarks": []},
}


def folk(m, at, id, name, look, color, facing, **k):
    m.add("npc", at, id, look=look, npc_id=id, name=name, color=color, dialogue="npc_" + id, facing=facing, **k)


def level_3_1():
    m = Map("3-1", "Mountain Foot", 88, 48, 3101, "dawn_peaks", "Follow the cairns up the mountain", "intro_3_1", 9,
            "Dawn and open sky after the burrows. A guide and an old hunter at the trailhead, the cogon meadow (sleeping sentries), "
            "stairs to the shoulder (gated fight), the windy ridge (gusts push toward the drop; the rocks give shelter), a "
            "sentry elite, down into the lee, an updraft to a ledge and the last hollow (first horned charger). Extras: "
            "Totoy's cracked wall south of the meadow, Nene's far switch east of the ridge, Teks's hidden slabs west of the "
            "shoulder. Secrets: the folklore page, the updraft ledge, a ledge for the Wind Hook.", theme="mountain", heightmap="3-1_height.png")
    m.room(4, 33, 15, 43); m.room(16, 38, 19, 40); m.room(20, 28, 40, 44)
    m.add("start", (6, 38), "start", facing=-90)
    folk(m, (9, 35), "ate_luningning", "Ate Luningning", "ate_luningning", "#5aa84a", 180, offers=["s_courier"], claims=["s_courier"])
    folk(m, (13, 41), "apo_lakay", "Apo Lakay", "apo_lakay", "#8a7a5a", 0, offers=["s_hoofprints"], claims=["s_hoofprints"])
    m.add("prayer_flags", (17, 37), "flags_a", facing=90); m.room(17, 37, 17, 37)
    m.goal("Follow the cairns to the meadow", (22, 39)); m.add("checkpoint", (21, 39), "cp1")
    for i, (at, text) in enumerate((((25, 31), "Hoofprints, but only two feet made them."), ((38, 42), "They stop here, turn, and go back the same way."),
                                    ((62, 32), "Here it stood still a long time, facing the camp."))):
        m.add("clue", at, "print_%d" % (i + 1), target="hoofprint", text=text)
    m.foe("stone_sentry", (28, 41), (37, 37)); m.foe("ridge_harrier", (31, 36), (35, 31)); m.foe("forest_imp", (27, 35), (33, 42), (32, 32))
    m.room(30, 45, 30, 45); m.add("barrier", (30, 45), "bar_totoy", material="cracked"); m.room(28, 46, 32, 46)
    m.add("hint", (29, 44), "hint_bar", kind="scratch", dir="s"); m.extra("totoy", (32, 46), 70)
    m.room(22, 23, 27, 27); m.add("folklore", (24, 24), "sec_page", page="page_crossroads", secret=True)
    # Shoulder.
    m.room(30, 24, 38, 27, "^"); m.room(32, 20, 40, 23, "="); m.room(24, 7, 44, 18, "="); m.room(35, 19, 37, 19, "=")
    m.goal("Climb the shoulder", (36, 20)); m.add("checkpoint", (38, 21), "cp2")
    for i, x in enumerate((35, 36, 37)):
        m.add("gate", (x, 19), "up_%d" % i)
    m.goal("Clear the shoulder", (36, 14))
    g = m.foe("stone_sentry", (30, 9), (41, 11)) + m.foe("ridge_harrier", (33, 11), (39, 15)) + m.foe("root_husk", (28, 15)) + m.foe("forest_imp", (35, 9), (31, 14))
    m.room(45, 12, 45, 12, "="); m.add("gate", (45, 12), "up_out")
    m.add("encounter", (36, 17), "shoulder_fight", enemies=g, gates=["up_0", "up_1", "up_2", "up_out"])
    m.room(17, 10, 23, 14, " "); m.room(13, 10, 16, 14, "="); m.add("hidden", (23, 12), "hid_teks", cells=[[x, 12] for x in range(23, 16, -1)], h=2)
    m.extra("teks", (14, 12), 70)
    # Windy ridge.
    m.room(46, 9, 60, 15, "="); m.room(46, 16, 60, 19, " ")
    for x, y in ((50, 11), (51, 11), (55, 12), (56, 12)):
        m.room(x, y, x, y, "#")
    m.add("prayer_flags", (47, 9), "flags_b", facing=0)
    m.add("wind", (48, 12), "wind_ridge", cells=m.cells(48, 9, 60, 19), dir="s", speed=5.0, on=2.0, off=2.6)
    m.goal("Cross the ridge between the gusts", (53, 12)); m.room(61, 6, 74, 18, "=")
    m.add("checkpoint", (62, 12), "cp3")
    m.foe("stone_sentry", (68, 11), prefix="elite", elite=True); m.foe("ridge_harrier", (66, 13), (71, 9)); m.foe("forest_imp", (70, 14))
    m.goal("Pass the ridge's guard", (68, 15))
    m.room(75, 8, 79, 15, " "); m.room(80, 9, 83, 14, "="); m.add("switch", (81, 12), "sw_nene", accepts=["shot"]); m.add("hint", (81, 11), "hint_sw", kind="glow")
    m.room(66, 2, 70, 4, "="); m.room(68, 5, 68, 5, "="); m.add("gate", (68, 5), "gate_nene"); m.extra("nene", (68, 3), 70); m.link(("sw_nene", "gate_nene"))
    # Down into the lee.
    m.room(64, 19, 67, 20, "^"); m.room(60, 21, 84, 34); m.goal("Go down into the lee", (66, 22)); m.add("checkpoint", (65, 23), "cp4")
    m.foe("ridge_harrier", (74, 27)); m.foe("stone_sentry", (70, 31)); m.foe("forest_imp", (77, 24), (63, 30))
    m.room(79, 30, 84, 34, "%"); m.add("bounce", (75, 32), "draft_ledge", to=[80, 32], look="updraft")
    m.add("chest", (83, 33), "sec_ledge", secret=True, contents={"gold": 60, "wood": 4})
    m.room(78, 16, 84, 20, "%"); m.add("hook", (81, 24), "hook_ledge", to=[81, 19]); m.add("chest", (83, 17), "sec_hook", secret=True, contents={"gold": 90, "heart_piece": 1})
    m.room(57, 28, 59, 28); m.room(44, 24, 56, 42); m.goal("Clear the hollow", (54, 28))
    g = m.foe("horned_charger", (48, 36)) + m.foe("ridge_harrier", (50, 32), (47, 27)) + m.foe("stone_sentry", (53, 38)) + m.foe("forest_imp", (51, 40))
    m.add("gate", (57, 28), "last_in"); m.room(50, 43, 50, 43); m.add("gate", (50, 43), "last_out")
    m.add("encounter", (55, 28), "last_fight", enemies=g, gates=["last_in", "last_out"])
    m.room(45, 44, 55, 46); m.goal("Take the path to the falls", (50, 42)); m.add("exit", (53, 45), "exit")
    m.write()


def level_3_2():
    m = Map("3-2", "Split Waterfall", 88, 48, 3202, "falls", "Ring the bells and cross the water", "intro_3_2", 9,
            "One river split in two. A bell on the west bank turns the first bridge; the isle between the falls holds the lost "
            "courier, the first charger elite and two bells (one up an updraft, one behind the sentries) that turn the second; "
            "then the gusty bank above the drop and the last fight. Extras: Totoy's heavy lever on the isle, Nene's vine on the "
            "west bank, Teks's unseen bundle on the east bank. Secrets: the page, the east ledge, a ledge for the Wind Hook.",
            theme="mountain", heightmap="3-2_height.png")
    m.room(3, 18, 12, 27); m.room(13, 22, 15, 24); m.room(16, 12, 30, 38); m.room(31, 6, 35, 44, "~"); m.room(36, 14, 50, 36); m.room(51, 6, 55, 44, "~")
    m.room(56, 10, 84, 28)
    m.add("start", (5, 23), "start", facing=-90)
    m.goal("Ring the bell to turn the bridge", (20, 16)); m.add("checkpoint", (17, 23), "cp1")
    m.add("switch", (20, 15), "bell_a", style="bell"); m.add("hint", (21, 16), "hint_a", kind="glow")
    m.foe("stone_sentry", (18, 17), (23, 14)); m.foe("ridge_harrier", (25, 19), (22, 28)); m.foe("wind_wisp", (26, 32)); m.foe("forest_imp", (20, 31), (27, 24))
    m.add("swing_bridge", (31, 24), "bridge_a", cells=[[x, 24] for x in range(31, 36)], dir="e", h=0); m.link(("bell_a", "bridge_a"))
    m.goal("Cross to the isle between the falls", (37, 24)); m.add("checkpoint", (38, 24), "cp2")
    m.add("waterfall", (32, 3), "falls_a", size=3, facing=0); m.add("waterfall", (52, 3), "falls_b", size=3, facing=0)
    m.add("switch", (29, 13), "rope_nene", style="rope"); m.add("hint", (28, 14), "hint_rope", kind="glow")
    m.room(20, 5, 26, 9); m.room(23, 10, 23, 11); m.add("gate", (23, 11), "gate_nene"); m.extra("nene", (23, 7), 75); m.link(("rope_nene", "gate_nene"))
    m.add("folklore", (17, 36), "sec_page", page="page_whitehorse", secret=True)
    m.room(20, 39, 28, 44, "%"); m.add("hook", (24, 36), "hook_bank", to=[24, 40]); m.add("chest", (27, 43), "sec_hook", secret=True, contents={"gold": 90, "metal_scraps": 6})
    # Isle.
    m.add("npc", (47, 33), "berto", look="berto", npc_id="berto", name="Berto the courier", color="#c8743a", dialogue="npc_berto", facing=-90, receives="courier", receives_quest="s_courier")
    m.goal("Ring the high bell", (46, 17)); m.room(44, 14, 50, 18, "%"); m.add("bounce", (41, 19), "draft_bell", to=[45, 17], look="updraft")
    m.add("switch", (48, 15), "bell_b", style="bell"); m.add("hint", (47, 16), "hint_b", kind="glow")
    m.goal("Ring the low bell", (39, 33)); m.add("switch", (38, 34), "bell_c", style="bell"); m.add("hint", (39, 34), "hint_c", kind="glow")
    m.foe("horned_charger", (43, 28), prefix="elite", elite=True); m.foe("ridge_harrier", (41, 27), (45, 30)); m.foe("wind_wisp", (48, 21)); m.foe("stone_sentry", (40, 32), (37, 30))
    m.add("lever", (37, 16), "lev_totoy", weight="heavy"); m.add("hint", (38, 17), "hint_lev", kind="scratch", dir="w")
    m.room(43, 37, 43, 37); m.room(39, 38, 47, 41); m.add("gate", (43, 37), "gate_totoy"); m.extra("totoy", (41, 40), 75); m.link(("lev_totoy", "gate_totoy"))
    m.add("swing_bridge", (51, 25), "bridge_b", cells=[[x, 25] for x in range(51, 56)], dir="e", h=0, mode="all"); m.link(("bell_b", "bridge_b"), ("bell_c", "bridge_b"))
    # Gusty bank.
    m.goal("Cross to the far bank", (57, 25)); m.add("checkpoint", (58, 24), "cp3")
    m.room(62, 14, 78, 19, " ")
    for x, y in ((65, 23), (66, 23), (71, 22), (72, 22), (76, 23), (77, 23)):
        m.room(x, y, x, y, "#")
    m.add("prayer_flags", (61, 22), "flags", facing=0)
    m.add("wind", (62, 22), "wind_bank", cells=m.cells(62, 14, 78, 26), dir="n", speed=5.0, on=2.0, off=2.4)
    m.goal("Keep to the rocks when the wind blows", (80, 24))
    m.foe("ridge_harrier", (69, 26), (82, 18)); m.foe("wind_wisp", (74, 27), (81, 21))
    m.room(80, 10, 84, 13, "%"); m.add("bounce", (76, 12), "draft_ledge", to=[81, 12], look="updraft"); m.add("chest", (83, 11), "sec_ledge", secret=True, contents={"gold": 60, "spirit_dust": 4})
    m.foe("stone_sentry", (66, 12), (72, 11)); m.extra("teks", (57, 11), 75, hidden=True)
    m.room(80, 29, 80, 30); m.room(62, 31, 84, 40); m.goal("Clear the lower bank", (80, 32))
    g = m.foe("horned_charger", (70, 35)) + m.foe("wind_wisp", (66, 33)) + m.foe("ridge_harrier", (75, 37), (68, 38)) + m.foe("stone_sentry", (77, 34), (64, 37))
    m.add("checkpoint", (81, 27), "cp4"); m.add("gate", (80, 29), "last_in"); m.room(73, 41, 73, 41); m.add("gate", (73, 41), "last_out")
    m.add("encounter", (80, 31), "last_fight", enemies=g, gates=["last_in", "last_out"])
    m.room(66, 42, 80, 46); m.goal("Go up to the camp", (73, 40)); m.add("exit", (77, 44), "exit")
    m.write()


def level_3_3():
    m = Map("3-3", "Rope Bridge Camp", 88, 48, 3303, "high_camp", "Mend the long bridge", "intro_3_3", 10,
            "A camp of climbers cut off when the long bridge was turned aside. Three wings in any order: the coil of rope on the north "
            "shelf (updraft), the planks in the fog hollow (cairns mark the way; gated fight), the pulley over crumbling "
            "slabs to the west. All three swing the bridge; an elite charger holds the road. Three mountain bells for Lola "
            "Bising, a lost compass on the shelf, Tao's stall. Extras: Totoy's cracked wall by the huts, Nene's vine in the fog, "
            "Teks's hidden slabs off the west ledge. A ledge on the road waits for the Wind Hook.", theme="mountain", heightmap="3-3_height.png")
    m.room(3, 19, 10, 26); m.room(11, 22, 13, 23); m.room(14, 13, 44, 34)
    m.add("start", (5, 23), "start", facing=-90)
    m.goal("Speak with Kapitana Sabel", (27, 21)); m.add("checkpoint", (15, 23), "cp1")
    folk(m, (28, 20), "kapitana_sabel", "Kapitana Sabel", "kapitana_sabel", "#c8372d", 0)
    folk(m, (19, 17), "mang_isko", "Mang Isko", "mang_isko", "#3a78b8", 0, offers=["s_compass"], claims=["s_compass"])
    folk(m, (36, 17), "lola_bising", "Lola Bising", "lola_bising", "#d86a8a", 0, offers=["s_bells"], claims=["s_bells"])
    m.add("npc", (33, 27), "tao", look="tao", npc_id="tao", name="Misteryosong Tao", color="#3c4a6b", dialogue="npc_tao_stall", tao_stall=True, facing=0)
    for i, (at, face) in enumerate((((18, 14), 0), ((34, 14), 0), ((41, 31), 180), ((24, 14), 0), ((27, 32), 180))):
        m.add("hut", at, "hut_%d" % i, size=2, facing=face); m.room(at[0], at[1], at[0] + 1, at[1] + 1, "#")
    m.add("campfire", (24, 24), "fire"); m.add("prayer_flags", (28, 18), "flags_a", facing=0); m.add("bunting", (27, 28), "bunting_a", facing=0)
    # North shelf (rope).
    m.room(20, 3, 40, 10, "="); m.room(29, 11, 32, 12, "=")
    m.add("bounce", (30, 16), "draft_shelf", to=[30, 11], look="updraft"); m.add("hint", (31, 17), "hint_shelf", kind="glow")
    m.goal("Get the rope from the north shelf", (36, 5)); m.add("tool", (36, 5), "rope", look="rope", name="the long rope")
    m.foe("ridge_harrier", (28, 7), (34, 8)); m.foe("stone_sentry", (24, 6), (34, 5)); m.foe("forest_imp", (32, 6), (37, 8))
    m.add("quest_item", (21, 4), "compass", item="isko_compass", quest="s_compass", name="Isko's compass")
    m.add("folklore", (39, 4), "sec_page", page="page_shirt", secret=True)
    m.add("switch", (39, 9), "bell_shelf", style="bell", hold=4, quest="mountain_bell", secret=True)
    # Fog hollow (planks).
    m.room(20, 35, 20, 37); m.add("gate", (20, 37), "fog_in"); m.room(8, 38, 34, 46)
    m.add("fog_bank", (20, 40), "fog", cells=m.cells(8, 38, 34, 46), near=15.0)
    m.goal("Find the planks in the fog hollow", (20, 40)); m.add("checkpoint", (20, 33), "cp2")
    g = m.foe("wind_wisp", (28, 41), (12, 41)) + m.foe("stone_sentry", (15, 43), (24, 44)) + m.foe("forest_imp", (26, 40), (13, 44)) + m.foe("ridge_harrier", (18, 44))
    m.add("encounter", (20, 39), "fog_fight", enemies=g, gates=["fog_in"])
    m.add("tool", (30, 43), "planks", look="planks", name="the bridge planks"); m.way.append((30, 43))
    m.add("switch", (33, 45), "rope_nene", style="rope"); m.add("hint", (32, 44), "hint_rope", kind="glow")
    m.room(35, 41, 39, 41); m.add("gate", (35, 41), "gate_nene"); m.extra("nene", (38, 41), 80); m.link(("rope_nene", "gate_nene"))
    # East ledge (pulley).
    m.room(45, 18, 47, 18); m.room(48, 8, 52, 22, " ")
    for x in range(48, 53):
        m.add("crumble", (x, 18), "slab_%d" % x, cells=[[x, 18]], h=0)
    m.room(53, 7, 66, 22); m.room(60, 7, 66, 12, "^"); m.room(62, 7, 66, 10, "=")
    m.goal("Fetch the pulley over the cracked slabs", (64, 8)); m.add("tool", (64, 8), "pulley", look="pulley", name="the great pulley")
    m.foe("stone_sentry", (57, 12), (61, 19)); m.foe("ridge_harrier", (60, 14), (63, 11)); m.foe("wind_wisp", (56, 10)); m.foe("forest_imp", (58, 17))
    m.add("switch", (55, 21), "bell_ledge", style="bell", hold=4, quest="mountain_bell", secret=True)
    m.add("switch", (43, 14), "bell_camp", style="bell", hold=4, quest="mountain_bell", secret=True)
    m.add("hidden", (52, 10), "hid_teks", cells=[[x, 10] for x in range(52, 47, -1)], h=0); m.room(46, 9, 47, 11); m.extra("teks", (46, 10), 80)
    m.add("checkpoint", (54, 18), "cp3")
    m.room(13, 17, 13, 17); m.add("barrier", (13, 17), "bar_totoy", material="cracked"); m.room(9, 15, 12, 17); m.extra("totoy", (10, 16), 80)
    m.add("hint", (14, 18), "hint_bar", kind="scratch", dir="w")
    # The long bridge and the road.
    m.room(45, 28, 47, 28); m.room(48, 25, 54, 45, " ")
    m.add("swing_bridge", (48, 28), "long_bridge", cells=[[x, 28] for x in range(48, 55)], dir="e", h=0, mode="all")
    m.link(("rope", "long_bridge"), ("planks", "long_bridge"), ("pulley", "long_bridge"))
    m.goal("Cross the long bridge", (47, 28)); m.room(55, 26, 58, 30); m.room(59, 24, 84, 45); m.add("checkpoint", (56, 28), "cp4")
    m.goal("Beat the road's guard", (70, 34))
    m.foe("horned_charger", (71, 33), prefix="elite", elite=True); m.foe("ridge_harrier", (68, 32), (73, 35)); m.foe("stone_sentry", (76, 30)); m.foe("wind_wisp", (70, 36))
    m.room(79, 41, 84, 45, "%"); m.add("hook", (75, 43), "hook_road", to=[80, 43]); m.add("chest", (83, 44), "sec_hook", secret=True, contents={"gold": 100, "crystal_shards": 5})
    m.add("chest", (61, 44), "sec_corner", secret=True, contents={"gold": 60, "wood": 6})
    m.goal("Go up to the Wind Shrine", (80, 24)); m.room(80, 20, 80, 23); m.room(74, 12, 85, 19); m.add("exit", (80, 14), "exit")
    m.mirror(); m.write()


def level_3_4():
    m = Map("3-4", "Wind Shrine", 88, 48, 3404, "gale", "Set the cliff lift moving", "intro_3_4", 11,
            "A shrine yard in a gale, played from east to west. The cliff lift needs three counterweights: from the south court (gated "
            "fight with wind wisps), the ravine isle (planks crossed between gusts, then an updraft) and the charger's den "
            "(elite; make it run into the walls). The lift climbs to the ledge with the summit key; then the gust gallery fight. "
            "Extras: Totoy's heavy block in the yard, Nene's far switch across the ravine, Teks's hidden slabs above the lift. "
            "A cave ledge in the den waits for the Wind Hook.", theme="mountain", heightmap="3-4_height.png")
    m.room(3, 19, 12, 28); m.room(13, 23, 15, 24); m.room(16, 14, 34, 34); m.room(18, 5, 34, 13, "@")
    m.add("start", (5, 23), "start", facing=-90)
    m.goal("Find the cliff lift", (24, 18)); m.add("checkpoint", (17, 23), "cp1")
    m.add("lift", (25, 15), "lift", to=[25, 11], mode="all", look="cliff"); m.add("hint", (26, 16), "hint_lift", kind="glow")
    m.foe("ridge_harrier", (22, 26), (29, 20)); m.foe("stone_sentry", (21, 18), (30, 29)); m.foe("wind_wisp", (32, 17))
    m.add("prayer_flags", (24, 24), "flags_a", facing=0)
    # South court.
    m.room(24, 35, 24, 37); m.add("gate", (24, 37), "south_in"); m.room(12, 38, 34, 46)
    m.goal("Take the weight in the south court", (24, 40))
    g = m.foe("wind_wisp", (17, 41), (30, 42)) + m.foe("stone_sentry", (20, 44), (27, 44)) + m.foe("ridge_harrier", (23, 43), (15, 43))
    m.add("encounter", (24, 39), "south_fight", enemies=g, gates=["south_in"])
    m.add("tool", (14, 44), "weight_south", look="weight", name="a counterweight"); m.way.append((14, 44))
    # Ravine.
    m.room(35, 17, 37, 19); m.room(38, 14, 62, 25, " "); m.room(38, 18, 42, 18, "O"); m.room(43, 16, 48, 21); m.room(53, 17, 57, 21, "^")
    m.goal("Take the weight on the ravine isle", (47, 19)); m.add("checkpoint", (36, 19), "cp2")
    m.add("wind", (38, 18), "wind_planks", cells=m.cells(38, 14, 42, 21), dir="s", speed=4.6, on=1.6, off=3.2)
    m.add("bounce", (48, 19), "draft_isle", to=[53, 19], look="updraft"); m.add("bounce", (54, 21), "draft_home", to=[48, 21], look="updraft")
    m.add("tool", (56, 19), "weight_isle", look="weight", name="a counterweight"); m.way.append((56, 19))
    m.foe("ridge_harrier", (47, 17)); m.foe("wind_wisp", (57, 21)); m.foe("stone_sentry", (45, 20))
    m.room(63, 18, 65, 20); m.add("switch", (64, 19), "sw_nene", accepts=["shot"]); m.add("hint", (64, 18), "hint_sw", kind="glow")
    m.room(45, 22, 45, 22); m.add("gate", (45, 22), "gate_nene"); m.room(43, 23, 47, 25); m.extra("nene", (45, 24), 85); m.link(("sw_nene", "gate_nene"))
    # The charger's den.
    m.room(35, 30, 39, 31); m.room(40, 28, 62, 45); m.goal("Take the weight from the charger's den", (42, 31)); m.add("checkpoint", (37, 31), "cp3")
    m.foe("horned_charger", (52, 36), prefix="elite", elite=True); m.foe("ridge_harrier", (50, 34), (54, 38)); m.foe("stone_sentry", (58, 41), (46, 41)); m.foe("wind_wisp", (57, 31))
    m.add("tool", (60, 43), "weight_den", look="weight", name="a counterweight"); m.way.append((60, 43))
    m.link(("weight_south", "lift"), ("weight_isle", "lift"), ("weight_den", "lift"))
    m.room(63, 33, 70, 38, "%"); m.add("hook", (59, 35), "hook_den", to=[64, 35]); m.add("chest", (69, 36), "sec_hook", secret=True, contents={"gold": 110, "spirit_dust": 6})
    m.add("block", (31, 24), "blk_totoy", weight="heavy"); m.add("plate", (31, 27), "plate_totoy", block="blk_totoy")
    m.room(15, 31, 15, 31); m.add("gate", (15, 31), "gate_totoy"); m.room(11, 30, 14, 33); m.extra("totoy", (12, 32), 85); m.link(("plate_totoy", "gate_totoy"))
    # Up the lift.
    m.goal("Ride the lift", (25, 15)); m.add("checkpoint", (27, 10), "cp4")
    m.foe("stone_sentry", (31, 7), (22, 7)); m.foe("ridge_harrier", (30, 10))
    m.room(10, 7, 17, 9, " "); m.add("hidden", (17, 8), "hid_teks", cells=[[x, 8] for x in range(17, 9, -1)], h=4); m.room(6, 7, 9, 9, "@"); m.extra("teks", (7, 8), 85)
    m.add("folklore", (19, 6), "sec_page", page="page_bells", secret=True)
    m.room(35, 9, 41, 9, "@"); m.goal("Take the summit key", (38, 9)); m.add("key_item", (38, 9), "key", item="summit_key")
    m.room(42, 3, 64, 11, "@"); m.goal("Clear the gust gallery", (45, 8))
    g = m.foe("horned_charger", (52, 6)) + m.foe("wind_wisp", (57, 8), (60, 4)) + m.foe("ridge_harrier", (50, 9), (55, 5)) + m.foe("stone_sentry", (60, 7))
    m.add("gate", (41, 9), "gal_in"); m.room(65, 7, 68, 7, "@"); m.add("gate", (65, 7), "gal_out"); m.add("encounter", (43, 9), "gal_fight", enemies=g, gates=["gal_in", "gal_out"])
    m.room(69, 3, 82, 11, "@"); m.room(72, 3, 76, 5, " "); m.add("prayer_flags", (70, 9), "flags_b", facing=90)
    m.add("wind", (72, 8), "wind_exit", cells=m.cells(71, 3, 77, 11), dir="n", speed=4.6, on=2.0, off=2.4)
    m.goal("Go on to the summit stairs", (71, 7)); m.add("exit", (80, 7), "exit")
    m.mirror(); m.write()


def level_3_d():
    m = Map("3-D", "Summit Temple", 48, 48, 3505, "summit", "Climb through the Summit Temple", "intro_3_d", 12,
            "The key door, the gust hall (a side wind over a causeway, statues for shelter), a bell in the side chamber that turns the "
            "great bridge, the bell chamber (three bells must ring together), the weight room with its elite, the fog mirror and its "
            "spirit nest, and the last stair. Extras: Totoy's cracked wall and Nene's rope in the bell chamber, Teks's hidden slabs "
            "past the side chamber.", theme="summit")
    m.room(19, 42, 27, 46); m.room(23, 41, 23, 41)
    m.add("start", (23, 45), "start", facing=0); m.add("checkpoint", (23, 43), "cp1")
    m.goal("Open the temple with the key", (23, 42)); m.add("gate", (23, 41), "entry_gate", requires_item="summit_key")
    m.add("npc", (20, 43), "carving", npc_id="temple_carving", name="Worn carving", dialogue="npc_temple_carving", sign=True, facing=90)
    # Gust hall.
    m.room(14, 31, 33, 40); m.room(14, 34, 33, 36, " "); m.room(21, 34, 26, 36)
    m.add("wind", (22, 35), "wind_hall", cells=m.cells(17, 33, 30, 37), dir="e", speed=5.0, on=1.8, off=2.4)
    m.room(20, 37, 20, 37, "#"); m.room(20, 33, 20, 33, "#")
    g = m.foe("stone_sentry", (17, 39), (30, 39)) + m.foe("wind_wisp", (24, 32)) + m.foe("ridge_harrier", (28, 32), (18, 32))
    m.goal("Cross the gust hall", (23, 38)); m.way.append((23, 32)); m.add("encounter", (23, 39), "hall_fight", enemies=g, gates=["hall_door"])
    m.room(23, 30, 23, 30); m.add("gate", (23, 30), "hall_door"); m.room(18, 26, 28, 29); m.add("checkpoint", (24, 28), "cp2")
    # Side chamber and the great bridge.
    m.room(9, 25, 17, 28); m.goal("Ring the bell to turn the great bridge", (12, 27)); m.add("switch", (11, 26), "bell_turn", style="bell"); m.add("hint", (12, 25), "hint_turn", kind="glow")
    m.foe("stone_sentry", (14, 26)); m.foe("ridge_harrier", (12, 28))
    m.room(12, 14, 34, 24, " "); m.add("swing_bridge", (23, 24), "great_bridge", cells=[[23, y] for y in range(24, 13, -1)], dir="n", h=0); m.link(("bell_turn", "great_bridge"))
    m.room(23, 25, 23, 25); m.room(9, 16, 11, 24, " "); m.room(4, 15, 8, 18)
    m.add("hidden", (10, 24), "hid_teks", cells=[[10, y] for y in range(24, 16, -1)] + [[9, 17]], h=0); m.extra("teks", (5, 17), 90)
    # Bell chamber.
    m.room(12, 4, 34, 13); m.goal("Ring three bells together", (23, 11)); m.add("checkpoint", (22, 12), "cp3")
    for i, at in enumerate(((14, 6), (23, 5), (32, 11))):
        m.add("switch", at, "chime_%d" % i, style="bell", hold=16)
        m.add("hint", (at[0] + (1 if i < 2 else -1), at[1] + 1), "hint_chime_%d" % i, kind="glow")
    m.foe("ridge_harrier", (18, 8), (28, 8)); m.foe("wind_wisp", (30, 5))
    m.room(35, 8, 36, 8); m.add("gate", (35, 8), "gate_bells", mode="all"); m.link(*[("chime_%d" % i, "gate_bells") for i in range(3)])
    m.room(11, 9, 11, 9); m.add("barrier", (11, 9), "bar_totoy", material="cracked"); m.room(6, 7, 10, 11); m.extra("totoy", (7, 9), 90); m.add("hint", (12, 11), "hint_bar", kind="scratch", dir="w")
    m.add("switch", (34, 13), "rope_nene", style="rope"); m.add("hint", (33, 12), "hint_rope", kind="glow")
    m.room(17, 3, 17, 3); m.room(14, 1, 21, 2); m.add("gate", (17, 3), "gate_nene"); m.extra("nene", (15, 1), 90); m.link(("rope_nene", "gate_nene"))
    m.add("chest", (33, 4), "sec_chest", secret=True, contents={"gold": 70, "crystal_shards": 4})
    # Weight room.
    m.room(37, 4, 45, 14); m.goal("Beat the temple's guardian", (39, 8)); m.add("checkpoint", (38, 6), "cp4")
    m.foe("stone_sentry", (42, 9), prefix="elite", elite=True); m.foe("ridge_harrier", (40, 6), (44, 12)); m.foe("wind_wisp", (44, 6))
    m.goal("Set the weight on the plate", (41, 12)); m.add("block", (39, 11), "wt_block", weight="light"); m.add("plate", (43, 11), "wt_plate", block="wt_block")
    m.room(41, 15, 41, 16); m.add("gate", (41, 15), "wt_gate"); m.link(("wt_plate", "wt_gate"))
    # Fog mirror.
    m.room(36, 17, 46, 28); m.add("fog_bank", (41, 20), "fog", cells=m.cells(36, 17, 46, 28), near=16.0); m.goal("Still the fog mirror", (41, 19))
    m.add("nest", (41, 23), "mirror", kind="spirit_nest", hp=360, open_time=7, waves=[["ridge_harrier", "ridge_harrier"], ["wind_wisp", "wind_wisp", "stone_sentry"], ["ridge_harrier", "ridge_harrier", "wind_wisp"]])
    m.room(41, 29, 41, 30); m.add("gate", (41, 29), "mirror_gate"); m.link(("mirror", "mirror_gate")); m.room(37, 31, 45, 39)
    m.add("checkpoint", (41, 32), "cp5"); m.goal("Climb the last stair", (41, 34)); m.add("exit", (41, 37), "exit")
    for i, at in enumerate(((14, 31), (32, 31), (12, 12), (44, 30))):
        m.add("horse_statue", at, "statue_%d" % i, size=2, facing=0 if at[1] < 20 else 180); m.room(at[0], at[1], at[0] + 1, at[1] + 1, "#")
    for c in ((20, 45), (26, 45), (15, 40), (32, 40), (19, 26), (27, 26), (13, 4), (34, 9), (38, 13), (45, 4), (37, 27), (46, 18), (38, 38), (44, 38)):
        m.add("lantern", c, lit=True)
    m.write()


def level_3_b():
    m = Map("3-B", "Tikbalang", 24, 24, 3606, "storm_peak", "Defeat the Tikbalang", "pre_boss_3", 12,
            "A checkpoint terrace, a short stair, and the bare summit: a round arena over the clouds with four standing stones. "
            "The rim to the east and west breaks off in phase 2 and the wind wakes. Rewards (heart, Wind Hook, exit) appear when he "
            "falls. Extras are on the terrace. BALANCE NOTE: 820 hp; a charge led into a stone stuns him for 3.4 s at 1.6x "
            "damage, and every hero has a second way to open him up, so at level 12 about ten openings (3-5 minutes).",
            theme="mountain")
    rim = {"w": [], "e": []}
    for y in range(24):
        for x in range(24):
            d2 = (x - 12) ** 2 + (y - 9) ** 2
            if d2 <= 7.4 ** 2:
                m.g[y][x] = "."
                if d2 > 5.7 ** 2 and abs(x - 12) > abs(y - 9):
                    m.g[y][x] = " "
                    rim["w" if x < 12 else "e"].append([x, y])
            elif d2 <= 9.6 ** 2 and y < 17:
                m.g[y][x] = " "
    for side, cells in rim.items():
        m.add("crumble", cells[0], "rim_" + side, cells=cells, h=0, boss=True)
    m.room(12, 16, 12, 18); m.room(9, 19, 15, 21); m.room(11, 22, 13, 22)
    m.add("start", (12, 21), "start", facing=0); m.add("checkpoint", (12, 19), "cp"); m.goal("Face the Tikbalang", (12, 15))
    m.add("enemy", (12, 7), "tikbalang", kind="tikbalang", radius=13.0)
    for i, at in enumerate(((9, 6), (15, 6), (9, 12), (15, 12))):
        m.add("standing_stone", at, "stone_%d" % i)
    m.add("wind", (12, 9), "summit_wind", cells=[c for c in m.cells(3, 0, 21, 16)], dir="e", speed=4.6, on=2.4, off=2.8, dormant=True)
    m.add("heart", (12, 6), "boss_heart", hidden_until_boss=True)
    m.add("key_item", (10, 9), "hook_gift", item="wind_hook", dialogue="after_tikbalang", hidden_until_boss=True)
    m.add("exit", (12, 3), "exit", hidden_until_boss=True)
    m.room(8, 20, 8, 20); m.room(5, 19, 7, 21); m.add("barrier", (8, 20), "bar_totoy", material="cracked"); m.extra("totoy", (6, 20), 110)
    m.add("hint", (9, 20), "hint_bar", kind="scratch", dir="w")
    m.add("switch", (15, 21), "rope_nene", style="rope"); m.room(16, 20, 16, 20); m.room(17, 19, 19, 21); m.add("gate", (16, 20), "gate_nene")
    m.add("hint", (14, 21), "hint_rope", kind="glow"); m.extra("nene", (18, 20), 110); m.link(("rope_nene", "gate_nene"))
    m.extra("teks", (11, 22), 110, hidden=True)
    m.add("cairn", (10, 21), "cairn_a"); m.add("cairn", (14, 19), "cairn_b")
    m.write()


LEVELS = {"3-1": level_3_1, "3-2": level_3_2, "3-3": level_3_3, "3-4": level_3_4, "3-D": level_3_d, "3-B": level_3_b}

if __name__ == "__main__":
    for level in sys.argv[1:] or LEVELS:
        LEVELS[level]()
