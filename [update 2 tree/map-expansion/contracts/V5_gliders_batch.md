# V5: GLIDERS, the film re-cut, the HUD, the admin panel: THE DESIGN (2026-11-28)

Game: "Tesla Roadster Chase" (folder `Roadster Escape`). Coordinator: the skydive3 session (Fable). You are the DESIGNER
(phase 1): you read the code, you write ONE specification that four builders can work from in parallel without ever
touching the same file, and ONE plan picture for the user. You write NO game code and touch NO Studio / MCP tool.

Read first: the three top bullets of the PUBLISH STATE list in `CLAUDE.md` (RING RUN, SKYDIVE 4, SKYDIVE 3), then
`[update 2 tree\map-expansion\reports\A2_design.md` (the form of a design the builders could use), `contracts\A2b_ring_run_build.md`,
`reports\A2b_S.md`, `A2b_C.md`, `V4_S.md`, `V4_C.md`. The code is `src\` (= the place, 329 scripts).

## 1. The user's words (after playing SKYDIVE 4 and RING RUN), verbatim

MESSAGE 1: "admin panel make it so i can adjust size and scroll too on it, and adjust positioning of where i can place
each panel order. for ring run animation remove 1st shot 2st shot is fine, remove third shot. have better sfx for shots
after and bounce house, make sure it flows. add more sfx like wind when skydiving DEFINITELY make sure mobile ui is
scaled properly -> then ipad, and make sure console has support too. Make it so wasd dont need those instructions the
altitutde and ring count can be centered bottom of screen -> Fly though rings should be 20 for final area. Players you
should indicate keybind or of course mobile button to open and close the glider. There should be no restrictions for
this. After Tint add A glider section with different styled gliders -> add a special one you get when completing admin
abuse. Make it so players when they purchase their first glider they can complete the glider test. If they try to and
dont have a glider it should prompt them and tell them with some text indication that they need a glider to complete
task. And an error message is all should do. When a player is in this admin abuse they should all automatically get
given a glider the basic one if they are part of the admin abuse so add a check -> if no glider, then give 1st glider.
If beat entire thing , give admin glider. When player jumps out of car they should be able to sky dive + glider
ANYWHERE.When player gets all the rings indicate by prompting that they need to "LAND IN TARGET" as final way toget the
item. If they miss keep it as is where they teleport back and can start again. Skydive billboard gui is poorly placed
its like stuck under map/parts. Sutting in the > arrow shouldnt prompt a parachute buy. Also make it so if you run into
the bouncey castlye with car the castle makes a bouce sound and the car boosts up into the air a lot. add the exsisting
putting on skydiving gear as part of the admin abuse scene too. There should be a shot between putting on gear and
getting into car -> then going > this applies to quest right now but also admin abuse cutscene when you change it"

MESSAGE 2: "the quest should have 20 rings instead of 23 you need to get"

## 2. The coordinator's readings and decisions (design TO these; where the code makes one impossible, say so and give the nearest thing)

The player-facing word is GLIDER from now on (the canopy / parachute). Internal ids, saved fields and remote names keep
their names unless a new one is needed.

**G. Gliders, the shop, owning one**
1. A new cosmetic category `Glider` (rows in `Shared/Config` `Config.Cosmetics.Glider`, the game's rarity / price ladder),
   a player's item, not a car attribute. STYLES ARE LOOKS ONLY (no stat). Propose 6 to 8 that differ in SHAPE as well as
   colour (the 9-cell ram-air canopy of today = the basic one, "Classic"; e.g. a round dome, a delta hang-glider wing, a
   paraglider arc, a striped / chequered / neon / animated one), each built from the fewest parts, no shadows, no
   lights, CanCollide / CanTouch / CanQuery off. Plus ONE event glider "Admin Glider" (the Admin Wing / Admin Gold family
   look: gold, the admin shield), `rarity = "Event"`, shown only to owners, given by RING RUN.
2. The basic glider costs what the parachute cost ($25,000, `SkydiveConfig.Shop.Price`). A player who already owns the
   parachute owns Classic (a migration on profile load; nothing is taken from anyone).
3. The shop (`Client/UI/Garage.lua` `TABS`): a new tab GLIDER right after TINT, kind "grid", bought and equipped like any
   cosmetic through the shop's existing purchase path (cash; whether crates / Robux carry gliders: NO for now). The
   showroom view shows the previewed glider open (your proposal: where and how, cheap). Tab icon and card pictures: the
   user's rule is Astra-generated art in the format of the ones there (`ProgressConfig.Icons`, `UI/CardArt`), uploaded
   only on their go. So: the rows carry image ids that are 0 today; with 0 the tab shows an icon the game already has
   and a card shows the glider's own colours as a swatch (as PAINT / TINT cards are swatches). Never a "soon" card.
   Write the art list (file names, what each shows, the prompt for each) for the coordinator to generate.
4. "Has a glider" = owns at least one row (`SkydiveService.owns`). The equipped one is drawn in every dive (the canopy
   of `Shared/SkydiveView` becomes one of the styles: ONE module builds any style for the dive, the film and the shop).
5. NO SALE OUTSIDE THE SHOP. JETT's parachute card and its sale talk go; a launch pad never offers a buy (today a car
   stopped on a pad without a parachute gets the card: the user's "Sutting in the > arrow shouldnt prompt a parachute
   buy" = sitting on the pad's white arrow). Trying LEAP OF FAITH (ACCEPT at JETT, or stopping on a pad) without a
   glider = ONE short text through the game's own notice ("YOU NEED A GLIDER" + where: the shop's GLIDER tab, as an icon
   if the notice can carry one) and nothing else. With the first glider bought the quest can be accepted as today.
6. RING RUN: a player entering the event with no glider is GIVEN Classic for good (saved; a small pop says so), not
   lent (`SkydiveService:lend` and its callers go, or stay unused: your call, say which).

**R. Rings, the event's end**
7. LEAP OF FAITH needs 20 rings (`SkydiveConfig.Mission.Need = 20`, a plain number; JETT's lines say twenty: the
   builder `66b_quests_skydive.lua`).
8. RING RUN's goal is 20 rings (`SkyConfig.goal()` = 20; the bar reads `n / 20`): the coordinator's reading of "Fly
   though rings should be 20 for final area". The ten marks stay at every tenth (every 2 rings), the first nine paid as
   today. THE LAST ONE IS NOT PAID AT 20 RINGS ANY MORE: at 20 the player is told "LAND IN TARGET" (a big prompt, then a
   standing marker to the islet's bull's-eye) and the item is given when a dive lands on the islet (the target) with 20
   or more counted. A miss = today's put-back and DIVE AGAIN; the count is kept. A dive under way when the event's time
   ends may finish and its target landing still pays. The item = THE ADMIN GLIDER, and the SKY RING rims stay with it
   (both given at that landing; say where one row drops the rims).
9. The quest shows the same "LAND IN TARGET" prompt when its 20th ring is passed.

**D. The dive**
10. THE GLIDER OPENS AND CLOSES AT ANY HEIGHT, ANY TIME: `Canopy.OpenMaxY` and `CutMinY` go (client, `Skydive.canOpen`,
    the server's refusals, the padlock); the cooldown becomes a 0.35 s debounce. It still opens by itself at
    `AutoOpenY` for a diver who never touched the switch below it; a diver who CLOSED it by hand is left alone (your
    rule for a free-fall touch-down: say it). The judge's time-out must let the slowest honest glide from 10,000 land.
11. The control is shown: ONE glider button that always carries the device's own control: a keycap (Space), the
    gamepad's button glyph (A), or on touch a round button clear of the thumbstick and Roblox's jump button; its picture
    says what a press does (open / close). No words needed beyond that.
12. THE HUD: the controls' cross (W A S D / stick glyph / touch hint) is removed on every device. Altitude and ring
    count become one compact readout centred at the bottom of the screen. Everything of the dive, the film's buttons
    (SKY DIVE, SKIP), DIVE AGAIN, the event's bar and results card, the LAND IN TARGET prompt and the new notice are laid
    out for REAL device sizes with their safe insets, in this order of care: phones (667 x 375, 844 x 390, 932 x 430, a
    small Android 640 x 360), tablets (1024 x 768, 1366 x 1024), then console (1920 x 1080 seen from a sofa: larger
    type, title-safe margins, every action on a gamepad button with its glyph shown, nothing that needs a pointer).
    Proportional to the game's HUD buttons on every device (one ratio). Give the numbers per device class in the spec.
13. MORE SOUND IN THE DIVE: a wind loop that follows the speed (loud and high in a dive, softer in a flare, a canvas
    flutter under the glider), the glider's opening "whump" and its close, a ring pass by kind, the white-out through
    the cloud band, the touch-down, the LAND IN TARGET sting. Sounds are named rows in ONE table (`SkydiveConfig.Sfx`:
    name -> { id, volume, pitch, loop, start }); the coordinator finds and measures the ids (give the list of names and
    what each must sound like, how long, loop or not). A row with id 0 plays nothing and nothing breaks.
14. SKYDIVE + GLIDER ANYWHERE: the game's own EXIT pressed by a driver whose car is in the air (your number for "in the
    air": clear space under it by a ray) with a glider owned = a FREE DIVE from there, anywhere on the map: the dive's
    rig, camera and glider as in a course dive; no rings, no course, no `Area` box (the world's bounds), no film, the
    vest on; it lands wherever it touches down (ground, roofs: the body stands up there; water: whatever the game does
    with a body in the sea today); the car does what a car left in the air does today. The refusals that are STATES
    stay (a chase, a race, an arrest, a passenger, a film, the tutorial); the old `JumpZone` box at Cloud Nine works as
    today. NEVER the far ReplicationFocus on a flying body; `SpawnGuardController`'s exemption covers it (attribute
    `Skydive`). Say what the server judges in a free dive (speed plausibility only) and what a player without a glider
    gets (today's EXIT, unchanged).

**B. The bouncer, the pads' boards**
15. A car driven into the bouncy castle: a bounce sound at the castle, the castle squashes (each client, the film's
    own squash), and the car is thrown UP A LOT, back over the runway (not into the sea): the game's launch-plate way
    (the driver's client forces its own car: how `RaceLaunch` zones do it, `82_jump_fixes.lua` lays them), numbers so it
    is clearly the biggest bounce in the game (the car's gravity is 90: say the apex and the air time) AND THE LANDING
    DOES NOT WRECK THE CAR (a touch-down over 60 studs/s into a surface wrecks today: find the rule and give the bounce a
    safe landing). The film's own bounce is unchanged. Pad 1 in front of the castle still works.
16. The pads' SKYDIVE boards (`81_skydive_launch.lua`: a studs-sized BillboardGui 15 over each pad's base) sit inside
    the castle / the map's parts: give each a place clear of everything (numbers from the builder and the config; pad 1
    is 15 studs from an 18-high castle) and say whether it draws over parts (AlwaysOnTop). Check JETT's and the kiosk's
    boards the same way and list what you could not check without the place.

**F. The films** (`Shared/SkydiveIntro`, `SkydiveIntroClips`, `Controllers/SkydiveIntroController`)
17. The event cut: shot E1 (the admin's call on the car's screen) and E3 (the hairpin) go; E2 (the convoy up the sky
    road) stays as it is; E4 stays unless it no longer joins. Then THE GEAR-ON close-ups (the "full" cut's lifejacket
    shots, as they are or tightened), then A NEW SHOT between gear-on and the run: the player's copy gets into their car
    (walks to the door, the door opens the way that car's doors open, sits, the door shuts, the engine starts), then the
    run, the bounce, the sky, the hold. The quest's "full" cut gets the same new shot in the same place. One event with
    cause and effect; the subject in frame and big enough; NO pose jump across any cut (forward kinematics at each cut).
18. BETTER SOUND for every shot from E2 on and above all the bounce: named rows in the same `SkydiveConfig.Sfx` table
    (the vest's rustle and strap click, the door, the engine start and the run's rev, tyres, the castle's deep rubbery
    "boing" + the air out of it, the whoosh up, wind in the sky, the hold's sting). Say per shot what plays when
    (seconds), and how each shot's sound hands over to the next so it FLOWS (no cut-off tails, no silence).

**A. The admin panel** (`Client/UI/AdminAbusePanel.lua`: one section card per `Config.Panel` row, draggable today)
19. (a) its SIZE can be changed by the admin (a corner grip: your proposal for what it changes: the whole panel's scale,
    and the visible height with the rows scrolling); (b) it SCROLLS (wheel, touch, a visible bar); (c) THE ORDER OF ITS
    SECTIONS can be changed by the admin (a grip on each section's header, dragged up or down; arrows where there is no
    pointer). Position, size and order are kept between sessions (your proposal for where they are saved, checked on the
    server, the admin only). Nothing of the commands changes.

## 3. Standing rules (the user's)

- Minimal text, icons and numbers. A stroke is a darker shade of its fill on the fill's edge
  (`BorderStrokePosition.Center`); depth on cards; buttons in the redesigned SKY DIVE button's family
  (`SkydiveIntroController` `buildScreen`). Nothing shown to players is a placeholder, a "soon" card or an internal error
  text (the glider notice is a deliberate player-facing hint). The money HUD never moves. Outside a film the camera is
  never turned by code. New content is modular: shared modules + config rows.
- Optimised for every device: fewest parts, pooled, no small shadows, no per-frame allocation in the dive.
- The two older events (MONEY RUN, the CIA run) and every non-skydive flow must not change by a hair.
- No new remote if a new word on an existing one does it.
- No upload, no Toolbox model without the coordinator; say what you would want.

## 4. What you deliver

1. `[update 2 tree\map-expansion\reports\V5_design.md`: the specification. For EVERY numbered point above: the decision,
   the numbers, the files and functions it touches (found by name in today's `src\`), the interface (saved fields,
   player / state attributes, words on remotes, config names: one table, section "Interface"), and what is yours and not
   the coordinator's marked [MINE]. Then THE SPLIT into four builder jobs with DISJOINT files (proposal: S = server,
   shared rules, data, the two map builders `81_skydive_launch.lua` / `66b_quests_skydive.lua`; D = the dive's client,
   `Shared/Gliders` (the one style builder), `SkydiveHud`, the bouncer's client, the sounds' player; F = the films; U =
   the shop tab, the admin panel, the event bar / results, notices). A file two jobs need: one owner, the other gets the
   API written out. Per job: the checks it must write and run under Lune 0.10.5
   (`C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`; today's sims: `tools\v4_skydive_sim.luau`,
   `tools\a2_sky_sim.luau`, `fixes\stage_skydive4\checks\`, `fixes\stage_a2\checks\`), and which of today's checks will
   change their expected numbers (need 20, goal 20, no ceiling).
2. `reports\V5_plan.png` (one picture, python + PIL, about 2400 px wide, readable on a phone when zoomed): the gliders
   side by side in their colours with names and prices; the shop's GLIDER tab; the dive's HUD on a phone, a tablet and a
   TV (true proportions, safe insets marked); the glider button's states per device; the LAND IN TARGET prompt; the
   admin panel with its grips; both films as shot strips with their seconds; the bouncer's arc with its numbers.
3. `reports\V5_sounds.md`: the sound list (name, what it is, length, loop or not, where it plays).
4. `reports\V5_art.md`: the art list for the shop (tab icon, one card per glider).
5. At most five questions for the user, only where a different answer changes what is built.
Your final message: the paths, the five most consequential decisions, and anything in the readings above that the code
contradicts.
