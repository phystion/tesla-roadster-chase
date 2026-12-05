"""Print a parsed rig's part sizes, joints (C0 / C1 positions) and scale values (from rbxm_rig.py's JSON)."""
import json
import sys

d = json.load(open(sys.argv[1]))
names = {int(k): v["props"].get("Name", "?") for k, v in d.items()}
for k, v in d.items():
    c, p = v["class"], v["props"]
    if c in ("MeshPart", "Part"):
        print("%-10s %-16s size %s  pos %s" % (c, p.get("Name"), [round(x, 4) for x in (p.get("Size") or p.get("size") or [])],
                                              [round(x, 4) for x in p.get("CFrame", {}).get("p", [])]))
for k, v in d.items():
    c, p = v["class"], v["props"]
    if c == "Motor6D":
        print("Motor6D %-14s %s -> %s  C0 %s  C1 %s" % (p.get("Name"), names.get(p.get("Part0")), names.get(p.get("Part1")),
                                                     [round(x, 4) for x in p["C0"]["p"]], [round(x, 4) for x in p["C1"]["p"]]))
for k, v in d.items():
    c, p = v["class"], v["props"]
    if c in ("NumberValue",) or (c == "Humanoid"):
        print(c, p.get("Name"), p.get("Value", ""), "HipHeight", p.get("HipHeight", ""))
if len(sys.argv) > 2:
    for k, v in d.items():
        c, p = v["class"], v["props"]
        if c == "Attachment" and "Rig" in p.get("Name", "") or (c == "Attachment" and "Grip" in p.get("Name", "")):
            print("Att %-28s in %-16s %s" % (p.get("Name"), names.get(v["parent"]), [round(x, 4) for x in p["CFrame"]["p"]]))
    for k, v in d.items():
        c, p = v["class"], v["props"]
        if c == "Vector3Value" and p.get("Name") == "OriginalSize":
            print("OriginalSize of", names.get(v["parent"]), [round(x, 4) for x in p.get("Value", [])])

