# m2_icon_metrics.py (contract M2): can the icons be told apart at a badge's own pixels? From the frames the REAL staged
# UI/MapIcons drew (m2_badges_dump.luau), rendered by m2_render.py at the sizes a badge gives its icon (12 px on the
# minimap's 18-px badge, 15 on the big map's 22, 10 on a grey 15):
#   cover     the share of the icon's box that is ink (too little: a speck; too much: a blob)
#   centre    how far the ink's middle (its bounding box) lies from the box's middle, in px
#   overlap   for every pair: ink both have / ink either has (1 = the same picture); the new ones against each other
#             and against the standing bank / home / garage. The rule: no pair with a new icon is more alike than the
#             most alike pair of standing icons (which players tell apart today), or shares at most half its ink.
# Run: python -I m2_icon_metrics.py <badges.json>   (exit 1 if a rule below is broken)
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import m2_render as R  # noqa: E402

DUMP = json.load(open(sys.argv[1], encoding="utf-8"))
ICONS = {}
for it in DUMP["items"]:
    if it["kind"] == "icon":
        ICONS[(it["name"], it["size"])] = it
names = []
for (n, s) in ICONS:
    if n not in names:
        names.append(n)
NEW = [n for n in names if n == "store" or n.startswith("act_")]
OLD = [n for n in names if n not in NEW]
fails = 0


def check(ok, what, info=""):
    global fails
    if not ok:
        fails += 1
        print("FAIL  " + what + ("  (%s)" % info if info != "" else ""))


def mask(name, size):
    it = ICONS[(name, size)]
    img = R.render(it["nodes"], it["centre"], it["size"], 1, ss=8, pad=0)
    return img[..., 3]


worst = {}
for size in (10, 12, 15):
    print("icon %d px:" % size)
    masks = {n: mask(n, size) for n in names}
    for n in NEW:
        a = masks[n]
        cover = float(a.mean())
        ys, xs = np.where(a > 0.5)
        bx, by = (xs.min() + xs.max() + 1) / 2 - size / 2, (ys.min() + ys.max() + 1) / 2 - size / 2
        w, h = xs.max() - xs.min() + 1, ys.max() - ys.min() + 1
        print("  %-12s cover %4.1f %%   ink box %2d x %2d px   its middle off the box's by (%+.1f, %+.1f) px" % (n, cover * 100, w, h, bx, by))
        check(0.16 <= cover <= 0.55, "%s at %d: ink covers 16 .. 55 %% of its box" % (n, size), "%.1f" % (cover * 100))
        check(abs(bx) <= 1.0 and abs(by) <= 1.0, "%s at %d: its ink within 1 px of the middle" % (n, size), "%.1f, %.1f" % (bx, by))
        check(w >= size * 0.7 or h >= size * 0.7, "%s at %d: the ink spans 70 %% of the box one way" % (n, size), "%d x %d" % (w, h))
    top = []
    base = 0.0
    for i, a in enumerate(OLD):
        for b in OLD[i + 1:]:
            v = float(np.minimum(masks[a], masks[b]).sum()) / float(np.maximum(masks[a], masks[b]).sum())
            base = max(base, v)
            print("  standing pair %s / %s: %.2f" % (a, b, v))
    for i, a in enumerate(NEW):
        for b in NEW[i + 1:] + OLD:
            ma, mb = masks[a], masks[b]
            inter = float(np.minimum(ma, mb).sum())
            union = float(np.maximum(ma, mb).sum())
            iou = inter / union
            top.append((iou, a, b))
            worst[(a, b)] = max(worst.get((a, b), 0), iou)
            check(iou <= max(0.5, base), "%s and %s at %d px are no more alike than the standing icons are (%.2f) or share at most half their ink" % (a, b, size, base), "%.2f" % iou)
    top.sort(reverse=True)
    print("  most alike: " + ";  ".join("%s / %s %.2f" % (a, b, v) for v, a, b in top[:5]))
print("m2_icon_metrics: %d pairs, the most alike %.2f; %s" % (len(worst), max(worst.values()), "0 failed" if fails == 0 else "%d FAILED" % fails))
sys.exit(1 if fails else 0)
