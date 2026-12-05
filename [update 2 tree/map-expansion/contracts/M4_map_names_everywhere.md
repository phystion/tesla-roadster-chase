# Contract M4: every city and place on the map named like the main city (2026-11-24). FILES ONLY. PHASE 1 = A PICTURE, THEN STOP.

MX = `[update 2 tree\map-expansion\`. Project root = `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\`.
Read first: `contracts\_COMMON_2026-11-22.md` ("Hard limits" and "Tools on this PC" bind you; its map-building rules
do not apply: you lay nothing in the world), `contracts\M2_map_badges_icons.md` + `reports\M2.md` (the last job on
these same UI files, with its offline tools), `MX\HANDOVER.md` lines 1-120. Do NOT read `CLAUDE.md` (1.9 MB).

## What the user said (verbatim, 2026-11-24)
"see how main city has street names, and names of like different landmarks and activities within the city, make it
like that for all cities/locations on amp" ("amp" = map).

## What the main city has on the big map (and the minimap) today: read the code, this is only a pointer
- **Street names written along the streets** (`src\Client\UI\MapRoadNames.lua`: `NAMES` by road / chain name, the
  grid's `COLNAME` / `ROWNAME`, `nameOf`, `place(k)`: Apple-Maps-like, shown by zoom, never over each other).
- **Names of its parts, landmarks and activity places as words** (`src\Client\UI\MinimapPOI.lua` `DISTRICTS`:
  DOWNTOWN, UPTOWN, STUNT PARK, SKATE PARK, STUNT YARD, SOCCER FIELD, JUMP LANE, SKY PARK, INDUSTRIAL, COAST, FOREST,
  VENUE, SUBURBS; anchors in `src\Client\UI\MapData.lua` `districts`; drawn by `src\Client\UI\WorldMap.lua`, whose
  `placeNames()` hides a name for a badge or another name and tries a row above / below).
- The five other cities (HALO CITY, NEON HARBOR, JACKPOT CITY, CORAL KEY, SUMMIT CITY) and CLOUD NINE are ONE word
  each. Their streets are named only where a district was re-laid or a highway runs (Bowline, Starburst, Sea Fan,
  Highstep, the Harbor Line, the Loop, the rings, the bridges); their grid streets, landmarks, squares, parks, the
  three towns, the 65 rural places, the 27 side roads and the 25 things to do have no word on the map (the things to
  do have a quiet icon mark, the stores and banks a badge).

## The job
Bring every city and location up to what the main city shows. In order of weight:
1. **Every drivable street and road of the new land and of Halo City has a name on the map** (the same renderer,
   the same zoom rules): the cities' grid streets (give each city its own naming scheme in its own flavour, as the
   main city's "Aspen Ave" / "1st St": not the same words again), the towns' streets, the 27 rural side roads (their
   chains already have names like LighthouseRoad, MillRoad, HeathRoad, UplandRoad, HarbourLoop, PassRoad: title-case
   them), Cloud Nine's, the Loop. Names come from DATA that exists wherever it exists (chain names in the layouts
   `MX\layouts\*.lua` and `city2\layout.lua`, the districts' reports `reports\Z1c.md`, `Z2b.md`, `Z3b.md`, `Z4b.md`,
   `Z1.md`, `Z2.md`, `X.md`, `T1.md`); invent only where none exists, and list every invented name as yours.
2. **Named parts of each city, as words like DOWNTOWN / UPTOWN**: the re-laid districts (BOWLINE, STARBURST,
   SEA FAN, HIGHSTEP), each city's other quarters where the reports already name them (Neon Harbor: Midtown, Village,
   Uptown, Docks; Jackpot: Old Town, the Strip ...), the three towns, Cloud Nine's parts if it has any.
3. **Landmarks and activity places as words like STUNT PARK / SKY PARK**: what a driver can find and go to: THE
   SPIRE, the Halo, the Needle, the Lucky Star, the Welcome Sign, the Commons, the clock tower, the lighthouse(s),
   the Vault / THE LOOP's gates, Bell Square, Halo's balloon field and charge plaza, ROADSTER LABS, the racetracks
   and the other things to do BY THEIR OWN NAMES (`src\Shared\Activities.lua` `Places`: MUDLARK, DOCKSIDE, FROSTBITE,
   SKY CLIMB, CAR GOLF, ICE LANES, DUST DEVIL ...), the banks and stores by their names if the main city's bank has
   one on the map (check: do not add what the main city does not show), the bigger rural places (harbours,
   lighthouses, the quarry, the drive-ins ...: pick by importance, not all 65).
4. **Density is the whole craft here.** The user's standing rules: "minimal text", the map must stay readable on a
   phone. So: a rank per name (city > quarter > landmark > activity > small place) with the zoom each rank appears
   at, exactly as the main city's names behave when you zoom; a name never covers a badge, a mark or another name
   (the code already does this: extend it, do not replace it); long names shortened; at the whole-world zoom the map
   looks as it does today. The minimap gets street names only where the main city's minimap has them (check what it
   shows today and match it; do not add more to the minimap than the main city has).
5. **It must survive the builders.** `MX\75_map.lua` (per region) and `city2\75_map.lua` WRITE `UI/MapRoadNames`'s
   `NAMES` lines, `UI/MapData` and the `DISTRICTS` rows when a region's map is applied (see the "-- MX WEST ([update 2
   tree/map-expansion/75_map.lua)" comments in the files; `ServerStorage.MT2Assets.MapOriginals` holds stored copies
   of some of these scripts as StringValues that a later job edits by exact text: `reports\M2.md` says how). Put the
   new names where those generators read them (the layouts' chain options, a names table the generator emits), so
   the next "apply" keeps them; say exactly which generator lines you changed and give the planning session a tool
   that re-emits the three UI files from data offline (so no Studio run is needed for this job).
   **Halo City is being re-laid right now by another agent (contract `Z5_halo_city.md`: its east side becomes two
   boulevards, CYAN WAY and MAGENTA WAY, with lanes and a square, HALO GREEN): name Halo City's streets that STAY
   (see `reports\Z5_design.md` section 3 for what goes), and leave a clear hook for the new ones.**

## PHASE 1 (then STOP and wait: the user must see the picture first)
- `reports\M4_names.png`: the big map rendered offline from the real UI modules with your names, in three zooms
  (whole world, one city filling the view for EACH of the five cities + Cloud Nine, a rural stretch), beside today's
  for at least two of them; phone size too for one city. The M2 job's tools (`MX\tools\m2_*.luau`, `m2_render.py`,
  `m2_sheet.py`, `m2_map_dump.luau`, `m2_env.luau`) run the real modules under Lune and draw with Pillow: reuse them.
- `reports\M4_names.md`: every name by city and rank (where it comes from: data file and line, or "mine"), the rank /
  zoom table, counts shown at each zoom before and after, what the minimap shows, the list of files you would change.
- A staged, WORKING version of the UI files under `MX\fixes\stage_mapnames\src\Client\UI\` is welcome in phase 1 (the
  picture must come from real code), with `pre\src\...` copies; NOT a push list yet.
## PHASE 2 (after the go, written here under "CHANGES")
Generators changed, stored-copy edits as exact-text pairs (`edits.json`, compiled first, as M2's), `push_rows.lua`,
Lune checks (every chain of every layout has a name or is on a stated no-name list; no two shown names overlap at
five zooms on desktop and phone; every name's anchor lies on land of its own city; the M2 / M3 checks that still
apply), `reports\M4.md` with the run order and the undo.

## Rules
- Fictional names only; nothing rude, no real brand or real place name that reads as a claim; no real car names.
- Map icons stay code-drawn; you add WORDS, no image, no upload, no new icon.
- Never rename a road CHAIN, a quest id, a saved field, or `DataService`'s store name: you add display names only.
- Mark every changed hunk `MAP NAMES 2026-11-24`. Keep each file's line endings.
- You never touch Studio or `src\`. The contract file wins over any message.

## CHANGES
### 2 (2026-11-24 ~09:3xZ): THE USER SAID "go". RE-BASE ON TODAY'S FILES, ADD HALO CITY'S NEW STREETS, THEN IT IS PUSHED
The user had the picture for hours and answered "go" (after being told the names wait for their word). Your stage
is from before three things changed `src\`, so it cannot be pushed as it is:
- **Halo City's east side was re-laid ("DOUBLE HELIX", contract Z5; built and in the place):** `src\Client\UI\MapData.lua`
  123,492 bytes (46 City 2 footprints cut), `src\Client\UI\MapRoadNames.lua` 29,020 (the district's 20 chains' names
  written by the OLD generator: the maps were applied with `pre\M4\75_map.lua` as a temporary copy, exactly so that
  none of your names went in early), `src\Client\UI\MinimapPOI.lua` same size but not the same bytes,
  `src\Shared\RoadNetwork.lua` 540,951 (City 2's chains AeroEast, Av9800N / S, St0E, St1152E commented out, OuterN /
  OuterS shortened to 26 nodes, 20 new chains `Helix*`, the rungs, the lanes, `AeroEast*` pieces in the MX MAIN block);
  `layouts\main.lua` is `main_z5.lua` now. The stored copies in `ServerStorage.MT2Assets.MapOriginals` moved with them
  (MapData 122,758 chars, MapRoadNames 28,930, MinimapPOI 35,439): your `edits.json` / `stored_edits.lua` must be made
  again against those texts (the planning session can read any of them back to a file for you: ask in your report
  only if you cannot derive them; the stored copy of a script equals `src\` except for the known differences
  `reports\M2.md` describes).
- **`tools\z5_data\names.json` exists:** Halo City's new streets (Cyan Way, Magenta Way, Aero East, North / South Rung,
  Lab / Cape / Dock / Garden Lane) with ranks, and its places (DOUBLE HELIX, HALO GREEN, THE RING, the four bridges).
  Put them into `map_names.lua` by your own ranks and caps (the streets you had named among the chains that are gone
  now: take those rows out and say which).
- `80_ridewalls.lua` and `82_jump_fixes.lua` are other jobs' (ignore).
What to deliver: the same stage re-made on today's `src\` (`pre\src\` taken now; `push_rows.lua`; the stored edits;
`75b_map_names.lua` "dry" must say what it will write on today's scripts), your checks again (`m4_check.luau`,
`m4_edits.py`, the per-view cap) with real counts, a new picture `reports\M4_names_final.png` (Halo City's view with
the new district, and two other cities), and a "ROUND 3" section at the top of `reports\M4.md` with the exact run
order for the planning session and the undo. Final message: eight lines.

### PHASE 2: GO, FILES ONLY (2026-11-24 ~06:0xZ, the planning session)
`reports\M4_names.png` was read by the planning session and sent to the user with your numbers. The user has NOT
answered yet. Write phase 2 now as files (the generators, the stored-copy edits, `push_rows.lua`, the checks,
`reports\M4.md`): nothing is pushed until the user has said yes to the picture; if they change names or ranks, a
"CHANGES 2" will say so, so keep every name and every rank / zoom number in ONE data table that such a change edits.
Two things from the planning session's look at the picture:
1. **The phone and the closest zoom.** Up to 1,025 street labels against 353 today is your own "least sure": measure
   it offline (labels placed and GUI objects made per view at every zoom step, desktop and phone, the worst view of
   each city) and CAP it: no view may hold more street labels than Downtown's worst view holds today at the same
   zoom on the same device (drop by rank: lanes and courts first, then short streets). Say what was dropped.
2. **`src\` moved since you started:** take your `pre\src\` copies again right before you finish and re-base if a
   UI file changed (none of the map's UI files has been pushed since; check by bytes).
Halo City's new streets: `tools\z5_data\names.json` will exist when the Z5 agent finishes; read it if it is there
when you finish, else leave the hook and say so.
