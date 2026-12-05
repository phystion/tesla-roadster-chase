# F4: how good is the offline sidewalk stand-in (a deck + 12 / 14 each side)? Every building as it stands NOW against it:
# a building of today that meets it shows where the stand-in is wider than the real sidewalk (the place's own parts
# decide there). Also its distance to each class. python -I tools/f4_calib.py
import sys, os, collections, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f4_geom as G

B, P = G.load_dump()
segs = G.load_net()
SG = G.seg_grid(segs)
by = collections.defaultdict(collections.Counter)
for b in B:
    f = G.folder_of(b)
    R = G.footprint(b)
    r = R.radius() + 60
    worst = None
    for s in SG.near(R.cx - r, R.cz - r, R.cx + r, R.cz + r):
        d = G.rect_seg_dist(R, (s[0], s[1]), (s[2], s[3])) - s[4]
        w = G.walk_of(s)
        # into the deck / into the stand-in sidewalk
        if d < 0:
            worst = "deck"
            break
        if w > 0 and d < w:
            worst = worst or ("walk%d(w%d)" % (int(w), s[6]))
    by[f][worst or "clear"] += 1
for f in sorted(by):
    print("%-18s %s" % (f, dict(by[f])))
