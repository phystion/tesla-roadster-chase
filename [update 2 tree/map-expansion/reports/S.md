# Report S: the road stunt builder finds room on every region's highways (`62_roadstunts.lua`)

## STATE (2026-11-22, final)
- **`62_roadstunts.lua` is CHANGED, WHOLE (1,452 lines) and COMPILES in a real Luau** (Lune at `+1 Jump Verity\world2-work\
  tools\lune.exe`, `require("@lune/luau").compile(source)`: true). All four changes of the contract and the new check are
  in, each marked `(2026-11-22, contract S)`. **Never run in Studio; nothing driven.**
- **Run offline on stand-ins of all four regions** ("dry", "apply", "check", "undo" end to end, a stand-in world laid
  from each region's own layout): south 5 pieces, main 12, west 2, east 1 (one of them levelled). "undo" restored
  every stand-in world exactly (every part, every terrain fill, every ground sample). Details below.
- No other project file was touched (`57_fill.lua` not opened). The harness is outside the project:
  `C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\a97a133f-102d-4c53-ae8f-953c4e45b1e8\scratchpad\S\`
  (`env.luau` = the stand-in Studio, `run.luau` = lays a region and runs the four modes, `compile.luau`, `out_*.txt` =
  every run's output). It does not survive a reboot.
- **One thing to decide before "apply" (see "Decide first"): levelling to 7 under the deck's top, as the contract and
  63 say, leaves 4 .. 5.4 studs of air under a wall's backing and a bay's outer barrier; a car is 4.4 tall.**

## The changes (line numbers in the file as it is now)
1. **A junction closes only the side it is on** (one-sided pieces: long wall, wave, kick wall, gap jump, glide;
   `oneSided` 927-929; the half tube and the corkscrew keep the full rule on both sides).
   - Junctions carry their side (950-970): a mouth's `away` = the chain's right x `mouth.side`, its `half` = the mouth's
     half length; a highway's own end is a junction on both sides of that highway (`isEnd`); **a closed chain (a ring)
     has no end any more** (its first point counted as a junction before). `sideOf` 971-977.
   - In `try` (1135-1147): a junction within 400 on the piece's side, or on both sides, refuses as before; one across
     the road only needs its mouth `ACROSS` (150) or more along the road from the piece's opening (from the mouth's
     nearer end, `half` included).
   - Other roads (1149-1166): for a one-sided piece only the part of another road on its own side (1 or more off the
     centre line) counts, with the old 400 (a road that meets the highway from the other side ends ON the centre line).
   - What stands, read at run time (1047-1087, 1234-1263): the own-side box at `Map.Roads` (from 1 off the centre line
     out to 400 past the deck's edge, 400 past each end: no part of another road, slip lanes, noses, a joining deck, on
     its side; this covers the contract's "span and 60 beyond its outer reach"); **its own barrier unbroken** over the
     opening + `MARGIN` (60) at each end (`unbroken` 1068-1087: the family's Barrier parts on that side, along the road,
     gaps over 1 stud = an opening); **every `SlipNose` across the road `ACROSS` or more from the opening** (1254-1262).
   - Numbers: `MARGIN, ACROSS = 60, 150` (924). MARGIN is my number (the contract says "a margin").
2. **Ring roads count** (978-997, 1088-1116, 1126-1130). A ring = a closed highway or one with a `district`; its city's
   middle = its outline's centroid (closed) or its district's grid box. On a ring only one-sided pieces, and only with
   the piece's side away from the middle (outer). Straight, level stretches only, `raised` and Stub chains still out.
   **Found in the layouts: no ring carries a `district`** (CRing, WRing, ERing are `closed = true` without one), so the
   old `not ch.district` never kept them out; the junction rule did (a link every 465 .. 972 on the inside, plus the
   ring's own first point).
3. **The ground is levelled where it is close** (925, 1187-1231, 1327-1373, 1441-1445; undo 77-96).
   - The old test (9 x 3 samples, level within 2.2, not over the deck, not 3.2 under) still decides whether the ground
     is fine as it lies. If not, the whole footprint is sampled again (every 40 or less along the opening + 8, four
     places across the reach + 8) and, within the stops' tolerance (`LEVEL`: spread 14, over 12, under 9), the side is
     recorded for levelling with the material met most there (water aside: from the terrain ray's `Material`); else
     refused ("too uneven, high or low to level"). The "something stands there" box then covers the whole footprint.
   - When built (`levelGround`): per levelled side, a box from the deck's edge to the reach + 8, along the opening + 8,
     filled with that material from 23 to 7 under the deck's top and cleared (Air) from 6 under to 40 over (63's
     numbers). **First** every box's terrain is copied: `Terrain:CopyRegion` in lengths of 40 along the road (one box
     round a diagonal road's footprint would copy a square many times its size), each widened by a cell all round,
     kept as a TerrainRegion `Terrain_<piece>_<nn>` in `ServerStorage.MXRemoved.RoadStunts<tag>` with attributes
     `Corner` (its first cell, a Vector3) and `MXOrder`. The model gets attribute `Levelled`.
   - "undo" (also the start of "apply") pastes them back FIRST, the last copied first (`PasteRegion(tr, Corner, true)`),
     destroys them, then restores barriers, lamps and trees as before.
   - "dry" says it per piece, e.g. `LEVELS its right side: ground -0.6 .. +10.9 of the deck's top, to 7 under it in
     Snow: cuts up to 17.9, fills up to 0.0` (1288-1298); the head line counts the pieces that level (1308-1318).
4. **`ribbon.want = 0`** (706-708); every other kind's want stays 2; `_G.MX_ROADSTUNTS = { ribbon = n }` still builds it.
5. **The added check** (742-749, 847-881): over the piece's stretch and 40 round it, a ray every 6 studs at
   `Map.Roads`; where it meets a road part, the same ray at the terrain: a point counts when the terrain's top is within
   0.25 under that surface or over it (`tools\terrain_over_roads.lua`'s test). Any point marks the piece "LOOK".
6. Header (40-57), the plan's comment (914-916), the "built" line (1450: terrain boxes copied). Geometry, tags, the
   other checks, the barrier opening and its undo, the order rule: unchanged. The kick wall is still
   `sideWall(B, B.fr, KICK_E)`.

## Offline: what ran and what it gave
The stand-in (my own, `env.luau` / `run.luau`): Lune's real Instances and datatypes; each region's layout run for real;
every chain laid as Deck parts (trims as `40_roads` makes them), every highway's barriers with the openings of its
mouths / gapStart / gapEnd / barrierGaps / tunnel, HighwayLamp models outside lampGaps; per `W.Slips` row the nose
(SlipNose, 2 x 4.2, half the meeting road + 10 each way) and two lane boxes beside the deck; roadside trees every 120
both sides of every highway; **the ground = the layout's own `W.height`** as a height field, FillBlock / CopyRegion /
PasteRegion stand-ins on it; rays straight down and box queries (separating axes) against the parts. NOT in it: the old
map's roads and City 2 (the mainland), 61's bays and 63's stops, the real terrain.

**Variant "plain" (the ground as the layouts wrote it):**
| region | pieces | where (middle, heading) |
|---|---|---|
| south | **5** (0 level) | all on CRing's outer side, across from 2 junctions each: longwall_1 (8940, 7300) +x; wave_1 (8914, 4800) -x; kickwall_1 (7993, 7300) +x; longwall_2 (6960, 7300) +x; kickwall_2 (6013, 7300) +x |
| main | **12** (0 level) | longwall_1 MesaRoad (4221, -5480); wave_1 NorthSpur (-700, -7253), across 1; kickwall_1 Westway (-3352, -258); gapjump_1 MesaRoad (8214, -4544); halftube_1 NorthSpur (360, -1814); glide_1 Westway (-5115, -343); longwall_2 NorthSpur (-97, -3845); wave_2 Westway (-2524, -110); kickwall_2 Westway (-6203, 0), across 1; gapjump_2 MesaRoad (3561, -5480); halftube_2 NorthSpur (-261, -8251); glide_2 Eastway (9603, 576), across 2 |
| west | **2** (0 level) | WRing outer side: longwall_1 (-13314, 0) +x; wave_1 (-13386, -3600) -x |
| east | **1** (1 levels) | ERing's north side, outer: kickwall_1 (16201, -1700) -x, across 1; levels its side: ground -0.6 .. +10.9, cut up to 17.9, Snow (13 TerrainRegions) |

- NO ROOM, and why (from the "dry" lines): on the rings the gap jump (748) and the glide (1,006) never fit between two
  links across the road (south / north sides 972 apart less 2 x 150 less the mouths; east / west sides 465 .. 790); the
  half tube is two-sided ("a ring road (one-sided pieces only)"); the east's sides are 790 between links (the longest
  window 426 < 482) and its north side runs into the ridge ("too uneven, high or low to level" x 23 .. 37).
- Checks after "apply" in every region: **0 pieces to look at** (in the lanes 0, faces in one plane 0, worst foot step
  0.030, terrain over a road 0). "apply" took 0.8 .. 5.8 s, "check" up to 4.6 s (main, about 44,000 rays).
- **"undo" in every run: every part under Map.Roads and Map.MXLand identical to before (name, place, size), 0 terrain
  fills left, the ground samples identical, `MXRemoved.RoadStunts<tag>` and the RoadStunts folder gone.**

**Variant "bump2" (the ground beside every deck 2 higher, so it stands 1.4 over the deck: the levelling everywhere):**
south 5 pieces, all levelled (67 TerrainRegions); main 12, all levelled (224; the half tubes both sides); west 2 (28);
east 0 (the ridge flank goes to +12.9, over the 12 allowed). After levelling the stand-in's ground beside each piece
is -6.00 (the Air box's bottom: the ground was over the fill's top). Checks 0 to look at; undo exact in all four.

**Two tests of the new paths:**
- "poke" (south): terrain put 1.5 over the deck beside longwall_1 after "apply": "check" marks it LOOK ("terrain at or
  over a road within 40: 2 (the worst +1.50 ...)"), the other 4 pieces clean.
- "nomouths" (south, west): the layout's mouths hidden from the builder after the stand-in is laid, so only what
  stands decides: the SAME placements came out, refused instead by "within 150 of a slip lane's nose across the road",
  "its own barrier is not whole over the opening + 60" and "a road part of another road on its side within 400".

## Decide first
- **The levelled ground and the hollow under a piece.** The contract (and 63) level to 7 under the deck's top, Air
  from 6 under. The pieces' lowest faces: a wall's backing at -0.6, a bay's outer barrier and the wall ends' barriers
  at -1.0, paving at -2.03, the kickers and the table at -0.6. Offline the levelled ground lies at -6 (where it stood
  higher) to -7: **5.4 studs of air under the backing, 5.0 under a bay's barrier, about 4 under the paving, open to the
  levelled strip behind the piece (8 wide past the reach); a car is 4.4 tall.** By the project's own rule for smooth
  terrain (a column shows about 2 over its written top: `NOTES.md`) the gaps in Studio would be about 2 less (3 .. 4).
  Unlevelled pieces are unaffected (ground at -0.6). One number changes it: `LEVEL.to` / `LEVEL.clear` (925), e.g. 3 /
  2 (shown about 1 under the paving) if smooth terrain does not swell through the paving there: only Studio shows that.
- `ACROSS` is measured from the mouth's (nose's) nearer end. Measured from the junction's middle, the east's sides would
  have windows of 490 and take a kick wall each.

## What needs Studio (by line)
1. `Terrain:CopyRegion` / `PasteRegion` (1336-1362, 80-95): that `Region3int16`'s Max is taken inclusive or not (a
   cell of margin is copied all round either way), that the paste corner is the region's Min (Roblox's own example
   does that), that a TerrainRegion can be kept in `ServerStorage.MXRemoved` and is saved with the place. Not checked:
   any terrain written in those boxes AFTER 62's "apply" (by 63, by 20_terrain) is put back to how it was before 62.
2. `RaycastResult.Material` on terrain (935-939) and `FillBlock` with that material on a rotated upright box
   (1364-1372); how the fill looks at a 4-stud voxel's edge beside the deck (the Air box starts at the deck's edge: the
   cells straddling it may lower the bench under the deck's outer 0 .. 4 studs).
3. The real terrain: the stand-in's ground is `W.height`, flat at -0.6 beside every deck; Studio's dry run of 11-22
   refused the mainland's half tube, glide and gap jump on the ground, so the real columns differ (the "bump2" run is
   what levelling then does). Which placements level, and by how much, only Studio's "dry" says.
4. What stands that the stand-in lacked: the old map's roads and City 2 (the 400 box, 1239-1251), 61's eight bays
   (APART), slip lanes as `sliproads.lua` really lays them (boxes here), the barrier pieces' axes (Size.Z along the
   road, as `B.open` already assumes; `unbroken` 1068-1087 counts only pieces within 11.5 degrees of the road).
5. The checks' cost: about 5,000 extra rays a piece for the terrain test (glide); "apply" offline 5.8 s for 12 pieces.
6. Everything N listed (driving, looks, lookAt, wedges) still holds; nothing about the pieces changed.

## The order to run it in the place (one lock take each step; `_G.MX_MAIN = true`)
Per region, mainland first (`_G.MX_REGION = "main"`, then "south", "west", "east"):
1. `C.run("63_stops.lua", "undo")` where `Map.MXLand.Stops<tag>` stands (the mainland's 11 stops; its terrain fills are
   not recorded and stay).
2. `C.run("62_roadstunts.lua", "dry")`: read the plan, the LEVELS lines and the NO ROOM lines.
3. `C.run("62_roadstunts.lua", "apply")`: it undoes its own earlier build first (on the mainland the 7 pieces that
   stand: their barrier pieces, lamps and trees go back; it has no terrain to paste yet), builds, prints the checks.
   Then `tools\terrain_over_roads.lua` (terrain was written).
4. `C.run("63_stops.lua", "apply")` where step 1 undid it (its random places may change: 62's pieces now stand where
   it looks).
- 61 stays as it is; if 61 must run again: undo 63, undo 62, then 61, 62, 63 (the order rule).
- After the mainland's "apply", `ServerStorage.MXRemoved.KickwallPlain` (the old kick walls' lip parts) belongs to
  models that are gone: never run `tools\kickwall_plain.lua` "undo" again.
- To build the corkscrew after all: `_G.MX_ROADSTUNTS = { ribbon = 1 }` before "apply".
