# mounts1 (MOUNTS 2026-11-24): makes improve\mounts1\stage\src\Shared\BodyKits.lua = cabins2's pushed BodyKits (cabins2\pushed2 = what
# cars2 holds, copied to mounts1\pre_cars2\) with ONLY wing / plate mounts added to the Devlo X, the Lambro Solo and the Lambro Cyclone
# rows. Every changed line carries "MOUNTS 2026-11-24". The Cyclone's lines are their own block (the coordinator's addition: it can be
# dropped alone: run with --no-cyclone). Every edit must match exactly once.
import io
import os
import sys

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "..", "pre_cars2", "src", "Shared", "BodyKits.lua")
out = os.path.join(here, "..", "stage", "src", "Shared", "BodyKits.lua")
s = io.open(src, encoding="utf-8", newline="").read()
assert "\r" not in s
M = "MOUNTS 2026-11-24"

DEVLO_OLD = (
    "\t\tseat = { hip = Vector3.new(-1, 1.35, -1.5), headTop = 3.55, elbow = Vector3.new(-1, -1, 0) }, -- CABIN2 2026-11-24 (elbow: the modeller's (-0.4, -1, 0) put the real arm 0.047 into the door trim; this one is 0.001 clear, measured in cars2)\n"
    "\t},\n"
)
DEVLO_NEW = (
    "\t\tseat = { hip = Vector3.new(-1, 1.35, -1.5), headTop = 3.55, elbow = Vector3.new(-1, -1, 0) }, -- CABIN2 2026-11-24 (elbow: the modeller's (-0.4, -1, 0) put the real arm 0.047 into the door trim; this one is 0.001 clear, measured in cars2)\n"
    "\t\t-- " + M + " (user: \"make sure it uses the same things like can have a wing ...\"; \"Yes, add mounts\"): the licence plate OFF the\n"
    "\t\t-- centre line, on the flat right-hand tail panel (Trim), square to it (it faces 9.5 degrees outward). On the centre line no\n"
    "\t\t-- 1.5 x 0.44 spot exists: the flat band between the lower lip and the grille's fins is 0.22 tall, and any plate there has the\n"
    "\t\t-- fins standing up to 0.36 through its top (improve\\mounts1\\tools\\mounts_search.lua). Here, measured on the real meshes\n"
    "\t\t-- (mounts_try.lua): the plate's back 0.002 off .. 0.013 into the panel, nothing in front of it from straight behind.\n"
    "\t\tplate = { at = Vector3.new(2.3, 1.65, 6.5765), normal = Vector3.new(-0.1645, 0.0013, 0.9864) }, -- " + M + "\n"
    "\t\t-- " + M + ": NO `wing`: the template's Trim carries the car's own fixed rear wing (a full-width blade at y 3.33 .. 3.70 over\n"
    "\t\t-- z 6.05 .. 7.25 on a centre fin). Under it only 0.65 .. 0.90 of room and the fin splits it; on it the game's wing would stand\n"
    "\t\t-- on top of the car's own; the best try ahead of it (at (0, 2.63, 4.5), width 3.4: it clears the body stowed and raised, its\n"
    "\t\t-- posts 0.10 into the deck) raises its blade to y 3.31 .. 3.50, level with the own wing 1.1 ahead of its leading edge: a\n"
    "\t\t-- second wing (improve\\mounts1\\stills\\Devlo_rejected_*.jpg). The shop's wing items do nothing on this body, as before.\n"
    "\t},\n"
)
SOLO_OLD = (
    "\t\tseat = { hip = Vector3.new(0, 1.85, -1), passenger = false, headTop = 4.05, elbow = Vector3.new(-1.5, -1, 0) }, -- CABIN2 2026-11-24 (elbow: the modeller's (-1, -1, 0) put the real upper arms 0.081 / 0.025 into the tub's ledge; this one clears it, measured in cars2)\n"
)
SOLO_NEW = SOLO_OLD + (
    "\t\t-- " + M + " (user: \"make sure it uses the same things like can have a wing ...\"; \"Yes, add mounts\"): the game's deck wing on\n"
    "\t\t-- the engine cover's rear, 2.6 wide: the widest whose stowed blade clears the ribbed, crowned cover (its spine and side panels)\n"
    "\t\t-- AND whose posts still reach the solid deck in the louvre channels (0.04 into it); wider, the posts stand off the deck (2.8:\n"
    "\t\t-- 0.007, 3.0: 0.05). Stowed and raised, every shop wing item and the Admin wing clear the body (improve\\mounts1\\tools\\mounts_try.lua).\n"
    "\t\twing = { at = Vector3.new(0, 3.335, 6.75), normal = Vector3.new(0, 1, 0), width = 2.6 }, -- " + M + "\n"
    "\t\t-- " + M + ": the licence plate in the recessed rear valance face (Trim, z 5.44), on the centre line, under the light strip.\n"
    "\t\t-- NOT fully within the rule (no spot on this tail is): the slot there is 0.38 tall for a 0.44 plate: its bottom edge stands\n"
    "\t\t-- 0.034 into the slot's lower lip (the rule: 0.03), and 2 of 45 points of its top edge are behind the light strip's lower edge\n"
    "\t\t-- from straight behind.\n"
    "\t\tplate = { at = Vector3.new(0, 1.265, 5.4389), normal = Vector3.new(0, 0, 1) }, -- " + M + "\n"
)
CYC_OLD = (
    "\t\tseat = { headTop = 3.6, elbow = Vector3.new(0, -1, 0) },\n"
    "\t},\n"
    "\t-- Lambro Solo (2026-11-21;"
)
CYC_NEW = (
    "\t\tseat = { headTop = 3.6, elbow = Vector3.new(0, -1, 0) },\n"
    "\t\t-- " + M + " (the coordinator's addition under the user's \"make sure it uses the same things like can have a wing\": these two\n"
    "\t\t-- lines may be dropped alone). The game's deck wing on the solid rear deck behind the engine louvres, 3.0 wide: the widest whose\n"
    "\t\t-- stowed blade clears the deck's raised outer ridges AND whose posts still reach the deck (0.03 into it; 3.2: they stand off).\n"
    "\t\t-- The Admin wing's necks land 1.0 further forward, on the louvres (0.18 .. 0.20 into them). The plate on the tail panel (Paint)\n"
    "\t\t-- under the deck lip, on the centre line, square to it (it leans 23 degrees): flat to 0.002, nothing in front of it.\n"
    "\t\twing = { at = Vector3.new(0, 2.96, 6.45), normal = Vector3.new(0, 1, 0), width = 3.0 }, -- " + M + "\n"
    "\t\tplate = { at = Vector3.new(0, 1.96, 6.8978), normal = Vector3.new(0, -0.3891, 0.9212) }, -- " + M + "\n"
    "\t},\n"
    "\t-- Lambro Solo (2026-11-21;"
)
edits = [(DEVLO_OLD, DEVLO_NEW), (SOLO_OLD, SOLO_NEW)]
if "--no-cyclone" not in sys.argv:
    edits.append((CYC_OLD, CYC_NEW))
for old, new in edits:
    assert s.count(old) == 1, (s.count(old), old[:80])
    s = s.replace(old, new)
os.makedirs(os.path.dirname(out), exist_ok=True)
io.open(out, "w", encoding="utf-8", newline="").write(s)
print("wrote", out, len(s.encode("utf-8")), "bytes")
