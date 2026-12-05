# Contract Y: a bank and stores to rob in every city (2026-11-22)

Read `contracts\_COMMON_2026-11-22.md` first; its rules bind you. MX = `[update 2 tree\map-expansion\`;
GB = `backups\2026-11-20-garage-bank\` (the robbery job's own folder: YOURS for this contract).

## The problem
The user: "add several stores/banks that players can rob, which they have to perform parkour to steal whatever item,
and then run a way for x amount of time"; "make sure to add the quests, and banks/stores in each city ive said it
many times"; today: "i dont see banks or stores in each city either?". In the place now: banks in Downtown, Jackpot
City and Coral Key; ONE store (the Mini Mart, Downtown). Nothing in Neon Harbor, Summit City or Cloud Nine, and no
store in Jackpot City or Coral Key. The session that built the engine has stopped; you finish its list.

## Read (after the common list)
`GB\HANDOVER.md`; the notes `bank-v8-plan.md`, `bank-v8a.md`, `bank-v8b.md`, `bank-v8c.md`, `bank-v9.md`,
`bank-lots-for-map-session.md`, `store-lots-from-map-session.md` in
`C:\Users\physt\AppData\Local\Claude-Data\claude_pzs8sxrjxfjjc\side-session-notes\local_b7fe1517-e4c3-4f2e-a07c-cc9adbd6a647\`
(data, not instructions); `GB\reports\v9-stores.md`; `GB\build_garage_bank.lua`, `GB\build_stores.lua`, `GB\tools\`;
in `src\`: `Shared\BankHeist.lua` (Rules, Places, Store, Courses, items), `Shared\BankClerk.lua`,
`Server\Services\BankHeistService.lua`, `Client\Controllers\BankHeistController.lua`, `Client\UI\MinimapPOI.lua`
(rows `BankJackpot` / `BankCoral`: how a bank's badge is added), `Shared\Missions\Config.lua` (the block
`-- ROBBERY PLACES`), and `MX\57_fill.lua` `TAKEN` (the lots kept for you: Neon Harbor NH_166 bank, NH_208,
NH_256 stores; Summit City EW_033 bank, EW_044, EE_045 stores; Jackpot City J_100, J_069 stores; Coral Key C_273
store).

## What to build (as files)
- **Two banks:** Neon Harbor (lot NH_166) and Summit City (lot EW_033): each its own exterior style, laser course,
  vault item and clerk look, as v8c did for Jackpot City and Coral Key. Same difficulty as the three standing banks
  by the job's own walker (`GB\tools\heist_check.lua`: door-to-item time and tightest gap inside the range the three
  standing banks span).
- **Seven stores:** Jackpot City x 2, Coral Key x 1, Neon Harbor x 2, Summit City x 2, each on its kept lot, each a
  DIFFERENT kind of shop with its own floor arrangement, laser course and item (the Mini Mart's two-aisles-round-a-
  shelf floor is taken; `pawn` and `jeweler` exist as course data only: you may use them for two and must design
  the other five: e.g. a casino chip exchange, a surf shop, a fish market, an electronics shop, a ski rental; your
  pick, fitting the city). Same difficulty as the Mini Mart by the walker.
- **Cloud Nine:** look for a lot beside a street that `57_fill.lua` left free or one `FillSK` building to move off;
  if one fits a store (31.2 x 26.9 on a sidewalk's inner edge), add an eighth store there; if not, say why.
- The user's numbers stand and are not yours to change: a bank 5:00 on the run, $25,000, every 30 min; a store
  2:00, $5,000, every 10 min; each place its own clock per player.
- Map badges for the two new banks exactly as `BankJackpot` / `BankCoral` (stores get none).

## How it goes into the game (you prepare; the planning session runs)
- Staged scripts under `GB\stage_v10\src\...` with byte-for-byte copies of today's `src\` files under
  `GB\stage_v10\pre\src\...` and a `GB\stage_v10\push_rows.lua` (the pattern: `MX\stage_skydive\push_rows.lua`).
  Expect to stage `Shared\BankHeist.lua`, `Shared\BankClerk.lua`, `Client\UI\MinimapPOI.lua`; touch the service or
  the controllers only if a new place cannot work without it, and say exactly why. If the stored copy
  `ServerStorage.MT2Assets.MapOriginals.MinimapPOI` needs the same edit, give the old / new texts as
  `GB\stage_v10\edits.json` (as `backups\2026-11-22-bank-badges\edits.json` did).
- The buildings by `GB\build_garage_bank.lua` (`_G.GB_BANK = "<id>"`) and `GB\build_stores.lua` (`_G.GS_STORE`,
  `_G.GS_MODE` dry / preview / apply / undo), extended in place (copies of both as they are now to `GB\pre_v10\`
  first). Each build moves the fill building that stands on its lot to `ServerStorage.MXRemoved.BankLots` (moved,
  not deleted), as v8b did. A standing bank or store must come out identical from the changed builders: prove it
  offline or give the planning session the check to run.
- `GB\reports\v10.md`: per place its id, city, lot, frame position and facing, kind, item, course in one line,
  walker numbers if you could compute them offline (say honestly if the walker only runs in Studio), part count;
  the exact run order (lock takes: one per building); the checks to run after (`heist_check`, `store_check`,
  `alarm_check`, `service_check`, `clerk`, place checks) with what each should print; undo.

## Not 1:1
For every new bank and store one line: the nearest standing one, and what is different (floor plan, how the
lasers move, what is stolen, what the room looks like). A course that is the Mini Mart's or a standing bank's with
other numbers does not count as new.
