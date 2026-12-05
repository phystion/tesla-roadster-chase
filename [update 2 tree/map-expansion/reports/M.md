# Report M: quests for Jackpot City and Coral Key (contract `contracts\M_quests_new_cities.md`)

## STATE (2026-11-21 18:45Z by this PC's `date -u`: FINISHED; kept true through the work)
- **Whole and finished on disk:** `66_quests_mx.lua` (1,188 lines; modes "dry" / "apply" / "undo" / "check" in the ONE
  file, no second check file) and this report. Nothing else in the project was written. No Studio / MCP call, no
  agent. No `src\` file touched (read only). Git: against the brief, ONE read-only `git status --short` on these two
  files slipped into the last listing command (18:46Z); it wrote nothing (both show as untracked).
- **The builder compiles in real Luau** (Lune's `luau.compile`) **and ran end to end offline** on a stand-in for Studio
  (below): dry, apply, check, apply again, undo, in four worlds; 469 of its own checks, 0 failed; after "undo" the three
  scripts are byte for byte the files in `src\`. **That proves its code paths, its text editing and that the generated
  modules load with the game's real `Rules`. It proves nothing about the real place:** every place of every quest is
  read from the place when it runs, and what it finds there (above all: whether Jackpot City's roofs give a chain for
  the roof run) is known only in Studio. See "NOT CHECKED OFFLINE".
- **Three things changed under this job while it ran; the builder follows all three:**
  1. the coordinator's change to the contract (next section);
  2. `src\Shared\Missions\Config.lua` changed again at 18:33Z (the bank session: the `bankjob` row is now made by a loop
     over `BankHeist.Places`): the builder's anchors are not in that part; the offline run used that newest file;
  3. **`layouts\` was swapped to the fourth layout at 18:36-18:39Z and `src\...\Places.lua` got REEF's and KAI's spots
     moved by (-800, 0, -1600) at 18:39Z: Coral Key is moving NOW, by (-800, -1600), not the (-800, -1800) the contract
     named.** So the builder does not trust a number for it: `CORAL_OFFSET = "auto"` (line 45) reads the offset from
     where the ring road's decks stand; a Vector3 written there forces it (the contract's "one line"). The fourth layout's
     Halo Bridge tops out at y 43.8 (was 57): the bridge quest takes whatever the highest stretch is.

### CHANGE TO THE CONTRACT (the coordinator's message, received while reading; it overrides the contract's text)
Another session pushed quests for both cities at 18:09Z: blocks `-- MX QUESTS BEGIN .. END` in `Shared/Missions/Config`,
`Places`, `Cast` with four people (ACE `spot_jackpot_strip` (433, -5923), DICE `spot_jackpot_east` (1021, -5513), REEF
`spot_coral_north`, KAI `spot_coral_east`) and five quests in arcs `jackpot` and `coral` (CHIP RUN deliver $6,000, HOT
STREAK escape $9,000, RIP TIDE deliver $6,000, SHORE LEAVE escape $9,000, ISLAND HOP deliver Coral Key -> Jackpot
$15,000), in `Config.Order` before GETAWAY. (This agent had found the same blocks in `src\` before the message came.)
So, for this builder:
1. Its OWN markers `-- MX QUESTS 2 BEGIN` / `-- MX QUESTS 2 END` (order mark `--[[MX2]] .. --[[/MX2]]`); the existing
   `MX QUESTS` blocks are never touched and count as old text in the "nothing outside my blocks changed" check.
2. No deliver and no plain escape quests (those kinds are taken). The other kinds: a roof run with checkpoint pads over
   Jackpot's roofs, a token run, a ring-road lap / timed run, a quest that uses a stunt bay on the Mesa Road, the sea
   bridges. 2 or 3 per city, each a different kind.
3. No new person shares a name or a spot with ACE, DICE, REEF, KAI. Some quests may go to those four; at most ONE new
   person per city.
4. Rewards $5,000 .. $10,000 each (the five existing total $45,000); the hour's-income figure counts all of them.
5. Order and arcs: added to the existing arcs `jackpot` / `coral` after their quests, still before GETAWAY.

**How each point was met:** (1) lines 154-155; the builder asserts that taking its blocks out gives the old text back
before it writes, and reads the scripts back after. (2) rings, reach, tokens in each city; `verify` fails a row of this
builder's with kind deliver / escape or a `chase` (line 918). (3) LUX and FINN; four of the six quests go to ACE,
DICE, KAI, REEF (one each); `verify` compares names and spots with every person (line 899). (4) $5,400 .. $10,000,
checked (line 919). (5) `AFTER` (line 89): `neonmile` after `hotstreak`, `beachballs` after `islandhop`, each next quest
after the one before; the builder refuses to run if `hotstreak` / `islandhop` are not in Config.

## THE PEOPLE (two new; only they talk, the player has no lines)
| | role | look (every catalog id is one the cast already wears: nothing new to vet) | where |
|---|---|---|---|
| **LUX** (f) | Neon Fitter | head 140710522436831 (VIX's "Fearless"), blonde ponytail 9244095135 (SKYE's), goggles 10748238 (NOVA's), orange zip hoodie 6984765766 (ROSA's), black sweats 6984763785 (ZED's); skin tone 2 on every body part; idle "rthro"; tag colour pink (255, 96, 200) | Jackpot City: the Strip's WEST sidewalk, planned (367, -6440), one block north of ACE (he is on the east one, 500 away) |
| **FINN** (m) | Ferry Captain | head 97709344552035 (MARV's beard), side part 9244021842 (KENJI's), captain's hat 1098283 (IRIS's), striped T-shirt 9119670803 (JUNO's) under a black leather jacket 7192549218 (DEX's), white trousers 7192681239 (MARGO's); skin tone 3; idle "elder"; tag colour blue (96, 170, 255) | Coral Key: the EAST sidewalk of the avenue whose north end runs on over the ring to the Halo Bridge, planned (8274, 6930) + the island's offset = (7474, 5330) after the move; 814 from KAI |

Their exact spot is found in the place (line 295): from the planned point outwards along the sidewalk in steps of 12 (to
60 either way), the first place with a part named `Sidewalk` under the feet, open sky, nothing in a 5 x 6 x 5 box, and a
road deck within 20 studs ahead; feet = that sidewalk's top; facing the street. Neither gets a quest of their own until
the arc reaches them (as MARV, IRIS, KENJI, NOVA): until then their hello names who to see first (LUX: Dice; FINN: Kai).
The maps mark them by themselves: `MissionController` registers `npc_<id>` for every row of `Config.People` (its line
566) and `MinimapPOI.Marks.people` is on. Nothing else is needed (`NpcController` builds every `Config.People` row that
has a Cast row and a spot; the voice comes from Cast `gender`). `district` on a spot is read by no script (grep): the
coordinator's values "JackpotCity" / "CoralKey" are used.

## THE QUESTS (six; arcs `jackpot` and `coral`, each after the one before)
`Config.Order` (before GETAWAY): `... --[[MX]] chiprun, hotstreak, riptide, shoreleave, islandhop --[[/MX]] --[[MX2]]
neonmile, longodds, highwire, beachballs, overthetop, coralloop --[[/MX2]] getaway`.
Arc `jackpot`: CHIP RUN > HOT STREAK > **NEON MILE > LONG ODDS > HIGH WIRE**. Arc `coral`: RIP TIDE > SHORE LEAVE >
ISLAND HOP > **BEACH BALLS > OVER THE TOP > ISLAND RECORD**.

| quest (id) | giver | kind | what the player does | clock | reward |
|---|---|---|---|---|---|
| **NEON MILE** (`neonmile`) | ACE | rings | Ten gates over the Strip's middle line, two in each of its five blocks (z -4,413 .. -7,187), 7 over the road, radius 18, any order: from ACE's table to the nearer end, then the whole Strip. | ~85 s (4,037 studs at 48) | $5,400 |
| **LONG ODDS** (`longodds`) | DICE | reach | Out the Mesa Road to its nearest stunt bay and INTO it: the zone is a 52 x 12 x 40 box over the bay's apron lane 70 along it, before its stunt, so a car on the highway deck does not touch it. | straight distance x 1.15 at 48 | $6,600 |
| **HIGH WIRE** (`highwire`) | LUX | tokens | The roof run: drive up the first building's wall, then roof to roof: a token ("fuse") 3 over each of up to 6 roofs; every roof is a checkpoint pad (`roof = true`, nothing built), a fall fades you back onto the last roof stood on (`padOrder = "last"`: either way round), the jets refill on each landing. | none | $10,000 |
| **BEACH BALLS** (`beachballs`) | KAI | tokens | About 23 beach balls (the tokens' `look = "balloon"`, POP FESTIVAL's drawing hook) in a slalom down the boulevard she stands on: one every 60 studs, 12 either side of the middle line, none at a crossing, through the traffic. | ~55 s | $5,400 |
| **OVER THE TOP** (`overthetop`) | FINN | reach | North up his avenue, straight over the ring road onto the Halo Bridge and up to its highest stretch (a 72 x 14 x 72 box, wall to wall). | ~65-70 s | $6,600 |
| **ISLAND RECORD** (`coralloop`) | REEF | rings | One lap of the ring road ("Coral Loop" on the map): twelve gates mid-way between its junctions (4 north, 2 east, 4 south, 2 west), 7 over the road, radius 20, any order, so either way round. | ~280 s (14,970 + the way on, at 60) | $9,000 |

Each city's three differ in kind and none is a deliver or an escape. The city's hardest pays most (the roof run; the
lap). Clocks are worked out when it runs (`CLOCK`, line 83: way x slack / pace, up to the next 5 s; pace 48 = 40 % of a
stock car's 120 studs/s, the game's own standard in Config's note on OPENING NIGHT; the lap 60 = 50 %).
Lines: 20 convos, 1-2 lines each, 8-13 words, in each person's voice (ACE smooth, DICE loud, KAI sharp, REEF easy, LUX
quick, FINN grumbling about the bridge that ended his ferry); a thanks line names the next quest's person only while
that quest is in (`lead`, line 131). No brand or casino name, no "Tesla", no number that the place decides (the count
of roofs and balls is never said).

**Not 1:1 (what each shares with the nearest existing quest, what is different):**
- NEON MILE / HALO LAP: gates over a road with their own frames. Different: a straight boulevard with lights and
  traffic, run out and back from the middle, not a lap of a raised ring.
- LONG ODDS / SUMMIT RUN: a timed reach. Different: a highway sprint that ends by pulling off into a stunt bay.
- HIGH WIRE / SKYLINE: tokens over checkpoint pads. Different: no built decks at all: the pads are the city's own
  roofs at different heights, found by the reach rules, any order.
- BEACH BALLS / POP FESTIVAL: balloon-look tokens on a clock. Different: a line through moving traffic on a street, not
  a grid on an empty field.
- OVER THE TOP / LOOKOUT: a timed reach. Different: a climb up a sea bridge, the first quest that leaves the island.
- ISLAND RECORD / HALO LAP: a lap through gates. Different: 15,000 studs of six-lane highway among 300 AI cars against
  3,000 of empty ring; twelve gates, either direction.

## REWARDS AND THE HOUR'S INCOME
- First clears: this builder's six **$43,000** (5,400 + 6,600 + 10,000 + 5,400 + 6,600 + 9,000); with the five standing
  quests the two arcs pay **$88,000**. Repeats are `Config.Repeat`'s for all eleven (25 %, once per 600 s per quest; no
  row has its own `cooldown` or `fullRepeat`: checked, line 958): one repeat of everything = **$22,000** ($10,750 of it
  this builder's). Not multiplied by passes or boosts (quest cash never is).
- **An hour of repeating all eleven, at most:**
  - by the cooldown alone (every quest every 10 minutes): 6 x $22,000 = $132,000. Cannot be reached: one round does
    not fit in 10 minutes.
  - by the time a round takes, estimated (a stock car that never fails: quest times about 45 + 90 + 60 + 85 + 150 in
    Jackpot, 35 + 120 + 130 + 45 + 100 + 150 in Coral Key, 11 talks, the ways between people, and the drive back to
    Coral Key after ISLAND HOP ends in Jackpot City): about 23 minutes a round, 2.6 rounds: **about $56,000 an hour**;
    staying in one city: Jackpot's five fit the 10 minutes ($9,250 x 6 = **$55,500**), Coral Key's six do not (about
    14 minutes: $12,750 x 4.2 = $54,000). **So about $55,000 an hour is the ceiling, and the first hour, with the
    first clears, about $120,000 ($88,000 + one and a half repeat rounds).** These durations are estimates from
    distances: nobody has driven them.
- **Against the rest (x1, `ChaseConfig` + `Config.MoneyScale` 1.5):** driving pay $6 a second at a stock car's top
  speed = up to $21,600 an hour; a NORMAL chase pot $6 a second growing to $9 over 20 minutes = about $30,600 more if
  never caught (HARD $22.50 a second: about $115,000 an hour; EXTREME $56, INSANE $118); BANK ROB $25,000 per 30
  minutes = $50,000 an hour. The cash passes multiply all of those but the bank (x2 .. x6) and not the quests. So eleven
  quests on repeat pay about what the bank does, a little more than an hour of NORMAL chasing without a pass, and
  less than half of a HARD chase.

## HOW IT WORKS (what the planning session reads line by line)
- **Everything to tune is in lines 40-150** ("THE NUMBERS"): the offset, each city's numbers, `ROOF`, `BAY`, `BRIDGE`,
  `CLOCK`, `AFTER`, `QUESTS`, `PEOPLE`, `LINES`.
- **Text** (lines 154-225): `strip` takes this builder's blocks and its order mark out; `after` puts a block right after
  an anchor (`Config.People = {`, `Config.Missions = {`, `Config.Hello = {`, `Config.Convos = {`, `\tSpots = {`,
  `\tCourses = {`, `\tZones = {`, `Cast.People = {`); the order mark goes before `"getaway",\n}` (line 809), the way
  City 2's builders do it. Every run starts from the scripts with its own blocks stripped, so "apply" twice gives the
  same text (proven offline).
- **`probe`** (line 209): a throw-away clone of the Missions folder beside the real one, optionally with new sources,
  required and destroyed (City 2's `check()` way). "dry" and "apply" run every check on the NEW sources this way before
  anything is written.
- **The place** (lines 238-300): only vertical rays (`cast`), `roadTop` (the highest part named `Deck` of `Map.Roads`
  with nothing over it for 60 studs), `standAt` / `findSpot` (a person's spot).
- **`reach`** (line 312): loads `[UPDATE TREES/heist/tools/world_reach.lua` through the relay and flies hops in batches
  of 12 with `opts.courses` (its own interface; it builds nothing), reads its text lines: per hop A, B, C passed and
  the FLY left after A. A hop counts when all of `ROOF.need` pass with `ROOF.spare` s left.
- **`plan`** (line 359): the six quests' places; a quest that cannot be placed gets `P.problems[id]` and the reason.
  The roof run (line 503): every model of `Map.MXBuildings.FillJ` with a `C2Rect`; a 3 x 3 ray grid finds a flat (within
  0.75), open pad of 70 % (else 50 %) of the footprint, 26+ across; every ordered pair within 80 studs footprint to
  footprint, at most 45 up or 60 down, is flown (at most 420, nearest first); then the longest chain up to 6 roofs
  starting from the lowest roof that gives one (no higher than 170), found by a depth-first search. Fewer than 4: the
  quest is not placed.
- **`kept` / `build`** (lines 733, 747): the quests that go in and their `after` (the chain closes over one left out; a
  person whose only quest is out is left out too), and the three new sources.
- **`verify`** (line 855): the checks, on whatever modules a probe gives (the new ones before writing; the pushed ones
  in "check").
- **Modes** (from line 1071): "apply" refuses and writes nothing when a quest was not placed or a check failed (unless
  `opts.skip` names the quest or `opts.force = true`); it writes the three scripts with
  `ScriptEditorService:UpdateSourceAsync` between two waypoints, reads them back, and keeps a fingerprint (length +
  Adler-32) of each script's text OUTSIDE its blocks as attributes of `ServerStorage.MXRemoved.Quests2` (the only thing
  it makes in the place; "undo" deletes it; "dry" and "check" make nothing but the clone that lives for the call).

## HOW TO RUN AND CHECK IT
Runner as for every builder of this folder (the relay on 58761 up, the lock taken for "apply" / "undo", no play test
running; any region: it reads no layout):
```
_G.MX_MAIN = true
local C = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/common.lua", true))()
return C.run("66_quests_mx.lua", "dry")            -- then "apply"; later "check"; "undo"
-- return C.run("66_quests_mx.lua", "apply", { skip = { highwire = true } })
```
The roof run flies up to 420 hops x 3 (thousands of rays each): the MCP's waiter may give up after ~30 s while it goes
on. Poll `_G.MX_Quests2` (`stage`, `done`, `total`, `finished`, `report` = the whole text it would have returned).
1. **"dry"**: read the head lines (the offset found; where LUX and FINN stand and whether they were moved along the
   sidewalk; which stunt bay, and whether it is ON THE MESA ROAD; how many roofs, hops flown and passed, the chain's
   length; which bridge deck), then world_reach's own lines for the chain's hops, then "n checks, 0 failed" and one line
   per quest with its pay, its repeat, its clock and the pace that clock asks (straight lines; a check fails over 65 %
   of 120 studs/s).
2. **"apply"**, then read the three scripts back to `src\` (`tools\receiver.py`), `pack.py`, `verify_all`.
3. **"check"** any time later (after a city is rebuilt, moved, restyled): the same checks on the pushed modules against
   the place as it then stands, and whether the text outside the blocks still has the fingerprint of the last apply.
   A change there by another session shows as "CHANGED" (information: it may be that session's proper edit).
4. **The checks, by the contract's list:** every new person on a `Sidewalk` part by a ray, under open sky, nothing in
   their box, a road deck within 20 studs ahead, feet at the sidewalk's top, 40+ from every other person (lines
   874-901); every gate and ball over a road deck within its reach of a car's centre, every zone's bottom on a road or
   an apron (lines 1001-1035); every roof pad found by the server's own ray (3 over its centre, 6 down:
   `MissionService.roofPartsFor`), under open sky, its token over it, every hop passing world_reach A / B / C (lines
   973-999); rewards, repeats, cooldown and deadline read back through `Rules.payout` / `cooldownLeft` / `deadline`
   from the pushed Config (lines 954-959); the arcs: locked before, open after, the ping after the quest before goes to it,
   every arc complete with every mission cleared; what `mission_sim` and City 2's check ask of a row (next point).
5. **`mission_sim`** (`build\tools\mission_sim.lua`): it runs the real MissionService on a FAKE world with its own
   fake `Places`, so of these rows it reads only `Config`. What it asserts of a row, all repeated in `verify` (lines
   903-939): an icon starting `m_`, reward at most 20,000, every convo key present, a hello for every person, no
   "Tesla", no arrive / thanks line with "again", "come back" or "talk to me"; plus City 2's own check's rules (1-4
   lines a convo, 4-16 words a line, known emotes, only "npc" speaks). To run it on the rows: after the read-back and
   `pack.py`, in an IDLE Studio (never the main place: it asserts that),
   `return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/mission_sim.lua", true))()()`.
   **Its section 16 still hard-codes the story as it was on 11-06 (14 missions in one chain, $25,700): those lines
   fail on today's Config with or without this block. Run it once before "apply" (or on `src\` as it is) and once
   after, and compare the two outputs: the same lines must fail.** Not run by this agent (it needs Studio).
6. **Undo:** "undo" (the `MX QUESTS` blocks stay). A profile that cleared one of the six keeps `missions.done.<id>`,
   harmless. **Order matters with the coordinator's block: its undo ("push `stage_mxquests` back") must come AFTER
   this builder's "undo"** (those files have no `MX QUESTS 2` blocks: pushing them first would also remove these rows,
   and pushing only its three files while these rows stand would leave `after = "hotstreak"` pointing at nothing).
   And the coordinator's `mx_quests.py` works on `src\`: read back first.

## NOT CHECKED OFFLINE (each needs Studio; lines are `66_quests_mx.lua`)
What WAS run offline: the builder itself, unchanged, in Lune 0.10.5 on a stand-in (scratch folder, outside the
project: `...\scratchpad\mq\harness.luau`): fake instances, vertical rays over boxes, the REAL `Config`, `Places`,
`Cast`, `Rules`, `Reveal`, `BankHeist` from `src\` (18:40Z), a stand-in `world_reach` that answers in the real one's
line format. Worlds: the island moved (as `src\` now has it), the island as first built, no stunt bay, no buildings.
Results: 469 checks / 0 failed with all six; "apply" refused with nothing written when a quest had no place; with
`opts.skip` the chain closed over it (`neonmile -> highwire`); a second "apply" gave the same three texts; "undo" gave
the original files back; the applied sources compile.
1. **Whether the roof run exists at all (lines 503-627).** Jackpot's "strip" style builds mostly towers 110-400 tall
   with 14-32 studs between neighbours: a chain needs neighbours within 45 up / 60 down whose hops pass A, B and C.
   If "dry" says the longest chain is under 4: loosen `ROOF` (line 66: `need = { "A" }` alone, `least = 3`,
   `gapMax`, `riseMax`), or give the quest `fullJets` (a one-word addition to its row in `QUESTS`: BALLOON STAIR's
   answer to long hops; world_reach still flies a stock meter), or `skip` it. **This is the one quest that may not
   come out.**
2. **A FillJ roof as a pad** (lines 510-535): `C2Rect` read as "cx,cz,ux,uz,hw,hd" with the depth axis (-uz, ux)
   (`57_fill.lua:324`, `263`); the roof's top by rays against the model alone; "nothing over it" by a ray against
   everything. The pack buildings have stepped roofs and open ground floors (`92_solid_check`'s finding): a stepped
   one is simply not a candidate. Not checked: that the top part found is one the car can stand on everywhere within
   the pad (9 rays), and props on a roof between the rays.
3. **The first roof is driven up by its wall** (no check): rests on every FillJ building carrying RideWall with faces
   (CLAUDE.md: "`80_ridewalls.lua` knows both folders"). The start roof is the lowest that gives a chain, at most 170
   up (`ROOF.firstMax`). If walls there cannot be ridden the quest cannot start: look at one in play.
4. **world_reach in the main place** (line 312-346): it has no place guard and only reads, but it clones four modules
   into ServerStorage for the length of each call (its own `fresh`), and it needs `Shared.DriveConfig`,
   `Shared.AChassis.Tune`, `Shared.Config.stats`. Its output is parsed by three patterns (lines 330, 335, 339) written
   from its source (`world_reach.lua:473-478`, `:431`): if a line's shape differs, every hop reads as failed (safe:
   the quest is refused, never wrongly accepted).
5. **The stunt bay** (lines 447-500): `61_stuntbays.lua` picks its bays at random stretches when it runs, and contract
   N may rebuild them: the builder takes the bay nearest DICE among those within 150 of the Mesa Road's line, else
   the nearest of any road within 9,000 (and says "NOT ON THE MESA ROAD": DICE's lines name that road: then change
   lines 132-133 or skip). It reads the biggest part named `Apron` of each child of `Map.MXLand.StuntBays*`: its
   LookVector as the line of travel, its start at local +Z (`61_stuntbays.lua:240`). If no bay stands: not placed.
   After a rebuild of the bays: "apply" again.
6. **The people's spots** (lines 278-306): sidewalk parts are named `Sidewalk` (`50_sidewalks.lua:25`), road surfaces
   `Deck` (`..\city2\40_roads.lua:163`); kerb palms stand on the sidewalks (`57_fill.lua:214`), which is why the spot
   is searched. Not checked: props another builder adds later (run "check" again).
7. **The offset "auto"** (lines 364-391): the smallest x and z of `Map.Roads.*.CRing`'s decks + 33 against the first
   box (5,500 / 6,400), rounded to a stud. Expected: (-800, -1600) once the island's roads are laid again, (0, 0)
   before. **While the island is half rebuilt (no ring road) the Coral Key quests find no road and are not placed:
   run this builder after Coral Key's `40_roads`, `50_sidewalks` and (for the look of it) `57_fill`.** REEF's and
   KAI's spots are the coordinator's and already at the moved place in `src\`.
8. **The bridge** (lines 663-697): the decks 30+ up in road folders named `*HaloBridge*`, the highest stretch (within
   1.5), the piece nearest FINN. Fourth layout: top y 43.8 about 2,150 along from the island end. Not checked: that
   a car coming up FINN's avenue can cross the ring road straight onto the bridge (the link's mouth inside and the
   bridge's outside are at the same x by the layout; a median or a nose barrier would force the exit lanes).
9. **Gates and balls on real roads** (lines 421-444, 630-660, 700-728): each is refused unless a `Deck` is under it
   with nothing over it; a ball under a lamp's head is left out and counted. Not checked: the look of a hoop 7 over
   a road with its lower part under the surface (HALO LAP's are the same), AI traffic through the balls, the
   Strip's lights against the 85 s.
10. **`probe` sets a clone's `Source`** (lines 214-215): by the property (plugin level), else through
    ScriptEditorService; then `require`s clones parented in `ReplicatedStorage.Shared` (as City 2's check does).
    Offline this is a stand-in.
11. **Nothing was played:** the people's looks, every clock at real driving speed, the fall fades on real roofs, the
    balloon look on the boulevard, the bridge climb, the lap among traffic.

## DECISIONS FOR THE PLANNING SESSION
1. **THE BOSS's GETAWAY is held back further.** The arcs `jackpot` and `coral` grow from 2 and 3 quests to 5 and 6; a
   player who never beat him must now also clear these six (the roof run among them) before he appears; players who
   beat him keep him (`Rules.unlocked`). The coordinator already told the user this for its five. There is no way
   round it inside the rules (every arc counts, and a quest outside every arc would need `Rules` changed). So: accept
   it, or `skip` the roof run until it has been played.
2. **A linear chain, as every existing arc.** Coral Key's next quest after ISLAND HOP (which ends in Jackpot City) is
   BEACH BALLS back on the island. To keep players on the island instead: `AFTER.coral = "shoreleave"` (line 89): then
   KAI offers ISLAND HOP first and BEACH BALLS after it anyway (she gives both; `Config.Order`), so the real
   alternative is to give BEACH BALLS to REEF. Left as the coordinator's message says: after their quests.
3. **LUX and FINN have no quest until four / five quests in.** That is how the chain works for MARV, IRIS, NOVA; with
   `opts.skip` nothing changes that. Say if they should be dropped (give HIGH WIRE to ACE: `giver = "ace"`, key and
   lines to rename) or get the first of this round.
4. **The clocks are formulas, not played times.** One table (line 83).
5. **`mission_sim`'s stale section 16** is not this job's file: said here so its failures are not read as this
   block's.
6. **ISLAND HOP's line "about 16,000 studs"** in the coordinator's block is shorter now that the island moved (not
   this builder's row).

## FOR NEON HARBOR AND SUMMIT CITY LATER (what this builder needs)
The engine is city-blind: `QUESTS` rows + per-quest `guard(...)` blocks in `plan`. For a new city:
1. **An arc to hang on** (`AFTER.<arc> = nil` starts a new arc open from the start) and a giver: a new `PEOPLE` row
   (Cast text from pieces the cast wears) with a planned sidewalk point, its `along` and `toward` (as `JACKPOT.lux`).
2. **Its numbers in a table like `JACKPOT` / `CORALKEY`**, and for a city that may move its own offset read from its
   ring road (`CRing` -> `WRing` / `ERing`; the "auto" block takes the folder name and the first box).
3. **Gates on a road:** copy `coralloop`'s block with the ring's box and gate places mid-way between junctions
   (Neon Harbor's ring box x -15,300 .. -10,900; Summit City's x 15,000 .. 19,600, z -1,700 .. 2,100: report L).
   **Summit City's roads climb** (ring south side 6 %, streets to 12 %): `roadTop` already reads each gate's own
   height; a zone on a slope needs its frame tilted (today's zones are level: `lookText` with a flat direction).
4. **A roof run:** `ROOF.folder = "Fill<tag>"` of that city (the same C2Rect); nothing else.
5. **A bridge quest:** `BRIDGE.name` = that city's bridge folder (the Westway's / Eastway's sea bridge: their chain
   names in `layouts\west.lua` / `east.lua`).
6. **Roads named `Deck`, sidewalks named `Sidewalk`**: true for every road this job's kit lays. The west's diagonal
   avenue has no sidewalks and skew joints: put nobody and no gate on it.
7. **New quest ids, convo keys and people ids must be new** (the builder asserts none stands outside its blocks). A
   second run of the same file for two more cities needs its markers changed (`MX QUESTS 3`) or, simpler, the new
   cities' rows added to THIS file's tables so one block holds them all ("apply" replaces the block).
8. Kinds still unused by any new city: `talk`. Kinds taken per city are in `verify` (one of each of this builder's
   per arc).
