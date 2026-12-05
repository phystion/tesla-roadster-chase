# mounts1 (MOUNTS 2026-11-24): makes the two checks of this round as copies, every edit matching once:
#   mounts1\tools\seats_check.lua = cabins2's (seats2's A .. H + I), section I pointed at mounts1's staged BodyKits (= the place's after
#     the push) and letting the Devlo's / Solo's / Cyclone's `wing` / `plate` through (every other field and row as before), plus three
#     lines proving those mounts are the staged numbers and the Devlo has no `wing`
#   mounts1\tools\kit_systems_check.lua = cabins2's (sections 1 - 11), NEW BodyKits = mounts1's staged file, section 11's "the rest = seats2's
#     row" compare made without wing / plate parts, plus section 12 (section12_mounts.lua): the wing and plate on the three cars
import io
import os

here = os.path.dirname(os.path.abspath(__file__))
cab = os.path.join(here, "..", "..", "cabins2", "tools")
M = "MOUNTS 2026-11-24"

# ---------------------------------------------------------------- seats_check
s = io.open(os.path.join(cab, "seats_check.lua"), encoding="utf-8", newline="").read().replace("\r\n", "\n")
EDITS = [
    ("-- Run: loadstring(HttpService:GetAsync(<this file>))() -> the text (also _G.CABINS2_SEATS_CHECK).\n",
     "--   (mounts1, " + M + ": section I reads mounts1's staged BodyKits = the place's; the Devlo's / Solo's / Cyclone's `wing` and `plate`\n"
     "--           are let through and checked to be the staged numbers. Made by mounts1\\tools\\make_checks.py.)\n"
     "-- Run: loadstring(HttpService:GetAsync(<this file>))() -> the text (also _G.MOUNTS1_SEATS_CHECK).\n"),
    ('\tcabBK = I .. "cabins2/stage/src/Shared/BodyKits.lua", -- CABIN2 2026-11-24 (section I)\n',
     '\tcabBK = I .. "mounts1/stage/src/Shared/BodyKits.lua", -- ' + M + ' (was cabins2\'s; section I)\n'),
    ('\tlocal NEWF = { "eye", "eyePassenger", "yoke", "screen", "seat" }\n',
     '\tlocal NEWF = { "eye", "eyePassenger", "yoke", "screen", "seat", "wing", "plate" } -- ' + M + ': + wing, plate\n'),
    ("\t\telse\n\t\t\tlocal okk, where = same(row, cBK.Rows[id], id)\n",
     "\t\telse\n\t\t\tlocal ra, rb = row, cBK.Rows[id]\n"
     "\t\t\tif id == \"Cyclone\" then -- " + M + ": its wing / plate let through (checked below)\n"
     "\t\t\t\tra, rb = table.clone(ra), table.clone(rb)\n\t\t\t\tra.wing, ra.plate, rb.wing, rb.plate = nil, nil, nil, nil\n\t\t\tend\n"
     "\t\t\tlocal okk, where = same(ra, rb, id)\n"),
    ("\t-- every other body: the same seat tables and the same seats as with seats2's rows\n",
     "\t-- " + M + ": the mounts are the staged numbers; the Devlo has no wing; the other rows carry none they did not have\n"
     "\tdo\n"
     "\t\tlocal d, s, c = cBK.Rows.Devlo, cBK.Rows.Solo, cBK.Rows.Cyclone\n"
     "\t\tcheck(d.wing == nil and d.plate and d.plate.at == V3(2.3, 1.65, 6.5765) and d.plate.normal == V3(-0.1645, 0.0013, 0.9864),\n"
     "\t\t\t\"I Devlo mounts: no `wing`, the plate at (2.3, 1.65, 6.5765) facing (-0.1645, 0.0013, 0.9864)\")\n"
     "\t\tcheck(s.wing and s.wing.at == V3(0, 3.335, 6.75) and s.wing.normal == V3(0, 1, 0) and s.wing.width == 2.6 and s.plate and s.plate.at == V3(0, 1.265, 5.4389)\n"
     "\t\t\tand s.plate.normal == V3(0, 0, 1), \"I Solo mounts: the wing at (0, 3.335, 6.75) up, 2.6 wide; the plate at (0, 1.265, 5.4389) facing back\")\n"
     "\t\tcheck(c.wing and c.wing.at == V3(0, 2.96, 6.45) and c.wing.normal == V3(0, 1, 0) and c.wing.width == 3.0 and c.plate and c.plate.at == V3(0, 1.96, 6.8978)\n"
     "\t\t\tand c.plate.normal == V3(0, -0.3891, 0.9212), \"I Cyclone mounts: the wing at (0, 2.96, 6.45) up, 3.0 wide; the plate at (0, 1.96, 6.8978) facing (0, -0.3891, 0.9212)\")\n"
     "\t\tfor id, row in cBK.Rows do\n"
     "\t\t\tif id ~= \"Devlo\" and id ~= \"Solo\" and id ~= \"Cyclone\" then\n"
     "\t\t\t\tcheck((same(row.wing, nBK.Rows[id].wing, id)) and (same(row.plate, nBK.Rows[id].plate, id)), \"I \" .. id .. \": wing / plate as before (by value)\")\n"
     "\t\t\tend\n"
     "\t\tend\n"
     "\tend\n"
     "\t-- every other body: the same seat tables and the same seats as with seats2's rows\n"),
    ('result = string.format("cabins2 seats_check (seats2\'s A .. H + I): %d passed, %d failed\\n%s", pass, fail, table.concat(lines, "\\n"))\n_G.CABINS2_SEATS_CHECK = result\n',
     'result = string.format("mounts1 seats_check (seats2\'s A .. H + I): %d passed, %d failed\\n%s", pass, fail, table.concat(lines, "\\n"))\n_G.MOUNTS1_SEATS_CHECK = result\n'),
]
for old, new in EDITS:
    assert s.count(old) == 1, ("seats", s.count(old), old[:90])
    s = s.replace(old, new)
