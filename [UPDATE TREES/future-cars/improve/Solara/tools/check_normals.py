"""The proof from the exported OBJs alone: every designed crease is a hard edge (its vertices split, each side its own
normal), nothing else in the front is, no normal is averaged across a crease, no face is flipped.

    python -I tools/check_normals.py EXPORT_DIR [--json OUT.json] [--quiet]

EXPORT_DIR holds the role OBJs (the uploader's form: 'v x y z r g b', one 'vn' per vertex, 'f a/a/a') and creases.json
(model.py writes it: the designed creases as lines in space, the right side's; the left is their mirror image).
Roblox draws the file's normals and nothing else, so what is proved here is what Studio shows.

How an edge is read: positions are welded (1e-4) across ALL the role meshes; an edge with two triangles on it has, at
each of its two ends, the normal each triangle uses there. The edge is HARD when the two normals differ at both ends
(by more than HARD_DEG), SMOOTH when they are the same at both ends, FADING when they differ at one end only (a crease
dying into a smooth surface).
"""
import json, math, os, sys
import numpy as np

ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior")
HARD_DEG = 2.0          # two corner normals further apart than this are different normals
ON_LINE = 2.5e-3        # an edge lies on a crease line within this


def read_obj(path):
    V, N, F, c = [], [], [], np.zeros(3)
    for line in open(path):
        if line.startswith("v "):
            V.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("vn "):
            N.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "):
            F.append([int(x.split("/")[0]) - 1 for x in line.split()[1:4]])
        elif line.startswith("# center"):
            c = np.array([float(x) for x in line.split()[2:5]])
    return np.array(V) + c, np.array(N), np.array(F)


def angle(a, b):
    return math.degrees(math.acos(max(-1.0, min(1.0, float(np.dot(a, b))))))


def seg_dist(p, a, b):
    ab = b - a
    t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-18), 0.0, 1.0)
    return float(np.linalg.norm(p - (a + t * ab))), float(t)


class Car:
    def __init__(self, folder):
        self.V, self.N, self.F, self.role = [], [], [], []
        base = 0
        self.tris = {}
        for r in ROLES:
            p = os.path.join(folder, r + ".obj")
            if not os.path.exists(p):
                continue
            V, N, F = read_obj(p)
            self.V.append(V); self.N.append(N); self.F.append(F + base); self.role += [r] * len(F)
            self.tris[r] = len(F)
            base += len(V)
        self.V, self.N, self.F = np.vstack(self.V), np.vstack(self.N), np.vstack(self.F)
        self.N /= np.maximum(np.linalg.norm(self.N, axis=1), 1e-12)[:, None]
        self.role = np.array(self.role)
        key = {}
        self.pid = np.empty(len(self.V), np.int64)
        for i, v in enumerate(np.round(self.V, 4)):
            self.pid[i] = key.setdefault((float(v[0]), float(v[1]), float(v[2])), len(key))
        self.P = np.zeros((len(key), 3))
        self.P[self.pid] = self.V
        T = self.V[self.F]
        fn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
        self.area = 0.5 * np.linalg.norm(fn, axis=1)
        self.fn = fn / np.maximum(np.linalg.norm(fn, axis=1), 1e-18)[:, None]
        edges = {}
        for t, f in enumerate(self.F):
            for a, b in ((f[0], f[1]), (f[1], f[2]), (f[2], f[0])):
                pa, pb = self.pid[a], self.pid[b]
                if pa == pb:
                    continue
                k = (pa, pb) if pa < pb else (pb, pa)
                edges.setdefault(k, []).append((t, a, b) if pa < pb else (t, b, a))   # (triangle, vertex at k[0], at k[1])
        self.edges = edges

    def two_sided(self):
        """Every edge with exactly two triangles: (key, tri 1, tri 2, the normals' angle at each end, the faces' angle)."""
        out = []
        for k, lst in self.edges.items():
            if len(lst) != 2:
                continue
            (t1, a1, b1), (t2, a2, b2) = lst
            out.append((k, t1, t2, angle(self.N[a1], self.N[a2]), angle(self.N[b1], self.N[b2]), angle(self.fn[t1], self.fn[t2])))
        return out


def line_dist(p, line):
    return min(seg_dist(p, line[i], line[i + 1])[0] for i in range(len(line) - 1) if np.linalg.norm(line[i + 1] - line[i]) > 1e-9)


def on_polyline(P0, P1, line):
    """Whether the edge P0 - P1 lies along the polyline: its two ends and its middle within ON_LINE of it."""
    return line_dist(P0, line) < ON_LINE and line_dist(P1, line) < ON_LINE and line_dist(0.5 * (P0 + P1), line) < ON_LINE


def main():
    args = sys.argv[1:]
    return run(args[0], args[args.index("--json") + 1] if "--json" in args else None, "--quiet" in args)


