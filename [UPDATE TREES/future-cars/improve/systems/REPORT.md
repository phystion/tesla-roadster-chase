# Template cars get the game's own systems (wing, first-person yoke, plate): report

(Written by the Opus subagent of `improve\BRIEF_Systems.md`; saved here by the coordinator from its final message,
2026-11-22: the subagent's own Write of this file was refused.)

Brief: `improve\BRIEF_Systems.md`. User, 2026-11-22: "make sure it uses the same things like can have a wing, be first person , and has the proper wheels etc." Staged files only: nothing in `src\` edited, nothing run in Studio, nothing uploaded.

## Status of the brief's four points
| point | state |
|---|---|
| 1 WING | Done in staged code (row `wing`): every shop WING item and the Admin event wing, using the Roadster's own wing code. Not run. |
| 2 FIRST PERSON / YOKE | Done in staged code (row `yoke`): the Roadster's yoke and its turn, `yoke()`, `setYokeShake`, the camera-in-cabin test, `Detail` on Interior parts, and glass hiding kept. Not run. The first-person **arms** stay off because the game sets `DriverPose.Arms.Show = false` (not this job's switch); with it on, they work on a kit car as on the Roadster. |
| 3 THE REST | Done: every Visuals function is listed below with its state. The licence plate and VIP plate are implemented (row `plate`). Doors, the car's own FLY jets and paint stars stay off; the reasons, and what modellers would deliver, are given. |
| 4 HOVER | Done as a review: every place that assumes wheels is listed. No error or missing guard found, so no code changed. A hover idle is proposed as data, not built. |
| Checks | Written (`tools\kit_systems_check.lua`), not run. |
| Row numbers for the three remodels | Not done: their reports were not available. The fields are ready for their numbers. |

## What it does now
A template car (a BodyKits row with `module = "KitCar"`) gets three of the Roadster's pieces. Each appears only when its row has the field, and each is built and run by **Visuals' own code**, made reusable rather than copied.

- **`wing`**
  - The Roadster's deck wing for every shop WING item: blade, endplates, swan necks, and the accent line in the finish's colour. Its parts carry CosmeticRole WingPaint, so CosmeticFxController colours them.
  - An event's fixed wing (the Admin Wing).
  - Both are placed on the row's deck point exactly as the Roadster's wing stands on its own deck.
  - setWing, poseWingAt and wingOn work, so the garage turntable loop, the shop car and LobbyShowcase all show it. The model's Wing attribute is set.
  - The grip stat stays server-side and untouched.
- **`yoke`**
  - The Roadster's yoke at the row's point: the mesh yoke when the cabin meshes are loaded, otherwise the parts yoke. It turns with the steering.
  - `Visuals.yoke()` returns its frame and turn, and `setYokeShake` draws the first-person shake on it.
  - Rows with a yoke also get two Roadster cabin behaviours:
    - the camera-in-cabin test (CABIN_BOX): underglow and jet lights turn off while the camera is inside;
    - `Detail` on KitRole "Interior" parts, so they hide far away like the Roadster's cabin.
  - Glass is still hidden in first person.
- **`plate`**: the licence plate with the owner's name, and the VIP gold plate.

A row without these fields builds the same tree as before, and so do the Roadster and the V2.

## Row fields added (BodyKits; documented in its header)
| field | type | meaning | default |
|---|---|---|---|
| `wing.at` | Vector3 | the deck surface under the middle of where the stowed blade lies (the modellers' `wingMount` point) | required |
| `wing.normal` | Vector3? | that surface's outward normal; the wing is built square to it, X kept as the car's right | (0, 1, 0) |
| `wing.width` | number? | the blade span, tip to tip; each endplate sits about 0.2 further out (overall about width + 0.45) | 6.9 |
| `yoke.at` | Vector3 | the yoke hub's centre | required |
| `yoke.tilt` | number? | degrees the yoke leans back from upright | 20 |
| `plate.at` | Vector3 | the plate's centre on the tail (the plate is 1.5 x 0.44 and stands 0.012 proud) | required |
| `plate.normal` | Vector3? | the tail surface's outward normal there | (0, 0, 1) |

All points are in the visual's frame (wheels on y = 0, -Z is the nose, +X is the car's right), in studs. The helpers `BodyKits.wingMount`, `yokeFrame` and `plateFrame` turn the fields into the frames Visuals uses. No existing row has these fields.

Format example only (not any car's real numbers):
`wing = { at = Vector3.new(0, 3.15, 6.4), normal = Vector3.new(0, 1, 0.1).Unit, width = 6.2 }, yoke = { at = Vector3.new(-1.3, 2.6, -0.36) }, plate = { at = Vector3.new(0, 1.85, 8.05) }`

## What a modeller must deliver
**Wing:** `at` and its normal. Numbers below are relative to `at`, at the Roadster's span (x scales with width / 6.9).
- **Stowed blade:** covers x +-3.45, z +-0.45, sitting 0.01 above `at`. The deck must not rise above `at` there; only the garage loop shows the wing stowed.
- **Deployed:** the blade sits about 0.72 above `at`. The endplates hang 0.56 below the blade and lean 0.2 out.
- **Posts:** at x +-1.65, z +0.05 to +0.25, reaching 0.19 below `at`. The deck at those spots must be within about 0.15 of `at`'s height.
- **Width:** about the flat deck width minus 0.5 (the Roadster's body is 7.6 wide, its blade 6.9).

**Yoke:** the hub centre and the tilt.
- Keep the hub near the Roadster's (-1.3, 2.6, -0.36): every body has the same seats, and the arms aim at grips at x +-0.43.
- Model the column stub only, and keep a 0.92 x 0.55 disc clear of the dash for the yoke's +-75-degree turn.
- The row's `eye` must show the yoke at the bottom of the screen.

**Plate (optional):** a flat area on the tail at least 1.6 x 0.5, with its centre and normal.

**Interior:** the cabin parts as KitRole "Interior".

**Part names:** no template part may start with "Wing" or "Yoke", or be named "LicensePlate". Extend `kit_template.lua`'s refusal to the whole "Yoke" prefix (today it refuses only "YokeSoft").

**Hover cars:** the unit centres go in `jets`, in the order FL FR RL RR. No `wheels`.

## Every Visuals function vs KitCar
Baseline line numbers: V = `src\Shared\Visuals.lua`, K = `src\Shared\KitCar.lua`.

**Routed to KitCar by the dispatcher (V:3480-3493):**
| Visuals | before (KitCar) | now |
|---|---|---|
| `driftGalaxy` V:2590 | K:209, works | unchanged |
| `nozzleOffsets` V:2660 | K:192, works | unchanged |
| `setPlate` V:2758 | K:245, did nothing | works with row `plate` (`PLATE_VIP.set`) |
| `applyCustomization` V:2837 | K:199, paint, galaxy and interior colour | also applies the wing (`WING.apply`). Door gaps, plate recess and door light lines have no parts on a template; ExhaustFx tints its own jets. |
| `setFlight` V:2877, `animateJets` V:3148 | K:246 and K:247, do nothing | stay off. On these cars ExhaustFx draws FLY and BOOST from nozzleOffsets and the Thruster attachments (CarVisualController:866-871 never calls these for them); shop displays use ItemVisual:1089-1094. |
| `setDoors` V:2955 | K:248, does nothing | stays off (see Doors below) |
| `setWing` V:2970, `wingOn` V:2987, `poseWingAt` V:2995 | K:249 / K:261 / K:250, did nothing / false / did nothing | work with row `wing` |
| `cameraInside` V:3068 | K:264, always false | works on rows with a yoke |
| `yoke` V:3075, `setYokeShake` V:3085 | K:267 / K:251, nil / did nothing | work with row `yoke` |
| `animate` V:3097 | K:215, galaxy, lamps and wheels | also drives the wing, the yoke and the camera-in-cabin test |
| `setInteriorView` V:3178 | K:254, hides glass | unchanged |
| `createRoadster` V:2622 (dispatcher V:3497) | K:71 | also builds the wing, yoke and plate |

**Not routed:**
- `galaxyTexture` V:2557, `preloadGalaxy` V:2564, `place` V:2666, `wingAccent` V:2963: generic, already work for every car.
- `paintSurface` V:2574: stays off. A template has no paint-triangle list for the paint stars.
- `meshMode`, `cabinMode`, `wheelMode` and the two debug-template functions (V:3190, 3211, 3232, 3217, 3238): not applicable.
- `ensureMesh`, `ensureCabin`, `ensureWheels`, `prefetch`, `ready` (V:3198, 3202, 3223, 3530, 3537): unchanged (K:272-290). A kit car built while the cabin meshes are missing gets CabinMode "Parts"; CarVisualController (line 783) treats kit bodies as "Roadster", so its existing check rebuilds the car once the meshes arrive.
- `createTraffic`, `setTrafficColor`, `setPoliceLights` (V:3365, 3417, 3428): traffic and police only, not applicable.

### Doors stay off
A template's doors are part of its body mesh. Making them open would need, per side:
- separate closed meshes for the outer panel, the glass and the inner card;
- the hinge axis and the opening style;
- a body shell with the door openings cut and the jambs closed;
- the shut lines as real grooves.

On the code side, Visuals' setupDoors, doorHinge and updateDoors would have to be shared (they read the Roadster's own door outline today), and DoorLoop / DoorState would have to run on kit cars.

## Hover cars (Nightfall; Orbit is becoming one)
Read, not run.
| place | on a hover car today | fault? |
|---|---|---|
| Tyre marks, smoke, dust and tyre sounds (TireFxController:27-29, 41, 50) | skipped | no |
| Your own car's road rumble (TireFxController:59-70) | 0 | no (a floating car doesn't rumble) |
| Wheel spin and steer (K:109) | nothing to move | no |
| Arch limit (K:144-146) | no knuckles | no |
| CarVisualController wheel pairing, skipWheels, mesh-check rebuilds (:598-629, :918, :777-809) | nothing to pair; never rebuilt | no |
| RIMS items (CosmeticFx:51-54, 1068-1101) | nothing to recolour; the tab still sells and equips them | no error; a shop-wording question for the user |
| Shop Rims card (ItemPreview:48-63, 91-92) | always shows the Roadster's wheel | no |
| Garage, showroom, lobby, JETS view (ItemVisual:1090-1094) | the hover body | no |
| Engine sound, AirFlowFx | use the unseen physics wheels | no |

Nothing was changed. Check section 6 runs every function the controllers call on each hover row, plus a hover test row that has the new fields.

**Proposed hover idle (not built):** `hoverIdle = { bob = 0.05, bobPeriod = 2.8, pulse = 0.35, pulsePeriod = 1.4 }`.
- The bob is a small sine on the body weld CarVisualController already writes (`bodyC0`, :862-865): one weld write per frame per nearby hover car.
- The pulse dims and restores the Accent (pod ring) colours at 10 Hz in KitCar.animate.
- Both are off without the field and change no physics.

## Staged files
The baseline is `src\` when the subagent copied it on 2026-11-22; it was re-checked unchanged at the end.

| file | baseline size in src (bytes) | src timestamp (UTC) | staged size |
|---|---|---|---|
| `stage\src\Shared\Visuals.lua` | 166,431 | 2026-11-21 17:20:04 | 174,631 |
| `stage\src\Shared\KitCar.lua` | 11,670 | 2026-11-21 17:20:03 | 15,245 |
| `stage\src\Shared\BodyKits.lua` | 15,490 | 2026-11-21 19:32:54 | 18,707 |

New: `tools\kit_systems_check.lua` (26,567). No other game file changed.

## How to merge
1. Compare each `src` file with its baseline size. If unchanged, copy the staged file over it; otherwise do a three-way merge against the baseline.
2. Merge the three files together.
3. Run the check in a local copy that has the templates, with the file server on port 58761. It refuses to run unless PlaceId is 0.
4. Add the remodels' numbers to their rows and run the check again.
5. Push with `push_files.lua` (`pre` = the baseline), then run `pack.py`.

**Edits in Visuals.lua.** No new top-level locals: everything new is a field of an existing table.
- `REAR.plate`: the plate block from buildRearFace.
- `buildWing(b, st, mount)`: takes an optional mount.
- `WING.SPAN`, `WING.fitSpan`, `WING.place`, `WING.fitParts`: new, place and fit the wing on a kit car's deck.
- `WING.fixed`: now moves the event wing onto a kit car's mount.
- `WING.apply`, `WING.set`, `WING.poseAt`, `WING.on`: the existing wing code from applyCustomization, setWing, poseWingAt and wingOn, moved word for word.
- `YOKE.turn`: the yoke block from animate, moved word for word.
- `CABIN.meshPart`: buildCabinMeshes' per-row setup, moved word for word.
- `YOKE.kit`: new, builds the yoke on a kit car.
- `PLATE_VIP.set`: setPlate's body, with its registry check passed in as `current()`.
- `Visuals.Kit` gains: `builder`, `buildWing`, `updateWing`, `WING`, `YOKE`, `REAR`, `setPlate`, `cameraInside`.

**Why the Roadster's part tree is unchanged** (checked by reading):
- createRoadster calls the same builders, in the same order, with the same arguments.
- The Roadster never passes a mount, so buildWing's new branch is skipped.
- REAR.plate and CABIN.meshPart create the same instances and set the same properties, in the same order.
- WING.fixed's new branch needs `st.wing.mount`, which only WING.place sets, and that never runs on the Roadster.
- The moved functions run the same statements, one call deeper.

## Read, not run
Nothing was run, and there is no Luau compiler on this PC. Every file was read by hand for syntax and for definition order. The check script is also unrun; its sections are:
1. Roadster and V2 part trees, before vs after.
2. Every existing kit row, before vs after.
3. A test row (a wheeled template plus `wing`, `yoke` and `plate`) against the Roadster: every Wing item and the Admin wing placed as on the Roadster, both out and stowed; the Wing attribute and the accent colour; swapping the Admin wing for the Gold wing on a built car; the yoke compared part by part; a shake of 0.2 turns only the drawn yoke, not the logical one; full lock reaches YOKE.max; Interior parts get `Detail`; the plate's position, name, and VIP on and off.
4. A tilted deck with a 6.0 span.
5. No field means no wing.
6. Hover rows: every controller call runs.

## Choices made where the brief left one
- Field names as the brief suggested.
- `wing.at` is the deck point under the middle of the stowed blade.
- `width` is the blade span.
- On a tilted deck, the wing's lift and trailing-edge tip stay in the car's axes.
- The span is fitted by stretching the full-span parts and moving the rest with the tips.
- A kit yoke never waits for the cabin meshes; the existing rebuild swaps in the mesh yoke once they load.
- The yoke is built in its own model, so the yoke builder's search for "Yoke*" parts can't pick up template parts.
- The camera-in-cabin test and the Interior `Detail` rule come with the `yoke` field.
- The plate is included as an optional field.
- No new remotes and no server change.
- Hover: unchanged.

## Known weak points
- Nothing was run.
- The wing posts reach a fixed 0.19 below `at`.
- On a tilted deck the wing rises straight up, not along the normal.
- The Admin wing's feet are placed for the Roadster's deck heights, so on a very different deck they may float or sink a little.
- The Admin Abuse film's yoke-pull shot (CineDirector:387-395) assumes a 20-degree tilt.
- The Showroom's wing view (:392) frames the Roadster's deck, so a kit wing far from z about 7 may sit off-centre.

## The coordinator's notes (2026-11-22)
- `DriverPose.Arms.Show`: the subagent read it as false. On 11-21 the fp-arms job pushed first-person arms with `Arms.Thin`;
  check the flag's value in `src\Shared\DriverPose.lua` before telling the user the arms are off.
- The wing numbers a modeller must deliver (posts at x +-1.65 within 0.15 of `at`, the stowed blade's 6.9 x 0.9 area)
  are tighter than BRIEF_COMMON's "4.4 wide, 1.2 long": pass them to the three modellers.
