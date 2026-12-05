# Brief, round 3: restyle to the ROADSTERS' design language, the game's wheels shown, more colour variety

Read `BRIEF_COMMON.md` again for everything that has not changed (the frame, the seats, first person, the roles, the
budget, the checks, the deliverables, the hard rules: files only, no Studio, no uploads, no Toolbox insert) and the wing /
yoke / plate numbers the coordinator sent you. This file changes the STYLE.

## The user's words after seeing the round-2 renders (2026-11-23)
"remember to use the wheels, make models similar to roadster v1,v2, colors need more variety,"
Asked what they meant, they chose:
- Hover cars: "Both keep hovering" = Orbit and Nightfall stay hover cars; Solara and every wheeled car wears the
  game's own wheels.
- Roadster style: "Same style as the Roadsters" = redo the bodies as CLOSED SPORTS CARS in the Roadsters' design
  language: a normal windscreen, side windows, a roof, door lines, the same kind of lamps and proportions. NO BUBBLE
  CANOPIES.

## What the Roadsters look like (study them before you touch the model)
The game's own two cars, the Roadster (V1) and the Roadster V2, are the family every car must look like it belongs to.
- Code: `src\Shared\RoadsterGeometry.lua` and `src\Shared\RoadsterGeometryV2.lua` (their section outlines, stations,
  heights: READ THEM, they are the exact shapes), `src\Shared\Visuals.lua` and `VisualsV2.lua` (how the body, cabin,
  glass, lamps, tail, wing lid and wheels are built).
- Pictures: `[UPDATE TREES\car\shots\v2_card_art_preview.png`, `v1_sheet_new_published.jpg`,
  `v2_real_test_sheet_new_published.jpg`, `v14_preview_reference_new_studio.jpg`, `edges_v14_front.png` / `_side.png`
  / `_back.png` / `_top.png`, `ref_front34_user_2026-11-05.png`, `ref_rear_user_2026-11-05.png`,
  `ref_top_user_2026-11-05.png` (the user's own reference pictures for the V2), and the centre car of
  `[UPDATE TREES\future-cars\shots\in_game_five_cars.jpg` (the Roadster V1 in the game).
What to take from them (the coordinator's reading of those pictures; check it against them yourself):
- A closed two-seat sports coupe: a raked windscreen in a body-colour frame, side windows, a roof (the Roadsters have
  a dark glass roof panel between body-colour rails), a fastback tail. The cabin sits right over the fixed seats.
- PLANAR, CRISP surfaces: large flat or single-curved panels meeting in sharp deliberate creases, a strong shoulder
  line, almost no soft organic bulge. Light paint reads as clean flat planes with hard highlights.
- A dark lower body: black sills, splitter, arch liners and a deep black tail valance with the thruster cells in it
  (a row of round outlets in a recessed band), fins between them.
- A full-width thin red tail light bar across the tail's top edge, a plate under it in the middle.
- Slim head lamps at the nose's corners, a low clean nose with a dark lower intake.
- Round wheel arches with a crisp rim; the wheel is the game's six-spoke wheel with a tyre.
- A rear deck with a lid the wing rises from (your wing mount pad).
- Door shut lines, a real door window opening, the shut lines of bonnet and deck as thin grooves.
Your car must NOT be a copy of the Roadster: it keeps its own identity (below, and your earlier prompt), its own
proportions inside the same footprint, its own signature. But a player parking it beside a Roadster must see one
family: same kind of surfaces, same kind of greenhouse, same kind of details, same build quality.

## Wheels ("remember to use the wheels")
- Wheeled cars (Solara): the game's own wheel, never a wheel of your own. In the RENDERS show it properly: replace
  the plain discs with a stand-in that looks like the game's wheel (a dark tyre and a six-spoke rim in light metal,
  proportions from `Visuals.lua` / the pictures), still never exported. The arches must look right round it.
- Hover cars (Orbit, Nightfall): no wheels; the hover units sit where the wheels would be, inside arch-like housings
  in the Roadsters' crisp style, so the car still reads as one of the family.

## Colour ("colors need more variety")
The three round-2 cars were all grey / white / black with cyan or orange light. Give each car its own palette, and
keep them apart from each other and from the cars the game already has (Devlo X and Neon Rider: cyan accents; the
Roadster's default look: light silver; Lambro Solo: silver).
- Each car: a default BODY colour for its renders and shop card (the player can still repaint: Paint is one mesh),
  an ACCENT colour for its lit lines (role Accent), an INTERIOR tone, and optionally a second body tone on a separate
  role mesh if the design is two-tone (say which role: the game can only recolour Paint, Trim, Accent, Interior).
- Your prompt gives your car's palette direction. Render `front3q_colour.png` and `rear3q_colour.png` in the car's
  own colours, and add `colours.png`: the same front 3/4 in FOUR different body colours side by side (its own, a
  bright red, a deep blue, black) so it can be judged under the player's paints.
- No painted shading: one tone per material.

## Deliverables
As BRIEF_COMMON, in the same folder, over the round-2 files (move the round-2 renders into `renders\rounds\round2\`
first so they can be compared). The report (as your final message under `===== REPORT.md =====`) gives the full
BodyKits numbers again, the palette as RGB, what you took from the Roadsters, and what is still weak.
At least four render-and-fix rounds; look at your renders beside the Roadster pictures each round and ask honestly
whether a player would believe the same studio drew both.
