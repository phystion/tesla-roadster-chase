# Contract F2: junction barriers, floor holes at corners, snagging barrier ends, blank boost pads (2026-11-23)

Read `contracts\_COMMON_2026-11-22.md` first (its rules bind you: files only, no Studio). MX = `[update 2
tree\map-expansion\`. You write ONE builder the planning session runs in the place: `MX\73_road_fixes.lua`.

## The user's reports (a tester driving the unpublished place, with screenshots; word for word)
- "Pretty much every highway in the new update is cut off with a barrier, mainly flooring issues on the corners, new
  boost pads dont have the arrows and are blank, uncentered often.. mkae sure this isnt hte case"
- (of a car wedged at a barrier's end) "Skill issue sure, but the fact that its possible for the gap to cause issues
  when hugging the wall i think should be fixed."
What their screenshots show, as the planning session read them:
1. **A wall across a road's end.** Where a side road or a link meets a highway, the game's slip-road builder
   (`build\map\sliproads.lua`) lays a barrier `SlipNose` across the road's mouth (49.6 long for a 28-wide side road)
   and sends cars round it by an exit lane and a merge lane. A driver coming up the road at night meets a concrete
   wall. 79 such mouths stand (`Map.Roads.SlipRoads`, parts `SlipNose`).
2. **A hole in the floor at the corner.** Between the road's deck, the two curved lanes and the highway's edge lie
   two triangles of ground lower than the decks (under the side roads the ground was graded 1.2 under the road's
   level): a car cutting the corner drops into a pit against the barrier's end (a flipped AI car lay in one).
3. **Barrier ends that catch a car hugging the wall.** Where a stunt bay or a roadside stop begins, the highway's
   edge barrier ends and the bay's own barrier starts further out or at an angle: a blunt end or a kink faces the
   traffic. Elsewhere two barrier ends stand a car's width or less apart (a trap), or a lane's start leaves a
   gap beside a nose.
4. **Boost pads:** the game's own pad is a Model (`Map.LoopBoosts.<name>`): the part `BoostPad` (20 x 0.1 x 26,
   tag RaceBoost, attribute MaxAngle) with six `Chevron` parts on it (1.3 x 0.1 x 10.7, light blue). The 157 pads
   laid for the new land (`Map.MXLand.Funmain.Boosts`, `Map.MXLand.Rural.Boosts`, the stunt bays' and stops' own)
   are the bare part: blank. On the 28-wide side roads two 20-wide pads were set 14 apart (one a lane): they
   overlap each other and hang over the road's edges.
5. Also found by the lane scan (`MX\fixes\road_blockers.txt`): `JSkyLink <- Map.Roads.MXMain.NorthSpur.Barrier`
   (a highway barrier piece across the Skyway's link at MXNS_32 in Jackpot City); a traffic signal pole in a lane of
   Bowline's `TC2Sa`, stop-sign poles in lanes of `WAv1` (x5), `WSt11_7`, `WSt1_3` (Neon Harbor); the circus
   islands of `JTowerRing` / `JWelcomeRing` in their own ring's lane boxes; trunks of `Roadsidewest.Tree1` in
   `ZCrescentSWS`; and kerb trees `PalmsTE` / `PalmsTN` / `PalmsTW` (`Tree1`: solid branches reach over the lanes of
   every street of the three towns).

## The place's geometry, dumped for you
`MX\fixes\dump_junctions.json` (5,672 rows; each: `k` kind = slip | nose | barrier | deck | bay | pad, `n` name,
`c` class, `f` parent folder, `g` its parent, `p` position, `s` size, `r` the rotation matrix's nine entries (row
major, as `CFrame:GetComponents()` after the position), `cc` collides; barriers carry `mx`; bay rows `piece`; pad
rows `path`, `chev` (chevron parts beside it) and `mx`). Decks are those within about 130 of a nose. The road data:
`src\Shared\RoadNetwork.lua` (its `SlipRoads` rows name each join; chains' widths and nodes). The builders that
laid these: `build\map\sliproads.lua` (read it whole: how a nose, a lane and a trimmed barrier are made and how
its own re-run puts back and re-lays everything), `MX\61_stuntbays.lua`, `MX\62_roadstunts.lua`, `MX\63_stops.lua`,
`MX\68_rural_roads.lua`, `MX\68_rural_places.lua` (the pads). If you need a fact the dump lacks, write the exact
read-only Luau into `MX\fixes\F2_questions.lua` and say so: the planning session runs it and resumes you.

## What the builder must do (modes: dry / apply / undo / check; one sub-mode per item so each can be run alone)
1. **"mouths": no wall across a road's end.** At every slip join the nose goes (kept in
   `ServerStorage.MXRemoved.RoadFixes`, never deleted) and the mouth becomes an open, paved, level floor from the
   road's deck to the highway's deck across the nose's whole length: the two corner triangles between the road,
   each lane and the highway's edge paved flush with the decks (road material and colour, top within 0.05 of what
   it joins, no face in one plane with a deck: tuck 0.03 under or butt edges), a painted give-way / stop line
   across the road's end where the game's paint path allows, and the highway's edge barrier ending each side of
   the opening in a FLARED end (item 3's rule). Where the slip builder itself must change so its next re-run
   does not lay the walls again (every later road change re-runs it), give that as a SEPARATE staged file
   `MX\fixes\stage_sliproads\sliproads.lua` with `pre\` beside it and the diff explained (a switch such as
   `_G.SlipOpenMouths`, default on): do not edit `build\map\sliproads.lua` in place.
2. **"floors": no pit beside a lane.** Any ground more than 0.3 under a deck's top within 6 studs of a lane's or a
   mouth's edge inside a junction is paved or filled level (parts, or terrain written by the builder with the
   region kept first for undo: say which and why). Prove from the dump that after it no point inside a junction's
   outline is lower than 0.3 under the nearest deck.
3. **"ends": no barrier end a car can catch.** Scan every barrier line of the dump (the highways', the lanes',
   the bays' and stops' own): at each END that faces oncoming traffic or stands beside a drivable floor:
   - two ends less than 14 studs apart with floor between them: close the gap with a piece (a real opening is
     20+ wide);
   - a lateral step or kink between two pieces that should be one line (over 0.3): join them with a taper piece
     no steeper than 1 in 8 against the direction of travel;
   - a free end facing traffic: give it a flared, sloped terminal (the end turned away from the lane over 12+
     studs, or sloped to the ground over 8+), never a blunt face.
   List every end you change with its place; cap the added parts (say the number).
4. **"pads": every boost pad as the game's own.** Each bare pad gets its chevrons (the own pad's six, in the pad's
   own frame, pointing the way the pad boosts: find in `src\` how a RaceBoost pad's direction and `MaxAngle` are
   read, and whether a pad boosts both ways), wrapped as the game's own Model is if the code needs the Model. On
   a 28-wide road ONE pad centred on the road if a pad serves both directions, else two pads each centred on its
   lane and narrowed so neither overlaps the other nor overhangs the deck (chevrons scaled to match). On highways:
   centred on a lane or spanning marked lanes, never straddling an edge line or the median. Every pad's top 0.03
   .. 0.1 over its deck, level with the deck's slope.
5. **"lane-things":** the North Spur barrier piece across `JSkyLink` (cut to the opening, kept for undo); the
   signal pole and the stop-sign poles standing in lanes (moved to the nearest sidewalk corner by the rule
   `MX\45_signals.lua` uses, or say why it put them there and fix the rule's input); the two circus islands
   (shrunk or their lane boxes shown clear: say which); the three towns' kerb trees whose solid branches reach
   over a lane at a car's height (the fix contract T made for Summit City: `reports\T.md`: replace by a tree that
   fits or drop it; each kept tree proven clear by its parts' boxes).
6. **"check":** read-only, for the place after "apply": no `SlipNose` standing; at every join a car box (8 x 5 x 16)
   can drive from the road's last 60 studs straight onto the highway's nearest lane and along both lanes without
   touching anything; no floor step over 0.05 and no drop over 0.3 inside a junction; no barrier end failing item
   3's rules; every RaceBoost pad with its chevrons, inside its deck, centred by item 4's rule; nothing of item 5
   in a lane. Counts in its report line by line.

## Constraints
- AI traffic must not change: no edit of `Shared/RoadNetwork` or any script under `src\`; the lanes' decks stay.
- Every part you add: anchored, CanTouch off, no shadow for small ones, tagged / named so a later run of yours finds
  and replaces its own (attribute `RoadFix = <item>`); everything removed goes to `ServerStorage.MXRemoved.RoadFixes`
  with what it needs for "undo". Yield in long loops (every 50 parts). ChangeHistory waypoints.
- Budget: at most 2,500 parts added in all; say the number per item.
- Prove offline from the dump (Python or Lune): each item's "after" state by its own rule, with real counts; a
  picture `reports\F2_plan.png` of three typical places before and after (a side-road mouth, a stunt bay's start, a
  pad on a side road), top down.

## Output
`MX\73_road_fixes.lua`, `MX\fixes\stage_sliproads\` (if needed), `MX\tools\f2_*`, `MX\reports\F2.md` (per item:
what stands today with counts from the dump, the rule, what the builder does, the offline proof, what only the
place can show; the exact run order and undo; which later builder runs would undo your work and what must be run
again after them), `reports\F2_plan.png`. Final message, five to ten lines: per item the counts and what you left
out.
