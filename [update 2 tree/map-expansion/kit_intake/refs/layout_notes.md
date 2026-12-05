# How the two reference maps lay out a block (contract P)

All numbers are studs, measured in the files on 2026-11-21 with rays and part bounds (top-down transects every 1 stud,
the road / sidewalk parts' own sizes, and the spacing of repeated house models). Screenshots: `shots\`.
Scale note: these are the source maps' own studs. A rowhouse there is 13 to 31 wide and a street 36 to 39; the game's
streets are 36 and its highways 66, so the two fit without scaling.

## SOUTH PHILLY

### Levels
- Road surface y 78.3, sidewalk top y 79.0: a kerb of 0.7. Every exported model's pivot is at the sidewalk level.
- Houses reach 1 to 8 studs under the sidewalk (basement walls buried in the ground slab): `below` in the catalogue.

### The street grid (centre lines)
- East-west streets at z = -1014, -455, -300, -101, 86, 403 (the boulevard), 809, 979, 1347.
- North-south streets at x = -1275, -889, -479, -232, 241, 422 (a narrow one), 627, 810, 1338.
- So the east-west streets come every 155 to 200 in the rowhouse part (wider gaps hold big lots), the north-south
  ones every 185 to 475.

### Street widths (kerb to kerb, from transects)
| street | carriageway | sidewalks |
|---|---|---|
| residential (most: z -300, -101, 86; x -479, 627, 810) | 36 to 39: two lanes with a centre line, room for kerb parking both sides | 6 to 12, usually 8 |
| narrow residential (x -232) | 27 | 8 |
| lane between blocks (x 422) | 19 to 24 | none or 4 |
| the boulevard (z 403) | 106, marked in five bands (11 / 30 / 15 / 17 / 28) | 11 to 17 |
| outer roads (x 1338, z 1347, 979) | 45 to 53 | 9 to 15 |
Sidewalk parts in the file are mostly 8, 9 and 10 wide, 13 to 17 beside the wide roads.

### Setback
- NONE. The house wall, or the foot of its stoop, stands on the back edge of the sidewalk. Kerb to house wall =
  the sidewalk's 8 (6 to 12). Stoops and porches (2 to 6 deep, part of each model's depth) take the house's own strip.
- No front gardens, no driveways, no garages on the street side. Cars park at the kerb.

### A row
- A row is ONE WHOLE BLOCK FACE of attached houses with NO GAPS: the spacing between neighbours equals the unit
  width. Measured rows: 17 twins x 31 = 527 long; 16 twins x 31 = 496; 21 units x 25; 16 units x 25 (three-storey);
  12 units x 26 (three-storey brownstone); 7 units x 22. In single houses (13 to 19 wide) that is 25 to 35 a row.
- A row is mostly ONE design repeated. Variety comes from (a) changing design part-way (3 to 5 of one, then another),
  (b) the same model in other paint (grey / red / tan / pink houses side by side: `shots\philly_05_painted_rows.jpg`),
  (c) twins (two mirrored houses in one model) so doors and stoops come in pairs.
- Height is even along a row: two storeys (20 to 29 above the walk) nearly everywhere; some streets are all
  three-storey (32 to 38). Roofs are flat with a cornice or parapet; a few have bays.
- Three-storey units overlap their neighbours by 2 to 3 studs (bays and cornices): lay those at the `pitch`.
- Side walls: every unit has its own plain side walls (no windows). At a row's end the last house's side wall stands
  on the cross street's sidewalk, bare or with a few small windows.

### The block
Kerb to kerb a rowhouse block is 137 to 157 deep and 211 to 478 long (211, 340, 434, 478 measured; 770 where a cross
street is missing). Three cross-sections were measured (kerb at 0, across the short way):
- **A. Back to back with a rear walk** (x 0, between z -101 and 86; 146 deep): sidewalk 9 to 11 | row 61 to 62 deep
  (the house 38 to 46, then a low one-storey rear wing 16 to 23) | paved rear walk 8 to 9 wide down the block's middle |
  row 61 | sidewalk 4 to 9. No yards at all.
- **B. With a service alley** (z -700, between x 627 and 810; 137 deep): sidewalk 8 | row 46 | asphalt alley 32 wide
  (a car fits) | row 46 | sidewalk 12.
- **C. Perimeter rows round an open middle** (x -350 and z -200; 157 deep): sidewalk 6 to 8 | row 26 to 43 deep with
  a 7 to 23 rear wing | open ground 61 to 107 wide | row | sidewalk. The middle is flat dark ground or lawn with a few
  trees; some hold a fenced lot, parked cars, or a single derelict detached house on grass (`philly_house_01`).
  The biggest block (x -232 .. 241, z -300 .. -101) is a lawn 379 wide with rows on only part of its edge.
- What else fills a block's middle or a whole lot: fenced basketball courts (128 x 89), a playground, parking lots.

### Corners
1. The row simply ends; its end wall is the cross street's face (most corners).
2. A CORNER STORE is the end building of a row: shop on the ground floor, the door on a cut (chamfered) corner, a
   sign band wrapped round both street faces, flats above (`philly_cornerstore_01`, 63 x 30, its long face on one
   street, its 30 face on the other; `shots\philly_03_corner_store_mini_market.jpg`).
3. A LOW SHOP fills the corner where two rows meet at a right angle: two storeys but lower than the rows
   (16 against 27), 27.5 x 33, door on the cut corner, a blank wall to the side street and a wider paved corner
   (14 from that kerb) (`philly_cornerstore_02`; `shots\philly_04_corner_shop_between_two_rows.jpg`).
Corner stores are the exception (not counted over the whole map: of the corners looked at, two had a store and
the rest were plain row ends).

### Commercial streets against residential ones
- Residential: 36 to 39 road, 8 walks, unbroken two-storey rows, kerb parking, no lots.
- Commercial (along the boulevard z 403 and the lots north of it): a 106-wide road; ONE-STOREY shops 12 to 18 high
  with big windows, 44 to 130 wide and 50 to 77 deep, either on the sidewalk (walk 11 to 12, building 68 deep:
  `philly_shop_02`) or behind their own parking lot (the strip mall: bays 60 to 100 deep in front, striped stalls);
  free-standing, gaps and lots between them; a few four-storey office blocks and, further on, towers of 155 to 580.
- So: houses make walls along the street; shops are low boxes with asphalt round them.

### A recipe that reproduces it
1. Block 140 to 160 deep x 340 to 480 long, kerb to kerb; streets 36 to 39 with 8 walks.
2. Along both long faces lay a row at the back of the sidewalk, units at their pitch, no gaps, fronts out; one
   design for 8 to 17 units, then switch (or recolour).
3. Leave the middle as cross-section A (8 walk), B (32 alley, open at both ends) or C (lawn / dark ground).
4. Short faces: leave them as bare row ends (the end units' side walls), or put a short run of 4 to 5 units facing
   the cross street when the block is section C (such runs of 4 and 5 exist in the map).
5. At some corners replace the end unit with a corner store, door at the corner (how often is the builder's
   choice: the map was not counted).
6. The commercial street is the exception (the map has one boulevard of it): wider road, low shops, parking lots,
   nothing attached.

## NEW HAMPSHIRE (in brief)

- The downtown grid is turned 5 degrees from the world axes. Sidewalk about y 7.4 to 7.6, road 7.1 (a kerb of 0.3 to 0.5).
- Streets: 32 kerb to kerb (two lanes, a yellow centre line, zebra crossings at junctions); sidewalks 9 to 11 (5 in places).
- MAIN STREET: buildings attached side to side, NO setback, straight on the sidewalk: an unbroken front of 166 studs
  or more (measured 29 + 32 + 105 wide in a line). Units 33 to 61 wide, 42 to 88 deep.
- Unlike Philly the HEIGHTS VARY from one building to the next: two to four storeys (31 to 46), one six-storey
  (70) in the same row; flat roofs with parapets; brick in brown, grey, yellow, pink-grey and sage green; a shop
  front with an awning on every ground floor; upper windows in regular rows; signs as 3D letters.
- The main street faces a TOWN GREEN across the road (lawn with paths, benches, trees, tents), not another row.
- Behind the main streets: towers 140 to 340 tall, a hospital, a courthouse on its own lot, parking lots.
- Outside downtown: detached houses (one design, 1SG_House1, repeated; a two-storey one; trailer homes) on lots
  along 32 roads, 60 to 110 apart; a strip of shops (72 x 40) behind a parking lot; a church (100 long) on its own lot.
- Why it lags and feels empty: 33,023 tree models (66,036 parts) in `Environment`; 225,015 parts of loose props;
  the settlements are far apart (houses lie from x -6,800 to 4,400 with forest and road between).

## What "blocks like South Philly, style of New Hampshire" comes to
Philly's geometry (the block, the unbroken rows at the sidewalk, the alley or walk in the middle, shops at corners,
low shops on the wide street) with New Hampshire's faces: brick main-street fronts of mixed heights and awnings on
the commercial faces and corners, the Philly rowhouses on the residential faces, and a green in place of one block.
