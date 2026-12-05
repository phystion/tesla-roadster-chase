# tools/f2_proof_lib.py (contract F2): the flare of a barrier piece's end as 73_road_fixes.lua "ends" (and the staged
# slip builder) lay it, on a dumped piece: the trimmed copy and the flare (16 studs turned 2 away from the traffic, its
# inner face from the copy's end to the end 2 further out). Used by tools/f2_plan_png.py. Read only.
import numpy as np
import f2_geom as G
import f2_slip as S

FL, OFF = 16.0, 2.0
_chain_nodes = {c["name"]: c["nodes"] for c in S.net["chains"]}


def traffic_sign(b):
    right = G.flat(b.right)
    if np.linalg.norm(right) < 0.5:
        return 0
    right = G.unit(right)
    nodes = _chain_nodes.get(b.f)
    if not nodes:
        return 0
    q = G.flat(b.p)
    best, bd = None, 1e18
    for i in range(len(nodes) - 1):
        a, c = S.N.get(nodes[i]), S.N.get(nodes[i + 1])
        if a is None or c is None:
            continue
        ab = G.flat(c - a)
        l2 = ab @ ab
        t = 0 if l2 < 1e-9 else max(0, min(1, ((q - G.flat(a)) @ ab) / l2))
        cc = G.flat(a) + ab * t
        d = np.linalg.norm(cc - q)
        if d < bd:
            best, bd = cc, d
    if best is None or bd > 200 or bd < 0.5:
        return 0
    return 1 if (best - q) @ right > 0 else -1


def _box(p, R, s):
    row = dict(p=list(p), s=list(s), r=[R[0, 0], R[0, 1], R[0, 2], R[1, 0], R[1, 1], R[1, 2], R[2, 0], R[2, 1], R[2, 2]],
               k="new", n="Barrier", f="new", g="new", c="Part", cc=1)
    return G.Box(row)


def flare_boxes(b, sgn, ts=None):
    """[(Box, 'copy' | 'flare')] for the end of b at sgn (+1: its +Z end)"""
    ts = ts if ts is not None else traffic_sign(b)
    if ts == 0:
        ts = 1
    L = b.s[2]
    inner = ts * b.s[0] / 2
    if sgn > 0:
        z0, z1 = -L / 2, L / 2 - FL
        a, c = np.array([inner, 0, z1]), np.array([inner - ts * OFF, 0, L / 2])
    else:
        z0, z1 = -L / 2 + FL, L / 2
        a, c = np.array([inner, 0, z0]), np.array([inner - ts * OFF, 0, -L / 2])
    out = [(_box(b.to_world(np.array([0, 0, (z0 + z1) / 2])), b.R, np.array([b.s[0], b.s[1], z1 - z0])), "copy")]
    l = c - a
    Ln = np.linalg.norm(l)
    u = l / Ln
    m = np.array([-u[2], 0.0, u[0]])
    if m[0] * -ts < 0:
        m = -m
    ctr = (a + c) / 2 + m * (b.s[0] / 2)
    look_w = b.R @ u
    right_w = G.unit(np.cross(look_w, b.up))
    up_w = G.unit(np.cross(right_w, look_w))
    R = np.column_stack([right_w, up_w, -look_w])
    out.append((_box(b.to_world(ctr), R, np.array([b.s[0], b.s[1], Ln + 0.1])), "flare"))
    return out
