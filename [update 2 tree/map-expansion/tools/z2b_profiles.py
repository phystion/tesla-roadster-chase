r"""tools/z2b_profiles.py (contract Z2b, relief revision 2026-11-23, contracts/G1_relief_rule.md): every street's profile
from tools/z2b_data/z2b_roads.json: heights, grades, the changes of grade at the joints, the landings at the junctions,
the share of the district's street length on a grade or a vertical curve, the height span, neighbours' profiles.
    python -I tools/z2b_profiles.py   (prints; tools/z2b_check.py runs the same as its section 7)
"""
import json
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
R = json.load(open(os.path.join(HERE, "z2b_data", "z2b_roads.json")))
CH = [c for c in R["chains"] if not c.get("again")]
GMAX = {52: 0.06, 40: 0.08, 36: 0.08, 24: 0.10}
CLASS = {52: "boulevard", 40: "street", 36: "street", 24: "lane"}


def profile(c):
    p = c["pts"]
    s = [0.0]
    for i in range(1, len(p)):
        s.append(s[-1] + math.hypot(p[i][0] - p[i - 1][0], p[i][2] - p[i - 1][2]))
    y = [q[1] for q in p]
    g = [(y[i + 1] - y[i]) / (s[i + 1] - s[i]) for i in range(len(p) - 1)]
    return s, y, g


def report(say, fail):
    kick = R.get("kicker", {})
    tot = graded = 0.0
    lo, hi = math.inf, -math.inf
    worst_g, worst_j = {}, []
    for c in CH:
        s, y, g = profile(c)
        lo, hi = min(lo, min(y)), max(hi, max(y))
        for i, gi in enumerate(g):
            seg = s[i + 1] - s[i]
            tot += seg
            # (a piece is on a grade or a vertical curve if its own grade, or the change at either end, is not nil)
            near = [gi] + ([g[i - 1]] if i > 0 else []) + ([g[i + 1]] if i + 1 < len(g) else [])
            if max(abs(v) for v in near) > 0.002:
                graded += seg
            lim = GMAX[c["width"]]
            if abs(gi) > lim + 1e-9:
                fail("%s: grade %.1f %% at piece %d (its class %s: %.0f %%)" % (c["name"], 100 * gi, i + 1, CLASS[c["width"]], 100 * lim))
            worst_g[c["name"]] = max(worst_g.get(c["name"], 0.0), abs(gi))
        crest = None
        if c["name"] == kick.get("lane"):
            crest = min(range(len(s)), key=lambda k: abs(s[k] - kick["at"]))
        for i in range(1, len(g)):
            d = g[i] - g[i - 1]
            if abs(d) > 0.03 + 1e-9:
                if i == crest:
                    worst_j.append((c["name"], i, d, "THE KICKER's crest: meant as a jump"))
                else:
                    fail("%s: the grade changes %.1f %% at point %d (a vertical curve of several pieces wanted)" % (c["name"], 100 * d, i + 1))
        if c.get("closed"):
            d = g[0] - g[-1]
            if abs(d) > 0.03 + 1e-9:
                fail("%s: the grade changes %.1f %% at its closing joint" % (c["name"], 100 * d))
    share = graded / tot
    say("  the district's streets: %.0f studs, on a grade or a vertical curve %.0f (%.1f %%; the rule: 40 %% at least)" % (tot, graded, 100 * share))
    if share < 0.40:
        fail("only %.1f %% of the street length is graded" % (100 * share))
    say("  heights: %.2f .. %.2f (a span of %.2f; the rule: 24 at least)" % (lo, hi, hi - lo))
    if hi - lo < 24:
        fail("the streets span only %.2f of height" % (hi - lo))
    for name, i, d, why in worst_j:
        say("  %s: the grade changes %.1f %% at point %d: %s" % (name, 100 * d, i + 1, why))
    by = {}
    for c in CH:
        by.setdefault(c["label"], []).append(c)
    for lab, cs in sorted(by.items()):
        ys = [q[1] for c in cs for q in c["pts"]]
        say("  %-15s %5.1f .. %5.1f, steepest %4.1f %%" % (lab, min(ys), max(ys), 100 * max(worst_g[c["name"]] for c in cs)))
    return share, lo, hi


if __name__ == "__main__":
    fails = []
    report(print, lambda m: (fails.append(m), print("FAIL: " + m)))
    print("RESULT: %d failed" % len(fails))
