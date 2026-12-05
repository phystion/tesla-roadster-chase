# Contract M1: map badges for the stores and the things to do (2026-11-23). FILES ONLY: staged scripts.

Read `contracts\_COMMON_2026-11-22.md` first (its rules bind you: files only, no Studio). MX = `[update 2
tree\map-expansion\`. The game's scripts are under `src\` (project root `C:\Users\physt\Desktop\Roblox Games\Fast
Games\Roadster Escape\`).

## The user (2026-11-23)
Asked "do we have stores in the game now?" (yes: 9 stores, 5 banks), then **"did you indicate this all on map"**.
Told that only the banks, home, the garage, the quest people, the names and the tunnel's dashed line are marked,
and asked "Add map badges for the 9 stores and the 25 things-to-do places?": **"Yes, add both"**.
Their older rules that still bind: map and mission icons are CODE-DRAWN in the QUESTS panel's line style, never
image-generated ("not via astra but just look improved use method used in quest to make them make more sense");
minimal text, icons over words; "only mark important things" (now widened by their yes to stores and things to
do: nothing else new gets a mark); the money HUD never moves; no "coming soon" text.

## What to make
1. **Stores (9):** a badge per robbery store on the minimap and the big map, in the bank badge's manner (lit when
   that store's job is ready, grey during its wait or getaway: each store has its own `readyAttr` and quest
   `bankjob_<id>`: read `Shared/BankHeist.Places` and how `UI/MinimapPOI` does it for the five banks:
   `placeLit`). **Data-driven: the store marks come from `BankHeist.Places` rows of kind "store" at require time
   (their `mark`), not from positions copied into the UI file**; if you can do the same for the banks without
   changing what they show, do, and say so; if it risks anything, leave the five bank rows as they are.
2. **Things to do (22 marks for 25 places):** read `Shared/Activities.Places` (25 rows; `reports\G2.md` section 1
   says what each is). One mark per place, EXCEPT ROADSTER LABS: one mark for the campus, none for its four
   machines (they stand within 600 studs of each other). Kinds and their icons (one icon per kind, each plainly
   readable at the minimap's size): racetrack (the three circuits and the SKY CLIMB sprint: a chequered flag or a
   track loop), golf (a flag in a cup or a ball), bowling (a pin), jump pad (an arc with an arrow up), darts pads
   (the pads that score by where you stop: a target; use the row's own data to tell them from plain pads),
   updraft (a turbine / fan with an up arrow), labs (a flask, an atom or a magnet: your pick). They have no
   cooldown: always lit; if the player's own best exists for a place (`profile.activities.best`, which the client
   may not hold: look at what `Controllers/ActivityController` and its boards know), a small tick on the big map
   only is welcome but optional: skip it if it needs a new remote.
3. **Icons:** drawn in code in the style and by the method the existing map icons use (find it: how `home`,
   `garage`, `bank` and the quest people's marks are drawn for the minimap and the big map: frames / strokes,
   their sizes, stroke colours, the fill-under-stroke rule). Seven new glyphs: store, racetrack, golf, bowling,
   jump, target, updraft, labs (eight with labs). Colours: stores in the banks' family but distinguishable (a
   store is the small job); things to do in ONE colour of their own that is not used by quests, banks, police or
   races. Say the colours and why.
4. **Clutter:** the minimap must not fill with marks. Follow what the minimap does today for far marks (which are
   pinned to the rim and which are not: Home / Garage are not pinned). Stores and things to do are NEVER pinned
   to the rim; on the minimap they show only when inside its view; on the big map all show. If the big map has
   zoom levels or a legend, fit in; add no new buttons or panels.
5. **The stored copy:** `ServerStorage.MT2Assets.MapOriginals.MinimapPOI` in the place holds a copy of
   `UI/MinimapPOI` that the map session's `75_map.lua` works from (see how earlier bank badges were added: `backups\
   2026-11-22-bank-badges\pre\edits.json` and CLAUDE.md is too big to read: grep it for "MapOriginals.MinimapPOI").
   Deliver the same change for it as `edits.json` (old text -> new text pairs that apply to today's
   `src\Client\UI\MinimapPOI.lua` text exactly), so the planning session can apply them to the stored copy; and
   prove with a script that applying `edits.json` to `pre` gives your staged file byte for byte.
6. **Off by data:** a place without `Map.Stores` or without `Map.MXLand.Activities` (or a missing row) shows no
   such mark and no error.

## Output
Staged scripts in `MX\fixes\stage_mapbadges\src\...` with `pre\src\...` (today's `src`, re-copied right before you
finish) and `push_rows.lua` (pattern: `MX\fixes\stage_activities\`), `edits.json`, a check that runs the real
modules on stand-ins (the project has `tools\map_marks_check.lua` somewhere under `backups\` or `build\tools\`:
find it, extend or copy it: every store and activity mark made, lit / grey by its attribute, never pinned, none
when its folder is missing; compile every file with the Lune named in the common rules), **a picture
`MX\reports\M1_badges.png`: the eight new icons drawn large and at minimap size beside the existing bank / home /
garage icons (drawn from the same numbers the code uses), and the big map's outline with all marks placed**, and
`MX\reports\M1.md` (what changed by file:line, the icons, colours, the clutter rule as built, check counts, what
only a play test shows, undo). Final message, five to ten lines.

## CHANGE 2026-11-23, a minute after the agent started (sent to it as a message)
The user: **"not badgets" / "just map points"**. So NO icon badges and no new glyphs: each store and each
thing-to-do place is a plain round POINT on the minimap and the big map, in the maps' existing drawing style: one
colour for stores, one for things to do, about half a bank badge's size, never pinned to the rim, data-driven,
22 activity points (ROADSTER LABS one) + 9 stores. The picture is `reports\M1_points.png`.