io.open(os.path.join(here, "seats_check.lua"), "w", encoding="utf-8", newline="").write(s)
print("wrote seats_check.lua", len(s))

# ---------------------------------------------------------------- kit_systems_check
k = io.open(os.path.join(cab, "kit_systems_check.lua"), encoding="utf-8", newline="").read().replace("\r\n", "\n")
sec = io.open(os.path.join(here, "section12_mounts.lua"), encoding="utf-8", newline="").read().replace("\r\n", "\n")
HEAD_ANCHOR = "assert(game.PlaceId == 0, \"local copy only: never run this in the live game's place\")\n"
KEDITS = [
    (HEAD_ANCHOR,
     "--  12. (mounts1, " + M + "; user: \"Yes, add mounts\") The wing and plate mounts of the Devlo X (plate only), the Lambro Solo and the\n"
     "--      Lambro Cyclone: built at the rows' frames, nothing of the body inside a wing or plate part beyond 0.03 for every wing item stowed\n"
     "--      and raised, the posts' feet on the deck, the plate flat on its panel and seen from behind with a short and a long name, the VIP\n"
     "--      plate on a detached test build, the rest of each car = cabins2's row built the same way. NEW BodyKits = mounts1's staged file.\n"
     "--      Made by mounts1\\tools\\make_checks.py.\n" + HEAD_ANCHOR),
    ('local CAB2 = "%5BUPDATE%20TREES/future-cars/improve/cabins2/stage/src/Shared/" -- CABIN2 2026-11-24\n',
     'local CAB2 = "%5BUPDATE%20TREES/future-cars/improve/cabins2/stage/src/Shared/" -- CABIN2 2026-11-24\n'
     'local MNT1 = "%5BUPDATE%20TREES/future-cars/improve/mounts1/stage/src/Shared/" -- ' + M + '\n'),
    ("\tnew = { Visuals = SYS3, KitCar = SYS3, BodyKits = CAB2, DriverPose = SEATS1 }, -- CABIN2 2026-11-24 (BodyKits was SEATS1)\n",
     "\tnew = { Visuals = SYS3, KitCar = SYS3, BodyKits = MNT1, DriverPose = SEATS1 }, -- " + M + " (BodyKits was CAB2)\n"),
    ("\tlocal CHANGED = { eye = true, eyePassenger = true, yoke = true, screen = true, seat = true } -- SEATS 2026-11-24: + seat (section 10)\n",
     "\tlocal CHANGED = { eye = true, eyePassenger = true, yoke = true, screen = true, seat = true, wing = true, plate = true } -- SEATS 2026-11-24: + seat (section 10); " + M + ": + wing, plate (section 12)\n"),
    # section 11: the yoke / screen compare and the seats2 compare are about the cabin: made without the mounts
    ("\t\t\tlocal plain = table.clone(row)\n\t\t\tplain.yoke, plain.screen = nil, nil\n",
     "\t\t\tlocal plain = table.clone(row)\n\t\t\tplain.yoke, plain.screen = nil, nil\n"
     "\t\t\tplain.wing, plain.plate = nil, nil -- " + M + " (section 12 checks the mounts)\n"),
    ("\t\t\tlocal vx = build(id, row, look(id))\n\t\t\tstrip(vx, true, true)\n",
     "\t\t\tlocal rowNoMount = table.clone(row) -- " + M + "\n\t\t\trowNoMount.wing, rowNoMount.plate = nil, nil\n"
     "\t\t\tlocal vx = build(id, rowNoMount, look(id))\n\t\t\tstrip(vx, true, true)\n"),
    ("\t\t-- the wing item, the plate, the other calls\n\t\tdo\n",
     "\t\t-- the wing item, the plate, the other calls (" + M + ": a row with mounts is section 12's)\n\t\tif row.wing == nil and row.plate == nil then\n"),
    ("\t\tp.yoke, p.screen, p.seat, p.eyePassenger = nil, nil, nil, nil\n",
     "\t\tp.yoke, p.screen, p.seat, p.eyePassenger = nil, nil, nil, nil\n"
     "\t\tp.wing, p.plate = nil, nil -- " + M + ": the Devlo's row has a plate now; the test rows stand on a row without mounts, as before\n"),
    ('\nlocal work = SS:FindFirstChild("_KitSys")\n', "\n" + sec + '\nlocal work = SS:FindFirstChild("_KitSys")\n'),
    ("\tcabins2Section(N, B, Config, check, note, placer, census, sameCensus)\nend)\n",
     "\tcabins2Section(N, B, Config, check, note, placer, census, sameCensus)\n"
     "\t------------------------------------------------------------------------------------------------------------------------------\n"
     "\t-- 12. The wing and plate mounts (" + M + ")\n"
     "\tmountsSection(N, B, Config, check, note, placer, census, sameCensus)\n"
     "end)\n"),
]
for old, new in KEDITS:
    assert k.count(old) == 1, ("kit", k.count(old), old[:90])
    k = k.replace(old, new)
io.open(os.path.join(here, "kit_systems_check.lua"), "w", encoding="utf-8", newline="").write(k)
print("wrote kit_systems_check.lua", len(k))
