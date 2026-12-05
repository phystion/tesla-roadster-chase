# A2: RING RUN, the third Admin Abuse event: DESIGN (phase 1, 2026-11-27)

Contract: `contracts\A2_admin_event_skydive.md`. Picture: `reports\A2_plan.png` (drawn by `tools\a2_plan_picture.py`,
`python -I`). Nothing was written into `src\`, nothing touched Studio, no test, no upload.

It runs on the Admin Abuse machinery as it stands (the packets, the state row, the panel, the MONEY RUN's patterns) and on
the skydive as it stands: SKYDIVE 3 (in the place) and SKYDIVE 4 (`contracts\V4_skydive_high_varied.md`, being built now:
the dive from y 10,000, about 44 rings in nine sections, the need a majority, a dive of about 70 .. 100 s). Nothing here
hard-codes a ring count, the need or a dive's length: X and the timings come from `#Skydive.rings()`,
`SkydiveConfig.Mission.Need` and the event's own length.

**Build only after SKYDIVE 4 is merged.** Eight files below are also SKYDIVE 4's (SkydiveService, SkydiveConfig, Skydive,
SkydiveIntro, SkydiveIntroClips, SkydiveIntroController, SkydiveHud, NetDefs). Their line numbers here are from today's
`src`. Find each hunk again by its function name.

Tags: **[USER]** the user's words. **[COORD]** the coordinator's reading in the contract. **[V4]** the SKYDIVE 4 contract.
**[CODE]** read from today's code. **[MINE]** my choice: one number or one row to change.

---

## THE QUESTIONS FOR THE USER (at most four; my recommended answer first)

1. **How many rings for the rare item?** Recommended: **58.** That is two and a half good dives, where a good dive is the
   quest's majority (23 of 44 rings). It takes about three ordinary dives in the 5 minutes. Easier: 46 (two good dives).
   Harder: 69 (three good dives).
2. **Is the rare item SKY RING rims?** Recommended: **yes.** These are wheels whose rings glow sky blue, white and gold. They
   use the game's own glowing-ring wheel in new colours, so nothing is uploaded. The garage shows them only to players who
   won them. Other choices: a SKY trail (white contrail ribbons with sparkles), or these rims plus an Astra prize icon (one
   upload, after your check).
3. **How long is the event?** Recommended: **5 minutes**, like MONEY RUN, which gives about three dives each. The ring target
   follows the length: 6 minutes means 69 rings, 8 minutes means 92.
4. **How does a player go again after a dive?** Recommended: **a DIVE AGAIN button.** It plays the short jets film where you
   stand (about 6 s). With 20 or more players at once, the islet's one pad becomes a queue. The pads keep working too.
   Other choice: the pads only.

---

## 0. The event in five lines

1. The admin presses PLAY on the panel's new RING RUN row. On every server, everyone in the world gets one 19 s film: the
   admin's call on the car's screen, the convoy up the road round the rock, over the top into Cloud Nine, down the avenue,
   the bouncer, the sky, SKY DIVE.
2. Then come 5 minutes of dives on the skydive as it stands. The parachute is lent and the police are off. Every ring the
   server's judge counts, in any dive, adds to the player's own total, and the total is saved.
3. A bar on top shows FLY THROUGH THE RINGS, a ring glyph with `23 / 58`, ten rewards under it, and ENDS IN.
4. At X rings the player gets the SKY RING rims. X = ceil(Need x event seconds / 120), which is 58 for 44 rings. The nine
   marks before it pay MONEY RUN's own ladder: $56,000, 2 Street crates and 2 Pro crates in all.
5. Joiners get the film once and nobody gets it twice. STOP ends the event everywhere. A race, the garage or the tutorial
   holds a player's film until they are free.

---

## 1. THE EVENT'S SHAPE

### 1.1 Name, length, who is in it

- **Name: RING RUN [MINE].** Two words, in the style of MONEY RUN. It is the panel row's name and the results card's title.
  **Bar title: FLY THROUGH THE RINGS [MINE]**, in the form of MONEY RUN's COLLECT THE MONEYBAGS (the user's words for that
  bar). Each is one string in `SkyConfig`.
- **Length: 300 s [MINE]**, as MONEY RUN's 5:00 (`EventConfig.Total`; the user's last word on event length: "collect the
  moneybags needs to be 5 minutes not 20"). The clock: `from = press + Cuts[cut] + After`, where After = 8 s
  (`Config.Cine.DropAfter`'s 8: the black and the build before a film's picture opens) [CODE]. `until = from + 300`. The
  film plays before the clock starts.
