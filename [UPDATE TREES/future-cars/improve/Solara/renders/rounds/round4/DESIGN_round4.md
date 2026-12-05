# Solara, round 3: a closed grand tourer in the Roadsters' language (design; round 4 = a clean-up pass, below)

## Round 4 (clean-up before upload; no redesign)
After the user saw the round-3 car in Roblox Studio beside a Roadster ("Yes, clean up and upload"):
- Bonnet shut lines: the side lines (the loft's notch, 0.11 wide and deep) ease from full depth at z -4.40 to 0.04 at
  -3.28 and stop by -3.17; the rear line (z -3.22, 0.11 wide, 0.22 deep, its ends at the valleys) cuts the stop away, so
  the three grooves end in each other with nothing left standing. (The fin was the rear line's front wall where it ran on
  0.04 .. 0.07 up the fender pod's steep inner facet past the valley.) Over
  the front wheels the valley sits at x 1.50 (was 1.62 .. 1.64): the steered tyre's sweep reaches in to x 1.61 there and
  the deeper notch had opened into the wheel well.
- A-pillars: each runs 0.20 down into the cowl, its lowest segment's cabin face body colour (no dark notch at the foot).
- Header 0.30 further back (z 0.05): out of the driver's view (8 degrees down, 70-degree field).
- Sails (C-pillars): closed solids from the B-pillar to the fastback's foot, standing in the body: one clean line where each
  leaves the haunch's crest, running down into the deck at the foot.
- Door slots 0.11 wide, floors 0.13 under the side, each closed at the shoulder crease by a dark backer plate (the side
  leans out under the crease, so a slot opened the overhang through from below).
- The intake's ends at x +-1.26 (was 1.50): inside the nose's swept tip.
- Shoulder crease 0.05 further out along the doors and the rear quarter (a harder bend).
- Rear quarter: a slim dark vent under the shoulder crease, over the cove's roof (z 2.33 .. 3.35, 0.09 tall, 0.10 deep,
  rising 0.04 toward the rear, its ends raked).
- Default body colour (176, 148, 104), a deep warm champagne for Roblox's strong sun ((214, 196, 160) came out cream).
- See-through checks after it: 0 of 7,785 rays straight up pass; 5 of 3,968 straight across pass, all in the tail's last
  0.05 .. 0.25 (z 8.1 / 8.3), where the tail's own recesses (the plate's patch, the blade's slot, the outlets' band) wrap
  round its swept, leaning corners: the openings of recesses, not holes into the car.

Frame of every number: the game's car frame, studs. Wheels stand on y = 0 (the road), +Y up, -Z = the nose, +X = the car's right.
Half-widths are |x|. model.py is the source of truth: every number here is read from it or from export\report.json. The
round-2 car (the bubble-canopy streamliner) is kept for comparison in renders\rounds\round2\ (with its model, design and
report).

## The idea
The light car of the set and the family's elegant GT: a closed two-seat coupe on the game's own six-spoke wheels, drawn
the way the Roadsters are drawn (straight facets meeting in hard creases, a dark lower body, dark glass in a body-colour
frame, a full-width light bar on the tail's top edge, round outlets in a black valance), keeping what made Solara Solara:
two front fenders standing proud of a low bonnet, the orange face of two swept brows, the cove along each flank with its
lit floor, haunches either side of the wing pad, the full-width tail blade.

## How the body is drawn
One loft along z (38 stations) of a 24-point half-section of straight facets, every feature line a hard crease all along:
floor - black chamfer - W (the paint / black line, the door's foot) - the side, leaning out - H (the shoulder, the main crease)
- the shoulder facet - the crown (a narrow flat top between two creases, B0 outside, B1 inside) - the inner facet - V (the
valley; over the bonnet a notch 0.11 deep and 0.11 wide = the bonnet's shut line) - the gutter floor - the lid's edge (a
step at the rear lid) - the lid / bonnet - the centre. Flat CDT end caps with a level line where their colour changes.
- Front fenders: crowns 3.08 over the front axle with a flat top from x 1.92 to 3.34 (the steered tyre's sweep, 32 degrees +
  0.12 rise + 0.15 clearance, reaches up to y 2.97 over x 2.28 .. 3.38); the bonnet between them low (2.36 at the axle) and
  wide (its edge at x 1.34 over the wheels, round 4: the valley at 1.50), so the road shows between the pods from the seat.
- Beltline 2.72 along the cabin (the crown), shoulder crease 2.38 .. 2.46, paint line 1.05.
- Rear haunches: crown 3.06 over the rear axle, falling to 2.65 at the wing pad and 2.42 at the tail (the Roadsters' rear
  fenders fall to the tail); behind the rear wheel the gutter stays inboard of the swept tyre to z 6.2 and swings out to
  x 2.6 by z 6.5 (round 3 found the arch opening the gutter from above at z 6.0: fixed).
- Wing pad: the lid flat at y 2.45 from z 6.2 to 7.95, 3.66 wide; the gutters beside it at y 2.20 .. 2.24 (0.13 of air
  under the wing's endplates).

## Greenhouse (the Roadsters' kind)
One glass skin lofted along z (14 stations): the windscreen ramps from the cowl (z -2.45) to the header (z 0.05, round 4;
was -0.25); the roof (edge 4.06, centre 4.18 .. 4.24) to z 2.40; the fastback ramps down to the rear lid at z 5.90. The
windscreen's and the fastback's feet hug the body's cross-section. Body-colour frame strips (0.14 wide, dark Trim inner
faces; the A-pillars' lowest segment body colour inside): A-pillars + roof rails + the fastback's edges, the header, the
B-pillars at z 1.80. The door window ahead of the B-pillar; behind it the sails (C-pillars): closed solids (outer faces
paint, inner wall and front end dark) rising from just under the haunch's crest to the roof's edge, standing in the body
and running down into the deck at the fastback's foot. The roof is a dark glass panel between the rails. Glass judged with
the game's glass: (24, 26, 30), Transparency 0.2.
- Door: shut lines at z -2.55 and 1.80 (0.11 wide slots, floors 0.13 under the side, each closed at the shoulder crease by
  a dark backer), the paint line W its foot, the beltline its top, the B-pillar over its rear line.

## Cabin
The seats are the game's (hips at z 0.60); the tub, footwells and dash cut from the body under the glass: dash top 2.55,
the yoke's recess on the driver's side, a centre screen, door cards and a console; Interior role = tan / saddle.
Roof inner over both seats 4.096 (>= 4.0); head 0.27, shoulders 0.26 from the dummy.

## Lights and details
Nose: two swept orange brows (Accent) from the nose's centre out over the fender fronts, white head lamps under their outer
halves, a dark intake, a black splitter and lower nose (below y 0.50). Flanks: the cove from behind the front wheel to ahead
of the rear wheel, its floor a glowing Accent band facing out. Tail: the blade = a full-width lit bar at y 1.98 with red
lamp ends (TailLamp), the plate under it upright (normal (0, 0, 1), centre (0, 1.50, 8.214)), a black valance below y 1.12
with a recessed band holding the four round BOOST outlets and fins between them; a dark diffuser.

## Palette (renders and the shop card)
Body deep warm champagne (176, 148, 104) (round 4; round 3's (214, 196, 160) came out cream in Roblox's sun); accent warm
amber-orange (255, 128, 24); interior saddle tan (150, 92, 52); trim /
lower body (30, 31, 35); glass (24, 26, 30) at Transparency 0.2. colours.png shows it also in (196, 26, 32), (26, 50, 132),
(20, 20, 22). One mesh per role; no painted shading.

## Numbers (export\report.json)
(Round 4's final run.) Size 6.824 x 4.257 x 16.77. Triangles 11,814 (Paint 4,895, Trim 4,247, Accent 872, HeadLamp 40,
TailLamp 138, Glass 156, Interior 1,466). Wheels at x +-2.83, z -4.90 / 5.00, radius 1.35 (front steer); arch 1.59;
clearances front 0.188 / 0.185 steered, rear 0.141. Wing at (0, 2.45, 7.05), normal (0, 1, 0), width 4.6 (0.13 of air
under its endplates). Eye (-1.30, 3.45, 1.05), passenger (1.30, 3.45, 1.05). Yoke hub (-1.30, 2.60, -0.36), tilt 20.
First person, share of the lower half of the view: fenders 0.047, bonnet 0.039, cabin (dash, pillars) 0.791, road 0.123;
of the upper half: header 0.000, A-pillars and rails 0.102, clear 0.898.
