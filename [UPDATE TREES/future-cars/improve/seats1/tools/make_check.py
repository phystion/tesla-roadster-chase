# seats1 (SEATS 2026-11-24): makes seats1\tools\kit_systems_check.lua = cyclone1's check with (a) NEW BodyKits = seats1's staged file,
# (b) DriverPose loaded on both sides (BASE = src's, NEW = seats1's: the place's DriverPose is seats1's now and needs a BodyKits with
# BodyKits.Seat, which src's BASE BodyKits has not), (c) section 9 allowing the Cyclone row's new `seat` entry, (d) section 10 (the seats,
# section10_seats.lua). Sections 1 - 8 unchanged. Every edit must match once.
import io
import os

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "..", "..", "cyclone1", "tools", "kit_systems_check.lua")
s = io.open(src, encoding="utf-8", newline="").read().replace("\r\n", "\n")
sec = io.open(os.path.join(here, "section10_seats.lua"), encoding="utf-8", newline="").read().replace("\r\n", "\n")

HEAD_ANCHOR = "assert(game.PlaceId == 0, \"local copy only: never run this in the live game's place\")\n"
HEAD_NEW = (
    "--  10. (seats1, SEATS 2026-11-24; user: \"Yes, per-car seats\") The per-car seats: every row without `seat` gets the Roadster's seat\n"
    "--      tables (= BASE DriverPose's constants and VehicleService's old SEATS), the Cyclone's seat entry, every seat inside the cameras'\n"
    "--      cabin box, the default R15 on the built Cyclone (head on headTop, hands on the yoke) and on the Roadster's seat (BASE = NEW).\n"
    "--      NEW BodyKits and DriverPose = seats1's staged files; BASE DriverPose = src's (KitCar, Visuals: systems3's / src's as before).\n"
) + HEAD_ANCHOR
EDITS = [
    (HEAD_ANCHOR, HEAD_NEW),
    ('local CYC1 = "%5BUPDATE%20TREES/future-cars/improve/cyclone1/stage/src/Shared/" -- CABIN 2026-11-24\n',
     'local CYC1 = "%5BUPDATE%20TREES/future-cars/improve/cyclone1/stage/src/Shared/" -- CABIN 2026-11-24\n'
     'local SEATS1 = "%5BUPDATE%20TREES/future-cars/improve/seats1/stage/src/Shared/" -- SEATS 2026-11-24\n'),
    ('local FILES = { "Visuals", "KitCar", "BodyKits" }\n',
     'local FILES = { "Visuals", "KitCar", "BodyKits", "DriverPose" } -- SEATS 2026-11-24: + DriverPose\n'),
    ('\tbase = { Visuals = "src/Shared/", KitCar = "src/Shared/", BodyKits = "src/Shared/" },\n',
     '\tbase = { Visuals = "src/Shared/", KitCar = "src/Shared/", BodyKits = "src/Shared/", DriverPose = "src/Shared/" }, -- SEATS 2026-11-24: + DriverPose\n'),
    ("\tnew = { Visuals = SYS3, KitCar = SYS3, BodyKits = CYC1 }, -- CABIN 2026-11-24 (BodyKits was SYS3)\n",
     "\tnew = { Visuals = SYS3, KitCar = SYS3, BodyKits = SEATS1, DriverPose = SEATS1 }, -- SEATS 2026-11-24 (BodyKits was CYC1; + DriverPose)\n"),
    ("\tlocal CHANGED = { eye = true, eyePassenger = true, yoke = true, screen = true }\n",
     "\tlocal CHANGED = { eye = true, eyePassenger = true, yoke = true, screen = true, seat = true } -- SEATS 2026-11-24: + seat (section 10)\n"),
    ('\nlocal work = SS:FindFirstChild("_KitSys")\n', "\n" + sec + '\nlocal work = SS:FindFirstChild("_KitSys")\n'),
    ("\tcycloneSection(N, B, Config, check, note, placer)\nend)\n",
     "\tcycloneSection(N, B, Config, check, note, placer)\n"
     "\t------------------------------------------------------------------------------------------------------------------------------\n"
     "\t-- 10. The per-car seats (SEATS 2026-11-24)\n"
     "\tseatSection(N, B, Config, check, note)\n"
     "end)\n"),
]
for old, new in EDITS:
    assert s.count(old) == 1, (s.count(old), old[:90])
    s = s.replace(old, new)
out = os.path.join(here, "kit_systems_check.lua")
io.open(out, "w", encoding="utf-8", newline="").write(s)
print("wrote", out, len(s), "bytes")
