r"""tools/z2b_heights.py (contract Z2b, revised 2026-11-23 for contracts/G1_relief_rule.md): STARBURST'S HEIGHTS.

The ground the district's streets follow, and the solver that gives every street point its height.
- THE FIELD (field(x, z)): two shapes of the district's own between the level edges: the CREST, a hill east of the Strip
  (15.8 high at (880, -4,880), cos^2 flanks: 410 / 360 studs west / east, 560 / 640 north / south), and the WASH, a hollow
  west of it (11 deep at (-20, -4,800): 222 / 350 west / east, 560 north and south). Both are 0 on the Strip's line and its
  sidewalks, on every seam street and its sidewalks (the standing streets keep their level), and round Jackpot Circus
  (a level plaza out to radius 160, easing in to 330): the Strip carries NEON MILE's gates and keeps its line and level.
- OVERRIDES (target(x, z, chain)): the Crown Ring's west half is the CAUSEWAY, level at 0 across the wash; Diamond Lane
  carries THE JUMP, a crest built on the field (bump()).
- THE SOLVER (solve(lines, ...)): per line (chains meeting end to end joined into one), the points that are junctions
  (shared with another line) and their neighbours (the junction's landing: every road level across the box) are fixed at
  the junction's height; every other point is drawn to its target under two limits: no grade over its class's (streets
  8 %, lanes 10 %: kept 0.5 under), no change of grade over 3 % at a joint (kept at 2.8: a vertical curve of several
  pieces), but at the jump's crest. Pure Python, deterministic.
"""
import math

CREST = {"cx": 880.0, "cz": -4880.0, "rxw": 410.0, "rxe": 360.0, "rzn": 560.0, "rzs": 640.0, "h": 15.8}
WASH = {"cx": -20.0, "cz": -4800.0, "rxw": 222.0, "rxe": 350.0, "rzn": 560.0, "rzs": 560.0, "h": -11.0}
O = (400.0, -4840.0)
CIRCUS_FLAT, CIRCUS_EASE = 160.0, 170.0  # (level to radius 160, eased in over the next 170)
JOINT = 0.028  # the greatest change of grade at a joint the solver leaves (the rule: 3 %)
GMAX = {52: 0.055, 40: 0.075, 36: 0.075, 24: 0.095}  # (boulevard 6 %, streets 8 %, lanes 10 %: each kept 0.5 under)


def b(t):
    return math.cos(math.pi * t / 2) ** 2 if abs(t) < 1 else 0.0


def smooth(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3 - 2 * t)


def bell(s, x, z):
    u = (x - s["cx"]) / (s["rxw"] if x < s["cx"] else s["rxe"])
    v = (z - s["cz"]) / (s["rzn"] if z < s["cz"] else s["rzs"])
    return s["h"] * b(u) * b(v)


def field(x, z):
    """the district's ground shape (0 on the Strip, the seams and the circus' plaza)"""
    r = math.hypot(x - O[0], z - O[1])
    m = smooth((r - CIRCUS_FLAT) / CIRCUS_EASE)
    return (bell(CREST, x, z) + bell(WASH, x, z)) * m


def solve(pts, fixed, target, widths, exempt=(), iters=4000):
    """heights for one line of points (x, z): fixed {index: height}; target [height]; widths [w per segment]; exempt:
    indices where the grade may jump (the jump's crest). Returns the heights."""
    n = len(pts)
    s = [0.0]
    for i in range(1, n):
        s.append(s[-1] + math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]))
    L = [s[i + 1] - s[i] for i in range(n - 1)]
    y = [fixed.get(i, target[i]) for i in range(n)]
    free = [i not in fixed for i in range(n)]
    for it in range(iters):
        worst = 0.0
        # pull the free points to their target (less as the passes go on)
        beta = 0.08 if it < iters // 2 else 0.0
        for i in range(n):
            if free[i] and beta:
                y[i] += beta * (target[i] - y[i])
        # the change of grade at each joint
        for i in range(1, n - 1):
            if i in exempt:
                continue
            g1 = (y[i] - y[i - 1]) / L[i - 1]
            g2 = (y[i + 1] - y[i]) / L[i]
            d = g2 - g1
            if abs(d) <= JOINT:
                continue
            worst = max(worst, abs(d) - JOINT)
            need = d - math.copysign(JOINT, d)  # (bring d to +-JOINT)
            # the share of each movable point: y_i (weight 1/L1 + 1/L2), y_{i-1} (1/L1), y_{i+1} (1/L2)
            ws = []
            if free[i]:
                ws.append((i, 1 / L[i - 1] + 1 / L[i], +1))
            if free[i - 1]:
                ws.append((i - 1, 1 / L[i - 1], -1))
            if free[i + 1]:
                ws.append((i + 1, 1 / L[i], -1))
            if not ws:
                continue
            tot = sum(w * w for _, w, _ in ws)
            for k, w, sg in ws:
                # d changes by -w*dy for the middle point, +w*dy... signed so that each move lowers |d|
                y[k] += sg * need * w / tot
        # the steepest grade of each segment
        for i in range(n - 1):
            gm = GMAX[widths[i]]
            g = (y[i + 1] - y[i]) / L[i]
            if abs(g) <= gm:
                continue
            worst = max(worst, abs(g) - gm)
            over = (abs(g) - gm) * L[i] * math.copysign(1, g)
            if free[i] and free[i + 1]:
                y[i] += over / 2
                y[i + 1] -= over / 2
            elif free[i]:
                y[i] += over
            elif free[i + 1]:
                y[i + 1] -= over
        if beta == 0.0 and worst < 1e-7:
            break
    return y


def grades(pts, y):
    out = []
    for i in range(len(pts) - 1):
        L = math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1])
        out.append((y[i + 1] - y[i]) / L)
    return out
