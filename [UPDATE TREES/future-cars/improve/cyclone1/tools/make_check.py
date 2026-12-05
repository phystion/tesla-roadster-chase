# cyclone1 (CABIN 2026-11-24): makes cyclone1\tools\kit_systems_check.lua = systems3's check with (a) NEW BodyKits = cyclone1's staged
# file (KitCar and Visuals stay systems3's) and (b) section 9 (section9_cyclone.lua: the Cyclone's glass-roof cabin). Sections 1 - 8 are
# unchanged: section 8 covers every real kit row with a `screen`, so it now measures the Cyclone's screen too (the eye past the unturned
# yoke on the real meshes, the rim against the road view, the yoke's swept solid, the seated stand-in bodies). Every edit must match once.
import io
import os

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "..", "..", "systems3", "tools", "kit_systems_check.lua")
s = io.open(src, encoding="utf-8", newline="").read().replace("\r\n", "\n")
sec = io.open(os.path.join(here, "section9_cyclone.lua"), encoding="utf-8", newline="").read().replace("\r\n", "\n")

HEAD_ANCHOR = "assert(game.PlaceId == 0, \"local copy only: never run this in the live game's place\")\n"
HEAD_NEW = (
    "--   9. (cyclone1, CABIN 2026-11-24; user: \"lambo especially\", \"wrong screen , should all have autopilot\", \"Yes, glass roof\") The Lambro\n"
    "--      Cyclone's glass-roof cabin: the row's four new entries and nothing else changed, the template's eight meshes by record, the built\n"
    "--      car's glass (0.3 / 0.2), Interior in the cabin colour, dark CabinTrim with Detail, first person hiding both glass parts and giving\n"
    "--      each its own transparency back, the eyes' clearance. NEW BodyKits = cyclone1's staged file (KitCar, Visuals: systems3's).\n"
) + HEAD_ANCHOR
EDITS = [
    (HEAD_ANCHOR, HEAD_NEW),
    ('local SYS3 = "%5BUPDATE%20TREES/future-cars/improve/systems3/stage/src/Shared/" -- SCREEN 2026-11-24\n',
     'local SYS3 = "%5BUPDATE%20TREES/future-cars/improve/systems3/stage/src/Shared/" -- SCREEN 2026-11-24\n'
     'local CYC1 = "%5BUPDATE%20TREES/future-cars/improve/cyclone1/stage/src/Shared/" -- CABIN 2026-11-24\n'),
    ("\tnew = { Visuals = SYS3, KitCar = SYS3, BodyKits = SYS3 }, -- SCREEN 2026-11-24 (was SYS, SYS2, SYS2)\n",
     "\tnew = { Visuals = SYS3, KitCar = SYS3, BodyKits = CYC1 }, -- CABIN 2026-11-24 (BodyKits was SYS3)\n"),
    ('\nlocal work = SS:FindFirstChild("_KitSys")\n', "\n" + sec + '\nlocal work = SS:FindFirstChild("_KitSys")\n'),
    # section 2: since the port of 11-24 BASE (src) holds systems3's rows too, so a row whose only new field is `screen` (Devlo) has it on
    # BOTH sides: it is taken off on both for the compare (systems3's copy took it off NEW only, when src had no `screen` yet)
    ("\t\t\t\tN.BodyKits.Rows[id] = plain\n\t\t\tend\n",
     "\t\t\t\tN.BodyKits.Rows[id] = plain\n\t\t\tend\n"
     "\t\t\tlocal keptB = B.BodyKits.Rows[id] -- CABIN 2026-11-24: src holds systems3's rows since the port: off on BASE too\n"
     "\t\t\tif keptB and keptB.screen ~= nil then\n"
     "\t\t\t\tlocal plainB = table.clone(keptB)\n"
     "\t\t\t\tplainB.screen = nil\n"
     "\t\t\t\tB.BodyKits.Rows[id] = plainB\n"
     "\t\t\tend\n"),
    ("\t\t\tN.BodyKits.Rows[id] = kept -- SCREEN 2026-11-24\n",
     "\t\t\tN.BodyKits.Rows[id] = kept -- SCREEN 2026-11-24\n"
     "\t\t\tB.BodyKits.Rows[id] = keptB -- CABIN 2026-11-24\n"),
    ("\tscreenSection(N, Config, check, note, placer, census, sameCensus)\nend)\n",
     "\tscreenSection(N, Config, check, note, placer, census, sameCensus)\n"
     "\t------------------------------------------------------------------------------------------------------------------------------\n"
     "\t-- 9. The Lambro Cyclone's glass-roof cabin (CABIN 2026-11-24)\n"
     "\tcycloneSection(N, B, Config, check, note, placer)\n"
     "end)\n"),
]
for old, new in EDITS:
    assert s.count(old) == 1, (s.count(old), old[:90])
    s = s.replace(old, new)
out = os.path.join(here, "kit_systems_check.lua")
io.open(out, "w", encoding="utf-8", newline="").write(s)
print("wrote", out, len(s), "bytes")
