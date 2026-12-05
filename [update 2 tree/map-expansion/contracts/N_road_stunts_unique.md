# Contract N: NEW STUNT PIECES OF THE NEW LAND'S OWN, BUILT INTO ITS HIGHWAYS

You design and write ONE Roblox Studio builder (Luau) plus a report. You do NOT run anything in Studio: the planning
session reads every line, runs the builder and fixes what running shows. Files only, no MCP, no git, no agents.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase": an
arcade driving game; the car boosts, flies short hops, rides walls and loops; low-end phones are the limit).
Work folder: `[update 2 tree\map-expansion\`.

## Read first
- `HANDOVER.md` (the rules; never read the root's `CLAUDE.md` whole, it is 1.7 MB).
- In `NOTES.md` the last five sections (what stands, what the user said, why loose stunt pieces were taken out).
- **`61_stuntbays.lua`** (written an hour ago, built: the pattern you extend): a STUNT BAY = a straight stretch of a
  ground-level highway whose barrier on one side is opened, a paved apron beside the deck (level with it, tapered in
  and out, its own outer barrier), and a stunt in the line of travel. It shows how to find straight open stretches
  from the layout (`C.world()`), check a spot is free and level, open the highway's barrier pieces and keep them for
  "undo" (`C.removed`), and place things in road-local coordinates (s along travel, t to the right).
- `common.lua`, `layout.lua`, `layouts\main.lua` (the mainland: region "main"; its highways are `kind = "highway"`,
  66 wide, deck top = node height + `W.TOP`, a 2 x 4 concrete barrier along each edge at t = 34).
- How the car uses stunt geometry, so your pieces WORK: `src\Shared\AChassis\WallRide.lua`, `WallFaces.lua`,
  `Arcade.lua`, `Ledge.lua` and `README.md` there; `src\Server\Services\StuntService.lua`, `RingService.lua`,
  `src\Server\Lib\AnyWall.lua`, `src\Client\Controllers\RaceFeatureController.lua` (the tags `Stick`, `RideWall` +
  attribute `RideFaces`, `Ramp`, `StuntGate`, `StuntRing`, `RaceBoost`, `NightLight`: what each needs on a part to
  work, and what must never carry them: e.g. RideWall on anything outside Workspace).
- `build\map\ridewalls.lua` and this folder's `80_ridewalls.lua` (how ride faces are measured and stored).
- The game's own stunt builders for how its pieces are made, as a yardstick you must NOT copy: `build\map\` (grep
  for "StuntPark", "Loop", "HalfPipe", "RingEastWall", "CoastEastWall", "wallRide").

## What the user asked (word for word, 2026-11-21, looking at the bays built from the game's existing pieces)
"add things like side walls to drive off too, be more unqieu then just adding what we already have" and, earlier:
"what about the open space, what about the loops, and the fun things , and jumps we said we were going to add, why
so empty near roads", "you have some random loop randomly placed not incorporated in the road", "and the boosts too,
use what we have, and make new unique assets too". Their standing rules: new content is never 1:1 (same systems, new
content); every piece is part of a road (never loose on open ground); fewest parts, no small shadows, CanTouch off;
anything a car can hit beside a fast road is either a ride surface or breakable; nothing that needs a new script
unless it is tiny, client-side and you write it as its own module file.

## What to build: `62_roadstunts.lua` (modes "dry" | "apply" | "undo"; region by `_G.MX_REGION`; owns
`Map.MXLand.RoadStunts<tag>`; undo puts back every barrier piece it took)
Design at least FIVE different NEW pieces, each built from parts by code (no asset ids, no copies of Map.StuntPark /
Map.CityStunts pieces), each one integrated into a highway the way a bay is, each with its own look and its own way
of being driven. The first is the user's own example; the rest are yours to design, for instance:
1. **SIDE WALLS TO DRIVE UP AND OFF (required, several shapes):** along a straight stretch the highway's edge
   barrier is replaced by a banked wall that starts flush with the deck's edge and curves up (a quarter pipe that
   becomes a wall), so a car steers into it, rides along it and drops back onto the lanes or launches off its end.
   At least three shapes: a plain long wall ride; a WAVE wall whose height rises and falls along its length; a wall
   that ends in a kicker lip so the car flies off it back over the lanes. Both sides of a road at one spot is a
   fourth (a half tube you can cross over).
2. A piece that goes OVER the road (an arch or a banked ribbon from one side's wall over the lanes to the other
   side), high enough that traffic passes under it (AI cars are 7 tall, never leave their lanes and cannot dodge).
3. A jump with a target: a kicker on an apron and a landing deck further on with a gap between, neon rings to fly
   through (the game's StuntRing / StuntGate, if their tags can be placed by a builder: read the services and say).
4. A boost run: a row of ground boosts leading into one of the above.
5. One piece nobody asked for that fits an arcade driving game and these long straight highways.
For each piece: its part count (aim: 40 .. 160 parts a piece, curves from as few flat panels as read smooth at
driving speed), how a car at 120 .. 190 studs/s enters and leaves it, what tags and attributes its parts carry, how
its colours and lights differ per place (a `style` table: desert near Jackpot City, coast, plain), night lights as
the game does them (tag NightLight: read how), and why it cannot trap a car (no pocket a car wedges in, every wall's
foot meets the deck or apron with no step over 0.05, ends tapered).
Placement: by the builder, on straight open stretches of the region's ground-level highways, never within 400 of a
junction or another road, never where `61_stuntbays.lua`'s bays stand (it leaves `Map.MXLand.StuntBays<tag>`: read
their aprons' places from the folder), never behind a road block (`Map.MXLand.RoadBlocks`), 900+ apart, and so that
every piece type appears at least twice on the mainland if there is room; "dry" lists every placement with its
stretch and says what found no room.

## Checks you write into the builder ("apply" ends with them and reports numbers)
No part of a piece inside the highway's lanes below 9 studs over the deck (traffic's and players' clear box);
every wall's foot within 0.05 of the surface it meets; no two parts of one piece overlapping more than their joints
need (z-fighting: alternate 0.04 levels as the game does); all anchored, CanTouch off, no part unanchored; part and
light counts per piece and in all, and the parts within 1,024 studs of the densest spot.

## Files you own
`62_roadstunts.lua`, `reports\N.md`, and (only if a piece truly needs one) a new client module under
`src\Client\Controllers\` named in the report. Touch nothing else. Helper scripts stay outside the project (a scratch
folder); write them with your file tool, never a shell heredoc. Check the Luau compiles in a real Luau (Lune at
`C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`, another project's tool, execute
only: `require("@lune/luau").compile(source)`); mind: an if-expression used as a value takes no `end`;
`string.format("%d")` needs a whole number.

## Done means
`62_roadstunts.lua` compiles; its geometry was run offline as far as you can (the panels of each wall: their joints'
gaps and steps, the clear box over the lanes). `reports\N.md` opens with "STATE" (keep it true as you go: a usage
limit may cut you off) and gives per piece: a plain description a player would understand, a text sketch of its
cross-section, numbers (parts, size, speeds), tags, what you could not check without Studio (by line), and the order
to run it. Then stop.
