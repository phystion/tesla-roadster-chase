"""CLAUDE.md + HANDOVER.md additions (bytes, CRLF kept in CLAUDE.md): the user's city kit of 2026-11-21 18:2xZ.
Run once; it refuses a file that already has the addition."""
import os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
P = os.path.join(ROOT, "CLAUDE.md")
d = open(P, "rb").read()
MARK = b"THE USER'S CITY KIT (18:23-18:3xZ"
assert MARK not in d, "already added"
OLD = b"103067503889697 (paid) could not be loaded."
assert d.count(OLD) == 1, "paid line"
d = d.replace(OLD, b"103067503889697 (paid) could not be loaded at 17:5xZ (it loads since 18:23Z: see THE USER'S CITY KIT below).")
ANCHOR = b" (The numbers further down this bullet are the first build"
assert d.count(ANCHOR) == 1, "anchor"
ADD = (b" " + MARK + b", under the lock; record: NOTES.md \"THE USER'S CITY KIT LOADS NOW\"; the user: \"use assets "
       b"in \\\"103067503889697\\\"\", \"you used referenced low poly kit too?\"): Creator Store 103067503889697 "
       b"\"Massive Low Poly City Kit\" is in `ServerStorage.MXKitIntake.Intake_LowPolyCityKit` (9,359 instances, 0 "
       b"scripts; a city-builder's tiles, each building ONE MeshPart with box collision; its mesh names read like a "
       b"commercial pack re-uploaded: licence not confirmed, told the user). ITS TEXTURE MAPPING IS WRONG ON MANY "
       b"PIECES (rainbow bands: all houses, shops and the mall; on the towers mostly at roof edges). "
       b"`64_lowpoly.lua` (dry / apply / undo, arg = a grid's tag) stands its 97 tower / block prototypes "
       b"(`ServerStorage.MXKit.LowPoly`) scaled x8 .. x14 on a grid's empty spots: `Map.MXBuildings.LowPolyJ` = 70 "
       b"towers in Jackpot City, 70 parts, 0 overlaps; not RideWall. Whether they stay textured, go flat-coloured "
       b"or come out is the user's call (stills `stills\\jackpot_with_lowpoly_towers.jpg`, "
       b"`stills\\lowpoly_kit_contact_sheet_1.jpg`). Workspace 125,970 parts.")
d = d.replace(ANCHOR, ADD + ANCHOR)
open(P, "wb").write(d)

H = os.path.join(HERE, "HANDOVER.md")
h = open(H, "rb").read().decode("utf-8")
OLDH = "- **Subagents: Fable at HIGH effort, never Opus.** Four are running since 18:2xZ"
assert h.count(OLDH) == 1, "handover anchor"
NEWH = ("- **18:3xZ: the user's paid city kit (103067503889697) loads now: 70 of its one-part towers stand in Jackpot City\n"
        "  (`64_lowpoly.lua`, `Map.MXBuildings.LowPolyJ`); many kit pieces have rainbow bands from its own texture mapping:\n"
        "  keep / flat colours / remove is the user's call (NOTES.md's last section). The coordinator pushed five quests\n"
        "  for Jackpot City and Coral Key at 18:09Z (blocks `MX QUESTS`; people ACE, DICE, REEF, KAI): contract M's agent\n"
        "  was told to use `MX QUESTS 2` and other quest kinds; those four spots must be measured again when Coral Key moves.**\n")
open(H, "wb").write(h.replace(OLDH, NEWH + OLDH).encode("utf-8"))
print("written", len(d))
