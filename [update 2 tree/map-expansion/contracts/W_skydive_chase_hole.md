# Contract W: close the skydive's police-chase hole (2026-11-22)

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (Roblox game "Tesla Roadster Chase";
scripts in `src\`, mirrored into Studio by another step that is NOT yours). **Files only. No Studio, no MCP, no push,
no edit under `src\`, no edit of `CLAUDE.md`, no play test.** `CLAUDE.md` is 1.7 MB: never read it whole.

## The defect
The parachute and skydive went in today (contract `contracts\V_parachute_skydive.md`, report `reports\V.md`, review
`reports\V_review.md`: read section 3 "OPEN ISSUES" of the review first). Open issue 1:

> A chase started DURING a dive is not refused (the POLICE picker). The put-back then moves a chased player from the
> sea to the runway's head, 420 up (a free teleport away from the cops), and the islet landing puts the car down on the
> islet.

Bailing out is already refused while a chase runs (`SkydiveService`, the `Heat` check near line 234). The hole is the
other order: dive first, chase second.

## What to build (the planning session's decisions; the user said to take recommended choices without asking)
1. **Refuse at the source.** While a player is diving (find the one true sign of it in `SkydiveService`: the player
   attribute it sets, or its own state; do not invent a second one), no police chase can START for that player by
   any road. Trace EVERY way `Heat` can become > 0 or a chase can begin for a player and say in the report which of
   them can be reached mid-dive: the POLICE picker (`Net.on("PoliceMode", ...)` in `Services/ChaseService`, ~line
   1205), the hit-and-run count (`Services/WantedService`), a quest's chase (`Services/MissionService`,
   `Missions/ChaseRules`), the bank and store robberies (`Services/BankHeistService`), Admin Abuse runs
   (`AdminAbuse/*`), anything else you find. Close each reachable one with the smallest refusal in the style that
   service already uses for its other refused states (same return shape, same notice path; if a refusal there shows
   the player a notice, use an existing `NoticeConfig` row where one fits, else add ONE row in `NoticeConfig`'s
   style: short capitals, no "coming soon" wording). The picker must read back what it read before the press
   (see how `put(player, st, "PoliceMode", st.mode)` re-sends the mode on a refusal).
2. **A safety net in `SkydiveService`.** If, in spite of 1, a diver has `Heat > 0` when a put-back or an islet
   landing is about to place them or their car, the dive must not be an escape and must not strand the player.
   Prefer, in this order: (a) an EXISTING `ChaseService` path that ends a chase with no pay and no fine (look at how
   a failed chase quest, `Despawn`, a race start or the bank's failed getaway end one); use it, then place as
   today; (b) if no such path exists, do NOT invent new chase rules: leave the net out and say so in the report.
   The net must be pcall-safe like the review's other guards: an error in it must never break getting out of a car
   or the put-back for a player who is not in a chase.
3. **Only if it is the same kind of one-refusal fix:** the review's open issue 5 (`Despawn` during a dive is not
   refused by `VehicleService`). First trace whether any UI can send `Despawn` mid-dive; if it can, refuse it the
   same way; if it cannot, change nothing and say so.

Do not touch the review's other open issues, the dive's feel, any number in `SkydiveConfig`, saved fields, or any
remote's shape. Mark every changed line `-- SKYDIVE chase-hole 2026-11-22`.

## Where the output goes (exactly as contract V's stage: look at `stage_skydive\` for the pattern)
- `stage_skydive_chase\pre\src\...` = a byte-for-byte copy of today's `src\` file for every script you change
  (copy first, before any edit; these prove what Studio holds).
- `stage_skydive_chase\src\...` = the edited scripts, same relative paths as under `src\`
  (`Server\Services\X.lua`, `Shared\X.lua`, `Client\...`).
- `stage_skydive_chase\push_rows.lua` = the argument table for `build\tools\push_files.lua`, modelled line for line
  on `stage_skydive\push_rows.lua` (rows `{ path, file, pre }`; "[" written `%5B`; the DataModel path of each
  script as that file writes them).
- `checks\skydive_sim.lua`: ADD cases for this fix to the existing fake-world check (do not rewrite it; keep its
  102 passing; it must load the STAGED modules for the changed scripts the way it loads staged ones today, or take
  a switch for it). New cases at least: POLICE picker pressed mid-fall and mid-glide is refused and Heat stays 0;
  the picker's mode reads back unchanged; a chase is possible again right after the dive ends each way (islet,
  sea, stuck); bail-out in a chase is still refused; a non-diver's picker works exactly as before; the safety net
  (if built) with Heat forced > 0 mid-dive: no pay, no fine, placed as today, and with the chase module made to
  throw the put-back still happens.
- `reports\W.md`: what you traced (each chase entry point: reachable mid-dive or not, with file:line), every change
  with file:line, the check's counts, anything you chose not to do and why, and a short "APPLY" list (the push
  call, which checks to run after). Plain words; label your own choices as yours.

## Rules of this codebase that bite
- Server authority: the refusal lives on the server; a client-side grey-out is optional and only if the picker
  already has one for other refused states.
- Luau, Studio-native modules; no new dependencies; pcall around anything on the exit / put-back path.
- A real Luau for syntax checks: `"C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe"
  run <script.luau>`; compile check = `require("@lune/luau").compile(require("@lune/fs").readFile(path))` in a
  pcall. Run it on every staged file and say so in the report. If the existing check can run under lune as
  contract V's author ran it (see `reports\V.md`), run it and report the real counts; if it only runs in Studio,
  say that and do not claim counts you did not get.
- Bash heredocs mangle backslashes and apostrophes: write helper scripts with the Write tool, never inline.
- Other sessions edit `src\` too. If a file you copied into `pre\` changes under you while you work, stop and say
  so in the report rather than merging.

## Done means
Staged files compile, the pre copies equal `src\` byte for byte at the moment you finish (state the byte sizes),
`push_rows.lua` lists exactly the changed scripts, the check has the new cases, and `reports\W.md` is written.
Your final message: five to ten lines, what changed, the check counts you really got, what you left out.
