# Nightfall, remodel round 1: design (written before modelling, 2026-11-22)

All numbers in the GAME frame: studs, y up from the road (y = 0), -Z = the nose, +X = the car's right, x = 0 the centre line.
The model is built in this frame (`model.py`); only the Blender renders turn it (x, -z, y).

## The idea
A long, low, dark HOVER COUPE after the user's reference 1 (`[ new models\refs\ref1_black_hover_car_blue_lights.png`): a black car
floating on four glowing units at its corners, a cyan light outline round its nose and along its flanks, a wide dark glass roof.
Made sharp in a stealth-aircraft surface language: every panel a flat facet, the facets meeting in crisp creases that run the length
of the car, every opening cut on one shared rake (55 degrees, leaning back at the top) like the saw-tooth edges of a stealth jet.
Legendary, $650,000, the faster of the two reference-image cars: it should look the fastest thing in the lot from 100 studs.

**Signature (one idea, readable from 100 studs): a black arrowhead outlined in cyan, floating on four lift fans.** One continuous
cyan line runs in a groove just above the CHINE (the car's sharp widest crease): from the left tail corner forward along the flank,
round the arrowhead nose as a chevron and back down the right flank. Under the four corners the LIFT FANS (octagonal turbine
housings in faceted arches, a glowing octagon with a dark cross of stator vanes facing the road) light the ground.

## What it fixes (against today's Nightfall, `shots\modelled\Nightfall_*.png`, `shots\in_game_nightfall_*.jpg`)
| today | now |
|---|---|
| soft lumpy lofted blob, wobbly highlights | flat facets between 13 key stations, designed creases marked hard (chine, shoulder, deck edge, belly edge, bonnet valley) |
| lamps and glows laid on the skin | every light sits in a cut recess: chine groove (Accent floor, Trim walls), head-lamp slits, tail-bar channel, fan emitters |
| a dark dome for glass, a few boxes inside | a thin see-through canopy over a real cabin: tub, floor, dash with screen recess and yoke column, console, two bucket seats, door cards, rear bulkhead |
| a driver's head would sit at the glass (seat 1.75 high) | the game's seats (hips x -1.30 / +1.30, z 0.60, cushion top 0.88): canopy inner >= 4.0 over both heads |
| cans with rings stuck under the body | lift fans built into faceted arches at the corners (housing Trim, emitter Accent), the arch liners Trim |
| its own wing | no wing: a flat rear deck for the game's wing items (`wingMount`) |
| vertex colours inside roles | one tone per role, depth from geometry only |

## Outline (key stations; between stations every point moves in a straight line, so the panels are flat facets)
Half-section points, bottom centre round to top centre: B belly centre, K belly edge, C CHINE (widest crease), U shoulder crease,
D top edge (fender crest / deck edge), M inner top crease (bonnet valley / deck panel edge), T top centre.

| station z | what | B y | K (x, y) | C chine (x, y) | U (x, y) | D (x, y) | M (x, y) | T y |
|---|---|---|---|---|---|---|---|---|
| -8.05 | nose face (the chisel, 2.8 wide) | 0.90 | 1.15, 0.92 | 1.40, 1.20 | 1.30, 1.36 | 1.10, 1.43 | 0.45, 1.42 | 1.44 |
| -7.60 | nose corner | 0.88 | 2.00, 0.90 | 2.30, 1.26 | 2.15, 1.52 | 1.90, 1.62 | 0.65, 1.58 | 1.62 |
| -6.70 | leading edge | 0.82 | 2.65, 0.84 | 3.05, 1.32 | 2.92, 1.80 | 2.55, 1.98 | 0.95, 1.86 | 1.92 |
| -5.60 | front fan | 0.80 | 2.95, 0.84 | 3.42, 1.40 | 3.28, 2.02 | 2.80, 2.24 | 1.10, 2.04 | 2.10 |
| -4.30 | front fender crest | 0.80 | 3.08, 0.84 | 3.52, 1.46 | 3.38, 2.12 | 2.88, 2.34 | 1.18, 2.14 | 2.20 |
| -2.90 | cowl | 0.80 | 3.08, 0.84 | 3.52, 1.50 | 3.36, 2.22 | 2.92, 2.46 | 1.22, 2.50 | 2.56 |
| -1.00 | cabin (dash) | 0.80 | 3.05, 0.84 | 3.52, 1.53 | 3.34, 2.38 | 2.95, 2.70 | 1.50, 2.80 | 2.84 |
| 1.20 | cabin (seats) | 0.80 | 3.05, 0.84 | 3.52, 1.56 | 3.34, 2.42 | 2.95, 2.78 | 1.50, 2.88 | 2.92 |
| 3.20 | behind the cabin | 0.80 | 3.06, 0.84 | 3.52, 1.58 | 3.38, 2.50 | 2.98, 2.88 | 1.60, 2.96 | 3.00 |
| 4.90 | rear fan / haunch | 0.80 | 3.08, 0.84 | 3.52, 1.60 | 3.40, 2.55 | 3.00, 3.00 | 2.25, 3.00 | 3.00 |
| 6.40 | deck (wing mount) | 0.92 | 3.05, 0.95 | 3.52, 1.62 | 3.40, 2.52 | 3.00, 2.92 | 2.30, 2.98 | 2.98 |
| 7.70 | tail corner | 1.15 | 3.00, 1.15 | 3.50, 1.64 | 3.38, 2.50 | 3.00, 2.88 | 2.30, 2.97 | 2.98 |
| 8.05 | tail face (flat, dark) | 1.25 | 2.95, 1.25 | 3.42, 1.66 | 3.30, 2.48 | 2.95, 2.85 | 2.30, 2.96 | 2.97 |

- Side view: a wedge. Nose top 1.44, cowl 2.56, canopy crown 4.32 over z 0.4 .. 1.6, rear deck 2.98 (flat, x -2.3 .. 2.3, z 4.9 .. 8.05),
  tail face 1.25 .. 2.97. Belly flat at 0.80 (the lowest body point together with the fans' undersides) from z -6.7 to 4.9, rising to
  1.25 at the tail (diffuser kick).
- Top view: an arrowhead nose (2.8 wide chisel, swept edges reaching the full 7.04 by z -4.3), parallel flanks, a wide square tail
  (6.84). Canopy a teardrop: base from the cowl point (z -3.05) to a point on the deck (z 5.1), widest 5.56 at z 0.4 .. 1.4.
- Front view: the chisel nose under a low bonnet that rises between two faceted fender crests; the canopy bubble above.

## Canopy (glass, one thin sheet, transparency 0.35 in game) and cabin
| z | -3.05 | -2.70 | -2.20 | -1.50 | -0.60 | 0.40 | 1.40 | 2.30 | 3.10 | 3.90 | 4.60 | 5.10 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| base half width | 0 | 1.25 | 1.95 | 2.40 | 2.66 | 2.76 | 2.78 | 2.66 | 2.30 | 1.65 | 0.85 | 0 |
| crown y | 2.56 | 2.88 | 3.28 | 3.72 | 4.08 | 4.27 | 4.32 | 4.22 | 3.95 | 3.55 | 3.20 | 3.00 |
Sections: a superellipse (exponent ~2.4) from the base (on the body, tucked 0.03 under it) to the crown: flat over the heads, no
pillars (A-pillar width 0). A thin dark canopy rail (Trim) along the base. Windscreen rake about 32 degrees.
- Cabin tub: walls 0.12 inside the canopy base, floor y 0.83 (the belly is the lowest point at 0.80; the game's cabin floor is 0.75:
  a hover car cannot go lower), footwell under the dash z -3.0 .. -0.72, rear bulkhead z 2.75.
- Dash: face at z -0.72, top 2.62 at z -1.0 (limit 2.75), sloping to 2.70 under the screen; centre screen recess; a recess and a
  column stub for the game's yoke at (-1.30, 2.60, -0.36) (the column runs forward-down along the yoke's 20-degree tilt).
- Seats (both): cushion top 0.88 under the hips (x -1.30 / +1.30, hip joint z 0.75), back reclined 18 degrees, headrest to 3.85,
  side bolsters; centre console x -0.30 .. 0.30. Door cards with an arm rest.
- Fit targets: head top 3.83 under glass >= 3.98 over x -1.8 .. -0.8; shoulders x -2.3 .. -0.3 with walls at >= 2.45; legs clear
  z -2.0 .. 1.6; first-person eye (-1.30, 3.45, 1.05) sees the nose over the dash.

## Lift fans (hover units) and the rest
- Fan centres (x, y of the underside, z): FL (-2.50, 0.80, -4.85), FR (2.50, 0.80, -4.85), RL (-2.50, 0.80, 4.95), RR (2.50, 0.80, 4.95).
  Housing: octagonal, apothem 0.80, y 0.80 .. 1.80 (top buried), its lower edge chamfered (the chamfer glows: Accent, a cyan line seen
  from the side), the underside an octagonal emitter recess glowing (Accent) behind a dark hub and four stator vanes (Trim).
  Arches: a hexagon in side view (bottom z +-1.35, top z +-1.0 at y 1.38), cut x 1.55 .. out, liners Trim.
- Splitter: a dark blade under the nose, 0.18 ahead of it, y 0.84 .. 0.93, back to z -6.3. Front intake: a dark slot below the chine
  across the nose face and along the lower leading edges.
- Head lamps: two recessed slits along the upper leading edges (lens = HeadLamp). Tail: one full-width recessed light bar on the flat
  dark tail face (TailLamp), two flat 2D thruster outlets below it (BOOST), a diffuser tunnel with three fins.
- Door: a canopy-and-door unit, its shut line a real groove on the 55-degree rake. Side intake behind it (parallelogram, slats).
- Wing mount: the flat deck, centre (0, 2.98, 7.15), normal +Y; the game's wing (6.9 wide blade, end plates to x +-3.65, 0.12 over the
  deck when deployed) clears every body line behind the haunch crest (z 4.9).