def run(folder, json_path=None, quiet=False):
    car = Car(folder)
    cpath = os.path.join(folder, "creases.json")
    cj = json.load(open(cpath)) if os.path.exists(cpath) else {"front": "?", "front_ends_at_z": -3.17, "creases": {}}
    z_front = float(cj["front_ends_at_z"])
    lines = {}
    for name, c in cj["creases"].items():
        pts = np.array(c["points"], float)
        lines[name] = [pts] if c.get("centre") else [pts, pts * (-1, 1, 1)]
    E = car.two_sided()
    rep = {"folder": os.path.abspath(folder), "front": cj["front"], "triangles": car.tris, "triangles_total": int(len(car.F)),
           "hard_means_degrees_apart_at_both_ends": HARD_DEG, "creases": {}}
    # ---- 1. every designed crease
    on_any = set()
    lo, hi = car.P.min(0) - 0.01, car.P.max(0) + 0.01
    for name, sides in lines.items():
        L = sum(float(np.linalg.norm(np.diff(s, axis=0), axis=1).sum()) for s in sides)
        bb = [(s.min(0) - 0.01, s.max(0) + 0.01) for s in sides]
        rows = []
        for (k, t1, t2, a0, a1, dih) in E:
            P0, P1 = car.P[k[0]], car.P[k[1]]
            for s, (blo, bhi) in zip(sides, bb):
                if (np.minimum(P0, P1) > bhi).any() or (np.maximum(P0, P1) < blo).any():
                    continue
                if on_polyline(P0, P1, s):
                    rows.append((k, t1, t2, a0, a1, dih, float(np.linalg.norm(P1 - P0))))
                    on_any.add(k)
                    break
        if not rows:
            rep["creases"][name] = {"designed_length": round(L, 3), "edges": 0}
            continue
        ln = np.array([r[6] for r in rows])
        lo_end = np.array([min(r[3], r[4]) for r in rows])
        hi_end = np.array([max(r[3], r[4]) for r in rows])
        hard = lo_end > HARD_DEG
        fading = (~hard) & (hi_end > HARD_DEG)
        smooth = hi_end <= HARD_DEG
        dih = np.array([r[5] for r in rows])
        roles = sorted({"%s|%s" % tuple(sorted((car.role[r[1]], car.role[r[2]]))) for r in rows})
        rep["creases"][name] = {
            "designed_length": round(L, 3), "from_z": cj["creases"][name]["from"], "to_z": cj["creases"][name]["to"],
            "edges": len(rows), "length_found": round(float(ln.sum()), 3),
            "hard_edges": int(hard.sum()), "hard_length": round(float(ln[hard].sum()), 3),
            "fading_edges": int(fading.sum()), "fading_length": round(float(ln[fading].sum()), 3),
            "smooth_edges": int(smooth.sum()), "smooth_length": round(float(ln[smooth].sum()), 3),
            "normals_apart_deg_min_median_max": [round(float(v), 2) for v in (lo_end[hard].min() if hard.any() else 0.0,
                                                 np.median(lo_end[hard]) if hard.any() else 0.0, hi_end.max())],
            "faces_apart_deg_min_median_max": [round(float(v), 2) for v in (dih.min(), np.median(dih), dih.max())],
            "between": roles,
            "smooth_where": [[round(float(v), 3) for v in 0.5 * (car.P[r[0][0]] + car.P[r[0][1]])] + [round(r[5], 2)]
                             for r, sm in zip(rows, smooth) if sm][:12],
        }
    # ---- 2. the front's other edges between two paint faces: none may be hard
    stray, soft_folds = [], []
    for (k, t1, t2, a0, a1, dih) in E:
        P0, P1 = car.P[k[0]], car.P[k[1]]
        if max(P0[2], P1[2]) > z_front + 1e-6 or k in on_any:
            continue
        if car.role[t1] != "Paint" or car.role[t2] != "Paint":
            continue
        if min(a0, a1) > HARD_DEG:
            stray.append([round(float(v), 3) for v in 0.5 * (P0 + P1)] + [round(min(a0, a1), 2), round(dih, 2),
                                                                         round(float(np.linalg.norm(P1 - P0)), 3)])
        elif max(a0, a1) <= HARD_DEG and dih > 25.0:
            soft_folds.append([round(float(v), 3) for v in 0.5 * (P0 + P1)] + [round(dih, 2), round(float(np.linalg.norm(P1 - P0)), 3)])
    rep["front_paint_edges_hard_but_not_designed"] = {"count": len(stray), "length": round(sum(s[5] for s in stray), 3),
                                                      "at_xyz_normals_faces_length": stray[:40]}
    rep["front_paint_folds_over_25_deg_shaded_smooth"] = {"count": len(soft_folds), "length": round(sum(s[4] for s in soft_folds), 3),
                                                          "at_xyz_faces_length": soft_folds[:40]}
    # ---- 3. how far each front paint face's corner normals stand from the face itself (a lump = a flat face shaded round)
    front = (car.role == "Paint") & (car.V[car.F][:, :, 2].max(1) <= z_front + 1e-6) & (car.area > 1e-6)
    dev = np.array([max(angle(car.fn[t], car.N[v]) for v in car.F[t]) for t in np.where(front)[0]])
    w = car.area[front]
    order = np.argsort(dev)
    cw = np.cumsum(w[order]) / w.sum()
    rep["front_paint_corner_normal_off_face_deg"] = {
        "faces": int(front.sum()), "area": round(float(w.sum()), 2),
        "area_share_within_1_deg": round(float(w[dev <= 1.0].sum() / w.sum()), 4),
        "area_share_within_5_deg": round(float(w[dev <= 5.0].sum() / w.sum()), 4),
        "area_share_over_15_deg": round(float(w[dev > 15.0].sum() / w.sum()), 4),
        "median_by_area": round(float(dev[order][np.searchsorted(cw, 0.5)]), 2),
        "p95_by_area": round(float(dev[order][min(np.searchsorted(cw, 0.95), len(dev) - 1)]), 2), "max": round(float(dev.max()), 2)}
    # ---- 4. flipped faces
    dots = np.array([[car.fn[t] @ car.N[v] for v in f] for t, f in enumerate(car.F)])
    ok = car.area > 1e-7
    against = int(((dots.min(1) <= 0.0) & ok).sum())
    wrong_way, wrong_at = 0, []
    for k, lst in car.edges.items():
        if len(lst) != 2:
            continue
        (t1, a1, b1), (t2, a2, b2) = lst
        f1, f2 = list(car.F[t1]), list(car.F[t2])
        d1 = (f1.index(a1) + 1) % 3 == f1.index(b1)      # (triangle 1 runs k[0] -> k[1])
        d2 = (f2.index(a2) + 1) % 3 == f2.index(b2)
        if d1 == d2:
            wrong_way += 1
            wrong_at.append([round(float(v), 3) for v in 0.5 * (car.P[k[0]] + car.P[k[1]])] + [str(car.role[t1]), str(car.role[t2])])
    solid = car.role != "Glass"
    T = car.V[car.F[solid]]
    vol = float(np.einsum("ij,ij->i", T[:, 0], np.cross(T[:, 1], T[:, 2])).sum() / 6.0)
    rep["flipped"] = {"faces_whose_normals_point_against_them": against,
                      "least_dot_of_a_face_and_its_corner_normal": round(float(dots[ok].min()), 4),
                      "two_sided_edges_run_the_same_way_by_both_faces": int(wrong_way), "those_edges_at": wrong_at[:30],
                      "signed_volume_without_glass": round(vol, 2)}
    if json_path:
        with open(json_path, "w") as f:
            json.dump(rep, f, indent=1)
    if quiet:
        return rep
    print("CREASES (designed hard; found on the exported meshes)")
    print("  %-26s %7s %7s %6s %6s %6s  %-22s %-22s %s" % ("crease", "length", "found", "hard", "fading", "SMOOTH", "normals apart (deg)",
                                                           "faces apart (deg)", "between"))
    for name, c in rep["creases"].items():
        if not c.get("edges"):
            print("  %-26s %7.2f   (no two-sided edge on it)" % (name, c["designed_length"]))
            continue
        print("  %-26s %7.2f %7.2f %6.2f %6.2f %6.2f  %-22s %-22s %s" % (
            name, c["designed_length"], c["length_found"], c["hard_length"], c["fading_length"], c["smooth_length"],
            "%.1f / %.1f / %.1f" % tuple(c["normals_apart_deg_min_median_max"]),
            "%.1f / %.1f / %.1f" % tuple(c["faces_apart_deg_min_median_max"]), ", ".join(c["between"])))
        for q in c["smooth_where"][:4]:
            print("      smooth at (%.2f, %.2f, %.2f), faces %.1f deg apart" % tuple(q))
    s = rep["front_paint_edges_hard_but_not_designed"]
    print("FRONT, paint to paint, hard but not designed: %d edges, %.2f studs" % (s["count"], s["length"]))
    for q in s["at_xyz_normals_faces_length"][:12]:
        print("      at (%.2f, %.2f, %.2f): normals %.1f, faces %.1f deg apart, %.3f long" % tuple(q))
    s = rep["front_paint_folds_over_25_deg_shaded_smooth"]
    print("FRONT, paint to paint, folded over 25 degrees but shaded smooth: %d edges, %.2f studs" % (s["count"], s["length"]))
    for q in s["at_xyz_faces_length"][:12]:
        print("      at (%.2f, %.2f, %.2f): faces %.1f deg apart, %.3f long" % tuple(q))
    print("FRONT paint faces, corner normal off the face:", rep["front_paint_corner_normal_off_face_deg"])
    print("FLIPPED:", rep["flipped"])
    return rep


if __name__ == "__main__":
    main()
