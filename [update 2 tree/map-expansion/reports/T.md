# Report T: the fill builder's kerb trees (contract `contracts\T_fill_kerb_trees.md`)

## STATE
- 2026-11-22: DONE, files only. `57_fill.lua` (703 lines) is whole on disk and compiles in Lune 0.10.5. Its kerb trees
  now stand on the sidewalks. Summit City plants a pine, or none when the place has no pine. There are two new
  modes, "trees" and "dry-trees". Offline on stand-ins, every grid of the four layouts gives the same building plan
  as before, and the same buildings are laid. Nothing has been run in Studio. The copy of the builder from before the
  change is the scratch folder's `T_kerb\57_fill_old.lua` (md5 84f26d1e87e3ffc77bd69ad11622b52f).
- Not touched: `62_roadstunts.lua` and every other file. `TAKEN` holds only its old rows. The NH / EW / EE lots that
  NOTES.md:1320-1322 says to add were not added: that is the planning session's step, now that this file is free.

## The faults and their causes
The old builder's lines below are in `T_kerb\57_fill_old.lua`. The same lines were in `57_fill.lua` before this job.

**Offline, the old kerb plan gives exactly the counts the place had.** Summit City: 120 + 120 = 240. Neon Harbor:
587 (542 left after the 45 were removed). Coral Key: 678. Jackpot City: 282. So the stand-in reproduces what was
planted.

1. **Summit City: "all 240 in the lanes".**
   - **What the numbers show.** Offline, every one of the 240 feet stands on a Sidewalk part. Each is exactly 4.00
     studs off its own street's deck edge (EW's nearest is (15342, -525), by EWAv1).
   - **The east's data was read correctly.** The east's `runs` / `crosses` give 3 x 9 lines. `half` / `inset` treat
     them like every other grid's, and the feet land on the very sidewalks the real `50_sidewalks.lua` lays from the
     same data. The ridge does not come into it: both flank grids are level (`layouts\east.lua:471-540`).
   - **What "-7 across" means.** It is where `90_check`'s car box stands, not where a trunk stood. In
     `..\city2\90_check.lua:43,60-63` the car box is centred `side / 2` = 7 studs off the centre line of a 36-wide
     street and is 8 wide, so it covers 3 to 11 studs off the centre. It tests part boxes (`GetPartBoundsInBox`).
   - **So the trees reached the lanes by their own size, not by where they stood:**
     - Line 242: `off = half(l) + 4`. Each foot was 4 studs off the deck edge, at the very kerb. The line it planted
       along was its own, not the sidewalk's.
     - Line 368: the "summit" style has `trees`, not `palms`, so it planted Tree1 / Tree3.
     - `src\Shared\PropConfig.lua:39-41`: a Tree1's Trunk mesh carries solid branches up to 17 studs out. From 4 off
       the edge that reaches 13 studs into the deck, through the car box.
   - **Probably the same in the towns.** TW / TE / TN plant Tree1 / Tree3 with the same line 242, but `90_check`
     "road" was not run there (see "Needs Studio").
