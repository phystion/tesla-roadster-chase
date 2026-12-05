# Z5 phase 2: read the place's measured tables (stage_readback/Z5_*.lua, tab-separated, made by tools/z5_measure.lua on
# 2026-11-24 05:0xZ in edit mode) into plain JSON for the other z5 tools. Read-only on everything else.
# Run: python -I z5_read.py   -> tools/z5_data/measured.json (+ a summary on stdout)
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))
RB = os.path.join(MX, "stage_readback")
OUT = os.path.join(HERE, "z5_data", "measured.json")


def table(name, header_prefix):
    """the first tab-separated table in a readback file whose header line starts with header_prefix"""
    rows, head = [], None
    with open(os.path.join(RB, name), encoding="utf-8") as f:
        for ln in f.read().split("\n"):
            if head is None:
                if ln.startswith(header_prefix):
                    head = ln.split("\t")
                continue
            if not ln.strip():
                continue
            parts = ln.split("\t")
            if len(parts) < len(head):
                continue
            rows.append(dict(zip(head, parts)))
    return rows


def num(v):
    try:
        return float(v)
    except (TypeError, ValueError):
        return None


def attrs(s):
    out = {}
    for kv in (s or "").split(";"):
        if "=" in kv:
            k, v = kv.split("=", 1)
            out[k] = v
    return out


def units():
    rows = table("Z5_units.lua", "path\tname\tclass")
    out = []
    for r in rows:
        out.append({"path": r["path"], "name": r["name"], "class": r["class"],
                    "c": [num(r["cx"]), num(r["cy"]), num(r["cz"])], "s": [num(r["sx"]), num(r["sy"]), num(r["sz"])],
                    "yaw": num(r["yaw"]), "parts": int(num(r["parts"]) or 0), "lights": int(num(r["lights"]) or 0),
                    "inside": r["inside"] == "1", "attrs": attrs(r.get("attrs"))})
    return out


def buildings():
    rows = table("Z5_buildings.lua", "folder\t")
    return rows


def catalogue():
    return table("Z5_catalogue.lua", "where\t")


if __name__ == "__main__":
    U = units()
    B = buildings()
    print("units", len(U), "buildings", len(B))
    if B:
        print("building columns:", list(B[0].keys()))
    cat = catalogue()
    print("catalogue rows", len(cat), "columns:", list(cat[0].keys()) if cat else None)
    by = {}
    for u in U:
        k = (u["path"], u["name"], u["class"], u["inside"])
        e = by.setdefault(k, [0, 0, 0])
        e[0] += 1
        e[1] += u["parts"]
        e[2] += u["lights"]
    for k in sorted(by):
        print("%-48s %-18s %-10s inside=%d  n=%3d parts=%5d lights=%3d" % (k[0], k[1], k[2], k[3], by[k][0], by[k][1], by[k][2]))
    json.dump({"units": U, "buildings": B, "catalogue": cat}, open(OUT, "w", encoding="utf-8"))
    print("wrote", OUT)
