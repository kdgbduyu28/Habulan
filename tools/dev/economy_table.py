#!/usr/bin/env python3
"""What a first run through the campaign meets and earns: enemy health per level, and the running
XP, player level and gold (main quests and enemies only, no side quests or replays).

    python3 tools/dev/economy_table.py

A world's levels should start at about the player level data/worlds.json recommends.
"""
import glob
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ELITE = 2.5


def table(name):
    out = {}
    for p in ["data/%s.json" % name] + sorted(glob.glob(os.path.join(ROOT, "data/w?/%s.json" % name))):
        out.update(json.load(open(os.path.join(ROOT, p))))
    return out


def level_for(xp):
    lv = 1
    while lv < 30 and xp >= 60 + 40 * (lv - 1):
        xp -= 60 + 40 * (lv - 1)
        lv += 1
    return lv


def main():
    foes, quests = table("enemies"), table("quests")
    worlds = json.load(open(os.path.join(ROOT, "data/worlds.json")))
    worlds = worlds if isinstance(worlds, list) else worlds.get("worlds", list(worlds.values()))
    total, purse = 0.0, 0.0
    for w in worlds:
        for lv in w.get("levels", []):
            path = os.path.join(ROOT, "data/levels/%s.json" % lv["id"])
            if not os.path.exists(path):
                continue
            hp = xp = gold = 0.0
            start = level_for(total)
            for m in json.load(open(path))["markers"]:
                if m["type"] == "enemy":
                    e, k = foes[m["kind"]], ELITE if m.get("elite") else 1
                    hp, xp, gold = hp + e["hp"] * k, xp + e["xp"] * k, gold + sum(e["gold"]) / 2
                elif m["type"] == "chest":
                    gold += m.get("contents", {}).get("gold", 0)
            for q in quests.values():
                if q["kind"] == "main" and q["goal"].get("level") == lv["id"]:
                    xp, gold = xp + q["reward"].get("xp", 0), gold + q["reward"].get("gold", 0)
            total, purse = total + xp, purse + gold
            print("%s  player %2d (recommended %2s)  enemy hp %5d  xp +%4d  gold +%4d = %5d" % (
                lv["id"], start, lv.get("rec", lv.get("recommended", "?")), hp, xp, gold, purse))


if __name__ == "__main__":
    main()
