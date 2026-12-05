"""Write one uploaded OBJ's chosen connected pieces as a new OBJ in the same form (positions and normals as they are):
for context sets while working (plain Python + numpy).

python tools/split_obj.py --obj PATH --keep 1,4 --out PATH        (piece numbers as tools/components.py lists them, by size)
"""
import sys
import numpy as np


def main():
    a = sys.argv[1:]

    def opt(n, d=None):
        return a[a.index(n) + 1] if n in a else d
    lines = open(opt("--obj")).read().splitlines()
    V, VC, N, F = [], [], [], []
    center = np.zeros(3)
    for line in lines:
        if line.startswith("v "):
            q = line.split(); V.append([float(x) for x in q[1:4]]); VC.append(q[4:7])
        elif line.startswith("vn "):
            N.append(line)
        elif line.startswith("f "):
            F.append([int(x.split("/")[0]) - 1 for x in line.split()[1:4]])
        elif line.startswith("# center"):
            center = np.array([float(x) for x in line.split()[2:5]])
    V, F = np.array(V) + center, np.array(F)
    key = {}
    vid = np.array([key.setdefault(tuple(np.round(p, 4)), len(key)) for p in V])
    parent = list(range(len(key)))

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]; x = parent[x]
        return x
    for f in F:
        a_, b_, c_ = vid[f]
        for u, v in ((a_, b_), (b_, c_)):
            ru, rv = find(u), find(v)
            if ru != rv:
                parent[ru] = rv
    comp = np.array([find(vid[f[0]]) for f in F])
    ids, counts = np.unique(comp, return_counts=True)
    order = ids[np.argsort(-counts, kind="stable")]
    keep = [int(k) for k in opt("--keep").split(",")]
    sel = np.isin(comp, order[keep])
    Fk = F[sel]
    used = np.unique(Fk)
    remap = -np.ones(len(V), int); remap[used] = np.arange(len(used))
    P = V[used]
    lo, hi = P.min(0), P.max(0)
    c, s = (lo + hi) / 2, hi - lo
    with open(opt("--out"), "w", newline="\n") as f:
        f.write("# pieces %s of %s\n" % (opt("--keep"), opt("--obj")))
        f.write("# center %.6f %.6f %.6f\n# size %.6f %.6f %.6f\n" % (*c, *s))
        for i in used:
            p = V[i] - c
            f.write("v %.5f %.5f %.5f %s\n" % (p[0], p[1], p[2], " ".join(VC[i])))
        for i in used:
            f.write(N[i] + "\n")
        for t in remap[Fk] + 1:
            f.write("f %d/%d/%d %d/%d/%d %d/%d/%d\n" % (t[0], t[0], t[0], t[1], t[1], t[1], t[2], t[2], t[2]))
    print("kept", int(sel.sum()), "of", len(F), "triangles ->", opt("--out"))


main()
