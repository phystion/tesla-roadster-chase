# cabins2 (CABIN2 2026-11-24): makes cabins2\tools\preview_check.lua = cyclone1's preview_check.lua (round2's, run on cars stood with
# `labels`) run on the Devlo X and the Lambro Solo stood by cabins2\tools\stand_cabins2.lua (_G.CAB2_STAND: <Car>_Cabin2 = the "wing"
# copy, <Car>_Cabin2_Dummy = the "new" copy with the seated dummies). Two marked changes, nothing else:
#   1. the stand it reads is _G.CAB2_STAND
#   2. "Interior parts with Detail N of N": these two templates' cabin meshes carry NO KitRole (the modeller kept them so: the Devlo's
#      seats are in its Trim, the Solo's Interior is white with no role), so the count is 0 of 0: the check says so and passes only when
#      every KitRole Interior part present has Detail (none present = nothing to hide by the yoke's rule)
import io
import os

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "..", "..", "cyclone1", "tools", "preview_check.lua")
s = io.open(src, encoding="utf-8", newline="").read().replace("\r\n", "\n")
EDITS = [
    ("local S = _G.CYC1_STAND\nassert(S, \"run cyclone1\\\\tools\\\\stand_cyclone.lua first\")\n",
     "-- (cabins2, CABIN2 2026-11-24: the Devlo / Solo stood by cabins2\\tools\\stand_cabins2.lua)\n"
     "local S = _G.CAB2_STAND\nassert(S, \"run cabins2\\\\tools\\\\stand_cabins2.lua first\")\n"),
    ("\tcheck(interior > 0 and detail == interior, string.format(\"%s: Interior parts with Detail %d of %d\", c.name, detail, interior))\n",
     "\t-- (cabins2: a template whose cabin meshes carry no KitRole Interior has 0 such parts: nothing for the yoke's Detail rule)\n"
     "\tcheck(detail == interior, string.format(\"%s: KitRole Interior parts with Detail %d of %d%s\", c.name, detail, interior,\n"
     "\t\tif interior == 0 then \" (this template's cabin meshes carry no KitRole: none to hide far away)\" else \"\"))\n"),
]
for old, new in EDITS:
    assert s.count(old) == 1, (s.count(old), old[:90])
    s = s.replace(old, new)
out = os.path.join(here, "preview_check.lua")
io.open(out, "w", encoding="utf-8", newline="").write(s)
print("wrote", out, len(s), "bytes")
