# V5b: GLIDERS, the film re-cut, the HUD, the bouncer, the admin panel: THE BUILD (2026-11-28)

Game: "Tesla Roadster Chase" (folder `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`). Coordinator: the
skydive3 session. FOUR builders (S, D, F, U), each on its OWN files, all from ONE specification:
`[update 2 tree\map-expansion\reports\V5_design.md` (read ALL of it: the decisions, the numbers, the Interface table of
section 8, your job in section 9 with the APIs you offer and need, section 10's checks whose numbers change), with
`reports\V5_sounds.md` (the sound rows; per shot what plays when), `reports\V5_art.md` and the picture
`reports\V5_plan.png`. The user's words and the coordinator's readings: `contracts\V5_gliders_batch.md`. This file only
says what is settled since and how you work.

## 1. Settled since the design (these OVERRIDE it where they differ)

1. The design's five questions are answered with its own recommendations (the user has the picture and has not said
   otherwise; their standing rule: a request is the go-ahead): RING RUN's 20 rings count across a player's dives;
   LAND IN TARGET = anywhere on the islet's flat top (today's "islet" landing); the landing gives the ADMIN GLIDER and the
   SKY RING rims; the event's film keeps the gear-on at full length (25.8 s to the hold); a free dive is allowed during a
   story quest.
2. Sound ids: `SkydiveConfig.Sfx` is written by S with every id 0; the coordinator fills the ids after your work. Nothing
   may depend on an id being there (id 0 = silence or the named fallback, never an error, never a warning per frame).
3. Shop art: every `card` / icon id stays 0 / "" (the swatch and the fallback icon are the real look until the user
   approves uploads).
4. Everything else in the design stands, including its choices marked [MINE]. If the code makes a point impossible as
   written, build the nearest thing and say so plainly in your report; do not redesign.

## 2. How you work (standing rules, the user's)

- Work ONLY in the stage `[update 2 tree\map-expansion\fixes\stage_v5\`: `src\` = the files to change (today's copies of all
  thirty are there; create your NEW files there at their DataModel path), `pre\src\` = today's (never edit), `build\` =
  the two map builders (S's; `pre\build\` = today's), `checks\` = every job's check scripts (prefix yours `v5_s_`, `v5_d_`,
  `v5_f_`, `v5_u_`; S's sim may live in `tools\v5_s_sim.luau` as the design says). NEVER write into the project's `src\`,
  never touch Roblox Studio or any MCP tool, no play test, no upload: the coordinator pushes and tests.
- YOUR FILES ARE THE ONES SECTION 9 OF THE DESIGN GIVES YOUR JOB, AND NO OTHER. Three other builders are editing the
  other staged files at the same time: read theirs (they change while you work), never write them. Need a file that is
  nobody's (e.g. a Bootstrap that must list a new controller)? Copy it into BOTH `pre\src\` and `src\`, edit the `src\`
  copy, and name it at the top of your report. Need a change in another job's file? Do not make it: write the exact
  hunk you need into your report under "FOR <job>".
- Read the other jobs' fields WITH DEFAULTS and by the design's names (section 8); fit to their staged files late.
  Do not rename anything in section 8; if a name cannot work, keep it working and say so.
- Hunks in existing files are marked `V5 2026-11-28`; `--!strict` stays where it is; no new remote.
- MONEY RUN, the CIA run and every non-skydive flow must not change by a hair. Where code is shared (the event bar, the
  results card, RaceFeatureController's launch zones, `Config.newProfile`, Garage's other tabs, the panel's commands)
  PROVE it: the old spec / input gives the same instances and numbers as `pre\src\`.
- NEVER put a far ReplicationFocus on a flying body. The spawn guard's exemption is attribute `Skydive` = Fall / Canopy.
- Nothing shown to players is a placeholder, a "soon" card or an internal error text; failures are `warn`ed once, not
  per frame. Minimal text, icons and numbers. A stroke is a darker shade of its fill, on the fill's edge
  (`BorderStrokePosition.Center`); depth on cards; buttons in the SKY DIVE button's family
  (`SkydiveIntroController` `buildScreen`). The money HUD never moves. Outside a film the camera is never turned by code.
- Devices: the numbers of the design's section 7 are the target; read the real safe insets at run time; phones first,
  then tablets, then console (every action on a pad button with its glyph, nothing needing a pointer, title-safe).
- Optimised: fewest parts, pooled, no shadows on small parts, CanTouch / CanQuery off where unused, no per-frame
  allocation in the dive, no Neon on gliders.
- A cutscene tells one event with cause and effect; the subject in frame and big enough; a pose jump at a cut reads as a
  flicker (check by forward kinematics); the player's own avatar stays whole.
- Lune 0.10.5: `C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`. Bash heredocs with
  apostrophes fail on this machine: write scripts to files and run them. Python: `python -I <file>`.
- Luau in Roblox: no emoji literals anywhere; a Model with a PrimaryPart takes its pivot from that part's `PivotOffset`;
  `Instance.new("Part")` starts with studs-era surfaces off but at the origin: set CFrame before parenting; attachments'
  world frames are set after parenting.

## 3. What you deliver

1. Your files in the stage, complete and compiling (check every changed or new file parses: the stage's earlier jobs
   used `luau-compile` / Lune's `luau.compile`; say how you checked).
2. Your checks, run, with their counts (pass / fail), and today's checks of section 10 that touch your files carried to
   the new numbers and run on the STAGED files (yours + the other jobs' as they stand at that moment; say when a fail is
   another job's unfinished file).
3. Your report `[update 2 tree\map-expansion\reports\V5_<job>.md`: what changed file by file (function by function), each
   file's size in bytes, the checks and counts, every number or guess that is yours, every place you left the design
   and why, "FOR <job>" hunks, what only a play test shows, faults found and not fixed. Plain statements.
4. S also: `fixes\stage_v5\push_rows.lua` for ALL thirty-odd files of the batch (every job's files incl. the new ones;
   modelled on `fixes\stage_a2\push_rows.lua`), and the run order for the two builders.
Your final message: the report's path, the counts, the three things the coordinator must look at first.
