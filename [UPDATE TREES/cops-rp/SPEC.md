# COPS RP (local copy `[UPDATE TREES\COPS RP.rbxl`): players as cops or thieves

**Local copy only. NEVER port into the main Studio ("Tesla Roadster Chase", placeId 122379697375766), main `src\` or the
live game until the user says so in their own words** (the rule for every `[UPDATE TREES` copy; user, 2026-11-06:
"right now only work in local file cops RP"). Work folder: `[UPDATE TREES\cops-rp\`.

The copy's 137 game scripts equalled main `src\` on 2026-11-06 ~10:0xZ (checked file by file; `pre\` = that snapshot,
plus 7 `ServerStorage/_OldGame` scripts main doesn't have).

## The user's request (2026-11-06)
"make it so now players can be cops -> adjust so players can play as cops. Make it so after pressing play it gives you an
option to be a cop or be a Theif. with the roadster. For thiefs, make it so in police theres an option to pick Player Chase,
Cops will get a call when the player chooses that, and then they will get a ping in a large yellow circle radius where that
player is on map. Then the cop can have to fly to get close to the player as much as possible , and then arrests them via a
bar. Cop shop shouldjust be the roadster shop for their car and it should match. Only thing that is different for cops is
they can purchase upgrades for Arrest Speed."

## Design
- **Role pick** (`UI/RolePick`; its look: NOTES.md, newest first): after PLAY on the title menu (MenuController's "play" handler asks first, then plays as
  before: premiere on the first PLAY, else the fade into the world), and as the world opens for anyone who has no role yet
  (the Direct arm, the test hook). Two cards, COP and THIEF, each with the player's own Roadster turning in 3D (the cop's with
  a police light bar). Remote `PickRole(role)`; the server sets player attribute `Role` and the team. Every PLAY asks again.
  Refused while chased or cuffed.
- **Teams**: Police (blue) and Thieves (red) in `Teams` (AutoAssignable off), so Roblox's player list groups them.
- **Cops**: drive the same Roadster (same profile, cash, items, upgrades); a light bar on its roof (red / blue, flashing
  while any PLAYER CHASE runs; `Shared/CopLightBar`, `Controllers/CopCarController`, car attribute `CopCar`). No AI police
  for cops: the POLICE button is hidden for them, and ChaseService refuses any mode but NO POLICE.
- **PLAYER CHASE** (thieves): a 6th option in the POLICE picker (row 2 after EXTREME / INSANE, yellow), never locked. It
  runs through ChaseService like the AI modes (pot, timer, chase panel, BUSTED screen). **Since 2026-11-06 (second change;
  user: "for the new option to get chased by police, make it so it also has normal mode police coming after you, if a person
  comes then the police leave. If the person leaves the police come after 30s. After 3min it goes to hard police, after 7 it
  does to 4 star and after 10 it goes to 5. How much do you make though, no fine, and you make like half as much as normal
  mode"):** the AI police chase it too while no player cop is near. It runs on its phase's AI table
  (`ChaseConfig.playerPhase(mode)`: that mode's table with PLAYER CHASE's word, colour, pay and fine; `CopsConfig.PlayerChase.Phases`
  NORMAL from 0:00, HARD from 3:00, EXTREME from 7:00, INSANE from 10:00, each from its own level 1 with a POLICE banner and its
  stars on the chase panel, player attribute `ChaseStars`). A player cop within `Takeover` (450) studs of the thief sends the AI
  police away (`ChaseService:chased()` leaves the chase out, `release()`; Event `CopTakeover { on = true }`: COP INCOMING); with
  no player cop within `Release` (900) studs for `Return` (30) s they come back (`CopTakeover { on = false }`: the POLICE
  banner). An arrest the AI police have started is let finish. Pay: NORMAL's pot rate x `PayShare` 0.5 (NORMAL's growth),
  driving income into the pot as in any chase, **no fine** (caught by the AI or a player cop: the pot is paid). While the AI
  police are away the pot grows while moving with a player cop within `EarnRange` (900). Takeover / Release: my numbers for
  "comes" / "leaves", told the user. The first build had no AI police, HARD's pay, a 500 fine and an escape timer: all gone.
- **The call**: when a thief starts PLAYER CHASE every cop gets a call: a siren chirp + a call banner, and the PING:
  a large yellow circle (`Ping.Radius`) with the thief somewhere inside it (up to `Ping.Offset` x the radius from its
  centre), on the minimap (pinned to the rim when out of range) and in the world (a ring of light on the ground, a tall
  beam, the name + distance on top). A new ping every `Ping.Every` s. Within `Reveal` studs a cop sees a WANTED marker over
  the thief's car. On the minimap cops are blue dots for everyone, and PLAYER CHASE thieves yellow dots for cops.
- **The arrest bar**: every cop within `Arrest.Range` studs (3D: a flying cop counts) fills the thief's bar; the closer,
  the faster (full speed within `Arrest.Close`, `Arrest.EdgeShare` of it at the edge); cops add up; each cop x their
  Arrest Speed (1 + `ArrestPerLevel` x level). No cop in range: it drains (`Arrest.Drain` a second). Both see it (the
  HUD's caught bar, player attribute `CopBar`; blue for the cop). Full: ARRESTED: the thief's car stops (lowered to the
  ground if in the air), they're pulled out by their door and cuffed (the AI arrest's pose), then ChaseService:caught settles
  it (pot - fine, BUSTED screen), and after `ReleaseDelay` they're back in their car. The cops in range share the bounty
  (`Bounty.Base` + `Bounty.PotShare` x the pot, x their cash passes).
- **No escape timer** (since 2026-11-06, second change): a PLAYER CHASE runs until caught or NO POLICE, like any chase (the
  first build ended it ESCAPED after 4:00, or 10 s with no cop online).
- **Police outfit** (2026-11-06; user: "make player if they are cop wear a police outfit"): a cop's character wears the AI
  officers' look (navy torso and arms, dark legs, the "Checkered Cop" cap; no shirt / trousers / t-shirt / layered clothing /
  back, front, waist, shoulder or neck accessories; their own head, face, skin and hair), by `Humanoid:ApplyDescription`, only
  while out of a seat; their own look back when they stop being a cop (CopsService, character attribute `CopOutfit`).
- **Switching side in the world** (2026-11-06; user: "since theres no police option, add a option somewhere to switch to not a
  policeman", "same with the other side make it so you can switch to police or maybe you can do it in shop"): the shop's ROLE
  tab (UI/Garage) for cops and thieves, the same remotes as the pick screen (`PickRole`, `CopUpgrade("Role")`).
- **Story mode** (user, 2026-11-06: "make it so if you are a cop you cant do the heist quests", "quests in this version are in
  there and you can do but not the lore gameplay quests", "storymode thats what i mean"): cops can do the normal quests, not
  the story mode (the heist copy's missions, `[UPDATE TREES\heist\`). Not in this copy; the rule for the day the two are put
  together (PORT.md).
- **Practice thief, Studio only** (2026-11-06; user: "let me also see what its like taking a person down as a cop it might be
  too hard"): Workspace attribute `TestThiefBot` = true, then a 2-player local test (Test > Clients and Servers): the first
  player is you (COP without buying it, that test's profile only), the second a bot thief in PLAYER CHASE that drives itself
  (CopsService's practice thief, `Controllers/ThiefBotController`), again a few seconds after each catch.
- **Cop shop**: the same shop / garage. For cops the UPGRADES tab has a 4th card, ARREST SPEED (5 levels, the same prices as
  the other tracks), bought with remote `CopUpgrade("Arrest")` (CopsService; the chase-fine reserve rule like GarageService).
  Saved in `profile.cop.arrest` (DataService FIELD_OWNERS `cop = "CopsService"`, CopsService's sanitizer). Not in
  `Config.UpgradePrices`: those 15 levels drive the chase rules and the EXTREME / INSANE locks.
- **Tutorial**: waits for the role pick; for cops the POLICE / BACK TO CAR / CLAIM steps are skipped.

## Names
- Player attributes: `Role` ("Cop" | "Thief"), `CopBar` (0..1), `CopTarget` (cop: the thief's UserId), `ChaseStars` (a PLAYER
  CHASE's AI police stars, 0 while a player cop has taken over), `ThiefBot` (Studio's practice thief), `RolePickOpen`
  (client-local). Character: `CopOutfit`. Workspace: `CopsOnline`, `PlayerChases`, `TestThiefBot` (Studio). Car: `CopCar`.
- Remotes: ToServer `PickRole` (string), `CopUpgrade` (string); ToClient `Cops` (tables: call / ping / end / arrest).
  Thief events on the usual `Event`: HeatUp (difficulty "Player"), Busted, `PlayerPhase { difficulty, ai }`,
  `CopTakeover { on, difficulty? }` (`Escaped` until the second change: no longer sent).
- Numbers: `Shared/CopsConfig`. Icons: `ProgressConfig.Icons` keys `copBadge`, `thiefMask`, `playerChase`, `arrestSpeed`
  ("" = ShopIcons' drawn fallback until the Astra art is uploaded with the user's go).

## Files
New: `Shared/CopsConfig`, `Shared/CopLightBar`, `Server/Services/CopsService`, `Client/Controllers/CopsController`,
`Client/Controllers/CopCarController`, `Client/UI/RolePick`, `Client/UI/CopsHud`.
Edited (small hunks, marked `COPS RP`): `Shared/ChaseConfig`, `Shared/NetDefs`, `Shared/ProgressConfig`,
`Server/Services/ChaseService`, `Server/Services/DataService`, `Client/UI/Hud`, `Client/UI/Minimap`, `Client/UI/Garage`,
`Client/UI/ShopIcons`, `Client/Controllers/MenuController`, `Client/Controllers/TutorialController`.
