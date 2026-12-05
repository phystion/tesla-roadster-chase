# Report R: quests for Neon Harbor and Summit City (`67_quests_cities.lua`)

## STATE (2026-11-22: FINISHED; kept true through the work)
- `67_quests_cities.lua` written whole (1,162 lines), compiles in Lune 0.10.5 (`luau.compile`), and ran offline end to
  end on stand-ins: 647 of its own checks, 0 failed; every mode and refusal path exercised (below). Nothing run in
  Studio, no MCP, no git, no `src\` edit. Only this file and the builder were written in the project.
- The offline harness lives outside the project: `C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\a97a133f-102d-4c53-ae8f-953c4e45b1e8\scratchpad\r67\harness.luau`
  (outputs and the three applied sources in `...\scratchpad\r67\out\`). It is a stand-in world: it proves the code paths,
  the text blocks and the generated modules, nothing about the real place.

## WHAT IT ADDS (as data in `Shared/Missions` Config / Places / Cast, blocks `-- MX QUESTS 3 BEGIN .. END`)
Two NEW arcs, `neon` and `summit`, each open from the start (first quest has no `after`), each quest after the one before;
in `Config.Order` between `--[[MX3]] .. --[[/MX3]]` right before `"getaway"` (after the `coral` arc's quests, which sit
in `--[[MX2]]`). Four kinds in each city, all five kinds used across the two.

### The people (each outside on a sidewalk beside a street, found in the place as 66 finds LUX / FINN: a ray onto a part
named `Sidewalk`, open sky, nothing in their 5 x 6 x 5 box, a `Deck` within 20 ahead; searched up to 60 along the
sidewalk from the planned point; 40+ from every other person, checked)
| id | name, role | look (catalog pieces the cast already wears) | where (planned; NUMBERS lines 51-91) |
|---|---|---|---|
| niko | NIKO, Crane Operator (m) | DEX's head "Chill", short black hair, BIG RAY's hard hat, grey T-shirt (RAY / KAI) under MARV's brown parka, brown cargo pants (ROSA / RAY); dark skin, broad | east sidewalk of avenue 8, the grid's edge toward the docks, (-11,196, -1,060) between streets 8 and 9, facing west onto the avenue; spot `spot_neon_docks` |
| opal | OPAL, Night Market Cook (f) | JUNO's freckles head, IRIS's wavy brown hair, IRIS's black knit sweater under JUNO's light denim jacket, IRIS's black jeans with sneakers | east sidewalk of avenue 4 = the central park's west edge, (-13,345, -1,950) between streets 5 and 6; `spot_neon_park` |
| bram | BRAM, Ski Patrol (m) | HANK's head "Sigmund", brown side part (THEO / REEF), goggles (ZED / VIX), teal zip hoodie (ZED / NOVA), brown motorcycle pants (VIX / KAI) | east sidewalk of the west flank's middle avenue x 15,760, (15,784, 400) between the boulevard and street 6; `spot_summit_west` |
| elke | ELKE, Hut Keeper (f) | ROSA's "Devon Default" head, MS. VALE's blonde side part, SAL's grey knit sweater under IRIS's white trench coat, black jeans (THEO / DEX / KENJI) | east sidewalk of the east foot avenue x 18,400, (18,424, -400), beside the switchback's foot; `spot_summit_east` |

Colours: NIKO amber, OPAL violet, BRAM red, ELKE ice blue. Idles / extras: default + nod, bubbly + happy, superhero +
salute, default + think. Districts "NeonHarbor" / "SummitCity" (the layouts' names).

### The quests
| arc | id / TITLE | kind | giver | what the player does | clock (stand-in run) | reward (repeat) | where it sits (read from the place) |
|---|---|---|---|---|---|---|---|
| neon | cargospill / CARGO SPILL | tokens | NIKO | picks up spilled crates on all three dock roads, out to the quay ends (dead ends: out and back) | 175 s | $6,000 ($1,500) | 4 per dock road at 0.35 / 0.55 / 0.75 / 0.92 of its length from the ring, 7 either side of its middle in turn, 3.5 over the deck; the line of each road from its own box decks (`Map.Roads.MXWest.WDock1..3`) |
| neon | marketrun / MARKET RUN | deliver (clock) | NIKO -> OPAL | fish from the docks round the park to OPAL's stall on its west edge | 75 s | $5,400 ($1,350) | ends at OPAL's spot (arrive lines `opal_fish`, then her offer in one talk) |
| neon | broadway / BROADWAY | rings | OPAL | through a gate over every stretch of the diagonal avenue, both legs (the park cuts it), any order | 165 s | $7,500 ($1,875) | 10 gates, one over the middle of each `WDiag*` chain's longest box deck, 7 over the road, radius 18, each facing along its own (skew) deck |
| neon | lightsout / LIGHTS OUT | escape | OPAL | 150 s of escaping a chase: "lead them round the ring road" when the neon comes on | none (escape 150) | $9,000 ($2,250) | chase `{ from = 2, to = 4, every = 45, grace = 10 }` (stage 4 by 1:30; HOT STREAK is 2..4 every 30 for 90 s, SHORE LEAVE 2..4 every 40 for 120 s) |
| summit | highpass / HIGH PASS | reach | BRAM | from the west flank over the ridge (12 % climbs) up to the crest road | 55 s | $5,400 ($1,350) | `zone_crestroad`: 44 across x 14 x 60 along, its bottom on the `ECrestN` box deck nearest (17,300, -450) (by the layout: the long deck between the switchback's T at -825 and the boulevard, centre about -325), facing along the deck |
| summit | switchback / HAIRPINS | rings | ELKE | up the switchback (no AI traffic) through every gate, round both hairpins, any order | 60 s | $6,600 ($1,650) | the `ESwitchback` decks walked in order from its foot; a gate on the first box deck past every 170 studs (from 100, none in the last 90), 7 over the surface, radius 16, each facing along its deck and LEANING with its climb |
| summit | snowdrift / SNOWDRIFT | tokens | ELKE | the plough's lights along the ring's north side through the open cutting | 100 s | $6,000 ($1,500) | 11 tokens (x 16,300 .. 18,300 every 200, 14 either side of the middle in turn, 3.5 over), on the line read from `ERing`'s box decks between the ridge's feet (x 16,200 .. 18,400, within 120 of z -1,700) |
| summit | longhaul / LONG HAUL | deliver (no clock) | BRAM -> NIKO | a parcel (snow chains) from Summit City over the Eastway, the mainland and the Westway to NIKO in Neon Harbor | none | $15,000 ($3,750) | ends at NIKO's spot (arrive lines `niko_haul`); ~27,000 studs in a straight line |

City totals: Neon Harbor **$27,900**, Summit City **$33,000** (in the contract's $24,000 .. $34,000; each quest $5,000 ..
$10,000, the cross-map delivery $15,000). The ISLAND HOP's pattern is the model for LONG HAUL; nothing is 1:1 with a
standing quest (CARGO SPILL is the first tokens run on dead ends, BROADWAY the first rings course along a skew road with
per-gate frames, HAIRPINS the first course with leaning gates, SNOWDRIFT on a highway inside a cutting).

The clocks are formulas (line 93): straight-line way x slack / 48 studs/s, rounded up to 5. Each slack was set so the
way BY ROAD, estimated from the layouts, asks 36 .. 45 studs/s of a stock car (top 120): CARGO SPILL ~7,900 studs by road
in 175 s, MARKET RUN ~3,050 in 75 s (round the park by street 8 and avenue 4), BROADWAY ~7,200 in 165 s, HIGH PASS
~2,250 in 55 s (up the boulevard over the ridge, north on the crest), HAIRPINS ~2,500 in 60 s, SNOWDRIFT ~4,300 in 100 s
(by the east flank's north link and west along the ring). Nobody has driven them.

The lines (lines 166-197): only people talk, 4 .. 16 words, no "Tesla", no brand names, no thanks line asks to come
back (all checked). Leads: BRAM's HIGH PASS thanks names ELKE, ELKE's SNOWDRIFT thanks names BRAM's parcel. OPAL's hello
points to NIKO, ELKE's to BRAM.

## THE HOUR'S INCOME (all eighteen new-city quests: these eight + the ten of Jackpot City and Coral Key)
- First clears: these eight $60,900; with the ten standing ($78,000) **$138,900**.
- Repeats are `Config.Repeat`'s for all eighteen (25 %, once per 600 s per quest; no row has its own `cooldown` or
  `fullRepeat`: checked): one repeat of all eighteen = **$34,725**.
- **At most by the cooldown alone: 6 x $34,725 = $208,350 an hour** (the builder prints this figure from the modules
  it writes). It cannot be reached: one round of all eighteen does not fit in 10 minutes.
- By the time a round takes (estimates from distances and the clocks, never driven): Neon Harbor's four ~11 minutes
  (175 + 75 + 165 + 150 s, four talks, back from OPAL to NIKO) for $6,975 = about $38,000 an hour on its own; Summit
  City's three short ones ~6 minutes for $4,500 (the cooldown then caps them at 6 an hour); LONG HAUL ~5-6 minutes one
  way for $3,750 and ends in Neon Harbor. A circuit of all eighteen (Jackpot + Coral ~23 min by report M, Neon ~11,
  Summit ~8 + the haul ~6, the drives between the cities ~6) is about 50 minutes for $34,725: **about $40,000 .. $60,000
  an hour in practice** (the upper end mixing the shorter loops and the escapes, which pay wherever they are driven).
  Quest cash is not multiplied by passes or boosts. For scale (report M): the bank $50,000 an hour, a NORMAL chase
  without a pass about $30,000, HARD about $115,000.

## HOW IT WORKS (line numbers are `67_quests_cities.lua`)
- **Everything to tune is in lines 42-197** ("THE NUMBERS"): `NEON` (51), `SUMMIT` (72), `CLOCK` (93), `QUESTS` (101),
  `REWARD` / `CHASE_TOP` (111-112), `PEOPLE` (115), `LINES` (166). `offset` in `NEON` / `SUMMIT` moves ONLY the
  people's planned points (if a city is moved as built); every course and zone is read from the decks where they stand.
- **Text** (204-289): `strip` takes out this builder's blocks and its order mark only; `after` puts a block right after
  an anchor that must stand ONCE and never inside the bank session's `ROBBERY PLACES` block (asserted); anchors as 66's
  (`Config.People = {`, `Config.Missions = {`, `Config.Hello = {`, `Config.Convos = {`, `\tSpots = {`, `\tCourses = {`,
  `\tZones = {`, `Cast.People = {`), the order mark before `"getaway",\n}` (also asserted unique). All were unique in
  `src\Shared\Missions\Config.lua` as it stands (66,666 bytes, re-read 2026-11-22) and in Places / Cast (the harness
  ran on those files). `probe` (273) clones the WHOLE `Shared` folder (66's lesson) and requires Config, Places, Cast,
  Rules, ChaseRules from the clone.
- **The place** (292-446): vertical rays only; `roadTop` (334, 66's: the highest `Deck` of `Map.Roads`, nothing over it
  for 60); `standAt` / `findSpot` (352, 369: 66's); `decksOf` (380: `Map.Roads.<root>.<chain>`'s parts named `Deck`);
  `isBox` / `deckTop` (393-399: a box deck is a `Part` laid by `L.beam`, its length along its own Z, `build/map/lib.lua`
  395-406; wedges are `L.quad`'s triangles at bends); `chainLine` (401: a straight chain's centre line from its box
  decks, refuses a chain that turns); `walk` (431: a chain's decks in order, nearest next).
- **`plan`** (450): one `guard` per quest (478-676); a quest that cannot be placed gets `P.problems[id]`.
- **`kept` / `build`** (682, 697): the quests that go in (a giver or a target with no place takes the quest out; the
  chain closes over it) and the three new sources; a deliver row gets `target` and `arrive`, an escape `escape`, `chase`,
  `iconAlt`.
- **`verify`** (811): the checks below, on whatever modules a probe gives.
- **Modes** (1037-): as 66's. "apply" refuses (writes nothing) when a quest was not placed or a check failed, unless
  `opts.skip` names it or `opts.force = true`; writes with `ScriptEditorService:UpdateSourceAsync` between waypoints
  "Before MX quests 3 (apply)" / "MX quests 3 (apply)", reads back, keeps fingerprints of each script outside its
  blocks in `ServerStorage.MXRemoved.Quests3` (the only thing it makes; "undo" removes it).

### The checks (`verify`, as the contract lists them)
- nothing outside its blocks changed: `strip(new) == old` for all three, the `ROBBERY PLACES` block byte for byte (830);
- every new person on a `Sidewalk` part (ray), open sky, nothing in their box, a road within 20 ahead, feet at the
  sidewalk's top, 40+ from every other spot, unique name and spot, Cast row, idle, gender, emotes, hello (837-864);
- every quest in `Config.Order` before GETAWAY; giver, hello, icon, title; reward in range (cross-map up to $15,000);
  four quests of four kinds per city and the city's total in $24,000 .. $34,000 (1000-1009); every convo line (who =
  npc, 4-16 words, no Tesla, known emote, no "come back" in a thanks / arrive line); an arrive convo exactly for a
  delivery (866-907);
- the arc: the first open from the start (`Rules.unlocked(id, {})`), each opening once the one before is cleared, the
  ping after a clear going to it (`Rules.nextAfter`) (908-916);
- pay and repeats as `Rules.payout` / `cooldownLeft` / `deadline` pay them (917-922);
- every gate / token over a road deck (`roadTop`) with the car's centre (2.5 up) inside its reach; every gate's frame:
  its own, through its point, leaning under 0.25, level across, and within 14 degrees of the deck under it (923-952);
  the zone's bottom on a road deck within 1.5, its frame level within 0.15 (953-967); a delivery's end a person's spot,
  not the giver, arrive lines, a clock only where planned (968-976); an escape's seconds and chase row (stages 0 .. 4,
  `ChaseRules.stageAt`) (977-989);
- every clock no faster than 65 % of 120 studs/s over the straight-line way (990);
- `Rules.arcsDone` true with every mission cleared; the hour's figure (1010-1032).

## HOW TO RUN AND CHECK IT
Runner as for 66 (the relay on 58761 up, the lock taken for "apply" / "undo", no play test running; any region):
```
_G.MX_MAIN = true
local C = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/common.lua", true))()
return C.run("67_quests_cities.lua", "dry")          -- then "apply"; later "check"; "undo"
-- return C.run("67_quests_cities.lua", "apply", { skip = { lightsout = true } })
```
No world_reach here: a run is rays only (some hundreds), seconds. Poll `_G.MX_Quests3` if the waiter gives up.
1. **"dry"**: read the head lines (where each person stands and whether the search moved them; crates / lights left out;
   the crest deck found and how far from the planned point), the `about` comments in the Places text (gates and
   their lean in degrees), then "n checks, 0 failed" and one line per quest with pay, repeat, clock and the pace it asks.
2. **"apply"**, then read the three scripts back to `src\` (`tools\receiver.py`), `pack.py`, `verify_all`.
3. **"check"** any time later (after a city is rebuilt, a tunnel tube laid in the cutting, props added): the same checks
   on the pushed modules and whether the text outside the blocks still has the last apply's fingerprint ("CHANGED" =
   another session's edit, information).
4. `mission_sim` (`build\tools\mission_sim.lua`, an idle Studio, never the main place) reads only Config of these rows;
   its section 16 is stale (report M): compare its failures before and after, they must be the same lines.
5. **Undo order with the other blocks:** this builder's "undo" can run before or after 66's (tested offline: 66's undo
   leaves these blocks whole, and this undo then gives exactly the files less both). Nothing here points at 66's or the
   coordinator's rows except LONG HAUL's target NIKO (its own) and the hour's figure (it reads the `jackpot` / `coral`
   arcs if they stand). If 66 is applied AGAIN after this builder, its order mark lands after `--[[/MX3]]` (the arcs'
   order on the map list changes, nothing else).

## WHAT RAN OFFLINE, AND THE RESULTS
Lune 0.10.5 (`C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`, execute only):
- `luau.compile`: the builder and the three applied sources compile.
- The harness: the builder unchanged, fake instances, vertical rays through ORIENTED boxes (yawed diagonal decks, pitched
  switchback pieces), the REAL `Config`, `Places`, `Cast`, `Rules`, `Reveal`, `ChaseRules`, `BankHeist` from `src\` (with
  the MX and MX2 blocks in), a stand-in of each city from the layouts' numbers: avenue 8 / 4 and the flank avenues with
  their sidewalks, the ten `WDiag*` chains on the diagonal's true line, the three dock roads, `ECrestN`'s two decks,
  `ERing`'s north side in 300-stud pieces, the switchback drawn by `layouts/east.lua`'s own path code (66 pieces, 24 of
  them boxes; it ends on (17,300, -825) as the layout's assert demands), a kerb palm on NIKO's planned spot, a lamp head
  over one crate and one light.
- Scenario "full": dry 8 of 8 placed, **647 checks, 0 failed**, the files untouched; apply wrote them (Config 66,666 ->
  76,157, Places 50,325 -> 56,241, Cast 23,200 -> 25,033 bytes); "check" 643 / 0; a second apply gives the same three
  texts; undo gives the originals byte for byte; the palm moved NIKO 12 along; the lamp heads left one crate and one
  light out (counted, as designed).
- "skip" (`marketrun`, `lightsout`): 557 / 0, the chain closes `cargospill -> broadway`; undo exact.
- "noeast" (no `Map.Roads.MXEast`, no Summit sidewalks): apply REFUSED, nothing written, four quests "BRAM / ELKE has no
  place to stand"; with the four skipped the Neon arc goes in (NIKO kept), 318 / 0; undo exact.
- "with66": this apply, then 66's own "undo": 66's blocks gone, these whole; this "check" 639 / 0 (fingerprint says
  CHANGED, correctly); this "undo" leaves exactly the originals less 66's blocks.

## NOT CHECKED OFFLINE (each needs Studio; lines are `67_quests_cities.lua`)
1. **The chain folder names and deck parts** (380-399): `Map.Roads.MXWest.WDock1..3`, `WDiag*`, `Map.Roads.MXEast.ECrestN`,
   `ESwitchback`, `ERing` as `layouts/west.lua` / `east.lua` name them (40_roads lays one folder per chain, as 66 found
   `CRing` / `HaloBridge*`), box decks as class `Part` with the length along Z (lib.lua `L.beam`). If the road layer
   splits a chain differently, BROADWAY takes each chain's longest box deck, the docks refuse a chain that turns.
2. **The people's spots** (51-91, 352-378): the sidewalks' places are from the layouts' widths (the outer sidewalk of an
   edge avenue, the park side of avenue 4, the flank avenues' east sides); not checked: palms, lamps, signal poles, a
   building or a bank / store lot (the bank session's) on them. The search covers 60 either way; "dry" says if moved.
3. **The crest zone** (568-593): the deck nearest (17,300, -450) of `ECrestN`; by the layout the long deck's centre is
   about (17,300, -325), 525 from the boulevard's lights. Not checked: lamps over it (roadTop would refuse), and whether
   the climb from the west flank up EOver is as the clock assumes.
4. **The switchback's gates** (595-631): order by nearest-next from the foot (a hairpin's legs are 140+ apart, pieces 16
   .. 60 long); gates only on box pieces (leg interiors); their lean is the deck's own (4.2 % at most on the legs:
   under 2.5 degrees). Not checked: that `MissionController` draws a leaning ring the way it judges it (it judges on
   the frame given: `Rules.ringFrameAt`; the Sky Park's rings are the only frames used so far, all level), and the
   look of a ring 7 over a cut hillside road.
5. **The cutting** (633-666): the ring's north side at y 0 there; `W.Tunnels` marks it for a later tunnel tube: once a
   tube is laid, every light under it fails `roadTop`'s "nothing over it" and the quest is refused: run "check" after
   any tunnel work. Lamp arms over the outer lanes may take out lights at 14 off the middle (counted; 9 of 11 needed).
6. **The dock roads' quay ends** (478-505): 60 short of the shore by the layout, no piers yet; a crate at 0.92 of the
   length is ~75 from the end. Not checked: what stands at their ends now (a dead end's end pad), how a car turns
   round there, and how a player gets from the ring's inner lanes to an outside exit (the slip roads).
7. **The diagonal's gates** (518-560): at each chain's longest box deck's middle, clear of its skew joints. Not checked:
   lamps or the kit's paint over the middle line, and the gates' look against the neon buildings.
8. **The escape** (LIGHTS OUT): the police routing on Neon Harbor's ring and grid (no chase quest has run there yet).
9. **LONG HAUL**: that the AI-free way over both sea bridges and the mainland is drivable end to end (90_check reached
   every chain end from Downtown, CLAUDE.md), and its time (~5-6 minutes estimated).
10. **`probe` sets a clone's `Source`** (273-289): by the property (plugin level), else ScriptEditorService (66's way,
    which ran in the main place).
11. **Nothing was played or seen:** the four people's looks (NIKO's hair under the hard hat may poke through; ELKE wears
    SAL's sweater as an inner layer), every clock at real driving speed, the dock dead ends, the leaning gates.

## DECISIONS FOR THE PLANNING SESSION
1. **THE BOSS's GETAWAY is held back further**: two more arcs (eight quests, LONG HAUL among them, ~5-6 minutes of
   driving) for a player who never beat him; players who beat him keep him (`Rules.unlocked`). As report M's decision 1.
2. **LONG HAUL ends in Neon Harbor** while BRAM stands in Summit City (as ISLAND HOP ends in Jackpot City). It is the
   last of the `summit` arc, so the arc's ping ends there; its repeat is a long drive back.
3. **The clocks are formulas** (line 93); the escape's chase row is mine (2 .. 4, every 45, 10 s grace).
4. **Titles / ids:** the switchback quest's id is `switchback`, its title HAIRPINS. Icons are existing MapIcons names
   (`m_harbour`, `m_coffee`, `m_megajump` x2, `m_escape` / `m_getaway`, `m_lookout`, `m_firstflight`, `m_key`).
5. **No roof run** (the contract's ruling) and no new token looks: SNOWDRIFT's lights are the default tokens (only
   "balloon" exists as a look).
