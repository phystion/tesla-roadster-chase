# F4: how many of the buildings under the rule RULE 1 (scaled up where they stand, slid back <= 12) fits, from the dump,
# by footprint against the other buildings' boxes, the road network's decks + sidewalks (tools/f2_data/net.json), the
# lots other sessions hold (57_fill.lua TAKEN) and the quest spots (60 clear). A sweep over the gaps and the moves.
# python -I tools/f4_rule1.py [gap] [lateral 0|1]
import sys, math, collections, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f4_geom as G

GAP_B = float(sys.argv[1]) if len(sys.argv) > 1 else 4.0
LATERAL = (sys.argv[2] == "1") if len(sys.argv) > 2 else False
CLEAR_WALK = 1.0  # past a sidewalk's back edge
CLEAR_HWY = 8.0  # past a highway's / slip lane's deck edge (its barrier)
CLEAR_ROAD = 6.0  # past a road with no sidewalk
SPOT_CLEAR = 60.0
SLIDE = 12.0

B, P = G.load_dump()
segs = G.load_net()
SG = G.seg_grid(segs)
spots = G.load_spots()
taken = G.load_taken()


def need_of(b):
    k = G.kind_of(b)
    least = G.LEAST.get(k) if k else None
    if least is None:
        return None
    if b["scale"] >= least - 1e-6:
        return None
    return least


def road_clear(seg):
    w = G.walk_of(seg)
    if seg[5] in ("highway", "slip"):
        return seg[4] + CLEAR_HWY
    if w > 0:
        return seg[4] + w + CLEAR_WALK
    return seg[4] + CLEAR_ROAD


def road_ok(R):
    r = R.radius() + 60
    for s in SG.near(R.cx - r, R.cz - r, R.cx + r, R.cz + r):
        if G.rect_seg_dist(R, (s[0], s[1]), (s[2], s[3])) < road_clear(s):
            return False, s
    return True, None


def taken_ok(R):
    for t in taken:
        box = G.Rect((t[1] + t[2]) / 2, (t[3] + t[4]) / 2, 1, 0, (t[2] - t[1]) / 2, (t[4] - t[3]) / 2)
        if G.rects_meet(R, box, 4):
            return False
    return True


def spot_ok(R, R0):
    for name, x, z in spots:
        d1 = G.rect_point_dist(R, x, z)
        if d1 < SPOT_CLEAR:
            d0 = G.rect_point_dist(R0, x, z)
            if d1 < min(d0, SPOT_CLEAR) - 0.01:
                return False
    return True


# every footprint in an index (all folders: the fixed ones and those left alone)
idx = G.Grid(128)
foot = {}
for b in B:
    R = G.footprint(b)
    foot[id(b)] = R
    r = R.radius()
    idx.add(R.cx - r, R.cz - r, R.cx + r, R.cz + r, b)


def others_ok(b, R):
    r = R.radius() + GAP_B
    for o in idx.near(R.cx - r, R.cz - r, R.cx + r, R.cz + r):
        if o is b:
            continue
        if G.rects_meet(R, foot[id(o)], GAP_B):
            return False, o
    return True, None


todo = []
for b in B:
    f = G.folder_of(b)
    if f not in G.FIX_FOLDERS:
        continue
    least = need_of(b)
    if least is None:
        continue
    todo.append((least / b["scale"], b, least))
# cheapest growth first
todo.sort(key=lambda t: (t[0], t[1]["f"], t[1]["n"]))

stats = collections.defaultdict(collections.Counter)
moves = []
for k, b, least in todo:
    f = G.folder_of(b)
    R0 = foot[id(b)]
    Rk = R0.grown(k)
    # the moves tried: in place, then slid back (+v: away from the front) 1 .. 12, then (LATERAL) along the street too
    tries = [(0.0, 0.0)]
    for t in range(1, int(SLIDE) + 1):
        tries.append((0.0, float(t)))
    if LATERAL:
        for t in range(0, int(SLIDE) + 1, 2):
            for a in range(2, int(SLIDE) + 1, 2):
                tries.append((float(a), float(t)))
                tries.append((float(-a), float(t)))
    why = collections.Counter()
    done = None
    for a, t in tries:
        R = Rk.moved(a, t)
        ok, o = others_ok(b, R)
        if not ok:
            why["building"] += 1
            continue
        ok, s = road_ok(R)
        if not ok:
            why["road/sidewalk"] += 1
            continue
        if not taken_ok(R):
            why["taken lot"] += 1
            continue
        if not spot_ok(R, R0):
            why["quest spot"] += 1
            continue
        done = (a, t, R)
        break
    if done:
        stats[f]["scaled"] += 1
        foot[id(b)] = done[2]
        moves.append((b, k, done[0], done[1]))
        rr = done[2].radius()
        idx.add(done[2].cx - rr, done[2].cz - rr, done[2].cx + rr, done[2].cz + rr, b)
    else:
        stats[f]["no room"] += 1
        stats[f]["first block: " + (why.most_common(1)[0][0] if why else "?")] += 1

print("GAP_B %.1f, lateral %s" % (GAP_B, LATERAL))
tot = collections.Counter()
for f in sorted(stats):
    print("%-12s %s" % (f, dict(stats[f])))
    tot.update(stats[f])
print("ALL", dict(tot))
slid = collections.Counter(("back" if t > 0 else "in place") + ("+side" if a != 0 else "") for b, k, a, t in moves)
print("moves:", dict(slid))

# (the lots rule 1 leaves: width along the street x depth, by folder)
fails = collections.defaultdict(list)
okset = set(id(m[0]) for m in moves)
for k, b, least in todo:
    if id(b) not in okset:
        fails[G.folder_of(b)].append((round(b["sx"]), round(b["sz"]), round(b["sy"])))
for f in sorted(fails):
    L = fails[f]
    ws = sorted(w for w, d, h in L); ds = sorted(d for w, d, h in L)
    print("%-12s n=%3d  width %3d..%3d (med %3d)  depth %3d..%3d (med %3d)" % (f, len(L), ws[0], ws[-1], ws[len(ws)//2], ds[0], ds[-1], ds[len(ds)//2]))
