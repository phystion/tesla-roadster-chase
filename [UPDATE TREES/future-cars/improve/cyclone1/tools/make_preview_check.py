# cyclone1 (CABIN 2026-11-24): makes cyclone1\tools\preview_check.lua = round2's preview_check.lua run on the Cyclone stood by
# stand_cyclone.lua (_G.CYC1_STAND: Cyclone_Screens = the "_New_Wing" copy, Cyclone_Screens_Dummy = the "_New" copy with the seated
# driver dummy). Two marked changes, nothing else:
#   1. the stand it reads is _G.CYC1_STAND and each car names its two copies (`labels`)
#   2. "the row has wing, yoke and plate" -> the Cyclone's row was given a yoke, not a wing or plate (not asked for in this job): the
#      check is that it has its yoke; the missing wing / plate are said in a note
import io
import os

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "..", "..", "round2", "tools", "preview_check.lua")
s = io.open(src, encoding="utf-8", newline="").read().replace("\r\n", "\n")
EDITS = [
    ("local S = _G.R2_STAND\nassert(S, \"run stand_cars.lua first (and build_preview_templates.lua for a preview car)\")\n",
     "-- (cyclone1, CABIN 2026-11-24: the Cyclone stood by cyclone1\\tools\\stand_cyclone.lua; its copies are named in c.labels)\n"
     "local S = _G.CYC1_STAND\nassert(S, \"run cyclone1\\\\tools\\\\stand_cyclone.lua first\")\n"),
    ("\tlocal W, N, O = built[c.name .. \"_New_Wing\"], built[c.name .. \"_New\"], built[c.name .. \"_Old\"]\n",
     "\tlocal L = c.labels or {} -- cyclone1\n"
     "\tlocal W, N, O = built[L.wing or (c.name .. \"_New_Wing\")], built[L.new or (c.name .. \"_New\")], built[c.name .. \"_Old\"]\n"),
    ("\tcheck(row.wing ~= nil and row.yoke ~= nil and row.plate ~= nil, c.name .. \": the row has wing, yoke and plate\")\n",
     "\t-- (cyclone1: the Cyclone's row has a yoke and a screen; no wing or plate entry was asked for in this job)\n"
     "\tcheck(row.yoke ~= nil, c.name .. \": the row has its yoke\")\n"
     "\tnote(string.format(\"%s: wing entry %s, plate entry %s (not part of this job)\", c.name, tostring(row.wing ~= nil), tostring(row.plate ~= nil)))\n"),
]
for old, new in EDITS:
    assert s.count(old) == 1, (s.count(old), old[:90])
    s = s.replace(old, new)
out = os.path.join(here, "preview_check.lua")
io.open(out, "w", encoding="utf-8", newline="").write(s)
print("wrote", out, len(s), "bytes")