- **Who [COORD, as MONEY RUN]:** everyone in the world, driving or on foot, on every server. A player's film starts once they
  are free. Free means all of these:
  - in the world, by their client's word (the existing `EventReady` remote);
  - not in the tutorial, a race lobby or a race;
  - no police chase (`Heat` 0);
  - not cuffed or being arrested;
  - no other story quest (`MissionId` nil, or LEAP OF FAITH);
  - not already in a skydive (`SkydiveService:isDiving`).

  A player in the garage, the menu, a race, the tutorial, a chase or another quest gets their film when that is over. They
  get it once, and only if at least the film plus 45 s of the event is left (MONEY RUN's `Film.MinLeft` 45 [CODE]).

### 1.2 Minute by minute (an ordinary player; the picture's section 1)

| when | what happens |
|---|---|
| the press | On every server, every free player's screen goes black at once. Behind it the server takes the car (after 0.3 s), streams Cloud Nine in for a far player (usually 2 .. 4 s, never more than 10 s) and the client builds the film. Then the film opens. |
| press + about 0:19 | THE HOLD: the car hangs at the apex with the SKY DIVE button up. The player presses it, or the dive starts by itself after 25 s (`Intro.HoldMax` [CODE]). |
| press + 0:27 | The event's clock starts: ENDS IN 5:00. |
| dive 1 | V4's dive (70 .. 100 s): the sky stage, the cloud deck, the ground stage, the canopy, the landing. Each ring adds 1 to the bar. Each mark lights and pays as it is reached, with a line under the bar ("+$1,000", "STREET CRATE", "EXCLUSIVE RIMS"). |
| landing | On the islet (the car waits in a slot), or in the sea (the car is put at the runway's head). Then DIVE AGAIN (question 4) or a pad, the short film (jets 6 s or bounce 7 s, skippable after 0.5 s [CODE]), the hold, the press. |
| dives 2, 3 (and a 4th started) | The same. |
| 5:00 | The bar goes. A dive still in the air goes on, but its rings no longer count. The results card comes once the player is back on the ground. |

Three divers through the 5 minutes, by the picture's model (a dive's rings mostly in its first 75 %):

| diver | rings a dive | dives | X = 58 reached | by 5:00 |
|---|---|---|---|---|
| V4's average autopilot (proof bar: Need + 6 = 29) | 29 | 85 s, 10 s between | **2:38** | about 83 rings, all ten marks |
| V4's sloppy autopilot (proof bar: Need = 23) | 23 | 95 s, 12 s between | **4:12** | about 70 rings, all ten marks |
| a weak diver (my model, under every V4 bar) | 18 | 100 s, 15 s between | never | about 53 rings: 8 marks ($56,000 + 2 Street + 1 Pro) |

With the pads instead of the button (15 .. 20 s between dives) the 23-a-dive player reaches X at about 4:25, still inside
the event.

### 1.3 The machinery: what is reused and what is new

Every server agrees on one id, one `from` and one `until`, as MONEY RUN does. Newest wins, by Stamp then by Id.

- **The packet.** `Sky { Start = server time of the press, By = the presser's user id, Cut = "event" | "run" }` goes in a
  new row slot `"Sky"` through `Lib/AdminAbuseSync`, which is unchanged. A server that missed the message, or opened after
  the press, reads it from the MemoryStore row as it reads every other slot [CODE]. **STOP** sends `SkyStop { Target }` in
  the same slot, so a late server knows too.
- **`handlers.Sky` / `handlers.SkyStop`** in `AdminAbuseService` copy MONEY RUN's `startEvent` / `handlers.EventStop`
  rules (lines 237-256, 365-372), with their own `skyKey` / `skyStopStamp` beside `eventKey` / `eventStopStamp` (76-77):
  - a STOP newer than a PLAY stops it;
  - an older PLAY read again from the row changes nothing (same id = no-op);
  - a PLAY whose `until` is past is ignored.
- **The other two events never run beside it.** The panel refuses one while another is on. On a server that missed
  something, the newer command ends the older one (the `runMayStart` rule, 225-233, made three-way).
- **State attributes** on `ReplicatedStorage.AdminAbuseState`: `SkyId` ("" = none; written last, clients act on it),
  `SkyFrom`, `SkyUntil`, `SkyCut`, `SkyGoal` (X), `SkyPress`, `SkyBy`.
- **NEW `Server/Lib/AdminSky.lua`**, modelled on `Lib/AdminEvent` (which stays untouched). It has the same members loop
  every 0.25 s and the same once-only film rule. It has no chase, no bags and no cross-server count:
  - **The film order.** `rec.film = true` is written FIRST, then the film is ordered. That record is saved, so the film
    never plays twice on any server; this is MONEY RUN's rule (`AdminEvent` 331-341) [CODE]. The order itself is
    `SkydiveService:intro(player, "event", nil, cut)`.
    - If the intro is refused, `rec.film = nil`, and it is asked again after `Retry` 5 s, at most `Tries` 2 times
      (MONEY RUN's `Film` numbers [CODE]).
    - A player who is already in a skydive gets `rec.film = true` and no film: they are up there already.
  - **In the event** (`inIt`) = their film has been ordered or is done. While in: the player attribute `SkyEvent = true`,
    plus `SkyRings` and `SkyPaid` (written only on change), and `SkydiveService:lend(player, true)`.
  - **The rings.** `SkydiveService.watch(fn)` is new: every `missionEvent` (SkydiveService 509-517: "bail", "ring", "land",
    "car", "putback") also goes to the watchers.
    - On "ring", for a player in the event before `until`: `rec.rings += 1`.
    - For each mark reached, in AdminEvent.payOwn's order (244-257) [CODE]:
      1. `rec.paid = i` first;
      2. then the reward: cash by `DataService:addCash(player, n, "Ring run")`, a crate by `ShopService:giveCrate(player,
         tier, 1)`, the item by `profile.owned.Rims.SkyRing = true`;
      3. then `DataService:push`;
      4. then `Net "AdminAbuse" "skyPaid" { from, to }`.
    - On "bail" (a dive starts): this dive's count goes to 0 and `rec.dives` goes up by 1. On "land" or "putback":
      `rec.best = max(best, this dive's count)`.
  - **The end.** `finish(why)` covers "time", "stop" and "replaced". For every member:
    - the lent parachute is taken back and `SkyEvent` is cleared;
    - a player who was in the event gets `Net "AdminAbuse" "skyOver" { id, why, rings, paid, best, dives, goal }`;
    - on "stop" only, an intro that has not reached its dive is called off by `SkydiveService.endIntro(player, "stopped")`.
      That is endIntro's existing branch that puts the car back where it stood, the player in it if they were (702-711)
      [CODE]. A dive already in the air goes on.

    Then the state attributes are cleared, `SkyId` first.
  - `AdminSky.againOk(player)`: true for a player in the event while it is on with at least 30 s left [MINE].
    SkydiveService asks this on "again" (3.2).
- **Saved:** `profile.adminSky = { id, from, film, rings, paid, best, dives }`.
  - DataService keeps a top-level field it does not know, as stored, exactly as it keeps `profile.adminEvent` (lines
    393-406: "keep ... any field no code here knows") [CODE].
  - Cleaned by `SkyConfig.record(profile, id, from)`, a copy of `EventRules.record` (124-144). It returns nil when the
    record belongs to a NEWER event (this server is behind), and a fresh record for another id.
  - `rings` and `paid` are written before any reward, so a rejoin or another server never pays a mark twice.
- **The client's word.** `AdminAbuseController.stepEvent` already sends `EventReady` (in the world and free) while an
  event is announced (337-346). Its condition becomes "EventId or SkyId is set". On the server, `Net.on("EventReady", ...)`
  (line 744) calls both `AdminEvent.ready` and `AdminSky.ready`. **No new remote.**

### 1.4 The bar

What it shows, top to bottom. It has the MONEY RUN bar's layout, sizes, fill, lip, outline and rows (UI rules
[CODE: `UI/AdminEventBar` 1-23]):

- **FLY THROUGH THE RINGS**, its colours running through it, with a dark edge.
- At the right end: **a ring glyph, the player's rings, `/ 58`**. The glyph is a circle drawn from frames, as SkydiveHud's
  `ringGlyph`; no image.
- **The bar.** It fills sky blue to ice white, from 0 to X. It has a line at each mark, and ten circles under it, each with
  its icon and what it gives:
  - cash: the cash icon and "$1K";
  - a crate: the crate's art and "1 Crate";
  - the last one: **the real SKY RING wheel in 3D** and "EXCLUSIVE".
  - A circle not yet reached is dim. The next one pulses. A reached one lights and pops.
- **A clock, ENDS IN, the time left.**
- A line that says what a mark just gave.

There are no other words. The colours are `SkyConfig.Theme` [MINE]: sky blues, ice white, and navy edges. Each edge is a
darker shade of its fill, per the UI rule. They use the theme's key names as `EventConfig.Theme`: `Yellow` = the light end,
`Orange` = the deep end.

How it is built: **`UI/AdminEventBar` takes a `spec`**, so one bar serves both events. This follows the "one picture for
the paint" precedent (`EventCosmetics.paintPrize`) and the user's "make things modular".
- `Bar.show(spec?)`. `EventConfig.barSpec()` returns today's MONEY RUN values; `SkyConfig.barSpec()` returns the sky's.
- The bar's reads of `E.BarTitle` (lines 213, 223), the bag image (244), `E.Shared.Marks` (196), `Rules.sharedPassed`
  (356, 481) and the theme locals (61-71) read the spec instead.
- `rewardIcon` (130-162) learns `m.rims`: `ItemPreview.attach(holder, "Rims", { Rims = "SkyRing" })`, the real wheel in a
  ViewportFrame. ItemPreview's API returns `{ viewport, setActive, destroy }` (line 300) [CODE]. The fallback image is
  `SkyConfig.Icons.rims` = `rbxassetid://113670776569199`, the garage's RIMS tab icon (`UI/MenuKit` line 56). This is
  exactly how the wing prize falls back to the garage's WING tab icon (`EventConfig.Icons.wing`) [CODE].
- `rewardText` (165-172) reads `spec.isPrize`.
- The bar writes `AdminRunBottom`, so the HUD's caught bar, its popups and the notices stay under it (462-467) [CODE].

When it shows (`AdminAbuseController`, a new `stepSky` beside `stepEvent`): while `SkyId` is set and the player attribute
`SkyEvent` is true, and no film owns the screen (`SkyIntro` and `AdminCine` both unset), and the player is in the world or
in a dive. It does not show in the garage, the menu, a race or the tutorial. **Never during a film:** SkydiveIntroController
hides every other ScreenGui when its film begins, and a bar made after that would sit over the film.

The HUD stays as it is [MINE]. MONEY RUN's `AdminRunHud` (cash bar, side columns and minimap hidden) is not used: between
dives the player needs the map and the pads. The skydive's own pill (height and this dive's rings, at 25 % of the screen,
`SkydiveHud` line 163) moves under the bar (6.1).

