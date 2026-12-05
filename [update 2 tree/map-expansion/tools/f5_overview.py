# f5_overview.py (F5, 2026-11-24): list the dump's units with part counts, tags and attributes.
import json, sys, collections
ROOT = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[update 2 tree\map-expansion\stage_readback"

def load():
    units = []
    for fn in ("F5_stunts.lua", "F5_stunts_2.lua"):
        with open(ROOT + "\\" + fn, encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if line:
                    units.append(json.loads(line))
    return units

if __name__ == "__main__":
    units = load()
    mode = sys.argv[1] if len(sys.argv) > 1 else "list"
    if mode == "list":
        for u in units:
            tags = collections.Counter()
            names = collections.Counter()
            for p in u["parts"]:
                for t in p.get("t", []):
                    tags[t] += 1
                names[p["n"]] += 1
            print(u["name"], len(u["parts"]), "attrs", u.get("attrs"), "tags", u.get("tags"))
            print("   ptags", dict(tags))
            print("   names", dict(names.most_common(25)))
            print("   models", [(m["n"], m["tags"], m["attrs"]) for m in u["models"]][:12])
    elif mode == "unit":
        want = sys.argv[2]
        filt = sys.argv[3] if len(sys.argv) > 3 else None
        for u in units:
            if u["name"] == want:
                for p in u["parts"]:
                    if filt and filt not in p["n"] and filt not in json.dumps(p.get("t")) and filt not in p.get("p", ""):
                        continue
                    cf = p["cf"]
                    print(p["n"], p["k"], "pos", cf[0:3], "rot", cf[3:12], "size", p["s"], "t", p.get("t"), "a", p.get("a"), "cc", p.get("cc"), "tr", p.get("tr"), "m", p.get("m"), "p", p.get("p"))