## Roles and tones
Paint (the player's colour; renders: mid grey, and the game's Black 27, 31, 40), Trim one dark tone (24, 25, 28: belly, liners, tail
face, splitter, fans, rail, slats), Accent cyan (40, 230, 255; Neon), HeadLamp, TailLamp, Glass, Interior (the player's cabin colour;
renders: the default Ivory 225, 220, 206).

## AS BUILT (after seven render rounds; the numbers in `model.py` ST / CAN are the truth, this is their summary)
What changed from the plan above, and why (each found by looking at a round's renders or by a check):
1. Section (round 0 -> 1): the plan's sections were too upright (the flank leaned 12 degrees, the top flat): the car read as a thick
   tray with a glass bubble on it. Now a real stealth section: the lower facet K-C tucks under at ~45 degrees and is DARK (Trim), the
   chine is low (1.08 at the nose, 1.31 .. 1.56 along the car), the flank above it leans in. The belly is flat at 0.80 to its edge K
   (the plan's K at 0.84 let the cabin floor cut break through the belly near the walls: found by the up-ray check).
2. Canopy (round 1): the superellipse bubble became a FACETED canopy continuing the body's planes: per station its base G0 on the
   beltline, the side window's top corner G1, the roof corner G2 and the crown; 9 stations in a faceted arc (crown 4.28 over z 1.9,
   windscreen point on the cowl at z -3.05, fastback point on the deck at z 5.0). Frameless: no pillars.
3. Flank (round 3): one diagonal along the side: the shoulder crease U drops low behind the front fan (1.72 at z -2.9) and runs
   straight up to the rear haunch (2.50 at z 4.9) over a near-upright lower flank under a steeply leaning upper one; a slight waist
   (chine 3.42 at the cabin, 3.52 at the fans).
4. Nose (round 3): the chisel narrowed to 2.2 wide (chine half width 1.10 at z -8.05) so it reads pointed; the plan's front intake
   along the leading edges let daylight run along it (check): now one closed slot across the nose face only.
5. Top graphics (rounds 2, 5): a dark sunk arrow panel on the bonnet between the valley lines (after the reference's centre panel)
   and a dark sunk trapezoid on the deck between the canopy's tail and the wing's footprint; louvred intakes over all four fans
   (the fans draw their air from above); the fender intakes at x 2.02 .. 2.58, the haunch intakes at x 2.40 .. 2.82.
6. Fans (rounds 1-2): the housings' tops kept under the chine (a tall housing showed through the leaning flank); arch tops 1.18
   front / 1.32 rear (under the chine), cut from x 1.55 outward; housing top = arch top + 0.22.
7. Cabin (rounds 2, 4, 6): the dash's top follows 0.05 under the body's skin across the tub (else the painted bonnet showed inside);
   a steering pod on the dash in front of the driver (top 2.70) with the column recess in its rear face; screen recess and vents
   in the dash face; sunk door-card panels, arm rests, console arm rest; shaped seat backs with a headrest on a neck; thin lit lines
   (Accent) across the dash face and along the door cards.
8. Tail (rounds 1, 7): the light bar turns down at both ends (a bracket); its whole channel is lit (a flat lens would be a mesh of no
   thickness); the outlets moved outboard (x 1.15 .. 2.25) for the coordinator's plate patch (1.7 x 0.55 at (0, 1.92, 8.05)); one fin
   per side in the diffuser tunnel.
9. Wing mount (coordinator's numbers): `at` (0, 2.98, 7.40), normal +Y, width 6.4 (posts at x +-1.53).

Final key stations (game frame; x, y pairs of the right half):
| z | B y | K | C chine | U | D | M | T y |
|---|---|---|---|---|---|---|---|
| -8.05 | 0.90 | 0.88, 0.92 | 1.10, 1.08 | 1.00, 1.26 | 0.85, 1.33 | 0.36, 1.33 | 1.36 |
| -7.55 | 0.86 | 1.90, 0.88 | 2.22, 1.12 | 2.02, 1.42 | 1.76, 1.55 | 0.60, 1.50 | 1.54 |
| -6.60 | 0.82 | 2.62, 0.84 | 3.06, 1.20 | 2.80, 1.68 | 2.44, 1.90 | 0.92, 1.74 | 1.80 |
| -5.50 | 0.80 | 2.85, 0.80 | 3.42, 1.26 | 3.08, 1.88 | 2.70, 2.14 | 1.10, 1.94 | 2.02 |
| -4.30 | 0.80 | 2.92, 0.80 | 3.52, 1.31 | 3.14, 2.02 | 2.78, 2.30 | 1.18, 2.12 | 2.22 |
| -2.90 | 0.80 | 2.92, 0.80 | 3.49, 1.35 | 3.42, 1.72 | 2.80, 2.42 | 1.22, 2.42 | 2.52 |
| -1.00 | 0.80 | 2.92, 0.80 | 3.42, 1.39 | 3.33, 1.91 | 2.82, 2.56 | 1.50, 2.62 | 2.66 |
| 1.20 | 0.80 | 2.92, 0.80 | 3.42, 1.43 | 3.29, 2.13 | 2.82, 2.64 | 1.50, 2.70 | 2.74 |
| 3.20 | 0.80 | 2.94, 0.80 | 3.49, 1.47 | 3.34, 2.33 | 2.86, 2.80 | 1.60, 2.90 | 2.95 |
| 4.90 | 0.80 | 2.96, 0.80 | 3.52, 1.50 | 3.34, 2.50 | 2.94, 2.96 | 2.25, 2.99 | 3.00 |
| 6.40 | 0.86 | 2.94, 0.88 | 3.52, 1.53 | 3.34, 2.50 | 2.94, 2.92 | 2.30, 2.98 | 2.98 |
| 7.70 | 1.00 | 2.90, 1.00 | 3.50, 1.55 | 3.32, 2.50 | 2.92, 2.88 | 2.30, 2.97 | 2.98 |
| 8.05 | 1.05 | 2.86, 1.05 | 3.42, 1.56 | 3.24, 2.48 | 2.88, 2.85 | 2.30, 2.96 | 2.97 |

Final canopy stations (base half width; G1 (x, y); G2 (x, y); crown y): -3.05 point on the cowl; -2.20: 2.10, (1.55, 2.80),
(0.98, 2.96), 3.00; -1.20: 2.62, (2.20, 3.22), (1.40, 3.48), 3.52; -0.10: 2.80, (2.38, 3.56), (1.66, 3.96), 4.00; 0.90: 2.82,
(2.42, 3.70), (1.72, 4.14), 4.25; 1.90: 2.80, (2.40, 3.66), (1.70, 4.12), 4.28; 3.00: 2.42, (2.05, 3.40), (1.42, 3.78), 3.92;
4.10: 1.55, (1.30, 3.12), (0.85, 3.30), 3.36; 5.00 point on the deck.

# PASS 2 (after the coordinator's review of round 7): the plan, written before modelling

The review: a step up from the blob, but it reads as a flat plank / speedboat; the canopy is an unframed bubble over an open
tub; the nose is a chamfered box; the tail a plain box end; the hover units barely show; Paint used 1,062 of 12,000 triangles.
Everything inside the cabin, the dash height, the seat fit, the mounts' numbers and the checks stay.

## The new body: smooth lines, not 13 flat stations
The body is now a loft of 54 sections (0.08 apart at the nose, 0.3 .. 0.4 elsewhere) through TEN lines along the car, each a
monotone cubic through 24 knots: B belly centre, Bf flat belly edge, K belly edge, R rocker crease, W scoop crease, H shoulder
(widest), F the side's top edge (the shoulder line, sharp), C fender crest (rounded), V valley (bonnet / deck edge), T top centre.
Between key points every panel is CROWNED (one or two sub points on a shallow arc, 3 .. 6 % of the chord), so highlights roll.
Sharp: K, R, W, F, V. Smooth: H, C and the crowns.

| z | what | H (widest) x, y | F (side's top) y | C (fender crest) x, y | V valley y | T top y |
|---|---|---|---|---|---|---|
| -8.05 | nose tip (a 0.6 wide blade) | 0.31, 1.53 | 1.68 | 0.27, 1.69 | 1.68 | 1.68 |
| -7.35 | nose corner (V-face swept 15 deg) | 2.16, 1.57 | 1.80 | 1.85, 1.92 | 1.88 | 1.90 |
| -4.85 | FRONT HAUNCH over the pod | 3.38, 2.10 | 2.48 | 2.48, 2.66 | 2.21 | 2.28 |
| -1.6 | WAIST (pinched, lowest) | 3.19, 1.98 | 2.40 | 2.80, 2.52 | (cabin) | (cabin) |
| 4.95 | REAR HAUNCH over the pod | 3.52, 2.50 | 2.99 | 2.80, 3.11 | 2.82 | 2.79 |
| 6.6 .. 8.05 | flat deck (wing mount) | 3.45 .. 3.28 | 2.78 | 2.94, 2.78 | 2.78 | 2.78 |

- Plan: 3.38 at the front haunch, pinched to 3.18 at the doors, 3.52 at the rear haunch (a coke-bottle waist), a V nose (tip
  0.6 wide at z -8.05, corners at z -7.35).
- Side: the shoulder line F rises over the front pod (2.48), dips through the door (2.40), sweeps up over the rear haunch (2.99)
  and falls to the flat deck (2.78) by z 6.6. The fender crests C stand 0.45 over the bonnet valley at the front pods: high
  rounded front fenders after the reference.
- A SCOOP between the arches: the crease W is set in 0.2 from the line R-H along the doors, so the lower side leans in under an
  overhang; W sweeps from 1.55 behind the front arch up to 2.30 over the rear haunch. THE LIT WAIST LINE runs in W (a groove,
  Accent floor): it follows the form, rising into the rear haunch.
- Belly flat at 0.80 to x 2.32 under the cabin, then a chamfer up to the belly edge K at 0.96; a dark skirt K-R (Trim) under the
  side. The cabin's floor stays 0.83 inside a sill (x 2.28, y 1.20) along each side.

## Coupe greenhouse: glass panels in a body-colour frame
The glass stays one thin sheet (G0 base on the body, G1 the rail line, G2 roof crown, G3 centre; 10 knots from the cowl z -2.95
to the deck z 5.35); on it, Paint members (inner faces Interior, so the cabin sees trim, not paint):
- WINDSCREEN base 4.6 wide across the cowl (z -2.95), header at z -0.45 (glass 4.21 at the centre), rake ~35 degrees.
- A-PILLARS along G1 from the cowl corners (x +-2.28) to the header corners (x +-2.16, y 4.00): 0.19 wide, 0.13 deep, so at
  most ~0.23 across the driver's view.
- HEADER 0.26 deep across the top of the windscreen; ROOF RAILS along G1 (x +-2.34 over the seats, y 4.00) back to z 2.4.
- SPINE: a 0.54 wide body-colour strip down the centre from the header over the roof, down the fastback and onto the deck to
  z 6.45 (it divides the glass roof and the rear glass in two).
- BUTTRESSES: from the rails' ends (z 2.1) the C-pillars sweep down and back over the side glass to the rear haunches (z 5.2);
  their front edge runs from the rail at z 2.1 to the beltline at z 3.05 (a swept-back side window).
- Side windows from the A-pillar to the buttress; a dark seal along the whole glass base. Inner height over both heads >= 4.1.

## Nose
A low V nose: the leading edge (F) at 1.68 .. 1.80, the face below it near-vertical down to 1.02, a splitter blade 0.26 ahead
of the face (y 0.90 .. 1.015) round the nose and corners to the front arches. In the face, top to bottom: slim HEAD LAMPS recessed
up under the brow (lens tilted down), ONE CONTINUOUS CYAN LINE across the nose in the W crease (y 1.37) that drops down each
corner to the splitter (the reference's signature), and a deep INTAKE (x +-1.62, y 1.04 .. 1.29, its back wall 0.45 behind the
face) with four dark fins. A bonnet shut line round the bonnet (cowl, both valleys, the front) and the dark centre panel.

## Tail
A recessed dark TAIL PANEL (x +-2.76, y 1.56 .. 2.60, 0.19 deep) framed by the body; the full-width LIGHT BAR inset at its top
(0.06 deeper, turning down at the ends); two deep THRUSTER OUTLETS (12-gon, r 0.32, 0.94 deep) at (+-1.75, 1.95) with a cyan ring
round a dark cone at the bottom; the plate patch (1.7 x 0.55) on the panel floor between them; under it a DIFFUSER tunnel with
five fins. A deck lid shut line (x +-2.30) outside the wing's flat zone.

## Hover units: pods in real arches
Four POD HOUSINGS (12-gon lathes, radius 0.97, y 0.80 .. 1.66, a column up into the arch) at (+-2.45, -4.85) and (+-2.45, 4.95),
each in an ARCH cut into the haunch (side view: 2.64 wide at y 0.70, a flat top 1.56 wide at y 1.98 front / 2.05 rear; cut
from x 1.42 out, liners Trim). Each pod: a lit chamfer ring on its lower outer edge (Accent, faces out and down: seen in the 3/4
views), a recessed emitter disc on the underside (Accent) behind a hub and four vanes. The pods' rims (0.80) are the lowest point;
the body's skirt edge K is at 0.96, so the pods hang visibly below the body.

## Other details
Door shut lines (front edge raked from the beltline to the sill, the sill line, the rear edge raked back parallel to the
C-pillar); a side INTAKE at the end of the scoop in front of each rear arch (slats); louvred vents behind the front haunches and
on the deck behind the glass; under the glass behind the seats a dark louvred shelf (engine cover).

Budget target: ~10,000 .. 11,500 triangles (Paint ~4,000), Interior under 1,500.

## PASS 2 AS BUILT (rounds 8 .. 11; `model.py` is the truth, this is its summary)
Rounds: `renders/rounds/front3q_r8.png` .. `r11.png` (r1 .. r7 are pass 1). Every check in `model.py` passes; 11,756 triangles.

What changed from the pass-2 plan above, and why:
1. Density (r8): the first build was 17,680 triangles. The loft went from 54 to 45 sections and from 16 to 12 sub-segments per
   half section (crowns kept on H-F, C-V, V-T, where the light rolls), the ribbons (grooves, frame) got fewer points, the full
   glass-base seal became a cowl strip only. Result 11,4xx .. 11,756.
2. Glass and cabin (r8 .. r10): the glass renders at transparency 0.2 (recommended row value; was 0.35) with IOR 1.9 under a
   studio sky with a horizon band (the renders before had a flat grey world, so neither the glass nor the crowned panels showed a
   reflection). The cabin FLOOR, the DASH TOP and the sill tops are Trim (dark carpet and a non-glare dash): through the glass the
   cabin read as a bright open tub. The cabin colour stays on the seats, dash face, door cards, console and the frame's inner faces.
3. Nose (r8, r9): deeper V (corners at z -6.9, not -7.35), the face UNDERCUT (its foot 0.1 .. 0.3 inboard of the brow) and lower
   (leading edge 1.62 at the tip, 1.74 at the corners; was 1.68 / 1.80); the face under the cyan line is dark (Trim) from the tip
   to z -6.95, so the whole lower front reads as one intake behind the splitter; a fifth (centre) intake fin closes it (daylight
   ran through the narrow tip).
4. Waist line (r9): first cut IN the concave scoop crease W: its opening faced slightly down, so from the elevated 3/4 cameras
   only the dark walls showed. Now 0.06 under W on the lower face, its opening tilted 19 degrees up: lit in every view.
5. Frame (r9 .. r11): the header narrows the windscreen to 3.96 at the top (base 4.6); the A pillar and the roof rail are ONE
   member along G1 (0.19 wide on the pillar, 0.17 on the rail) so there is no knot at the header; the buttresses start just
   round the rail (never sharing a face with it) and are smooth-shaded; the spine starts low inside the header and rises behind it.
6. Pods (r11): 14-sided, smooth sides with hard rings (12-sided faceted ones read as nuts); two stator vanes across the emitter.
7. Boolean hygiene (r9): four coincidences made the exact solver fail and the whole body collapse to 264 triangles. Rules now in
   the code: no key line may sit exactly on a cutter's wall (the valley V moved off the cabin tub's walls and the shelf's walls); a
   lathe inside another polygon of the same count is turned half a step (outlet core vs outlet tube); vanes never lie on a lathe's
   spokes (pod vanes at 0 / 90 degrees, the 14-gon's corners at 15 + 25.7k); two members never end at the same point or share a
   face (pillar / rail / header / buttress).
8. Tail and numbers: diffuser fins hang at most 0.28 under the tunnel roof (they read as teeth before); thrusters at the outlets'
   mouths (z 7.90, inside the recessed panel); the plate patch on the panel floor (z 7.86).

Final key lines (x, y of the right half at the knots; full 24-knot tables in `model.py` LX / LY):
| z | R rocker | W scoop / lit line | H widest | F shoulder line | C fender crest | V valley | T y |
|---|---|---|---|---|---|---|---|
| -8.05 nose tip | 0.22, 1.00 | 0.25, 1.33 | 0.29, 1.48 | 0.33, 1.62 | 0.27, 1.63 | 0.20, 1.62 | 1.62 |
| -7.35 face | 1.55, 1.01 | 1.64, 1.35 | 1.78, 1.52 | 1.92, 1.74 | 1.62, 1.87 | 1.05, 1.83 | 1.85 |
| -6.9 corner | 2.35, 1.06 | 2.44, 1.41 | 2.60, 1.70 | 2.55, 1.98 | 2.15, 2.15 | 1.18, 1.99 | 2.01 |
| -4.85 front haunch | 3.08, 1.17 | 3.18, 1.51 | 3.38, 2.14 | 3.16, 2.56 | 2.48, 2.72 | 1.33, 2.21 | 2.28 |
| -1.6 waist | 3.01, 1.22 | 2.90, 1.60 | 3.19, 1.98 | 3.01, 2.40 | 2.80, 2.52 | (cabin) | (cabin) |
| 2.0 | 3.05, 1.23 | 2.98, 1.85 | 3.27, 2.14 | 3.08, 2.58 | 2.86, 2.68 | (cabin) | (cabin) |
| 4.95 rear haunch | 3.20, 1.30 | 3.34, 2.33 | 3.52, 2.50 | 3.30, 2.99 | 2.80, 3.11 | 1.85, 2.82 | 2.79 |
| 6.6 .. 8.05 deck | 3.13 .. 2.96 | 3.30 .. 3.14 | 3.45 .. 3.28 | 3.28 .. 3.16, 2.78 | 2.94 .. 2.98, 2.78 | 2.40 .. 2.50, 2.78 | 2.78 |

Final greenhouse (glass knots z: -2.95 cowl, -2.4, -1.6, -0.45 header, 0.8, 2.0, 2.7, 3.6, 4.5, 5.35 deck):
base half width 2.30, 2.52, 2.66, 2.72, 2.72, 2.70, 2.64, 2.45, 2.10, 1.62; rail line G1 x 2.28, 2.22, 2.10, 1.98, 2.30, 2.33, 2.24,
2.05, 1.80, 1.58 / y (body), 2.81, 3.30, 4.00, 4.00, 3.97, 3.90, 3.60, 3.18, (deck); crown y (body), 2.93, 3.46, 4.21, 4.29, 4.25,
4.14, 3.80, 3.31, (deck). Spine half width 0.27, 0.085 over the glass, to z 6.45 on the deck. Glass over both heads 4.105 .. 4.268.

# ROUND 3 (the user: "make models similar to roadster v1, v2, colors need more variety"; BRIEF_Round3_style.md)
Rounds r12 .. r16 (`renders/rounds/front3q_r12.png` ..); the round-2 renders and report are in `renders/rounds/round2/`.
Nightfall stays a hover coupe with its stance, haunches and signature lines, rebuilt in the Roadsters' language.

## What was taken from the Roadsters (RoadsterGeometry / V2, Visuals, the sheets and the user's references)
- Flat panels between crisp creases (no crowned panels any more): a flat hood plane from the nose (1.60) to the cowl
  (2.66 at z -3.25), a ridge C along each fender / the beltline shelf / the rear haunch, one main crease H (the widest line).
- A dark lower body: everything under the crease W is Trim, set in under the paint, low behind the front arch and
  rising toward the rear haunch (1.52 -> 2.44), as the V2's; the lit waist line runs on the paint just over it.
- A closed greenhouse: windscreen, roof and rear glass are ONE dark glass sheet (`GlassRoof`) between body-colour rails
  (the A pillar running on as the roof rail); side windows (`Glass`) on a beltline raised to ~3.0 (was ~2.5), framed by
  the rail, a dark seal at their foot and a thin dark B pillar at z 1.40 .. 1.52 where the door ends; body-colour C pillars
  run onto the rear haunches. No header bar, no spine (round 2's cage is gone).
- Door shut lines (front edge behind the A pillar's foot, rear edge under the B pillar; the door's bottom is the crease W).
- Round arches (a circle of radius 1.40 about y 0.80) with a crisp dark lip; the pods sit in them like wheels.
- The tail: a black band along the top edge with the thin full-width red bar in it (y 2.775 .. 2.875, to x +-2.98), the
  body-colour panel (a trapezoid, its lower corners black) with a plate recess (1.8 x 0.63, 0.04 deep), and a recessed
  black valance (0.25 deep, y 1.06 .. 1.76) with FOUR round outlets in a row (x +-0.56, +-1.68, y 1.42, r 0.23, 16
  smooth segments, bevelled mouths, a lit ring round a dark cone at the bottom of each) and fins between them.
- A dark vent panel on the hood ahead of the windscreen; slim head lamps at the nose's corners (lenses 0.30 tall).

## Nightfall's own (kept)
The V nose with its splitter and dark intake; ONE light line across the nose that drops at both corners (now on the
paint / black boundary); the waist line sweeping up into the rear haunch; haunches over all four pods (front ridge 2.95,
rear 3.30) and the coke-bottle plan (3.40 / 3.18 / 3.52); four pods with lit rings facing down.

## Palette (round 3)
Body (Paint default) "midnight violet" (60, 34, 106); Accent "electric violet" (128, 96, 255) (not the cyan of Devlo X
and Neon Rider); Trim (24, 25, 28); Interior: the seat inserts only, (146, 104, 232) by default (the player's cabin
colour); glass colour (24, 26, 30): side windows Transparency 0.28, the windscreen / roof / rear sheet 0.20.
Roles: the whole cabin shell (dash, door cards, floor, console, the pillars' and rails' inner faces) and the seats' frames
are Trim (dark, never recoloured); only the seat inserts are Interior.

## Numbers changed against round 2
Deck / wing `at` (0, 2.96, 7.40) (was 2.78); thrusters four (x +-0.56, +-1.68, y 1.42, z 7.84); plate centre (0, 2.22,
8.05); hover centres unchanged (x +-2.45, y 0.80, z -4.85 / 4.95); height 4.18 (roof), width 7.04, length 16.325.
Checks added: the deployed wing's end-plate feet (x +-(width / 2 + 0.05 .. 0.25), z +-0.45, at at.y - 0.105) have 0.157
of air (asked 0.1).

# ROUND 4 (the user, after the round-3 renders: "Nightfall needs to not be floating")
Rounds r17 .. r19 (`renders/rounds/front3q_r17.png` .. `_r19.png`); the round-3 renders and report are in
`renders/rounds/round3/`.
Nightfall is no longer a hover car. The pods and their emitters are gone; it stands on THE GAME'S OWN WHEEL (the
Roadster's six-spoke wheel and tyre, at the Roadster's own radius), which is never modelled or exported: the renders draw
a stand-in (dark tyre, light disc, six wide dark bars, dark cap, after Visuals' WHEEL_MESHES) at the four centres.
Everything else stays: the closed Roadster-family greenhouse, the planar panels, the violet palette, the nose line that
drops at the corners, the waist line, the tail with four outlets, the dark cabin with coloured seat inserts, the wing pad,
the yoke mount, the plate.

## Wheels and arches
- Centres (x +-2.80, y 1.30, z -4.85 / +4.95) (where the round-3 arches were; the rig's unseen wheels are near x +-2.8),
  radius 1.30 (the Roadster's), tyres 0.9 wide at the front and 1.1 at the rear (the game's).
- Each well is a convex hull of slices: the tyre grown by 0.14 (radius 1.44, half width +0.14); over the axle the slices
  follow the circle, under it the axle's slice goes straight down through the belly (vertical legs, as the Roadsters').
  The rear well is that slice carried straight out of the side. The front well is two cutters: the tyre's slices swept
  through +-32 degrees of steering (inside the body, cut off at x 3.18) and the opening (a circle of radius 1.47, from x 3.08
  out), so the opening on the side stays a clean circle while the well inside has room to steer.
- The front opening is 0.03 bigger than the rear (tyre + 0.17 against + 0.14): behind the front arch the body's waist is
  inside the tyre's outer face, and a slightly steered tyre's shoulder sweeps past the opening's edge there.
- The wells' faces are the dark liner (Trim): no cabin and no ground seen through an arch.
- A crisp dark lip (0.11 wide, 0.065 proud; 0.09 / 0.045 until r18, made bolder in r19 so it reads on the black rear
  quarter too) round the upper half of each opening. The wells are cut LAST, after the union, so they trim the lips flush
  with the opening (a lip added after the cut hung into the steered tyre's path).

## Stance: the lower half comes down round the wheels (the seats, the floor 0.83 and the roof do not move)
- Belly 0.43 under the cabin (0.80), rising to 0.52 at the nose and 0.53 at the tail; belly edge K (the lowest edge seen
  from the side) 0.50 (0.96; r17 had 0.58, lowered in r18); sill crease R 0.90 (1.22); the splitter 0.40 .. 0.565 (the
  lowest point, 0.40).
- The nose line's drop at the corners is held to 0.40 (r17's lower sill had doubled it).
- The paint / black crease W at the doors 1.40 .. 1.47 (1.54 .. 1.66), so the paint side reaches lower.
- The nose's intake taller (y 0.80 .. 1.18, was 1.03 .. 1.255) in the taller black face; the tail's black valance reaches
  down to 0.80 (1.06), the four outlets in its middle (y 1.28, was 1.42).

## The body lines over the wheels
- The widest crease H rides a circle round each axle (the lip's outer edge + 0.06), as the Roadster's widest crease rides
  its arch lips: 2.94 over the front axle (was 2.26), 3.07 over the rear (2.68).
- The front fender's ridge C rises to 3.08 over the front wheel (2.95; 2.96 at z -5.5) and moves out to x 2.58 (2.50), so
  the fender's skin stays over the steering well's top everywhere and the shoulder over H keeps its lean.
- The rear haunch's ridge C 3.42 (3.30).
- The lit waist line rises from the doors (1.47 at z -0.4) into the haunch and crests over the rear arch (W 2.91 at the
  rear axle, was 2.44; it never comes lower than the circle the widest crease rides), then falls to the tail corner as
  before; the rear arch sits in the black quarter under it.
- The brake duct (the old side intake) moved forward to z 2.14 .. 2.98, clear of the rear arch.

## Rounds
- r17: the wheels in. Found and fixed before the renders were kept:
  - The wells were first lofted from support-line polygons with coincident corners. Their caps failed, so the rear wells
    barely cut (the tyre was 0.55 deep in the body) and the body had 404 open edges. Rebuilt as convex hulls.
  - The front opening came within 0.11 of a slightly steered tyre. Made 0.03 bigger.
  - Lips added after the cut hung into the steered tyre's path. The wells are now cut last.
  - The hulls took the car to 13,138 triangles. The steering hull (inside the body) uses fewer slices and angles: 10,886.
- r18: the belly edge K 0.58 -> 0.50 and the sill crease R 0.96 -> 0.90 (the lowest edge seen from the side). The nose
  line's corner drop held to 0.40. The underglow's corner kept at 2.4 (Solara's rule finds no round inside a V nose). The
  low front view added to the renders.
- r19: bolder lips (0.11 wide, 0.065 proud), so the rear rim reads on the black. The front ridge raised to 3.08 / 2.96, so
  the shoulder over the raised crease keeps its lean. A convex-fold split of the loft's quads was tried against the front
  fenders' streaky shading; it changed nothing visible and was dropped.

## The row's numbers (round 4, measured on the exported meshes; `export/report.json`)
Wheels (+-2.80, 1.30, -4.85) steer / (+-2.80, 1.30, 4.95), radius 1.30; arch 1.41 (a tyre first touches after 0.13 of
rise); jets (+-1.29, 0.44, -4.85), (+-1.86, 0.46, 4.95) on the underside 0.25 inboard of each well; thrusters (+-0.56,
+-1.68, 1.28, 7.84); size 7.04 x 4.18 x 16.325; lowest point 0.40 (the splitter); eye / wing / yoke / plate unchanged.
Underglow (round 3 -> 4): sillX 2.70 -> 2.58, sillY 0.85 -> 0.39, endY 0.84 -> 0.35, noseW 3.6 -> 2.21, tailW 4.4 -> 5.6,
tailZ 7.40 -> 7.65, sideZ0 -3.32 -> -3.12, sideZ1 3.42 -> 3.25, trailX 2.45 -> 2.80, front -8.05 -> -8.28; halfX 3.51,
back 8.05, corner 2.4, trailZ 5.50.
Triangles 10,848: Paint 2,596, Trim 7,446, Accent 304, HeadLamp 32, TailLamp 16, Glass 136, GlassRoof 272, Interior 46.

# ROUND 5 (the user, seeing the round-4 car standing in Roblox: "make sure models look like modern futuristic cars")
`improve/BRIEF_Round6_modern.md` is the brief. Written BEFORE modelling. The round-4 export (uploaded as Nightfall2,
standing in cars2) is kept in `export_uploaded/`; the round-4 renders, report and model.py in `renders/rounds/round4/`.

## (a) Five things in the round-4 car that read OLD (seen in `improve/round6/stills/Nightfall_*.jpg`)
1. **Three boxes, not one line.** A long flat bonnet stops at a cowl, the windscreen rises about 18 degrees steeper
   than the bonnet where they meet, an upright short canopy sits on top, and a flat rear deck stands behind it. From the
   side that is bonnet + cabin + boot.
2. **Panel work drawn on the skin.** There is a dark bonnet panel inside a drawn shut line, which reads as a flat
   sticker in Roblox's sun. The door and deck shut lines are drawn as black strokes.
3. **1990s side graphics.**
   - A stack of three louvres sits in a box behind the door.
   - The lit "waist line" humps over the rear wheel.
   - Under that line, the whole rear quarter is black.
4. **A tuner's chin.** The splitter is a thick tray with five teeth in a black mouth. The nose has lamp boxes 0.30 tall.
5. **A box tail.** The tail is a tall flat black block with four round pipes in a row, under a red bar on a high flat
   deck. On top of that, the violet (60, 34, 106) comes out a bright mid purple in the sun.

## (b) The side silhouette, in one sentence
One low arc. From a blade nose (1.15 high), the bonnet rises without a step into a long windscreen. The cowl moves
forward to z -3.8, and the windscreen is within 12 degrees of the bonnet where they meet. The arc crests over the driver
just ahead of the car's middle (4.19 at z of about -0.3). It then runs down a long fastback, carried by two flying
buttresses, to a flat active-aero tail pad (2.86) and a sharp Kamm edge. The body sits low between wheels pushed to the
corners, over a dark undertray.

## (c) The modern cues used, and where
- **1 One line:**
  - The bonnet rises straight into the windscreen.
  - The front fender's top line rises without a dip into the A pillar's foot (the windscreen is as wide as the fenders).
  - The roof peaks ahead of z 0, the fastback is carried by the buttresses, and the wing pad is the tail's last flat step.
  - No notch and no separate deck.
- **2 One dark canopy:**
  - The windscreen, side glass and roof glass form one dark teardrop.
  - The A pillars and roof rails are Trim outside as well as inside. There is no B pillar.
  - From above, the canopy narrows to a point on the fastback, and a body-colour spine runs on from that point to the tail pad.
- **3 Taut skin:**
  - Removed: the bonnet panel, every shut line, the louvres and the black rear quarter.
  - Two feature lines a side: the shoulder crease (which wraps each arch and rises to the tail) and the sill undercut.
  - Only the panels between them are lightly crowned.
- **4 Closed EV nose:**
  - A wide blade nose with a smooth shield and one thin dark slot low across it.
  - Two vertical air curtains at the corners: real channels from the nose face into the front wheel arches, dark inside.
- **5 Light:**
  - Two slim head-lamp blades (0.11 tall) at the nose's upper corners, angled up and out, wrapping the corners.
  - The nose light line runs across under the blade and wraps round each air curtain: ref1's outlined openings, as two
    curtains, not grille shapes.
  - A light line along each sill undercut and one round the diffuser's mouth, all 0.06 wide.
  - One thin full-width tail blade on the Kamm edge, wrapping the corners.
- **6 Dark aero:**
  - The lower ~22% is dark: a clean splitter blade (no teeth), a sill blade with the undercut over it.
  - The deepest diffuser of the three: a dark venturi 1.0 deep with five vertical fins, the four BOOST outlets inside it.
  - Flying buttresses over dark tunnels (0.4+ deep) beside the canopy's tail.
- **7 Stance:**
  - The game's wheel at radius 1.30, the larger end of what the row has used: it stays, no smaller.
  - Centres unchanged at the corners; tight arches (0.17 front / 0.14 rear over the tyre); the body low between them.
- **8 Rear:**
  - The fastback ends on a flat pad (the wing mount, drawn as an active-aero lip) and a sharp Kamm edge.
  - The light blade is on that edge, with the diffuser under it.
- **Colour:**
  - Default body is a near-black midnight violet (34, 22, 58), clearly darker than (60, 34, 106).
  - Light is violet-blue (108, 108, 255).
  - The cabin stays dark with violet seat inserts.

## ROUND 5 AS BUILT (r20 .. r24; model.py is the truth, this is its summary)
- **Lines (24 knots):**
  - A blade nose (front face 0.94 .. 1.16, 1.27 wide each side) over a receding dark chin.
  - The hood rises 15.6 degrees into the windscreen (22.2) at the cowl (z -3.8): 6.6 degrees apart. Its two sharp
    creases (V) meet at the nose tip as an arrow.
  - The front fender's top (C) rises without a dip into the A pillar's foot.
  - The shoulder crease (H) wraps each arch, rises to the rear haunch (3.00 at z 4.95), then runs down into the tail
    blade's wrap (2.54).
  - The haunch top (C) falls at the canopy's own slope, from 3.28 at z 4.4 to the pad at z 6.6, so the fastback is one
    line.
  - The sill undercut: R 0.82 .. 1.06 outside, W 1.08 .. 1.30 the crease where the paint starts. The sill light line
    runs over it. The belly is at 0.43.
  - The pad (the wing's mount) is flat at 2.66 from z 6.6 to the Kamm edge at 8.05.
- **Canopy:**
  - CZ -3.8 .. 5.3. The glass's base is as wide as the fenders at the cowl (2.50) and 2.75 over the seats, then
    narrows behind them to a point at z 5.3.
  - The crest is 4.19 at z -0.25.
  - The A pillars and roof rails are Trim outside and in. There is no B pillar.
- **Nose:**
  - Two air curtains (x 2.04 .. 2.42, y 0.70 .. 1.26) run from the nose's corners into the front wheel wells.
  - Each is outlined by a light line (0.06 wide, 0.05 deep) all round, but for a 0.11 break at its top inner corner.
  - Slim head-lamp blades (0.11 tall lenses, 0.12 deep) rise outward and wrap the corners.
  - A clean splitter blade (y 0.42 .. 0.565).
- **Rear:**
  - Tunnels (floor 2.50, from z ~3.15 to 6.55) run between the canopy's tail and the haunches.
  - Over them, flying buttresses run from the roof rails' ends (z 2.0) to the pad (z 6.45). They taper from 0.54 x 0.14
    at the roof to 0.34 x 0.10 at the pad.
  - The tail blade (0.10 tall, 0.045 deep) sits on the Kamm edge and wraps the corners.
  - The plate's flat patch is centred at y 1.96.
  - The diffuser: x +-2.30, roof 1.28 .. 1.40, 1.0 deep, open below, with five fins and a lit outline round its mouth.
  - The four BOOST outlets are in its back wall (y 0.90, z 7.05).
- **Where it left the plan above (found in the renders):**
  - The pad is 2.66, not 2.86. At 2.86 (r20) the tail stood high and blunt, so the wing mount moved down with it.
  - There is no slot and no light line across the nose. In r20 the line across the nose read as a lit grille mouth.
    The dark receding chin under the shield does the slot's job, and the two curtains are the only openings, each a
    closed signature.
  - The curtains are tall slots (0.38 wide, 0.56 tall). Square ones read as lamp boxes.
  - The fastback's last step is the haunch line falling into the pad (r24). Before that it was a shelf over the rear
    wheel.

## Rounds (each judged against the eight points; front3q / side / silhouette_side of each in `renders/rounds/`)
- **r20** (patches 1-4, the restyle's first full round): the new lines, canopy, palette, nose, signatures, tunnels,
  buttresses, tail, the design checks and the silhouette render. Found:
  - The crest at z +0.2, behind the middle.
  - A high, blunt tail (pad 2.86).
  - The lit line across the nose read as a grille mouth, and the square curtains read as lamp boxes.
  - The buttresses read as thin struts.
  - The checks failed:
    - The wing deck's crown spread 0.034.
    - Daylight came through the lower tail: the diffuser at +-2.50 broke the chamfer, and the tail blade's 0.10 groove
      ran right through.
    - The wing check crashed on a blade whose tips have no body under them.
  - Fixed before r20 from quick renders:
    - Jaggies at the windscreen's base: the dash zone now starts at the cowl.
    - The sill line was invisible from above: it now faces up a little.
    - The fins hung below the tail.
- **r21** (patch 5):
  - The crest moved to z -0.25. The pad is 2.66 and the tail tapers.
  - The hood creases; the curtains as two closed signatures in tall slots; a thinner nose; buttresses 0.44 wide.
  - The diffuser narrowed to +-2.30, with the fins inside the mouth. The tail blade is 0.045 deep.
  - The shoulder sweeps down behind the front arch.
  - The deck's crown is faded under the wing. Side shares are measured outside the arch openings.
  - Every check passed.
- **r22** (patch 6): the hood's creases meet at the nose tip as an arrow. The tunnels ramp out over a longer run (from
  z 5.2, was 5.9).
- **r23** (patch 7): the buttresses taper. The splitter is a thinner blade (0.42 .. 0.565, was 0.40 .. 0.57).
- **r24** (patch 8): the shelf over the rear wheel is gone. C falls from 3.28 (z 4.4) to the pad at the canopy's
  slope, and H comes down with it (3.07 -> 3.00 at z 4.95). The silhouette's rise after the crest is 0.000 (r23 0.003,
  with a flat 0.6 long at 3.31).

## The row's numbers (round 5 = r24, measured on the exported meshes; `export/report.json`)
- **Changed against round 4 (as uploaded):**
  - Size 7.04 x 4.18 x 16.325 -> 7.10 x 4.191 x 16.248.
  - Lowest point 0.40 -> 0.42 (the splitter).
  - Wing mount at (0, 2.96, 7.40) -> (0, 2.66, 7.40); width 6.4 -> 6.9; normal (0, 1, 0).
  - Plate centre (0, 2.22, 8.05) -> (0, 1.96, 8.05); normal (0, 0, 1).
  - Thrusters (+-0.56, +-1.68; 1.28; 7.84) -> (+-0.56, +-1.68; 0.90; 7.09), inside the diffuser.
  - Accent (128, 96, 255) -> (108, 108, 255). Default body (60, 34, 106) -> (34, 22, 58).
  - Underglow: halfX 3.51 -> 3.52, front -8.28 -> -8.20, sillX 2.58 -> 2.70, endY 0.35 -> 0.37, noseW 2.21 -> 4.39,
    tailW 5.6 -> 5.95.
- **Unchanged:**
  - Wheels (+-2.80, 1.30, -4.85) steer / (+-2.80, 1.30, 4.95), radius 1.30; arch 1.41.
  - Jets (+-1.29, 0.44, -4.85), (+-1.86, 0.46, 4.95); hit {3.25, 7.35}.
  - Eye (-1.3, 3.45, 1.05) / passenger (1.3, 3.45, 1.05); yoke hub (-1.3, 2.6, -0.36), tilt 20.
  - Trim (24, 25, 28); interior (146, 104, 232); glass (24, 26, 30), transparency Glass 0.28 / GlassRoof 0.20.
  - Underglow back 8.05, corner 2.4, sillY 0.39, tailZ 7.65, sideZ0 -3.12, sideZ1 3.25, trailX 2.80, trailZ 5.50.
- **Triangles 10,848 -> 9,310:** Paint 2,072, Trim 6,332, Accent 264, HeadLamp 24, TailLamp 20, Glass 184,
  GlassRoof 368, Interior 46.
