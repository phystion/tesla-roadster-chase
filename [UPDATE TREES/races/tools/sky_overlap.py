# tools/sky_overlap.py (sky agent): do the sky tracks overlap each other (catch pads included)? And do they stay
# inside the playable box VehicleService uses (Map WorldMin / WorldMax)?
#   python -I sky_overlap.py <plan.json>
import json, sys

WMIN = (-2300, -1550)
WMAX = (3600, 2950)
YMAX = 960


def footprint(t):
    """the track's XZ footprint: its pad rectangles + a box round every road quad"""
    rects = [tuple(p[:4]) for p in t["pads"]]
    pts = t["pts"]
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        if b[4] == "air":
            continue
        xs = [a[0] - abs(a[5]) * a[3] / 2, a[0] + abs(a[5]) * a[3] / 2, b[0] - abs(b[5]) * b[3] / 2, b[0] + abs(b[5]) * b[3] / 2]
        zs = [a[1] - abs(a[6]) * a[3] / 2, a[1] + abs(a[6]) * a[3] / 2, b[1] - abs(b[6]) * b[3] / 2, b[1] + abs(b[6]) * b[3] / 2]
        rects.append((min(xs) - 25, min(zs) - 25, max(xs) + 25, max(zs) + 25))  # + walls / arches / rails
    return rects


def inter(a, b):
    return min(a[2], b[2]) - max(a[0], b[0]), min(a[3], b[3]) - max(a[1], b[1])


data = {k: v for k, v in json.load(open(sys.argv[1])).items() if "error" not in v}
fp = {k: footprint(v) for k, v in data.items()}
ids = sorted(data)
bad = 0
for i, a in enumerate(ids):
    t = data[a]
    xs = [r[0] for r in fp[a]] + [r[2] for r in fp[a]]
    zs = [r[1] for r in fp[a]] + [r[3] for r in fp[a]]
    ymax = max(p[2] for p in t["pts"]) + 80  # loops / arches reach above the road
    inside = min(xs) > WMIN[0] and max(xs) < WMAX[0] and min(zs) > WMIN[1] and max(zs) < WMAX[1] and ymax < YMAX - 25
    print("%-14s x %6.0f..%6.0f z %6.0f..%6.0f top %4.0f  %s" % (a, min(xs), max(xs), min(zs), max(zs), ymax, "inside" if inside else "OUTSIDE"))
    if not inside:
        bad += 1
    for b in ids[i + 1:]:
        worst = None
        for ra in fp[a]:
            for rb in fp[b]:
                dx, dz = inter(ra, rb)
                gap = max(-dx, -dz) if (dx <= 0 or dz <= 0) else -min(dx, dz)
                if worst is None or gap < worst:
                    worst = gap
        if worst is not None and worst < 30:
            print("   %s vs %s: %s %.0f studs" % (a, b, "OVERLAP" if worst < 0 else "clearance", abs(worst)))
            if worst < 0:
                bad += 1
print("problems:", bad)
