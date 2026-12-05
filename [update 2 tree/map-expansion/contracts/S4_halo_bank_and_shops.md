# Contract S4: Halo City's bank and two shops on the Double Helix's three lots (2026-11-24). FILES ONLY. PHASE 1 = A PLAN PICTURE, THEN STOP.

MX = `[update 2 tree\map-expansion\`. Project root = `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\`.
Do NOT read `CLAUDE.md` (2 MB; grep it only for a fact you truly need). `MX\contracts\_COMMON_2026-11-22.md`: its
"Hard limits" and "Tools on this PC" bind you.

## Why
The user (2026-11-22): "i dont see banks or stores in each city either?". Since then every other city got a bank and
one or two stores; **Halo City has neither.** Its new district (the DOUBLE HELIX, contract Z5) kept three lots for
them as plain paved squares (`MX\reports\Z5_design.md` section 10: HALO CITY BANK, ROBOT WORKS, BALLOON OUTFITTER:
names and kinds are that designer's proposals; no floor is designed). The user's standing rules that bind this job:
- "try not to do things 1:1 of whatalready exsists, take the premise, and do it unique in a similar style but not 1:1
  the same": the bank's vault course must be its OWN theme (the four other banks: THE CASINO FLOOR, THE TIDE, RUSH
  HOUR, Summit's: read them in `src\Shared\BankHeist.lua`), the two shops their own kinds and floors.
- "remember to make it use roblox assets in studio or toolbox when you can", "since you tend to lean towards making
  everything in scratch": furniture = clones of vetted props. What is already vetted: `ServerStorage.ToolboxProps.
  StoreIntake` (18 models: `MX\reports\S1.md`, `S1_design.md`, the `PROPS` table of
  `MX\fixes\stage_stores2\build\build_stores.lua`). For new props, list Creator Store asset ids you want (search terms
  and why): the planning session loads and scans each one in Studio (ZERO scripts by the scan of the loaded model, or
  it is refused) and tells you which passed, with their sizes. Never rely on a store page's own "no scripts".
- Low-end phones: **within 1,024 studs at most about 12,500 parts and 165 lights.** No Neon material indoors.
- No "coming soon", minimal text, map icons code-drawn (a bank / store badge comes from its `BankHeist.Places` row by
  itself). Never rename a saved field, a quest id or `readyAttr` of a standing place; new places get new ids.

## Read first
1. `MX\reports\S4_measured_in_studio.txt` (the lots, the part / light grid, what the district is made of) and
   `MX\stage_readback\S4_districtH_things.lua`.
2. `MX\reports\Z5_design.md` section 10 and `MX\reports\Z5.md` (what stands, the lots' attributes, the undo order).
3. The stores: `MX\contracts\S1_stores_shoplift_guard.md`, `MX\reports\S1_design.md`, `MX\reports\S1.md`,
   `MX\tools\s1_data\` (the floor tools, `s1_emit.py` writes `Shared/StoreShops`: GENERATED, never by hand; its sim),
   `MX\fixes\stage_stores2\build\build_stores.lua`; then what changed after: `MX\reports\S2.md` (Steal, the first
   hold x0.75 then instant, the one-part light), `MX\reports\S3.md` (the guard's straight charge, the light from his
   torch).
4. The banks: `MX\contracts\Y_banks_stores_every_city.md` and its report(s), `src\Shared\BankHeist.lua` (`Places`,
   `Rules`, each bank's course data), `src\Server\Services\BankHeistService.lua`, the bank builder those name.
   `MX\reports\B2.md` (the bank getaway's chase today).

## The hard constraint: the part budget
The district's densest point is at 12,561 parts today (61 OVER the cap) and a bank of the standing kind is 324 parts
/ 8 lights, a shop 59 .. 98 / 3 .. 4. **Your plan must end with every point of the grid at or under 12,500 parts, and
must not raise the light count at any point that is over 165 today** (west of x 11,668: so shop 2's lights are the
problem: fewer lights, lights with a short range do not change the count: it is a count of Light instances; or take
as many as you add from things the district's builder owns). Find the parts: the district's own fat first (2,534
sidewalk parts on curving boulevards: can runs be merged into fewer, longer parts without a visible change; the kit
buildings' detail caps, as Bowline's builder dropped them; court trees), a leaner bank shell, shops at the low end.
Say exactly what goes, how many parts it frees within reach of the worst points, and what it costs the look. If the
three do not fit honestly, say which to drop or move (the east lots have room: shop 1's point is at 10,342) rather
than squeezing.

## PHASE 1 (this round): the design and one picture. Nothing staged, no builder yet.
1. **HALO CITY BANK**: its course's theme and rules as data in the standing banks' own form (so `BankHeistService`
   needs no new rule if possible; say if it needs one), its item, clerk look, where the door, vault and getaway
   start stand on the 50 x 80 lot; how hard it is beside the other four by the measures their reports use.
2. **The two shops** (keep or change the proposed kinds; each must be a shop that fits Halo City: its balloons, the
   Spire, robots / labs): floors in S1's own data form on a 50 x 50 lot (rooms 41 x 32 .. 56 x 41 inside elsewhere),
   N things to steal, the guard's round, proven with S1's sim under today's rules (S2 / S3): careful and careless
   thieves, the time to take all, the charge lines. Props: vetted ones by name + your wish list of asset ids.
3. **The economy, adversarially** (the user's rule: model repeat-farming and every multiplier): the best store
   farmer and the best bank farmer an hour with these three added (today: stores $199,100 rotating five shops, banks
   $250,000: `MX\reports\S2.md`, `B2.md`), a farmer who stays in Halo City only (two shops + a bank within 600
   studs of each other: does the short drive beat the standing rotation?). Pay, waits and getaways stay the game's;
   if the three being close breaks the pace, move a wait or a lot, and say so.
4. **The part diet** (above) with numbers per grid point.
5. **`MX\reports\S4_plan.png`** (Python + PIL, as S1's plan was): the three lots on the district's plan, each floor
   to scale with its things, guard round and prompts, the bank's course, a small table of parts / lights before and
   after at the worst points. `MX\reports\S4_design.md`: everything above, your choices (the recommended one each
   time, listed), what phase 2 will write (files, builders, the run order), what cannot be known offline.
**Then STOP: the user looks at the picture first.** Your scratch tools go under `MX\tools\s4_data\`.
Final message: at most ten lines: the bank's theme, the two shops, the diet's numbers, the farmer's numbers, the
asset ids you want vetted, what the user must decide.