### 1.5 The end, STOP, the results

- **At `until`:**
  - The bar goes and the lent parachute is taken back. `SkyEvent` is cleared, and a remembered police pick may start
    again after the dive (ChaseService's existing rule, line 483).
  - A film or dive under way goes on as a normal dive. Its rings no longer count.
  - The results card waits until the player is on the ground and free: no `Skydive`, `SkyIntro` or `SkyCar`, at most
    150 s [MINE], a dive's length. MONEY RUN waits only for a busted screen, 20 s.
- **The results card** is `AdminRunResults` with a new `showSky(data)`:
  - title **RING RUN**;
  - a line **"58 RINGS   BEST 31"** (BEST = the best dive's rings);
  - one card per thing it gave: the cash total, each crate kind ("x2"), and the rims card (the 3D wheel and EXCLUSIVE).
    If nothing was earned, a dim "0" card.
  - It uses MONEY RUN's `present` and `eventCards` (410-575, 631-671). eventCards learns `m.rims`, giving a `prizeRims`
    card built like the wing's 3D prize branch (209-217) [CODE].
- **STOP:** ends the event on every server as described in 1.3. An intro not yet at its dive is called off and the car is
  put back where it stood.

---

## 2. THE FILM

### 2.1 Where it is shot, and why: the REAL sky road, on copies, by the skydive's own film player

The event's film is a **new cut of `Shared/SkydiveIntro`**, played by `Client/Controllers/SkydiveIntroController` as every
skydive cut is.

Why not CineDirector's own stage (the Admin Abuse films' copied streets far off the map):
- the bounce, the sky and the hold exist only in SkydiveIntro, on the real bouncer at the real runway;
- stitching a CineDirector drive to a SkydiveIntro bounce would be two film systems in one film, with two car copies, two
  audio mixes and a seam;
- copying Cloud Nine and the road into a set would send thousands of parts to every client at once through
  ReplicatedStorage.

The real map's only cost is streaming, which 2.4 solves with the skydive's own focus parts.

### 2.2 The shots: one event, cause and effect

The admin's call leads to the drive up, the drive leads to the jump, and the jump leads to the hold. Every lens and timing
below is a GUESS, the film's own, to be judged on screen as SKYDIVE 3's are. The cars move **right to left** from E2 through
C: C's existing lens looks west, with the car arriving from the north (`SkydiveIntro.Cam.C`) [CODE].

| shot | s | its one job | the car | the lens | sound (existing rows of `AdminAbuse/Config.CineSounds`) |
|---|---|---|---|---|---|
| **E1 THE CALL** | 2.2 | In the cabin: the centre screen lights with **the admin's face, the cloud-ring glyph and an up arrow**. The driver glances at it, the yoke goes forward, BOOST lights at the cut. | On the road's south-west climb, from `MXSKY_066` (1672, 252, 5386), at 90 studs/s | The copy's `CenterScreen` part: 1.3 studs in front of its display face, 0.35 up, FOV 44, a 10 % push in. For a car with no centre screen (Lambro Cyclone, Lambro Solo, Neon Rider, per CLAUDE.md's cars-port bullet): the passenger's eye, with the card in the picture's lower right. | `ring` at 0.15, `beep` at 0.7, `gear` at 1.9; loops `engineIn`, `road` (muffled) |
| **E2 UP THE ROCK** | 3.2 | The convoy climbs the rock's west side, BOOST lit, Cloud Nine's towers above. | From `MXSKY_076` (1282, 304, 4950) north, at 110 | Fixed, west of the road over the void at (1120, 300, 4700), aimed at the lead car with a 0.1 s lag, FOV 50 | `flame` at 0.1, `passHero` at 1.9, `whooshBig` at 2.0; `engine`, `road`, `wind` |
| **E3 THE TOP** | 2.4 | Over the crest onto Cloud Nine. | From 20 studs before `MXSKY_097` (1794, 413, 3946), round the hairpin `MXSKY_099` .. `107`, at 100 | Fixed, low, just north of the hairpin at (1960, 424, 3880), facing south | `whoosh` at 1.2; `engine`, `wind` |
| **E4 THE CITY** | 2.4 | Down the avenue between the towers, the runway ahead. | Avenue 2 (x 2000), z 4703.5 to 4991.5, at 120 | Fixed, on the avenue's east side at (2034, 423.5, 5012), facing north up it, 0.1 s lag | `elecPass` at 1.8; `engine`, `road` |
| B THE RUN | 2.6 | SKYDIVE 3's: beside the car, the bouncer ahead. | **A flying start:** z 4991.5 at a constant 120 to the contact | `Cam.B` as it is | as the run cut |
| C THE BOUNCE | 2.0 | SKYDIVE 3's | as it is | as it is | as it is |
| D1 UP | 2.4 | SKYDIVE 3's (V4: through the cloud deck) | | | |
| D2 THE TOP | 2.0 | SKYDIVE 3's (V4: over the cloud sea) | | | |
| hold | | SKY DIVE | | | |

