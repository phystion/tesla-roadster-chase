# Reference: "Big USA City" (the user's file `D:\[Roblox Dev\Maps\Car city\Big USA City (1).rbxl`, 43.5 MB)

The user, 2026-11-22: "i have big city usa - its superunoptimized and heavy on pc's even, but its an incredible city
reference of how to structure a city". LOOK ONLY: read offline from the file (`tools\dump_place.py`), never opened
in Studio, nothing of it is copied: take the STRUCTURE, never its meshes or textures (170,093 instances; its scenery
is one creator's Downtown Los Angeles set, far too heavy for phones).

Pictures (made by `tools\bigusa_plan.py` / `tools\bigusa_levels.py` from its collision layers):
- `refs\bigusa_core_3studs_px.png`: the core, x -1400 .. 5500, z -2700 .. 2500, 3.2 studs a pixel. Dark = road,
  grey = sidewalk / paving, blue = building footprints, green = grass, orange = tram line, purple = rail, red = walls
  (retaining walls, steps, planters), yellow = kerb trim.
- `refs\bigusa_levels.png`: road heights (blue low, red high, white = two road levels in one spot).

## What makes it read as a real city (each point is something our grids do NOT have)
1. **Two grids that meet at an angle.** The east half is an upright grid; the west half is a grid turned about 30
   degrees to follow a rail and river corridor. Where they meet the streets BEND (no street ends dead): the join
   makes wedge and trapezoid blocks, five- and six-way junctions and a triangular square.
2. **Streets bow.** The east-west streets are gentle arcs, not lines: over 3,000 studs a street drifts 150 .. 300
   sideways. North-south streets lean a few degrees toward the top. Hardly any two blocks are the same shape.
3. **Unequal blocks.** East grid: north-south streets 465 .. 690 apart, east-west streets 550 .. 720 apart. West
   (turned) grid: blocks 200 .. 300 across with alleys and lanes 24 .. 32 wide between them. The outer ring of
   blocks is the biggest and the emptiest (single big buildings with yards); the middle is the tightest.
4. **A street hierarchy you can see.** One central boulevard (88 .. 110 wide, a planted median, a tram line in its
   west half), three or four main streets (56 .. 72), ordinary streets (40 .. 48), lanes and alleys (24 .. 32)
   that cut the big blocks and serve parking courts inside them. Road-run widths counted: 24: 1,220; 32: 783;
   40: 547; 48: 404; 56: 171; 64: 160; 72: 94; 80: 69.
5. **A civic spine across the boulevard.** Three park / plaza blocks in a row, north to south: a formal square with
   a fountain and planters, a garden of four lawns with corner pavilions, a big lawn; civic buildings face them.
   So the centre has open blocks ON PURPOSE, framed by the tallest buildings, with streets on all four sides.
6. **Levels.** The ground falls about 20 studs from east to west; the boulevard keeps its height and leaves the
   city WEST ON A VIADUCT over the low rail / river corridor (roads from y -69 to +22; two road levels in one spot
   over 4.7 % of the road area: streets pass under the viaduct, ramps drop from it to the low streets, a tunnel
   with its own lights runs under the hill).
7. **A rail corridor as an edge.** Two wide rail lines run along the diagonal west edge; one branch leaves it in a
   curve through the turned grid on its own deck (up to y 73) and crosses streets overhead.
8. **Building footprints are big and odd-shaped.** L, U, T and stepped shapes, trapezoids that follow a bent
   street, towers set back on podiums, one megastructure filling a block, pairs of slabs round a court; 1 .. 4
   big buildings to a block in the east, 6 .. 12 small ones in the west. Buildings come to the sidewalk's back edge
   in the centre and stand back behind yards and car parks toward the rim. Mid-block there are paved courts, car
   parks and service lanes (the dark patches inside blocks), never bare ground.

## How to use it
A city of ours should have at least: two street directions that meet in bent streets and odd blocks; streets that
bow; three street widths plus lanes; a centre of framed open blocks; a road that changes level and passes over
other streets; an edge made by something long (shore, rail, expressway); block interiors used as courts and car
parks. Different cities take different points to an extreme, so they do not look alike.
