# Contract S: THE ROAD STUNT BUILDER FINDS ROOM ON EVERY REGION'S HIGHWAYS

You change ONE existing Roblox Studio builder (Luau), `62_roadstunts.lua`, and write a report. You do NOT run anything
in Studio and use no MCP: the planning session reads every changed line, runs the builder and fixes what running
shows. Files only, no git, no agents of your own.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase": an arcade
driving game; low-end phones are the limit). Work folder: `[update 2 tree\map-expansion\`.

## Read first
- `62_roadstunts.lua` (the whole file) and `reports\N.md` (its first author's report: what each piece is, the offline
  harness it was checked with: the harness itself is gone, write your own).
- `61_stuntbays.lua` and `tools\make_stops.py` (-> `63_stops.lua`): the two neighbours that also open highway barriers;
  the ORDER RULE: 61, then 62, then 63; undo 63 before 62 and 62 before 61. `63_stops.lua` levels the ground under a
  stop with `Terrain:FillBlock` (see `make_stops.py`).
- `common.lua`, `layout.lua`, `layouts\main.lua`, `south.lua`, `west.lua`, `east.lua` (the four regions as built: the
  fourth layout), `HANDOVER.md` (rules; never read the root's `CLAUDE.md` whole: 1.7 MB).
- `build\map\sliproads.lua` (how exit and merge lanes are laid beside a highway: on the side of the joining road only).

## What stands (2026-11-22)
On the mainland `Map.MXLand.RoadStuntsmain` holds 7 pieces (2 long walls, 2 wave walls, 2 "kick walls", 1 gap jump).
**The kick wall's bent lip was refused by the user** ("why is this ramp cut off fix that"; of a first fix: "why did you
fill it like that we already had a side wall bujilt just use that"): another session made both kick walls the plain
side wall, and `kickwall`'s build is `sideWall(B, B.fr, KICK_E)` now. KEEP THAT. The lesson: no shape that reads as cut
off or unfinished; where in doubt, the plain side wall.
A dry run on 11-22 found NO room for any piece in the south, west and east regions and none for the half tube, the
glide and a second gap jump on the mainland:
- south and west: every try "within 400 of a junction" (their highways are RING roads with a link or exit every 500 to
  900 studs; `stretches` also skips highways that carry a `district`, which the ring roads do);
- east: "the ground beside the deck is not level or stands over it" (snow hills) and the junction rule;
- mainland: the same ground rule (x50 .. x108) keeps the half tube, glide and gap jump out.
The corkscrew (`ribbon`) is NOT wanted until the user says so (it sets a car down on the oncoming side): its `want`
becomes 0 by default (still buildable through `_G.MX_ROADSTUNTS = { ribbon = n }`).

## What to change
1. **A junction closes only the side it is on.** An exit / merge lane, a link's mouth or a dock road leaves a highway
   on ONE side. A piece that stands on one edge (long wall, wave, kick wall, gap jump, glide) may stand opposite a
   junction when its own side's barrier runs unbroken over its whole length plus its tapers plus a margin, and nothing
   of another road (slip lanes, noses, a joining deck) lies on its side within that span and 60 beyond its outer
   reach. Decide it from what stands in the place at run time (parts under `Map.Roads`, as the builder already
   queries), not from the layout alone, and keep at least 150 studs along the road between a piece's opening and the
   nearest slip lane's nose on the opposite side. Two-sided pieces (half tube, ribbon) keep the full rule on both sides.
2. **Ring roads count.** A highway with a `district` (the cities' ring roads: CRing, WRing, ERing) is a candidate for
   ONE-SIDED pieces on its OUTER side only (the side away from the city's middle: read it from the layout's ring box or
   from which side the links join). Curved stretches stay out (straight stretches only, as today). Raised decks and
   bridges stay out.
3. **The ground is levelled where it is close.** Where the ground beside the deck is within 14 of level, no higher
   than 12 over the deck's top and no lower than 9 under it (the stops' tolerance), the builder levels the piece's
   footprint (its reach + 8, its length + tapers + 8) to 7 under the deck's top with the terrain material found there
   (Ground, Sand, Snow, Grass ...: read it) and clears air above, as `63_stops.lua` does. **Unlike 63, record it for
   undo:** `Terrain:CopyRegion` of the box before the fill, kept as a TerrainRegion in
   `ServerStorage.MXRemoved.RoadStunts<tag>` with an attribute giving its corner, pasted back by "undo" before
   anything else is restored. "dry" says which placements need levelling and by how much.
4. `ribbon.want = 0`. Every other kind's `want` per region stays 2; "dry" still lists what found no room and why.
5. Nothing else changes: the pieces' geometry, tags, the checks ("apply" still ends with them; add one: no levelled
   ground stands over a road deck within 40 of the piece: a ray grid against `Map.Roads`), the barrier opening and its
   undo, the order rule. Keep every existing comment that still holds; mark your changes with a dated comment
   (2026-11-22, contract S).

## Done means
`62_roadstunts.lua` compiles in a real Luau (Lune at `C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\
tools\lune.exe`, another project's tool, execute only: `require("@lune/luau").compile(source)`); you ran its plan
offline on stand-ins of the four regions as far as you can (say how many pieces each region gets and where, and that
"undo" restores the stand-in world); `reports\S.md` opens with STATE (kept true as you go) and gives: each change with
its lines, the offline numbers per region, every assumption that needs Studio with its line, and the exact order to
run it in the place (the mainland's pieces stand: its "apply" undoes and rebuilds them; `Map.MXLand.Stops<tag>` must be
undone first and built again after). Files you own: `62_roadstunts.lua`, `reports\S.md`. Touch nothing else. Helper
scripts stay outside the project; write files with your file tool, never a shell heredoc.
