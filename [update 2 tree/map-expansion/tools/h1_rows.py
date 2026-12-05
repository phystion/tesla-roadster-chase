"""tools/h1_rows.py (contract H1): Highstep's rows as 72_district_E.lua's kitPlan reads them (the same neighbour rule:
one block, facing within 12 degrees, one shelf, fronts within 6, gaps -0.5 .. 40, the nearest each side, mutual links),
from tools/z4b_data/z4b_blocks.json: the chains' lengths and the spans of 2 and 3 consecutive lots (what a merge rule may
allow). Prints the counts.
    python -I tools/h1_rows.py
"""
import collections
import json
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
Z = json.load(open(os.path.join(HERE, "z4b_data", "z4b_blocks.json")))
lots = []
for b in Z["buildings"]:
    if b["kind"] == "pack":
        continue
    l = math.hypot(b["fx"], b["fz"])
    fx, fz = b["fx"] / l, b["fz"] / l
    lots.append(dict(b=b, id=b["id"], kind=b["kind"], block=b["block"], y=b["y"], fx=fx, fz=fz, ux=-fz, uz=fx, cx=b["cx"], cz=b["cz"], w=b["w"], d=b["d"],
                     left=None, right=None, gapL=None, gapR=None, fdR=None))
cosA = math.cos(math.radians(12))
for a in lots:
    cua = a["cx"] * a["ux"] + a["cz"] * a["uz"]
    Fa = a["cx"] * a["fx"] + a["cz"] * a["fz"] + a["d"] / 2
    for b in lots:
        if b is a or b["block"] != a["block"] or abs(b["y"] - a["y"]) >= 0.5 or a["fx"] * b["fx"] + a["fz"] * b["fz"] < cosA:
            continue
        du = (b["cx"] * a["ux"] + b["cz"] * a["uz"]) - cua
        gap = abs(du) - (a["w"] + b["w"]) / 2
        fd = (b["cx"] * a["fx"] + b["cz"] * a["fz"] + b["d"] / 2) - Fa
        if -0.5 <= gap <= 40 and abs(fd) <= 6:
            if du < 0 and (a["left"] is None or gap < a["gapL"]):
                a["left"], a["gapL"] = b, gap
            if du > 0 and (a["right"] is None or gap < a["gapR"]):
                a["right"], a["gapR"], a["fdR"] = b, gap, fd
chains = []
for l in lots:
    if l["left"] is not None and l["left"]["right"] is l:
        continue
    ch = [l]
    while ch[-1]["right"] is not None and ch[-1]["right"]["left"] is ch[-1] and ch[-1]["right"] not in ch:
        ch.append(ch[-1]["right"])
    chains.append(ch)
lens = collections.Counter(len(c) for c in chains)
print("chains:", len(chains), "lots in them:", sum(len(c) for c in chains), "by length:", sorted(lens.items()))
span2, span3 = [], []
for ch in chains:
    for i in range(len(ch) - 1):
        a, b = ch[i], ch[i + 1]
        span2.append(a["w"] + a["gapR"] + b["w"])
        if i + 2 < len(ch):
            c = ch[i + 2]
            span3.append(a["w"] + a["gapR"] + b["w"] + b["gapR"] + c["w"])
def bins(v, step):
    c = collections.Counter(int(x // step) * step for x in v)
    return sorted(c.items())
print("spans of 2 consecutive:", len(span2), bins(span2, 10))
print("spans of 3 consecutive:", len(span3), bins(span3, 15))
print("non-chalet lots:", [l["id"] + ":" + l["kind"] for l in lots if l["kind"] != "chalet"])
