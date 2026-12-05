# tools/f2_look_gores.py (contract F2): the pairs of free barrier ends the proof flares that stand under 14 apart (a
# gore's nose where two barrier lines part): where each end's flare puts its end face, and how far apart the two flared
# ends are. Read only.
import sys, os, json, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G
import f2_slip as S
from f2_proof_lib import flare_boxes, traffic_sign

proof = json.load(open(os.path.join(G.DATA, "proof.json"), encoding="utf-8"))
B = G.boxes(S.rows)
ends = [e for e in proof["ends"] if e["kind"] in ("free", "corner")]


def piece_of(e):
    at = np.array(e["at"])
    for b in B:
        if b.k in ("barrier", "bay") and b.f == e["f"]:
            for sgn in (-1, 1):
                E = b.p + b.back * (sgn * b.s[2] / 2)
                if np.linalg.norm(E - at) < 0.05:
                    return b, sgn
    return None, None


def end_face_corners(box):
    # the four corners of the box's +Z / -Z faces, flat
    out = []
    for sz in (-1, 1):
        pts = [box.to_world(np.array([sx * box.s[0] / 2, 0, sz * box.s[2] / 2])) for sx in (-1, 1)]
        out.append(pts)
    return out


def seg_dist(a, b, c, d):
    # least distance between flat segments ab and cd (sampled)
    best = 1e18
    for t in np.linspace(0, 1, 41):
        p = a + (b - a) * t
        for s in np.linspace(0, 1, 41):
            q = c + (d - c) * s
            best = min(best, float(np.linalg.norm(G.flat(p - q))))
    return best


pairs = []
for i in range(len(ends)):
    for j in range(i + 1, len(ends)):
        a, b = np.array(ends[i]["at"]), np.array(ends[j]["at"])
        d = float(np.linalg.norm(G.flat(a - b)))
        if d < 14 and abs(a[1] - b[1]) < 3:
            pairs.append((i, j, d))
print("pairs of flared ends under 14 apart: %d" % len(pairs))
for i, j, d in pairs:
    e1, e2 = ends[i], ends[j]
    b1, s1 = piece_of(e1)
    b2, s2 = piece_of(e2)
    if b1 is None or b2 is None:
        print("  %s / %s: piece not found" % (e1["f"], e2["f"]))
        continue
    ang = math.degrees(math.acos(min(1, abs(float(G.unit(G.flat(b1.back)) @ G.unit(G.flat(b2.back)))))))
    f1 = [bx for bx, k in flare_boxes(b1, s1) if k == "flare"][0]
    f2 = [bx for bx, k in flare_boxes(b2, s2) if k == "flare"][0]
    # the flare's far end: of its two end faces the one nearer the piece's old end
    def far_face(fb, e):
        at = np.array(e["at"])
        faces = end_face_corners(fb)
        return min(faces, key=lambda f: float(np.linalg.norm(G.flat((f[0] + f[1]) / 2 - at))))
    q1 = far_face(f1, e1)
    q2 = far_face(f2, e2)
    after = seg_dist(q1[0], q1[1], q2[0], q2[1])
    o1 = end_face_corners(b1)[0 if s1 < 0 else 1]
    o2 = end_face_corners(b2)[0 if s2 < 0 else 1]
    before = seg_dist(o1[0], o1[1], o2[0], o2[1])
    print("  %s.%s end (%.0f, %.0f) / %s.%s end (%.0f, %.0f): ends %.2f apart (faces %.2f), lines %.0f deg apart, traffic %d / %d; after both flares the end faces %.2f apart"
          % (e1["g"], e1["f"], e1["at"][0], e1["at"][2], e2["g"], e2["f"], e2["at"][0], e2["at"][2], d, before, ang,
             traffic_sign(b1), traffic_sign(b2), after))
