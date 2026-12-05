# cyclone1 (CABIN 2026-11-24): makes improve\cyclone1\stage\src\Shared\BodyKits.lua = systems3's staged BodyKits with ONLY the Cyclone
# row changed (the glass-roof cabin, variant B). Every edit must match exactly once.
import io
import os

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "..", "..", "systems3", "stage", "src", "Shared", "BodyKits.lua")
out = os.path.join(here, "..", "stage", "src", "Shared", "BodyKits.lua")
s = io.open(src, encoding="utf-8", newline="").read()
assert "\r" not in s

HEAD_OLD = (
    "\t-- Lambro Cyclone (2026-11-21; Creator Store 2298103194; user: \"dont use actual names, so use names like Lambro\"). Template\n"
    "\t-- RoadsterAssets.Bodies.Cyclone (tools\\kit_from_meshes.lua); how each number was measured: [UPDATE TREES\\future-cars\\rows\\Cyclone.lua.\n"
    "\t-- The arch is an estimate as the Devlo's. No accent: it has no Accent mesh.\n"
)
HEAD_NEW = (
    "\t-- Lambro Cyclone (2026-11-21; Creator Store 2298103194; user: \"dont use actual names, so use names like Lambro\"). Template\n"
    "\t-- RoadsterAssets.Bodies.Cyclone (tools\\kit_from_meshes.lua); how each number was measured: [UPDATE TREES\\future-cars\\rows\\Cyclone.lua.\n"
    "\t-- The arch is an estimate as the Devlo's. No accent: it has no Accent mesh.\n"
    "\t-- CABIN 2026-11-24 (user: \"1st person for some cars -> not the ones you made but other cars need work\", \"lambo especially\",\n"
    "\t-- \"wrong screen , should all have autopilot\"; shown the painted roof against the glass roof: \"Yes, glass roof\"): a two-seat cabin\n"
    "\t-- under a glass roof (variant B, improve\\Cyclone\\REPORT_B.md). The template (improve\\cyclone1\\tools\\cyclone_template.lua) has the\n"
    "\t-- uploads Cyclone2/Paint (the roof panel cut out), Glass (0.3, no inner sheet), GlassRoof (0.2), Interior (KitRole Interior: the\n"
    "\t-- cabin colour) and CabinTrim (dark, Detail); its glass is no longer opaque (the old `opaqueGlass` build of tools\\kit_from_meshes.lua,\n"
    "\t-- Transparency 0, is gone), and KitCar.setInteriorView hides both glass parts in first person. The eyes and yoke below are the\n"
    "\t-- modeller's numbers (improve\\Cyclone\\export_B\\row.json, proved by rays on the meshes there); the screen is the modeller's moved\n"
    "\t-- 0.05 down and made 1.1 wide (see its entry); all proved again on the built car in cars2 (improve\\cyclone1\\tools\\kit_systems_check.lua\n"
    "\t-- sections 8 and 9). Wheels, size, hit, glow, jets, thrusters, pops unchanged.\n"
)
EYE_OLD = (
    "\t\teye = Vector3.new(0, 3.02, -5.47), -- (over the bonnet: user, \"the lambo the first person view the sides are clipping and the top covers all view\")\n"
)
EYE_NEW = (
    "\t\t-- CABIN 2026-11-24: the eyes at the seated head's face (z 0.85), 3.30 up: the highest eye that keeps the body's own Trim strip at\n"
    "\t\t-- the windscreen's top 2.5 degrees over the horizon (2.5 .. 5.8 degrees up); 0.43 under the glass roof (hidden in first person);\n"
    "\t\t-- road share 0.114 at pitch -8, 0.165 at the rest pitch -5 (REPORT_B.md section 2). Was (0, 3.02, -5.47), over the bonnet (user:\n"
    "\t\t-- \"the lambo the first person view the sides are clipping and the top covers all view\": the old shell had no cabin, an opaque roof\n"
    "\t\t-- 0.2 over that eye and opaque glass).\n"
    "\t\teye = Vector3.new(-1.3, 3.3, 0.85),\n"
    "\t\teyePassenger = Vector3.new(1.3, 3.3, 0.85),\n"
    "\t\t-- CABIN 2026-11-24: the Roadster's yoke on the cabin's column stub; eye to hub (0, -0.85, -1.41) = the Roadster's own, so it frames\n"
    "\t\t-- the same; its full-turn sweep clears the car by 0.065 (the modeller's check), the dash top before the driver 2.40 (limit 2.75)\n"
    "\t\tyoke = { at = Vector3.new(-1.3, 2.45, -0.56), tilt = 20 },\n"
)
POPS_OLD = (
    "\t\tpops = true, -- (user: \"For the lambo ... can you add it to the lambo\": the old gear-shift pops)\n"
    "\t\t-- (SCREEN 2026-11-24: NO `screen`. Its eye is over the bonnet, outside the cabin (the user's own ask, above), the template has no\n"
    "\t\t-- interior mesh and its glass is opaque (Transparency 0): a screen in the cabin would be seen by nobody.)\n"
)
POPS_NEW = (
    "\t\tpops = true, -- (user: \"For the lambo ... can you add it to the lambo\": the old gear-shift pops)\n"
    "\t\t-- CABIN 2026-11-24 (user: \"wrong screen , should all have autopilot\"): the Roadster's centre screen, floating over the console\n"
    "\t\t-- on a stalk into the dash. The modeller's proposal (REPORT_B.md section 4: at (0.1, 2.42, -0.957), width 1.3) failed one rule\n"
    "\t\t-- of the game-side check on the built car (cyclone1\\tools\\kit_systems_check.lua section 8): its bezel's top stood only 2.6 deg\n"
    "\t\t-- under the car's own dash / cowl line from the eye (the limit is the Roadster's own 4.2), and lowering it alone pushed its corners\n"
    "\t\t-- out of a 19.5:9 phone's picture and toward the passenger's legs. Here: 0.05 lower and 1.1 wide (same yaw, tilt, stalk end):\n"
    "\t\t-- all 50 display points seen past the unturned yoke, 2.4 away, about 18 deg off its normal, corners 0.96 / 1.16 of the 16:9 /\n"
    "\t\t-- 19.5:9 rest picture (the Roadster's own 1.20), the rim 5.0 deg under the car's line, 0.607 clear of the yoke's swept solid, 0.125\n"
    "\t\t-- clear of the stand-in seated bodies (passenger shin), the bezel 0.024 off the dash behind it.\n"
    "\t\tscreen = { at = Vector3.new(0.1, 2.37, -0.957), yaw = 22, tilt = 12, width = 1.1, stalk = Vector3.new(0.05, 2.3, -1.62) },\n"
)
for old, new in ((HEAD_OLD, HEAD_NEW), (EYE_OLD, EYE_NEW), (POPS_OLD, POPS_NEW)):
    assert s.count(old) == 1, (s.count(old), old[:80])
    s = s.replace(old, new)
io.open(out, "w", encoding="utf-8", newline="").write(s)
print("wrote", out, len(s.encode("utf-8")), "bytes")
