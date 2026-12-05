# S1: the stores become real shops: take things off the shelves, a guard with a torch, no lasers

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (MX = `[update 2 tree\map-expansion\`).
You write FILES ONLY. You never touch Roblox Studio, never edit `src\` or the builders in
`backups\2026-11-20-garage-bank\` (stage copies), never read `CLAUDE.md` whole (1.9 MB: grep it). Common rules:
`MX\contracts\_COMMON_2026-11-22.md` (read it first). If a message reaches you mid-run, re-read THIS file: any change
to your brief is written here too, and this file wins.

## The user's words (2026-11-23, after playing the Downtown store)
"as for the store itself, make them like actual stores, no need for lazers, and then the ceilings are too low anyways
for them making it so hard. Make it so that players caln pick things off shelves up to x amount of items, theres a
security guard walking around with a light in hand, if he sees you with a stolen item he chases you, picks you up like
a police man and then makes you return the items. make it so that if you collect up to all the items you get 50% more
of whatever we set, and then lss then that starts at like howmver % that is up to the amoujnt. so lets say its 8 items,
then its 1/8th per each item"

Earlier, still in force (their numbers): a store = 2:00 of getaway, $5,000, every 10 minutes ("lets do 2 min for
stores, every 10 min for 5k"); "add several stores/banks that players can rob ... and then run a way for x amount of
time". Banks are NOT part of this job: their lasers, vaults and clerks stay exactly as they are.

## What exists (read these)
- `src\Shared\BankHeist.lua` (70 KB: `Rules`, `Store` (room 26 x 21.5, ceiling 10: the "too low"), `Store.Courses`
  (the lasers), `Store.Floors`, `Places`: 9 rows of kind "store": downtown1, jackpot1, jackpot2, coral1, neon1, neon2,
  summit1, summit2, cloud1), `src\Server\Services\BankHeistService.lua`, `src\Client\Controllers\
  BankHeistController.lua`, `BankClerkController.lua`, `src\Shared\BankClerk.lua` (how a dressed R15 person is made by
  code from free Roblox-made items), `src\Shared\Missions\Config.lua` (the block `ROBBERY PLACES`: one quest row
  `bankjob_<id>` per place), `src\Server\Services\ArrestService.lua` + the client's arrest pose controller (how a
  police officer runs to you, pulls you out and cuffs you: the look the user means by "like a police man").
- Builders: `backups\2026-11-20-garage-bank\build_stores.lua`, `store_floors.lua`, `build_garage_bank.lua` (mode
  "lib" = shared helpers), checks in `backups\2026-11-20-garage-bank\tools\` (`store_check.lua`, `heist_check.lua`,
  `alarm_check.lua`, `service_check.lua`, `same_check.lua`), reports `reports\v9-stores.md`, `reports\v10.md` (each
  store's lot: a 31 x 27..38 store stands on a 63..89-wide lot, most of it bare: THE STORES CAN GROW).
- The city kit `MX\78_citykit.lua` (`Kit.build`, its shop-front pieces: 15 tall, doors 7.5; report `MX\reports\H1.md`).
- Memory notes worth reading in `C:\Users\physt\.claude\projects\C--Users-physt\memory\`:
  `roblox-fast-npc-no-physics.md`, `roblox-npc-waypoint-stop-start.md`, `roblox-dressed-r15-cast-facecontrols.md`,
  `minimal-text-visual-ui.md`, `ui-rules-every-roblox-game.md`, `optimize-builds-and-npc-scripts.md`,
  `new-content-not-one-to-one.md`, `progression-models-must-be-adversarial.md`.

## What to design and build (all 9 stores)
Decisions below marked (P) are the planning session's readings or defaults, not the user's words: keep them unless you
find a reason not to, and say so. Every number you pick is yours: label it.

1. **A real shop.** No lasers, no cage round one item. A bigger room on the lot the store already has (keep each
   row's `id`, `kind`, `name`, `mark`, `readyAttr`, `mission`, front direction and street side; the frame may move
   within the lot if `mark` and the door stay on the same sidewalk). **Ceiling: at least 16 clear** (P; today 10; a
   player is 5.3 tall). A shop front with windows you can see in through, a door, a counter with a till, aisles of
   shelves with goods of that shop's trade, each store its OWN floor plan and stock (never nine copies).
2. **Items on shelves.** N takeable items per store (P: 8, the user's example; a row may carry its own N of 6 .. 10).
   A player takes one by the interaction the bank's item uses today (find it in `BankHeistController`; it must work on
   touch, gamepad and mouse; a prompt in Roblox's own style, no instructions as text). Each player has their OWN
   shelves (one player never empties a store for another; each place already has its own clock per player). What a
   player has taken is shown as a readout (an icon + "3 / 8", in the HUD slot the robbery's readouts use today) and
   on their body (P: a bag that fills; cheap).
3. **The guard.** One per store, a dressed R15 person (free Roblox-made items, built by code like the clerks),
   walking a patrol round the aisles with a torch in his hand (a visible cone of light: it is also how a player reads
   where he is looking). **He reacts only to a player carrying at least one taken item.** Sight = a cone from his head
   (angle, range: yours) with a clear line: shelves tall enough and walls block it. A short moment of noticing (an
   exclamation over his head) before the chase, so a glimpse is not a catch. The chase: he runs after the player he
   saw; he gives up when he has lost sight for a few seconds or the player is out of the shop (P: he does not leave
   the shop's porch), then walks back to his route. **The catch: within reach he grabs the player, picks them up and
   carries them (P: over his shoulder; the player cannot move; the arrest's look reused where it fits), every item
   that player took goes back to its place on the shelf, and he puts the player down outside the door.** No fine, no
   wait: the player may try again at once (the bank's rule; the user: "Keep retry at once").
   - Server authority: the guard's place, state and what he sees are the server's (as data: an anchored / unbuilt
     walker stepped at ~10 Hz ONLY while a player is within range of that store; no Humanoid pathfinding, no physics);
     clients draw and animate him a little behind (the fast-NPC note). Sight is computed from the floor's own block
     data (shelves, walls), not from parts the client could move.
   - Several players: he chases the nearest carrier he can see; a catch returns only that player's items.
   - It must be FAIR and TENSE (P): a careful player can take all N unseen (prove it with a scripted thief on your
     floor data: time it, 45 .. 100 s is the aim); a careless one is caught; a player who is seen can still make the
     door with what they hold if they are near it.
4. **Leaving with at least one item starts the getaway exactly as today** (P: the user did not name it): the alarm,
   the police chase, `Rules.store.Escape` 120 s, the title, the 10-minute wait (`Cooldown`) per store per player,
   caught by the POLICE = failed as today. While a store is on its wait for a player, its shelves cannot be taken from
   (show it the way the item's wait is shown today).
5. **Pay (the user's rule):** all N items = 150 % of `Rules.store.Reward` (today $5,000, so $7,500); fewer = the same
   share per item (N = 8: one eighth of $7,500 each; 3 items = $2,812.50: round to whole dollars, say how). As data:
   `Rules.store.FullBonus = 1.5` and the store's N; the pay path stays the quest's (`bankjob_<id>`), server-side, with
   no new remote that can pay. Model it adversarially (the progression note): dollars an hour for a player cycling the
   nine stores against a NORMAL chase's rate; say the number.
6. **Refused by the server:** a take from further than reach, from outside the shop, twice for one item, faster than
   a human can (a floor on the time between takes), during the wait, during another quest, while carried.
7. **Nothing new is saved.** Never rename a saved field, a quest id, `STORE_NAME`. Carried items are session state:
   gone on leaving the game, dying, being caught.
8. **Budget (low-end phones; within 1,024 studs the whole map allows 12,500 parts / 165 lights and Neon Harbor and
   Coral Key already stand at about 12,400 .. 12,500):** a store today is 35 .. 42 parts, 3 lights. Aim for at most
   150 parts and 4 lights a store, at most +90 parts net at coral1, neon1, neon2 (stock = a few textured or coloured
   blocks per shelf, not a part per tin). The N takeable items and the guard are drawn by each client only while it is
   near (no server parts). Small parts: no shadows, CanTouch off, CanCollide off unless a body must stop. No Neon
   material. Lights never leak outside (the builder's `downLamp` rule; a light without shadows shines through walls:
   the torch's cone must be cut to the room or short).
9. **Banks untouched:** prove `same_check` style that a bank built by the changed files is identical, and that
   `BankHeist`'s bank rows and rules read as before.
10. Another job (M2) is changing the stores' map marks at the same time and reads `Places` rows through the module.

## PHASE 1: THE PLAN PICTURE, THEN STOP
Deliver, then end your run with a final message (you will be resumed with the user's answer):
- **`MX\reports\S1_plan.png`**: (a) three different stores' floor plans to scale on their lots (today's footprint
  outlined in grey): shelves, the N item spots, counter, door, windows, the guard's route with his sight cone to scale
  at two moments, the unseen route a careful thief takes; (b) a side view with the ceiling against a player and the
  guard; (c) the guard as he will look (front view, torch in hand); (d) the catch as a strip of five small frames (seen,
  chased, picked up, items back on the shelf, put down at the door); (e) the pay table for N = 8.
- **`MX\reports\S1_design.md`** (short): the rules with every number, the nine stores' trades / N / stock in one
  table, the files you will add and change, what is removed, and **what you need measured in Studio** (the planning
  session measures and writes the answers at the end of this contract).
Do not write the builder or the scripts in phase 1.

## PHASE 2 (after the go)
- Stage: `MX\fixes\stage_stores2\src\...` (+ `pre\src\...` re-copied from `src` right before you finish,
  `push_rows.lua`: pattern `MX\fixes\stage_activities2\`), the changed builders as copies in
  `MX\fixes\stage_stores2\build\` (same file names; modes dry / preview / apply / undo kept; "undo" still puts back
  what "apply" took; say the exact run order for the nine stores).
- Checks with Lune on stand-ins (the real staged modules): the guard's sight (seen in the open, unseen behind a tall
  shelf, unseen without an item), his patrol covers every aisle, the scripted careful thief takes all N unseen in
  every store, a careless one is caught and gets every item back on its shelf, the pay table for every count, every
  refusal in point 6, the getaway and the wait as before, banks as before; every staged file compiles.
- `MX\reports\S1.md`: what changed by file:line, the rules and numbers (whose each is), check counts, what only a
  play test shows, the run order in Studio, undo.
- Final message: five to ten lines.

## MEASURED IN STUDIO 2026-11-23 23:5xZ (the planning session; answers to S1_design.md section 7)
Raw output: `MX
eports\S1_measured_in_studio.txt` (per store: its frame, parts / lights within 1,024, what stands in
the asked box, the ground at 9 points; every kit piece with "window" in its name).
1. **Lots: every asked box is FREE** (u +-25, jackpot2 +-33; d -1 .. 43 / 47 / 50; up to 20) but for the sidewalk slab
   under the front and, at summit1, one kerb pine `Map.MXLand.PalmsEW.Pine2` near the box's street-side left corner
   (about u -26, d -5: outside the shop; the builder may move it to `MXRemoved` as the banks did if it meets the
   front). No yard, lamp, neighbour or eave inside any box. **cloud1's box is free too** (it stands on
   `Map.MXLand.SkyRock.Slab`, top 1.30 under the frame's floor level). Ground under each frame's floor level: -1.10
   everywhere (terrain; flat at all 9 points), summit1 / summit2 -1.32 (snow), cloud1 -1.30 (the slab). Frames'
   look vectors (the frame's -Z = into the shop): downtown1 +X, jackpot1 +Z, jackpot2 -Z, coral1 +Z, neon1 -Z,
   neon2 +X, summit1 +X, summit2 +X, cloud1 -X.
2. **Parts / lights within 1,024 of each store today:** downtown1 **13,095 / 185 (ALREADY OVER the 12,500 / 165 caps:
   Downtown is the old map)**, jackpot1 7,882 / 104, jackpot2 5,225 / 89, coral1 10,840 / 119, neon1 9,477 / 144,
   neon2 7,926 / 82, summit1 6,216 / 89, summit2 9,733 / 76, cloud1 8,556 / 89. A store today: 35 .. 49 parts, 3
   lights. **So: downtown1 gets NO extra light (3 as today) and as few extra parts as the floor allows (aim +30 at
   most); the "+90" rule for coral1 / neon1 / neon2 is not binding (aim for your 60 .. 85 a store anyway).**
3. **The kit's 15-wide ground window pieces** (`ServerStorage.MapProps.Buildings.Prefab`, Models 15 tall x 15 wide,
   pivot at the bottom middle of the outer face's edge: see the raw file): `Bldg_C_Bot_15_Window_a` = 4 MeshParts:
   `_wall` 1.0 x 12.5 x 15 (Concrete, the whole wall under the top trim: SOLID, behind the glass), `_trim` 0.75 x
   11.25 x 11.25 centred 1.87 under the box's middle, `_topTrim` 1.4 x 2.5 x 15 at the top, `_glass` 0.03 x 11.08 x
   10.88 (Plastic, OPAQUE, colour 155, 239, 255, centred 1.88 under the middle). `Bldg_B_Bot_15_Window_a`: `_glass`
   8.86 tall x 12.66 wide centred 0.90 under the middle, `_trim` 9.38 x 13.13. A: glass 6.68 x 10.23 + `_windowPanes`;
   D: 5.26 x 11.25 + panes. **None is see-through and each has a solid wall mesh behind its glass (whether that mesh
   has an opening cannot be told without looking): to see in, the builder leaves `_wall` and `_glass` out of its clone
   (or hides them) and lays its own wall pieces round the opening plus one Glass part of the glass's size (Transparency
   about 0.5, CanCollide on).** The planning session will look at the first built front in Studio and send a still.
4. On foot: `StarterPlayer.CharacterWalkSpeed` 16, `CharacterUseJumpPower` true, `CharacterJumpPower` 50 (= 6.37 studs
   of jump). Nothing in `src` changes them but the arrest (`ArrestService`). The camera beside a 7.5 shelf: not
   measured (a play test's).
5. The guard's cap: not searched. Use only items the game already loads (the lists in `Shared/BankClerk` /
   `Shared/IntroCast` are free Roblox-made ones); if none is a cap, a dark hair or no hat: the planning session will
   build him once in Studio for a still before the user sees him in game. Stock clips: use what the pedestrians use.
6. A Beam CAN lie flat (FaceCamera false: its plane follows its attachments' orientation; Width0 0 and Width1 > 0
   make a wedge). Which attachment axis the width runs along was not tested here: keep that choice in one constant
   so the planning session can flip it after the first look. The "!" sound: grep `src` for the sound the police's
   or the missions' alerts use (no new upload).

## CHANGE 2026-11-23 (the user, shown S1_plan.png): USE EXISTING ASSETS, DO NOT BUILD FURNITURE FROM PARTS
The user's words: **"remember to make it use roblox assets in studio or toolbox when you can"**, **"since you tend to
lean towards making everything in scratch"**. They raised nothing else about the plan: PHASE 2 IS A GO with this
change (the planning session's reading of their answer; the rules, numbers and floors of S1_design.md stand).

**So the shops are furnished by CLONING these models, never by parts of your own.** Parts of your own are for the
shell only (floor, walls, roof, the glass, the sign band, a plain riser or plinth under a prop that needs raising).
Shelves, coolers, counters, tills, cases, racks, machines and the guard's torch are clones. If a shop's trade needs a
thing that is not in the list, use the nearest listed prop and write the wanted prop into `S1.md` ("props wanted") for
the planning session to find in the Toolbox: do NOT model it.

The planning session searched the Toolbox, loaded each candidate into `ServerStorage.ToolboxProps.StoreIntake` and
scanned it in Studio: every model below has ZERO scripts (26 others were refused: scripts their page did not mention,
or over 45 parts). All anchored. Sizes are the model's box as stored (X x Y x Z); **which way each one faces is NOT
measured** (seen in a still: `Shelf`'s goods and most tills face the model's -Z; `RegisterMesh` faces +-X): so the
builder keeps ONE table `PROPS = { name = { path, scale, yaw, lift } }` that the planning session can correct after
the first still, and every placement goes through it. Clone with `:Clone()`, `:ScaleTo(scale)`, pivot by the box.
A clone keeps its meshes' own collision off (set `CanCollide = false`, `CanTouch = false`, `CanQuery = false`,
`CastShadow = false` on every part of a clone): what stops a body is ONE invisible box per tall block of the floor's
data (the same blocks the guard's sight uses), as the city kit does.

| Name in `ServerStorage.ToolboxProps.StoreIntake` | Toolbox id | parts | size | lights |
|---|---|---|---|---|
| `Shelf` (ONE MeshPart: a shelf unit WITH coloured goods on four boards: THE WORKHORSE; x1.3 = 7.5 tall; two back to back = a gondola) | 12342086399 | 1 | 4.6 x 5.8 x 2.6 | 0 |
| `MarketRack` (an empty white rack, red shelf edges) | 18286543732 | 10 | 4.1 x 7.0 x 2.3 | 0 |
| `SupermarketShelfB` | 125070801058734 | 9 | 9.0 x 5.8 x 4.5 | 0 |
| `SupermarketShelfC` | 10503321406 | 4 | 10.6 x 6.2 x 5.6 | 0 |
| `SupermarketShelfA` (one small mesh) | 118878688246201 | 1 | 2.7 x 1.3 x 0.6 | 0 |
| `ChipsShelf` (one mesh, stored huge: scale about 0.03) | 14667803368 | 1 | 273.4 x 132.5 x 59.0 | 0 |
| `Desk02` (ONE MeshPart: an L-shaped shop counter with a till and a cup on it: THE COUNTER) | 14248517170 | 1 | 12.5 x 6.2 x 6.4 | 0 |
| `DisplayCase` (a low wooden case under glass: jeweler, pawn, electronics) | 1396478361 | 10 | 12.8 x 4.2 x 4.4 | 0 |
| `RegisterMesh` (ONE MeshPart: a classic till; stored small: about x1.6) | 3559550517 | 1 | 1.7 x 1.4 x 1.7 | 0 |
| `RegisterDigital` | 14220270123 | 2 | 2.2 x 3.4 x 5.0 | 0 |
| `Register1` / `Register3` / `Register4` (part-heavy: avoid) | | 30 / 22 / 33 | about 2 x 2 x 2 | 0 |
| `Flashlight2` (ONE MeshPart + its own light: THE GUARD'S TORCH; the client clones it into his hand; remove or re-range its Light as your light rule needs) | 18325494416 | 1 | 0.5 x 0.5 x 2.2 | 1 |
| `SlotMachineA` (chip exchange; has a Light: remove it) | 5602426567 | 21 | 2.5 x 6.5 x 2.8 | 1 |
| `SlotMachineB` (big; has a Light) | 9876850034 | 28 | 11.0 x 13.0 x 14.1 | 1 |
| `SkiRackA` (ski rental) | 13232079604 | 22 | 15.3 x 7.4 x 12.3 | 0 |
| `CurvedTV` (electronics) | 5631035615 | 6 | 18.7 x 9.7 x 8.2 | 0 |
| already in the place: `ServerStorage.ToolboxProps.CafeCounter` | | 4 | 16.2 x 2.9 x 5.3 | |
| already in the place: `ServerStorage.ToolboxProps.FishCrates` (fish market) | | 1 | 5.3 x 4.3 x 3.9 | |
| already in the place: `ServerStorage.MXKitIntake.MXExport_House.Fridge` (a cooler) | | 5 | 2.3 x 6.0 x 3.3 | |
| already in the place: `ServerStorage.MXKitIntake.MXExport_House.Counter` | | 2 | 2.5 x 3.1 x 6.0 | |

Also from existing assets: **the takeable gold items** are small clones too where a listed prop fits (a `RegisterMesh`,
a `SupermarketShelfA`, the shapes `Controllers/BankHeistController` already draws for today's nine items: reuse those
drawings, they exist); **the guard** is built the way the game's clerks and police are (catalog items the game
already loads), his torch is `Flashlight2`. The part budget of the design note still holds (a shelf unit is 1 part).
Because the furniture's footprints change (a `Shelf` x1.3 is 6.0 wide and 3.4 deep, two back to back 6.8 deep), refit
the three drawn floors to these sizes and run your sim again; say what moved.

## PHASE 2: GO (2026-11-23, the planning session)
- Your two departures stand and were told to the user: the HOLD prompt (24 s / N) and the alarm on LEAVING. Keep the
  walk-up take one flag away, as you offered.
- All nine stores get their fitted floor and their proof by your sim (six are still ideas).
- Downtown: no extra light, as few extra parts as the floor allows (section MEASURED, point 2).
- The front: the kit's window pieces without their `_wall` and `_glass` meshes, your own wall pieces round a real
  Glass pane (MEASURED, point 3).
- Everything the contract's PHASE 2 section asks: stage `fixes\stage_stores2\`, the builders as copies, the Lune
  checks, `reports\S1.md` with the exact run order in Studio and the undo. The planning session pushes, builds one
  store first (downtown1), looks at it, corrects `PROPS` yaws, then builds the rest.