Notes on the shots:
- **The convoy [COORD "the convoy"; numbers MINE].**
  - Up to 4 other Roadsters behind the player's car; 2 on phones.
  - They are built from the looks of other players' cars on this server: their car's attributes, as
    `AdminAbuseController.carLook` reads them (253-257) [CODE].
  - The rest are filled with the default car in Signature Red, Electric Blue, Pearl White and Sunset Orange (existing
    Paint rows).
  - 16 studs apart, lanes +8 / -8 alternating, tinted glass and no drivers.
  - They appear in E2, E3 and E4 only, and are gone from B on: one car takes the bouncer.
- **The call card.** There is no text on it:
  - the admin's head, from `Players:GetUserThumbnailAsync(SkyBy, HeadShot, 150)` as `UI/AdminBanner` does (line 230);
    this is Roblox's thumbnail, not an upload;
  - `MapIcons.draw("m_cloudring", ...)`, "the car flying through a ring up in the clouds", the parachute card's own glyph
    (`SkydiveConfig.Shop.Icon`);
  - an up chevron (`UIKit.chevron`).

  It sits on a SurfaceGui on the copy's `CenterScreen` (display = its Back face, `Visuals` 2002-2008), adorned there and
  parented to the film's folder. It pops at 0.15 s, scaled by the film's own clock, not a tween. If the head fails to load,
  the glyph and the arrow show alone.
- **The driver's take.** `SkydiveIntroClips.seat(ev)` gets an optional `ev.call`: the head turns 25 degrees right and 10
  down to the screen from 0.3 s to 1.6 s, and is back ahead by 2.0 s, before the cut. That keeps the E1 to E2 cut free of a
  pose jump. Every later cut is the same seated instant on both sides. The lifejacket is worn from the first shot, as in
  every short cut [MINE]. It is out of frame in E1 and small in E2 .. E4.
- **No new asset.** The cars are copies through `Visuals`. The bouncer, the vest and the sky are SKYDIVE 3's and 4's. Every
  sound is an existing row.

### 2.3 How it joins SkydiveIntro: a new cut, "event"

- `SkydiveIntro.Order.event = { "E1", "E2", "E3", "E4", "B", "C", "D1", "D2" }`; `SkydiveIntro.Shots` gets E1 .. E4.
- `SkydiveConfig.Intro.Cuts.event = 19.2`. That is E1 .. E4 (10.2 s) plus the run cut's 9.0, which V4 keeps
  (B 2.6 + C 2.0 + D1 2.4 + D2 2.0) [CODE].
- **B's flying start, for this cut only:** `N.EventRun = { z0 = 4991.5, v = 120 }`. In the run cut the car touches the
  mat 0.444 s into C. That comes from its start at z 5128 accelerating 15 to 120 over B, so its end z is 5303.5, and the
  contact point is z 5356.8 (`MatNear - FrontAxle`). With 120 held all the way from z 4991.5, the contact falls at exactly
  the same moment, so C, D1 and D2 run unchanged.
