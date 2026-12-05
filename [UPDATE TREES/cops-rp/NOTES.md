# COPS RP: notes (newest first)

Local copy `[UPDATE TREES\COPS RP.rbxl` only (Studio place "COPS RP.rbxl"). **Never port into the main Studio, main `src\` or the live
game until the user says so in their own words.** Design: `SPEC.md`. Numbers: `src\ReplicatedStorage\Shared\CopsConfig.lua`.

## 2026-11-06, third round: steering wheel, a new pick screen (centred, over the city), PLAYER CHASE with AI police, police outfit, switching side in the shop, a practice thief (pushed, NOT saved by me, NOT played)

User: "make it so you can turn the wheel in first person as a cop. improve the ui too when choosing on the screen", then "for the new
option to get chased by police, make it so it also has normal mode police coming after you, if a person comes then the police leave. If
the person leaves the police come after 30s. After 3min it goes to hard police, after 7 it does to 4 star and after 10 it goes to 5. How
much do you make though, no fine, and you make like half as much as normal mode. let me also see what its like taking a person down as a
cop it might be too hard", "make player if they are cop wear a police outfit", "since theres no police option, add a option somewhere to
switch to not a policeman", "same with the other side make it so you can switch to police or maybe you can do it in shop", "Also this
isnt in this version but make it so if you are a cop you cant do the heist quests", "quests in this version are in there and you can do
but not the lore gameplay quests", "storymode thats what i mean".
- **Steering wheel** (`Shared/CopCarBody`, `Controllers/CarVisualController`): the police model's `Misc/Wheel/Parts` (rim, spokes with
  their buttons, the badge, a trim piece: 4 meshes) welded to an invisible hub at the wheel's centre, the hub to the root by one Weld whose
  C0 turns about the column (`CopCarBody.WHEEL`: the source model's own steering pivot "W", (-1.236, 3.302, -1.766), column 20 degrees up
  toward the driver; the pivot part itself is trimmed out of the prepared body as an empty helper, so its numbers are copied). Up to
  `WHEEL_TURN` 120 degrees at full lock, clockwise for a right turn, eased (14 /s), written only when it moved 0.4+ degrees, only within
  `COP_WHEEL` 80 studs of the camera. Checked in edit mode on a copy: steer +1 = -120 degrees, the spoke panel from 6 o'clock to 10 o'clock
  as the driver sees it (clockwise), -1 = +120, back to 0, no write while still; looked at from the driver's eye (`CopCarBody.EYE`).
- **Pick screen, third version** (`UI/RolePick`): each side is a card (dark glass, a wash and an edge of its colour, the Astra icon, the
  word in its colour, one line, "<n> ONLINE" from its team, and across its foot PLAY AS COP / THIEF, or COP's padlock + UNLOCK + price,
  the price red while short of it); the whole card is the button; hovering / selecting lifts it, lights its edge and eases the view
  toward its car; VS between the cards; under CHOOSE YOUR SIDE: SWITCH ANY TIME IN THE SHOP. Looked at in the edit view over the real
  scene (`tools\pick_preview.lua`: the real RoleScene, RolePick from disk under CoreGui with a fake LocalPlayer and a stub Net, PrintWindow)
  at HD 1080, iPhone 17 Pro and iPad 10th gen: both cars visible above the cards, nothing overlapping. `RolePick.debugGui()` /
  `debugClear()` for that. The hover look and the slide-in are tweens (edit mode doesn't play them): not seen.
- **Pick screen, fourth version: centred, over the city** (user, after playing it: "make the ui choise centered also have some backdrop
  of something when choosing like either camera in like a location or something or even a high view of the city"): `UI/RolePick` puts
  CHOOSE YOUR SIDE, the reasons line and the two cards in one block in the middle of the screen (the cards side by side, VS between them;
  BACK + cash stay top left; a long line on a narrow card shrinks to fit instead of being cut off; the shading at the bottom lighter);
  `Shared/RoleScene` has a "City" mode (`CopsConfig.Scene.Mode = "City"`, `Scene.City`): no cars, a high view of the city at night (the
  NIGHT look, lamps and windows on), the camera 1150 studs out and 430 up circling the point between Downtown and Uptown's towers at 1.2
  degrees a second, starting from the west-south-west each time it opens (Downtown in front, the towers behind), the centre framed above
  the middle of the screen; the city streamed in round that point every 12 s. `Mode = "Cars"` brings back the cars at the HQ. Framed and
  looked at in the edit view with the real night look and the lamps on (`tools\look_preview.lua`, everything put back after) at HD 1080,
  iPhone 17 Pro and iPad 10th gen: the block centred (VS on the screen's middle), every text fits, nothing overlapping. Not seen in play:
  the circling, streaming far parts in, the slide-in.
- **Pick screen, fifth version: tall cards with the cars** (user: "maybe show the different cars like cop vs roadster in selection and
  make the cards taller too and properly centered"): each card is tall (0.8 as wide as it is tall: 432 x 540 at 1080p, 205 x 228 on an
  iPhone 17 Pro, 327 x 409 on an iPad 10th gen) with its car in 3D at the top, in its own ViewportFrame on a dark disc rimmed in the
  side's colour: the police car cops drive on COP's (its light bar flashing, `PoliceCar.animate`), your Roadster in your look on THIEF's
  (wing up if you have one); the noses point at VS and the two sway a little, mirrored (`CAR_VIEW` in `UI/RolePick`; the cars never move,
  the cameras do); under the car the icon and word, the line and ONLINE, all centred; the action at the foot. The block is now centred
  on the WHOLE screen (its own ScreenGui, `RolePickCentre`, no insets; it sat half Roblox's top bar low before). Looked at in the edit view
  over the city at night at HD 1080, iPhone 17 Pro and iPad 10th gen: the block's middle on the screen's, every text fits, nothing
  overlapping; a car that can't be built shows the side's big icon instead. Not seen in play: the sway, the light bar flashing in the card.
- **PLAYER CHASE with AI police** (`Shared/CopsConfig`, `Shared/ChaseConfig`, `Services/ChaseService`, `Services/CopsService`, `UI/Hud`,
  `UI/CopsHud`): see SPEC.md. Phases NORMAL / HARD 3:00 / EXTREME 7:00 / INSANE 10:00, each from its level 1 with a POLICE banner; a player
  cop within 450 studs sends the AI police away (COP INCOMING), none within 900 for 30 s brings them back (POLICE banner); pay = NORMAL's
  pot rate x 0.5 ($3 a second at the start), no fine; never locked in the picker (NO FINE on its card). The escape timer, its chip and
  ChaseService:escape are gone.
- **Police outfit** (`Services/CopsService`): the AI officers' look on a cop out of a seat; their own back as a thief. See SPEC.md.
- **Practice thief, Studio only**: Workspace attribute `TestThiefBot` = true (set in the COPS RP Studio, waypoints "Before practice
  thief on" / "Practice thief on (Workspace.TestThiefBot)"; delete it to turn it off), then Test > Clients and Servers, 2 players, Start;
  you are the first player (COP free in that test), the second a bot thief in PLAYER CHASE (CopsService: role, seat, PLAYER CHASE again
  a few seconds after each catch) driven by the new `Controllers/ThiefBotController` (written by a subagent; does nothing outside Studio
  or without the player attribute ThiefBot): through the menu and the pick on its own, then away from the nearest pursuer (a player
  cop, else the AI police) along the roads: road-node targets 300-900 studs off scored away from the pursuer and ahead, routed with
  RoadNetwork's legal turns in the right lane (no U-turns), pure-pursuit steering with braking for bends, BOOST on long straights, lane
  changes and overtakes round traffic (the traffic plan's real poses), backing out when stuck, Reset / TELEPORT TO ROAD when it can't.
  Its checks, by the agent in edit mode on a stand-in car (a kinematic model of the chassis, no real physics): 12 minutes roaming at
  125 studs/s on average, route 1.02 x the straight line (median), 0 U-turns, 0 wrong-side samples; a traffic suite with 0 contacts;
  60 minutes in real AI traffic (500 cars): about 2 contacts a minute, mostly AI cars running into it at junctions; fleeing a stand-in
  cop: targets pointing away from it (median cos 0.94); stuck and flipped: reverse, Reset, TELEPORT TO ROAD in turn; 0.023 ms a frame
  on average, a new route 3-4 ms (about 20 ms worst, on the coast highway). Not checked: real physics (kerbs, ramps, collisions), its
  way in through the menu and pick in play, a real cop chasing it.
- **The freeze while testing (user: "my game is freezing and i dont see over the city", "thats when i look at the Cops or robbers
  ui")**: Studio's log has 18 `LuaHangedScript` traces between 14:56 and 15:34Z, every one in code run through the MCP plugin
  (`LuauExec` / `executeLuau`: the practice thief agent's traffic and driving simulations, in this same Studio), and a main-thread hang
  at 15:35Z: those runs held the Studio's main thread while the user's test ran in it. Not the pick screen. The agent has finished;
  checks like that go in a Studio nobody is testing in from now on. Whether the city shows in play: the user's next test.
- **Switching side in the shop** (`UI/Garage`): a ROLE tab (the cop badge icon, last of the tabs), shown once a side is picked: both
  sides as cards, the one you play marked CURRENT; the other SWITCH, or for a thief who hasn't bought COP its padlock + UNLOCK + the
  price (red while short). It sends what the pick screen sends (`PickRole`, `CopUpgrade("Role")`); short of cash: NEED <cash> MORE and
  the cash pack for it; the server's refusals (mid-chase, cuffed) on the toast. The cop price counts in the shop's "can afford" refresh.
  Checked: it compiles, the code read through; not seen on screen.
- **Story mode for cops**: not in this copy; the rule is in SPEC.md and PORT.md for the day this and the heist copy are put together.
- **Checked by code:** Studio = `pushed\` 28 / 28, 152 scripts compile. `tools\cops_sim.lua` 77 checks, 0 fails, no warnings (new: `ai`: half NORMAL's pay 3.00 / 6.00 a second, the takeover
  in 0.1 s, still away with a cop at 675 studs, back 30.1 s after the cop went past 900, phases at 3:00 / 7:00 / 10:00 with 3 / 4 / 5
  stars, caught = the pot paid and no fine, pickable with no cop online and it doesn't end by itself; `outfit`: none while seated, the
  uniform once out of the car, their own look back as a thief; `bot`: the second player is the bot, a thief, its PLAYER CHASE starts and
  the cop gets the call, re-seated, again after a catch). Every changed file compiles.
- **Not checked (the user plays it):** the practice thief driving, the steering wheel in play (first person while driving), the new pick screen in play (hover,
  slide-in, gamepad), the AI police coming and going in a real chase, the outfit on real avatars, the shop's ROLE tab, the practice thief
  driving.

## 2026-11-06, second round: new pick screen, cops drive the police car, the cop role costs cash (pushed, NOT saved by me, NOT played)

User: "after pressing play cop and thief need to be in a new background -> no music. improve ui to look more like the title screen and
cop is not a tesla roadster its a cop car", then picked "Drive the police car" and, for the cop shop, "Upgrades and effects", then "also i
think we need to make it so being a police officer you have to purchase for $". Studio = `pushed\` 27 / 27, 151 scripts compile, no strays.
Push tool as before; waypoints "COPS RP push (cops)" and "COPS RP: remove the Roadster light bar".
- **Pick screen** (`UI/RolePick` rewritten, new `Shared/RoleScene`): PLAY fades to black, the lobby song and showcase stop (MenuController),
  and the pick comes up over its own scene: the police car (light bar flashing) and your Roadster in your look, parked side by side in front
  of the Police HQ downtown at night (`CopsConfig.Scene`, new `DayNightConfig.Overrides.RolePick` = the NIGHT look), a slow sideways sway, no
  cuts; world sounds faded, other cars / traffic / characters hidden on this client (the lobby showcase's LocalHide / WorldQuiet). The title
  screen's look: MenuKit smoked-glass buttons and heavy italic type, dark shading top and bottom, the slide-in; CHOOSE YOUR SIDE with a
  blue | red line; BACK + your cash top left (clear of Roblox's leaderboard); COP under the police car (27 % across), THIEF under the Roadster
  (73 %), Astra icons, one line each; hovering a side eases the view toward its car and brightens the light over it. BACK / B / Esc: the menu
  again (its song and showcase). The scene's cars are built while the menu shows (`RolePick.prepare`), so PLAY opens quickly; a PLAY during that build waits
  for it (one set of cars: `RoleScene._build`, two builds at once checked in edit mode). In the world
  with no role (Direct arm, Studio hook) the same screen, no BACK (ClientMode "Menu" while it's up, put back after).
- **The cop role costs $25,000 once** (`CopsConfig.Unlock.Price`, my number, kept by the user): COP shows padlock + UNLOCK + the price under
  its button until bought; pressing it sends `CopUpgrade("Role")`: CopsService checks first (not mid-chase, not cuffed), takes the cash
  (GarageService.spend), sets `profile.cop.owned`, saves, makes you a cop. Short of cash: "NEED <cash> MORE" and the cash pack for it
  (PanelHost.offerCash). `PickRole("Cop")` without owning = refused ("locked"). Thieves free.
- **Cops drive the police car** (new `Shared/CopCarBody`: PoliceCar's body without a siren, + Exhaust / Thruster attachments at the exhaust
  tips, its FLY nozzles, side-jet spot, LED kit, trail spots, first-person eye, cabin box; all measured on the asset with rays in edit mode).
  `CarVisualController`: a car with attribute CopCar is built as it, placed on the chassis every frame (anchored root: PoliceCar.place),
  wheels roll / steer, the light bar flashes while any PLAYER CHASE runs within 450 studs; a role change rebuilds it. `ExhaustFxController`:
  BOOST / pops from its tips, FLY from its nozzles, side jets on its fenders. `CosmeticFxController`: only GLOW and TRAIL on it, by its own
  kit (paint / rims / tint / wing ignored). `CameraController`: its own first-person eye (-1.24, 4.0, 0.1). The Roadster light bar
  (`Shared/CopLightBar`, `Controllers/CopCarController`) is deleted (copies in `retired\2026-11-06-roadster-lightbar\`).
- **Cop shop = upgrades and effects**: for cops `UI/Garage` hides WING, PAINT, RIMS, DOORS, TINT and CABIN (UPGRADES with ARREST SPEED,
  ENGINE, GLOW, JETS, TRAIL, CRATES, ROBUX stay); `UI/ItemVisual` shows the police car in the whole-car views with its kit and nozzles;
  `Shared/Showroom` (garage turntable, drive-in tuning shop) swaps to the police car for cops (`setCop`, MenuController asks by Role).
- **Checked by code:** `tools\cops_sim.lua` 60 checks, 0 fails (new `unlock`: refused while not bought, short of cash nothing taken, bought:
  cash taken once, owned, a cop, CopCar; again free; refused mid-chase with nothing taken; the sanitizer keeps it). Edit mode, all undone
  after: the police body builds (anchors X out the back); the scene builds on the HQ lot (y 0.3), on a 16:9 screen the police car's centre
  lands at x -0.40 (30 % across), the Roadster's at +0.40 (70 %), both a little above the middle; COP hovered eases toward it, its light 3.2
  vs 1.6; the glow on the police car: 4 strips, a 12.7 x 21.6 road glow, 4 trail ribbons, TINT left the glass alone. The framing was looked at
  in the edit view at night (both cars whole, the HQ behind).
- **Not checked (the user plays it):** the screen on PC / phone / tablet / controller, the night scene's look in play, the police car
  driving (wheels, ride height, first-person view, jets, glow, trail, other players' view), the cop shop's views, buying COP, sounds.

## 2026-11-06: first build, pushed to the COPS RP Studio, NOT saved by me, NOT played

User: "right now only work in local file cops RP. make it so now players can be cops ... after pressing play it gives you an option to
be a cop or be a Theif. with the roadster. For thiefs, make it so in police theres an option to pick Player Chase, Cops will get a call
when the player chooses that, and then they will get a ping in a large yellow circle radius where that player is on map. Then the cop can
have to fly to get close to the player as much as possible , and then arrests them via a bar. Cop shop shouldjust be the roadster shop for
their car and it should match. Only thing that is different for cops is they can purchase upgrades for Arrest Speed."

The copy's 137 game scripts were main `src\` exactly (checked file by file, ~10:0xZ); `pre\` = that snapshot (+ 7 ServerStorage/_OldGame
scripts main doesn't have). 20 scripts pushed (7 new, 13 edited, every edit marked "COPS RP"); Studio = `pushed\` 20 / 20; all 144
scripts compile. Push tool `tools\push.lua` (compare-and-swap against `pre\` / `pushed\`, refuses any Studio but COPS RP.rbxl, undo
waypoints "Before COPS RP push (cops)" / "COPS RP push (cops)").

### What it does
- **PLAY -> COP or THIEF** (`UI/RolePick`): two cards with your own Roadster turning in 3D (the cop's with a police light bar); a pick =
  remote PickRole -> CopsService sets player attribute Role and the team (Police / Thieves, AutoAssignable off). Every PLAY asks;
  X / B / Esc goes back to the menu. In the world with no role (Direct arm, the Studio hook) it opens by itself, no X. Refused mid-chase or
  cuffed ("Not during a chase"). The tutorial waits for the pick; cops skip its POLICE / BACK TO CAR / CLAIM steps.
- **Cops**: same Roadster, profile, cash, items and upgrades; a red / blue light bar on the roof (flashing while any PLAYER CHASE runs;
  `Shared/CopLightBar`, `Controllers/CopCarController`, car attribute CopCar). No POLICE button; ChaseService refuses every mode but NO
  POLICE for them (CopsService:allowMode).
- **PLAYER CHASE** (thieves): 6th option in the POLICE picker (row 2 after EXTREME / INSANE, yellow; "NO COPS" lock while none online,
  workspace attribute CopsOnline). Runs as a ChaseService chase (pot, fine 500, timer, chase panel, BUSTED screen) with **no AI police**
  (`ChaseService:chased()` leaves it out; the AI pull-over never runs for it). The pot grows (15 x 1.5 = 22.5/s, +2.5 %/min) only while
  moving 20+ studs/s with a player cop within 900 studs.
- **The call**: every cop gets a siren chirp + "CALL <name> PLAYER CHASE" banner, and the PING: a 300-stud yellow circle with the thief
  somewhere inside it (up to 0.65 x the radius from its centre), re-pinged every 8 s or as soon as the thief leaves the circle (at most
  every 2 s). Shown on the minimap (pinned to the rim when far), and in the world: a ring of light on the ground, a tall beam, a label on
  top (name, metres, time left; seen from anywhere). Cops' chip top-left: CALL <name> <m>. Within 220 studs a yellow WANTED chevron over
  the thief. Minimap: cops blue for everyone, PLAYER CHASE thieves yellow for cops.
- **Arrest bar**: every cop within 45 studs (3D, so flying counts) fills it: full speed within 12 studs (3.5 s), 0.3 of that at 45;
  cops add up; x Arrest Speed (1 + 0.2 x level, x2 at level 5). No cop in range: drains 0.25 a second. Both sides see it in the HUD's caught
  bar (CopBar; blue for the cop). Full = ARRESTED: car stopped (lowered to the ground if in the air), pulled out by the door, cuffed, then
  pot - fine (BUSTED), back in the car after 3.4 s. The cops who filled it in the last 2.5 s share the bounty: 500 + 25 % of the pot
  (x their cash passes). A cop riding in the thief's car doesn't count. While the bar is on them a thief can't pick NO POLICE or use
  TELEPORT TO ROAD (VehicleService / RoadButton).
- **Escape** (my rule, told the user): survive 4:00 (ESCAPE countdown chip) = ESCAPED, the pot paid, no fine. No cop online for 10 s =
  escaped too.
- **Cop shop**: the same shop / garage; for cops a 4th UPGRADES card, ARREST SPEED (5 levels, 500 / 3,000 / 25,000 / 85,000 / 185,000 like
  the other tracks; stat x1.0 .. x2.0), remote CopUpgrade, saved in `profile.cop.arrest` (CopsService's sanitizer; DataService
  FIELD_OWNERS `cop`). Not in Config.UpgradePrices (that would change the chase rules and the EXTREME / INSANE locks).

### Checked by code
- `tools\cops_sim.lua` (the real ChaseService, ChaseConfig, CopsConfig, CopsService on a fake world and clock; edit mode, nothing touched):
  4 scenarios, 0 fails, no script errors. Roles + teams + CopCar; a cop can't pick AI modes; PLAYER CHASE refused with no cop; the AI
  never gets it; the call and the thief inside the circle; 7 pings in 30 s at 60 studs/s; one cop at 10 studs fills it in 3.50 s, at 30
  studs 5.80 s (5.66 by the formula); drains; a cop in the thief's car doesn't count; two cops (one at Arrest Speed 5) 1.20 s; arrest:
  car anchored, pulled out, cuffed, bounty 539 for a 157 pot, BUSTED 157 - 500, released and back in the car; the bounty split 250 / 250;
  NO POLICE refused while the bar is on; escaped at 4:00 with a 5,593 pot paid and no fine; no cop for 10 s = escaped; ARREST SPEED 500
  then 3,000, refused without cash, thieves refused; the sanitizer clamps; no role switch mid-chase; a thief leaving ends the call.
- A real Roadster build in edit mode: its top is 4.02 studs over its root, where the light bar's base sits.
- Not checked (the user plays it): the role cards on screen, the light bar's look, the ring / beam / label in the world, the minimap circle,
  the HUD bar and chip, phones, a real 2-player test, a real arrest's look, sounds.

### Icons
The user's rule: HUD / panel icons are Astra art. `ProgressConfig.Icons` keys copBadge, thiefMask, playerChase, arrestSpeed are "" until
the art is uploaded with the user's go; ShopIcons draws stand-ins meanwhile. **Art done, NOT uploaded** (Codex via
`build\tools\codex_ref_image.py`, set icons as style-only refs, `finish_set_icon.py`: 1024 px, 34 px #101318 outline), files in
`assets\icons\cops\` (raw in `assets\icons\raw\cops\`), preview beside the set at 256 and 40 px: `assets\menu\screens\cops_icons_vs_set.png`.
- copBadge: chrome six-point sheriff star, chrome balls on the points, deep blue enamel centre with a chrome star.
- thiefMask: dark gunmetal domino mask with chrome bevels and a red rim glow. Dim at 40 px on a dark background (dark on dark).
- playerChase: chrome siren beacon, left half red, right half blue, a glowing yellow ping ring behind it.
- arrestSpeed: chrome handcuffs with two chain links, three cyan speed streaks on the left; wide, so small at 40 px (it shows on a card).
To upload: one first for the user's roblox.com check (`build\tools\pack_card_art.py` / `upload_menu.lua` recipe), then paste the ids into
`ProgressConfig.Icons` (COPS RP copy only) and push.
- **Uploaded (user: "Yes, upload them", then after checking the first on roblox.com: "Clean, upload the rest"), from the COPS RP Studio,
  one at a time, each read back (Image, North & Co. Games, pixels exact); ids also in that place's workspace attribute MenuUploads (keys
  icon_<name>); packed 512 px by `pack_card_art.py`, checksums in `build\upload\cardart_checksums.json`; plain one-word asset names on
  purpose (moderation reads names):** copBadge = NC_TRC_Icon_Badge **92968321697196**, thiefMask = NC_TRC_Icon_Mask **105430296356738**,
  playerChase = NC_TRC_Icon_Siren **121006029365328**, arrestSpeed = NC_TRC_Icon_Cuffs **97869089213555**. In `ProgressConfig.Icons`
  (COPS RP copy only), pushed. Not seen drawing in a play client (the user's eye).
