# SCREEN 2026-11-24: makes systems3\tools\kit_systems_check.lua = systems2's check, its old cases unchanged, + section 8 (the screens,
# section8_screen.lua). The few lines that had to change with the new row field are listed in EDITS (each must match exactly once).
import io
import os

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "..", "..", "systems2", "tools", "kit_systems_check.lua")
s = io.open(src, encoding="utf-8", newline="").read().replace("\r\n", "\n")
sec = io.open(os.path.join(here, "section8_screen.lua"), encoding="utf-8", newline="").read().replace("\r\n", "\n")

HEAD_OLD = (
    "--      paints its rim parts exactly as on the Roadster (the real CosmeticFxController.applyTo), the glowing rims put as many lit plates\n"
    "--      on it as on the Roadster, each under its wheel; WheelMode as the Roadster's; hover rows without `wheels` are in section 2.\n"
)
HEAD_NEW = HEAD_OLD + (
    "--   8. (systems3, SCREEN 2026-11-24; user: \"wheres the screen in all the cars\", \"Yes, add screens\") The centre screen: every real kit\n"
    "--      row with `screen` builds exactly one part \"CenterScreen\" at BodyKits.screenFrame with the Roadster's bezel and static picture;\n"
    "--      from the row's eye, by rays on the built car's real meshes: the display's centre, corners and a 9 x 5 grid all seen, facing the\n"
    "--      eye, inside the rest camera's picture, nothing of it in the road view (the Roadster's own screen measured the same way is the\n"
    "--      limit), seated and not sunk past its bezel, clear of the yoke's swept solid and of the seated driver and passenger; the car\n"
    "--      with its screen parts taken off = the row built without `screen`; rows without `screen` build no such part. NEW = systems3's\n"
    "--      three files. In section 2 a row whose only new field is `screen` is compared BASE = NEW with that field taken off (BASE has\n"
    "--      no such field), and the test rows of sections 3 - 5 are built on it without the field, as before.\n"
)
SEC2_OLD = (
    "\t\t\tfor key, S in side do\n"
    "\t\t\t\tlocal v = S.Visuals.createRoadster(S.cars, look(id, wingId), Config)\n"
    "\t\t\t\tlocal rows = census(v)\n"
    "\t\t\t\tS.Visuals.setPlate(v, \"plate_check\", false)\n"
)
SEC2_NEW = (
    "\t\t\t-- SCREEN 2026-11-24: the staged row without its `screen` for this compare (section 8 proves the screen adds only its own parts)\n"
    "\t\t\tlocal kept = N.BodyKits.Rows[id]\n"
    "\t\t\tif kept.screen ~= nil then\n"
    "\t\t\t\tlocal plain = table.clone(kept)\n"
    "\t\t\t\tplain.screen = nil\n"
    "\t\t\t\tN.BodyKits.Rows[id] = plain\n"
    "\t\t\tend\n"
) + SEC2_OLD
SAME_OLD = "\t\t\tsameCensus(trees.base, trees.new, id .. \" (no new fields) with wing item \" .. wingId)\n"
SAME_NEW = (
    "\t\t\tN.BodyKits.Rows[id] = kept -- SCREEN 2026-11-24\n"
    "\t\t\tsameCensus(trees.base, trees.new, id .. \" (no new fields\" .. (if kept.screen ~= nil then \"; its `screen` taken off\" else \"\") .. \") with wing item \" .. wingId)\n"
)
TAIL_OLD = (
    "\t\t\tnote(\"hover rows without the new fields or wheels: NONE LEFT in these rows (every hover row has flat wheels): nothing to compare\")\n"
    "\t\tend\n"
    "\tend\n"
    "end)\n"
)
TAIL_NEW = (
    "\t\t\tnote(\"hover rows without the new fields or wheels: NONE LEFT in these rows (every hover row has flat wheels): nothing to compare\")\n"
    "\t\tend\n"
    "\tend\n"
    "\tend -- SCREEN 2026-11-24 (_G.S3_ONLY8)\n"
    "\t------------------------------------------------------------------------------------------------------------------------------\n"
    "\t-- 8. The centre screen (SCREEN 2026-11-24)\n"
    "\tscreenSection(N, Config, check, note, placer, census, sameCensus)\n"
    "end)\n"
)
EDITS = [
    (HEAD_OLD, HEAD_NEW),
    ('local SYS2 = "%5BUPDATE%20TREES/future-cars/improve/systems2/stage/src/Shared/"\n',
     'local SYS2 = "%5BUPDATE%20TREES/future-cars/improve/systems2/stage/src/Shared/"\n'
     'local SYS3 = "%5BUPDATE%20TREES/future-cars/improve/systems3/stage/src/Shared/" -- SCREEN 2026-11-24\n'),
    ("\tnew = { Visuals = SYS, KitCar = SYS2, BodyKits = SYS2 },\n",
     "\tnew = { Visuals = SYS3, KitCar = SYS3, BodyKits = SYS3 }, -- SCREEN 2026-11-24 (was SYS, SYS2, SYS2)\n"),
    ('local work = SS:FindFirstChild("_KitSys")\n', sec + '\nlocal work = SS:FindFirstChild("_KitSys")\n'),
    ("\t-- 1. The Roadster and the V2: the same tree\n",
     "\t-- 1. The Roadster and the V2: the same tree\n"
     "\tif _G.S3_ONLY8 ~= true then -- SCREEN 2026-11-24 (sections 1 - 7 as they were; closed before section 8)\n"),
    (SEC2_OLD, SEC2_NEW),
    (SAME_OLD, SAME_NEW),
    ("\tlocal testA = table.clone(base)\n", "\tlocal testA = table.clone(base)\n\ttestA.screen = nil -- SCREEN 2026-11-24 (the test rows as before: no screen)\n"),
    ("\tlocal testB = table.clone(base)\n", "\tlocal testB = table.clone(base)\n\ttestB.screen = nil -- SCREEN 2026-11-24\n"),
    (TAIL_OLD, TAIL_NEW),
    # the override of the NEW rows' folder gets its own name here: a _G.KIT_SYS_NEW_BODYKITS left in a Studio session by an older
    # round's run (it was round 12's on 11-24) points at rows without BodyKits.screenFrame, and every kit build would fail
    ("if type(_G.KIT_SYS_NEW_BODYKITS) == \"string\" then\n\tPATHS.new.BodyKits = _G.KIT_SYS_NEW_BODYKITS\nend\n",
     "-- (SCREEN 2026-11-24: read as _G.KIT_SYS3_NEW_BODYKITS in this file; the old name is NOT read: a value left in the Studio session by\n"
     "-- an earlier round's run points at rows without BodyKits.screenFrame)\n"
     "if type(_G.KIT_SYS3_NEW_BODYKITS) == \"string\" then\n\tPATHS.new.BodyKits = _G.KIT_SYS3_NEW_BODYKITS\nend\n"),
]
for old, new in EDITS:
    assert s.count(old) == 1, (s.count(old), old[:90])
    s = s.replace(old, new)
out = os.path.join(here, "kit_systems_check.lua")
io.open(out, "w", encoding="utf-8", newline="").write(s)
print("wrote", out, len(s), "bytes")
