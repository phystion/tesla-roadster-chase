# Orbit: design, round 5 (round 4's flat wheels; one cowl vent panel in place of the twin bonnet vents)

All numbers are in the game's frame: Roblox studs, +Y up, the nose toward -Z, +X = the car's right, the road at y = 0.
model.py and export\report.json are the truth; this file holds the plan and the reasons. The round-4 set is kept in
`renders\rounds\round4\` (with its report.json and this file as it was), round 3's in `renders\rounds\round3\`, round 2's
in `renders\rounds\round2\`.

## Round 5: one fix
The user, looking at the round-4 car in Studio built from its uploaded meshes: "fix radiator on this car looks strange".
In Roblox's sun and bloom, the twin louvred bonnet vents read as two small yellow-striped rectangles floating in the
middle of the bonnet: thin edges caught the sun and the bright paint bloomed into the shallow dark.

The fix is the Roadster V1's own detail: ONE wide dark vent panel at the base of the windscreen.
- **Twin vents removed:** the bonnet is one clean plane again where they were.
- **Cowl vent panel:**
  - 3.00 wide, centred: 60 % of the bonnet's 4.96 at the cowl.
  - From z -4.26 to the windscreen's base line (0.002 into the dark cowl at z -3.60, so no paint is left between it
    and the glass): 0.66 front to back in plan, straight across like the base line.
  - 0.14 deep in the bonnet's own plane; square corners at the glass, front corners rounded 0.06.
  - Floor and walls are Trim, with no slats: no thin edges to catch the sun.
- **Bonnet shut line:** its cross line moves from z -3.90 to -4.44, 0.18 ahead of the panel, so the lid ends in front
  of it and the panel sits in the cowl.
- **First person:** the panel is hidden behind the cowl's edge from the eye, 0.0 % of the view below the horizon from
  both (-1.30, 3.50, 1.10) and the Roadster's (-1.30, 3.45, 1.05). The twin vents were 0.0 % too. The bonnet and cowl
  strip over the dash stays at 1.96 % / 1.00 %.
- **Unchanged:** everything else. Every BodyKits number and every round-4 measurement is the same.
- **Meshes:** only Paint and Trim changed. Accent, HeadLamp, TailLamp, Glass and Interior come out with the same
  surface as the uploaded round-4 files, so `export\` keeps those files' own bytes.

## What the user asked
- Round 3 (2026-11-23): "remember to use the wheels, make models similar to roadster v1,v2, colors need more variety";
  they chose "Both keep hovering" and "Same style as the Roadsters". So Orbit is a closed coupe in the Roadsters'
  language that still hovers.
- Round 4: "remember each car even floating ones need to have the same tieres". Orbit STILL HOVERS, but its four hover
  units are now the game's own wheel and tyre turned flat (axle vertical, rim face down) in housings at the corners.

## The idea
Orbit is the small, friendly, cheapest car of the set: a closed compact coupe drawn the way the Roadster V1 and V2 are
drawn (planar crisp surfaces, one main crease, a dark lower body, one dark glass sheet between body-colour rails, a
full-width red tail bar, a black valance with round outlets). Its own identity:
- **A tall cabin on a short body:** roof 4.30 (the Roadster's 4.02), 13.45 long (the Roadster's 14.9).
- **Folded wheels:** the four wheels lie flat under the corners, half in the body's sides, as if folded up for flight.
  Seen from the side, each tyre's tread is a dark band under a straight-topped arch. From above, each wheel pokes
  about 0.3 past the waist. From below, you see the whole six-bar rim face.
- **The signature:** the violet halo band at the waist, crossing the nose and the tail. Its colour is repeated by the
  hover emitters at each wheel.
- **Its own colour:** Orbit Yellow.

## The flat wheels (round 4)
The wheel is not modelled or exported. It is the game's `Visuals.Kit.wheel`: the Roadster's six-bar wheel. Its tyre is
2.6 across (RW 1.3), TW 0.9 wide at the front and TWR 1.1 at the rear, with the rim pieces on its outer face (+X).
KitCar scales every piece about the axle by radius / 1.3. The renders draw a stand-in with the tyre section and rim
levels of `build\tools\wheel_model.py` and the game's colours.

| | front (FL / FR) | rear (RL / RR) |
|---|---|---|
| centre (the tyre's middle) | (-+2.45, 1.255, -4.75) | (-+2.45, 1.350, 4.50) |
| radius | 1.25 (scale 0.9615) | 1.25 |
| height (= tyre width x scale) | 0.865 | 1.058 |
| rim face (lowest point) | 0.822 | 0.821 |
| tyre top (its back) | 1.688 | 1.879 |

- **Axis:** (0, -1, 0). The wheel frame's +X (the rim face) points straight down. There is no tilt: a few degrees of
  outward tilt would only show the dark sidewall from the side, since the white disc sits 0.1 deep inside the tyre's lip.
- **The car's lowest point** is the rim faces at 0.82. The body's own lowest point is 0.84 (the floor under the cabin).
- **jets:** the same four centres, pointing (0, -1, 0).

### The housings
- **Shape:** each housing is the wheel's cylinder grown 0.15 all round (radius 1.40, 32 sides) from under the car up to
  0.15 over the tyre. It leaves the body's side as the arch: an opening with vertical jambs and a straight top edge,
  1.84 at the front and 2.03 at the rear.
- **Clearance (checked):** at least 0.143 radially (the wall's flats), and 0.15 over the tyre.
- **Liner:** dark (Trim) all round, closing the body behind the wheel.
- **Hub stub (Trim):** a short dark stub, radius 0.24 with a 0.34 flange, from the ceiling down to 0.02 over the tyre's
  back at its middle. It is the folded axle. It shows through the gap over the tyre in the side view and in
  `housing_FR_no_wheel.png`.
- **The emitter ring (Accent, violet):**
  - The arch's top edge is bevelled 45 degrees, 0.06, along the opening, with lit ends at the jambs. It shows as a
    violet line over each tread from the side and the 3/4 views.
  - A lit step rings the housing's mouth under the car, 0.10 wider than the liner and up to just over the floor. It is
    a "C" that stops 0.25 short of the floor's outer edge, so it never shows as notches at the foot of the arch. From
    below it is a violet ring round each tyre.
- **Clear of everything else:**
  - The cabin: the front housing is 0.105 from the footwell at its lit ring under the floor and 0.20 above it; the
    rear housing is 0.55 from the rear bulkhead (measured from the cutters, not the finished mesh).
  - The front housing is 0.33 from the head lamp pockets.
  - The rear housing is 0.35 from the valance band and the outlets' bores.
  - The wing deck and its endplates are unchanged.

### Plan and side (key stations)
| station | z | what |
|---|---|---|
| nose (the bonnet's front edge) | -6.80 | top 1.96; the face leans back 0.30 per stud down to the chin at 1.00 |
| front wheel | -4.75 | housing z -6.15 .. -3.35; arch top 1.84 |
| bonnet shut line (across) | -4.44 | the lid's rear edge (round 4: -3.90) |
| cowl vent panel | -4.26 .. -3.598 | one dark recess, 3.00 wide, 0.14 deep, at the windscreen's base (round 5) |
| windscreen base (cowl) | -3.60 | 2.80; A-pillar foot at -3.48 |
| door lines | -3.25, 1.85 | 0.05 wide, 0.07 deep |
| roof front corner | -1.45 | 4.20 |
| roof crown | 0.6 | 4.30 |
| side intake | 2.30 .. 3.08 | ahead of the rear arch, under the halo |
| roof rear corner | 2.50 | 4.22; the door glass ends at 2.45 |
| rear wheel | 4.50 | housing z 3.10 .. 5.90; arch top 2.03 |
| hatch glass end | 4.70 | meets the deck at 3.05 |
| wing lid | 4.82 .. 6.48 | flat at 3.32 from 5.12 to 6.30 |
| tail (top edge) | 6.65 | 3.05; the face leans in 0.25 per stud |

The body's lines are unchanged from round 3:
- **Waist M:** half-width 2.55 at the nose's corner, 3.36 over the front wheel, 3.28 along the doors, 3.40 over the
  rear wheel, 3.14 at the tail. Height 1.92 at the nose, 2.38 to 2.46 along the doors, 2.70 at the tail.
- **Halo:** 0.09 tall, 0.05 deep, its middle 0.10 under M.
- **Paint / black line D:** 1.25 at the nose, 1.30 to 1.40 along the doors, rising to 1.80 at the tail.
- **Overall:** body 6.80 wide (7.40 over the wheels' treads), 4.30 tall, 13.45 long.

## Detail added in round 4 (the coordinator: "the plainest of the three"; "keep it clean")
- **Bonnet:** round 4's two louvred vents are replaced in round 5 by the single cowl vent panel described above.
- **Flanks:** a side intake ahead of each rear arch, under the halo. It is a trapezoid 0.78 long and 0.56 tall with its
  front edge raked forward, 0.14 deep, dark inside.
- **Shut lines:** the door lines and the bonnet line are 0.05 wide and 0.06 to 0.07 deep (they were 0.04 x 0.04).
- **No mirrors:** the Roadsters have had none since 2026-10-24 (VisualsV2: "No side mirrors").

## Cabin (unchanged)
- **Seats:** the game's seats (hips x +-1.30; built at z 0.75, checked at 0.60 and 0.75). Floor 0.89 inside, hull
  0.84. Tub walls x +-2.48.
- **Colours:**
  - Interior (the player's cabin colour): door cards, bulkhead, dash face, console sides, seat cushions and faces.
  - Trim (dark): the floor, dash top, armrests, pulls, speakers, screen recess and vents, and the inner faces of the
    rails and C-pillars.
  - Paint: the seat backs' centre stripe.
- **Dash and yoke:** dash lip 2.62. The yoke hub is at (-1.30, 2.60, -0.36), tilted 20 degrees, with a clear disc of
  0.92 x 0.55.
- **First person:** eye (-1.30, 3.50, 1.10). The glass is hidden in first person. The A-pillar is 0.19 across the
  view, the rails and pillars cover 6.4 % above the horizon, and the road shows from 8.5 degrees down.

## Mounts (unchanged)
- **Wing:** at (0, 3.32, 5.66), normal (0, 1, 0), width 4.44. The endplates, out, have 0.165 of air over the deck.
- **Plate:** a recess at (0, 2.15, 6.394), normal (0, -0.243, 0.970).
- **Thrusters:** (+-0.72, 1.459, 6.159), pointing straight back, radius 0.19.

## Palette (unchanged)
- **Body:** Orbit Yellow (255, 198, 26). The player can repaint it.
- **Accent:** violet (176, 72, 255). It covers the halo, the outlets' throats and, now, the wheel emitters.
- **Interior:** graphite (54, 56, 62).
- **Trim:** (30, 31, 35).
- **Glass:** (24, 26, 30) at transparency 0.4.
- **The wheels:** the game's own colours, repainted by the RIMS items.
