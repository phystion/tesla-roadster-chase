# WORLD round 6: FIRST FLIGHT / HARBOUR HOPS / CRUSHER pads (working notes)

Brief (coordinator, 2026-11-06 ~13:3xZ, user: "Yes, ease them"): checkpoint pads in Places
`Courses[id].pads` for course_firstflight / course_harbour / course_yard, world_data builds
them (runPads), every hop A / B / C with 3+ studs under FlyFloor, tokens on decks / arcs,
counts near 8 / 10 / 8, no token needs the ground once armed (CRUSHER T3 -> floor -> T1 trap).
MISSION contract: ground = true on start / map-ground pads (ramp foot, yard floor start,
jetty) never arms; roof = true arms; AnyOrder checkpoint = last pad stood on; fall line uses
the NEAREST un-got token's Y - 4; sea = fall in ~0.4 s; CRUSHER timer unchanged on a fall.

Before copies: scratchpad easy3\Places_v6_before.luau, world_data_before.lua.

## BEFORE (world_reach, noFloor = today's reality: these courses had no pads)
- FIRST FLIGHT: B fails P2->P3 (1.9 short), P4->P5 (1.4 short); A fails P4->P5 (16.3 short);
  Field5->P5 B/C hit the side; B stop room 0 on P1->P2, P3->P4. Pads 32x32 at y 7/14/21/28/35,
  rises 7, gaps ~26-60.
- HARBOUR: B fails H1->H2 (0.4), H3->H4 (0.1), Jetty->H8 (11.7); H7->Deck fails A/B/C;
  H8->Deck and JettyN->Deck (IRIS delivery) B/C hit the deck's side (A ok, 1.15 s FLY left);
  most margins 0-1. Pads 30x30.
- YARD: W2W->Landing fails all; W2W->CatwalkN B/C fail; W2->W1 C fails (lands on RoofKicker);
  W1->T3 B/C fail (run off); YardT1->T1 A fails; Yard->Catwalk fails all; T1->W3 A stop 2.
- Totals A 5 fails, B 13.

## Survey
- FIRST FLIGHT corridor x -70..+30 south of the Home lot, ramp foot (-45, -1.0, 610) to top
  (-45, 7, 648) w 14. Apartments block x -11..51, z 619..681 (keep clear). Pines in the field;
  corridor usable to z ~930. Field ground ~ -0.6.
- HARBOUR: sea surface -3.0 all round. Jetty x 2978..3002, y -2.3..0.7, z 2323..2583.
  Lighthouse Tower x 2981..2999, z 2564..2582, gallery 48.7..49.7, cap to 61.2.
  struct_lighthouse Deck (IRIS) x 2970..3010, y 46.7..49.7, z 2522..2566 + 2 struts
  (top CF(2990, 49.7, 2544) 40x44). Promenade x 2899.8..2950.2, z 2184.8..2322.8, top 0.3.
  FishMarket body top 21.4 at x 2890..2920, z 2195..2210. Sand / grass -0.2 east of x 2965
  to z 2285, sand -3.2 from z 2300. Boats ~x 2850, z 2380..2420. Never over the jetty.
- YARD: Loop x -418..-342, z -921..-847; Big Ray (-440, 0.36, -900) facing (-503, -900);
  warehouses W1 / W2 / W3 (roof pads in the old block), chimneys, roof kickers, RoofRamp,
  containers, gantry, tanks T1 / T2 / T3 (tops 22), floodlights. Yard floor 0.36.
  CRUSHER time limit 150 s.

## Design rules (from the sky runs)
- consecutive drops <= ~15-20 (fall line vs the onPad band top + 6)
- long run-ups (80-wide roofs ~71 studs/s) need long landing pads (7.7 + v^2/130 + 3)
- recipe: 88x44 pads, take off along l = 44 (~46 studs/s), arrive ~60 deg to l, rises ~13,
  gaps 45-60 gave margins >= 4.2

## AFTER (built 2026-11-06; the full entry is notes/WORLD.md "Round 6")
- Places v7 pushed three times (compare-and-swap, read back), 21,925 bytes. world_data builds the decks from the pads.
  build_world: dry new 24 / updated 60 / removed 36 -> apply -> dry 328 unchanged.
- FIRST FLIGHT: a ramp (driven) onto P1, then P1..P4 60x28 at tops 7/13/19/25 (+6 each), gaps 22.0-22.5, zigzag
  turns of 60 deg. world_reach A/B/C worst 6.0 / 5.2 / 6.0.
- HARBOUR: the jetty (ground), then H1..H5 88x44 (H5 88x28) at +8.2 each, gaps 29-35, then IRIS's deck, now 60x44
  (x 2970..3030). Worst 5.3 / 4.0 / 6.0.
- CRUSHER: the floor, the W3 wall ride (driven), then S, the catwalk, E3, the W2 / W1 strips and T3. Worst 6.0 / 4.1 /
  5.6. The S -> catwalk hop uses 74 % of FLY (technique A).
- climb_iris jetty -> deck straight up: A ok (0.92 s FLY left); B / C hit the deck's side, as before.
- BEFORE totals of failing hops (old pads, old rule): A 5, B 13, C 9. AFTER: 0 / 0 / 0 on the 15 course hops.
- Post-build checks:
  - world_check found the containers token inside E3's deck corner; it moved onto E3 at (-413, 38, -756). After
    that, 0 problems.
  - world_pad_check: 0 problems.
  - talk_ground_check rosa / iris / ray: 0 FAIL.
  - ping_check: 457 / 0.
- Tower I: the EAST face (plane x 330.6, z 180..251) is the drivable one, with a 90-stud flat run-up from the plaza.
  climb_boss's Plaza pad and course_skyline.approach are at (404, 0.8, 200).