- `plan()` builds the E-shots' road from `RoadNetwork.Chains`, a pure shared module (`Nodes[name]` = Vector3, `Chains[i] =
  { name, nodes }` [CODE]). The chains are `SkyTurnHigh`, `SkyRoadStub1`, `SKAv2_N`, and `SKAv2_S` reversed. The deck top is
  taken as node y + 0.4 (the streets' 420.4 against the nodes' 420.0); the client checks it with one ray each at build. Also
  new: `SkydiveIntro.convoy(plan, t, k)`, `Cam.E1` .. `E4`, and rows for `mixFor` / `cuesFor` / `SoundRows`.
- **"event" cannot be skipped [MINE].** It is the event's announcement, as "full" is the quest's. START's "run" cut can be
  skipped, as today.
- Server: `SkydiveService:intro(player, from, pad, cut?)` gets the from-values "event" (the cut given: "event" or "run")
  and "again" (cut "jets"). `skip = cut ~= "full" and cut ~= "event"`. The "intro" message gains `event = true` and
  `by` = SkyBy.

### 2.4 A player far from Cloud Nine: streaming

The place streams 1,024 studs round its focus [COORD]. Every E-shot's road, the avenue, the runway, the bouncer and C's lens
lie **677 .. 823 studs from one point, `SkydiveConfig.Intro.FilmFocus = (2000, 420, 4650)`** [MINE; the distances are 3D,
measured from RoadNetwork's nodes]. Examples:

| spot | distance from FilmFocus |
|---|---|
| MXSKY_066 (E1 start) | 823 |
| MXSKY_082 (E2 end) | 761 |
| MXSKY_097 (E3 start) | 734 |
| the bouncer | 730 |

- **Server.** For an "event" intro, `take()` (631-672) first anchors the body. Only then does it point `ReplicationFocus`
  at a second unseen part at FilmFocus (`focus(player, "film")`; `focus` at 241-266 takes a mode, not a boolean).
  - At the hold, the focus is the existing `Stream.Focus` part.
  - At the dive's start, it is the body's own, plus `askGround`, as today.
  - **The far focus is only ever on a HELD body.** NEVER on a flying body: that was SKYDIVE 3's first fault, and it is the
    user's memory rule.
- **Client.** The black waits until a ray finds the deck under every shot's first and last car point
  (`SkydiveIntro.EventSpots`), for at most `Intro.EventLoad = 10` s [MINE].
  - All found: the event cut.
  - Only the runway found: the run cut, with the hold later (`s.lateHold = Cuts.event - Cuts.run`). This is SKYDIVE 3's own
    fallback for a failed set (SkydiveIntroController 783-787) [CODE].
  - Nothing found: straight to the hold. The hold hangs over V4's cloud sea, which needs nothing streamed.
  - `T.BuildMax` (6 s) becomes `EventLoad + 2` for event intros.
- **Server hold time for event intros:** `holdAt = c0 + Cuts[cut] + EventLoad`. The hold's focus change and the auto-dive
  then never run ahead of a client still loading. "dive" is accepted from `c0 + Cuts[cut] - Early`, as today. "ready" moves
  the focus at the moment the client's hold really begins, as today (849-852).
- A player already at Cloud Nine has nothing to wait for.

### 2.5 Their real car and body, meanwhile and after

- **At the take (0.3 s):**
  - their car is despawned; its ground frame is kept in case the intro is called off;
  - the radio is carried with the player;
  - any passenger is unseated first [MINE: event intros skip the "passenger" refusal, and `take()` unseats every occupant
    before the car goes; the passenger is a member too and gets their own film];
  - the body is anchored where it stood. Others see a standing figure; on the player's own screen it is hidden by
    LocalHide [CODE].
- **At the press:** the body is put at the apex in free fall (V4: y 10,000) with the vest on, and the car is put on the
  islet, in a free slot (3.5).
- **After:** the player is on the islet beside their car (`SkyCar`), or in it at the runway's head after a put-back. Then
  AGAIN or a pad, or they simply drive away. At the event's end nothing moves them back. That is RUN FROM THE CIA's rule
  ([USER] for that event: "make sure players spawn back wherever they are").
- **STOP before their dive:** the car comes back where it stood, the player seated in it if they were.

### 2.6 A race, the garage, the tutorial, the menu, a chase, a quest

The film waits until the player is free (1.1). It comes once, if at least film + 45 s of the event is left. Until then the
bar does not show and nothing of the event touches them.

---

## 3. THE DIVES DURING THE EVENT

### 3.1 The parachute is lent [COORD: "the event lends one"]

`SkydiveService:lend(player, on)` is set by AdminSky while the player is in the event. `owns()` (196-199) becomes "bought
or lent". So every way in works without the $25,000 (`Shop.Price` [CODE]): the event's intro, AGAIN, both pads, and the
runway's edge (SKYDIVE 2b). Nothing is written to the profile. A player who buys one meanwhile keeps it.

### 3.2 Going again (question 4)

- **Recommended: a DIVE AGAIN button**, for players in the event only. It is a round button in the look of SkydiveHud's
  SWITCH, showing the ring glyph and an up chevron, with no word.
  - It shows when the player is not busy (no film, no dive, no put-back), has no chase, race, tutorial, arrest or other
    quest, and the event has at least 30 s left [MINE].
  - Touch: bottom centre, above the safe area, clear of the jump button and the cash bar. Keyboard and gamepad: a key
    nothing else uses on foot or driving, chosen by the builder from the binds, with its glyph drawn on the button.
  - The press sends `Net "Skydive" "again"`, an action word on the existing remote (rate 6/s [CODE]). The server asks
    `AdminSky.againOk`. If the player is waiting for their car (`SkyCar`), `finishWait(player, "again")` clears that first:
    the quest hears "car" as today, which clears LEAP OF FAITH if its rings were enough. Then `intro(player, "again")`
    plays cut "jets": the copy lifts off where the player's car stands (`ctx.start` = its frame), or where they stand if no
    car exists.
  - Why a button: about 20 players land within a minute of each other. One islet pad (r 11), 1 s of arming each, and a walk
    of up to 77 studs to each car make a queue. The button also lets a player who rejoined far away dive again without a
    long drive. The jets cut needs nothing streamed: it is local, and then the sky.
- **Without it:** pad 2 on the islet ("jets") and pad 1 on the runway ("bounce"), as SKYDIVE 3 has them, with the lent
  parachute.

### 3.3 Police: off for players in the event [MINE]

A chase blocks every dive (`blockedStart` "chase" [CODE]), and a remembered police pick starts a chase by itself after a
landing (ChaseService line 483 [CODE]). So:
- `ChaseService:startChase` (line 482) refuses while the player attribute `SkyEvent` is set, beside its `Skydive` /
  `SkyIntro` test;
- `setMode`, after MONEY RUN's own block (919-925): a pick other than NO POLICE during the event gets the existing notice
  `eventChase` ("NOT DURING THE EVENT") [CODE] and changes nothing.

After the event, a remembered pick starts as usual. A chase that was on at the press is left alone: the player's film waits
until it ends. They can end it with NO POLICE, which pays the pot minus the fine since POLICE SWITCH [CODE].

### 3.4 How rings count, and cheating

- **The only source is the server's judge.** `SkydiveService.judge` counts rings on the swept path of a plausible step only
  (1188-1194; V4 keeps this and judges movers at the sample's time). Each ring counts once per dive, and dives add up.
- The event counts a ring if the player is in the event and `now < until`.
- The count is saved in `profile.adminSky.rings`, so a rejoin keeps it. **No number from a client is ever read.**
- A dive takes ONE fork line [V4], so a dive gives at most `n - 4` rings: 40 for 44.

### 3.5 Many divers at once: car slots (needed by the event)

Today `Skydive.carGround("islet" | "runway")` is ONE spot each (517-522) [CODE]. Twenty divers would put twenty cars inside
each other on the islet, and so would twenty sea landings at the runway's head.

`Skydive.carGround(which, slot?)` gets a slot argument. SkydiveService (`putIsletCar` 781-792, `putBack` 1081) takes the
first free slot, meaning no car within 9 studs [MINE, all numbers]:
- **Islet:** slot 1 = today's spot (2200, 3252). Then two rings round the bull's-eye (2260, 3300), at r 77 and r 95, 12
  studs apart. They keep clear of pad 2's sector and the islet street's sector (west, at z 3300). That gives about 35 slots.
- **Runway head:** slot 1 = today's spot (2000, 5128). Then pairs at x 1992 / 2008 every 14 studs up to z 5296, which gives
  24 more. They keep clear of pad 1 (z 5346, r 11).

A lone diver gets today's spots: nothing changes for SKYDIVE 3. The builder's check proves every slot is flat ground and
clear of the target, the pads and the barriers.

---

## 4. X AND THE ITEM

### 4.1 X

```
X = ceil(Need x Total / 120)
  Need  = SkydiveConfig.Mission.Need   (V4: floor(n / 2) + 1, n = #Skydive.rings())
  Total = SkyConfig.Total              (the event's seconds: 300)
  120   = SkyConfig.PerGoodDive        (one good dive every 2 minutes of event) [MINE]
```

| n (rings) | Need | X at 5:00 | X at 6:00 | X at 8:00 |
|---|---|---|---|---|
| 40 | 21 | 53 | 63 | 84 |
| 43 | 22 | 55 | 66 | 88 |
| **44** | **23** | **58** | 69 | 92 |
| 45 | 23 | 58 | 69 | 92 |
| 48 | 25 | 63 | 75 | 100 |

Why: a good dive is a majority of the rings, the quest's own bar [V4]. A dive plus going again takes 80 .. 115 s
(V4's 70 .. 100 s plus 10 .. 15 s). So 2 minutes per good dive is the slow end of an ordinary pace.

Against V4's proof bars, at 44 rings:
- the average autopilot passes at least 29 a dive, and gets X during its 2nd dive (2:38);
- the sloppy one passes at least 23, and gets it in its 3rd (4:12);
- a weak 18-a-dive player does not get it: about 53 by 5:00, with 8 of the 10 marks;
- one dive and out pays $3,500 .. $11,000 and 1 .. 2 Street crates, not the item.

So an ordinary player gets the item inside the event without it being free [the contract's test]. X is computed once per
server at the event's start and sent as `SkyGoal`, so the bar and the server agree.

### 4.2 The marks on the way

There are ten marks at tenths of X: mark i at `ceil(i / 10 x X)`. Their rewards are **MONEY RUN's own ladder,
`EventConfig.Own.Marks`, in order** (the same as RUN FROM THE CIA's `Config.Run.Marks`) [CODE].

| mark | rings (X = 58) | gives |
|---|---|---|
| 1 | 6 | $1,000 |
| 2 | 12 | $2,500 |
| 3 | 18 | Street crate |
| 4 | 24 | $7,500 |
| 5 | 29 | Street crate |
| 6 | 35 | $15,000 |
| 7 | 41 | Pro crate |
| 8 | 47 | $30,000 |
| 9 | 53 | Pro crate |
| 10 | 58 | **SKY RING rims (EXCLUSIVE)** |

In all: $56,000, 2 Street crates, 2 Pro crates and the rims. Each mark is paid once per event, saved before its reward.
Never a Premium crate: the user's rule, "NEVER give Premium crates for free" [CODE].

### 4.3 The item: SKY RING rims

It uses the format of the earlier events' exclusives. The rims slot has no exclusive yet.

- **The row** in `Shared/Config` `Cosmetics.Rims`, after Aurora Chrome (line 251):
  ```lua
  { id = "SkyRing", name = "Sky Ring", color = { 206, 222, 240 }, rarity = "Event", event = "Ring Run event",
    material = "Metal", reflectance = 0.35, glow = true, ring = true, spoke = { 120, 225, 255 }, hub = { 214, 172, 72 },
    anim = "skyring" },
  ```
  and the palette in `Config.AnimPalettes` (349-354):
  ```lua
  skyring = { period = 3.6, colors = { { 95, 215, 255 }, { 235, 248, 255 }, { 255, 206, 90 } } },
  ```
  All colours are [MINE]: a cloud-silver face; glowing spokes and rings sweeping sky blue, white and gold; the 24K Gold rims'
  gold on the hub.
- **What draws it: the game's existing rims systems, no new code.**
  - `CosmeticFxController` (1068-1103, 1276-1294) [CODE] draws `glow`, `ring`, `spoke`, `hub` and any palette `anim`. Today
    only Aurora Chrome (the premium pass rims) uses `ring` and `anim`, in teal / green / violet on smoked chrome, so these
    read differently.
  - The garage's rims card is the real wheel in 3D (`Garage` 1395-1399, `ItemPreview` "Rims"); flat cards use
    `Garage.drawWheel`.
  - `event` makes it **shown only to its owners** (`Config.ownedOnly` 422-424). No price, crate or pass, so it cannot be
    bought or rolled.
- **Granted** as the MONEY RUN grants its three: `profile.owned.Rims.SkyRing = true`, then `DataService:push`. A server on
  an older build keeps the id (DataService 315-327: "owned items this build doesn't know ... are kept") [CODE].
- **As a prize** (the bar's last circle, the results card): the real wheel in 3D (`ItemPreview.attach(box, "Rims", { Rims =
  "SkyRing" })`). A wheel is round, so it fills the round circle. The fallback is the garage's RIMS tab icon
  `rbxassetid://113670776569199`. **Nothing is uploaded.**
- **New art, only if the user wants it (question 2):** an Astra prize icon of this wheel, `NC_TRC_Icon_SkyRingRims`, 512 x 512.
  It would be made with the codex-images skill from a render of the real wheel, outline 0.026 of its width, the house style
  of the wing and paint prize icons. It would be uploaded once to North & Co. Games after the user's roblox.com check, with
  its id in `EventCosmetics.Images.SkyRingRimsIcon` (0 = the 3D wheel, as now). The no-upload fallback is the design as it
  stands.
- **The alternative items considered:**
  - **SKY trail:** contrail ribbons with sparkles; CardArt already has trail art. Weaker on the theme, and close to the
    Admin Blue trail.
  - **Underglow:** CardArt has glow art. Weakly visible by day.
  - **A paint:** a moving paint needs a new tile upload.
  - **A wing:** needs a new build.

  The rims win because the event is about rings, the wheels are seen whenever driving, and the prize picture needs no art.

### 4.4 Adversarial check (repeat-farming and multis, the user's rule)

- **Repeat dives** are the intended loop. Rings per minute are bounded by the dive itself: at most `n - 4` in at least
  about 70 s, plus a film. That is at most about 160 rings in 5:00 for a perfect diver. Past X nothing more is paid.
- **A rejoin or a server hop** keeps rings, marks and the film flag in the saved record. Marks are written before rewards,
  so nothing is paid twice. The film is saved as seen at the order, so it never plays twice. A character reset mid-dive
  drops the dive (`drop` "gone"); its rings so far stay counted, and the player respawns far from Cloud Nine. That is
  slower than diving, so there is no gain.
- **Alternate accounts** each have their own count. Nothing is shared between players, so there is no pool to farm.
- **Two events on one day:** each PLAY is a new id and a fresh record, so the cash and crates come again; the rims cannot
  be owned twice. This is as MONEY RUN's every PLAY [CODE].
- **The quest during the event:** an event dive can also clear LEAP OF FAITH ($9,000 per clear, repeats by
  `Config.Repeat` [CODE]). These are separate, existing rewards.
- **A modified client** can only fly plausible paths (the judge's caps), which is a perfect diver at best.

---

## 5. THE PANEL

**The new row** in `Shared/AdminAbuse/Config` `Config.Panel`, after MONEY RUN's (line 497):

```lua
{
    id = "sky", title = "RING RUN",
    actions = {
        { label = "PLAY", cmd = "sky", args = { "play" }, live = "skyFilm", width = 104 },
        { label = "START", cmd = "sky", args = { "start" } },
        { label = "STOP", cmd = "sky", args = { "stop" }, style = "danger" },
    },
},
```

The panel becomes 9 rows. `Panel.fitFor` scales a PC panel down a little and scrolls on a phone, as it did for the 8th
row [CODE: 305-309].

What each press does, on every server:
- **PLAY:** the event film (cut "event", 19.2 s) for every free player, then 5:00 of dives. `from = press + 19.2 + 8`.
- **START:** the same event with the short cut "run" (9 s, skippable), for when the long film should not play.
  `from = press + 9 + 8` [MINE: the skydive needs a film to reach the apex, so "no film" means the shortest one].
- **STOP:** ends it everywhere (1.5).
- **PLAY's light:** the button says PLAYING while `now - SkyPress < Cuts[SkyCut] + After`. That is a `skyFilm` key in
  `AdminAbusePanel`'s `stepLive` (284-297), beside its CineFilms keys (260).
- **Refusals** use existing notices only:
  - RUN FOR REWARDS on: "runOn".
  - MONEY RUN or RING RUN on: "eventOn" ("EVENT ALREADY ON").
  - A CineDirector film up: "filmOn".
  - The other rows refuse in turn: the CINEMATIC PLAY (`commands.cine` 555), RUN START (568), and MONEY RUN PLAY / START
    (591-598) also say "eventOn" while RING RUN is on.
  - The MONEY DROP, the countdown, the cash boost and messages still work beside it (tools of their own).

---

## 6. WHAT IT TOUCHES

### 6.1 Files, functions, lines (today's `src`; "after V4" = find again after SKYDIVE 4 is merged)

| file | what | where |
|---|---|---|
| **NEW `Server/Lib/AdminSky.lua`** | The event on a server (1.3): bind, start, stop, active, id, join, leave, ready, againOk, onDive (the watcher), the loop, finish; debug / state / step for tests | new |
| **NEW `Shared/AdminAbuse/SkyConfig.lua`** | Every number: Title, BarTitle, Total 300, After 8, PerGoodDive 120, Tick 0.25, Film { MinLeft 45, Tries 2, Retry 5 }, Again { MinLeft 30 }, Marks, RimsSlot / RimsId, PrizeLabel, Theme, Icons. The rules as plain functions: `goal()`, `markNeed(i)`, `marksPassed(rings)`, `record(profile, id, from)`, `cutSeconds(cut)`, `barSpec()` | new |
| `Server/Services/AdminAbuseService.lua` | Requires (after 62). `skyKey` / `skyStopStamp` (after 77). Three-way exclusion in `runMayStart` 225-233 and `startEvent` 244-250. `handlers.Sky` / `SkyStop` (after 372). Refusals in `commands.cine` 555, `commands.run` 568, `commands.event` 591-598. `commands.sky` (after 611). State attributes (Init 723-738). `EventReady` to both (744). `added` / `PlayerRemoving` (750, 761). `AdminSky.bind` (after 772). `debug.sky` (815) | hunks |
| `Server/Services/SkydiveService.lua` (after V4) | `lent` + `lend`, `owns` (196-199). `watch` + the watchers in `missionEvent` (509-517). `intro(player, from, pad, cut?)` with "event" and "again", the quest refusal for both, `skip`, `holdAt` + EventLoad (717-778). `focus` modes + the FilmFocus part (241-266). `take` focus + unseating occupants (631-672). "again" in `onSkydive` (1298-1337). Slots in `putIsletCar` (781-792) and `putBack` (1081). `lent` cleared in `onLeave` (1340-1351) | hunks |
| `Shared/SkydiveConfig.lua` (after V4) | `Intro.Cuts.event = 19.2`, `Intro.FilmFocus`, `Intro.EventLoad = 10`, `Car.IsletSlots`, `Car.RunwaySlots` | rows |
| `Shared/Skydive.lua` (after V4) | `carGround(which, slot?)` (517-522) | hunk |
| `Server/Services/ChaseService.lua` | `SkyEvent` guard in `startChase` (482); the event's pick refusal in `setMode` (after 925) | 2 hunks |
| `Shared/Config.lua` | Rims row `SkyRing` (after 251); palette `skyring` (349-354) | 2 rows |
| `Shared/AdminAbuse/Config.lua` | The panel row (after 497) | row |
| `Shared/AdminAbuse/State.lua`, `Shared/NetDefs.lua` | Comments: the Sky* attributes; "sky" command; "skyPaid" / "skyOver" (108-111); cut "event" and "again" (134-137) | comments |
| `Shared/SkydiveIntro.lua` (after V4) | Shots E1 .. E4, `Order.event`, `N.EventRun`, the road from RoadNetwork, `convoy`, `EventSpots`, `Cam.E1` .. `E4`, `mixFor` / `cuesFor` / `SoundRows` rows, `sums()` covers the new cut | hunks |
| `Shared/SkydiveIntroClips.lua` (after V4) | `seat(ev)` + `ev.call` (the glance) | hunk |
| `Client/Controllers/SkydiveIntroController.lua` (after V4) | `begin` reads `event` / `by` (1390-1502). In `build` (657-856): the convoy copies after the car (670-694), the call card, the event cut's ctx and the spots wait, BuildMax for event intros (T 55-66). `pose` (1173-1262): the convoy and the card's pop. The fallback chain beside 783-787 | hunks |
| `Client/Controllers/AdminAbuseController.lua` | `EventReady` while SkyId is set (337-346). `worldFree` + `SkyIntro` (327-331). New `stepSky`. `markWords` + `m.rims` (445-468). Listen "skyPaid" / "skyOver" (548-580). Heartbeat (612-647) | hunks |
| `Client/UI/AdminEventBar.lua` | The `spec` (1.4): 61-71, 130-172, 196, 213-246, 356, 378-380, 400-407, 481 | hunks |
| `Client/UI/AdminRunResults.lua` | `showSky`; `prizeRims` in `card` (196-249) and `eventCards` (631-671) | hunks |
| `Client/UI/AdminAbusePanel.lua` | The `skyFilm` live key (256-297) | hunk |
| `Client/UI/SkydiveHud.lua` (after V4) | The pill (163) under `AdminRunBottom` (converted into its own ScreenGui's space: AbsolutePosition has no inset); the AGAIN button (question 4) | hunks |

### 6.2 Saved fields, attributes, remotes

- **Saved:** `profile.adminSky = { id, from, film, rings, paid, best, dives }` (new; kept as stored like `adminEvent`).
  Granted items: `profile.owned.Rims.SkyRing`.
- **State attributes:** `SkyId`, `SkyFrom`, `SkyUntil`, `SkyCut`, `SkyGoal`, `SkyPress`, `SkyBy`.
- **Player attributes:** `SkyEvent`, `SkyRings`, `SkyPaid`.
- **Remotes: none new.**
  - New words on existing remotes: the "AdminAbuse" command "sky"; "AdminAbuse" ToClient "skyPaid" / "skyOver"; "Skydive"
    ToServer "again"; "Skydive" "intro" `cut = "event"`, `event`, `by`.
  - `EventReady` is reused.
  - The rates are unchanged.

### 6.3 The build phase

- **Size:** 2 new files and 17 changed, about 1,600 lines. AdminSky is about 420 lines, SkyConfig about 230, SkydiveIntro
  about +260, the controller about +230, and the rest is hunks.
- **Builders:** two Opus builders on their own files, as SKYDIVE 4's:
  - **S** (server, data, item): AdminSky, SkyConfig, AdminAbuseService, SkydiveService, SkydiveConfig, Skydive,
    ChaseService, Config, AdminAbuse/Config, State, NetDefs.
  - **C** (film and client UI): SkydiveIntro, SkydiveIntroClips, SkydiveIntroController, AdminAbuseController,
    AdminEventBar, AdminRunResults, AdminAbusePanel, SkydiveHud.
- **Stage:** `fixes\stage_a2\`, taken from `src` AFTER SKYDIVE 4 is pushed.

### 6.4 The three riskiest parts

1. **Streaming the film to a player far from Cloud Nine.**
   - How it is handled: the far focus on a held body only (never a flying one: SKYDIVE 3's first fault), the client's
     deck test with a 10 s cap, and the fallback chain (event, then run, then the hold).
   - What is unknown: a phone may stream slowly or drop parts.
   - The proof: a tagged two-client test with one client standing in Downtown at PLAY, and one in a phone emulation.
2. **Everyone at once.**
   - 20 .. 40 intros in the same second: car despawns, anchors, focus changes.
   - Then 20 .. 40 cars on the islet and the runway's head, which today are one spot each: hence the slots.
   - The pad as a queue: hence AGAIN.
   - V4's judge for 40 divers at 10 Hz over 44 rings: about 17,600 segment tests a second. Small, but measure it.
3. **Sharing MONEY RUN's bar, results and controller code.** A regression would show in a live event the user has tuned by
   hand. The MONEY RUN spec must draw the same as today. The proof is its existing checks passing unchanged:
   - `backups\2026-11-21-getup-radio-admin\tools\admin_bar_check.lua`;
   - `admin_bar_ends_check.lua` and `admin_runbar_check.lua` (same folder);
   - `backups\2026-11-13-money-run\tools\panel_event_check.lua` (with the 9th row).

### 6.5 Checks the build must pass (Lune and the place's own tools; nobody plays)

- **SkyConfig:**
  - `goal()` = 58 at Need 23 and 300 s; the table in 4.1;
  - the marks at 6 .. 58;
  - `record()` for the same, another and a newer event;
  - `barSpec()` against `EventConfig.barSpec()`'s shape.
- **An AdminSky sim on fakes** (as `backups\2026-11-13-money-run\tools\event_sync_sim.lua`):
  - the PLAY heard late or twice, from the row, or after a STOP;
  - a server opened after the press;
  - films refused then retried; a player already diving;
  - a rejoin mid-event: no second film, the count kept;
  - rings only from "ring", only before `until`, only while in the event;
  - marks written before rewards, each once;
  - STOP mid-film puts the car back; the natural end leaves films alone;
  - the three-way exclusion with MONEY RUN and the CIA run;
  - the lent parachute and `SkyEvent` cleared on every end and leave.
- **SkydiveService:**
  - `lend` and `owns`, `watch`, "event" and "again";
  - the focus never "film" before the take and never far after the dive's start;
  - 40 simultaneous landings leave no two cars within 9 studs;
  - slot 1 = today's spots;
  - V4's server sim still passing.
- **The film:**
  - the event cut's shots add up to `Cuts.event`;
  - FK continuity at every cut, by the existing `v3_intro_check.luau` as V4 carries it;
  - every `EventSpots` point within 900 of FilmFocus;
  - B's contact at C + 0.444 s;
  - the car in frame in every outside shot.
- **The UI:** MONEY RUN's bar, results and panel checks unchanged (6.4), and the sky spec on PC / phone / tablet: the bar
  on screen, the pill under it, nothing outside the safe area.

---

## 7. Every number and where it comes from

| number | value | source |
|---|---|---|
| event length | 300 s | [MINE] = MONEY RUN's 5:00 (`EventConfig.Total`; the user's choice for that event) |
| clock start | press + cut + 8 s | [CODE] `Config.Cine.DropAfter` 8 |
| film for joiners | needs film + 45 s left; 2 tries, 5 s apart | [CODE] `EventConfig.Film` (MinLeft 45, Tries 2, Retry 5) |
| client's word | every 4 s, stale after 12 s | [CODE] `EventConfig.ReadyEvery` / `ReadyStale` |
| loop | 0.25 s | [CODE] `EventConfig.Tick` |
| X | `ceil(Need x Total / 120)` = 58 at n 44 | [MINE] on [V4] Need = floor(n/2)+1 |
| per-dive bars | 29 / 23 / at most n-4 | [V4] proof bars (average >= Need+6, sloppy >= Need), the fork |
| dive length | 70 .. 100 s | [V4] / the coordinator |
| marks | tenths of X; MONEY RUN's own ladder | [CODE] `EventConfig.Own.Marks`; shares as `EventConfig.Shared.Marks` |
| cut "event" | 19.2 s (E1 2.2, E2 3.2, E3 2.4, E4 2.4 + run 9.0) | [MINE] + [CODE] `Intro.Cuts.run` 9.0 |
| B's flying start | z 4991.5 at 120 | computed from [CODE] `SkydiveIntro.N` (RunStart 5128, RunV0 15, RunV1 120, MatNear 5361.6, FrontAxle 4.8) |
| speeds E1 .. E4 | 90 / 110 / 100 / 120 studs/s | [MINE] GUESS |
| FilmFocus | (2000, 420, 4650); spots 677 .. 823 away | [MINE]; distances from [CODE] `RoadNetwork` nodes |
| streaming radius | 1,024 | [COORD] |
| EventLoad | 10 s | [MINE] |
| hold auto-dive | 25 s | [CODE] `Intro.HoldMax` |
| skip | after 0.5 s (short cuts) | [CODE] `Intro.SkipAfter` |
| convoy | 4 cars (phones 2), 16 apart, lanes +8 / -8 | [MINE] |
| AGAIN | at least 30 s left; cut "jets" 6 s | [MINE]; [CODE] `Intro.Cuts.jets` |
| car slots | islet r 77 / 95, 12 apart; runway 1992 / 2008 every 14 to z 5296; clear 9 | [MINE] |
| results wait | at most 150 s | [MINE] |
| rims colours | face 206,222,240; spokes 120,225,255; hub 214,172,72; palette 95,215,255 / 235,248,255 / 255,206,90 over 3.6 s | [MINE]; the hub = [CODE] 24K Gold rims |
| rims stand-in image | 113670776569199 | [CODE] `MenuKit.TabIcons.rims` |
| theme | sky blues, ice, navy edges | [MINE] |
| names | RING RUN; FLY THROUGH THE RINGS; "Ring Run event" | [MINE] |

---

## 8. Not decided here, or only a play test shows

- Every lens, speed and sound level of E1 .. E4 (GUESS, judged on screen). How the call card reads at E1's size on a phone.
- How long Cloud Nine really takes to stream on a phone. Whether 10 s is enough, and how often the fallback cut plays.
- How 20 .. 40 divers feel on the islet together. Whether the slots look tidy.
- V4's real ring count and need. X follows them by the formula; the table in 4.1 covers 40 .. 48 rings.
- The DIVE AGAIN button's key on keyboard and gamepad (the builder's pick from the free binds).
- How the event bar and the skydive pill sit together on a 667 x 375 phone.