2. **Neon Harbor: 45 of 587 palms on the diagonal avenue's decks.**
   - **What the old code did.** Line 249 kept a kerb point only if `W.roadGap >= 2`. The kerb lines (line 248) cross
     the diagonal at a slant, and they knew nothing of the sidewalk cuts the diagonal makes (`grid.diagonal.cuts`).
     Offline, 2 of the 587 feet are on no Sidewalk part at all. The nearest foot is 2.58 from a diagonal deck's edge,
     at (-14155, -890) by WDiag3W.
   - **What stays unexplained.** Offline, no foot lies on a diagonal deck as the layout describes it. Only 1 is
     within 6 of one, and 16 within 34. So the 45 cannot be explained by feet against the layout's decks. They come
     from the palms' own size, from decks built differently from the chain data, or from how the 45 were counted. I
     cannot tell which without Studio.
   - **What the new builder does about it.** Every foot is now on a sidewalk piece (the diagonal's cuts included),
     at least 6.5 from every deck. There is an explicit check against the diagonal's legs, and the planting checks
     below.
3. **Autumn trees in the snow.** At line 368, any style without `palms` got Tree1 / Tree3. "summit" is such a style.
4. **The height.** Line 369 passes y 2. But `L.fallTree` (`build\map\lib.lua:761-767`) re-grounds every tree by a ray
   from y 700 down to the first non-vegetation part or terrain (`L.groundAt`, lib.lua:723-756). So the tree followed
   the ground, but under a lamp head, a sign or an overhead deck it stood on top of that thing. Now it stands on the
   top of the Sidewalk part under it.

## What changed in `57_fill.lua` (new line numbers)
- **1-30: the header.** It documents the new modes, the kerb rules and the pine lookup.
- **31-32: two new modes.** "trees" and "dry-trees" are allowed; `TREES` marks them.
- **57: no building kit in tree modes.** `kit` is not loaded in the two tree modes. They plan no building and touch
  none.
- **101-108: `TAKEN` moved up.** The rows are the same, moved above the kerb plan because the trees also avoid
  those lots. The building code still reads it at line 532 as before.
- **110-129: `KERB`, the kerb numbers.**
  - `inset` 6.5: the trunk's foot from the deck edge.
  - `clear` 6: no deck closer than this (the contract's number).
  - `corner` 8.
  - `ends` 8.
  - `rise` 0.4.
  - `scale` 0.95 .. 1.35: the scale range as before.
  - The lane probe's numbers: `lanes` 16, `along` 24, `up` 1.5 .. 7.5.
- **130-137: `segD`.**
- **138-223: a copy of `50_sidewalks.lua`'s `linesOf` / `sidewalks`.** They are the same rules, renamed `walkLines` /
  `walkPieces`. Each piece also carries its line, its side, its stretch, and its half and walk widths. The
  part-size assert is dropped. **Keep the two files in step.** Offline the copy matches: every new foot lies on a
  Sidewalk part the real `50_sidewalks.lua` laid.
- **224-245: the pine.** For "summit", every Model named `Pine` or `Pine<n>` anywhere under
  `ServerStorage.MapProps`, sorted by name. `build\map\npprops.lua` makes `MapProps.NorthPole.Pine1` and `.Pine2`.
  With none found there is no kerb tree in that grid, and the report line says so.
- **246-305: the plan.** On each sidewalk piece, on its road-side half, the foot is 6.5 in from the deck edge.
  Trees are every `ST.palms` / `ST.trees` studs, centred in the piece, at least 8 from its ends. A point is left out,
  with the reason counted, for any of these:
  - a crossing street's deck + sidewalk + 8;
  - the diagonal's legs: width / 2 + 6 (`grid.diagonal`);
  - `W.roadGap < 6`, i.e. any deck of the region;
  - the park;
  - a `TAKEN` lot + 2;
  - the shore (`W.sdf >= -20`).
- **306-313: `kerbLine`.** The planned count, the pine note and the counts left out by reason.
- **314-423: `plantKerb`.**
  - **Folder and Random.** The Palms folder is made again. The trees use their own `Random` (5702 + ...), so
    "apply" and "trees" plant the same trees and the building `rng` is never drawn.
  - **Checks for each tree, in order. The first that fails drops it, and the reason is counted:**
    - a ray down onto `Map.MXLand.Sidewalks<tag>` (the hit must be named `Sidewalk`). Its top is the tree's
      height;
    - a 12 x 10 x 12 box at the foot holding a `Deck`, a `Barrier` or anything under `Map.Roads.SlipRoads`;
    - a 3 x 7 x 3 box over the spot holding anything solid or visible in `Map` but a Sidewalk;
    - **the lane probe.** 125 rays cross its own street toward the kerb: 16 studs in from the edge to the edge,
      every 2 studs over 24 either way, at 1.5 .. 7.5 over the road. The rays test only the tree, so its real
      solid geometry counts: trunk and branches. Leaves do not collide or query. If a ray hits, the tree is turned
      to 0, 90, 45 and 135 degrees, then dropped.
  - **Why rays, not the trunk's box.** A box test on the trunk would drop every pine: a big pine's branches are 5-11
    out at 18-30 up (PropConfig.lua:40), well over a car.
  - **How the tree is placed.** `L.place` sinks it by `L.EMBED` x scale, as `L.fallTree` did. The crown colours are
    `L.fallTree`'s, and a pine keeps its own. Shadows are off. Attributes `MX` and `Kerb` are set.
- **425-439: the "trees" / "dry-trees" branch.** "dry-trees" returns the plan line. "trees" spawns the planting
  with progress in `_G.MX_Fill` and waypoints. Both dry modes leave the plan in `_G.MX_FillKerb`.
- **585, 592-597, 695-698: in "dry" / "apply".** The old kerb code is gone. The head line now has the kerb line as
  its second line. "apply" plants through `plantKerb` after every building, and its report ends with the planting
  line.
- **Everything from `local CAT` on (442) is unchanged, except these lines.** `diff` against the old file shows
  changes only at old lines 14-17, 42, 85, 176-182 (TAKEN moved), 235-257, 265-266, 364-383.

## Offline results (Lune 0.10.5, stand-ins; scratch folder `T_kerb\`, outside the project)
**For each grid:**
- **The building plan.** Old and new "dry" are compared on one stand-in place: every rect `kit.remember` took (the
  REAL `city2\55_buildings.lua` "kit"), every draw of the plan's `Random`, and the head line.
- **The buildings laid.** Old and new "apply": every `L.realBuilding` call (proto, base, front, scale), and every
  model's name, attributes (Height, Style, C2Rect) and part colours after `dress`.
- **Distances.** "Least gap" is the distance from a foot to the nearest deck edge. The stand-in decks are one box
  per chain piece of the REAL layout, trims applied.

| grid | style | buildings (plan old = new, laid old = new) | OLD kerb trees, least gap | NEW planned, least gap | left out of the new plan | planted ("apply" / "trees") |
|---|---|---|---|---|---|---|
| C (Coral Key) | beach | 626, YES, YES | 678 palms, 4.00 | 672, 6.50 | 176 a crossing's corner | 672 Palm |
| J (Jackpot City) | strip | 178, YES, YES | 282, 4.00 | 300, 6.50 | 12 corner | 300 Palm |
| TW | town | 120, YES, YES | 86, 4.00 | 90, 6.50 | none | 90 (Tree1 55, Tree3 35) |
| TE | town | 116, YES, YES | 86, 4.00 | 90, 6.50 | none | 90 |
| TN | town | 112, YES, YES | 80, 4.00 | 120, 6.50 | 10 corner | 120 |
| NH (Neon Harbor) | harbor | 574, YES, YES | 587, 2.58 (WDiag3W); 2 on no sidewalk | 816, 6.50 | 14 corner, 28 park | 816 Palm |
| EW (Summit W) | summit | 192, YES, YES | 120, 4.00 | 164, 6.50 | 11 corner | 164 (Pine1 80, Pine2 84) |
| EE (Summit E) | summit | 188, YES, YES | 120, 4.00 | 164, 6.50 | 11 corner | 164 (Pine1 74, Pine2 90) |
| ER (the ridge) | summit | 0 (no level streets, no sidewalks) | 0 | 0 | | 0 |

**What else was checked:**
- **In every new plan:** no foot is on a deck or within 6 of one, and every foot is on a Sidewalk part.
- **"dry-trees" = "dry".** "dry-trees" gives the same list as "dry", and plans no building.
- **"trees" leaves the buildings alone.** After "apply", "trees" leaves every building byte for byte as it was,
  makes no `L.realBuilding` call, and plants the same trees.
- **Summit City with no pine** (`run.luau east nopines`): 0 planned, said so, buildings unchanged.

**Each refusal was exercised** (`probe_paths.luau`, town TW with Tree1 / Tree3, Summit City with pines):

| case | result |
|---|---|
| Tree1 with solid branches 17 out at 5 up (as PropConfig.lua describes it) | 55 Tree1s dropped "it reaches over its street's lanes"; 35 Tree3s planted |
| the same branches at 14 up (over a car) | all 90 planted |
| a low 30 x 2 trunk | planted after turning, 90 / 90 |
| pines with branches 11 out at 20 up (a big pine's) | 164 / 164 planted |
| one Sidewalk part taken away, a Pole on one spot, a slip-road part 5 from one | 1 dropped for each reason |
| no Sidewalks folder | 0 planted, said so |
| "dry-trees" | writes nothing |

**Stand-ins, which are not the place:**
- the catalogue's sizes, so building counts differ from the place, but old and new saw the same;
- `Random` (a fixed LCG, logged);
- flat ground (`kit.span` 0);
- trees as boxes;
- decks as one box per piece;
- no lamps or signs.

The harness is `env.luau`, `run.luau <region> [nopines]`, `probe_nh.luau`, `probe_paths.luau` and
`compile.luau`; the outputs are `final_*.txt`. The scratch folder may not survive a reboot.

## Needs Studio (assumptions, with their lines)
- **226-233: are the pines there?** Does `ServerStorage.MapProps` still hold the North Pole pines (Pine1 / Pine2)?
  If not, Summit City gets no kerb trees, and "dry-trees" says so. Their size at `KERB.scale` 0.95 .. 1.35 has not
  been seen, and `L.EMBED` has no pine entry, so they sink 0.5 x scale.
- **`build\map\breakables.lua:46` does not know the pines.** Its `TREES = { Tree1, Tree3, Palm }`, so the kerb pines
  will NOT be breakable units, against the user's rule that every prop can be crashed into. `Pine1 = true,
  Pine2 = true` belongs there; that file is not mine. Run `breakables.lua` after "trees" for the other kinds, as
  after "apply".
- **391-410: the lane probe.**
  - It relies on Trunk parts having CanQuery on (fallprops.lua and npprops.lua set it) and on leaves having it off.
  - It works on rays every 2 studs and 1.5 high, so a branch thinner than that can slip through.
  - If the real Tree1 reaches the lanes the way PropConfig says, **most or all Tree1s in the towns will be dropped**
    at planting. Compare "dry-trees" with the planting line. Raising `KERB.inset` cannot fix this on a 12-wide
    sidewalk.
- **`90_check` "road" tests part BOXES.** A tree whose Trunk mesh box (branches up to the crown) reaches within 11 of
  a street's centre line may still be reported "in the way", even when its branches are far over a car. For a pine
  at 24.5 off the centre, that happens if its box reaches 13.5 across. Read such a report against the planting line,
  or look at the tree.
- **348: the ray down.** It assumes the grid's sidewalks are in `Map.MXLand.Sidewalks<tag>` and can be queried.
  `L.part` leaves CanQuery on.
- **351: the box at the foot.** It assumes `GetPartBoundsInBox` tests each road part's own turned box, and that the
  Deck / Barrier parts can be queried. `90_check` rays them, so they can.
- **356-363: "something stands there".** This may drop trees under things the stand-in did not have (a lamp foot,
  props of other sessions). The count is in the report line.
- **TAKEN for NH / EW / EE.** The new lots (NOTES.md:1320-1322) change those grids' building plans by design. The
  trees avoid them too once the rows are in.
- **More trees.** Neon Harbor goes from 542 in the place to 816 planned, and Summit City from 0 to 328. The parts
  per Palm or pine were not counted, so check the 1,024-stud count after.
- **Neon Harbor's 45.** Why they stood on the diagonal's decks in the place is not settled offline (see fault 2).
  After "trees" NH, a look at the diagonal settles it.

## How to run (the runner of HANDOVER.md, one lock take each, no play test running)
```lua
_G.MX_MAIN = true; _G.MX_REGION = "east"
local C = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/common.lua", true))()
return C.run("57_fill.lua", "dry-trees", "EW")   -- the plan only; then "trees" and poll _G.MX_Fill (.finished, .err, .report)
-- after: _G.MX_REGION = nil
```
- **The order.** First "dry-trees", then "trees" for EW and EE (region "east") and NH (region "west"). The other
  grids are optional: C (south), J / TW / TE / TN (main) replant their kerb trees the same way.
- **What to compare.** In `_G.MX_Fill.report`, the planted count and the drop reasons against "dry-trees".
- **Then** `build\map\breakables.lua`, and `90_check` "road" for the region.
- **"dry" / "apply" / "undo"** work as before. "apply" builds the same buildings and plants the kerb trees by the
  new rules.
