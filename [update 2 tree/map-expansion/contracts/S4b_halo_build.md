# Contract S4b: Halo City's bank and two shops, PHASE 2 = the files to build them (2026-11-25). FILES ONLY.

MX = `[update 2 tree\map-expansion\`. Project root = `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\`.
Do NOT read `CLAUDE.md` (2 MB; grep it only for a fact you truly need). `MX\contracts\_COMMON_2026-11-22.md`: its
"Hard limits" and "Tools on this PC" bind you. You have NO Studio: you write files; the planning session (the
coordinator) reads your diffs, pushes scripts and runs builders in Studio under the lock. Never write to `src\` or to
any builder that stands outside your stage folder, except where "What you may write" below says so.

## The go
The user saw `MX\reports\S4_plan.png` and said: **"Yes, build it"**. That is plan A of `MX\reports\S4_design.md`
exactly as designed (read it whole first: it is the spec; its section 6 is your task list), with its three choices
taken: BALLOON OUTFITTER in HALO GREEN at (12230, -4479); room lamps drawn by each client near the place
(`clientLamps`); the halo shell for the bank. Phase 1's tools are in `MX\tools\s4_data\` (yours to run and extend).
Phase 1's contract: `MX\contracts\S4_halo_bank_and_shops.md` (the user's rules quoted there still bind: not 1:1,
existing assets, the part / light caps, no Neon indoors, no "coming soon", minimal text, never rename a saved field,
quest id or `readyAttr` of a standing place).

## What the coordinator measured in Studio today (use these, not the design's guesses)
`MX\stage_readback\S4b_measure.lua` (text), `S4b_lot_parts.lua` (JSON: every part with a box in each lot grown 8:
path, class, size, CFrame components, tags), `S4b_lights_near.lua` (JSON: every Light with x 11,800 .. 12,800,
z -5,100 .. -4,000).
- **Ground:** terrain top is -0.22 everywhere on the green lot and shop 1's lot; on the bank lot -0.22 except the
  corner (12167, -4664) at -2.47 and (12167, -4654) at -0.6 (that back corner dips 2.3: the bank's underside must
  reach under it; no plinth needed).
- **On the lots:** bank lot = `Pavings.Lot` (y -1.0 .. 0.8), benches (6 parts, x 12180.5 .. 12203.5, z about -4612),
  `Trees.Tree3` (2 parts, z about -4644), and sidewalk parts whose boxes reach in (read the JSON: decide by true
  shape which only touch the edge). Shop 1's lot = `Pavings.Lot`, benches (6 parts, z about -4471), `Trees.Tree3`
  (2 parts, z about -4491), sidewalk parts at the front. The green lot (x 12205 .. 12255, z -4504 .. -4454) = ONE
  `Trees.Tree1` (1 part, box x 12202 .. 12232, z -4478.7 .. -4448.5) and a `Sidewalks.Sidewalk` part whose BOX
  spans z -4517.2 .. -4490.8 (so the sidewalk's inner edge may not be the straight z -4504 the design assumed
  there: read that part's CFrame and size in the JSON and set the shop's front line so the building's front stands
  on or behind the sidewalk's true inner edge; if the shop must move a few studs south for it, move it and say so).
- **The six kit buildings** stand as designed: H17 185 parts, H11 186, H54 166, H58 165, H16 188, H65 136 (their
  attributes are in the measure: `CityKit=halo`, `KitSize`, `KitSeed`, `KitPlan`, `KitRoof`, `KitStyle`, `Parts`,
  `RideFaces`, `C2Rect`, `Base`, `Z5=<id>`); the next six of your order too (H66 165, H05 174, H62 136, H15 145,
  H69 159, H73 131).
- **A 32-stud grid round the worst point: no hidden peak.** The most is 12,561 parts at (11796, -4664), the same
  point as the 128 grid's; its neighbours 12,549, 12,503, 12,495, 12,467. **Lights: points over 165 reach farther
  east than the 128 grid showed (up to x 11,764: 163 .. 170 there): one more reason for 0 server lights.**
- Standing today: `Map.Banks.{jackpot, coral, neon} = 324 parts, summit 325; `Map.Stores.*` 59 .. 98.

## The props (the coordinator's scan of the LOADED models; only this counts)
Stored in `ServerStorage.ToolboxProps.StoreIntake` (zero scripts, anchored, attribute `AssetId`), all fronts -Z
(depth maps: `MX\reports\S4_prop_scan.png`), each a Model with a PrimaryPart:
| name | what | parts | box X x Y x Z as stored | triangles (store data) | use |
|---|---|---|---|---|---|
| `HotAirBalloon` (14934782599) | `Ballon` MeshPart 15.51 x 22.90 x 15.42 (cyan (9, 137, 207), SmoothPlastic, no texture: tint it freely), `Base` UnionOperation 9 x 4 x 9 WoodPlanks = **the balloon's own basket (a real gondola)**, `Poles` UnionOperation | 3 | 15.51 x 30.30 x 15.42, feet at y 0 | 1,458 (the mesh) | **the BASKET FIELD's six baskets = clones of `Base` alone** (one part each; set Size for your block: a union may be resized on each axis; a square 9 x 9 plan: re-fit the six blocks to a square basket or stretch one axis, your choice, then `s1_fit` and the sims again); **the thing to take `Kinds.balloon.prop` = the whole model small** (3 parts a copy: mind the part count; `Ballon` + `Base` alone = 2 parts if you need it leaner) |
| `ToyRobot` (16578283105) | one MeshPart, a purple toy robot with a texture | 1 | 33.78 x 50.00 x 15.43 | **7,956** | `Kinds.robot.prop`, scaled to about 1.5 .. 2 tall. **At most 4 copies shown in the shop at once (8 x 7,956 triangles is too much for a phone): the other robot-shop things keep a `draw` kind that exists, or reuse a vetted prop** |
| `ToolCabinet` (80401153482417) | one MeshPart: a rolling tool cabinet with drawers and a pegboard back (the board at +Z, a handle at +X) | 1 | 14.74 x 16.55 x 8.42 | 1,386 | ROBOT WORKS' front bench (was a `Desk02` stand-in). The pegboard makes it tall: at x0.33 it is 4.9 x 5.5 x 2.8 (under 6.5: he sees over it). Re-fit its block, then the sims again |
**Refused, do not plan with them:** 80835696068078, 73229135306369, 72269561698503 (Studio could not load them: "not
authorized"); 103299237316888 (the wicker basket: 19,980 triangles, six of them = 120,000); 82321588 (43 parts);
11902578718 (103 parts, 4 lights, a Camera); 97639644317160 (25 parts, unanchored); 71682842742883 (the "robot arm":
it reads as an armour forearm, and nothing needs it: leave the arm out). Everything else = S1's vetted props
(`PROPS` of `build_stores.lua`).

## What you write
**Stage: `MX\fixes\stage_halo_robbery\`** with `pre\src\` (byte copies of every `src\` file you change, taken from
today's `src\`: it equals Studio, 323 / 323), `src\` (the changed files whole, each hunk marked
`HALO ROBBERY 2026-11-25`), `build\` (the builders, as COPIES of the standing ones with your rows and branches:
never edit a standing builder in place), `check\` (your Lune checks), `rows.lua` (the `push_files` rows
`{ path, file, pre }` for the coordinator, in push order; new scripts marked), `stored_edits.json` if a stored copy
(`ServerStorage.MT2Assets.MapOriginals.*`) needs the same edit (exact old -> new text, as `fixes\stage_mapbadges2\
edits.json`).
The standing builders to copy from: the bank's `backups\2026-11-20-garage-bank\build_garage_bank.lua` (the newest:
check its header against `Map.Banks.summit`'s 325 parts and the Y contract's reports under `MX\reports\`; its
check tools `tools\place_check.lua`, `heist_check.lua`, `door_check`, `clerk_check`, `alarm_check` live beside it
in that backup folder's newest `tools\`); the stores' `MX\fixes\stage_stores2\build\build_stores.lua` +
`MX\fixes\stage_stores3\build\store_floors.lua` (the newest floors file; `StoreShops` is GENERATED by
`MX\tools\s1_data\s1_emit.py`: change the generator or add an S4 emitter, never the output by hand; S3's and S2's
later changes to the generated file must survive: diff your output against today's `src\Shared\StoreShops.lua`: the
nine standing shops must come out byte for byte); the district's `MX\72_district_H.lua` and `MX\78_citykit.lua`
(the kit's own cap: `Kit.build(spec)` without `maxParts`).
1. **Scripts** as section 6 of the design lists them (`Shared/BankHeist` rows `halo`, `halo1`, `halo2` +
   `RoomLamps`; `Shared/StoreShops` generated with the two floors and their client lamp data; `Shared/BankClerk`
   `Looks.helix`; `Controllers/BankHeistController` `ITEMS.core` + client room lamps for `clientLamps`;
   `Controllers/StoreShelfController` (or the store guard's controller, whichever draws a shop's client things today)
   a client-lit shop's lamps within 300; `UI/MinimapPOI` row `BankHalo` + the stored copy's edit). **Client lamps
   are made once when the player comes within reach and destroyed when they leave: no per-frame work, no Neon,
   SpotLights with the standing `B.lamps` numbers (the shops': S1's numbers x2.6, the brighten tool's factor, read
   `MX\tools\s1_brighten.lua`), Shadows off.** Whatever else must know a new place (quests: `Missions/Config`'s
   ROBBERY PLACES loop; the map names table `MX\map_names.lua` gets NO word for a bank or store): find it by
   reading how `summit` / `summit1` are wired end to end, and list every touch point in your report.
2. **Builders** (`build\`): the bank with `B.banks.halo`, `B.styles.halo`, the `shell = "halo"` branch (every halo
   part marked `HaloShell`), `clientLamps` (no Light laid); the two shops' rows and floors, `clientLamps` (no Light
   laid), the props above through the ONE `PROPS` table. Each keeps `dry / preview / apply / undo` (the bank) and
   `dry / apply / undo` (a shop); what stands on a lot goes to `ServerStorage.MXRemoved.HaloRobbery.<id>` on apply
   and comes back on undo (the Lot paving, benches, trees: find them by box at run time, print what was moved).
   **The diet: `build\s4_diet.lua` (dry / apply / undo / check; region main; loads the kit through `common.lua`
   as the other MX builders do): rebuilds H17, H11, H54, H58, H16, H65 in place at the kit's own cap from their own
   attributes (same seed, size, plan, roof, style, base, rectangle), keeping every attribute other builders read
   (`Z5`, `C2Rect`, `RideFaces`, `Street`, `Kind`, `Look` ...) and updating `Parts`; the old models go to
   `ServerStorage.MXRemoved.HaloRobbery.Diet`; a data list of the next ones in your fixed order with a mode argument
   `"more", n` to take n more; "check" prints each building's parts before / after and the solid cores (must be the
   same boxes: ride walls and collisions do not change).** Read how `76_scale_fix.lua` / `72_district_H.lua` build a
   kit building so yours is laid the same way (yard, pivot, base).
3. **A measure tool for after: `build\s4_grid.lua`** (read only, runs as a `task.spawn` with its result in
   `_G.S4_GRID` and posted to `http://127.0.0.1:58763/save/S4b_grid_after`): parts / lights within 1,024 on the
   128 grid of phase 1 and the 32 grid of today's measure, the worst point, every point over 12,500, every point
   whose light count is over 165 AND higher than in `S4b_measure.lua` / `reports\S4_measured_in_studio.txt`.
4. **Checks (Lune, on the stage's files; say the counts):** the halo bank row: phase 1's 46 (`s4_bank_check.luau`,
   now against the STAGED `BankHeist`, not the scratch copy); the five standing banks' rows and the nine standing
   shops' data deep-equal to today's; the two new shops through S1's fit and sims with the real props' sizes and
   S2 / S3's rules (the numbers of the design's 2.2 table again: if a re-fit moved them, say by how much; careless
   caught and careful times must stay inside the nine's ranges or the design's own numbers within 10 %);
   `BankHeistService` accepts a take at each new place (its own checks from `stage_stores3` / `stage_stores4`, run
   on your stage); every changed script compiles (`luau-compile` or the project's way: see _COMMON); the economy
   model again if anything about pay, waits or times changed (it should not).
5. **`MX\reports\S4.md`**: what was written, every departure from the design and why, the part counts you expect
   (the bank's shell from the builder's own count, each shop, the diet), **the exact run order for the coordinator
   with the exact call for each step** (as the design's section 6, updated), the undo order, what the user must
   look at first in a play test, what could not be known offline. One picture is NOT needed (the user has the plan).

## Hard rules for this job
- **0 Light instances laid by any builder of this job** (all room lamps are client-made). The CORE's own PointLight
  is client-made too, as every bank item's is today (check how the diamond's is made and do the same).
- **After everything, every grid point at or under 12,500 parts.** Your own count must show it with the builders'
  real counts (run your builders' part counters offline if they can: at least count the `part(...)` calls per place
  and state the number); if the shell or a shop comes out heavier than the design said, take the next kit
  buildings in the fixed order and say so. Aim for the design's margin (worst point about 12,400).
- No Neon material inside any of the three; no text beyond the bank's "BANK" sign and each shop's name sign (as
  the standing ones have); no new remote unless a standing one cannot carry it (say why).
- Saved data: new ids only (`halo`, `halo1`, `halo2`, `bankjob_halo`, `BankReadyAt_halo`, the shops' as
  `BankHeist.add` makes them). Nothing of a standing place renamed. `DataService` STORE_NAME untouched.
- The standing five banks and nine shops must build and play byte for byte / frame for frame as today: your
  changes to shared code take the old path whenever `clientLamps` / `shell` / the new kinds are absent.
- Scripts: Luau strict where the file is; follow each file's own style; no emoji; comments say why.
- Do not run or write anything in Studio; do not touch `build\PORT_LOCK.txt`; do not `git` anything.

Final message: at most twelve lines: files written (counts), the checks' counts, each place's expected parts, the
worst grid point you expect, every departure from the design, and the first three things the coordinator should
look at in your diffs.

## CHANGES 1 (2026-11-25 ~02:35Z, the coordinator; the user, after playing a shop: every later take is a quick bar fill, not instant)
Pushed by the coordinator directly, in `src\` and Studio now (stage `MX\fixes\stage_stores5\`): `Shared/StoreShops`
(GENERATED: `MX\tools\s1_data\s1_emit.py` has `LATER_HOLD = 0.4`, `LATER_GAP_SHARE = 0.5`) carries `Take.LaterHold = 0.4`
and `Take.LaterGapShare = 0.5`; `StoreShops.holdFor(shop, mask)` returns `Take.LaterHold` when anything is held (was 0);
`Services/BankHeistService` refuses a later take until the body has been seen within reach of that item for
`LaterGapShare x LaterHold`. For you: your `pre\src\` copies of these two and your "nine standing shops byte for byte"
comparison are against the NEW `src\` files (StoreShops 23,333 bytes, BankHeistService 19,267); your generated
StoreShops must carry the two new Take fields and the new `holdFor`; in your pace sims a later take costs 0.4 s
(S2's model: 0.21): report the two Halo shops' new careful and quickest times. `MX\stage_readback\
S4b_hold_change_done.txt` exists once this is true (it is).
