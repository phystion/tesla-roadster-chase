# S4 phase 1: Halo City's bank and two shops on the Double Helix's lots. DESIGN NOTE (2026-11-24, files only)

Picture: **`reports\S4_plan.png`** (3000 x 2330, drawn to scale from the tools' own data by `tools\s4_data\s4_plan.py`).
Nothing is built, staged or pushed: no Studio, no `src\`, no builder. **(U) = the user's. (P) = the planning session's
(the contract). Every other name, number, floor and choice is the S4 agent's proposal.** All numbers come from the tools
in `tools\s4_data\` (section 9); every one can be run again.

## 0. In short: the recommended plan, listed
1. **HALO CITY BANK, course "THE DOUBLE HELIX"**: the district's idea in the hall. Its two boulevards wind round each
   other and trade places at four bridges; here the first three crossings are PAIRS that trade places: THE STRANDS
   (two bars at one place, one rising as the other sinks: walk under as they cross over your head), THE OVERPASS (two low
   bars sliding past each other at 1.0 and 1.9: one hop as they cross), THE SPINDLE (an upright beam and a lifting bar at
   one place). Then a gate, and lane 3's four single lasers. 11 lasers, the standing banks' own form: **no new server rule.** By the
   banks' own measure (heist_check's walker): **12.79 s** door to item (the five: 12.59 .. 12.88), tightest way through
   **0.900 s** (the five: 0.775 .. 1.700); **46 of 46** of a new bank's checks pass. Item: the CORE. Clerk: "helix".
2. **The building**: the standing bank inside, part for part, so the course, walker and checks hold; outside a leaner
   "halo shell" (glass curtain and fins over the kit's ground storey, a ring on the roof): **about 167 parts against 324**.
3. **ROBOT WORKS: THE CLEAN ROOM** (a room inside the room, a corridor all round it) and **BALLOON OUTFITTER: THE BASKET
   FIELD** (low baskets he sees over, but every basket ends his straight charge). N 8 each. Today's rules (S2's takes, S3's
   charge): careful thief all 8 in **27.7 s / 34.2 s**, quickest **12.6 / 11.9 s**, careless caught **3 / 2 of 8**.
   About **71 / 67 parts**, 3 lamps each.
4. **Shop 2 moves** from its Z5 lot (x 11,800, at the edge of the core's over-cap light zone) **into HALO GREEN's south
   half (12230, -4479)**, across Aero East from the bank, THE RING between the two shops. Its Z5 lot stays the paved
   square it is.
5. **The lights**: all three lots are within 1,024 of all 13 grid points at or over 165 today (not shop 2 alone). So the
   three places' ROOM LAMPS are drawn by each client only near the place (the bank's within 170, as its beams and alarm
   lamp are; a shop's within 300): **0 server lights added, 0 street lamps out, the light rule kept at every point.**
6. **The part diet**: 6 of the 37 kit buildings to the kit's own detail cap (-443) and what stands on the three lots goes
   with each build (-28). **The worst point: 12,561 today -> 12,395 after** (the cap 12,500); every grid point under
   12,400. No sidewalk, street lamp or catalogue building is touched.
7. **The farmer**: the best farmer (banks and stores) **$254,500 -> $264,000 an hour (+3.7 %)**; banks only $205,000 ->
   $250,000 (+22 %: any sixth bank fills the bank farmer's idle wait); stores +0.8 %. **Halo City only: $112,000**: the
   short drive buys nothing. Nothing to move or retime.
8. **To decide (the user)**: shop 2 into HALO GREEN (else plan B: its own 3 lamps + 3 street lamps out at Aero East's
   west end); client-drawn room lamps (else plan C: 14 street lamps out round the green); the halo shell (else plan D:
   9 kit buildings capped); the asset wishes of section 2.4.

## 1. HALO CITY BANK: "THE DOUBLE HELIX"

### 1.1 The course, as data in the standing banks' form (a row of `Shared/BankHeist.Places`)
The row: `id = "halo"`, `kind = "bank"`, `name = "HALO CITY BANK"` (Z5's), `path = { "Map", "Banks", "halo", "Bank",
"Heist", "Origin" }`, `clerk = true`, `clerkLook = "helix"`, `item = { kind = "core" }`, `mark = Vector3.new(12192, 2.3,
-4594)` (frame x (0, 0, -10), as every bank's), and its own `Lasers` on the shared hall (Lanes, Hall, Bounds, Start,
Diamond, PostTop: the shared tables). Filled in by `BankHeist.add` as for every row: `mission = "bankjob_halo"`,
`readyAttr = "BankReadyAt_halo"`: **all new ids; nothing of a standing place is renamed.** The quest row is made by
`Missions/Config`'s ROBBERY PLACES loop by itself.

| # | lane | kind | numbers | name (mine) |
|---|---|---|---|---|
| 1 | 1 (north) | rise | d 41.0, y 3 .. 11, period 7.0, phase 0 | THE STRANDS |
| 2 | 1 | rise | d 42.0, y 3 .. 11, period 7.0, phase 0.5 | THE STRANDS |
| 3 | 1 | sweep | d 46 .. 54, y 1.0, period 3.2, phase 0 | THE OVERPASS |
| 4 | 1 | sweep | d 46 .. 54, y 1.9, period 3.2, phase 0.5 | THE OVERPASS |
| 5 | 2 (south) | post | d 52, period 5.0, phase 0 | THE SPINDLE |
| 6 | 2 | rise | d 52, y 3 .. 11, period 5.0, phase 0.25 | THE SPINDLE |
| 7 | 2 | blink | d 45, ys 1.2 / 3.4 / 5.6, on 1.6, off 1.4 | THE RUNG |
| 8 | 3 (north, the last stretch) | post | d 42.5, period 4.0 (5.5 studs/s) | THE ORBIT |
| 9 | 3 | blink | d 46.5, on 1.4, off 1.6, phase 0.3 | THE RING |
| 10 | 3 | rise | d 50.5, y 1 .. 11, period 4.5 | THE LIFT |
| 11 | 3 | sweep | d 54 .. 57, y 1.2, period 3.0, phase 0.5 | THE SCANNER |

How each pair plays: **THE STRANDS**: the two bars' heights always add up to 14 (3 + 11), so one is low while the other
is high; both clear a standing head (5.42) only round the moment they cross at 7: walk under then (twice a turn, 1.3 s).
**THE OVERPASS**: two low bars sliding toward each other and apart over 8 studs, one 0.9 over the other (so their wall
housings pass each other without touching): hop as they cross (a single hop clears both). **THE SPINDLE**: an upright
beam crossing the lane while a bar lifts and drops at the same place, a quarter turn apart: go when the bar is up and the
beam has left the middle. The pairs are the district's: two strands that take turns being over and under.

**Server: no new rule.** The laser course is judged by each player's own client (`BankHeistController`: a touched beam
puts you back at the lobby door; nothing is paid for it); the server checks only the take (reach, `MinRun` 4 s from the
lobby, the wait) and the getaway, as for every bank (`BankHeistService` header). The five laser kinds and their
`BankHeist.beams` / `touched` maths are unchanged.

### 1.2 How hard, beside the others (heist_check's walker, the measure the bank reports use)
`tools\s4_data\s4_bank_check.luau` loads the walker block from `backups\2026-11-20-garage-bank\tools\walker_offline.luau`
itself (no copy) and runs it on a scratch copy of today's `src\Shared\BankHeist.lua` with the halo row
(`tools\s4_data\BankHeist_s4.lua`; src is never touched), then holds the row to every rule `v10_offline.luau` section 4
held the Neon and Summit banks to.

| bank | lasers | door to item: mean (least .. most) | waiting: mean (most) | tightest way through, offered / taken |
|---|---|---|---|---|
| Downtown (one of everything) | 11 | 12.74 (9.42 .. 16.22) | 5.39 (8.87) | 0.775 / 0.775 |
| Jackpot, THE CASINO FLOOR | 11 | 12.88 (10.60 .. 15.20) | 5.52 (7.85) | 0.925 / 0.925 |
| Coral, THE TIDE | 12 | 12.59 (9.66 .. 15.94) | 5.24 (8.59) | 1.700 / 1.700 |
| Neon, RUSH HOUR | 11 | 12.70 (8.98 .. 17.18) | 5.35 (9.82) | 1.075 / 1.075 |
| Summit, THE LIFT LINE | 11 | 12.80 (7.71 .. 15.97) | 5.45 (8.61) | 1.475 / 1.475 |
| **HALO CITY, THE DOUBLE HELIX** | **11** | **12.79 (7.72 .. 18.61)** | **5.44 (11.26)** | **0.900 / 0.875 (the overpass)** |

The crossings (way through, share open): the strands 1.325 s (36 % of 7.0 s), the overpass 0.900 (55 % of 3.2, jumped),
the spindle 1.450 (57 % of 5.0), the rung 1.275 (42 % of 3.0), the orbit 1.600 (80 % of 4.0), the ring 1.475 (49 % of 3.0),
the lift 2.400 (53 % of 4.5), the scanner always (jumped). **46 checks, 0 failed**: 10 .. 12 own lasers on the shared
hall, MinRun 4, a way through each laser (0.45 s+), lobby and vault untouched, Downtown's 11 rest spots never hit, every
housing backed by a wall, **no two housings ever share a volume** (new, for the pairs), 3.0 to stand beside both hall
doors, the vault room door's leaf 0.5 from every beam, the last stretch = 4 lasers (post, blink, rise, sweep: an order
no bank has), each 1.2 s+ through, posts 7 studs/s or slower, 1.4 studs to stand between, the walker inside the span,
stuck 0, replay hits 0. Its worst case (18.6 s) is the longest of the six: an unlucky start time meets the overpass's wait.

### 1.3 Not 1:1
Nearest: Neon's CROSSWALK (two upright beams at one place, half a turn apart) and Coral's TIDE (rising bars in a swell).
Different: no bank has two BARS at one place moving against each other (the way through is the moment they cross, not
the top of a lift), two low bars sliding past each other at two heights, or a beam and a bar together at one place; the
last stretch's order (post, blink, rise, sweep) is its own; the CORE, the clerk and the outside are their own.

### 1.4 The building on the 50 x 80 lot
- **Where (the lot's own attributes):** frame (12192, 2.3, -4584) = the front's middle on Aero East's north sidewalk's
  inner edge, front SOUTH (+Z), +u east: `frameOf(V3(12192, B.floor, -4584), V3(0, 0, 1))`. Its footprint fills the lot:
  u +-22.95 (+-24.65 upstairs), d 0.15 .. 79.15 against the lot's u +-25, d 0 .. 80. The door (the kit's glass door) at
  d 11 .. 12.5, the lobby d 12.5 .. 34, the hall d 35 .. 62, **the vault d 63 .. 74 at the back (north)**, the CORE on
  its podium at (-8, 68.5); **the getaway starts** the moment the carrier leaves the Bounds (d < 3.2): on the porch's
  front edge, onto Aero East's north sidewalk. As every bank: 5:00, $25,000 (U), every 30 minutes (U), the police ladder
  with EXTREME's own police from 3:00 (B2).
- **The style `halo`** (a `B.styles` row, colour and text only, as the others): stone (196, 200, 208) Marble; walls
  (52, 58, 68) Concrete; roof (40, 44, 52); the vault wheel cyan metal (70, 200, 230); window glass (30, 70, 96); sign plate
  (16, 20, 28) with "BANK" in cyan (110, 230, 255), font Sarpanch (in Roblox's Enum, checked); floor (176, 182, 192);
  the kit's ground-storey panels (60, 66, 80); vault door steel (196, 206, 220) / dark (56, 64, 80) / gun (30, 34, 42);
  the hall's tone the same as every bank's (fairness: the beams read the same).
- **THE HALO SHELL (a new row field `shell = "halo"`; mine): leaner, and Halo City's own.** Kept, part for part: the
  body (walls to 45, ceiling, roof, floors), the whole inside (lobby, vault door, lane walls, vault, both glass doors,
  desk, podium, cash sign, frame part), the steps, porch, cheeks, the stone face with the door, sign and two windows, and
  the kit's GROUND storey ring (about 49 parts). Not laid: the kit's two upper rings (about 160 parts by
  `78_citykit.lua`'s piece counts), its cornice ring (about 14) and the classical front's columns, beam, returns,
  cornice, pediment and medallion (19). Laid instead (plain parts, no Neon): a glass curtain over the upper storeys
  (4 panes), 16 fins, 4 storey bands, 4 parapet caps, a canopy over the porch on two slim piers (3), and **THE HALO: one
  ring lying over the roof (the builder's own `ring()`: one union part) on four masts (5)**, in the city's cyan.
  **About 167 parts** (324 - 160 - 14 - 19 + 36; the kit's real counts are 231 + 4 measured against my 223: the builder
  counts). The front elevation is in the picture (B).
- **The item: the CORE** (`ITEMS.core`, made by `rigid` as every new bank's): a gold capsule standing on a dark foot, a
  cyan band round its middle and a thinner magenta one above (the helix's two colours): body (cylinder 1.5 x 0.66), two
  ball ends, two bands, the foot = 6 parts at size 1.5 (the cap: 8); its PointLight cyan, range 10, brightness 1.6 (the
  diamond's 12 / 2 is the most alarm_check allows); turns 0.5 rad/s, bobs 0.08. No part glows by material.
- **The clerk: `helix`** (a `BankClerk.Looks` row; IntroCast's free lists only, none worn by another clerk): "Man Face"
  10725826963 (every look keeps it: the bubble's mouth corner), "Lavender Updo" 451220849, "Purple and Teal Top"
  4047886060 (the helix's magenta and cyan), "Black Jeans with Sneakers" 382538503, skin IntroCast.Skin[6] (96, 64, 46).
  clerk_check must measure the updo against the chair's back (long hair hung into it before). Every short hair of the
  list is worn by another clerk; if the updo fails, he shares one (Summit's "Cool Side Shave") and stays his own by the
  top, the trousers and the skin.
- **Its badge**: stores' badges come from their `BankHeist.Places` rows by themselves (`UI/MinimapPOI` line 211), **a
  bank's does not**: one row `BankHalo` in `MinimapPOI.PLACES` exactly as `BankNeon` / `BankSummit` (at = the mark,
  ready = "BankReadyAt_halo", mission = "bankjob_halo") and the same edit in the stored copy
  `ServerStorage.MT2Assets.MapOriginals.MinimapPOI` (an `edits.json`, as v10's). (The contract's note that a bank's
  badge comes by itself is true of stores only.)
- **Lights: the same 8 room lamps** (B.lamps: lobby 2, desk 1, lanes 3, vault 2), but **drawn by the client** (section
  4.4): the row carries `clientLamps = true`; the builder lays none; `BankHeistController` makes the same 8 SpotLights
  (B.lamps' numbers, held once in `BankHeist`) when it draws this place, which it does only within `BankHeist.Near` 170.
  The inside cannot be seen from outside (the kit's ground-floor glass is opaque, S1's measure), so no one farther away
  can tell. Same light inside, so the course reads the same.

## 2. The two shops

### 2.1 Kinds kept (Z5's names), each its own floor
| | ROBOT WORKS (halo1) | BALLOON OUTFITTER (halo2) |
|---|---|---|
| fits Halo City | its robots and labs | its balloons |
| lot, frame | Z5's shop-1 lot: frame (12384, 1.1, -4504), front NORTH onto Aero East | **moved**: (12230, 1.1, -4504) in HALO GREEN's south half, front NORTH (section 2.5) |
| room | 41 x 38 (U 20.5, D 42), front M (W D W) | 41 x 38, front R (W P D P) |
| floor | **THE CLEAN ROOM**: four shelf walls facing in make a room inside the room (17.9 x 11.2), a doorway at two opposite corners (5.3 wide); a corridor 4.6 .. 4.8 wide runs all round it between it and the wall shelves; the counter and a low bench at the front | **THE BASKET FIELD**: six low balloon baskets (3.7 tall) in two rows of three fill the middle; gear racks (tall) line both side walls and the back; the counter at the front |
| N, holds | 8: 3 inside the clean room, 4 on the wall shelves, the till; first hold 2.25 s, then 0 | 8: 3 on basket tops, 4 on the racks, the till; first 2.25 s, then 0 |
| his round | the ring corridor, a look into each doorway (0.8 s): 21.2 s, 103 studs, 2.31 off every block | round the field, a look up the field and one across it: 21.1 s, 106 studs, 1.86 off |
| what it plays like | hide in the clean room between his looks; the corridor is where you dodge him | he sees you anywhere in the field, but every basket ends his straight charge |
| parts, lamps | about 71 (22 prop parts + 9 boxes + 7 spines + a 33-part M shell), 3 | about 67 (17 + 10 + 3 + a 37-part R shell), 3 |

Floor data in S1's own form: `tools\s4_data\s4_shops.py` (`s1_floors.Shop` rows: blocks from the props' own boxes, items
on the shelves' open sides, `wp` waypoints with looks; `s1_fit`'s rules held: blocks inside the room, none overlapping,
props inside their blocks, the round 1.75+ off everything, the door free, every item takeable, every lamp's cone inside
the walls; every standing cell lit at some moment, no cell unreachable).

### 2.2 Proven with the standing models under today's rules
`s4_shops.py` imports S1's `s1_sim`, S2's `s2_pace` (the takes: first hold 0.75 x 24 / N, later takes 0.21 s) and S3's
`s3_pace` (the straight charge) unchanged and runs them on the two floors. Today's nine are from S2 / S3.

| | careful: all N, out | quickest | careless caught (charge) | a charge lands | dodged at once / 0.25 s late | lines end: block / wall / door / 39 | back on his round |
|---|---|---|---|---|---|---|---|
| the nine today | 15.7 .. 26.8 s | 9.0 .. 16.6 s | 13 of 72 (0 .. 4 a shop) | 75 .. 94 % | 31 .. 78 % / 18 .. 51 % | | 2.1 .. 11.3 s |
| **ROBOT WORKS** | **27.7 s** (18.4 .. 37.0) | **12.6 s** | **3 of 8** | 87 % of 5,726 spots | 56 % / 35 % | 4,428 / 1,227 / 71 / 0 | 6.5 s |
| **BALLOON OUTFITTER** | **34.2 s** (25.0 .. 43.5) | **11.9 s** | **2 of 8** | **67 %** of 6,800 spots | 44 % / 27 % | 4,790 / 1,943 / 67 / 0 | 3.5 s |

Careful thieves: a way unseen from all 8 starts in both (0 with no way). Careless thieves under S3's charge: robots 3
caught, 5 out with 1 .. 8; balloons 2 caught, 6 out with 3 .. 6 (the baskets end most lines: 67 % land, the lowest of
all eleven). Under the old chase both were 4 of 8. Both are slower than the nine for a careful thief (the clean room's
corridor is long; the field is open), and no quicker for the best thief than the five quickest (section 3).

### 2.3 Props: vetted ones by name (`ServerStorage.ToolboxProps.StoreIntake`, S1's `PROPS` table, no new entry)
ROBOT WORKS: `Shelf` x 20 modules at x1.3 (the clean room's walls 3 + 3 + 1 + 1, the side walls 3 + 3, the back 6),
`Desk02` x 2 at x0.6 (the counter with its till; the front bench): 22 parts. BALLOON OUTFITTER: `Shelf` x 10 (racks
3 + 3, back 4), `Desk02` x 7 at x0.6 (six basket stand-ins turned along d; the counter): 17 parts. The things to take: `StoreShops.Kinds` rows
`robot` and `balloon` (new keys) with `draw = "phone"` / `"compass"` (drawings that exist) until a wished prop passes.

### 2.4 The wish list (Creator Store, for the planning session's scan; found by Roblox's own toolbox search API with
"verified creators only"; the store data said 0 scripts for each, which counts for nothing until your scan)
| for | asset id | name on the store (creator), parts | search | why, and what it replaces |
|---|---|---|---|---|
| BALLOON: the baskets | **80835696068078** | "Rectangular Wicker Basket" (WTBgfWithQiqiWallet), 1 MeshPart | wicker basket | the field's six low blocks (today Desk02 stand-ins: 3.84 x 7.5, 3.7 tall); fits if it stays under 6.5 tall (seen over) |
| | 103299237316888 | "wicker_basket" (katorea_1), 1 MeshPart | wicker basket | the same, a second choice |
| BALLOON: the thing to take | **73229135306369** | "Cute Hot air balloon" (DelusRblx), 1 MeshPart | hot air balloon | `Kinds.balloon.prop`: a small gold-tinted balloon on its tray |
| | 72269561698503 / 14934782599 | "Hot Air Balloon" (Hovients / Ivanot4cs), 1 MeshPart each | hot air balloon | second choices |
| ROBOT: the thing to take | **16578283105** | "Toy_Robot" mesh (B0cska), 1 MeshPart | toy robot | `Kinds.robot.prop` |
| | 82321588 | "Toy Robot In Package" (RumbleTheRaptor), parts | toy robot | a boxed robot: the shelves' look |
| ROBOT: the bench | **11902578718** | "Mechanic/Workshop Workbench" (Typical_Draven), 2 MeshParts | workbench | the front-left bench (today a Desk02 stand-in), low |
| | 80401153482417 | "Workbench" (planet26), 1 MeshPart | workbench | second choice |
| ROBOT: on the bench | **71682842742883** | "Robot Arm" (3vil_bruh), 1 MeshPart | robot arm | one robot arm standing on the bench (part of the bench's block, no new block) |
| | 97639644317160 | "Robotic Arm" (YoshiDhafierHD), 3 MeshParts | robot arm | second choice |
Avoided on purpose: everything by the group cube3D (17 of its "no scripts" props held 3 scripts in S1's scan), the
"Content Deleted" group's (scripts listed), any with scripts listed. A prop that passes and has another size: its block
changes, then `s1_fit` and the sims again (phase 2).

### 2.5 Why shop 2 moves into HALO GREEN, and the new lot
Z5's shop-2 lot (11800, -4479) stands at the edge of the core's light zone: on the grid 160 at (11796, -4536), 178 at
(11668, -4536), so ANY light there, server or client, raises points already over 165 (the positions just west of the
shop are about 165 .. 170 today by the grid). The new lot (mine): **x 12,205 .. 12,255, z -4,504 .. -4,454**, in HALO
GREEN's south half (lawn at ground level 0), its front on Aero East's south sidewalk's inner edge (z -4,504, as shop
1's), 27 from Magenta Way's crossing's sidewalk, 30 from THE RING's south foot (x 12,288), 104 west of shop 1. What stands
there: **one tree** (Tree1 at (12216.7, -4463.3)), to the record. The old lot stays exactly as built (a paved square with
two benches and two trees). The grid's lights within 391 of the new lot (its 300 and a grid step) are 151 at most today
(shop 2's 3 make 154).

### 2.6 Not 1:1
- ROBOT WORKS: nearest the PAWN SHOP (two rooms through an archway) and the SKI RENTAL (one island). Here the inner room
  is enterable from two opposite corners and the corridor goes all round it: a loop to dodge him round, and a pocket he
  only looks into.
- BALLOON OUTFITTER: nearest the JEWELER (an open floor of low cases). Here the low things fill the floor as a field and,
  under S3's charge, break his lines: the shop where he sees you easily and catches you seldom (67 % of his charges can
  land at all, against 75 .. 94 % elsewhere).

## 3. The economy, adversarially (`tools\s4_data\s4_economy.py`)
The game's rules, read from the code: a robbery pays its quest's reward on the getaway's CLEAR; **a place's wait counts
from that clear** (`Missions/Rules.cooldownLeft`: lastAt + cooldown; bank 1,800 s (U), store 600 s (U)); a take is
refused while any quest runs (one robbery at a time); robbery pay is quest pay, **never multiplied** (`Shared/CashBoost`:
"Quests ... are never multiplied"). A cycle = time inside + the getaway (300 / 120 s) + 5 s (S1's model: the drive to the
next place inside the getaway). A bank's time inside = the walker's door-to-item + 12.6 s (sidewalk to the lobby door 33
studs, out through the hall with the beams off 153 studs, into the car): about 330 s a cycle. A shop's: S2's thieves.
The farmer: at every moment the ready place that pays the most per second of its cycle; nothing ready = he waits.
Simulated 6 hours, the last 5 counted.

| the best farmer an hour | today | with the three | change |
|---|---|---|---|
| stores only, the quickest thief | $198,000 | $199,500 | +0.8 % |
| stores only, the careful thief | $186,000 | $186,000 | 0 |
| banks only | $205,000 | **$250,000** | **+22.0 %** |
| **banks and stores (the best farmer)** | **$254,500** | **$264,000** | **+3.7 %** (careful +4.4 %: $248,000 -> $259,000) |
| the same if a drive between cities costs 40 s | $231,000 | $245,000 | +6.1 % |
| **HALO CITY ONLY** (its bank + 2 shops, no drive) | | **$112,000** (careful $110,500) | |

- **Why banks +22 %:** with five banks a bank is ready 2,130 s after its robbery starts and the other four fill only
  4 x 330 = 1,320 s of it: the bank farmer waits. A sixth bank fills most of that wait. Any sixth bank would; the user asked
  for one in every city. (The quoted "$250,000, each bank twice an hour" is what a sixth bank makes true: it ignored that
  the 30 minutes start at the clear, after the 5:00.)
- **Why stores +0.8 %:** a shop's cycle is mostly its 125 s of getaway; the two new shops (quickest 12.6 / 11.9 s) are
  no quicker than the five quickest standing ones (9.0 .. 11.8), so the rotation barely changes.
- **Halo City only:** the three are 100 .. 250 studs apart, but a drive already fits inside every getaway, so the short
  drive buys nothing; the waits bind (two shops ready every 737 s, the bank every 2,130 s): he idles more than half the
  hour. **It does not beat the standing rotation; no wait or lot needs moving.**
- **Every multiplier:** none applies to a robbery. With the passes (2x Cash, VIP: x3), a timed x2 and Admin Abuse's x on,
  a free chase pays many times any robbery: the multiplied farmer chases, and the three change nothing for him.

## 4. The part diet and the lights (`tools\s4_data\s4_budget.py`; the coordinator's 128 grid, 1,024 flat, caps 12,500 / 165)

### 4.1 The problem
Today the worst point is (11796, -4664): **12,561 parts (61 over)**. All three lots are within 1,024 of it (and of every
point over 12,000). The standing kinds (324 + 98 + 98) would make it **13,042** (3 grid points over 12,500) and raise the
lights at 22 points that the rule protects. **The finding the contract did not expect: the bank (526 .. 806 away) and
shop 1 (716 .. 952) are within 1,024 of all 13 points at or over 165 too, not only shop 2.**

### 4.2 What goes, and what it costs the look (plan A)
| what | where | parts freed at the worst point | the look |
|---|---|---|---|
| H17, H11, H54, H58, H16, H65 to the kit's own detail cap (185 -> 103, 186 -> 106, 166 -> 86, 165 -> 91, 188 -> 117, 136 -> 80) | South Rung Court, Garden Court, South Rung, Lab Lane, South Rung Court, Cape Lane (5 of 6 in the south, court groups whose sides face each other) | **443** | their side and back walls go plain, as the kit's own cap makes them everywhere else in the city; fronts unchanged. Bowline's builder dropped the same way |
| what stands on the lots, with each build | the bank's lot: Lot paving, 2 benches, 2 trees; shop 1's: paving, 2 benches, 2 trees; shop 2's new lot: 1 tree | **28** | none (the buildings stand there) |
| the three, as designed | the bank 167 (halo shell), ROBOT WORKS 71, BALLOON OUTFITTER 67 | **+305** | |
| **after** | | **12,561 + 305 - 471 = 12,395** | 105 under the cap |
If the place measures more (the halo shell's real count, a peak between grid points), the builder takes the next kit
buildings in this fixed order, by parts freed: H66 (60), H05 (60), H62 (59), H15 (57), H69 (54), H73 (54) ...; all 37 to
the kit's own cap would free 1,458.

**The full grid after plan A** (parts / lights; columns z, rows x):
| x \ z | -5048 | -4920 | -4792 | -4664 | -4536 | -4408 | -4280 | -4152 |
|---|---|---|---|---|---|---|---|---|
| 11540 | 8718/158 | 9354/171 | 9885/185 | 10150/186 | 10384/192 | 10792/185 | 10481/179 | 10094/171 |
| 11668 | 8732/149 | 9387/160 | 10493/171 | 11504/174 | 11713/178 | 11685/175 | 11007/166 | 10374/158 |
| 11796 | 8653/137 | 9493/148 | 11380/157 | **12395**/165 | 11930/160 | 11437/159 | 10985/151 | 10223/150 |
| 11924 | 8636/133 | 10020/141 | 11642/147 | 12035/149 | 11655/151 | 11176/148 | 10662/141 | 10082/147 |
| 12052 | 8778/122 | 9923/132 | 11252/138 | 11542/147 | 11327/147 | 10845/135 | 10395/136 | 9735/130 |
| 12180 | 8635/111 | 9756/122 | 10685/130 | 11011/135 | 10964/131 | 10495/126 | 10115/129 | 9471/118 |
| 12308 | 8464/97 | 9505/103 | 10129/102 | 10512/120 | 10551/118 | 10094/109 | 9664/109 | 9098/103 |
| 12436 | 8257/80 | 9129/87 | 9577/88 | 9991/97 | 10171/97 | 9699/96 | 9285/92 | 8753/84 |
Every point at or over 165 today is unchanged; the lights that rose (to 147 at most) are client lamps counted at points
within their reach (the bank's 8 within 170, a shop's 3 within 300).

### 4.3 The levers not taken, and why
- **The sidewalks (2,318 parts within reach): no merge exists without a visible change.** The 732 pieces follow the road
  decks' own chords: 239 level ones are a box + two corner wedges (the fewest parts an exact mitred trapezoid takes), 317
  graded ones are two triangles (4 wedges) because a graded mitred piece is twisted, not flat: a sloped box + two sloped
  wedges would leave neighbours' corners up to about 0.07 off and steps up to about 0.14 where two meet (the rule: 0.05);
  joining two chords' pieces leaves the kerb by about 2 studs at a 6-degree joint; 34 are single boxes already, 120 are
  cut pieces round the junctions. And Halo City's 101 walking people were generated from these very parts (P1 round 6):
  a re-lay means that round again. Not touched.
- **Street lamps** (219 parts and the lights): kept; see 4.4. **Trees** (123 parts within reach): kept: they are the green.
  **Catalogue buildings, decks, walls, the ring, the bridges' parapets**: kept.

### 4.4 The lights
The rule (P): no point over 165 today may rise; a point at or under may rise to 165. All 13 points at or over 165 are
within 1,024 of all three lots, so every server light the three bring counts at all of them.
| plan | server lights added | street lamps out | kit caps | worst point | the light rule |
|---|---|---|---|---|---|
| 0: the standing kinds on Z5's lots, nothing taken | 16 | 0 | 0 | 13,042 | broken at 22 points |
| **A (recommended)**: client room lamps, shop 2 in the green | **0** | **0** | 6 | **12,395** | **kept** |
| B: as A, but shop 2 on Z5's lot with its 3 server lamps | 3 | 3 (Aero East at (11583, -4515), (11668, -4573); Garden Lane at (11854, -4054)) | 6 | 12,375 | kept |
| C: every room lamp a server light, Z5's lots | 14 | **14**: all of Aero West, both Lab Lane lamps, Garden Lane, 7 of the boulevards' round the green | 5 | 12,398 | kept |
| D: as A with the standing bank (324 parts) | 0 | 0 | 9 (-622) | 12,373 | kept |
In plan A a client builds a place's lamps only near it, where the grid's count today is 151 at most (shop 2's zone edge)
and 138 where the bank's zone or all three overlap: 154 and 152 with them, under 165. The lamp positions of plans B / C
are rebuilt by `city2/40_roads.lua`'s own rule (83 found against the measure's 80): the builder of phase 2 takes the
real ones by measure. (The coordinator's own S1 measure has the bank's and the shops' lamps as `downLamp`s that never
light anything outside: client-drawn, they are the same light, only made later.)

## 5. Choices that are mine (the recommended one each time)
The course's theme, all 11 lasers and their names; the last stretch's order; the item CORE and its look; the clerk
`helix` and its picks; the style `halo` and its tones and font; the halo shell and its parts; `clientLamps` (the room
lamps drawn by the client: the bank within BankHeist.Near 170, a shop within 300); the bank's ids (`halo`) and the
shops' (`halo1`, `halo2`); both shop floors, N 8 each, their rounds and looks, the props from S1's list; shop 2 moved to
(12230, -4479); the 6 kit buildings (chosen by parts freed where a point is over 12,400, my margin); the margin itself;
the farmer's model (the wait from the clear, a drive of 40 s as a variant); the wish list's picks; leaving the
sidewalks, street lamps, trees and catalogue buildings alone. Z5's names kept: HALO CITY BANK, ROBOT WORKS, BALLOON
OUTFITTER.

## 6. What phase 2 writes (files, builders, the run order)
**Scripts (stage `fixes\stage_halo_robbery\`, hunks marked, `pre\src\` byte copies):**
- `Shared/BankHeist`: the `halo` row (1.1, with `clientLamps = true`); rows `halo1` (shop `robots`) and `halo2` (shop
  `balloons`); `BankHeist.RoomLamps` = the 8 lamps' numbers (u, d, angle, range, brightness, cool) held once.
- `Shared/StoreShops` (GENERATED): S1's generator gets the two floors (`tools\s1_data\s1_floors.py` /
  `s1_shops_src.py`: pre-copies first; or an S4 emitter that adds them), `Kinds.robot` / `Kinds.balloon`, and each Halo
  shop's room lamps (u, d, angle) for the client. `store_floors.lua` (the builder's) gets the two floors and rows the same run.
- `Shared/BankClerk`: `Looks.helix`. `Client/Controllers/BankHeistController`: `ITEMS.core`; for a place with
  `clientLamps`, its room lamps built with its other effects and gone with them. `Client/Controllers/
  StoreShelfController`: a client-lit shop's lamps within 300 (one shop or more at a time: their counts are small).
- `Client/UI/MinimapPOI`: row `BankHalo`; the stored copy's edit (`edits.json`).
**Builders (copies; dry / preview / apply / undo kept):** `build_garage_bank.lua`: the `halo` row of `B.banks` (frame,
style `halo`, `openSide`, `shell = "halo"`, `clientLamps`, and what stands on the lot to move: things under
`Map.MXLand.DistrictH`, not `MXBuildings`: the `lot` field widened), `B.styles.halo`, the shell's branch in `buildBank`
(every halo part marked `HaloShell` for `place_check`, which compares every other part with Downtown's, as it does
OpenSide and V10Plinth). `build_stores.lua` / `store_floors.lua`: the two rows (frames above; front (0, 0, -1)), their
lots' things to move, `clientLamps`. The district's diet: the 6 kit buildings rebuilt at the kit's own cap by
`72_district_H.lua` (a data table of per-building caps and a mode that rebuilds those buildings in place, undo = back to
1.6 x), so its own `check` still holds.
**Run order (Studio, under `build\PORT_LOCK.txt`):** 0 Lune checks on the stage (the halo row: s4_bank_check's 46; the
eleven shops: S1's guard / service / client checks and S2 / S3's; the five banks and the nine shops deep-equal to today's;
compile). 1 Measure (read only): the ground under the three lots, everything in their footprints (expect: the bank's
lot its Lot paving, 2 benches, 2 trees; shop 1's its paving, 2 benches, 2 trees; the green lot 1 tree), the sidewalk
edges (z -4,584 and -4,504, tops 0.8), the 6 kit buildings' parts, and parts / lights on a 32-stud grid round
(11796, -4664). 2 Push the
scripts (one take). 3 The diet (the 6 kit buildings), measure again. 4 The bank: dry, preview + place_check / door_check /
heist_check (`_G.GB_HEIST_ONLY = "halo"`) / clerk_check / alarm_check, apply. 5 The shops: dry, apply each (no brighten
run: their lamps are data the client reads; S1's x2.6 goes into those numbers). 6 After: the 128 and 32 grids measured
(every point at or under 12,500, the light rule), `build\map\breakables.lua` (the moved benches and trees), quest checks,
`verify_all`, stills. **Undo:** each builder's undo (the lots' things come back), the diet's undo, push `pre\src\` back.

## 7. What cannot be known offline
The ground under each lot (the Lot pavings stand -1.0 .. 0.8: expect terrain about 0, else the bank takes a plinth as
Summit's and the shops their deeper undersides); the halo shell's real part count and look (the kit's piece counts are
estimates: 223 counted against 231 + 4 measured); the 6 kit buildings at their own cap (exact parts and whether a blank
side shows from a boulevard); the grid's peak between points (my 105 of margin); the wished props' sizes and scripts;
the course on screen: two red bars crossing over a head (does it read as two strands?), the overpass's two low bars at
1.0 / 1.9 from the third person camera, the CORE and the clerk's updo; the clean room's narrow corridor for the camera;
the basket field's look with stand-in Desk02s; the client lamps' moment of coming on (the bank's: never seen from
outside; a shop's at 300); real play against the guard. Nothing of it has been run in Studio.

## 8. Not 1:1 (one line each)
- The bank course: nearest Neon's crosswalk / Coral's tide: here bars and beams in PAIRS at one place, crossing (1.3).
- The halo shell: nearest every bank's kit-clad classical front: here a glass curtain with fins and a ring on the roof.
- The CORE: nearest the torch / snowflake (gold objects): a capsule with the helix's two colours.
- ROBOT WORKS: nearest PAWN / SKI: an enterable room inside the room with a corridor round it.
- BALLOON OUTFITTER: nearest the JEWELER: a field of low baskets that breaks his charge.

## 9. Files (all in `tools\s4_data\`; nothing else was written but this note and the picture)
`s4_common.py` (the measure, the Z5 data, the street lamps by 40_roads' rule), `s4_bank.py` (the course, the scratch
BankHeist copy `BankHeist_s4.lua`) + `s4_bank_check.luau` (its checks and the walker) -> `s4_bank.json`; `s4_shops.py`
(the two floors, fitted and simulated) -> `s4_shops.json`; `s4_budget.py` (plans 0, A .. D) -> `s4_budget.json`;
`s4_economy.py` -> `s4_economy.json`; `s4_plan.py` -> `reports\S4_plan.png`. Run: `python -I -B s4_bank.py`,
`s4_shops.py`, `s4_budget.py`, `s4_economy.py`, `s4_plan.py` (in that order; lune for the bank check is called by s4_bank.py).
