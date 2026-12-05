# Contract P: BUILDINGS FROM THE USER'S TWO REFERENCE MAPS, AS A LIGHT CATALOGUE

You survey two Roblox place files that are open in Roblox Studio, pick building EXTERIORS out of them, strip them and
export them as model files with a catalogue. You do not build anything in the game itself.

## What the user asked (2026-11-21, word for word)
"see south philly urban roleplay map ,use buildings layouts from this"; "new hampshire build open also has good
builds -> make sure its overall in same style - new hampshire game though is so laggy i think its because of the many
trees, also cities are so far apart"; and, an hour later: "did you look at urban role play and new hampshire to
import assets from there into this game in similar structure to the urban role play map in specific and the city
style of new hampshire?". Earlier the same day, of buildings drawn from plain parts: "the textures are completely
messed up", and: "make sure you dont add potential harmful scripts".
So: the game's new cities get buildings taken from these two maps, arranged the way the urban-roleplay map arranges
its blocks, in New Hampshire's style. The game is an arcade DRIVING game for low-end phones: a building is a solid
exterior a car drives past, into and over. Interiors, furniture and scripts are dead weight.

## The two files (Studio windows; use ONLY these two; never the main game's window or any other)
Tools: the `robloxstudio` MCP (`mcp__robloxstudio__get_connected_instances`, `execute_luau`, `export_rbxm`,
`capture_screenshot`; load them with ToolSearch). Find the two by name with `get_connected_instances`:
- "South Philly Roblox Urban Roleplay City Map.rbxl" (303,583 parts, 226,642 decals / textures, 6,253 scripts;
  `workspace.Map` holds 4,238 children: rows of attached houses of about 691 parts each with full interiors, a
  hospital, a gas station, shops, prop cars);
- "New Hampshire.rbxl" (473,724 parts; `workspace["New Hampshire"]` with folders `Map Props` 225,015 parts, `Stream`
  146,481, `Environment` 66,036, `Building` 18,844 (one house design, 1SG_House1, 26 times), 33,110 tree models).
**Rules in those windows:** they are the user's reference copies: change nothing that stays. To export a stripped
model, clone it into that file's ServerStorage under a name starting `MXExport_`, strip the clone, export it, then
destroy the clone. Never save either file. Never run their scripts. Keep each `execute_luau` call short (under ~20 s;
long loops: yield and poll a `_G` table), and never dump big outputs (print counts and short lists).
Never insert anything into either file; never touch `instance:xs7-ckp` (the main game) or any window not named above.

## What to deliver
A folder `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[update 2 tree\map-expansion\kit_intake\refs\`
with one `.rbxm` per building (ASCII names: `philly_<kind>_<nn>.rbxm`, `nh_<kind>_<nn>.rbxm`) and `catalogue.json`:
per building: file, source map, where it stood (x, z), kind (rowhouse / corner store / shop / apartment block / gas
station / civic / house / town commercial / other), width along its front, depth, height, part count after
stripping, mesh-part count, decal / texture count, which local side is its FRONT (the street side: say how you
found it: doors, the neighbouring road), whether it is one of a row that shares side walls (and then its bare side
walls: which), and one line on its look. Also `layout_notes.md`: HOW SOUTH PHILLY ARRANGES A BLOCK, in numbers a
builder can follow: block length and depth, how many attached houses a row, the gap or none between them, setbacks
from the kerb, sidewalk widths, where corner stores sit, alleys, street widths, how commercial streets differ from
residential ones, what stands in a block's middle; and the same in brief for a New Hampshire street. And two or
three screenshots of typical blocks in each file (`refs\shots\`), for the planning session to look at.
- **Targets:** 12 to 18 buildings from South Philly (at least: 5 different attached rowhouse fronts, 2 corner
  stores, 2 other shops, the gas station if it can be stripped to under 400 parts, 1 apartment or civic block) and
  8 to 12 from New Hampshire (search `Map Props`, `Stream` and `Environment` for buildings, not only `Building`:
  town commercial blocks, a church or town hall, a diner or shop, houses other than 1SG_House1 if there are any).
- **Stripping (in the clone, before export):** every script of any kind destroyed (and counted; flag any that look
  like backdoors: `require` of an asset id, `getfenv`, `loadstring`, HttpService, obfuscated strings); everything
  inside that a car outside never sees: furniture, appliances, interior walls and floors above the ground floor
  where they cannot be seen through windows, lights, sounds, seats, click detectors, prompts, tools, humanoids,
  spawn locations, particle emitters, welds and motors; decals and textures KEPT on exterior parts (they are the
  look) and removed from parts you delete; parts anchored, CanTouch off, shadows off on parts under 10 studs.
  **A stripped building must come out at 400 parts or fewer; aim for 80 to 250.** One that cannot is left out (list
  it and why). Unions and meshes stay as they are.
- Set each exported model's pivot at its footprint's centre on the ground, looking out of its FRONT, and attributes
  `Width`, `Depth`, `Height`, `Kind`, `Source`.

## Report: `reports\P.md`
"STATE" first (kept true as you go: a usage limit may cut you off; whatever is exported by then must be listed in
`catalogue.json`), then: what you took and left and why, script findings in each file (counts, anything suspicious,
with names), the heaviest things you met that the game must never take, and what a builder needs to know to lay
South-Philly-style blocks from the catalogue.

Files you own: everything under `kit_intake\refs\`, and `reports\P.md`. Touch nothing else on disk; no git; no
agents of your own. Write files with your file tool, never a shell heredoc.
