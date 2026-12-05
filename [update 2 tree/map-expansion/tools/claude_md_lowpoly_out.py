"""CLAUDE.md + HANDOVER.md + NOTES.md: the user's city kit was taken out again (2026-11-21 18:30Z). Run once."""
import os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
SAID = "a lot of these houses and buildings almost all look really weird dont use them"

P = os.path.join(ROOT, "CLAUDE.md")
d = open(P, "rb").read()
MARK = b"REMOVED AGAIN AT 18:30Z"
assert MARK not in d, "already added"
OLD = b" Whether they stay textured, go flat-coloured or come out is the user's call"
assert d.count(OLD) == 1, "kit line"
NEW = (b" " + MARK + b" (the user, seeing the stills: \"" + SAID.encode("ascii") + b"\"): `64_lowpoly.lua` \"undo\" "
       b"\"J\", and both copies of the kit deleted from ServerStorage (`MXKit.LowPoly`, "
       b"`MXKitIntake.Intake_LowPolyCityKit`); no part with the kit's texture is left in the place; Workspace 125,900 "
       b"parts again. DO NOT USE THIS KIT. (Before that: whether they stay textured, go flat-coloured or come out was "
       b"put to the user")
d = d.replace(OLD, NEW)
OLD2 = b"`stills\\lowpoly_kit_contact_sheet_1.jpg`). Workspace 125,970 parts."
assert d.count(OLD2) == 1, "kit tail"
d = d.replace(OLD2, b"`stills\\lowpoly_kit_contact_sheet_1.jpg`).)")
open(P, "wb").write(d)

H = os.path.join(HERE, "HANDOVER.md")
h = open(H, "rb").read().decode("utf-8")
OLDH = "- **18:3xZ: the user's paid city kit (103067503889697) loads now:"
assert h.count(OLDH) == 1, "handover"
NEWH = ("- **18:30Z: THE USER REFUSED THE PAID CITY KIT (103067503889697): \"" + SAID + "\". Its 70 towers are out of\n"
        "  Jackpot City and both ServerStorage copies are deleted; never use it (`64_lowpoly.lua` stays as a builder for\n"
        "  one-part towers from some other source). The line below is the hour before.**\n")
open(H, "wb").write(h.replace(OLDH, NEWH + OLDH).encode("utf-8"))

N = os.path.join(HERE, "NOTES.md")
n = open(N, "rb").read().decode("utf-8")
n += ("\n## THE CITY KIT IS OUT AGAIN (2026-11-21 18:30Z)\n"
      "The user, seeing the three stills: \"" + SAID + "\". Under the lock: `64_lowpoly.lua` \"undo\" \"J\"\n"
      "(`Map.MXBuildings.LowPolyJ` gone), `ServerStorage.MXKit.LowPoly` and `ServerStorage.MXKitIntake.Intake_LowPolyCityKit`\n"
      "deleted; 0 parts with the kit's texture left anywhere in the place; Workspace 125,900 parts. The kit is not to be\n"
      "used. What the user has now refused twice: buildings whose textures look wrong. A building source is shown to them\n"
      "in a still BEFORE anything of it is placed in a city.\n")
open(N, "wb").write(n.encode("utf-8"))
print("written", len(d))
