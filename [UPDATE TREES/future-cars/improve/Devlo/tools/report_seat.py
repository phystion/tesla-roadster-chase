"""report.json for a per-car-seat export (numpy only): per mesh its triangles, SHA-256 and whether it is today's file byte for
byte; for a changed mesh, how many of today's triangles it keeps exactly (corners, normals, colours) and what is new; the
triangle budget; the upload names and the template look each mesh needs.

python tools/report_seat.py --car Devlo --export DIR --upload DIR --out JSON --looks JSON [--removed Interior]
"""
import hashlib, json, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import meshedit as M

A = sys.argv[1:]


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


def sha(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        h.update(f.read())
    return h.hexdigest()


def tri_keys(m):
    """each triangle as a rotation-free key of its corners (position 1e-4, normal 1e-3, colour 1e-3)"""
    P = np.round(m.V[m.F], 4)
    N = np.round(m.N[m.F] / np.maximum(np.linalg.norm(m.N[m.F], axis=2, keepdims=True), 1e-12), 3)
    Cc = np.round(m.C[m.F], 3)
    keys = []
    for p, n, c in zip(P, N, Cc):
        corners = [tuple(p[i]) + tuple(n[i]) + tuple(c[i]) for i in range(3)]
        k = min(range(3), key=lambda i: corners[i])
        keys.append(tuple(corners[k:] + corners[:k]))
    return keys


def main():
    car, ex, up = opt("--car"), opt("--export"), opt("--upload")
    looks = json.load(open(opt("--looks"))) if opt("--looks") else {}
    removed = [r for r in (opt("--removed") or "").split(",") if r]
    roles = [os.path.splitext(f)[0] for f in sorted(os.listdir(ex)) if f.endswith(".obj")]
    out = {"car": car, "meshes": {}, "removed": {}, "uploads": [], "template": {}}
    total = 0
    for r in roles:
        p = os.path.join(ex, r + ".obj")
        m = M.Mesh.read(p)
        row = {"tris": int(len(m.F)), "verts": int(len(m.V)), "sha256": sha(p)}
        q = os.path.join(up, r + ".obj")
        if os.path.exists(q):
            row["today_sha256"] = sha(q)
            row["byte_identical_to_today"] = row["sha256"] == row["today_sha256"]
            if not row["byte_identical_to_today"]:
                old = M.Mesh.read(q)
                ko, kn = tri_keys(old), set(tri_keys(m))
                kept = sum(1 for k in ko if k in kn)
                row["today_tris"] = int(len(old.F))
                row["today_tris_kept_exactly"] = int(kept)
                row["new_tris"] = int(len(m.F) - kept)
                lo, hi = m.V.min(0), m.V.max(0)
                olo, ohi = old.V.min(0), old.V.max(0)
                row["box_same_as_today"] = bool(np.abs(lo - olo).max() < 1e-4 and np.abs(hi - ohi).max() < 1e-4)
        else:
            row["new_role"] = True
        changed = not row.get("byte_identical_to_today", False)
        row["changed"] = changed
        if changed:
            name = "NC_TRC_Car_%s2_%s" % (car, r)
            row["upload_as"] = name
            out["uploads"].append(name)
        if r in looks:
            row["template_look"] = looks[r]
        total += row["tris"]
        out["meshes"][r] = row
    for r in removed:
        q = os.path.join(up, r + ".obj")
        out["removed"][r] = {"today_tris": int(len(M.Mesh.read(q).F)) if os.path.exists(q) else None,
                             "template": looks.get(r, "the template's part is removed")}
    out["total_tris"] = int(total)
    out["budget"] = 12000
    out["within_budget"] = total <= 12000
    json.dump(out, open(opt("--out"), "w"), indent=1)
    print(json.dumps({k: (v if k != "meshes" else {kk: {x: vv[x] for x in ("tris", "changed") if x in vv} for kk, vv in v.items()}) for k, v in out.items()}, indent=1))


if __name__ == "__main__":
    main()
