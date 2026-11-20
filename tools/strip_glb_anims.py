#!/usr/bin/env python3
"""Keep only the named animations in a .glb and drop the binary data nobody references.

KayKit characters ship ~80-95 animations each (~4.5 MB per file). Habulan uses ~25, so
stripping the rest keeps the web build small.

    python3 -I tools/strip_glb_anims.py file.glb [file.glb ...]
"""
import json
import struct
import sys

KEEP = {
    "Idle", "Idle_Combat", "2H_Melee_Idle", "Unarmed_Idle", "Walking_A", "Running_A",
    "1H_Melee_Attack_Chop", "1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Stab",
    "2H_Melee_Attack_Chop", "2H_Melee_Attack_Spinning", "2H_Melee_Attack_Slice",
    "2H_Ranged_Shoot", "2H_Ranged_Aiming", "1H_Ranged_Shoot",
    "Spellcast_Shoot", "Spellcast_Raise", "Spellcast_Long", "Spellcast_Summon",
    "Cheer", "Taunt", "Throw", "Use_Item", "Interact", "Sit_Floor_Idle",
    "Dodge_Forward", "Hit_A", "Death_A", "Death_A_Pose", "Jump_Full_Short",
    "Unarmed_Melee_Attack_Punch_A", "Skeletons_Awaken_Floor", "Skeletons_Inactive_Floor_Pose",
    "Spawn_Ground",
}


def read_glb(path):
    data = open(path, "rb").read()
    magic, version, _length = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF" and version == 2, path
    off, doc, binc = 12, None, b""
    while off < len(data):
        clen, ctype = struct.unpack_from("<I4s", data, off)
        chunk = data[off + 8: off + 8 + clen]
        if ctype == b"JSON":
            doc = json.loads(chunk)
        elif ctype == b"BIN\x00":
            binc = chunk
        off += 8 + clen
    return doc, binc


def write_glb(path, doc, binc):
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    binc += b"\x00" * ((4 - len(binc) % 4) % 4)
    total = 12 + 8 + len(js) + (8 + len(binc) if binc else 0)
    out = struct.pack("<4sII", b"glTF", 2, total) + struct.pack("<I4s", len(js), b"JSON") + js
    if binc:
        out += struct.pack("<I4s", len(binc), b"BIN\x00") + binc
    open(path, "wb").write(out)


def strip(path):
    doc, binc = read_glb(path)
    before = len(binc)
    anims = doc.get("animations", [])
    doc["animations"] = [a for a in anims if a.get("name") in KEEP]
    if not doc["animations"]:
        del doc["animations"]

    # Accessors still in use.
    used_acc = set()
    for m in doc.get("meshes", []):
        for p in m["primitives"]:
            used_acc.update(p.get("attributes", {}).values())
            if "indices" in p:
                used_acc.add(p["indices"])
            for t in p.get("targets", []):
                used_acc.update(t.values())
    for s in doc.get("skins", []):
        if "inverseBindMatrices" in s:
            used_acc.add(s["inverseBindMatrices"])
    for a in doc.get("animations", []):
        for smp in a["samplers"]:
            used_acc.update((smp["input"], smp["output"]))

    acc = doc.get("accessors", [])
    acc_map, new_acc = {}, []
    for i, a in enumerate(acc):
        if i in used_acc:
            acc_map[i] = len(new_acc)
            new_acc.append(a)

    used_bv = {a["bufferView"] for a in new_acc if "bufferView" in a}
    used_bv.update(img["bufferView"] for img in doc.get("images", []) if "bufferView" in img)

    bvs = doc.get("bufferViews", [])
    bv_map, new_bv, new_bin = {}, [], bytearray()
    for i, bv in enumerate(bvs):
        if i not in used_bv:
            continue
        start = bv.get("byteOffset", 0)
        chunk = binc[start: start + bv["byteLength"]]
        new_bin += b"\x00" * ((4 - len(new_bin) % 4) % 4)
        nb = dict(bv)
        nb["byteOffset"] = len(new_bin)
        new_bin += chunk
        bv_map[i] = len(new_bv)
        new_bv.append(nb)

    for a in new_acc:
        if "bufferView" in a:
            a["bufferView"] = bv_map[a["bufferView"]]
    for img in doc.get("images", []):
        if "bufferView" in img:
            img["bufferView"] = bv_map[img["bufferView"]]
    for m in doc.get("meshes", []):
        for p in m["primitives"]:
            p["attributes"] = {k: acc_map[v] for k, v in p["attributes"].items()}
            if "indices" in p:
                p["indices"] = acc_map[p["indices"]]
            if "targets" in p:
                p["targets"] = [{k: acc_map[v] for k, v in t.items()} for t in p["targets"]]
    for s in doc.get("skins", []):
        if "inverseBindMatrices" in s:
            s["inverseBindMatrices"] = acc_map[s["inverseBindMatrices"]]
    for a in doc.get("animations", []):
        for smp in a["samplers"]:
            smp["input"] = acc_map[smp["input"]]
            smp["output"] = acc_map[smp["output"]]

    doc["accessors"] = new_acc
    doc["bufferViews"] = new_bv
    doc["buffers"] = [{"byteLength": len(new_bin)}]
    write_glb(path, doc, bytes(new_bin))
    kept = [a["name"] for a in doc.get("animations", [])]
    print(f"{path}: {before // 1024} KB -> {len(new_bin) // 1024} KB, {len(kept)} animations")


if __name__ == "__main__":
    for p in sys.argv[1:]:
        strip(p)
