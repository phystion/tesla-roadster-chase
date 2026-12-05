# Contract X: side roads and small places (region "rural")

2026-11-22. Files only: nothing was run in Studio, nothing pushed, no file of another job edited. Every file below is new
(so no copy in `pre\X\`). Pictures: `reports\X_plan.png` (the plan: standing roads grey, the side roads coloured by
land, places, boost pads, joins; scale bar) and `reports\X_coverage.png` (the 700-stud coverage before and after).

## Follow-up (2026-11-22, after 68_rural_roads "dry" in Studio)

Studio's "dry" found three highway joins blocked and stunt parts in two roads' way; the coordinator measured what stands
(`reports\X_obstacles_from_studio.csv`: 8 stunt bays, 18 road stunt pieces, 5 roadside stops, 13 windmills, 4 banks, 9
stores). What I found and changed:

- **A fault of mine, worse than reported: the two North Spur joins were on the spur's EAST side.** The spur's chain runs
  north, so its "R" is east; MoorRoad and HeathRoad came from the west and crossed the spur to reach their nodes
  (MXNS_35, MXNS_29). My clearance check let any piece within 400 of a road's own join off the joined highway: that is
  how the crossings passed. Now only the piece that starts at the joined node is let off, and only against the joined
  road's pieces that meet that node (the same for a T's stem against its through road): every other piece keeps the half
  widths + 6 from every deck. Both joins are now on the west side ("L").
- **The obstacles are keep-clear boxes** in `tools\x_gen.py` (`load_obstacles`, read straight from the CSV): a bay or a
  stop + 40 all round, a road stunt piece + 150 along its long side each end and + 60 across, a windmill + 30, a bank or
  a store + 40. No deck, place, tree or rock inside one.
- **The join rule** (`join_rule`): an obstacle that reaches into the join's side (the deck's edge out to 150) stands 150+
  along the highway from the lanes' whole stretch (exit + reach before the node, merge + reach after); one only across
  the highway stands 150+ along from the node. Judged on every node of the Westway, the North Spur, the Eastway, Halo
  Bridge North, the beltway and the three rings: the beltway's and the rings' joins were all clear already; on the
  Westway's north side only MXWW_23 and on the North Spur's west side only MXNS_31 are free, and only with 94-stud exit
  and merge lanes (the lanes' stretch then ends 150+ from the half tube and the jump bay); no Eastway node is free on
  either side between the roadside stop at x 7,600 .. 8,363 and the one at 10,950 .. 11,714 (the two glide pieces fill
  the rest), and Halo Bridge North is covered by the loop bay.
- **The new joins:** MoorRoad starts at the Westway's **MXWW_23** (north side, lanes 94: was MXWW_33, in kickwall_2);
  HeathRoad ends at the North Spur's **MXNS_31** (west side, lanes 94: was MXNS_29 across the spur, by the jump bay).
- **What moved:** MoorRoad now runs from MXWW_23 up the coast and along the north to the cape lighthouse (its old start
  stub at MXWW_33 and its end at MXNS_35 inside the pipe bay are gone; CapeLane's line is its last stretch, so CapeLane
  is gone as a road). HeathRoad leaves MoorRoad in a T at (-6527, -960). FieldRoad's Eastway end is gone: MillRoad carries
  on along FieldRoad's old line to the beltway (C2BS_50). BayRoad and its pier lane are gone with their three places
  (BayFarm, BayLookout, BayPier): that land (between the Eastway and the south coast east of Halo Bridge North) has no
  free join, and a side road may not cross a highway.
- **The town joins' sidewalks** (SidewalksTW 5 parts, SidewalksTE 4): 10_clear's beds do not move sidewalks, and they
  need not move: 50_sidewalks lays a dead end's strips along its street up to the deck's end and none across it; the side
  road starts at that end, 36 wide there (the street's width), so the strips stand beside its first studs, not on them
  ("dry" counts them because its box is the deck + 8 each side and reaches a stud back past the start). The road must
  start AT the dead end (its deck meets the street's deck); `68_rural_roads` "check" (a car's box over each lane) proves
  the lanes clear after building.
- **The RoadStuntsmain 14 parts and StuntBaysmain 17** in the roads' way were the old MoorRoad start (kickwall_2), its end
  (the pipe bay) and HeathRoad's crossing (the jump bay): all three are gone with the new joins.
- Numbers now: 27 roads, **156,256 studs**, 65 places, 23,921 parts, 55 lights, uncovered 4.68 %. All my checks are at
  0 again (below). The real ground: see "Laying the levels on the real ground".

## Follow-up 3 (2026-11-23: the houses at full size, the game's boost pads, MillRoad's ground)

Testers found the buildings irregular in size: the houses were too small beside everything else. The towns' house stood
at x0.7 in hamlets (its door 5.3, shorter than a player) and at x0.8 as a farmhouse, and the part-built cottages,
barns and sheds followed the same small scale.

**What changed:**

- **Every house at full size.**
  - The towns' house (`ServerStorage.MXKit.House`) stands at scale 1: 62.5 x 73.75, its door 7.6.
  - Part-built houses get a door of 4 x 7.8 and a storey of 10.5: windows 3.6 x 4.6 on every floor (sills 3.2 over
    it), the porch roof over the door, the porch 4.4 deep. All are one storey but the farmhouse.
  - The sizes, w x d:

    | building | now | was |
    |---|---|---|
    | hamlet cottage | 32 x 24 | 24 x 18, 11 tall |
    | farmhouse (part-built: desert or no kit) | 36 x 28, two storeys | 30 x 22 x 12 |
    | ranch house | 38 x 28 | 34 x 24 x 11 |
    | ranch shed | 26 x 20 | 22 x 18 x 10 |
    | orchard stand | 26 x 18 | 22 x 14 x 9 |
    | mast hut | 18 x 14 | 14 x 12 x 9 |
    | drive-in hut | 20 x 16 | 16 x 12 x 9 |
    | scrapyard office | 24 x 18 | 20 x 14 x 9 |
    | lighthouse cottage | 24 x 18 | 18 x 14 x 9 |
    | saw house | 26 x 20 | 26 x 20 x 12 |
    | harbour shed | 28 x 22 | 28 x 22 x 12 |
    | beach hut | 16 x 14 | 12 x 10 x 8 |

  - Kept as they were, their doors already tall enough: the quarry's crusher (a 14-tall hall, its door now 7.8),
    barns (doors 11.5 and 10 tall), silos, the water tower, the mast, the lighthouse tower and the lifeguard tower.
- **The ten row hamlets are 100 deep** (were 70 to 90) so the towns' house fits (14 before its front for the fence).
  This is in `tools\x_design.py`, with `layouts\rural.lua` and the plan picture written again with the same heights
  file.
  - Generator: problems 0. Every place still clears every deck, the shore, the keep-clear boxes, the quest spots and
    its neighbours by the same rules.
  - Only those ten places' depths changed in the layout. The roads are unchanged: the road data trial reads src's
    block = this layout's and the slip rows = this layout's, 0 failed.
- **Re-fitted so nothing overlaps.** Each place has a room: the footprints of everything placed in it (buildings with
  their eaves, porches, fence lines, trees, lamps, props, the quarry's heap and pit, the boats).
  - A house goes only where it and its fence fit: 8 clear between eaves, 4 inside the place. A towns' house that
    does not fit is tried as a cottage; a cottage that does not fit is left out, with the reason in the report's
    "left out" line. Trees, lamps, bales, barrels, crates and wrecks also go only where they fit.
  - **Rows** put the towns' houses in the middle, with gaps of at least 12 between houses.
  - **Greens** put their back row (the towns' houses) with fronts in one line, and two cottages a side 46 apart.
  - **Crescents** hold cottages only, on an arc of ±70° with as many as fit 58 apart.
  - **Farms** make the yard deep enough for the house (6 behind it) and plant the trees beside the house or behind
    the barn.
  - The orchard stand moved 6 back (its porch inside the place), with its crates beside it. The scrapyard's office is
    placed first and its wrecks, crate stacks and barrels round it. The quarry's barrels stay off the heap and the
    pit, and the boatyard's crates off the boats and the shed.
- **Houses per hamlet (standing / asked):**

  | hamlet | houses | towns' houses |
  |---|---|---|
  | WestmoorGreen | 6 / 6 | 2 |
  | HeathRow | 5 / 5 | 2 |
  | MidHamlet | 5 / 5 | 0 (crescent) |
  | SaltRow | 4 / 5 | 2 |
  | OrchardCross | 5 / 6 | 0 (crescent) |
  | MillRow | 5 / 6 | 2 |
  | CoastGreen | 6 / 6 | 2 |
  | UplandRow | 5 / 5 | 2 |
  | LighthouseRow | 4 / 4 | 2 |
  | BrookRow | 4 / 4 | 2 |
  | NorthNets | 5 / 5 | 2 |
  | WestGreen | 6 / 6 | 2 |
  | PassCabins | 4 / 4 | 2 |
  | SnowCross | 5 / 5 | 2 |
  | PineCabins | 4 / 4 | 2 |
  | SurfShack | 3 / 3 | 1 |

  Three houses fewer than asked: SaltRow and MillRow (the row's width) and OrchardCross (the arc). That gives 38
  towns' houses (27 in hamlets, 11 on farms), where 42 stood at the small scale.
- **Boost pads, the game's own** (contract F2's rule).
  - One pad per row: a clone of a `Map.LoopBoosts` Model (the plate `BoostPad` 20 x 0.12 x 26, tag RaceBoost,
    MaxAngle 60, and its six `Chevron` parts), named `Boost01` .. `Boost46`, its `Loop` attribute cleared.
  - Each is centred on the 28-wide road, since a pad boosts either way along it (RaceFeatureController: within
    MaxAngle of its arrow or of the reverse). Its arrow runs along the road, its plate's top sits 0.07 over the deck
    (its plate 0.05 into the deck), and it follows the deck's slope.
  - That makes 46 pads of 7 parts (322 parts), where 92 bare plates stood two to a road.
  - The next "apply" lays them this way, so F2's "pads" should find them done (its "check" shows it).
- **MillRoad's two spots stay down.** The spots at (5127, -1972) and (5130, -1964) were in the ground the places' boxes
  kept from before them. In every box "apply" writes and every box "undo" pastes back, ground within 16 of one of this
  region's deck lines that stands over the deck's plain (0.6 under its top) is cut to that plain. The 16 (half width
  + 2) is 68_rural_roads.lua's own band: the bed under the deck and its plain 2 beyond the edge. The shoulders beyond
  it are left alone. The cut is never raised and never kept for undo, and both "apply" and "undo" report the count.
- **What the Studio rebuild taught** (`stage_readback\rural_redo_done.lua`):
  - The last pass reported "rays did not catch up in 10 s", so it settled by the record. In a few yards the real
    surface stood 0.4 to 0.9 off the record: 19 harbour props sank 0.6 to 0.8, and two mast huts floated 0.36 and
    0.48.
  - Rays now count as caught up when, at each box's most-changed column, the ray is nearer the new top than the old
    one (waiting up to 20 s). The report gives how far the rays stood from the record there.
  - The last pass then settles every prop by rays, and lets a building down when its foot stands more than 0.25
    above the lowest ground under its footprint (nine points): its foot ends 0.2 under, kept level.
- **The check gains "overlapping":** no two buildings' footprints meet by more than 0.3, and no prop, fence panel,
  lamp pole, bench or tree trunk stands more than 0.3 inside a building.

### Follow-up 3's counts

**Places "apply"** (the full stand-in on the real ground, the roads graded first):

- 65 places, **168 buildings** (171 before): 38 of them the towns' house at scale 1, the rest part-built at full size.
- 2,024 props, 1,738 trees, 360 rocks, 46 boost pads.
- **17,963 parts, 55 lights** (before: 18,696 parts, 55 lights).
- With the decks and STOP signs: **23,228 parts, 55 lights** (budgets 30,000 and 400).
- The densest 1,024 circles hold 1,308 / 1,065 / 1,058 / 1,023 / 720 / 701 of the region's own parts, with 1 or 2
  lights each (budget 3,500 and 40).
- "dry" counts 47 parts more (2,071 props): a dry run cannot see its own boxes' ground, so its fences split
  otherwise.

**The stand-in's check, real ground:**

- **"check":** 5,665 props, 0 not crashable, 168 buildings, 3,667 judged: **0 floating, 0 sunk, 0 overlapping, 0
  within 2 of a deck, 0 problems.**
- **Dense audit:** 0 off the ground. Fence panels (1,230): the highest point 0.06 under the ground, the deepest 0.49
  under. Buildings: no gap at any footprint point, at most 1.00 into the yard.
- **Pads:** 46 of 46 are the game's pad, centred on the road within 0.003, their tops 0.07 over the deck.
- **MillRoad:** the two spots were set up again before the places. The places' "apply" and "undo" each cut them,
  and add no ground over any deck. The other samples over a deck are the stand-in's own grading leftovers, outside
  every place's box: 17 samples before the spots were set up, 19 with them, 15 after "apply" and after "undo". The
  columns cut over the decks: 172 in "apply", 74 in "undo".
- **Upright cylinders:** a standing silo and barrel pass; lifted 1.0, both are flagged.
- **Faults injected:** 2 floating, 1 sunk, all caught.
- **Undo:** "undo" and "grade-undo" leave 0 columns changed.
- **Result:** 0 failed (`tools\x_smoke.luau`, on the real ground and on the bumpy one).

**Bumpy ground (slopes up to 25 %):**

- 168 buildings, 2,187 props, 18,120 parts.
- "check": 5,828 props, 3,830 judged: 0 floating, 0 sunk, 0 overlapping, 0 problems.
- 2 harbour boats are left out because the bump field dries the water at their spots (the stand-in's ground only).

**What to run in Studio** (with `_G.MX_REGION = "rural"`):

1. `68_rural_places.lua`: "undo", then "apply" as its own command, then "check". The undo's report line ends with
   the columns it cut over the decks. The apply report's last-pass line should read "rays hit the new ground ...:
   settled by rays". Its "left out" line names the three houses not built (SaltRow, MillRow, OrchardCross) and why.
2. `build/map/breakables.lua`, then `80_ridewalls.lua` "apply".
3. `68_rural_roads.lua` "check": expect 0 terrain over a deck, MillRoad's two spots included.

Nothing else is needed: `layouts\rural.lua` (the ten deeper rows) is what the builder loads. A later `75_map.lua`
"apply" for the south draws the new footprints on the maps.

## Follow-up 2 (2026-11-22, after the build's checks: `stage_readback\rural_checks_after_build.lua`)

**The three "deck off its node line" points:**

- **QuarryLoop (-1263, -3217) 0.08: the check's tolerance, no step.** It lies on piece 16 of 46, a chord of a bend that
  climbs. 40_roads lays a piece with a mitred end as two triangles of wedges, and where the piece climbs while it bends
  they fold along their diagonal: a crease 0.08 off the straight node-to-node line, with no edge. `68_rural_roads`
  "check" now allows 0.2 on mitred pieces and 0.05 on box pieces (each message says what was allowed there).
- **OrchardRoad (2348, -2961) 0.12 and SaltPanLane (-10954, 1892) 0.08: real steps.** They are 11 and 9 studs from
  each road's dead end, where the last piece climbs to the end (1.4 % and 1.2 %). 40_roads lays the round end pad
  level, 0.03 under the deck at the end, so behind the end the pad's top stands over the climbing deck (up to 0.16 at
  14 back): a lip under the wheels. **New `68_rural_roads` modes "pads-dry" / "pads" / "pads-undo":** "pads" tilts
  each end pad whose last piece climbs to the end (3 of the 12: OrchardRoad, SaltPanLane and UplandRoad at 0.1 %) into
  the deck's own plane, 0.03 under it. A level or falling end stays level: its top is already under the deck behind
  the end, and tilted it would dip under the graded ground beyond. The old CFrame is kept (attribute PadCFrame0) for
  "pads-undo".

**Why props floated (three causes, the first from Studio, two more found by the stand-in):**

1. A ray does not see terrain written a moment before. WriteVoxelChannels changes the voxels at once, but what a ray
   hits (the terrain's collision) changes only frames later. MidHamlet's fences were placed on the old ground right
   after it was cut 11 deep.
2. A later place's yard shoulder reshaped the ground under an earlier place's fences, a bench and a building. Places
   may stand 30 apart, and a shoulder reaches 24 to 40.
3. A near-empty cell (occupancy 0.001) above a cut column was never cleared, because the change test was "> 0.001".
   In Studio that sliver rounds to nothing, but it is now cleared.

**What changed in `68_rural_places.lua`:**

- **`ground(x, z)`** reads the columns this run wrote (`written`: each 4-stud column's new top, the top cell's centre
  + 4 x its occupancy), blended bilinearly between column centres. It uses a ray only where nothing was written.
- **A built place owns its ground** (`claimed`): its footprint and the strip before it (its drive's). No later
  place's shoulder changes them.
- **Every prop settles by its foot** (`footPoints`), and each point is judged against the ground under that point.
  The foot is a block's lowest face (corners and middle), a standing cylinder's lower disc, a lying cylinder's lowest
  line, or a ball's lowest point. The highest foot point sits a set depth under the ground: 0.3 for crates, barrels and
  the like, 0.35 for rocks, 0.4 for trees, lamps and umbrellas, 0.1 for bench legs. The deepest point goes no more than
  0.55 under. The details:
  - Resting props (crates, rocks, wrecks, bales, logs, troughs) are first turned with the ground's slope. An upright
    prop on ground too steep for it leans with the slope.
  - Fence panels are laid by their bottom edge, 0.3 under the ground at each end's own spot. A panel is split in two
    where the ground at a quarter, the middle or three quarters is 0.15 off its line, down to 3 studs.
  - A stacked crate stands on the top face of the one below and follows its turn. The sawmill's upper logs follow the
    bottom row.
  - Rocks tilt at most 0.12 at their edges, and wrecks lean at most ±0.05.
- **The last pass:** once everything is built, "apply" waits until rays hit what it wrote (it checks each box's
  most-changed column, for up to 10 s). It then settles every prop again by rays, on the same ground "check" reads,
  and lays again any fence panel that is off (more finely: checked at every eighth, split down to 1.6 studs). Its
  report says which ground it used. "apply" also waits 1 s after its own undo, so rays see the pasted-back ground.
- The harbour no longer puts a bollard in the pier's mouth, where it stood inside the deck.

**The check (`68_rural_places` "check"):**

- **Buildings:** the lowest point of any of its parts, using each part's own turned box (an upright cylinder counts
  by its end, never by the model's box), is compared with the ground at nine points of the footprint (corners, side
  middles, middle). A gap over 0.3 counts as floating; more than 3 under means the yard is not level under it.
- **Props:** every foot point is compared with the ground under it. Over 0.3 counts as floating and more than 0.6
  under counts as sunk. Fence panels are checked along their whole bottom edge every 1.5 studs. Trees are checked by
  the trunk's lowest point at the tree's own spot, because a trunk mesh's box includes its branches.

**The stand-in (`tools\x_smoke.luau`), and what was wrong with it before:**

- This Lune's `CFrame.lookAt` and `CFrame.new(at, to)` return a transposed rotation. Every sloped fence panel came
  out turned off its line and level, so the stand-in's earlier fence results were wrong. The builders now get the
  Roblox rule, built on `CFrame.fromMatrix`.
- The ground between column centres is now bilinear, as smooth terrain is, not a 4-stud step.
- Stale rays are modelled per column, written since the last frame.
- Optional arguments: "bumps" adds a rolling field of slopes up to 25 % over the whole ground, "quick" skips the
  roads' grading.
- An independent dense audit checks every prop's foot on a 5 x 5 grid, discs at 9 points, fence edges every
  0.5 stud, and buildings over a 7 x 7 footprint, all against the voxels.
- An upright silo (its model's pivot the drum's turned frame) and a standing barrel must pass; lifted 1.0, both must
  be flagged.
- The end pads are tilted and put back.

The counts are in "The stand-in's counts" below.

### The stand-in's counts (after this follow-up)

**Full run on the real ground** (the dump's; the roads graded first). Result: **0 failed**.

- **End pads:** 3 of 12 tilted. Laid level, each stood up to 0.163 over the deck behind it; tilted, each sits exactly
  0.03 under the deck plane from 0 to 12 back. The 9 level or falling ones are left level, and "pads-undo" puts all
  of them back.
- **Grading:** 1,812 stretches.
- **Places "apply":** 65 places, 171 buildings, 1,990 props, 1,754 trees, 360 rocks, 92 boost pads; 18,696 parts,
  55 lights.
  - The last pass settled by rays: 0 props settled again, 0 panels laid again.
  - No column was kept from a later yard.
  - The builder's record matches the voxels: 98,863 columns, 0 differ.
- **Dense audit:** nothing off the ground.
  - Fence panels (1,195): the highest point 0.06 under, the deepest 0.49 under.
  - Rocks (360): the deepest point 0.55 under. Crates, barrels, bollards, bales, wrecks, logs, troughs, speakers and
    telescopes are all within limits.
  - Lamps (41) and umbrellas (14) sit 0.40 under, bench legs 0.10, trees (1,754) 0.40.
  - Buildings (171): no gap over 0.12 under any of 49 footprint points, at most 1.00 into the yard.
- **"check":** 5,663 props, 0 not crashable, 171 buildings, 3,648 judged: **0 floating, 0 sunk**, 0 within 2 of a
  deck, 0 problems.
- **Upright cylinders:** a silo (its pivot the drum's turned frame) and a standing barrel pass. Lifted 1.0, both are
  flagged (+2).
- **Faults injected:** a fence lifted 1.0, a crate sunk 1.0 and a tree lifted 0.8 read 2 floating and 1 sunk.
- **Undo:** "undo" and "grade-undo" leave 0 columns changed.

**Full run on bumpy ground** (±6 every 75 studs: slopes up to 25 % everywhere off the yards). Result: **0 failed**.

- 2,158 props, 18,858 parts. The last pass laid 1 panel again.
- Dense audit: nothing off the ground. Fence panels (1,363): the highest point 0.05 under, the deepest 0.54 under.
  Rocks: the deepest point 0.58 under.
- "check": 5,831 props, 3,816 judged: 0 floating, 0 sunk, 0 problems.
- The cylinder and fault tests pass as above.

**Road data trial (`tools\x_net.luau`):**

- src's RoadNetwork holds this layout's block and slip rows exactly.
- 19 / 19 slip rows resolve, 18 / 18 T stems STOP, 27 / 27 roads route from Downtown, 0 failed.
- All three files compile.

**What to run in Studio** (with `_G.MX_REGION = "rural"`):

1. `68_rural_roads.lua`: "pads-dry", then "pads", then "check".
2. `68_rural_places.lua`: "undo", then "apply" as its own command. Its report's line should read "the last pass
   (rays hit the new ground after N waits: settled by rays)". Then "check".
3. `build/map/breakables.lua`, then `80_ridewalls.lua` "apply".

## Laying the levels on the real ground (the coordinator's command)

The dump the tools need is at a fixed path: **`tools\x_dump\`** (world.json, height32.f32, land32.f32, region32.u8,
dist_before.npy: the four standing layouts and the road data as they stood, dumped before the city reworks began; nothing
loads a layout). In Studio, with `_G.MX_REGION = "rural"`: `C.run("68_rural_roads.lua", "heights")` returns the JSON as
its FIRST value (the ground under every road's dense samples, 19,574 of them; its second value is a note). Saved as
`stage_readback\rural_heights.lua`, then from the `[update 2 tree\map-expansion\` folder:

    python -I tools\x_out.py tools\x_dump --heights stage_readback\rural_heights.lua --write --png

It prints the per-road numbers, `problems: 0 (roads 0, places 0); levels on the ground of ...` and `roads levelled on the
heights file: 27 of 27`, then writes `layouts\rural.lua`'s data block (only the levels, the boost pads' heights and the
places' road levels change: the plan is the same) and the two pictures. With a problem it writes nothing and says so
(`NOT WRITTEN`). Proved offline with a stand-in file of the same 19,574 samples (the dump's ground + 0.37): all 27
roads took it, 0 problems. Run "heights" before "grade" (it reads the ground as it stands).

## What stands in the files

| file | what |
|---|---|
| `layouts\rural.lua` | the region "rural" (`_G.MX_REGION = "rural"`): 27 side roads as chains (root `MXRural`, kind "road", 28 wide, 2 lanes, speed 45, **traffic = false**, no lamps, no barriers), 19 exit + merge sides (`W.Slips`, each with its own lane lengths), 46 beds for 10_clear (`W.Beds`: the roads' lines, and at each highway join the barrier opening), the 65 places (`W.Places`), 1,450 grove trees (`W.Trees`), 360 rocks (`W.Rocks`), 46 boost-pad spots (`W.Boosts`: one game pad each, centred on the road), 6 count spots (`W.Spots`), its road data block `MX RURAL` right after `-- MX SKY END`, node prefix `MXRU_`. Its own asserts (a load that passes has them all): names, every node at one place, pieces >= 12, grades <= 8 %, each slip join's first edge >= 104 and level, every T's through stretch level. The data block between `-- DATA BEGIN` / `-- DATA END` is written by `tools\x_out.py`: never by hand. |
| `68_rural_roads.lua` | the roads' ground and checks: `dry` (real ground under each line vs its levels; what stands in each road's way; what stands in each highway join's ramp corridor), `heights` (the real ground under every road's dense samples, JSON), `grade-dry` / `grade` / `grade-undo` (the ground under and beside every deck, each stretch kept by `Terrain:CopyRegion` in `ServerStorage.MXRemoved.RuralTerrain`), `pads-dry` / `pads` / `pads-undo` (the end pads on a deck climbing to its end tilted into the deck's plane), `check` (decks on their node lines: 0.05 on box pieces, 0.2 on mitred ones; no terrain at or over a deck, every join's two surfaces level, a car's box free over each lane every 8 studs). |
| `68_rural_places.lua` | the places, groves, rocks, boost pads and the T's STOP signs: `dry` (everything built into a folder that is never parented: the real counts), `apply`, `undo`, `check` (every prop crashable, every building a Model with C2Rect standing on its yard at nine footprint points, every prop's foot points within 0.3 over .. 0.6 under the ground under each, nothing standing in a building, nothing within 2 of a deck, counts within 1,024 of `W.Spots`). "apply" and "undo" cut any ground over this region's decks in the boxes they write or paste back. Owns `Map.MXBuildings.Rural`, `Map.MXLand.Rural`, `Map.MXLand.StopSignsRural` / `SignalsRural` (the latter empty: no lights); records in `ServerStorage.MXRemoved.RuralPlaces`. |
| `tools\x_design.py` | THE DESIGN: every road's joins and control points (and lane lengths where not 110), every place. Change this, then run `x_out.py`. |
| `tools\x_geom.py`, `x_gen.py`, `x_out.py` | the generator (fillets, levels on the ground, the checks incl. the obstacles and the join rule, place frames, groves, rocks, boosts, budget, coverage, the data block, the pictures). |
| `tools\x_dump\`, `x_dump.luau`, `x_lib.luau`, `x_coverage.py` | the dump (fixed, see above), the tool that made it, the Lune loader, the coverage measure. |
| `tools\x_net.luau` | the road data trial: the block and slip rows 60_world.lua would write, put into src's RoadNetwork and run. |
| `tools\x_smoke.luau` | a stand-in run of both builders, every mode, in a fake place on the dump's ground (`lune run x_smoke.luau <dump folder> [bumps] [quick] [all]`): smooth terrain between column centres, rays a frame behind the voxels, a correct `CFrame.lookAt` for the builders, the end pads, a dense audit of every prop and building, the upright-cylinder and fault-injection tests. |

## The numbers

| | |
|---|---|
| side roads | 27 roads, **156,256 studs** (the contract expected 80,000 .. 130,000: see "Length") |
| joins | 19 exit + merge sides on 7 highways (Westway 1, North Spur 1, beltway north 3, beltway south 3, Neon Harbor's ring 3, Summit's ring 4, Coral Key's ring 4), 5 town-street dead ends (the west town 3, the east town 2), 18 T's between side roads (each stem with a stop line and a STOP sign), 12 ends at places |
| places | **65**: 16 hamlets (76 houses, all at full size: 27 of them the towns' house at scale 1, 49 part-built cottages; 3 fewer than asked, see Follow-up 3), 11 farms (the towns' house at scale 1 each), 4 orchards, 2 ranches, 6 harbours, 4 lookouts, 4 radio masts, 4 lighthouses, 3 water towers, 3 boatyards, 2 drive-ins, 2 beach-hut rows, 1 quarry, 1 scrapyard, 1 sawmill, 1 lifeguard tower |
| parts | **23,228** (follow-up 3): decks 5,229 (x_out.py's count of city2/40_roads.lua's boxes and wedges), STOP signs 36 (18 x pole + plate), and the places with their groves, rocks and pads **17,963** (the stand-in's "apply", 68_rural_places.lua's own count: 168 buildings, of them the towns' house 38 x 268; 2,024 props; 1,738 trees; 360 rocks; 46 boost pads of 7 parts). x_out.py's own estimate 24,281. Budget 30,000 |
| lights | **55** (one lamp per place yard / green / pier, a beacon per mast and lighthouse; no road lamps); budget 400 |
| densest 1,024 circle | x_out.py's estimate (decks counted): **1,793 parts, 3 lights** at (4664, -7300) (Coast Green + North Farm); the stand-in's places there 1,308 parts, 1 light. Budget 3,500 / 40. The six densest are `W.Spots` (90_check.lua "count", 68_rural_places.lua "check") |
| ground | the stand-in's `grade` (on the dump's ground): 1,812 stretches, 5.9 M studs^3 cut (most of it the bed 1.2 under each deck: the mainland's rule), 1.6 M filled, no column left alone |
| 700-stud coverage | uncovered and not excused: **150,390 -> 17,531** points of 32 x 32 (**40.11 % -> 4.68 %** of the dry land); covered 50.86 % -> 91.07 % |

### Coverage per land (uncovered, not excused: before -> after)

| land | dry points | before | after |
|---|---:|---:|---:|
| the mainland | 205,390 | 82,722 (40.3 %) | 8,618 (4.2 %) |
| the west land | 64,621 | 30,218 (46.8 %) | 4,706 (7.3 %) |
| the east land | 60,515 | 24,175 (40.0 %) | 2,416 (4.0 %) |
| Coral Key | 44,393 | 13,275 (29.9 %) | 1,791 (4.0 %) |

Excused (the contract's): Summit's ridge where it slopes over 8 % (281 points after) and beach strips under 250 wide
(10,892 after); the old map's box is counted apart (4,791 after: not this job's). Measured on the layouts' own ground
(`tools\x_coverage.py`: a point counts when it is within 700 of a deck's edge, of any road as built, or of a place's
footprint; decks 30+ over the ground do not count: Cloud Nine's). What is left (red in `X_coverage.png`): coastal strips
250 .. 500 wide outside the coast roads (most of the west land's), a few pockets inside the mainland's loops, and since
the follow-up the land south of the Eastway east of Halo Bridge North (no free join there).

### Length

156,256 studs is over the expected 80,000 .. 130,000. The coverage target asks for it: the land to cover before was 154 M
studs^2, a road covers a band 1,428 wide, so perfect packing would need 108,000 studs; every road also has to join at
both ends, keep 200 off the rings, clear of the cities, the old map and what stands, and bend with the ground, and the
coasts waste half a band. The roads that buy least (each one's own coverage, per 1,000 studs): WestLink 0.09 M studs^2
(kept: the west loop's through route to the ring), CoveDrive 0.12 (the harbour's lane), BrookLoop 0.39, CapeRoad 0.62.
Dropping BrookLoop, QuarryLoop and CoveDrive (and their 4 places) would save about 8,900 studs; 130,000 would give back
about a fifth of the coverage gained. Left as it is: the planning session's call (`tools\x_design.py`, then
`x_out.py --write --png`).

## Choices I took (the recommended ones)

1. **Width 28, kind "road"** (RoadNetwork's DIRT_WIDTH, the narrowest the road data names; kind "dirt" has no deck of its
   own in city2/40_roads.lua and no traffic rules: "road" is drawn and checked like every street). Two lanes, speed 45,
   the game's asphalt and street paint (edge lines, double yellow), **no lamps, no barriers**.
2. **Levels**: the ground under the line smoothed over 200 studs, the deck's node line 0.2 over it; grades at most 7 %; a
   fixed level over each join's straight + 40. Biggest cut on the dump's ground 13.1 (BrookLoop), fill 8.4 (Studio's
   "dry" read up to 14.7 / 8.6 there on the real ground: "heights" lays the levels on it).
3. **Bends**: fillets of radius up to 420 (PassRoad 520), less only where a leg is short; arcs in chords of 44.
4. **Highway joins** (19): the road's first piece square to the highway from its node on the road's own side, straight
   for 160+ and level, its first edge 104 or longer (RoadNetwork caps the lanes' reach to 0.8 x it - 2); the exit and
   merge lanes 110 / 110 (94 / 94 at MXWW_23 and MXNS_31), reach 80; at a road's start the deck begins 1 inside the
   highway's edge, 0.05 under it (lowStart, as the sky road leaves the Coast); at its end it abuts the edge (the slip
   roads' nose barrier stands over the joint); the highway's barrier opened over 2 x (14 + 10) along the road's line (a
   bed's `leaves`, 10_clear.lua). Every join judged by the coordinator's rule against what Studio measured.
5. **Town street joins** (5): straight on from a dead end of the west / east town, 36 wide at the node narrowing to 28.
6. **T's** (18): the stem square to a straight of the through road 60+ from its bends; the through road level 44 studs
   each way (a node at each end of that stretch) and unpainted over the mouth; the stem's stop line; a STOP sign by City
   2's builder (RoadNetwork.approachControl: all 18 stems "stop", the through roads not).
7. **Road ends** (12): each at a place (its drive), with a round pad of the road's width to turn on (endPad 14); the
   3 whose last piece climbs to the end (OrchardRoad, SaltPanLane, UplandRoad) have it tilted into the deck's plane by
   `68_rural_roads` "pads" (laid level, it stood up to 0.16 over the deck behind the end).
8. **Places**: style by land (mainland grass, the desert round Jackpot City, west harbour, east snow, Coral Key beach):
   walls, roofs, trims, yard ground. Buildings: the towns' house (`ServerStorage.MXKit.House`, x0.7 in hamlets, x0.8 as
   farmhouses), and part-built ones (cottage, barn with a gambrel roof, silo, water tower, mast, lighthouse, screen,
   shed, lifeguard tower). No Creator Store model; nothing from outside the place.
9. **Ground**: under each deck bare and 1.2 under the plain's level (the mainland's cuttings' rule), to 2 beyond its edge
   at the plain's level, then a shoulder 3 x the height it makes up (6 .. 48) back to the ground as it was; never within 8
   of a standing deck. Places: yards and buildings level with their road's plain, the same shoulders; fields and
   orchards on the ground as it is; drives, yards, crop rows, quays, the drive-in lot as the ground's own material (no
   part, nothing to step over; every material one terrain takes).
10. **Crashable**: fences (12-stud panels), crates, barrels, hay bales, wrecks, logs, rails, speaker posts, bollards,
    rocks: single parts tagged Breakable with a Kind (Fence / Crate / Cone: escapes.lua's way); trees, lamps, benches,
    umbrellas: Models the breakables pass knows by name.
11. **Groves**: 1,450 trees (cap) 32 .. 120 off a deck's edge in a slow pattern along each road (fall trees on grass and
    in the west, pines in snow, palms on the beach, none in the desert: rocks there); 360 rocks in clusters; none in an
    obstacle's box (+ 12).
12. **Boost pads**: the game's own pad (a Model of Map.LoopBoosts: its plate and six chevrons), one centred on the road
    (it boosts either way) mid-piece on a straight of 320+, 2,400+ apart along a road: 46 (follow-up 3; until then a bare
    plate on each lane, 92).
13. **Harbours** at the ends of short lanes square to the shore, so the pier runs straight out (125 .. 135 long).
14. **No map data of its own**: the world map and minimap draw every RoadNetwork edge (MapLayers), so the roads show
    after "net"; no road names (no `W.Map`: 75_map.lua not edited).

## Not 1:1 (the nearest thing the game has, and what differs)

- Side roads: nearest the towns' streets; these are 28 wide not 36, unlit, unwalled, curving with the ground over
  kilometres, with T's, STOP signs and round end pads, and no AI traffic.
- Hamlets: nearest the towns (57_fill "town"); 3 .. 6 houses round a green, on a crescent or in a row on one road, two
  towns' houses among part-built cottages in the land's style, picket fences, a lamp; no street grid.
- Farms: nearest Map.MXLand.Farm (a Creator Store farm, 3,240 parts); here a gambrel barn, a silo, the towns' house as
  farmhouse and crop rows of ground material behind crashable fences, about 340 parts.
- Orchards: nearest the roadside groves; trees in a fenced grid with a fruit stand and crates.
- Ranches: nearest the farms; an adobe house, a corral, a trough, the desert's look.
- Harbours: nearest Neon Harbor's docks; a quay of ground, a wooden pier on piles with crashable rails, two boats, a shed.
- Lookouts: nearest the roadside stops; a paved platform with a rail, benches and a telescope post.
- Quarry: nearest the stunt bays' aprons; a pit dug 9 into the ground with a ramp down, a gravel heap, a crusher.
- Water towers, radio masts (a night beacon), lighthouses (lit at night), drive-ins (screen, speaker posts), the
  sawmill (open shed, log piles), beach-hut rows, the lifeguard tower, boatyards (boats on cradles): none in the game.
- Scrapyard: nearest Downtown's alley breakables (escapes.lua); a fenced yard of crashable wrecks, crate stacks, barrels.
- Groves: nearest 58_roadside's; along side roads, per land (pines, palms), none in the desert.
- Rocks: none in the game as props; crashable boulders in each land's stone.
- Boost pads: the game's own pad (59_fun.lua's on the highways), here on side-road straights.

## Checks run offline (with counts)

- **The design** (`python -I tools\x_out.py tools\x_dump`): **problems: 0 (roads 0, places 0)**. Roads: no two decks
  within their half widths + 6 but a stem's first piece at its own T; no side road within half + 6 of any standing deck
  but its first piece at its own join (the joined highway included); none in an obstacle's keep-clear box (sampled every
  4 studs, the deck's half width added); the join rule at all 19 highway joins; 200+ off the rings and the beltway but
  at its own join; every node out of the keep-clear boxes (the old map + 320, Jackpot City + 250, Neon Harbor's ring +
  250 and its docks' apron, the three towns + 120 / 150, the farm + 500) but within 400 of its own join; 120+ inland;
  T's on straights 50+ from bends; grades <= 8 %; pieces >= 12. Places: footprints 8+ off every deck (14+ off their own
  road's but at a road end), 15+ inland, out of the keep-clear boxes and the obstacles' boxes (edges and a 5 x 5 grid of
  the inside), 60+ off the quest spots, apart; harbour piers <= 300, ending 60+ off the shore, 12+ off every road.
- **The layout** (Lune, `tools\x_net.luau`): `layouts\rural.lua` loads and its asserts pass; the road data trial (the
  block: 1,797 new nodes, 27 chains; 19 slip rows, put into src's RoadNetwork as 60_world.lua puts them, the module run):
  all 2,607 old nodes unchanged; every edge of this region traffic = false; **19 / 19 slip rows resolved** (exit and
  merge edges found; 94 at MXWW_23 and MXNS_31 as given; at C2BN_66 capped to 91 by the beltway's 116-stud edges);
  **18 / 18 T stems STOP**, no through road stops; **27 / 27 roads routed from Downtown** (the longest 26,406 studs); the
  WorldBounds line "net-undo" writes back is the one standing (the sky's). 0 failed.
- **The builders** (Lune stand-in, `tools\x_smoke.luau`: the real layout, the dump's ground, fake instances, rays and
  voxels, nothing in the way): every mode of both runs to its end, **0 failed**. 68_rural_roads: "heights" 19,574 samples;
  "dry"; "grade" 1,812 stretches (1,811 written, 0 columns left alone, every voxel material one terrain takes);
  68_rural_places "apply": 65 places, 171 buildings, 1,990 props, 1,754 trees, 360 rocks, 92 pads, 18,696 parts, 55
  lights, 260 ground boxes ("dry" counts 31 panels more: a dry run cannot see its own boxes' ground, see Follow-up 2);
  "check" on the result: 5,663 props, 0 not crashable, 171 buildings, 3,648 judged on the ground under each foot point:
  0 floating, 0 sunk, 0 within 2 of a deck; "undo" and "grade-undo": 0 ground columns left changed; the same on a bumpy
  ground with slopes up to 25 %, and the dense audit, the upright-cylinder and the fault tests (Follow-up 2). (The
  stand-in does not run city2/45_signals.lua: the 18 STOP signs are proven by the road data trial above.)
- **The heights path**: a stand-in heights file (19,574 samples) through `x_out.py --heights`: 27 / 27 roads on it, 0
  problems.

## What cannot be checked offline (and what checks it in Studio)

- What stands at each highway join beyond the measured list: 68_rural_roads "dry" lists every join's ramp corridor again
  (all 19 should read "clear").
- The real terrain under the roads (berms, the stops' FillBlock, Halo City's levelled hill): "dry" prints the most it
  cuts and fills per road; "heights" + the command above lays the levels on it before anything is built.
- The towns' house at x0.7, the part-built buildings, the colours, the pads' look; the ride-walls pass on them.
- The exit and merge lanes as sliproads.lua lays them (pieces, the nose, props it moves), and its own dry run.
- The STOP signs' places (City 2's builder), the breakables pass on the new props, the boats on the real water.
- The road paint's SurfaceGuis on phones (5,229 deck parts carry the street paint).

## Run order (exact)

In the main place, with the runner's `_G.MX_MAIN = true` and **`_G.MX_REGION = "rural"`** for every step but the game's
own builders (sliproads.lua, breakables.lua):

1. `C.run("68_rural_roads.lua", "dry")`: every join should read "clear". Then `C.run("68_rural_roads.lua", "heights")`,
   saved as `stage_readback\rural_heights.lua`, and `python -I tools\x_out.py tools\x_dump --heights
   stage_readback\rural_heights.lua --write --png` (above), then "dry" once more on the rewritten layout.
2. `C.run("10_clear.lua", "dry")`, then `"apply"`: trees within 42 and lamps within 32 of the lines out, the barriers
   opened at the 19 joins (all to `ServerStorage.MXRemoved.RuralBeds`).
3. `C.run("68_rural_roads.lua", "grade-dry")`, then `"grade"` (background: `_G.MX_RuralRoads`; about 1,800 stretches).
4. `C.run("40_roads.lua", "dry")`, then `"apply"` (background: `_G.MX_Roads`): `Map.Roads.MXRural`. Then
   `C.run("68_rural_roads.lua", "pads-dry")` and `"pads"`: the end pads on a deck climbing to its end tilted into the
   deck's plane (again after any re-lay of an end road).
5. `C.run("60_world.lua", "dry")`, `"net"`, `"slip"`.
6. `build/map/sliproads.lua` with `_G.SlipDryRun = true`, then without: every region's lanes laid again with these 19.
7. `C.run("68_rural_places.lua", "dry")`, then `"apply"` (background: `_G.MX_RuralPlaces`; its report's "the last
   pass" line should read "rays hit the new ground ...: settled by rays").
8. Then: `80_ridewalls.lua` "apply" **after adding `{ "MXBuildings", "Rural" }` to its MORE list** (the buildings get
   their ride faces; that line is the only change it needs); `build/map/breakables.lua`; `68_rural_roads.lua` "check";
   `68_rural_places.lua` "check"; `90_check.lua` "road", "net", "traffic" and "count" with `_G.MX_REGION = "rural"` (its
   W.Spots are the six densest circles); the quest builders' "check" (66_quests_mx, 66b_quests_skydive,
   67_quests_cities: the road data changed). A later `75_map.lua` "apply" for south draws these buildings too (south's
   W.Map.buildings takes every C2Rect model under Map.MXBuildings).

**Undo**, the other way round: `68_rural_places.lua` "undo"; `60_world.lua` "slip-undo" and sliproads.lua again;
`60_world.lua` "net-undo"; `68_rural_roads.lua` "pads-undo"; `40_roads.lua` "undo"; `68_rural_roads.lua` "grade-undo";
`10_clear.lua` "undo"; then
breakables.lua and 80_ridewalls.lua again. ("net-undo" writes back the WorldBounds line with the sky's comment: if
another region's "net" ran after this one, look at that line first.)

## Joins

The highway joins, each judged by the join rule (no other candidate is free where one is named alone): MoorRoad start
**MXWW_23** (Westway, north, lanes 94); HeathRoad end **MXNS_31** (North Spur, west, lanes 94); OrchardRoad C2BS_63;
MillRoad end C2BS_50; NorthCoastRoad C2BN_34; UplandRoad C2BN_18; CapeRoad C2BN_66; LighthouseRoad C2BS_04; HarbourLoop
MXWR_11 / MXWR_41; WestLink MXWR_59; PassRoad MXER_19 / MXER_126; EastLink MXER_30; FirLane MXER_34; PalmLoop MXCR_60 /
MXCR_62; ReefLoop MXCR_26 / MXCR_28. Town ends: SaltLoop MXTW_m6200_400 / MXTW_m6200_1000, CoveDrive MXTW_m7400_1000,
BrookLoop MXTE_7300_800 / MXTE_7300_1600.

## Routes that could take cars later

The through routes between two highway joins (traffic = true and a density would put AI cars on them; their T's would
need the traffic planner to take side roads, and the lanes' ends turn-rounds): **MoorRoad + HeathRoad** (Westway <->
North Spur), **OrchardRoad + MillRoad** (beltway south <-> beltway south, round the farm country), **NorthCoastRoad +
CapeRoad** (beltway north <-> beltway north round the north-east cape), **HarbourLoop** (Neon Harbor's ring <-> itself,
16.4 k), **PassRoad** (Summit's ring <-> itself, 18.8 k), **PalmLoop**, **ReefLoop** (Coral Key's ring <-> itself).

## Left out, and why

- AI traffic (the contract's).
- Road names on the maps (75_map.lua has no rural region; the roads themselves are drawn).
- Lamps along the roads (the light budget; a lamp at each place instead).
- Full coverage: 4.68 % of the dry land is still 700+ from a road or place (the coastal strips, a few pockets, the land
  south of the Eastway east of Halo Bridge North): closing it would take the length well past 156,256 (see Length).
- Any join on the Eastway or Halo Bridge North (none is free of the stunts, the stops and the loop bay there).
- Windmills and pieces of Map.MXLand.Farm: the farms are part-built (the Farm is a 3,240-part model).
- Kind "dirt": no deck look of its own in the road layer.

## The roads

| road | land | studs | nodes | deck parts | start | end | most cut / fill (the layouts' ground) |
|---|---|---:|---:|---:|---|---|---|
| MoorRoad | main | 12,840 | 143 | 391 | exit + merge at MXWW_23 on Westway (lanes 94) | a place (its end) | 3.0 / 2.6 |
| HeathRoad | main | 7,835 | 93 | 251 | T on MoorRoad | exit + merge at MXNS_31 on NorthSpur (lanes 94) | 2.8 / 2.0 |
| MidRoad | main | 6,034 | 71 | 205 | T on HeathRoad | T on MoorRoad | 7.6 / 4.9 |
| QuarryLoop | main | 3,623 | 47 | 145 | T on HeathRoad | T on HeathRoad | 8.7 / 5.9 |
| SaltLoop | main | 6,761 | 88 | 285 | town street end MXTW_m6200_400 | town street end MXTW_m6200_1000 | 9.8 / 3.6 |
| CoveDrive | main | 452 | 10 | 33 | town street end MXTW_m7400_1000 | a place (its end) | 0.4 / 0.3 |
| OrchardRoad | main | 7,881 | 93 | 269 | exit + merge at C2BS_63 on BeltS | a place (its end) | 5.2 / 2.6 |
| MillRoad | main | 9,391 | 114 | 350 | T on OrchardRoad | exit + merge at C2BS_50 on BeltS | 7.6 / 6.9 |
| NorthCoastRoad | main | 13,005 | 142 | 372 | exit + merge at C2BN_34 on BeltN | T on UplandRoad | 4.2 / 3.6 |
| NorthPierLane | main | 350 | 9 | 29 | T on NorthCoastRoad | a place (its end) | 3.1 / 3.2 |
| UplandRoad | main | 7,559 | 78 | 191 | exit + merge at C2BN_18 on BeltN | a place (its end) | 4.6 / 4.0 |
| CapeRoad | main | 5,416 | 69 | 218 | exit + merge at C2BN_66 on BeltN | T on NorthCoastRoad | 9.1 / 4.8 |
| LighthouseRoad | main | 5,006 | 65 | 205 | exit + merge at C2BS_04 on BeltS | a place (its end) | 4.3 / 2.8 |
| BrookLoop | main | 4,827 | 74 | 259 | town street end MXTE_7300_800 | town street end MXTE_7300_1600 | 13.1 / 8.4 |
| HarbourLoop | west | 16,409 | 180 | 440 | exit + merge at MXWR_11 on WRing | exit + merge at MXWR_41 on WRing | 1.8 / 3.4 |
| WestLink | west | 1,564 | 14 | 25 | T on HarbourLoop | exit + merge at MXWR_59 on WRing | 4.4 / 3.6 |
| NetLane | west | 1,441 | 18 | 53 | T on HarbourLoop | a place (its end) | 2.3 / 1.2 |
| NorthCoveLane | west | 1,325 | 12 | 23 | T on HarbourLoop | a place (its end) | 1.8 / 1.4 |
| WestCoveLane | west | 921 | 9 | 20 | T on HarbourLoop | a place (its end) | 0.3 / 2.8 |
| SouthCoveLane | west | 1,265 | 13 | 30 | T on HarbourLoop | a place (its end) | 1.3 / 0.8 |
| SaltPanLane | west | 2,162 | 27 | 80 | T on HarbourLoop | a place (its end) | 1.1 / 1.1 |
| PassRoad | east | 18,821 | 204 | 527 | exit + merge at MXER_19 on ERing | exit + merge at MXER_126 on ERing | 2.8 / 2.3 |
| EastLink | east | 2,717 | 21 | 38 | exit + merge at MXER_30 on ERing | T on PassRoad | 1.3 / 1.4 |
| FirLane | east | 2,832 | 28 | 72 | exit + merge at MXER_34 on ERing | T on PassRoad | 2.3 / 1.9 |
| PalmLoop | south | 7,720 | 101 | 337 | exit + merge at MXCR_60 on CRing | exit + merge at MXCR_62 on CRing | 0.4 / 0.7 |
| ReefLoop | south | 7,810 | 109 | 357 | exit + merge at MXCR_26 on CRing | exit + merge at MXCR_28 on CRing | 0.4 / 0.8 |
| ReefPierLane | south | 291 | 7 | 24 | T on ReefLoop | a place (its end) | 0.0 / 0.0 |

## The places

| place | kind | style | road | centre | w x d | parts (offline estimate) |
|---|---|---|---|---|---|---:|
| MoorFarm | farm | grass | MoorRoad | (-6947, -2130) | 240 x 200 | 372 |
| WestmoorGreen | hamlet | grass | MoorRoad | (-6223, -3778) | 220 x 190 | 665 |
| CliffLookout | lookout | grass | MoorRoad | (-5211, -4920) | 70 x 50 | 24 |
| MoorMast | mast | grass | MoorRoad | (-3491, -6517) | 50 x 50 | 33 |
| CapeLight | lighthouse | grass | MoorRoad | (-573, -9104) | 60 x 60 | 35 |
| HeathFarm | farm | grass | HeathRoad | (-5670, -1470) | 240 x 200 | 372 |
| HeathRow | hamlet | grass | HeathRoad | (-3803, -2392) | 300 x 80 | 638 |
| DunePump | watertower | desert | HeathRoad | (-2112, -4194) | 40 x 40 | 14 |
| MidOrchard | orchard | grass | MidRoad | (-4741, -3078) | 220 x 200 | 162 |
| MidHamlet | hamlet | grass | MidRoad | (-3275, -5177) | 240 x 170 | 638 |
| OldQuarry | quarry | grass | QuarryLoop | (-1619, -3236) | 260 x 200 | 30 |
| SaltFarm | farm | grass | SaltLoop | (-5117, 686) | 240 x 200 | 372 |
| SaltDriveIn | drivein | grass | SaltLoop | (-3775, 1076) | 200 x 210 | 53 |
| SaltRow | hamlet | grass | SaltLoop | (-4510, 2025) | 280 x 80 | 638 |
| CoveHarbour | harbour | grass | CoveDrive | (-7894, 1146) | 110 x 120 | 66 |
| OrchardFarm | orchard | grass | OrchardRoad | (7066, -3187) | 240 x 200 | 175 |
| OrchardCross | hamlet | grass | OrchardRoad | (4969, -4042) | 240 x 160 | 665 |
| DustRanch | ranch | desert | OrchardRoad | (3347, -4364) | 200 x 170 | 122 |
| JunkYard | scrapyard | grass | OrchardRoad | (2365, -2861) | 150 x 120 | 114 |
| FieldFarm | farm | grass | MillRoad | (9517, -962) | 230 x 200 | 370 |
| FieldTower | watertower | grass | MillRoad | (9351, -1966) | 40 x 40 | 14 |
| MillFarm | farm | grass | MillRoad | (5260, -2008) | 230 x 200 | 370 |
| MillRow | hamlet | grass | MillRoad | (6548, -760) | 300 x 80 | 665 |
| MillDriveIn | drivein | grass | MillRoad | (7630, -980) | 200 x 210 | 53 |
| NorthPier | harbour | grass | NorthPierLane | (7729, -8019) | 110 x 120 | 66 |
| CoastGreen | hamlet | grass | NorthCoastRoad | (5630, -7576) | 220 x 190 | 665 |
| CapeLookout | lookout | grass | NorthCoastRoad | (1717, -8570) | 70 x 50 | 24 |
| NorthMast | mast | grass | NorthCoastRoad | (9970, -7481) | 50 x 50 | 33 |
| NorthFarm | farm | grass | NorthCoastRoad | (3800, -7750) | 240 x 200 | 372 |
| UplandFarm | orchard | grass | UplandRoad | (7488, -5948) | 240 x 200 | 175 |
| UplandRow | hamlet | grass | UplandRoad | (4842, -6333) | 300 x 80 | 638 |
| WindRanch | ranch | desert | UplandRoad | (2092, -6182) | 200 x 170 | 122 |
| EastCapeLight | lighthouse | grass | CapeRoad | (14034, -5600) | 60 x 60 | 35 |
| CapeFarm | farm | grass | CapeRoad | (12923, -6700) | 240 x 200 | 372 |
| BeaconLookout | lookout | grass | LighthouseRoad | (11844, -251) | 70 x 50 | 24 |
| LighthouseRow | hamlet | grass | LighthouseRoad | (12322, -1979) | 260 x 80 | 611 |
| BrookFarm | farm | grass | BrookLoop | (5838, 1189) | 240 x 200 | 372 |
| BrookRow | hamlet | grass | BrookLoop | (6301, 2080) | 260 x 70 | 611 |
| NetHarbour | harbour | harbour | NetLane | (-10768, -4919) | 110 x 120 | 66 |
| SaltPans | boatyard | harbour | SaltPanLane | (-10921, 1958) | 140 x 110 | 68 |
| NorthNets | hamlet | harbour | HarbourLoop | (-13109, -5082) | 300 x 90 | 638 |
| NorthCove | harbour | harbour | NorthCoveLane | (-14377, -6369) | 110 x 120 | 66 |
| WestLight | lighthouse | harbour | WestCoveLane | (-17840, -2060) | 60 x 60 | 35 |
| WestBoatyard | boatyard | harbour | HarbourLoop | (-16893, -3419) | 150 x 120 | 68 |
| WestGreen | hamlet | harbour | HarbourLoop | (-16959, -743) | 220 x 190 | 665 |
| SouthWestFarm | farm | harbour | HarbourLoop | (-16698, 724) | 220 x 180 | 367 |
| SouthPier | harbour | harbour | SouthCoveLane | (-14470, 2858) | 110 x 120 | 66 |
| HarbourMast | mast | harbour | HarbourLoop | (-13660, 1455) | 50 x 50 | 33 |
| PassCabins | hamlet | snow | PassRoad | (19682, -2878) | 260 x 80 | 611 |
| RidgeMast | mast | snow | PassRoad | (21115, -2488) | 50 x 50 | 33 |
| SnowFarm | farm | snow | PassRoad | (22360, -1474) | 220 x 180 | 367 |
| FirLodge | lookout | snow | PassRoad | (22480, 1442) | 70 x 50 | 24 |
| SnowCross | hamlet | snow | PassRoad | (21267, 3192) | 220 x 190 | 638 |
| Sawmill | sawmill | snow | PassRoad | (19967, 3665) | 160 x 120 | 69 |
| PineCabins | hamlet | snow | PassRoad | (17837, 3769) | 260 x 80 | 611 |
| SnowTower | watertower | snow | PassRoad | (16240, 3543) | 40 x 40 | 14 |
| FirFarm | farm | snow | FirLane | (21054, 1183) | 220 x 180 | 367 |
| PalmHuts | beachhuts | beach | PalmLoop | (2502, 6955) | 240 x 60 | 78 |
| PalmLifeguard | lifeguard | beach | PalmLoop | (1735, 6400) | 30 x 30 | 14 |
| PalmGrove | orchard | beach | PalmLoop | (3309, 6449) | 220 x 180 | 160 |
| SurfShack | hamlet | beach | PalmLoop | (1403, 5599) | 200 x 80 | 337 |
| ReefHuts | beachhuts | beach | ReefLoop | (12611, 4994) | 240 x 60 | 78 |
| ReefLight | lighthouse | beach | ReefLoop | (13130, 5841) | 60 x 60 | 35 |
| ReefPier | harbour | beach | ReefPierLane | (13055, 6691) | 110 x 120 | 66 |
| ReefYard | boatyard | beach | ReefLoop | (11506, 7503) | 150 x 110 | 68 |
