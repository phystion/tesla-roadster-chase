# Contract F1: stunts on the new pieces do not count, and the highway loop stops the car (2026-11-23)

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` = the Roblox game "Tesla Roadster
Chase". Scripts in `src\` (mirrored into Studio by another step that is NOT yours); the map only in the open Studio
place. MX = `[update 2 tree\map-expansion\`. **Files only: no Studio, no MCP, no push, no edit under `src\` (stage
copies), no edit of `CLAUDE.md` (1.8 MB: never read it whole; grep it for a fact), no play test, no other agents.**

## The user's reports (a tester playing the unpublished place; word for word)
1. "Stunts are not given most of the time, after update 2 and 3 came around, all the new stunts including the half
   pipes, loops, and jumps(roof gaps) have not worked. they don't count towards quests or show up at the top like they
   should. most of the time stunts don't register. I would rather base pay run extreme chase to 10M in a single run
   than to get 1000 counted stunts again."
2. Of the loop beside the Mesa Road (`Map.MXLand.StuntBaysmain.loop_01`, about (5402, -5380), between Jackpot City
   and Halo City): "This loop near the second city doesn't allow you to use it, your car stops. You can try to force
   it through but at some point your car will stop. It is repeatable. It will also make you drive into it's wall."
"Update 2 and 3" in their words = the map expansions (Halo City = "City 2" of 11-14, then the new land of 11-21 on).

## What is known
- The new stunt places were built by `MX\61_stuntbays.lua` (COPIES of the game's own stunt pieces set beside
  highways: 2 loops, 2 half pipes, 2 wall-ride tunnels, 2 kicker jumps), `MX\62_roadstunts.lua` (part-built: long
  walls, wave walls, kick walls, gap jumps with rings, half tubes, glides), and City 2's own builders in
  `[update 2 tree\city2\`. Their notes say "tags Stick / Ramp / StuntGate / StuntRing / NightLight, no new script".
- The game's own loops have a companion in `Map.LoopBoosts` (a Model per loop with the attribute
  `Loop = <the loop's path>` and a `BoostPad`); the copied loops in the stunt bays may have none, or one that points
  at the old loop.
- A dump of the place, made for you (tags and attributes per kind of instance, old stunt folders against new):
  `MX\fixes\dump_stunts.txt`. If you need another fact about the place, write the exact Luau that returns it into
  `MX\fixes\F1_questions.lua` (one function per question, read-only, returning text) and say so in your final
  message: the planning session runs it and resumes you. Do not guess a place fact.

## Do
1. **Find how a stunt is recognised, counted, shown ("at the top") and credited to quests**: every script in `src\`
   that takes part (grep Stunt, Stick, Ramp, StuntGate, StuntRing, Loop, airtime, flip, drift; the QUESTS panel's
   stunt tasks in `ProgressConfig.QuestPool`; the server's checks). Write the chain down with file:line.
2. **Find why the new pieces do not register and why the copied loop stops the car.** Likely kinds of cause (prove
   which, do not assume): a registry by path or folder (only `Map.CityStunts` / `StuntPark` / `StuntGates`
   scanned); attributes the copies lack or carry with the OLD piece's values (ids, the loop's path, zone boxes in
   world coordinates of the original); a server-side plausibility check tied to places (a list of stunt zones, a
   height or speed gate); streaming (a one-time scan that misses parts streamed in later); the loop's hold /
   assist reading a position that is the original loop's. Say for EACH new kind (bay loop, bay half pipe, bay
   tunnel, bay jump, long wall, wave wall, kick wall, gap jump + rings, half tube, glide, City 2's pieces, roof
   gaps between buildings) whether it can register today and why not.
3. **Also answer the general complaint** ("most of the time stunts don't register", even old ones): read the
   recogniser for thresholds and races that drop real stunts (a minimum airtime or height a normal jump misses, a
   cooldown, a requirement that fails at high speed or low frame rate, a server check refusing honest reports) and
   say what you find with numbers. Change a rule only where it is clearly a fault; a pay or difficulty number is
   the user's (list it as a proposal, do not change it).
4. **Fix it.** Prefer making the recognition general (every part with the right tag / attribute anywhere under
   `Workspace.Map`, robust to streaming, each piece's own geometry) over adding the new places to a list. Where
   the PLACE must change (attributes, tags, a companion model per loop), write a builder
   `MX\74_stunt_register.lua` (modes dry / apply / undo / check, read-only "dry" first, ChangeHistory waypoints,
   everything it sets recorded so "undo" restores it), runnable through the relay like the other builders
   (`MX\common.lua`; see `MX\HANDOVER.md` "The steps and checks").
5. **Prove it without Studio as far as that goes**: the recogniser's rules on a fake world (the project has such
   checks, e.g. `build\tools\` and `backups\*\tools\*_check.lua`; a real Luau: `"C:\Users\physt\Desktop\Roblox
   Games\+1 Jump Verity\world2-work\tools\lune.exe" run <script>`), with cases for each new kind of piece and the
   old ones unchanged. Compile-check every staged file.

## Output
- `MX\fixes\stage_stunts\pre\src\...` (byte-for-byte copies of today's `src\` files you change, made first),
  `MX\fixes\stage_stunts\src\...` (the edited scripts), `MX\fixes\stage_stunts\push_rows.lua` (the pattern:
  `MX\stage_skydive_chase\push_rows.lua`), the builder if needed, your check.
- `MX\reports\F1.md`: the chain (file:line), the cause per kind of piece, the general findings with numbers, every
  change, the check's real counts, what only a play test can show, the exact apply order, undo.
- Server authority stays (never trust a client's stunt claim more than today); no saved field renamed; mark changed
  lines `-- STUNT register 2026-11-23`.
- Final message, five to ten lines: the cause(s), what you changed, the counts, what you could not prove, what the
  planning session runs.
