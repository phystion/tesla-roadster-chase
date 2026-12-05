# G1: the relief rule (2026-11-23): no city district is flat. Binds every district design from now on.

## The user (2026-11-23, word for word)
First: "make the roads have more dpeth and change like this" (of Night City and Big USA City). Then, asked nothing,
to make it plain: **"roads with depth as in like not make every road flat. like make the city more complex"**.

## What was wrong
Bowline (built), Starburst (Z2b) and Sea Fan (Z3b) lay every new node at y 0: turned and bowed from above, but a
flat sheet from the driver's seat. Only Highstep (Z4b: terraces at 0 / 30 / 60, switchbacks, ramps at 10 %) has
height. The numbers below are the planning session's, not the user's.

## The rule for a district
1. **Height is part of the street plan, not decoration.** At least 40 % of the district's street length is on a
   grade or a vertical curve; the district's streets span at least 24 studs of height (more where the land
   allows); no two parallel neighbouring streets share one profile.
2. **At least four of these, each a thing a driver meets and remembers, each ON a through street:**
   - a hill street: a climb, a crest, a descent (streets up to 8 %, boulevards 6 %, lanes 10 %; a crest's vertical
     curve may be sharp enough to lift a fast car: say which crests are meant to, and where the car lands);
   - a street that passes UNDER another (an underpass or a short tunnel: 18+ studs clear, walls, lamps inside
     within the light budget) and so a junction-free crossing;
   - a street on a viaduct or embankment over lower ground or over other streets, with ramps down to them;
   - a sunken street or court (a cutting with retaining walls, bridges across it at street level);
   - a raised square, a stepped plaza or a roof deck a car reaches by a ramp;
   - a humped bridge; a spiral or switchback ramp between two levels; a split-level street (two carriageways at
     different heights with a wall between).
3. **The ground is the layout's own** (as Highstep's `W.height`: read `layouts\east.lua`, `72_district_E.lua` and
   `reports\Z4b.md`, read-only: that district is being built in the place now): terrain graded under every deck,
   no terrain over a deck, no void under one that a car can see into unless it is a bridge with a rail.
4. **Everything follows the ground:** sidewalks with their decks; each lot levelled at its own height with a
   retaining wall (a solid RideWall body, no gap a wheel finds) or a paved bank where it meets a lower street; no
   building floating or sunk; doors at their street's level; props and trees on the ground the build wrote.
5. **The edges stay where they are:** every standing street, ring road, slip lane and junction the district joins
   keeps its level (the relief fades to it within the district: the join's first 40 studs level); banks, stores,
   quest people (60 clear) and any quest course's gates (e.g. NEON MILE on the Strip) keep their ground: a street
   that carries a quest course keeps its line AND level unless you prove the course's checks with the new levels.
6. **AI traffic** drives the network's node heights: prove with the planner that every traffic street's grades
   and under/over crossings plan as they do flat (cars, tours, dropped, forced turns, attempts over the seeds you
   used before); a crossing that is now over/under must not be a junction in the network.
7. **The car:** nothing a stock Roadster cannot climb (the game's reach maths: `world_reach`); no step over 0.05
   at any joint; a grade change of more than 3 % between two deck pieces is a vertical curve of several pieces,
   except at a crest you mean as a jump.
8. Budgets, scale rule, four-lane highways, open mouths, crashable props, solid buildings: as in your contract.

## Output (a revision of the district you already delivered: same files, same modes)
The layout with heights, the builder (terrain, decks, walls, lots), the checks extended to heights (grades, clear
heights, lots against their streets, nothing floating or sunk, terrain against decks), the report's sections
rewritten where they change, and **a new picture `reports\<id>_relief.png`: the plan coloured by height with
contour lines, plus three or four street profiles (length against height, the under/over crossings drawn) and
one cross-section through the district with a car for scale.** Say what of the flat design changed and what
stayed. Final message, five to ten lines.
