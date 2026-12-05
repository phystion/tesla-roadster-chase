# Contract V2: the skydive made good (2026-11-23). FILES ONLY: staged scripts + a small builder.

Read `contracts\_COMMON_2026-11-22.md` first (its rules bind you: files only, no Studio). MX = `[update 2
tree\map-expansion\`. Then the skydive as it stands: `contracts\V_parachute_skydive.md`, `reports\V*.md` if
present, and the scripts under `src\`: `Shared\SkydiveConfig.lua`, `Shared\Skydive.lua`,
`Server\Services\SkydiveService.lua`, `Client\Controllers\SkydiveController.lua`, `Client\UI\SkydiveHud.lua`, the
skydive blocks of `Shared\Missions\Config|Places|Cast` (JETT, LEAP OF FAITH; `66b_quests_skydive.lua` wrote them),
`Client\Controllers\RadioController.lua` + `Server\Services\RadioService.lua` + `Client\UI\RadioPanel.lua`,
`Server\Services\CharacterService.lua` (EXIT), `Server\Services\VehicleService.lua` (put-backs, world bounds).

## The user played it today (2026-11-23). Word for word
"overall the skydiving was very poor"; "the skydiving you cant first off tell how to do it, and then you cant move
much if skydiving. music raido should follow. add trail vfx for it, and make it so you can change from diving to
parachute."; "Also the sky diving make it so it teleports you up to a really high spot , and theres like a easier
way to chane. maybe you go up in a plane or something".
(My reading of "an easier way to chane": an easier way to CHANGE between diving and the parachute; and I add: an
easy way to go again. Both are in scope; say in the report that the reading is mine.)

## What to build
1. **A way up that nobody can miss: THE JUMP PLANE.** A plane stands on Cloud Nine's airfield (the runway on
   `Map.MXLand.SkyRock`; JETT's kiosk is there: read `Places` for the spots). Walk or drive to it: a prompt (the
   game's talk / world-prompt pattern: find how other world actions are offered: banks' doors, JETT's talk card;
   no new HUD button that duplicates it) = BOARD. A short fade (the game's own fade: Net "Mission" "fall" out /
   in, as the put-backs use), then you are IN the plane, high above the sky city, flying a slow circle over the
   landing islet: a seated view out of the open door with the drop zone marked far below, and one clear action:
   JUMP. **Height: really high: at least 2,400 studs over the islet** (Cloud Nine's deck is at about y 420 and the
   world's bounds stop at y 960 today: find every rule that reads the bounds' top or a height cap (`RoadNetwork.
   WorldBounds`, the server's position checks, the camera, the minimap, FLY's ceiling, the day / night sky) and
   say what must change so a diver at y 3,000 is legal and nothing else gains height; prefer a skydive-only
   allowance over raising the world's bounds).
   The plane model is `ServerStorage.MXKit.JumpPlane` (a Model the planning session is putting there from a
   vetted Creator Store model, no scripts): write your builder to take it as it is found (its bounding box, its
   longest axis = the fuselage; an attribute `DoorSide` = "left" | "right" if present, else left), standing one
   copy on the airfield and one client-drawn copy for the ride (never a server-physics plane: an anchored model
   moved by each client on a timetable, as the freight train is: read `Shared\Train.lua` for the pattern).
   The old way in (EXIT from the car inside the jump zone) keeps working.
2. **Free movement in the air.** Freefall: real control: tilt forward to dive (faster down, up to about 1.6 x),
   back to flare (slower), left / right to track sideways hard (a 45 degree glide path across the ground is
   reachable), a visible body pose for each (the character's own animation or CFrame pose: read how the dive is
   posed today). Canopy: steer, speed up, brake; a flare at the ground. Numbers in `SkydiveConfig`, the server's
   plausibility rules (`Skydive.plausibleStep`, sinking, strikes) widened to match and proven by the pure rules'
   check so an honest diver is never struck. Phones: the thumbstick steers; a controller: the left stick.
3. **Switch between diving and the parachute at will:** one clear control (a HUD button on touch, a key and a
   pad button shown on it) that opens the canopy and, pressed again, cuts it away back to freefall (a short
   cooldown; never below a safe height: the canopy still opens by itself at `Canopy.AutoOpenY`). This IS a HUD
   button: there is no world action it duplicates.
4. **It must explain itself:** from the moment you sit in the plane to the landing, the screen says what to do
   in the fewest words and icons (the control glyphs for the device in use, as the tutorial overlay and the
   existing SkydiveHud do): JUMP; steer; the canopy switch; the target with its distance and an arrow when it is
   off screen (edge markers: the camera is NEVER moved by code). First dive only: a little more; later dives:
   just the glyphs.
5. **The radio follows you:** whatever the car's radio was playing keeps playing through the ride, the dive and
   the landing (find why it stops when the driver leaves the car and make the skydive an exception; the player's
   own radio volume and power setting respected; no new sound).
6. **Trails:** wind streaks and a trail from the diver in freefall (hands / feet or a body trail, speed lines by
   velocity), a softer ribbon under the canopy, a ring-pass burst; all client-side, cheap (Trail / Beam /
   ParticleEmitter with LockedToPart where a flame-like look is wanted; nothing on the server; off on the lowest
   graphics level if costly).
7. **Go again easily:** at the landing islet a prompt = BOARD AGAIN (the same ride from the top, no drive back);
   the islet's car spawn stays for those who leave.
8. **Rings and score** stay (the rings re-laid along the new, much longer fall: several stacks to pick routes
   through; LEAP OF FAITH's rules and pay unchanged unless its numbers stop making sense with the new height:
   then propose, do not change pay silently).
9. **Buying:** today the parachute is bought once for cash from JETT. Keep the price, but the BOARD prompt must
   never be a dead end: without a parachute its card shows the price and buys-and-boards in one press (the
   existing `SkydiveService:buy` path), with the game's usual not-enough-cash notice. Say in the report that
   making the first ride free is an option for the user.

## Rules
- The project's style: Services / Controllers, NetDefs remotes, server authority (the dive is client-flown and
  server-judged as today), DataService fields never renamed (`profile.skydive` stays), every change marked
  `SKYDIVE 2 2026-11-23`, additive where it can be. No chase can start in a ride or a dive (the hole closed on
  11-22: `ChaseService.startChase`, `setMode`: keep it and extend it to the ride). Leaving or dying mid-ride or
  mid-dive drops it cleanly. Other players see a diver fall and glide (the character replicates) and see the
  plane (each client draws it).
- No Neon material, no new Light, minimal text, no "coming soon", the money HUD never moves.
- The staged files start from today's `src\` (re-copy `pre` right before you finish).

## Proof without Studio
The pure rules (`Shared\Skydive`) and the service on a fake world with the project's existing skydive check
(`checks\skydive_sim.lua` in MX or under `backups\`: find it, extend it): a board, a ride, a jump from the top,
dives steering to the reachable extremes, canopy open / cut away / open, the auto-open, landings on the islet /
the sea / elsewhere, leaving mid-ride, a chase refused throughout, an honest diver at every extreme never struck,
a teleporting or hovering one struck; the buy-and-board path with and without cash. Compile every file.

## Output
`MX\fixes\stage_skydive2\src\...`, `pre\src\...`, `push_rows.lua` (pattern `MX\fixes\stage_activities\`), a small
builder `MX\81_jump_plane.lua` (dry / apply / undo / check: the standing plane and its prompt spot on the
airfield, the BOARD AGAIN spot on the islet, the rings re-laid; everything under `Map.MXLand.Skydive2`; yields;
waypoints), `MX\tools\v2_*`, `MX\reports\V2.md` (what changed by file:line, every number, the bounds question
answered, the checks' real counts, what only a play test shows, run order, undo) and **`MX\reports\V2_flow.png`**
(one picture for the user: the ride and the fall in elevation to scale with the ring stacks and the islet, and
the four screens a player sees: at the plane, in the plane, in freefall, under the canopy, with the controls
shown). Final message, five to ten lines.

## ADDED 2026-11-23, about 25 minutes after the agent started (the planning session writes this file; nobody else does)
The user, word for word: **"add a camera script + animation for the skydiving"**. So, in scope:
10. **A skydive camera** (a camera mode of its own for the ride and the dive, in `Controllers/CameraController`'s
    manner: read how the car's chase camera and the on-foot camera are switched and how a mode is added): in the
    plane a seat view out of the open door; in freefall a follow camera behind and above the diver that looks
    down the fall line, its field of view widening with speed and a light wind shake near terminal speed; a
    pull-back and settle when the canopy opens; a low sweep at the landing. The player can still look round
    (mouse / touch / right stick orbit) in every phase. The project's standing rule is that the camera is never
    turned BY CODE to point at things (targets are shown by screen-edge markers): a follow camera that keeps the
    diver framed is what the user asked for here; it must not swing by itself toward rings or the islet. Returns
    to the game's normal camera on landing, on leaving, on death, with no stuck state (prove the exits).
11. **Animation:** the diver is animated, not a stiff pose: an arched freefall with limbs fluttering by speed,
    leaning into the steer (dive: arms back, head down; flare: spread; track: banked), a tumble on the jump from
    the door, the canopy snap, a hanging seat under the canopy with a swing in turns, legs up for the flare, a
    run-out or roll on landing. **Procedural (joint transforms, as `Shared/DriverPose` + `Controllers/
    DriverPoseController` pose the driver: read them; R15 joints may be Motor6Ds or AnimationConstraints: write
    `.Transform`, which works on both): NO uploaded animation asset** (uploads need the user's go one at a time).
    Other players see it (each client poses the divers it sees from their replicated dive state: say how). A
    drawn canopy (a part-built or mesh-free parachute with lines, coloured, swaying) and, in the plane, the
    seated pose. Cheap: poses only for divers within view distance.
Add both to `reports\V2_flow.png` (the camera's place in each of the four screens) and to the report.

## CHANGED 2026-11-23, about 35 minutes after the agent started: NO JUMP PLANE. THE ROADSTER FLIES YOU UP. (the planning session writes this file; nobody else does)
The user, word for word: **"make it so you fly up in the roadster your roadster super high and then sky dive off
it"** and **"automatically start skydiving off it so dont make player leave car to do it"**.
This REPLACES item 1 (the jump plane), the plane model (`ServerStorage.MXKit.JumpPlane` will not exist), the
"client-drawn plane on a timetable", and `81_jump_plane.lua`'s plane parts. Everything else in this contract
(items 2 .. 11: free movement, the switch, the on-screen guidance, the radio, trails, go again, rings, buying,
the camera, the animation) stands. In its place:
1'. **THE ASCENT IN YOUR OWN ROADSTER.** A marked skydive launch on Cloud Nine's airfield (the runway on
    `Map.MXLand.SkyRock`; one more at the landing islet = "go again": item 7 becomes this second launch): the
    player DRIVES their own car onto it (a deliberate stop on the pad, as nothing may start by itself: the same
    kind of arming the activities are getting: stop on the pad about 1 s, a ring fills). Then the car takes off
    by itself with the player still in the seat: a fast, showy climb (the game's FLY visuals: wings / jets /
    trail as FLY has them; read `Shared/AChassis/Arcade` FLY, `FlyFloor`, `DriveConfig`'s FLY numbers and how a
    quest or a race takes the car over: use the game's own car-control path, client-owned physics with the
    server judging, not a new physics system) **to really high: at least 2,400 studs over the islet**, in about
    10 .. 14 s, the player free to look round and with a light steer but unable to stop it; the height on screen.
    **At the top the dive starts BY ITSELF: the player never presses EXIT.** The game takes the driver out of the
    seat (the existing bail path of `SkydiveService:bail`, called by the service at the apex, with a small
    forward tumble from the car), the car flies on a moment and is taken away as bail does today, and the
    player is in freefall with the controls on screen. The car is back for them at the landing (as today: on the
    islet beside the target) so the next ascent is one short drive to the islet's launch.
    The old ways in keep working: EXIT from the car inside the jump zone (if the player wants), and any car that
    FLIES itself up into a "dive ceiling" over the sky city (say the height) may get the same automatic start
    only if that is a few lines and cannot trigger by accident on a player just flying about: otherwise leave it
    out and say so.
    Bounds: as item 1 said (a diver and now also the ascending car at y 3,000 must be legal for the skydive
    only; nothing else gains height).
    Buying (item 9): the launch pad's arming is where the parachute is checked: without one, the pad's card
    shows the price and buys-and-launches in one press.
    The camera (item 10): the ascent is a camera phase too: the car's own chase camera pulled back and below so
    the city falls away under the car; then the hand-over to the freefall camera at the apex without a cut that
    jumps (the project's note: a pose jump at a cut reads as a flicker).
    The builder becomes `81_skydive_launch.lua` (the two launch pads, their signs, the rings re-laid along the
    new fall; `Map.MXLand.Skydive2`); the picture `reports\V2_flow.png` shows the ascent instead of the plane.

## CHANGED AGAIN 2026-11-23, about an hour after the agent started: THE RINGS PAY NOTHING; THEY BOOST. (the planning session writes this file; nobody else does)
The user, word for word: **"the rings shouldnt give you movey just boost you in the air like a speed boost"**.
So item 8 changes: a ring passed in the dive gives NO cash and no score-for-cash: it gives a SPEED BOOST in the
air: a strong push along the diver's own heading (freefall: a burst of speed and a little lift so the next ring
is reachable; under the canopy: a forward surge), with the ring-pass burst effect and the game's boost sound
path, a short cooldown per ring. Rings are optional fun and a way to reach further, never a payout. Whatever the
dive pays at all (LEAP OF FAITH the quest, a landing score) no longer counts rings; if a quest's rule needs
"rings passed" to complete, keep the count for the quest's completion but pay nothing per ring; say exactly what
the dive still pays and from what. The server's plausibility windows must allow the boosted speeds.
