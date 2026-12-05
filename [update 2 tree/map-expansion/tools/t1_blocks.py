# Contract T1 (plan only): a district's blocks (id, kind, level, lot box and centroid) and its walls' extents, from the dump.
#   python -I tools/t1_blocks.py <region> <Zkey>      e.g. main Z2b | south Z3b | east Z4b | west Z1b
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
W = json.load(open(os.path.join(HERE, "t1_data", "world.json")))
Z = W["regions"][sys.argv[1]][sys.argv[2]]
for b in Z.get("blocks", []):
    lot = b.get("lot") or b.get("poly") or []
    if lot and isinstance(lot[0], (int, float)):
        xs, zs = lot[0::2], lot[1::2]
    elif lot and isinstance(lot[0], list):
        xs, zs = [p[0] for p in lot], [p[-1] for p in lot]
    else:
        xs, zs = [0], [0]
    print("%-8s %-10s level %6s  x %7.0f..%7.0f  z %7.0f..%7.0f  c (%.0f, %.0f)" % (b.get("id"), b.get("kind"), b.get("level"), min(xs), max(xs), min(zs), max(zs), sum(xs) / len(xs), sum(zs) / len(zs)))
ws = Z.get("walls", [])
print("walls:", len(ws))
for w in ws[:5]:
    print("  ", w)
