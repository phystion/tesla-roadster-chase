# F4: a closer look at the dump: the design of each building (matched to its prototype by size / scale), how far under
# the rule each one is, doors against scale. Read-only. python -I tools/f4_dump_look.py [folder]
import json, os, collections, sys, math

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
D = json.load(open(os.path.join(MX, "fixes", "dump_building_scale.json"), encoding="utf-8"))
B = D["buildings"]
PROTOS = D["prototypes"]
LEAST = {"Pack": 0.62, "Prefab": 0.9, "House": 1.0}


def fp(b):
    """footprint along the building's own axes (width = local X, depth = local Z) from the world box and yaw"""
    yaw = round(b["yaw"]) % 180
    if yaw == 90:
        return b["sz"], b["sx"]
    return b["sx"], b["sz"]


def match(b):
    kind = b.get("kind")
    if kind not in ("Pack", "Prefab"):
        return None, None
    s = b["scale"]
    w, d = fp(b)
    best, err = None, 1e9
    for p in PROTOS:
        if p["group"] != kind:
            continue
        e = abs(w / s - p["sx"]) + abs(d / s - p["sz"]) + 0.5 * abs(b["sy"] / s - p["sy"])
        if e < err:
            best, err = p, e
    return best, err


rows = collections.defaultdict(list)
for b in B:
    p, e = match(b)
    b["_p"] = p
    b["_e"] = e
    rows[b["f"]].append(b)

only = sys.argv[1] if len(sys.argv) > 1 else None
for f in sorted(rows):
    if only and f != only:
        continue
    L = rows[f]
    print("==", f, len(L))
    errs = [b["_e"] for b in L if b["_e"] is not None]
    if errs:
        errs.sort()
        print("   match error median %.1f  p90 %.1f  max %.1f" % (errs[len(errs) // 2], errs[int(len(errs) * 0.9)], errs[-1]))
    by = collections.Counter()
    under = collections.Counter()
    for b in L:
        k = b.get("kind") or ("House" if b["n"].startswith("House") or (b.get("door") == 8 or False) else "nil")
        name = b["_p"]["n"] if b["_p"] else b["n"]
        by[(b.get("kind"), name)] += 1
        least = LEAST.get(b.get("kind"))
        if least and b["scale"] < least - 1e-6:
            under[(b.get("kind"), name)] += 1
    for (k, n), c in sorted(by.items(), key=lambda t: (str(t[0][0]), t[0][1])):
        sc = [b["scale"] for b in L if (b.get("kind"), (b["_p"]["n"] if b["_p"] else b["n"])) == (k, n)]
        print("   %-7s %-12s %4d  under %4d   scale %.2f .. %.2f" % (k, n, c, under[(k, n)], min(sc), max(sc)))
    # door vs scale consistency
    odd = [b for b in L if b.get("door") is not None and b.get("kind") in LEAST and b["scale"] >= LEAST[b["kind"]] and b["door"] < 6.2]
    if odd:
        print("   door < 6.2 but scale ok:", [(b["n"], b["kind"], b["scale"], b["door"]) for b in odd])
    nk = [b for b in L if b.get("kind") is None]
    if nk:
        print("   no kind:", collections.Counter((round(b["scale"], 2), b.get("door")) for b in nk).most_common(12))
