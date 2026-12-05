# cabins2 (CABIN2 2026-11-24): makes improve\cabins2\stage\src\Shared\BodyKits.lua = seats2's staged BodyKits (= what cars2 holds) with
# ONLY the Devlo X and Lambro Solo rows changed (the modellers' per-car seat cabins: improve\Devlo\export_seat\row.json,
# improve\Solo\export_solo\row.json). Every changed line carries "CABIN2 2026-11-24". Every edit must match exactly once.
# Optional: python make_bodykits.py <json of overrides> to try other row numbers (keys: devlo_eye, devlo_eyeP, devlo_yoke, devlo_screen,
# devlo_seat, solo_eye, solo_yoke, solo_screen, solo_seat: the Lua text of the value).
import io
import json
import os
import sys

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "..", "..", "seats2", "stage", "src", "Shared", "BodyKits.lua")
out = os.path.join(here, "..", "stage", "src", "Shared", "BodyKits.lua")
s = io.open(src, encoding="utf-8", newline="").read()
assert "\r" not in s

V = {
    "devlo_eye": "Vector3.new(-1, 3.35, -1.4)",
    "devlo_eyeP": "Vector3.new(1, 3.35, -1.4)",
    "devlo_yoke": "{ at = Vector3.new(-1, 2.5, -2.5), tilt = 20 }",
    "devlo_screen": "{ at = Vector3.new(0.45, 2.34, -3.3), yaw = 20, tilt = 18, width = 1.1, stalk = Vector3.new(0.45, 2.72, -3.98) }",
    "devlo_seat": "{ hip = Vector3.new(-1, 1.35, -1.5), headTop = 3.55, elbow = Vector3.new(-0.4, -1, 0) }",
    "solo_eye": "Vector3.new(0, 3.759, -0.9)",
    "solo_yoke": "{ at = Vector3.new(0, 3, -1.95), tilt = 20 }",
    "solo_screen": "{ at = Vector3.new(0, 3.02, -2.78), yaw = 0, tilt = 36, width = 0.8, stalk = Vector3.new(0, 2.68, -2.88) }",
    "solo_seat": "{ hip = Vector3.new(0, 1.85, -1), passenger = false, headTop = 4.05, elbow = Vector3.new(-1, -1, 0) }",
}
if len(sys.argv) > 1:
    V.update(json.loads(sys.argv[1]))
M = "CABIN2 2026-11-24"

