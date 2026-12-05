# cabins2 (CABIN2 2026-11-24): makes cabins2\tools\kit_systems_check.lua = seats1's check (= cyclone1's check + section 10, the one
# seats2 ran: 253 / 0) with
#   (a) NEW BodyKits = cabins2's staged file (DriverPose: seats1's = the place's; KitCar / Visuals: systems3's = the place's),
#   (b) section 8's stand-in seated bodies at each row's OWN seat hips (BodyKits.seat; none for a one-seat car's passenger; the Cyclone's
#       and every row without `seat` = the Roadster's hips as before),
#   (c) section 10.1 leaving the Devlo and the Solo out of "no `seat`" (they have one now: section 11),
#   (d) section 11 (section11_cabins2.lua): the Devlo / Solo templates and built cars.
# Sections 1 - 7 and 9 unchanged. Every edit must match once.
import io
import os

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "..", "..", "seats1", "tools", "kit_systems_check.lua")
s = io.open(src, encoding="utf-8", newline="").read().replace("\r\n", "\n")
sec = io.open(os.path.join(here, "section11_cabins2.lua"), encoding="utf-8", newline="").read().replace("\r\n", "\n")

HEAD_ANCHOR = "assert(game.PlaceId == 0, \"local copy only: never run this in the live game's place\")\n"
HEAD_NEW = (
    "--  11. (cabins2, CABIN2 2026-11-24; user: \"Yes, per-car seats\", \"go\") The Devlo X and Lambro Solo per-car seat cabins: the templates'\n"
    "--      meshes by record (Devlo2/Trim, no Interior; Solo2/Interior), the built cars' CenterScreen and yoke, the yoke and screen adding only\n"
    "--      their parts, the rest = seats2's rows built the same way, the wheels, a wing item and the plate as before, first person hiding the\n"
    "--      glass only, the seated R15 (head on headTop, the driver's hands on the built yoke). NEW BodyKits = cabins2's staged file; section\n"
    "--      8's stand-in seated bodies sit at each row's own seat hips. Made by cabins2\\tools\\make_kit_check.py.\n"
) + HEAD_ANCHOR
EDITS = [
    (HEAD_ANCHOR, HEAD_NEW),
    ('local SEATS1 = "%5BUPDATE%20TREES/future-cars/improve/seats1/stage/src/Shared/" -- SEATS 2026-11-24\n',
     'local SEATS1 = "%5BUPDATE%20TREES/future-cars/improve/seats1/stage/src/Shared/" -- SEATS 2026-11-24\n'
     'local CAB2 = "%5BUPDATE%20TREES/future-cars/improve/cabins2/stage/src/Shared/" -- CABIN2 2026-11-24\n'),
    ("\tnew = { Visuals = SYS3, KitCar = SYS3, BodyKits = SEATS1, DriverPose = SEATS1 }, -- SEATS 2026-11-24 (BodyKits was CYC1; + DriverPose)\n",
     "\tnew = { Visuals = SYS3, KitCar = SYS3, BodyKits = CAB2, DriverPose = SEATS1 }, -- CABIN2 2026-11-24 (BodyKits was SEATS1)\n"),
    ("\t\t\tfor _, who in { { \"driver\", 1 }, { \"passenger\", -1 } } do\n\t\t\t\tlocal H = V3(DP.HIP.X * who[2], DP.HIP.Y, DP.HIP.Z)\n",
     "\t\t\tfor _, who in { { \"driver\", 1 }, { \"passenger\", -1 } } do\n"
     "\t\t\t\t-- CABIN2 2026-11-24: each row's own seat hips (BodyKits.seat; a row without `seat` = DriverPose.HIP as before), none for a\n"
     "\t\t\t\t-- one-seat car's passenger\n"
     "\t\t\t\tlocal seatW = N.BodyKits.seat(id, who[1] == \"passenger\")\n"
     "\t\t\t\tif seatW.none then\n\t\t\t\t\tcontinue\n\t\t\t\tend\n"
     "\t\t\t\tlocal H = seatW.hip\n"),
    ("\t\t\t\t\t\thand = V3(H.X + s * 0.35, 1.75, 0)\n",
     "\t\t\t\t\t\thand = V3(H.X + s * 0.35, H.Y + 0.4, H.Z - 0.75) -- CABIN2 2026-11-24: in the lap of its own seat (was (.., 1.75, 0) = the same for the Roadster's hips)\n"),
    ("\t\tif id ~= \"Cyclone\" then\n\t\t\tcheck(row.seat == nil and NB.seat(id) == D and NB.seat(id, true) == P, \"10. \" .. id .. \": no `seat`, the Roadster's seat tables\")\n",
     "\t\tif id ~= \"Cyclone\" and id ~= \"Devlo\" and id ~= \"Solo\" then -- CABIN2 2026-11-24: the Devlo / Solo seats: section 11\n"
     "\t\t\tcheck(row.seat == nil and NB.seat(id) == D and NB.seat(id, true) == P, \"10. \" .. id .. \": no `seat`, the Roadster's seat tables\")\n"),
    ('\tassert(wheeled, "no wheeled kit row with a template in this place")\n',
     '\t-- CABIN2 2026-11-24: every real wheeled kit row now carries new fields (the Devlo and the Solo were the last plain ones): the test\n'
     '\t-- rows of sections 3 - 5 stand on a sandbox copy of the Devlo\'s row with its yoke / screen / seat / eyePassenger taken off (its\n'
     '\t-- template, wheels, size, glow ... as the real row), registered as "__Plain" in the NEW rows only\n'
     '\tif wheeled == nil and N.BodyKits.Rows.Devlo then\n'
     '\t\tlocal p = table.clone(N.BodyKits.Rows.Devlo)\n'
     '\t\tp.yoke, p.screen, p.seat, p.eyePassenger = nil, nil, nil, nil\n'
     '\t\tN.BodyKits.Rows.__Plain = p\n'
     '\t\twheeled = "__Plain"\n'
     '\t\tnote("no real wheeled kit row without new fields is left: the test rows stand on __Plain = the Devlo\'s row without yoke / screen / seat / eyePassenger")\n'
     '\tend\n'
     '\tassert(wheeled, "no wheeled kit row with a template in this place")\n'),
    ('\nlocal work = SS:FindFirstChild("_KitSys")\n', "\n" + sec + '\nlocal work = SS:FindFirstChild("_KitSys")\n'),
    ("\tseatSection(N, B, Config, check, note)\nend)\n",
     "\tseatSection(N, B, Config, check, note)\n"
     "\t------------------------------------------------------------------------------------------------------------------------------\n"
     "\t-- 11. The Devlo X / Lambro Solo per-car seat cabins (CABIN2 2026-11-24)\n"
     "\tcabins2Section(N, B, Config, check, note, placer, census, sameCensus)\n"
     "end)\n"),
]
for old, new in EDITS:
    assert s.count(old) == 1, (s.count(old), old[:90])
    s = s.replace(old, new)
out = os.path.join(here, "kit_systems_check.lua")
io.open(out, "w", encoding="utf-8", newline="").write(s)
print("wrote", out, len(s), "bytes")
