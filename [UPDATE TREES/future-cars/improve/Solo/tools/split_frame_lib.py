"""Shared by the Solo canopy-frame split tools: the mesh's connected pieces and a triangle's position key."""
import numpy as np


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
