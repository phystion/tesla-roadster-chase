# Contract F4: every building at the game's own scale (2026-11-23). FILES ONLY: one builder.

Read `contracts\_COMMON_2026-11-22.md` first (its rules bind you: files only, no Studio). MX = `[update 2
tree\map-expansion\`. You write `MX\76_scale_fix.lua`, which the planning session runs in the place.

## The user (twice, with testers' screenshots)
"irregular building size too"; then: "the houses you added are so small make sure all models and buildings are
properly scaled".

## What was measured in the place (`MX\fixes\dump_building_scale.json`)
- `buildings`: 1,902 rows: folder `f`, name `n`, `door` (the tallest part named *door* that is 2.5 .. 14 tall, as it
  stands; null = that design has no such part), bounding box centre `x`, `z`, foot `y0`, size `sx`, `sy`, `sz`,
  `yaw`, `kind` (Pack / Prefab / nil), `style`, `scale` (Model:GetScale()), `parts`, `child` (its first child's
  name: for a catalogue building that names the design), `design`.
- `prototypes`: the catalogue at scale 1 (`ServerStorage.MapProps.Buildings.Pack` / `.Prefab`, `MXKit.House`):
  the Pack designs are 119 .. 290 across with a door 10 .. 10.7 tall; the kit Prefabs 32 .. 109 across with a door
  11.3 .. 12.5; the House 62 x 74 x 15.6 with a door 8.
- **The game's own scale** (what the user built and likes): Downtown stands the Pack at about x0.65 (a door 6.5 ..
  7) and the Prefabs near x1 (doors 11 .. 12.5); the old suburbs' own house (`Map.Suburbs`, model `House`) is
  30 x 28 x 19 with an 8-tall garage door; a player is about 5.4 tall, a car 7 wide, 14.6 long, 4 tall.
- **The fault:** the fill builders (`57_fill.lua`, the districts' `71_structure_*.lua` / `72_district_NH.lua`,
  `63_stops.lua`) shrank catalogue buildings to fit small lots: Pack designs at x0.3 .. 0.55. 450 buildings have
  a door under 6.2 (as low as 3.2: shorter than a player): the three towns 135 of 281, Coral Key 101, Neon Harbor
  55 + its structure 20 + Bowline 55, Summit City 71, the roadside stops 11, Cloud Nine 1; and an unknown number
  of the 300 with no door part are as small (judge those by size against their prototype). They read as toy
  buildings beside the cars. (The towns' and stops' houses and the side roads' hamlets were already brought to
  full size; `Map.MXBuildings.Rural` is right: leave it.)

## The rule
**No catalogue building stands smaller than Downtown stands it: Pack at x0.62 or more, Prefab at x0.9 or more,
the House at x1; a door never under 6.2.** (Larger is fine up to the prototype's own size.)

## What the builder does to each building that breaks the rule, in this order of preference
1. **Bring it to scale where it stands**: scale it up to the least allowed scale about its footprint's centre
   (foot kept on its ground), if its new footprint (and its height below 30 studs) meets nothing: no road deck,
   slip lane, sidewalk, other building, bank / store, quest person's spot (60 clear), lot in `57_fill.lua` `TAKEN`,
   stunt piece, tree it cannot simply remove (kerb trees and palms in the way go to
   `ServerStorage.MXRemoved.ScaleFix`). It may also slide up to 12 studs back from its street to fit.
2. **Else replace it with right-scale buildings that fit its lot**: from the SMALL-footprint designs at their
   proper scale: the kit Prefabs with small feet (M 32 x 32, A / B 34 x 49 .. 57, G 39 x 44: towers, right for the
   cities), the House (62 x 74) and the game's own suburb house (30 x 28 x 19: clone it from `Map.Suburbs` as a
   prototype; say what it holds) for the towns and stops, and part-built small buildings of your own in each
   place's style (a shop, a diner, a garage, a row of two or three fronts: doors 7.5 .. 8, storeys 10 .. 11; the
   side roads' builder `68_rural_places.lua` has such generators to learn from). Fill the old footprint sensibly
   (one bigger or two or three small ones, fronts to the street, the rest of the lot paved as a yard or parking
   court flush with the sidewalk: no bare ground), dressed in that grid's style as `57_fill.lua` dresses its
   buildings.
3. **Else take it out** and pave the lot as a small square or car park with two or three crashable props.
Nothing is deleted: every building taken out or replaced goes to `ServerStorage.MXRemoved.ScaleFix` with what
"undo" needs (parent, pivot, scale), every scaled one keeps `ScaleFixWas`.

## Constraints
- Every building stays a solid body the car can land on (tag RideWall on the model as the fill's are; the planning
  session runs `80_ridewalls.lua` after you: say which folders it must know; put new buildings in the SAME folder as
  the one they replace so the existing lists cover them, with attribute `ScaleFix = true`).
- Budgets per city as in the common rules (within 1,024 of any point at most 12,500 parts and 165 lights); say the
  part count before and after per folder; no new lights except a lamp at a paved court.
- Neon Harbor's Bowline district (`DistrictNH`, `72_district_NH.lua`) and structure (`StructNH`), Jackpot's
  `StructJ`: fix them in place by the same rule; do not move their roads or pavings. The courts' buildings in
  `StructNH` stand on 56-square lots: a Prefab M or part-built fronts fit there.
- Three other agents are designing new districts for Jackpot City, Coral Key and Summit City right now and have
  been told the same scale rule; do not read or touch their files. Your builder works from the PLACE at run time
  (the dump is for your design and offline proof only): what stands when it runs is what it fixes.
- Modes: dry (per folder: how many are right, scaled in place, replaced, taken out, and why) / apply (yields every
  10 buildings; ChangeHistory waypoints; one folder per call possible: `C.run("76_scale_fix.lua", "apply",
  "FillTW")`) / undo / check (read-only: every building's scale by the rule, doors, overlaps by footprint rays,
  nothing floating over 0.3 or sunk over 0.6, counts).
- Prove offline from the dump: for each folder how many buildings rule 1 fits by footprint against the other
  buildings' boxes (roads and sidewalks you cannot see offline: say so, the builder checks them in the place), and
  that your replacement designs fit the lots they are meant for; compile every file (the Lune path is in the common
  rules); a picture `reports\F4_plan.png`: one town block and one city block, before and after, top down, plus a
  side view with a car and a player for scale.

## Output
`MX\76_scale_fix.lua`, `MX\tools\f4_*`, `MX\reports\F4.md` (the rule, the catalogue's allowed scales, per folder
the counts by outcome, the replacement designs with sizes and part counts, the offline proof, what only the place
can show, the run order per folder, undo, and the number to change in `57_fill.lua` / `63_stops.lua` /
`72_district_NH.lua` / `71_structure_*.lua` so a later rebuild does not shrink buildings again: the least scales
as one shared table would be best: say where), `reports\F4_plan.png`. Final message, five to ten lines.
