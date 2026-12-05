"""Lambro Solo: split the uploaded one-seat Interior (upload\\Solo2\\Interior.obj) into the CANOPY FRAME and the rest, so first person
can hide the frame bars the way it hides glass (user, 2026-11-24, told the bars stand across the road view: "Yes, hide bars").
Nothing is re-modelled: the frame is today's piece k1 of the old Interior (upload\\Solo\\Interior.obj), which model_solo.py copied into
the new Interior untouched. Every triangle of Solo2/Interior goes to exactly one of the two files; the proof is printed.
Writes upload\\Solo3\\Frame.obj and upload\\Solo3\\Interior.obj (kit_upload.lua's format). Run: python split_frame.py"""
import collections, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import meshedit as M

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OLD = os.path.join(ROOT, "upload", "Solo", "Interior.obj")
NEW = os.path.join(ROOT, "upload", "Solo2", "Interior.obj")
OUT = os.path.join(ROOT, "upload", "Solo3")


def pieces(V, F):
    """the mesh's connected pieces (by shared corner positions), the largest first (model_solo.py's own function)"""
    key = {}
    vid = np.array([key.setdefault(tuple(np.round(p, 4)), len(key)) for p in V])
    parent = list(range(len(key)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for f in F:
        a, b, c = vid[f]
        for u, v in ((a, b), (b, c)):
            ru, rv = find(u), find(v)
            if ru != rv:
                parent[ru] = rv
    comp = np.array([find(vid[f[0]]) for f in F])
    order = sorted(np.unique(comp), key=lambda k: -(comp == k).sum())
    return [np.nonzero(comp == k)[0] for k in order]


def tri_key(V, f, nd=3):
    return tuple(sorted(tuple(np.round(V[i], nd) + 0.0) for i in f))


old = M.Mesh.read(OLD)
ps = pieces(old.V, old.F)
k1 = ps[1]
assert len(k1) == 92, len(k1)
frame_keys = collections.Counter(tri_key(old.V, f) for f in old.F[k1])
lo, hi = old.V[old.F[k1]].reshape(-1, 3).min(0), old.V[old.F[k1]].reshape(-1, 3).max(0)
print("old Interior: %d triangles, %d pieces; the frame (k1): 92 triangles, box %s .. %s" % (len(old.F), len(ps), lo.round(3), hi.round(3)))

new = M.Mesh.read(NEW)
left = collections.Counter(frame_keys)
is_frame = np.zeros(len(new.F), bool)
for i, f in enumerate(new.F):
    k = tri_key(new.V, f)
    if left.get(k, 0) > 0:
        left[k] -= 1
        is_frame[i] = True
assert is_frame.sum() == 92 and sum(left.values()) == 0, (int(is_frame.sum()), sum(left.values()))

# the frame shares no corner with anything else of the new Interior (so hiding it opens no hole in a joined surface)
fv = {tuple(np.round(new.V[i], 3) + 0.0) for f in new.F[is_frame] for i in f}
rv = {tuple(np.round(new.V[i], 3) + 0.0) for f in new.F[~is_frame] for i in f}
print("corner positions shared by the frame and the rest: %d" % len(fv & rv))

os.makedirs(OUT, exist_ok=True)
rep = {}
for name, mask, title in (("Frame", is_frame, "Solo canopy frame (split off the one-seat Interior; improve\\Solo\\tools\\split_frame.py)"),
                          ("Interior", ~is_frame, "Solo Interior without the canopy frame (improve\\Solo\\tools\\split_frame.py)")):
    m = M.Mesh(new.V, new.N, new.C, new.F[mask], name)
    m.compact()
    rep[name] = m.write(os.path.join(OUT, name + ".obj"), title)
    cols = {tuple(np.round(c * 255).astype(int)) for c in m.C}
    print(name, rep[name], "colours", sorted(cols))

# proof: the two files together are Solo2/Interior, triangle for triangle (positions to 0.001, colours to 1 / 255)


import itertools

TOL = 1e-4  # a file holds positions to 0.00001 about its own centre: the same corner can differ by 0.00002 between two files


def tris(path):
    m = M.Mesh.read(path)
    return [(m.V[f], np.round(m.C[f] * 255)) for f in m.F]


def match(whole, parts):
    """every triangle of `whole` paired with ONE unused triangle of `parts`: the same three corners (any order) within TOL, same colours"""
    grid = collections.defaultdict(list)
    for j, (P, _) in enumerate(parts):
        grid[tuple(np.floor(P.mean(0) / 0.05).astype(int))].append(j)
    used, worst, missing = set(), 0.0, 0
    for P, C in whole:
        g = np.floor(P.mean(0) / 0.05).astype(int)
        hit = None
        for d in itertools.product((-1, 0, 1), repeat=3):
            for j in grid.get(tuple(g + d), ()):
                if j in used:
                    continue
                Q, D = parts[j]
                for perm in itertools.permutations(range(3)):
                    e = float(np.abs(P - Q[list(perm)]).max())
                    if e < TOL and (C == D[list(perm)]).all():
                        hit = (j, e)
                        break
                if hit:
                    break
            if hit:
                break
        if hit:
            used.add(hit[0])
            worst = max(worst, hit[1])
        else:
            missing += 1
    return missing, len(parts) - len(used), worst


whole = tris(NEW)
parts = tris(os.path.join(OUT, "Frame.obj")) + tris(os.path.join(OUT, "Interior.obj"))
missing, extra, worst = match(whole, parts)
print("proof: Solo2/Interior %d triangles; Frame + Interior %d; unmatched %d, left over %d, the largest corner difference %.6f"
      % (len(whole), len(parts), missing, extra, worst))
assert missing == 0 and extra == 0
