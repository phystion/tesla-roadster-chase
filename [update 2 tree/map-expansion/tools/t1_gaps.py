# Contract T1 (plan only): the least plan distance from each piece's covered / glass parts to a few named things (the Westway
# bridge and its piers' line, the Skyway's line, Starburst's walls, Highstep's walls), from the design and the dump. Read only.
#   python -I tools/t1_gaps.py
import json, os, math

HERE = os.path.dirname(os.path.abspath(__file__))
D = json.load(open(os.path.join(HERE, "t1_data", "design.json")))
W = json.load(open(os.path.join(HERE, "t1_data", "world.json")))


def segd(px, pz, a, b):
    dx, dz = b[0] - a[0], b[-1] - a[-1]
    l2 = dx * dx + dz * dz
    t = 0 if l2 < 1e-9 else max(0, min(1, ((px - a[0]) * dx + (pz - a[-1]) * dz) / l2))
    return math.hypot(px - (a[0] + dx * t), pz - (a[-1] + dz * t))


def chain(region, name):
    for ch in W["regions"][region]["chains"]:
        if ch["name"] == name:
            return ch["pts"]


def least(P, sections, line, label):
    best = (1e9, None)
    for r in P["runs"] + P["helices"]:
        for p, s in zip(r["pts"], r["section"]):
            if s in sections:
                for i in range(len(line) - 1):
                    dd = segd(p[0], p[2], line[i], line[i + 1])
                    if dd < best[0]:
                        best = (dd, (round(p[0]), round(p[2]), r["name"]))
    print("%-14s %-34s least %.0f at %s" % (P["id"], label, best[0], best[1]))


PIECE = {P["id"]: P for P in D["pieces"]}
least(PIECE["HARBOUR"], ("glass", "tube", "cut"), chain("west", "WestwayBridge"), "Westway bridge centre line")
least(PIECE["HARBOUR"], ("glass",), chain("west", "WestwayBridge"), "Westway bridge (glass part)")
least(PIECE["LOOP"], ("tube", "cut", "shaft", "road"), chain("main", "JSkyway"), "the Skyway's centre line")
# Starburst's walls and the PIT's / WELL's walls: [block, x0, z0, x1, z1, bottom?, ...]
walls = [((w[1], w[2]), (w[3], w[4])) for w in W["regions"]["main"]["Z2b"]["walls"] if isinstance(w, list) and len(w) >= 5]
best = (1e9, None)
for r in PIECE["LOOP"]["runs"]:
    for p, s in zip(r["pts"], r["section"]):
        if s in ("cut",):
            for a, b in walls:
                dd = segd(p[0], p[2], a, b)
                if dd < best[0]:
                    best = (dd, (round(p[0]), round(p[2]), r["name"]))
print("LOOP           Starburst's retaining walls (open parts) least %.0f at %s" % best)
# Highstep's walls vs the Ice Line's open parts and its portals
hw = [((w[1], w[2]), (w[3], w[4]), w[5], w[6]) for w in W["regions"]["east"]["Z4b"]["walls"] if isinstance(w, list) and len(w) >= 7]
for nm, x, z in (("west portal (riser 1)", 16462, 1060), ("corkscrew top (riser 3)", 17110, 990)):
    dd = min((segd(x, z, a, b), (round(a[0]), round(a[1]), round(b[0]), round(b[1]), t, bt)) for a, b, t, bt in hw)
    print("ICE            %-34s nearest wall piece %.0f: %s" % (nm, dd[0], dd[1]))
# the piers of Highstep's walls (Z4b.piers)
piers = W["regions"]["east"]["Z4b"].get("piers", [])
print("ICE            piers listed:", len(piers), "first:", piers[:2])
