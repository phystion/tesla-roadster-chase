# M2: stores and things to do get ICON BADGES on both maps (the plain points go)

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (MX = `[update 2 tree\map-expansion\`).
You write FILES ONLY. You never touch Roblox Studio, never edit `src\` (stage copies), never read `CLAUDE.md` whole
(1.9 MB: grep it). Common rules: `MX\contracts\_COMMON_2026-11-22.md` (read it first).

## The user's words (2026-11-23, after playing with the points of job M1)
- "stores cant be a green dot make it the format of the other places"
- "adjust purple dots i dont knwo what they are"

History you must know: job M1 (`MX\contracts\M1_map_badges.md`, `MX\reports\M1.md`, picture `MX\reports\M1_points.png`,
stage `MX\fixes\stage_mapbadges\`) first built eight icon badges, then, on the user's "not badgets" / "just map points",
rebuilt them as 31 plain points (stores lime, things to do magenta). The user has now played with the points and cannot
tell what they are. **The planning session's reading (not the user's words): every store and every thing-to-do place
becomes a badge in the SAME FORMAT as the maps' other place badges (bank, Home, garage: `UI/MapIcons.badge`), with a
code-drawn icon that says what it is.**

## What to build
1. **Stores (9, from `Shared/BankHeist.Places`, kind "store"):** one STORE icon (a shopping bag or a shop front: your
   call; it must not be confused with the bank's icon at 18 px). Lit / grey by the store's own attribute and quest
   exactly as its point is today (the bank badge's rule). Its badge colour: not green (the user's word); pick one that
   is not the bank's, Home's or the garage's, and say why.
2. **Things to do (22 marks from `Shared/Activities.Places`; ROADSTER LABS stays ONE mark for its four machines):** an
   icon PER KIND so a player can tell them apart: racetrack / sprint (a chequered flag), car golf (a flag in a hole),
   car bowling (a pin), jump pad (an arrow up over a ramp), updraft (a fan / turbine), ROADSTER LABS (a flask or an
   atom). Read `Shared/Activities.Kinds` for the real kinds; one icon per kind that exists, none for a kind that does
   not. One badge colour for all things to do (keep M1's magenta family unless it clashes with a badge's icon), always
   lit.
3. **Icons are CODE-DRAWN in `UI/MapIcons`, in the style of the icons already there** (the user's standing rule: map
   and mission icons are drawn in code in the QUESTS panel's line style, never image-generated, never uploaded). Read
   how the bank / home / garage icons are drawn and match stroke weight, corner style and optical size. Each must read
   at the minimap's badge size.
4. **Size and clutter:** the same badge format as the others; you may draw these a step smaller than a bank badge if
   31 full-size badges crowd the big map at its far zooms (measure it on the real `UI/WorldMap` with stand-ins as M1
   did: say the number you chose). Never pinned to the minimap's rim; on the minimap only inside its view; hidden when
   their folder is not in the map; tappable on the big map to ping (as the points are). Keep M1's `placeNames` care
   (district names must not be pushed off the far zooms): report what you measured.
5. **Data-driven as M1:** made at require time from the two tables; a row added to the data gets its badge; no
   position written into the UI files.
6. **The stored copy:** `ServerStorage.MT2Assets.MapOriginals.MinimapPOI` (a StringValue) holds a copy of
   `UI/MinimapPOI`: deliver `edits.json` (old text -> new text pairs that apply to today's
   `src\Client\UI\MinimapPOI.lua` exactly) and a script proving that applying it to `pre` gives your staged file byte
   for byte (M1's `m1_edits_proof.py` is the pattern).
7. Another job (S1) is changing how stores are robbed at the same time; it keeps every `BankHeist.Places` row's `id`,
   `kind`, `mark`, `readyAttr` and `mission`. Read those fields through the module, never copy them.

## Output
- Stage: `MX\fixes\stage_mapbadges2\src\...` (the changed files: expect `UI/MapIcons`, `UI/MinimapPOI`, `UI/WorldMap`),
  `pre\src\...` (today's `src`, re-copied right before you finish), `push_rows.lua` (pattern:
  `MX\fixes\stage_mapbadges\push_rows.lua`), `edits.json`.
- **A picture FIRST, before the checks: `MX\reports\M2_badges.png`**: every new icon large and at each map's true
  pixels beside the bank / Home / garage badges (drawn from the same numbers the code uses), a minimap window or two,
  and the big map at its whole-world zoom with all badges to scale. Write it as soon as the icons exist and say so in
  a one-line progress note in `MX\reports\M2.md`; then go on (do not wait).
- Checks: the real modules on stand-ins with Lune (M1's tools under `MX\tools\m1_*.luau` are the pattern; extend or
  copy): every row made, its icon by kind, lit / grey rule for stores, never pinned, none when its folder is missing,
  taps ping; every staged file compiles.
- `MX\reports\M2.md`: what changed by file:line, each icon, the colours and sizes and why, check counts, what only a
  play test shows, undo.
- Final message: five to ten lines.
