# Orbit: design, rounds 6 to 8 (a modern future hover coupe; round 7: its flat tyres shown; round 8: tilted wheels)

All numbers are in the game's frame: Roblox studs, +Y up, the nose toward -Z, +X = the car's right, the road at y = 0.
`model.py` and `export\report.json` are the truth; this file holds the plan and the reasons.
- **Earlier rounds:** round 6 is kept in `renders\rounds\round6\` (with its report, script and this file as it was) and
  its export in `export_round6\`; round 5 in `renders\rounds\round5\`, round 4 in `round4\`, round 3 in `round3\`.
- **Uploaded meshes:** the files that are uploaded and standing in cars2 (round 5's) are copied in `export_uploaded\`.
- **This file:** sections (a) to (c) were written before round 6's modelling (the brief asks for that). Rounds 8 and 7
  are the next sections; the round-6 numbers further down are r21's, with round 7's changes noted where they differ.
  Round 7 is kept in `renders\rounds\round7\` (renders, script, this file, the report) and its export in
  `export_round7\`.

## Round 8: the wheels tilted outward (2026-11-23)
The user, after round 7 standing in Roblox with the game's real wheels (a plain black drum showed: the tyre has no tread
pattern, and its lettering and white six-bar rim faced the road), asked "Upload Orbit as it is now, or tilt its wheels
outward first so the white rims show?": **"Tilt wheels first"**.
- **The rule (read from the staged code, not guessed):** `BodyKits.flatFrame(w) = CFrame.new(w.at) * CFrame.Angles(0, 0,
  side * (tilt - 90 deg))`, side = the sign of `at.X`: the knuckle turns about the car's Z axis through `at` (the tyre's
  middle); its +X (a right wheel's outer face; a left wheel's outer face is its knuckle's -X, Visuals turning that tyre
  half round) looks `tilt` degrees outward from straight down. KitCar welds the tyre to the knuckle ("HoverWheel") and
  spins it slowly about that axle (`tWeld.C0 = Angles(-spin, 0, 0)`, `hoverSpin` 0.2 a second). So the rim's normal is
  (side sin t, -cos t, 0): the wheel's OUTBOARD edge rises and its INBOARD edge drops; the tyre's highest point is its
  back's outboard edge (in the wheel's own words the "raised inner edge": the edge of its inner face), its lowest the rim
  face's inboard edge ("the outer-lower tyre edge"). The stand-ins, the clearance cylinders, the tread and rim samples are
  all posed by exactly this frame (`wheel_axes`).
- **Tilt 37 degrees, all four** (left and right mirrored by the rule). Measured over 25 .. 45 (`--vis --tilt`): below 35
  the far near-side wheel from each 3/4 camera (the rear wheel from the front 3/4, the front wheel from the rear 3/4) turns
  past 80 degrees and counts nothing (34: 2 .. 10 %); 35 passes on the edge (43 .. 57 %, its points at 79 .. 80 degrees);
  37 holds 51 .. 63 % with its points at 78.6, and the side cameras see 94 .. 98 % at mean cosines 0.41 .. 0.55. Every
  degree more lifts each pod about 0.025: 37 is the least tilt that meets every target with about two degrees in hand.
- **Wheels:** `at` x +-2.45 and z -4.95 / +4.60 as before; y raised so the lowest point stays 0.55 over the road (front
  1.6479, rear 1.7247): the bounding cylinder's lowest corner 0.550, the game's tyre (its outer shoulder rounded) 0.588;
  the body's own lowest point stays 0.86 (the floor): the wheels hang 0.27 .. 0.31 under it (the hover look). The tyres'
  highest points 2.746 (front), 2.899 (rear).
- **Housings:** a 20-sided cylinder round each tilted axle, radius 1.40 (0.15 round the tyre, 0.133 at its flats), from
  0.15 over the tyre's back (the dark ceiling) along the axle down and out through the road: the wheel turns in it with
  0.12+ all round the whole solid it sweeps; it is open along the rim's own direction, so the rim face looks out and down
  through it. The hub stub runs down the tilted axle to 0.02 off the back.
- **Turbine pods (the caps):** over each wheel a shroud round its axle (the outboard 240 degrees of a solid of revolution
  joined onto the body): its top 0.09 over the housing's ceiling, domed toward the axle, its side 0.12 round the housing's
  wall, a 0.20 crown between them; the paint down to the pod's lip less 0.18, then a dark band to the lip (0.12 along the
  axle from the wheel's middle in front, 0.18 at the rear: above the rim face, so the pod never hides the rim from a camera
  that faces it). The crowns stand at 3.02 (front, at x 3.22) and 3.17 (rear, at x 3.16), the lips at 2.47 / 2.50 at the
  wheels' outboard side. The front pods rise 0.22 over the bonnet's centre line (2.80 at the wheel): the tilted wheel's
  raised edge needs that cover. The rear pods come level with the tail deck (3.18 at the wheel) beside its dark walls and
  are the haunches' crowned tops now (the round-7 crest line is gone).
- **Light:** the violet line runs along each pod's lip (a notch 0.07 tall, 0.06 deep, its back face lit, looking out over
  the rim), over the lip's length that stands clear of the body (front -106 .. +57 degrees, rear -62 .. +70 from the
  outboard-up direction).
- **Width:** the pods 3.73 out, the game's tyres 3.67 (front) / 3.72 (rear), their bounding cylinders 3.71 / 3.77: 7.53
  over the tyres at most, under the 7.6 limit, so the wheels stay at x +-2.45. The row's size 7.46 x 4.36 x 13.80, hit
  (3.73, 6.95) (round 7: 7.40, hit 3.70).
- **The tread:** the pods cover the tyres' upper tread by design (it was the plain drum); the treads are still measured:
  9 .. 21 % (round 7: 26 .. 49).
- **What else moved:** the pods' seams with the body are hard edges (one clean valley each; a smooth shading smeared their
  zigzag); the tail's corners behind the rear pods are a little fuller (`BULGE` 0.21 at z 6.4, 0.16 at the Kamm edge;
  were about 0.13 / 0.10); the head-lamp blade now ends where the front pods begin (4.63 wide, was 5.03 with its ends wrapped
  round the nose's corners, which the pods now cover). The canopy, its crown, the tail blade, the tail, the diffuser and
  the cabin are as round 7 (the Glass and TailLamp meshes hold the same triangles; the Interior is the same surface,
  triangulated afresh). 11,614 triangles (Paint 3,466, Trim 5,706, Accent 876, HeadLamp 90, TailLamp 30, Glass 792,
  Interior 654).
- **Render rounds:** r24 (the tilt at 37, the pods; every check passed), r25 (the seams hard, the dome rounder, the
  tail's corners fuller). Before them, quick stills and `--vis` runs only.

## Round 7: the flat tyres shown (2026-11-23)
The user, after round 6 in Roblox, asked what the wheels should be (hidden, shown flat, upright): **"Show flat tyres"**.
Their standing rule: "each car even floating ones need to have the same tieres".
- **Wheels:** out to x +-2.45 (were +-2.10); z (-4.95 / +4.60), heights, radius 1.25, flat, axis (0, -1, 0), fixed and the
  tyre widths unchanged. Each tyre's outer edge (3.70) stands 0.32 out of the waist (3.38) and 0.13 .. 0.17 out of its cap.
- **Caps:** over each wheel the body ends in a cap whose underside is 0.15 over the tyre (front 1.838, rear 2.029). Under
  it the wheel's outer half is open from the road up (a "D" in plan: the housing's inner half closes the tyre's inner
  side, everything outboard of the axis is open for +-1.40 along the car), so the whole height of the tread is seen from
  the side and the 3/4 views. The paint ends 0.18 over each cap's underside (a dark lip), flat over the opening, its ends
  easing down to the sill line by +-2.15.
- **Light:** the round-6 rings at the nacelles' mouths are gone; a violet line runs along each cap's lower edge (a lit
  notch 0.07 tall, 0.07 deep in the lip's outer corner, facing out and down onto the tyre), unbroken from the opening's
  front to its rear.
- **Measured (cameras on the car's right: side 20 out at y 2.0 and 5.0, 3/4 22 out at 45 degrees at y 5.0):** the
  near-side tyres' treads are seen 46 .. 49 % from the sides (round 6: 0) and 26.5 .. 46 % from the 3/4 views (round 6: 0).
  About 50 % is the most any camera can see (the half of the tread facing it). The white rims face the road: only seen
  from below.
- **Canopy crown:** 0.10 higher over the heads (the roof's peak 4.36 at z -0.40, was 4.30): Roblox's seated avatar had
  0.064 of glass over it; the glass over the head's centre is 4.237 now (was 4.141).
- **Rear haunches:** a fuller crown and one crisp crest line along each (z 3.5 .. 6.6): in Roblox's sun they read as
  flat slabs.

## What the user asked
"make sure models look like modern futuristic cars" (2026-11-23, after seeing round 5 in Roblox Studio). Their earlier
words still stand:
- "make models similar to roadster v1,v2", "colors need more variety";
- "each car even floating ones need to have the same tieres": Orbit hovers on the game's four wheels laid flat;
- no bubble pods (round 2 was refused).

The brief (`improve\BRIEF_Round6_modern.md`) sets eight checkable points and Orbit's own character: a compact, friendly
future hover coupe, a one-volume teardrop, the four flat wheels in clean round turbine nacelles at the corners, their
mouths ringed with a continuous violet light line.

## (a) Five things in the round-5 car that read OLD
1. **A 1970s wedge profile.** A flat bonnet plane meets a flat, upright windscreen at a crease (a 15 degree bonnet
   against a 33 degree screen), with a cowl vent panel in the step between them.
2. **Drawn panel work.** A bonnet lid outline, door shut lines as black strokes, a side intake notch.
3. **An old face.** Two small rectangular lamp boxes in a flat upright nose face, with a dark chin slot under it.
4. **A three-box greenhouse on slab sides.** Body-colour rails and C-pillar "sail" panels frame the windscreen, the side
   windows and a separate hatch glass. Tall flat flanks carry one horizontal line (the halo).
5. **A notch tail and boxy wheel slots.**
   - A raised ducktail lid on a flat deck, a vertical tail face and a square plate box.
   - The flat wheels show in rectangular side slots as plain black drums.

## (b) The side silhouette in one sentence (as planned; the final numbers in brackets)
One unbroken arc runs from a low rounded nose (its tip 1.85) up a long raked screen with no break to a roof peak of
4.30 at z -0.40, ahead of the car's middle. It falls as one fastback over a gently sloping tail deck to a sharp Kamm
edge (2.86). The yellow body floats over a dark undertray on four round, violet-ringed hover nacelles at the corners.

## (c) The modern cues used, and where
1. **One-line silhouette:** the top line `Y_TOP` is one smooth curve from the nose to the Kamm edge.
   - The glass starts ON that curve (z -4.40), so bonnet and screen are tangent where they meet (0 degrees: the bonnet
     runs at 9 degrees, the line at the glass's tip at 13, the screen steepening to 24 at z -2.8).
   - The peak is at z -0.40; the car's middle is z +0.05.
   - The tail falls from 3.27 at z 4.30 to 2.86 and narrows in plan from the haunches (7.4 wide) to the Kamm face
     (5.8 at its foot, 4.48 at the edge).
2. **One dark canopy:** one glass teardrop (role Glass) from z -4.40 to its point at z +4.40, no pillars, no rails, no
   body-colour panel anywhere in it. It wraps down to the shoulder crease (0.003 inside it). From above a teardrop.
3. **Taut skin, two lines per side, both the full length:**
   - the shoulder crease (the bonnet's edge, the canopy's edge, the tail deck's edge);
   - the lower crease, where the paint ends over the dark undertray: along the sills, then over each nacelle as an arch.
   - No lids, no shut lines, no vents in the paint, no handles, no mirrors (the Roadsters have none).
4. **Closed EV nose:** a smooth rounded nose between the two front nacelles. One thin dark slot low on its face (1.90 x
   0.08, 0.15 deep). No grille, no lamp boxes, no badge.
5. **Light is the decoration:**
   - one head-lamp blade, 0.10 tall, across the nose face and wrapping its corners (a slight smile: it rises 0.24 to
     the corners);
   - one tail blade, 0.08 tall, right under the Kamm edge, wrapping onto the tail deck's side walls;
   - violet Accent lines: a continuous ring round each nacelle's mouth (the signature; round 7: a line along each
     cap's lower edge instead), one line along each sill
     undercut (0.06), and the diffuser's mouth outlined (0.05).
6. **Aero in dark trim:**
   - Below the lower crease everything is dark: the sill undercut, the nacelle walls, the floor (20 % of the body's
     height at the sills; all of each nacelle under its arch).
   - The Kamm face under the tail blade is dark, and the tail deck's side walls are dark: the deck reads as one blade
     (the wing pad) standing over the haunches, its edge overhanging its walls by 0.06 (an air path between the deck and
     each haunch).
   - A deep diffuser (0.40) with four fins, the BOOST outlets inside it (a venturi tail).
7. **Stance:** the nacelles are the corners: wheels at x +-2.10 (round 7: +-2.45), z -4.95 / +4.60 (a 9.55 wheelbase); the nose is 0.30
   ahead of the front nacelles, the Kamm edge 0.75 behind the rear ones. The flat wheels are as before: radius 1.25,
   flat, fixed.
8. **Rear:** fastback, sharp Kamm edge, the blade on it, the diffuser under it with the thrusters inside, the wing pad
   flat across 4.44 (the deck slopes 0.12 over the blade's 0.9: within the check).

## Key stations (side, x = 0)
| z | what |
|---|---|
| -6.85 | nose tip: top 1.85, chin 1.00 (a small flat face with the head blade at 1.62 and the slot at 1.40) |
| -6.55 .. -3.35 | front nacelles (wheel centre z -4.95; nacelle radius 1.60; housing radius 1.40; round 7: wheel x 2.45, its cap 1.12 out from the axis, the opening -6.35 .. -3.55; round 8: the wheel tilted 37, its pod -6.47 .. -3.43) |
| -4.40 | the canopy's front tip on the centre line (2.90), on the one curve |
| -0.40 | roof peak 4.30 (round 7: 4.36) |
| 1.20 | the canopy's sides start to taper to its point |
| 3.00 .. 6.20 | rear nacelles (wheel centre z 4.60; round 8: the wheel tilted 37, its pod 3.08 .. 6.12) |
| 4.40 | the canopy's rear point (3.24) |
| 4.60 .. 6.95 | the tail deck (the wing pad, x +-2.24), its side walls dark; the wing's middle z 5.66 at 3.05 |
| 6.95 | the Kamm edge 2.86, the tail blade 0.10 under it; the dark Kamm face leans 0.55 in at its foot |

## Plan (half widths)
- **Shoulder crease:** nose 1.40, 2.66 at z -4.8, 2.90 along the cabin, 2.24 along the tail deck.
- **Lower crease:** 3.38 at the doors; round each nacelle on a circle of 1.60 about its wheel (out to 3.71; round 7: 1.12
  about the wheel at x 2.45, out to 3.57); 2.90 at the
  Kamm face. The nacelles' circles are blended into the waist with a smooth max that widens toward the nose and the
  tail, so they flow into them without a fold.
- **Canopy:** base line z = -4.40 + 0.90 (x / 2.95)^2 at the front, the shoulder crease along the cabin, then tapering
  behind z 1.20 ((1 - t^2.5)^0.4) to its point at z 4.40.

## Heights
- Shoulder crease: 1.72 at the nose, 2.50 at z -5.4, 2.60 at the canopy's tip, 2.70 at the cabin, 2.98 at the tail.
- Lower crease: 1.55 along the sills; arches over the nacelles to 1.97 (front) and 2.15 (rear) (round 7: 2.02 / 2.21, flat
  over each opening), each a rounded hump 2.05
  long either side of its wheel; 1.88 at the Kamm face; 1.25 at the nose tip.
- Floor 0.86 (the body's lowest point); the flat wheels' rim faces 0.82 under it (the hover gap; round 8: the tilted
  wheels' lowest points 0.55 .. 0.59).

## What stays (BRIEF_COMMON)
- the seats, the cabin (tub, dash, console, yoke recess, column), the eye (-1.30, 3.50, 1.10) and the yoke mount;
- the roles, the palette and the budget; the checks;
- the flat wheels (radius 1.25, flat, fixed).

The cabin's "upper" air box went: the canopy's opening gives the headroom. The dash top is cut level with the door tops
(2.52, the canopy's dark shelf).

## Palette (unchanged)
- **Body:** Orbit Yellow (255, 198, 26).
- **Accent:** violet (176, 72, 255): the nacelle rings, the sill lines, the diffuser outline.
- **Interior:** graphite (54, 56, 62).
- **Trim:** (30, 31, 35).
- **Glass:** (24, 26, 30) at transparency 0.4.

## What changed over the render rounds (r18 .. r21)
- **Before r18** (quick stills): the first body had a flat-topped nose shield over the front nacelles, a raised box
  deck between two pods behind and slab flanks: a "dog bone" from above. Reworked: a pebble nose; the lower crease
  arching over dark nacelles; a fuller waist (2.97 -> 3.38); soft barrel flanks; the fastback running on to a lower Kamm
  edge (3.14 -> 2.86); the canopy widened to 2.90 (head room); the tail deck's walls and the Kamm face made dark.
- **r19:** the cabin check's test points inside the dash are skipped; the sill line raised to 1.55; the deck's walls
  lean in under its edge; longer arches.
- **r20:** arch feet eased; the nacelles blended into the nose and tail with a wider smooth max (a fold at the nose's
  corners); denser stations round the nose; fewer elsewhere (budget).
- **r21:** the lower tail widened (2.58 -> 2.90 at the Kamm face) so the rear haunches flow into it.
