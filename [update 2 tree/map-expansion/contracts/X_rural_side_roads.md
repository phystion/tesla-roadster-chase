# Contract X: side roads and small places across the empty land (2026-11-22)

Read `contracts\_COMMON_2026-11-22.md` first; its rules bind you. MX = `[update 2 tree\map-expansion\`.

## The problem, measured
`MX\reports\open_space_2026-11-22.txt`: 687 of 1,338 land squares (512 studs each) hold nothing at all. The trunks
(Westway, Eastway, Mesa Road, North Spur, Halo Spur, Halo Bridge North) cross bare ground; the land round Neon
Harbor's and Summit City's ring roads, the mainland north of the old map between Jackpot City and Halo City, the
south-east land and the rims of Coral Key are empty. The user: "open space should not be open space, it should be
minimized with things like side roads and less buildings".

## What to build (as files)
A network of SIDE ROADS over the empty land of every region that stands (main, west, east, south), with small
PLACES along them: few buildings, many roads. Your design; these are the bounds:
- **Roads:** two-lane country roads narrower than a city street where `40_roads.lua` and the road kinds it uses
  allow (find the narrowest kind the game's road code, signals, sidewalks-off and map layers accept; if only 36 is
  safe, use 36). Long sweeping bends, loops and through-routes: every side road leads somewhere and joins the
  network at both ends (a town or city street, a roadside stop's apron, another side road, or a highway by an exit
  + merge lane where the slip-road rules allow: HANDOVER and `HIGHWAYS.md`). No dead ends except a place's own
  short drive. Target: after your build no dry land point is farther than 700 studs from a road or a place, except
  Summit's ridge (slopes over 8 %) and beach strips under 250 wide. Expect 80,000 .. 130,000 studs of side road;
  say your number. Follow the ground (the east has heights: `layouts\east.lua` `W.height`); grades at most 8 %.
- **Places (40 .. 70, each ON a side road, none loose on open ground):** hamlets of 3 .. 8 houses in different
  arrangements (a row, a crossroads, a green, a crescent), farmsteads with fenced fields (breakable fences) and
  crop or orchard rows, a few lone things with a reason to drive to them (a water tower, a radio mast, a quarry cut,
  a lookout with a rail, a small harbour or pier where a road meets the shore, a drive-in screen, a scrapyard of
  crashable crates). Buildings: `ServerStorage.MXKit.House`, the small designs of Downtown's catalogue as
  `57_fill.lua`'s "town" style uses them, pieces of `Map.MXLand.Farm` / the windmills only as that builder already
  copies them, and shapes made from parts by your code. Each kind of place differs by region (desert by Jackpot
  City, snow by Summit, harbour by Neon Harbor, beach on Coral Key): materials, colours, what stands there.
  A boost pad (`RaceBoost`, as `59_fun.lua` lays them on decks) on some straights. Trees and rocks in groves beside
  the roads the way `58_roadside.lua` plants them (crashable), never on a road.
- **Budget:** at most 30,000 parts and 400 lights added in all; within 1,024 studs of any rural point at most
  3,500 parts and 40 lights. No AI traffic on side roads in this version (`traffic = false`); name the routes that
  could take cars later.

## Yours to write (and only these)
- A new region or an overlay, whichever the region machinery (`layout.lua`, `common.lua`, the builders' use of
  `W`) takes with the least change: e.g. `layouts\rural.lua` as region "rural" whose chains join the other
  regions' nodes by name. It must build and undo WITHOUT touching what stands: its own root folder under
  `Map.Roads`, its own marked block in `Shared/RoadNetwork`, its own map markers.
- New builders `68_rural_places.lua` (dry / apply / undo / check; places, fields, fences, groves) and, only if the
  existing ones cannot do it, `68_rural_roads.lua`.
- You MAY edit `75_map.lua` and `90_check.lua` if a new region needs a line there (copy to `MX\pre\X\` first; keep
  every standing region's output byte for byte: prove it offline). You may NOT edit `layouts\main.lua`,
  `west.lua`, `east.lua`, `south.lua`, `sky.lua`, `57_fill.lua`, `40_roads.lua`, `60_world.lua`, `45_signals.lua`,
  `50_sidewalks.lua` (other agents hold some of them): what you need from them, write in the report.
- `tools\x_*.py` / `tools\x_*.luau` for your offline checks.

## Keep clear of (read the layouts for the exact boxes)
Every city's and town's street grid and ring road (two other agents are reworking Neon Harbor and Jackpot City
inside their rings / the Strip's box: stay outside), the stunt bays, roadside stops and road stunt pieces (their
aprons and 150 studs each side along the highway), the train line x -560 (z -1,500 .. 950), the old map, Halo City
inside its beltway, the banks' and stores' lots, every quest person's spot and gate (`Shared/Missions/Places`).
A side road may END at a roadside stop's apron or a town's street: say how the joint is made level.

## Checks you run offline and report with real counts
Layout loads in lune; no two chains cross except at a declared junction; no chain within its half width + 6 of a
standing road it does not join; grades; the 700-stud coverage (before and after, as a picture and a number, from
the land shape in the layouts' terrain data and the standing roads); every place's footprint clear of every road;
part and light counts in all and for the densest 1,024 circle. In Studio (for the planning session to run): your
builders' "dry" numbers must match your report; "check" mode rays for roads level with what they join, nothing in
a lane, no terrain over a deck, every fence and prop tagged crashable.
