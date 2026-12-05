# A2b: RING RUN, the third Admin Abuse event: THE BUILD (2026-11-27)

Game: "Tesla Roadster Chase" (folder `Roadster Escape`). Coordinator: the skydive3 session. Two builders (S and C), each
on its OWN files, both from ONE design: `reports\A2_design.md` (read ALL of it: it is the specification, with the files,
functions and names; its picture is `reports\A2_plan.png`). This contract only says what changed since it was written
and how you work.

## 1. The user's words

"then add an new admin abuse event a third one, where the player we have an animation where they drive up to the city,
then we have the regular parachute animation -> and they need to get x amount of rings in the event for a furthur rare
item."

The user has seen the design's picture and its four questions and has not answered: the coordinator builds with the
design's recommended answers (the rare item = SKY RING rims, no upload; a DIVE AGAIN button; the pads keep working).

## 2. What changed since the design (these OVERRIDE it)

1. **SKYDIVE 4 is in the place and in `src\` now** (the top bullet of the PUBLISH STATE list in `CLAUDE.md`, "SKYDIVE 4";
   contract `contracts\V4_skydive_high_varied.md`, reports `reports\V4_S.md` / `V4_C.md`): the dive starts at y 10,000
   over a sky-only stage, **45 rings, `Mission.Need` 23, and a dive takes 119 .. 155 s** (not the 70 .. 100 s the design
   assumed). The film's cuts and lengths, `SkydiveService:intro`, the islet car and `SkyCar` are as the design read
   them; a new client controller `Controllers\SkydiveSkyController.lua` draws the sky stage (cloud deck, clouds, the
   sky rings) whenever the diver's or the film's camera is above the deck: the event's film gets it for free once its
   camera is up there. Every line number in the design's section 6.1 is from before SKYDIVE 4: find each hunk by its
   function name in the stage's files.
2. **The event lasts 6 minutes (`SkyConfig.Total = 360`), not 5**, because a dive is longer: two full dives and their
   films fit (2 x (155 + 15) = 340 s).
3. **X is no longer a function of the event's length:** `goal() = ceil(2.5 x SkydiveConfig.Mission.Need)` = 58 at Need
   23 ("two and a half good dives"). In the sim's numbers: an average diver (33 a dive) passes X during the second
   dive, a perfect one (41) early in it, a sloppy one (26) ends at 52 and misses the item but takes eight or nine of
   the ten marks. The ten marks stay at every tenth of X. `PerGoodDive` and every use of "seconds / 120" go.
4. Everything else in the design stands, including its departures marked [MINE].

## 3. Standing rules (the user's)

- Work ONLY in the stage `fixes\stage_a2\` (`src\` = the 17 files to change, copied from today's `src\`, plus the new
  files you create there; `pre\src\` = today's, never edit). Never write into the project's `src\`, never touch Studio
  or any MCP tool, no play test, no upload: the coordinator pushes and tests. If you need a file that is not in the
  stage, copy it into BOTH `pre\src\` and `src\` and say so.
- Hunks in existing files are marked `RING RUN 2026-11-27`; `--!strict` stays where it is; no new remote (the design's
  6.2: new words on existing remotes only).
- The two older events must not change by a hair: MONEY RUN's bar, results, panel row, saved record and every rule,
  and the CIA run. Where code is shared, the existing spec must produce the same instances and numbers as today
  (prove it: the design's 6.4.3 and 6.5).
- NEVER move a flying body's ReplicationFocus (SKYDIVE 3's first fault): the far focus is for a held, anchored body
  only. The spawn guard and the judge are as SKYDIVE 4 left them.
- Nothing shown to players is a placeholder, a "soon" card or an internal error text; failures are `warn`ed.
- Minimal text, icons and numbers; a stroke is a darker shade of its fill, on the fill's edge
  (`BorderStrokePosition.Center`); depth on cards; phones inside the safe area and clear of the HUD columns and
  Roblox's jump button. Buttons in the style of the redesigned SKY DIVE button in
  `Client\Controllers\SkydiveIntroController.lua` `buildScreen` (a lit face on a darker lip, a well with a glyph from
  frames, dark ink) where a new call-to-action is needed (DIVE AGAIN).
- A cutscene tells one event with cause and effect; the subject in every outside shot and big enough to read; a pose
  jump at a cut reads as a flicker (check by forward kinematics); the player's own avatar stays whole.
- Never turn the player's camera by code outside a film.
- Lune 0.10.5: `C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`. SKYDIVE 4's checks:
  `tools\v4_skydive_sim.luau` (`quick` = about a minute), `fixes\stage_skydive4\checks\v4_c_check.luau`,
  `v4_intro_check.luau`: they must still pass on your staged files.
- Your report: `reports\A2b_S.md` / `reports\A2b_C.md`: what changed file by file, the checks and their counts, every
  guess and number that is yours, what you could not verify, faults found and not fixed. Plain statements.

## 4. The two jobs (the design's 6.3)

### S: server, data, the item
Files: NEW `Server\Lib\AdminSky.lua`, NEW `Shared\AdminAbuse\SkyConfig.lua`; hunks in
`Server\Services\AdminAbuseService.lua`, `Server\Services\SkydiveService.lua`, `Shared\SkydiveConfig.lua`,
`Shared\Skydive.lua`, `Server\Services\ChaseService.lua`, `Shared\Config.lua`, `Shared\AdminAbuse\Config.lua`,
`Shared\AdminAbuse\State.lua`, `Shared\NetDefs.lua`. The design's sections 1, 3, 4, 5, 6 and its 6.5 checks (SkyConfig,
the AdminSky sim on fakes, SkydiveService: `tools\a2_sky_sim.luau`). Deliver `fixes\stage_a2\push_rows.lua` (your files
only, modelled on `fixes\stage_skydive4\push_rows.lua`).

### C: the film's event cut and the client UI
Files: hunks in `Shared\SkydiveIntro.lua`, `Shared\SkydiveIntroClips.lua`,
`Client\Controllers\SkydiveIntroController.lua`, `Client\Controllers\AdminAbuseController.lua`,
`Client\UI\AdminEventBar.lua`, `Client\UI\AdminRunResults.lua`, `Client\UI\AdminAbusePanel.lua`,
`Client\UI\SkydiveHud.lua`. The design's sections 1.4, 1.5, 2, 3.2 (the AGAIN button), 4.3's prize card, and its 6.5
checks for the film and the UI (`fixes\stage_a2\checks\`). S owns `Shared\AdminAbuse\SkyConfig.lua` and
`Shared\SkydiveConfig.lua` and writes them while you work: read every field of theirs with a default and by the
design's names (section 6.1 / 6.2 / 7), and fit to the staged files late.

Both: the names in the design's 6.2 (saved fields, state and player attributes, the words on the remotes) are the
interface. Do not rename them; if one does not fit, keep the design's name working and say so in your report.
