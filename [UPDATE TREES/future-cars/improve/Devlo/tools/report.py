"""export\\report.json for a car's proposal (plain Python): per role the triangles (today / proposed), sha256 of the exported
and the uploaded file, whether it changed (byte for byte), the totals against the budget; the proposed row numbers; the
measured proof (tools/checks.py's output).

python tools/report.py --car Solo --export DIR --upload DIR --checks JSON [--build JSON] [--notes JSON]
"""
import hashlib, json, os, sys

A = sys.argv[1:]


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


def sha(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        h.update(f.read())
    return h.hexdigest()


def tris(p):
    return sum(1 for line in open(p) if line.startswith("f "))


ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior", "Rim", "Tyre")


def main():
    exp, up = opt("--export"), opt("--upload")
    roles = {}
    for r in ROLES:
        e, u = os.path.join(exp, r + ".obj"), os.path.join(up, r + ".obj")
        if not os.path.exists(e):
            continue
        se, su = sha(e), sha(u)
        roles[r] = {"triangles": tris(e), "triangles_uploaded": tris(u), "sha256": se, "sha256_uploaded": su, "changed": se != su}
    car_roles = [r for r in roles if r not in ("Rim", "Tyre")]
    total = sum(roles[r]["triangles"] for r in car_roles)
    rep = {
        "car": opt("--car"),
        "roles": roles,
        "changed_roles": [r for r in roles if roles[r]["changed"]],
        "unchanged_roles_byte_identical": [r for r in roles if not roles[r]["changed"]],
        "triangles_car": total,
        "triangles_car_uploaded": sum(roles[r]["triangles_uploaded"] for r in car_roles),
        "triangles_with_unused_rim_tyre": total + sum(roles[r]["triangles"] for r in ("Rim", "Tyre") if r in roles),
        "budget": {"car_max": 12000, "mesh_max": 10000, "car_ok": total <= 12000,
                   "largest_mesh": max(roles[r]["triangles"] for r in roles), "mesh_ok": all(roles[r]["triangles"] <= 10000 for r in roles)},
        "note_rim_tyre": "Rim / Tyre are the uploaded source wheel's meshes; the game draws the Roadster's wheel at the row's corners, so they are not part of the car in game (copied byte for byte).",
        "row": json.load(open(os.path.join(exp, "proposal.json"))),
        "proof": json.load(open(opt("--checks"))),
    }
    if opt("--build"):
        b = json.load(open(opt("--build")))
        rep["build"] = {k: v for k, v in b.items() if k != "set"}
    if opt("--notes"):
        rep["notes"] = json.load(open(opt("--notes")))
    with open(os.path.join(exp, "report.json"), "w") as f:
        json.dump(rep, f, indent=1)
    print(json.dumps({k: rep[k] for k in ("changed_roles", "unchanged_roles_byte_identical", "triangles_car", "triangles_car_uploaded", "budget")}, indent=1))
    for r, v in roles.items():
        print(r, v["triangles_uploaded"], "->", v["triangles"], "changed" if v["changed"] else "same", v["sha256"][:16])


main()
