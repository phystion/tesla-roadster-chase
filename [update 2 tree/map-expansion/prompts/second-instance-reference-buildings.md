# Brief for a second Claude instance: the imported buildings (stills for the user, then a row builder)

Paste this whole file as the first message of a session opened in
`C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`. It was written by the map-expansion session on
2026-11-22; that session keeps building the map in the main Studio window meanwhile.

## The job
The game "Tesla Roadster Chase" (an arcade driving game for low-end phones) is getting new cities. The user asked that
their buildings come from two reference maps of theirs, word for word: "see south philly urban roleplay map ,use
buildings layouts from this"; "new hampshire build open also has good builds -> make sure its overall in same style";
"did you look at urban role play and new hampshire to import assets from there into this game in similar structure to
the urban role play map in specific and the city style of new hampshire?". Twice that day they refused building sources
on looks ("the textures are completely messed up"; of a paid kit: "a lot of these houses and buildings almost all look
really weird dont use them"). So: **nothing of this goes into a city before the user has seen stills and said yes.**

A subagent already exported 27 building shells (16 South Philly, 11 New Hampshire) with every script removed:
`[update 2 tree\map-expansion\kit_intake\refs\*.rbxm`, with `catalogue.json` (sizes, fronts, part counts),
`layout_notes.md` (how South Philly lays a block, in numbers) and `shots\`. Its report: `[update 2 tree\map-expansion\
reports\P.md` (read it first). **Nobody has ever looked at a stripped shell.**

## What to do, in order
1. **Stills for the user.** In a Studio window that is NOT the main game (never `instance:xs7-ckp`, never the two
   reference maps except to read): open a new empty baseplate place in Studio yourself is not possible, so ask the user
   to open one ("File > New > Baseplate") and tell you; then with the `robloxstudio` MCP (`get_connected_instances`
   to find it, `import_rbxm`, `execute_luau`, `capture_screenshot`) import all 27 shells, stand them in rows on the
   ground with their fronts to the camera, by day, close enough to judge (4 to 6 a still), and save the stills to
   `[update 2 tree\map-expansion\kit_intake\refs\review\`. Check and report per shell: parts, missing textures or
   meshes (grey or untextured faces: the source maps' assets may not load outside their own place), holes left by the
   stripping, anything that looks wrong. Count scripts again in what you imported (must be 0; South Philly's originals
   held backdoor scripts, see P.md).
2. **Show the user the stills** (send the files) with a plain list: which shells you would use, which not and why.
   Wait for their yes or their picks.
3. **Then write, do not run in the main game:** a builder `[update 2 tree\map-expansion\68_rows.lua` (Luau; modes
   "dry" | "apply" | "undo"; argument = a grid's tag) in the pattern of `57_fill.lua` in that folder (read it and
   `common.lua`, `layout.lua`, `HANDOVER.md` first): it lays the approved shells along a block's street sides the way
   `layout_notes.md` says South Philly does (unbroken rows at each unit's pitch, no setback, a store at a corner),
   prototypes kept in `ServerStorage.MXKit.Refs`, every placed building anchored, CanTouch off, solid, no script, at
   most 250 parts a building, and a whole city no heavier than about 30,000 parts. Compile-check it with Lune
   (`C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`, execute only). The map-expansion
   session reads every line and runs it.

## Rules (the user's)
- Never write to the main game's Studio window or to `src\`; never save or publish anything; never run a script that
  came from a reference map; never purchase assets; private details of the user never go to outside services.
- Files you own: `kit_intake\refs\review\`, `68_rows.lua`, `reports\Q.md` (STATE first, kept true as you go). Touch
  nothing else. Write files with the file tool, not shell heredocs.
- Subagents, if you use any: Fable at high effort, never Opus.
- The user does the looking: stills and code checks only, no play tests.
