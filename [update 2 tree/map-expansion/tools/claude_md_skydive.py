"""CLAUDE.md + HANDOVER.md + NOTES.md: the parachute and the skydive (2026-11-22 20:47-20:5xZ). Run once."""
import os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
TEXT = (
    "THE PARACHUTE AND THE SKYDIVE ARE IN (CLOUD NINE, PHASE 2) (pushed 2026-11-22 20:47-20:5xZ, window "
    "`instance:c4r-f2c`, one lock take; code by an OPUS subagent from `contracts\\V_parachute_skydive.md` (report "
    "`reports\\V.md`), reviewed line by line and fixed by a second OPUS subagent (`reports\\V_review.md`: SAFE TO PUSH; "
    "the push steps `stage_skydive\\APPLY.md`); NOT published, NOT played). THE USER (11-21): \"add a place where you "
    "can buy a parachute, and then using that parachute have a mission where the player can fly into the sky starting "
    "from a really high altitude, and sky dive from their car\"; asked: \"Jump out, fall on foot\"; on 11-22: \"Yes, plan "
    "it\", then \"keep approving for me dont stop\": EVERY NUMBER AND CHOICE BELOW IS THE SESSION'S OR ITS SUBAGENTS', "
    "TOLD TO THE USER, NOT CHOSEN BY THEM. Scripts (14 pushed; before: `stage_skydive\\pre\\src\\`; Studio = disk 301 / "
    "301): NEW `Shared/SkydiveConfig` (every number), `Shared/Skydive`, `Services/SkydiveService`, "
    "`Controllers/SkydiveController`, `UI/SkydiveHud`; CHANGED (marked `SKYDIVE 2026-11-22` / `SKYDIVE review`) "
    "`Shared/NetDefs`, `Shared/NoticeConfig`, `Services/DataService` (new saved field `profile.skydive = { chute, "
    "dives, best, hint }`), `Services/CharacterService` (EXIT in the air: `canBail` under a pcall), "
    "`Services/MissionService` (the kind \"skydive\"; a talk card that carries a price), "
    "`Controllers/OnFootController`, `Controllers/TalkController`, `UI/TalkPanel`, `UI/Notice`. In the place: "
    "`Map.MXLand.SkyShop` (`31_skyshop.lua`: a 52-part kiosk on the kept lot x 2,046 .. 2,106, z 4,660 .. 4,720, and "
    "10 ring models, 172 parts in all); in `Shared/Missions/Config` (78,481 bytes), `Places` (56,754), `Cast` (25,700) "
    "the blocks `-- MX SKYDIVE` (`66b_quests_skydive.lua`; before: "
    "`backups\\2026-11-21-map-expansion-stage1\\pre_skydive\\`). WHAT IT IS: JETT, jump instructor, stands at (2033, "
    "4690) by the kiosk; his first talk SELLS THE PARACHUTE for $25,000 once (the card shows the price; ACCEPT buys and "
    "starts his quest). With a parachute the game's own EXIT control works IN THE AIR inside the jump zone past the "
    "runway's end (refused in a chase, a race, the tutorial, cuffed, or with a passenger): the player leaves the car "
    "where it is and the car is taken away. FREE FALL (toward 55 studs/s down, steered up to 40 across), then the "
    "PARACHUTE on the JUMP control or by itself at y 90 (80 studs/s forward, sinking 4.5; left / right turn, pull back "
    "brakes), through 10 RINGS east round the rock and north to the landing islet (two in the fall, eight in the "
    "glide, the last over the islet); on the islet the car appears beside the target; the sea or anywhere else = the "
    "game's fade and back in the car at the runway's head, no penalty. The quest LEAP OF FAITH (kind \"skydive\", IN NO "
    "ARC so it does not hold GETAWAY back behind a purchase): 6 rings and the islet, $9,000 then $2,250 a repeat, no "
    "clock (at most about $13,500 an hour). Owners may dive unpaid any time. No new HUD button: a small height "
    "readout while diving, one first-time hint. The camera is never moved. CHECKS: the rules on a fake world "
    "(`checks\\skydive_sim.lua`: 102 passed, 0 failed: buying, every refusal, 30 / 60 / 120 Hz the same path within "
    "0.32 studs, every ring reachable, the islet reachable after missing every ring, put-backs, a second player and a "
    "disconnect); the quest builder's 23 / 0 at apply and 22 / 0 at check in the place; the kiosk builder's checks: "
    "ONE FAIL, known and harmless: \"nothing solid within 120 of any ring\" names ring 10, which stands 35 over the "
    "landing islet by design. OPEN, WORST FIRST (from the review; none fixed): (1) A POLICE CHASE STARTED DURING A "
    "DIVE IS NOT REFUSED: a chased diver who lands in the sea is put back on the runway = a free escape: close before "
    "relying on it; (2) a cheater who passes 6 rings honestly can teleport to the islet and still clear the quest; (3) "
    "the touch JUMP button may be hidden while diving (the canopy still opens by itself); (4) two divers within 4 "
    "studs: the upper one is put back; (5) Despawn during a dive is not refused; (6) about 0.3 s of lag puts a diver "
    "back; (7) `build\\tools\\mission_sim.lua` does not know the kind. A FLAW OF THE PHASE-1 PLAN: the runway is on "
    "the south rim and the islet 2,100 studs north, so the dive is a 3,000-stud glide, not a drop (why the parachute "
    "sinks only 4.5). Undo: `stage_skydive\\APPLY.md` \"Undo\". Nothing seen or played by anyone: the feel of every "
    "part of it, the poses (R15 guessed, R6 none), the kiosk, JETT, the price card, phones.")

P = os.path.join(ROOT, "CLAUDE.md")
d = open(P, "rb").read()
assert b"THE PARACHUTE AND THE SKYDIVE ARE IN" not in d
ANCHOR = b" (The numbers further down this bullet are the first build"
assert d.count(ANCHOR) == 1
d = d.replace(ANCHOR, b" " + TEXT.encode("ascii") + ANCHOR)
open(P, "wb").write(d)

H = os.path.join(HERE, "HANDOVER.md")
h = open(H, "rb").read().decode("utf-8")
OLDH = "- **11-22 ~11:4xZ, THE USER'S STANDING WORD FOR THIS JOB"
assert h.count(OLDH) == 1
open(H, "wb").write(h.replace(OLDH, "- **11-22 20:5xZ: " + TEXT + "**\n" + OLDH).encode("utf-8"))

N = os.path.join(HERE, "NOTES.md")
n = open(N, "rb").read().decode("utf-8")
open(N, "wb").write((n + "\n## THE PARACHUTE AND THE SKYDIVE ARE IN (2026-11-22 20:47-20:5xZ)\n" + TEXT
                     + "\n(The coordinator held the lock from 12:56Z for many hours; a message asking it to release was queued, never "
                     "answered; the lock was free at 20:47Z.)\n").encode("utf-8"))
print("written", len(d))