DEVLO_EYE_OLD = "\t\teye = Vector3.new(-0.02, 3.45, -1.44),\n"
DEVLO_EYE_NEW = (
    "\t\t-- " + M + " (user: \"1st person for some cars -> not the ones you made but other cars need work\", \"Yes, per-car seats\", \"go\"):\n"
    "\t\t-- the template's Trim is the modeller's Devlo2/Trim (its own seat shells 0.50 lower, the yoke column on x -1.0; the Toolbox\n"
    "\t\t-- model's lumpy wheel, its `Interior` part, deleted: improve\\cabins2\\tools\\cabins2_template.lua); the numbers below are the\n"
    "\t\t-- modeller's (improve\\Devlo\\export_seat\\row.json, box estimates on the meshes) measured again on the real seated R15 and the real\n"
    "\t\t-- meshes in cars2 (improve\\cabins2\\tools\\measure_cabins2.lua). The eyes 0.09 over the seated head's face (road share 0.093 at\n"
    "\t\t-- pitch -8). Was (-0.02, 3.45, -1.44), one eye on the centre line for both seats.\n"
    "\t\teye = " + V["devlo_eye"] + ", -- " + M + "\n"
    "\t\teyePassenger = " + V["devlo_eyeP"] + ", -- " + M + "\n"
    "\t\t-- " + M + ": the Roadster's yoke on the new column (the hands on the grips)\n"
    "\t\tyoke = " + V["devlo_yoke"] + ", -- " + M + "\n"
)
DEVLO_SCREEN_OLD = (
    "\t\t-- SCREEN 2026-11-24: seated on the dash's upper slope, right of the model's own wheel (x -1.5 .. -0.7). The dash face between its\n"
    "\t\t-- knee (y 2.40, z -3.61) and its top (y 2.82, z -3.78) leans 21.8 degrees back: the display lies on it, square to the car (the eye\n"
    "\t\t-- is on the centre line), its bezel's top just under the dash's top; its lower third hangs over the knee, hence the stalk into the\n"
    "\t\t-- lower dash. From the eye: 2.35 away, 10.8 deg off its normal, all 50 points seen, the corners reach 0.76 of the rest picture\n"
    "\t\t-- (the Roadster's own 1.20), the rim 4.6 deg under the car's own line (the Roadster's 4.2); the bezel's back 0.019 off the slope.\n"
    "\t\tscreen = { at = Vector3.new(0.4, 2.465, -3.553), yaw = 0, tilt = 21.8, width = 1.2, stalk = Vector3.new(0.4, 2.22, -3.86) },\n"
    "\t},\n"
)
DEVLO_SCREEN_NEW = (
    "\t\t-- " + M + ": the screen moved for the driver's eye at x -1.0 (from it the old dash screen was partly hidden by the yoke and stood up\n"
    "\t\t-- into the road): low on the console, turned 20 degrees toward the driver, on a stalk into the dash. Was at (0.4, 2.465, -3.553),\n"
    "\t\t-- yaw 0, tilt 21.8, width 1.2, stalk (0.4, 2.22, -3.86).\n"
    "\t\tscreen = " + V["devlo_screen"] + ", -- " + M + "\n"
    "\t\t-- " + M + ": the seat on the template's own lowered shell (hip z -1.5: the back on the backrest), heads capped at 3.55 under the\n"
    "\t\t-- glass; elbows down and a little in so the driver's outer arm clears the door trim. The passenger = the driver's hips mirrored.\n"
    "\t\tseat = " + V["devlo_seat"] + ", -- " + M + "\n"
    "\t},\n"
)
SOLO_EYE_OLD = "\t\teye = Vector3.new(-0.06, 3.45, -1.77),\n"
SOLO_EYE_NEW = (
    "\t\t-- " + M + " (user: \"1st person for some cars -> not the ones you made but other cars need work\", \"Yes, per-car seats\", \"go\"): a\n"
    "\t\t-- ONE-SEAT car on the centre line. The template's Interior is the modeller's Solo2/Interior (the tub widened to 1.9 between the\n"
    "\t\t-- ledges, a seat with bolsters and a headrest, a binnacle with the column and the screen; improve\\cabins2\\tools\\cabins2_template.lua);\n"
    "\t\t-- the numbers below are the modeller's (improve\\Solo\\export_solo\\row.json) measured again on the real seated R15 and the real\n"
    "\t\t-- meshes in cars2 (improve\\cabins2\\tools\\measure_cabins2.lua). The eye at the seated head's face. No eyePassenger: no passenger\n"
    "\t\t-- can sit (seat.passenger = false). Was (-0.06, 3.45, -1.77).\n"
    "\t\teye = " + V["solo_eye"] + ", -- " + M + "\n"
    "\t\t-- " + M + ": the Roadster's yoke on the binnacle's column, on the centre line\n"
    "\t\tyoke = " + V["solo_yoke"] + ", -- " + M + "\n"
)
SOLO_SCREEN_OLD = (
    "\t\t-- (SCREEN 2026-11-24: NO `screen`. A single-seat cockpit, the model's wheel dead ahead of the eye: of 26,928 places and poses tried\n"
    "\t\t-- for a 1.1-wide display (systems3\\tools\\search_spot.lua) the only 4 that are seen whole, sit on something, hide no road and lie\n"
    "\t\t-- in the picture stand on the steering wheel's own hub, 1.2 from the eye.)\n"
)
SOLO_SCREEN_NEW = (
    "\t\t-- " + M + ": the centre screen just over the yoke's hub on the binnacle (0.8 wide), facing straight back. (Before: NO `screen`:\n"
    "\t\t-- the old cockpit's own wheel stood dead ahead of the eye; that wheel is gone from the new Interior.)\n"
    "\t\tscreen = " + V["solo_screen"] + ", -- " + M + "\n"
    "\t\t-- " + M + ": the one seat (passenger = false: VehicleService takes the PassengerSeat off this body; a ride request is refused),\n"
    "\t\t-- heads capped at 4.05 under the canopy; elbows down and in at 45 degrees so the upper arms clear the tub's ledges.\n"
    "\t\tseat = " + V["solo_seat"] + ", -- " + M + "\n"
)
for old, new in ((DEVLO_EYE_OLD, DEVLO_EYE_NEW), (DEVLO_SCREEN_OLD, DEVLO_SCREEN_NEW), (SOLO_EYE_OLD, SOLO_EYE_NEW), (SOLO_SCREEN_OLD, SOLO_SCREEN_NEW)):
    assert s.count(old) == 1, (s.count(old), old[:80])
    s = s.replace(old, new)
os.makedirs(os.path.dirname(out), exist_ok=True)
io.open(out, "w", encoding="utf-8", newline="").write(s)
print("wrote", out, len(s.encode("utf-8")), "bytes")
