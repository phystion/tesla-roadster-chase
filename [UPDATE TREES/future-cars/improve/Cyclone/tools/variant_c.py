"""Variant C = variant B with only this change: the Interior (cabin-colour) faces seen from OUTSIDE through the rear glass
and never from the seats move to CabinTrim (dark, never repainted). Everything else is variant B's, byte for byte.

blender --background --factory-startup --python variant_c.py
Needs measure\rear_glass_study_B.json (tools\rear_glass_study.py on export_B). Writes export_C\ (Interior.obj, CabinTrim.obj
re-written, every other file copied from export_B), export_C\report.json, export_C\row.json (variant "C"), and
measure\variant_c_first_person.json (the seats' rays on B and on C, compared).
The moved set is closed under the mirror (x -> -x: the twin of a moved face on the other seat moves too, when no seat sees
it), so the cabin-colour mesh stays mirror-symmetric. Moved faces keep their B corners and normals; the faces that stay keep
theirs, so nothing seen from the seats is drawn differently.
"""
import hashlib
import json
import math
import os
import shutil
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cyc  # noqa: E402
import vis  # noqa: E402

B = os.path.join(cyc.CAR, "export_B")
C = os.path.join(cyc.CAR, "export_C")
STUDY = os.path.join(cyc.CAR, "measure", "rear_glass_study_B.json")
os.makedirs(C, exist_ok=True)
study = json.load(open(STUDY))
roles = ("Paint", "Trim", "HeadLamp", "TailLamp", "Interior", "CabinTrim", "Glass", "GlassRoof")


def layers(folder):
    ex = cyc.load_roles(folder, roles=roles)
    L = {}
    for r, m in ex.items():
        L["GlassOuter" if r == "Glass" else r] = (cyc.bvh_of([(m[0], m[2])]), m[0], m[2])
    return ex, L


exB, LB = layers(B)
GL = ("GlassOuter", "GlassRoof")
iV, iN, iF = exB["Interior"][0], exB["Interior"][1], exB["Interior"][2]
row = json.load(open(os.path.join(B, "row.json")))
eye = np.array(row["eye"], float)


def seat_eyes():
    out = []
    for e0 in (eye, eye * np.array((-1, 1, 1))):
        out.append(e0)
        for a in range(8):
            for rad in (0.08, 0.16):
                out.append(e0 + rad * np.array((math.cos(a * math.pi / 4), 0.5 * math.sin(a * math.pi / 4), math.sin(a * math.pi / 4))))
    return out


EYES = seat_eyes()
DIRS = vis.sphere_dirs((-150, 150), (-45, 35), 1.0)


def seat_hits(L):
    """Per ray (eye x direction): (role, face) of the first front-facing hit, the glass passed (first person)."""
    res = []
    for e in EYES:
        for d in DIRS:
            h, cross = vis.trace(L, e, d, 60.0, pass_roles=GL, record=GL)
            res.append(None if h is None else (h[0], int(h[2]), tuple(np.round(h[1], 4))))
    return res


hitsB = seat_hits(LB)
seen_from_seats = {f for (r, f, p) in (h for h in hitsB if h) if r == "Interior"}

# the moved set: the study's faces seen through the rear glass and from no seat, closed under the mirror
cen = iV[iF].mean(1)


def face_at(p):
    """The Interior face nearest to point p (by its centre, then confirmed on the triangle)."""
    loc, nrm, idx, dist = LB["Interior"][0].find_nearest(tuple(p))
    return (int(idx), float(dist)) if idx is not None else (None, 9.0)


move = set(int(f) for f, *_ in study["interior_seen_through_rear_glass"]["seen_from_outside_only"])
assert not (move & seen_from_seats), "a face the study found outside-only is seen from the seats now"
mirror_added, mirror_kept = [], []
for _ in range(3):
    added = False
    for f in sorted(move):
        tw, dist = face_at(cen[f] * np.array((-1, 1, 1)))
        if tw is None or dist > 2e-3 or tw in move:
            continue
        if tw in seen_from_seats:
            mirror_kept.append([f, tw])
            continue
        move.add(tw)
        mirror_added.append([f, tw])
        added = True
    if not added:
        break
move = sorted(move)
print("[C] faces to move:", len(move), "mirror twins added:", len(mirror_added), "twins kept (seen from a seat):", mirror_kept, flush=True)


# ---------------------------------------------------------------- write (the uploader's OBJ form; B's own lines kept)
def obj_text(path):
    """(comment line, centre, size, v lines, vn lines, faces as 0-based index triples) of a file in the uploader's form."""
    head, centre, size, vs, vns, fs = None, None, None, [], [], []
    for line in open(path):
        if line.startswith("# center"):
            centre = np.array([float(x) for x in line.split()[2:5]])
        elif line.startswith("# size"):
            size = np.array([float(x) for x in line.split()[2:5]])
        elif line.startswith("#") and head is None:
            head = line
        elif line.startswith("v "):
            vs.append(line)
        elif line.startswith("vn "):
            vns.append(line)
        elif line.startswith("f "):
            fs.append([int(q.split("/")[0]) - 1 for q in line.split()[1:4]])
    return head, centre, size, vs, vns, fs


def write_text(path, head, centre, size, vs, vns, fs):
    with open(path, "w", newline="\n") as f:
        f.write(head)
        f.write("# center %.6f %.6f %.6f\n# size %.6f %.6f %.6f\n" % (*centre, *size))
        f.writelines(vs)
        f.writelines(vns)
        for a, b, d in fs:
            f.write("f %d/%d/%d %d/%d/%d %d/%d/%d\n" % (a + 1, a + 1, a + 1, b + 1, b + 1, b + 1, d + 1, d + 1, d + 1))


def box_of(vs, centre):
    P = np.array([[float(x) for x in s.split()[1:4]] for s in vs]) + centre
    return P.min(0), P.max(0)


# the Interior: B's own lines for every face that stays (no number rewritten), its header kept when its box is unchanged
hI, cI, sI, vI, vnI, fI = obj_text(os.path.join(B, "Interior.obj"))
moved_set = set(move)
keep = [t for t in range(len(fI)) if t not in moved_set]
used = sorted({v for t in keep for v in fI[t]})
remap = {v: i for i, v in enumerate(used)}
vI2, vnI2 = [vI[v] for v in used], [vnI[v] for v in used]
lo, hi = box_of(vI2, cI)
assert np.allclose((lo + hi) / 2, cI, atol=1e-5) and np.allclose(hi - lo, sI, atol=1e-5), "the Interior's box moved"
write_text(os.path.join(C, "Interior.obj"), hI, cI, sI, vI2, vnI2, [[remap[v] for v in fI[t]] for t in keep])
info_i = {"verts": len(vI2), "center": cI.round(4).tolist(), "size": sI.round(4).tolist()}
# the CabinTrim: B's file as it is, the moved faces appended (their corners and normals from B's Interior, re-expressed
# about the CabinTrim's centre)
hC, cC, sC, vC, vnC, fC = obj_text(os.path.join(B, "CabinTrim.obj"))
mv_used = sorted({v for t in move for v in fI[t]})
base = len(vC)
mremap = {v: base + i for i, v in enumerate(mv_used)}
vC2 = list(vC) + ["v %.5f %.5f %.5f 1.0000 1.0000 1.0000\n" % tuple(np.array([float(x) for x in vI[v].split()[1:4]]) + cI - cC)
                  for v in mv_used]
vnC2 = list(vnC) + [vnI[v] for v in mv_used]
lo, hi = box_of(vC2, cC)
assert np.all(lo >= cC - sC / 2 - 1e-5) and np.all(hi <= cC + sC / 2 + 1e-5), "the moved faces reach out of the CabinTrim's box"
write_text(os.path.join(C, "CabinTrim.obj"), hC, cC, sC, vC2, vnC2, fC + [[mremap[v] for v in fI[t]] for t in move])
info_c = {"verts": len(vC2), "center": cC.round(4).tolist(), "size": sC.round(4).tolist()}
for name in os.listdir(B):
    if name in ("Interior.obj", "CabinTrim.obj", "report.json", "row.json", "checks.json"):
        continue
    shutil.copyfile(os.path.join(B, name), os.path.join(C, name))


def sha(path):
    with open(path, "rb") as fh:
        return hashlib.sha256(fh.read()).hexdigest()


# ---------------------------------------------------------------- the seats' look: B against C, ray for ray
exC, LC = layers(C)
hitsC = seat_hits(LC)
cent_moved = {tuple(np.round(cen[f], 4)) for f in move}
same = diff = 0
diffs = []
iC_cen = exC["Interior"][0][exC["Interior"][2]].mean(1)
for hb, hc in zip(hitsB, hitsC):
    a = None if hb is None else (hb[0], hb[2])
    b = None if hc is None else (hc[0], hc[2])
    if a is None and b is None:
        same += 1
        continue
    if a is not None and b is not None and a[0] == b[0] and np.allclose(a[1], b[1], atol=2e-4):
        same += 1
    else:
        diff += 1
        if len(diffs) < 10:
            diffs.append([a, b])
interior_rays_B = sum(1 for h in hitsB if h and h[0] == "Interior")
interior_rays_C = sum(1 for h in hitsC if h and h[0] == "Interior")
fp = {"eyes": len(EYES), "directions_each": len(DIRS), "rays": len(hitsB), "same_role_and_point": same, "different": diff,
      "first_differences": diffs, "rays_on_Interior_B": interior_rays_B, "rays_on_Interior_C": interior_rays_C,
      "moved_faces_met_from_the_seats": sum(1 for h in hitsB if h and h[0] == "Interior" and h[1] in set(move))}
print("[C] seats, ray for ray:", json.dumps(fp, default=str)[:600], flush=True)
with open(os.path.join(cyc.CAR, "measure", "variant_c_first_person.json"), "w") as fh:
    json.dump(fp, fh, indent=1, default=str)

# ---------------------------------------------------------------- report and row
repB = json.load(open(os.path.join(B, "report.json")))
pieces = repB["roles"]["Interior"]["pieces"]
starts = np.cumsum([0] + [n for _, n in pieces])


def piece_of(i):
    return pieces[int(np.searchsorted(starts, i, side="right") - 1)][0]


by_piece = {}
for f in move:
    by_piece[piece_of(f)] = by_piece.get(piece_of(f), 0) + 1
report = {"variant": "C", "of": "export_B", "roles": {}, "moved_interior_faces": {"count": len(move), "by_piece": by_piece,
          "faces_of_B_interior": move, "mirror_twins_added": mirror_added, "mirror_twins_kept_seen_from_a_seat": mirror_kept},
          "study": os.path.relpath(STUDY, cyc.CAR)}
for name in sorted(os.listdir(C)):
    if not name.endswith(".obj"):
        continue
    role = name[:-4]
    p = os.path.join(C, name)
    tris = sum(1 for line in open(p) if line.startswith("f "))
    pb = os.path.join(B, name)
    report["roles"][role] = {"tris": tris, "sha256": sha(p), "sha256_B": sha(pb) if os.path.exists(pb) else None,
                             "changed_from_B": not (os.path.exists(pb) and sha(pb) == sha(p))}
report["roles"]["Interior"].update(info_i)
report["roles"]["CabinTrim"].update(info_c)
body = ("Paint", "Trim", "Glass", "HeadLamp", "TailLamp", "Interior", "CabinTrim", "GlassRoof")
report["tris_body"] = int(sum(report["roles"][r]["tris"] for r in body))
report["tris_with_uploaded_wheel_meshes"] = report["tris_body"] + report["roles"]["Rim"]["tris"] + report["roles"]["Tyre"]["tris"]
with open(os.path.join(C, "report.json"), "w") as fh:
    json.dump(report, fh, indent=1)
rowC = json.load(open(os.path.join(B, "row.json")))
rowC["variant"] = "C"
with open(os.path.join(C, "row.json"), "w") as fh:
    json.dump(rowC, fh, indent=1)
print("[C] roles:", {r: (v["tris"], "changed" if v["changed_from_B"] else "same as B") for r, v in report["roles"].items()})
print("[C] body tris", report["tris_body"], "with the uploaded Rim + Tyre", report["tris_with_uploaded_wheel_meshes"])
print("[C] moved by piece:", by_piece)
