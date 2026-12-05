s = open("clip_check.py", encoding="utf-8").read()
# Visuals' solid parts: without them the tail has a slot where the lamp's band goes
s = s.replace('''lid = group("WingBlade")
''', '''def box(name, a, b):
    xs, ys, zs = (a[0], b[0]), (a[1], b[1]), (a[2], b[2])
    v = np.array([(x, y, z) for x in xs for y in ys for z in zs], float)
    q = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    t, c = [], v.mean(0)
    for f in q:
        for tr in ((f[0], f[1], f[2]), (f[0], f[2], f[3])):
            n = np.cross(v[tr[1]] - v[tr[0]], v[tr[2]] - v[tr[0]])
            if n @ (v[tr[0]] - c) < 0:
                tr = (tr[0], tr[2], tr[1])
            t.append(tr)
    return name, v, np.array(t)
zl = 6.9 - 0.31 * (3.24 - 3.1)
parts = [box("LampBand", (-3.17, 2.96, zl - 0.09), (3.17, 3.2, zl)), box("Lens", (-3.16, 3.03, zl), (3.16, 3.17, zl + 0.02)), box("RearHole", (-2.7, 0.39, 5.70), (2.7, 1.63, 5.72))]
for e in d.get("strips", []):
    if e["name"] not in ("TailBlock", "TailRed", "Plate", "LED"):
        parts.append(box(e["name"], e["a"], e["b"]))
for z, front in ((d["P"]["ZF"], True), (d["P"]["ZR"], False)):
    for side in (1, -1):
        n, v, t = obj(os.path.join(WHEELS, "WheelTyre.obj"), "Tyre", (0, 0, 0))
        if not front:
            v = v * np.array([d["P"]["TWR"] / d["P"]["TW"], 1, 1])
        if side < 0:
            v = v * np.array([-1, 1, -1])
        parts.append(("Tyre", v + np.array([side * d["P"]["WX"], d["P"]["RW"], z]), t))
rear = rear + parts
lid = group("WingBlade")
''')
# where the leak is
s = s.replace('''    return ib
def sweep''', '''    return ib, zb, R, t
def sweep''')
s = s.replace('''            ib = idbuf(meshes, eye, at, focal)
            ids, cnt = np.unique(ib[ib >= 0], return_counts=True)
            for i, c2 in zip(ids, cnt):
                n = names[i]
                if n in tot:
                    tot[n] += int(c2)
                    if c2 > worst[n][0]:
                        worst[n] = (int(c2), "elev %d az %d" % (elev, az))
''', '''            ib, zb, R, t = idbuf(meshes, eye, at, focal)
            ids, cnt = np.unique(ib[ib >= 0], return_counts=True)
            for i, c2 in zip(ids, cnt):
                n = names[i]
                if n in tot:
                    tot[n] += int(c2)
                    if c2 > worst[n][0]:
                        ys, xs = np.nonzero(ib == i)
                        zz = zb[ys, xs]
                        P = np.c_[(xs + 0.5 - W / 2) / focal * zz, (ys + 0.5 - H / 2) / focal * zz, zz]
                        X = (P - t) @ R
                        worst[n] = (int(c2), "elev %d az %d x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f" % (elev, az, X[:, 0].min(), X[:, 0].max(), X[:, 1].min(), X[:, 1].max(), X[:, 2].min(), X[:, 2].max()))
''')
open("clip_check.py", "w", encoding="utf-8").write(s)
print("ok")
