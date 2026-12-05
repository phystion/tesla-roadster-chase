# Contract Z1c: Bowline (Neon Harbor's south-west district) revised: real height, right-scale buildings (2026-11-23). FILES ONLY.

Read `contracts\_COMMON_2026-11-22.md` first (its rules bind you: files only, no Studio). MX = `[update 2
tree\map-expansion\`. Then `MX\HANDOVER.md` (the first 80 lines), `contracts\Z1b_neon_harbor_turned_district.md` and
`reports\Z1b.md` (what Bowline is and how it was built this morning), `contracts\G1_relief_rule.md` (binds you),
`contracts\F4_building_scale.md` (the scale rule), `contracts\H1_city_kit.md` section "What to make" part 1 and
`reports\H1.md` (the city kit's API as built), and as worked examples of a district WITH relief:
`reports\Z3b.md` + `72_district_C.lua` + `layouts\south_z3b.lua` (Sea Fan: an underpass in a cutting, a ridge, humped
bridges, lots levelled at their street's height) and `reports\Z2b.md` + `72_district_J.lua` (Starburst: a hill, a
hollow, retaining walls as their own models).

## The user (2026-11-23)
"roads with depth as in like not make every road flat. like make the city more complex"; "irregular building size
too", "the houses you added are so small make sure all models and buildings are properly scaled"; "these building
models are way too basic referenece the models in the city and make them more like that" (answered by the city
kit; of it: "building models look good enough"); "please keep showing me images so i can tell oyu how to adjust
and fix"; and, the latest: "keep gooing and tell me when to check".

## Why Bowline again
It is the one re-laid district that is still a flat sheet (every node at y 0), and the one place the building-scale
fix was NOT applied: its dry run in the place (`76_scale_fix.lua`, folder DistrictNH) found 31 of its 160 buildings
right, 3 it could scale, 28 it could replace and **98 it would have to take out** (Pack designs at x0.3 .. 0.55 on
lots too small for anything of the game's scale inside the part cap). So the district must be re-planned in its
lots as well as in its heights. The three other districts (Highstep, Starburst, Sea Fan) stand with relief.

## What to deliver: a REVISION of the same district (same outline, same seams, same files)
- **Keep:** the outline and every seam (the avenues 1 / 3 / 4 / 5 and streets 4 / 7 / 8 / 11 that bound it, the
  ring, the Harbor Line overhead with its clearances, the bank `neon`, the stores `neon1` / `neon2`, NIKO and
  OPAL (60 clear, on their sidewalks at their level)), the district's idea (a grid turned 28.9 degrees along
  Broadway with bowed streets and a five-way square), the street names.
- **BROADWAY carries the quest BROADWAY's rings** (`67_quests_cities.lua`; its gates are written into
  `Shared/Missions/Places` at "apply"): Broadway may gain height, but then you prove the quest with the new levels
  (its own check's rules) and say that `67_quests_cities.lua` "apply" must run after the build; or keep Broadway's
  line and level and put the height in the other streets. Your choice: say which and why.
- **Height by the relief rule** (`G1_relief_rule.md`: at least 40 % of street length on a grade, 24+ studs of
  span, four or more relief pieces each on a through street, the ground the layout's own, lots levelled with
  retaining walls, edges kept). Neon Harbor is a harbour city: a bluff rising inland with streets stepping down to
  the docks, a street passing under Broadway or under the Harbor Line's ramp in a cutting, a viaduct street over a
  low yard, a sunken market court, stairs-of-streets (hill streets), a raised square at the five-way. Yours to better.
- **Lots and buildings at the game's scale:** re-plan the blocks so every building is right: Pack at x0.62+,
  kit prefabs at x0.9+, city-kit buildings (`C.run("78_citykit.lua", "lib")`, look "harbor"; `Kit.estimate` for
  budgets; the file stands in the folder) for the small lots; fewer, bigger buildings (the user: "less buildings");
  no door under 6.2; the rest of a block a paved court, a yard, a small park or a car park in the district's
  style. No plain part-built boxes.
- **Budgets, measured not assumed:** Neon Harbor is the tightest city: after the scale fix its busiest spot holds
  about 12,440 parts within 1,024 (the cap 12,500) and 148 .. 150 lights (the cap 165). Your builder's "dry"
  measures the place (parts and lights within 1,024 of the district's own points with everything of the old
  Bowline counted out) and its "apply" lays only what fits: say what it drops first (court props, then kit
  detail by `maxParts`, then the smallest buildings). **No new Light instance.**
- **AI traffic** as it stands today or better: `layouts\west.lua` is the variant B of this morning (Broadway, Mill
  Street, Quay Street and all of Chandler Avenue carry traffic; no traffic edge under 6; the lights list must not
  move). Prove with the planner on today's `src` with the config's seed 20261020 (today: 2,510 cars, 79 tours, 0
  dropped, attempt 1) and over your seeds; an over / under crossing is not a junction.
- **The builder: `72_district_NH.lua` revised** with the session's modes (dry / clear / terrain / roads / apply /
  undo / check): it must work from the place AS IT STANDS (the flat Bowline built: its "clear" takes the flat
  district's own roads, buildings, sidewalks and pavings to records so "undo" can put the flat Bowline back) and
  its "dry" stops on anything unplanned in its footprints. Keep the file you start from as
  `pre\Z1c\72_district_NH.lua` and today's layout as `pre\Z1c\layouts\west.lua`; write the new layout as
  `layouts\west_z1c.lua` (do not edit `layouts\west.lua`).
- **Lessons of today (each cost a rebuild):** terrain's surface stands at its top solid cell's bottom + (occupancy
  + 0.5) x 4 (an Air fill above a deck leaves ground through it: write the surface cell per column); rays and
  queries do not see parts or terrain made in the same step; every loop yields; `60_world` "net" for any region
  shrinks the world bounds (the session runs the rural's "net" after) and `75_map` likewise (the east's after);
  a kit piece may hold a Model and a part of one name (find the BasePart); a check that tests bounding boxes
  flags cylinders falsely.

## Proof without Studio
Your offline checks extended to heights (grades, clearances, lots against their streets, walls where a lot stands
more than 1 off its sidewalk, nothing floating or sunk), a fake-world run of every mode, the network proof, the
planner, every file compiled.

## Output
`layouts\west_z1c.lua`, `72_district_NH.lua` (revised), `tools\z1c_*`, `reports\Z1c.md` (what changed from the flat
Bowline and what stayed, the relief pieces, the blocks and buildings with counts by kind and scale, the budget as
the builder will measure it, traffic before / after, every check's real counts, the run order in the session's
flow, undo, what only a play test shows), **`reports\Z1c_plan.png`** (the plan from above, before / after, with
lots and buildings) and **`reports\Z1c_relief.png`** (the plan coloured by height with contours, three or four
street profiles, a cross-section with a car). The pictures go to the user. Final message, five to ten lines.
