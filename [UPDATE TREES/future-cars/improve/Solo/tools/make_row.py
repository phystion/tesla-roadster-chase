"""row.json for a per-car-seat export: the row's numbers (eye, eyePassenger, yoke, screen, seat) as data and as the Lua lines
for BodyKits, each with its measured proof from checks.json (tools\\checks_seat.py).

python tools/make_row.py --proposal JSON --checks JSON --out JSON [--extra JSON]
"""
import json, sys

A = sys.argv[1:]


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


def v3(v):
    return "Vector3.new(%s)" % ", ".join(("%.3f" % x).rstrip("0").rstrip(".") if abs(x - round(x)) > 1e-9 else "%d" % round(x) for x in v)


pr = json.load(open(opt("--proposal")))
ck = json.load(open(opt("--checks")))
extra = json.load(open(opt("--extra"))) if opt("--extra") else {}
seat = pr["seat"]
lua = []
lua.append("eye = %s," % v3(pr["eye"]))
if pr.get("eyePassenger"):
    lua.append("eyePassenger = %s," % v3(pr["eyePassenger"]))
y = pr.get("yoke")
if y:
    lua.append("yoke = { at = %s, tilt = %g }," % (v3(y["at"]), y["tilt"]))
s = pr.get("screen")
if s:
    lua.append("screen = { at = %s, yaw = %g, tilt = %g, width = %g%s }," % (
        v3(s["at"]), s["yaw"], s["tilt"], s["width"], (", stalk = %s" % v3(s["stalk"])) if s.get("stalk") else ""))
parts = ["hip = %s" % v3(seat["hip"])]
if "passenger" in seat:
    parts.append("passenger = %s" % ("false" if seat["passenger"] is False else v3(seat["passenger"])))
parts.append("headTop = %g" % seat["headTop"])
if seat.get("recline") is not None:
    parts.append("recline = %g" % seat["recline"])
if seat.get("elbow") is not None:
    parts.append("elbow = %s" % v3(seat["elbow"]))
lua.append("seat = { %s }," % ", ".join(parts))
sn = ck["seats_new"]
proof = {
    "seated": {k: {kk: v[kk] for kk in ("scale", "head_top", "head_centre", "eye_at_face", "hip_mid", "seat_of_pants", "head_box", "head_ellipsoid",
                                       "shoulders", "seat_of_pants_into_what_is_under", "feet_into_floor", "parts_least_distance") if kk in v}
               | ({"hands": v["hands"]} if v.get("hands") else {}) for k, v in sn.items()},
    "eye_room": ck.get("eye_room"), "eyePassenger_room": ck.get("eyePassenger_room"),
    "yoke": ck.get("yoke"), "yoke_to_driver_body": ck.get("yoke_to_driver_body"),
    "screen": ck.get("screen"),
    "road": {k: ck[k]["road"] for k in ck if k.startswith("road_")},
    "own_line": {"new": ck.get("own_line_new"), "today_row_eye": ck.get("own_line_old_row_eye")},
    "wheels": {k: ck[k] for k in ck if k.startswith("wheels_")},
    "outline": ck.get("outline"),
}
out = {"eye": pr["eye"], "eyePassenger": pr.get("eyePassenger"), "yoke": y, "screen": s, "seat": seat,
       "lua": lua, "proof": proof, "how_measured": "tools\\checks_seat.py on this folder's OBJs; the seated bodies by tools\\r15.py (the default R15 "
       "seated as the staged seat code seats it: seat of the pants on hip.y - 0.52, scaled so the head's box tops out at headTop exactly)"}
out.update(extra)
json.dump(out, open(opt("--out"), "w"), indent=1)
print("\n".join(lua))
