# hidebars1 (HIDEBARS 2026-11-24): makes the two checks of this round as copies of mounts1's, every edit matching once:
#   hidebars1\tools\seats_check.lua = mounts1's, only its header and result name (it builds no kit car and reads no template: nothing of
#     this round is in its reach; run to show nothing moved)
#   hidebars1\tools\kit_systems_check.lua = mounts1's (sections 1 - 12), NEW KitCar = hidebars1's staged file, section 11's Solo template
#     row = Solo3 (Interior, CanopyFrame = the record Solo3/Frame) and its first-person line expecting [CanopyFrame, Glass] on the Solo,
#     plus section 13 (section13_hidebars.lua): HideInside on the templates, first person on every kit row, the Solo against its backup
import io
import os

here = os.path.dirname(os.path.abspath(__file__))
mnt = os.path.join(here, "..", "..", "mounts1", "tools")
H = "HIDEBARS 2026-11-24"

# ---------------------------------------------------------------- seats_check
s = io.open(os.path.join(mnt, "seats_check.lua"), encoding="utf-8", newline="").read().replace("\r\n", "\n")
EDITS = [
    ("-- Run: loadstring(HttpService:GetAsync(<this file>))() -> the text (also _G.MOUNTS1_SEATS_CHECK).\n",
     "--   (hidebars1, " + H + ": a copy of mounts1's, unchanged but for this line and the result's name: this round changes KitCar and the\n"
     "--           Solo template, which this check never reads. Made by hidebars1\\tools\\make_checks.py.)\n"
     "-- Run: loadstring(HttpService:GetAsync(<this file>))() -> the text (also _G.HIDEBARS1_SEATS_CHECK).\n"),
    ('result = string.format("mounts1 seats_check (seats2\'s A .. H + I): %d passed, %d failed\\n%s", pass, fail, table.concat(lines, "\\n"))\n_G.MOUNTS1_SEATS_CHECK = result\n',
     'result = string.format("hidebars1 seats_check (seats2\'s A .. H + I): %d passed, %d failed\\n%s", pass, fail, table.concat(lines, "\\n"))\n_G.HIDEBARS1_SEATS_CHECK = result\n'),
]
for old, new in EDITS:
    assert s.count(old) == 1, ("seats", s.count(old), old[:90])
    s = s.replace(old, new)
io.open(os.path.join(here, "seats_check.lua"), "w", encoding="utf-8", newline="").write(s)
print("wrote seats_check.lua", len(s))

# ---------------------------------------------------------------- kit_systems_check
k = io.open(os.path.join(mnt, "kit_systems_check.lua"), encoding="utf-8", newline="").read().replace("\r\n", "\n")
sec = io.open(os.path.join(here, "section13_hidebars.lua"), encoding="utf-8", newline="").read().replace("\r\n", "\n")
HEAD_ANCHOR = "assert(game.PlaceId == 0, \"local copy only: never run this in the live game's place\")\n"
KEDITS = [
    (HEAD_ANCHOR,
     "--  13. (hidebars1, " + H + "; user: \"Yes, hide bars\") The Lambro Solo's canopy frame as its own template part (CanopyFrame,\n"
     "--      HideInside) hidden in first person: the attribute only there, first person on every kit row hiding exactly its Glass /\n"
     "--      HideInside parts and giving each its own transparency back, the Solo = its pre-split backup built the same way but for the split.\n"
     "--      NEW KitCar = hidebars1's staged file; section 11's Solo template is Solo3's and its first person hides [CanopyFrame, Glass].\n"
     "--      Made by hidebars1\\tools\\make_checks.py.\n" + HEAD_ANCHOR),
    ('local MNT1 = "%5BUPDATE%20TREES/future-cars/improve/mounts1/stage/src/Shared/" -- MOUNTS 2026-11-24\n',
     'local MNT1 = "%5BUPDATE%20TREES/future-cars/improve/mounts1/stage/src/Shared/" -- MOUNTS 2026-11-24\n'
     'local HB1 = "%5BUPDATE%20TREES/future-cars/improve/hidebars1/stage/src/Shared/" -- ' + H + '\n'),
    ("\tnew = { Visuals = SYS3, KitCar = SYS3, BodyKits = MNT1, DriverPose = SEATS1 }, -- MOUNTS 2026-11-24 (BodyKits was CAB2)\n",
     "\tnew = { Visuals = SYS3, KitCar = HB1, BodyKits = MNT1, DriverPose = SEATS1 }, -- " + H + " (KitCar was SYS3)\n"),
    ('\t\tSolo = { Paint = "Solo", Trim = "Solo", Accent = "Solo", HeadLamp = "Solo", TailLamp = "Solo", Glass = "Solo", Interior = "Solo2" },\n',
     '\t\tSolo = { Paint = "Solo", Trim = "Solo", Accent = "Solo", HeadLamp = "Solo", TailLamp = "Solo", Glass = "Solo", Interior = "Solo3", CanopyFrame = "Solo3" }, -- ' + H + ' (Interior was Solo2)\n'),
    ('\t\t\t\tlocal e = key and records[key .. "/" .. d.Name]\n',
     '\t\t\t\tlocal e = key and records[key .. "/" .. (if d.Name == "CanopyFrame" then "Frame" else d.Name)] -- ' + H + ': the frame\'s record is Solo3/Frame\n'),
    ('if id == "Devlo" then "Devlo2: Trim; Devlo: the rest" else "Solo2: Interior; Solo: the rest",\n',
     'if id == "Devlo" then "Devlo2: Trim; Devlo: the rest" else "Solo3: Interior, CanopyFrame (Solo3/Frame); Solo: the rest", -- ' + H + '\n'),
    ("\t\t\t\t\tif d.Material == Enum.Material.Glass and d.Transparency == 1 then\n",
     "\t\t\t\t\tif (d.Material == Enum.Material.Glass or d:GetAttribute(\"HideInside\") == true) and d.Transparency == 1 then -- " + H + "\n"),
    ('\t\t\tcheck(#wrong == 0 and #hidden == 1 and hidden[1] == "Glass" and back,\n',
     '\t\t\tcheck(#wrong == 0 and table.concat(hidden, ",") == (if id == "Solo" then "CanopyFrame,Glass" else "Glass") and back, -- ' + H + ': the Solo\'s frame too\n'),
    ('\nlocal work = SS:FindFirstChild("_KitSys")\n', "\n" + sec + '\nlocal work = SS:FindFirstChild("_KitSys")\n'),
    ("\tmountsSection(N, B, Config, check, note, placer, census, sameCensus)\nend)\n",
     "\tmountsSection(N, B, Config, check, note, placer, census, sameCensus)\n"
     "\t------------------------------------------------------------------------------------------------------------------------------\n"
     "\t-- 13. The Lambro Solo's canopy frame hidden in first person (" + H + ")\n"
     "\thidebarsSection(N, Config, check, note, placer, census, sameCensus)\n"
     "end)\n"),
]
for old, new in KEDITS:
    assert k.count(old) == 1, ("kit", k.count(old), old[:90])
    k = k.replace(old, new)
io.open(os.path.join(here, "kit_systems_check.lua"), "w", encoding="utf-8", newline="").write(k)
print("wrote kit_systems_check.lua", len(k))
