# Which body groups really changed since the last upload (fifth version)? Fewer uploads is less moderation risk. Compares each group's triangles as positions.
import json
a = json.load(open("dump/v5.json", encoding="utf-8"))["groups"]
b = json.load(open("dump/v6.json", encoding="utf-8"))["groups"]
def tris(g):
    v = g["verts"]; t = g["tris"]
    out = []
    for i in range(0, len(t), 3):
        c = []
        for k in range(3):
            j = t[i + k] * 3
            c.append((round(v[j], 3), round(v[j + 1], 3), round(v[j + 2], 3)))
        out.append(tuple(sorted(c)))
    return sorted(out)
def normals(g):
    n = g.get("normals") or []
    return sorted((round(n[i], 2), round(n[i + 1], 2), round(n[i + 2], 2)) for i in range(0, len(n), 3))
same, changed = [], []
for name in sorted(set(a) | set(b)):
    if name not in a or name not in b:
        changed.append(name + " (only one side)")
        continue
    ta, tb = tris(a[name]), tris(b[name])
    if ta == tb and normals(a[name]) == normals(b[name]):
        same.append(name)
    else:
        changed.append("%s %d -> %d tris" % (name, len(ta), len(tb)))
print("unchanged:", same)
print("changed:", changed)
print("totals", sum(len(g["tris"]) // 3 for g in a.values()), sum(len(g["tris"]) // 3 for g in b.values()))
