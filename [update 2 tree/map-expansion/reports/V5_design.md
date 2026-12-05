# V5: GLIDERS, the film re-cut, the HUD, the admin panel: DESIGN (phase 1, 2026-11-28)

Contract: `contracts\V5_gliders_batch.md`. Picture: `reports\V5_plan.png` (drawn by `tools\v5_data\v5_plan_picture.py`, `python -I`).
Sounds: `reports\V5_sounds.md`. Art: `reports\V5_art.md`. Numbers: `tools\v5_data\v5_bounce_sim.py` (the bouncer, frame by
frame), `tools\v5_data\v5_layout.py` (the dive HUD on eight device classes). Nothing was written into `src\`, nothing touched
Studio or an MCP tool, no test, no upload.

Tags: **[USER]** the user's words. **[COORD]** the coordinator's reading (the contract's section 2). **[CODE]** read from
today's `src\` (329 scripts, 2026-11-28). **[MINE]** my choice: a number, a row or a rule to change. Line numbers are today's;
find each hunk by its function name.

---

## QUESTIONS FOR THE USER (my recommended answer first; each answer changes what is built)

1. **RING RUN's 20 rings: across all of a player's dives in the event** [recommended; the coordinator's reading; with 20, most
   players have them in their first dive: the course's average autopilot passes 33 in one dive, the sloppy one 26] **or 20 in
   ONE dive** (a miss starts the count again)?
2. **LAND IN TARGET: anywhere on the islet's flat top** (radius 110: today's "islet" landing) [recommended] **or inside the
   painted target only** (its outer ring, radius 38: the sloppy autopilot lands 39 out and would miss)?
3. **The landing gives the ADMIN GLIDER and the SKY RING rims** [recommended; the coordinator's] **or the glider alone** (one
   row: `SkyConfig.Marks[10].rims`)?
4. **The RING RUN film keeps the gear-on close-ups at full length** (8 s; the film is 25.8 s to the hold) [recommended: the
   same shots as the quest] **or plays them 1.25x faster** (6.4 s; 24.2 s)?
5. **A free dive (EXIT in the air with a glider) is allowed during a story quest** [recommended; the coordinator's list of
   refusals has no quest; a sky-run quest's own fall rule may then put the player back in the car] **or refused while any
   quest runs** (EXIT as today)?

---

## 0. THE BATCH IN TWELVE LINES

1. A new shop category **GLIDER** (tab right after TINT): 8 styles that differ in shape and colour, $25,000 .. $60,000, cash,
   the shop's own BUY / EQUIP. CLASSIC = today's canopy at the parachute's price; owning the parachute = owning CLASSIC.
2. One module, `Shared/Gliders`, builds any style for the dive and the shop. The equipped glider opens in every dive.
3. No sale outside the shop: no JETT card, no pad card. Without a glider, LEAP OF FAITH or a pad says **YOU NEED A GLIDER**.
4. RING RUN gives CLASSIC for good to anyone without a glider. Its goal is **20 rings**; at 20 the player is told **LAND IN
   TARGET**; the landing gives the **ADMIN GLIDER** (and the SKY RING rims). LEAP OF FAITH needs 20 and shows the same prompt.
5. The glider opens and closes **at any height, any time** (0.35 s debounce); it opens by itself low down unless the switch was
   touched there. The slowest glide from 10,000 fits the judge (25 minutes).
6. **One glider button** with the device's own key (SPACE / A / a round touch button above Roblox's JUMP); the controls'
   cross goes; altitude and rings are **one readout at the bottom centre**; everything sized in the HUD's own units.
7. **Skydive + glider anywhere**: EXIT in the air with a glider = a free dive from there, landing wherever it touches.
8. **Wind, flutter, whump, ring, cloud, touch-down and sting sounds** in the dive: named rows of `SkydiveConfig.Sfx`.
9. **A car driven into the bouncy castle** is kicked 345 studs up and back over the runway (6 s of air), the castle squashes
   and booms on every client, and a soft brake lands it at 18 studs/s: no wreck.
10. The pads' SKYDIVE boards move up clear of the castle; the kiosk's sign says GLIDERS.
11. The films: a new **GET IN** shot between the gear-on and the run in the quest's film; RING RUN's film loses E1 and E3 and
    gains the gear-on and GET IN; better sound in every shot from E2 on.
12. The admin panel can be **resized, scrolled and re-ordered**; its layout is kept in the admin's profile.

---

## 1. G: GLIDERS, THE SHOP, OWNING ONE

### G1. The category `Glider` (rows in `Shared/Config` `Config.Cosmetics.Glider`)

**Decision.** A player's item, not a car attribute: Glider is NOT added to `Config.SlotOrder` [CODE line 73], so
`Config.lookAttributes` (444-461, which walks SlotOrder) never makes it a car attribute and the car, the showroom car and every
look path stay as they are. Looks only: no `stat`.

**The row's fields** (S writes them): `id, name, color = {r,g,b}` (main), `accent = {r,g,b}`, `third = {r,g,b}?`, `rarity`,
`cost` (cash), `style` (a `Gliders.Styles` key: the shape), `anim?` (a `Config.AnimPalettes` key), `card = 0` (the Astra card's
asset id: 0 = none yet), `event?` (the Admin row only). No `default`, `crate`, `robux` or `pass`: cash only [COORD].

| id | name | price | rarity | shape (`style`) | colours | parts |
|---|---|---|---|---|---|---|
| Classic | CLASSIC | $25,000 | Epic | `ram`: TODAY'S CANOPY exactly: 9 cells 2.6 x 0.35 x 8 on an arc of radius 10, span 120, 11 over the root (`SkydiveConfig.Look.Canopy` [CODE 497]) | the car's paint (`SkyPaint`; a galaxy paint or none = Red 214,52,48) in turn with White 240,240,236 [CODE `paintColor`] | 9 |
| Dome | SUNSET DOME | $28,000 | Epic | `dome`: a round chute: 8 gores (3.2 x 0.30 / 0.34 x 7.2, alternate thicknesses: no z-fighting where they meet) 35 deg down from an apex disc (r 1.6), 12 over the root | orange 236,108,38 / white 240,240,236 | 9 |
| Para | PARAGLIDER | $32,000 | Legendary | `para`: 11 cells 2.4 x 0.3 x 6 on a wider, flatter arc (radius 15, span 100), 12.5 over the root | lime 120,220,80 / deep teal 20,120,110 | 11 |
| Kite | DIAMOND KITE | $36,000 | Legendary | `kite`: a flat diamond 12 across x 15 long (4 WedgeParts), its nose tipped up 25 deg, 9 over the root; a tail ribbon (one Trail: no part) | red 214,40,46 / yellow 255,214,0 quarters | 4 |
| Delta | DELTA WING | $40,000 | Legendary | `delta`: a hang-glider: a triangle 17 across x 9 deep (2 WedgeParts, dihedral 5 deg), 2 leading-edge bars, a keel, an A-frame bar (3), 5.5 over the root | sail 35,107,237; edges 240,244,250; bars 60,64,72 | 8 |
| Twin | TWIN ARC | $45,000 | Legendary | `twin`: two arcs of 6 cells (radius 8, span 110), the upper 3 higher and 1.5 further back | crimson 180,30,50 over pearl 235,239,244 | 12 |
| Checker | CHECKER | $50,000 | Legendary | `checker`: the `ram` arc with each cell split front / back | black 27,31,40 / white 240,240,236 chequer | 18 |
| Neon | NEON PULSE | $60,000 | Legendary | `ram` + `anim = "gliderNeon"`: each cell's colour sweeps the palette, its phase along the span (a wave across the canopy) | 255,60,200 -> 150,80,255 -> 60,230,255, period 3.0 s | 9 |
| Admin | ADMIN GLIDER | (none) | Event (`event = "Ring Run event"`) | `admin`: the `ram` arc + the admin mark (EventCosmetics' black shield with a gold bolt [CODE EventCosmetics 104-139]: 5 parts) on the middle cell's top | gold 232,178,52 / carbon 40,43,50; the mark enamel 14,15,18 + gold | 14 |

Every name, price, shape and colour is [MINE] but CLASSIC's price [COORD]. Rarities follow the game's ladder [CODE Config
header 74-77: Epic $12,000-29,999, Legendary $30,000+]. `Config.AnimPalettes.gliderNeon = { period = 3.0, colors = { {255,60,200},
{150,80,255}, {60,230,255} } }` (S).

**Every glider part** (D, `Shared/Gliders`): Anchored, Massless, CanCollide / CanQuery / CanTouch false, CastShadow false,
SmoothPlastic or Fabric, NEVER Neon, no Light, no SurfaceGui (real parts show in a ViewportFrame too: EventCosmetics' rule
[CODE 107]). The lines are 4 Beams per style (2 for Kite and Delta) from the canopy to the shoulders, as today's
`buildCanopy` [CODE SkydiveController 597-621]. The body's pose under every style is today's canopy pose (`SkydiveView.pose`
"canopy": arms up on the toggles) [MINE: looks only, one pose].

**THE TRAP IN `Config.newProfile` [CODE 542-575]:** every slot of `Config.Cosmetics` is given `Config.defaultItem(slot)`, and
`defaultItem` falls back to the slot's FIRST row when none is `default` [CODE 433-440]. A Glider category would hand CLASSIC
to every new profile for free. **Fix (S):** `newProfile` owns and equips a slot's item only when that row has
`default = true`; else `owned[slot] = {}` and `equipped[slot] = nil`. Every existing slot has a default row (Engine Stock, Body
Roadster, Wing None, Paint Silver, Doors Butterfly, Rims Silver, Tint Factory, Underglow None, BoostColor Ice, Trail None,
Interior Ivory), so their tables come out identical (a check proves it). `defaultItem` itself is unchanged.

Other walks over `Config.Cosmetics` are safe [CODE, all read]: DataService's sanitize (302-314: any category), crates and passes
walk `SlotOrder` (ProgressConfig.passItems 650-661) or `crate = true` rows, GarageService is generic.

### G2. The basic glider's price; owning the parachute = owning CLASSIC

- CLASSIC $25,000 = `SkydiveConfig.Shop.Price` [CODE 54] [COORD].
- **The migration** (S, `SkydiveService`'s sanitizer in `SkydiveService:Init`, 1605-1614): after
  `profile.skydive = sanitize(raw.skydive)`: if `profile.skydive.chute == true` then `profile.owned.Glider.Classic = true`; if
  `profile.equipped.Glider == nil` and a glider is owned, `equipped.Glider` = the first owned row in catalogue order. Every load;
  idempotent; nothing taken (`chute` is kept as stored: an older server still reads it). Order works: DataService's cosmetics
  pass runs before the sanitizers [CODE 302-314, then 382-392], so `profile.owned.Glider` exists by then.
- An older server (no Glider in its Config) keeps `owned.Glider.*` [CODE 315-327: "owned items this build doesn't know ... are
  kept"] and drops `equipped.Glider` (an unknown category's equip); this server re-derives it (the rule above).

### G3. The shop: a GLIDER tab right after TINT

- `Client/UI/Garage.lua` `TABS` [CODE 58-74], after the Tint row:
  `{ id = "Glider", label = "GLIDER", icon = "glider", fallback = "fly", kind = "grid", category = "Glider", view = "Glider" }`.
- **The tab icon:** `drawIcon("glider")` [CODE 348-365] finds nothing in MenuKit, then `ShopIcons.draw("glider")` reads
  `ProgressConfig.Icons.glider` (U adds the key as `""`; the Astra id later) and finds no `DRAW.glider`, so the FALLBACK `"fly"`
  draws: the game's own FLY icon (`UIKit.flyIcon`) [MINE: the existing icon nearest a glider]. No new drawn icon.
- **The cards:** `Garage.drawCard(btn, "Glider", item, ch, P, flat, centred)`:
  - `CardArt.has("Glider", item)` is true when `item.card` is a non-zero number or a non-empty string; `CardArt.draw` then
    draws it as the Body cards are drawn (one untinted square image, `BODY_KIND` [CODE CardArt 89-110]).
  - Else THE SWATCH (as PAINT / TINT [CODE drawCard 1385-1393]): the card's fill = the main colour under the swatch's
    white-to-grey UIGradient, a band of the accent across its lower third (a `Fixed` frame, as Tint's sheen); CHECKER: 8 accent
    squares in the band; NEON PULSE: the palette as the band's UIGradient; CLASSIC: red / white (its look with no paint known).
  - Never a "soon" card. The ADMIN GLIDER shows only to its owner: `Config.ownedOnly` (its `event`) [CODE renderItems
    1819-1823].
- **Buying / equipping:** the shop's own path, nothing new on the server: `Net "Buy" ("Glider", id)` -> `GarageService.buy`
  (the price in `cost`, `GarageService.spend` with the chase's fine kept back, owned, equipped, push, "<NAME> EQUIPPED") and
  `Net "Equip"` [CODE GarageService 56-104]. No crates, no Robux [COORD].
- `SLOT_TEXT.Glider = "Opens in a dive."` [MINE: one line, as every slot has].
- `Garage:renderItems` with nothing equipped (`equippedId` nil): the first card (CLASSIC) is the one picked [MINE].
- **THE SHOWROOM VIEW** [MINE: where and how, cheap]:
  - **The detail card's live view** (`Client/UI/ItemVisual.show`, both the main menu's garage and the in-world shop):
    `VIEWS.Glider = { dir = (-0.6, 0.55, -1), fill = 0.86, sway = 0.25 }`: the glider ALONE, open, from `Gliders.model(id)`
    cloned into the ViewportFrame; only the camera moves (ItemVisual's own rule [CODE header 4-5]). `spec.whole` (the in-game
    shop's turntable): the car in the player's look with the glider open 9 over its roof.
  - **The main menu's turntable** (`Shared/Showroom`): `GARAGE_VIEWS.Glider = { eye = (10, 13, 30), look = (0, 7, 0),
    screenX = 0.32, fov = 52, present = -0.55 }` and `Showroom:setGlider(id?)`: one static model (`Gliders.model`) open over the
    car at (0, 13, 0) in the showroom's frame, scale 0.75, turned with the turntable (one PivotTo a frame, at most 18 parts);
    `nil` takes it away. `MenuController.refreshShowroomCar` [CODE 149-173] passes `preview.id` while
    `preview.category == "Glider"`, as it passes the door loop.
  - Cost: one model per pick (built on the pick, destroyed on the next), one ViewportFrame clone. Nothing per frame but the
    camera and one PivotTo.
  - `UI/ItemPreview.attach(card, "Glider", { Glider = id })` (a new kind: `Gliders.model` in a ViewportFrame) for the event
    bar's prize and the results card (G6 / R8).

### G4. Has a glider; the equipped one in every dive

- **Has** (S): `SkydiveService:owns(player)` = the profile owns at least one `Config.Cosmetics.Glider` row (a short loop over
  the rows; the server never requires `Shared/Gliders`) [COORD]. `SkydiveService.gliderOf(player) -> id?` = `equipped.Glider`
  when owned, else the first owned row in catalogue order, else nil.
- **Drawn** (S sets, D draws): at every dive's start (`startDive`, `bail`, the free dive) the server sets the player attribute
  **`SkyGlider` = `gliderOf(player)`** beside `SkyPaint`; `clearAttrs` [CODE 1175-1178] clears both.
- **One module** (D): `Shared/Gliders` builds any style (API in section 9). In `Controllers/SkydiveController`:
  `buildCanopy` [CODE 577-636] -> `Gliders.build(p:GetAttribute("SkyGlider") or "Classic", paintColor(SkyPaint), folder())`;
  `poseAll`'s cell loop [CODE 804-822] -> `Gliders.place(rig, base, grow, sway, now, parts, cfs)` (the same single
  `workspace:BulkMoveTo` for every diver near this camera); `dropCanopy` -> `Gliders.destroy`. The open (0.5 s) and the sway
  (14 deg) stay `SkydiveConfig.Look.Canopy`'s.
- **The contract says "the canopy of Shared/SkydiveView"; the canopy is built in `Controllers/SkydiveController.buildCanopy`
  from `SkydiveConfig.Look.Canopy`; `SkydiveView` only poses the body [CODE].**
- The films show no glider (it opens in the dive) [MINE]; the module serves the dive and the shop.

### G5. No sale outside the shop

- `MissionService.onTalk` [CODE 2027]: the sale block (2060-2073: JETT's card with `price` while the player owns no
  parachute) is REMOVED: JETT offers LEAP OF FAITH as any giver does (`offerFor`) [COORD].
- `MissionService.acceptSale` (2114-2143) and `onAccept`'s `Shop.OfferId` branch (2146-2150) are REMOVED. An ACCEPT that still
  carries `Shop.OfferId` (a client holding an old card) gives `needGlider` when no glider is owned, else nothing [MINE].
- `MissionService.onAccept` [CODE 2171-2177]: `m.needs == "parachute"` (the internal id stays [COORD]) and not owned ->
  `notice(player, "needGlider")` (was "buyFirst") and return. Nothing else happens.
- `SkydiveService.tryLaunch` [CODE 1063-1078]: not owned -> `tell(player, "needGlider")` once per stop (the arm's `done`), and
  nothing else (was Net "offer"). REMOVED: `SkydiveService:buy`, `onBuy` (1081-1104), the "buy" word in `onSkydive` (ignored).
  The pad's arming ring stays (it says "hold still"); the notice comes at its end.
- D removes the pad's card: `SkydiveController`'s "offer" branch and `SkydiveController.buy`; `SkydiveHud`'s card (220-248),
  `bindBuy`, `BUY_ACTION`.
- **The notice** (U): `NoticeConfig.Reasons.needGlider = { text = "YOU NEED A GLIDER", icon = "glider", fallback = "shop" }`
  and `UI/Notice.show` [CODE 151]: when `ProgressConfig.Icons[icon]` is `""`, it uses `ProgressConfig.Icons[fallback]`: the
  SHOP button's own art ("where": the shop) until the glider's art exists, then the GLIDER icon [MINE]. **`Lib/Notices.tell`
  drops a key NoticeConfig does not hold [CODE Notices 24]: S's "needGlider" shows only once U's row is in. Push them together.**
- The word "parachute" shown to players becomes "glider": JETT's lines (66b, R7), the kiosk's sign PARACHUTES -> GLIDERS
  (81, B16), `NoticeConfig.skyOpen` ("JUMP: PARACHUTE": read by nothing [CODE]) -> "JUMP: GLIDER" (U). Internal ids, saved fields
  and remote names keep their names [COORD].

### G6. RING RUN gives CLASSIC for good

- `Lib/AdminSky.stepFilm` [CODE 289-332]: before the film's order, `if not SD:owns(player) then SD:give(player, "Classic",
  "event") end`. `SkydiveService:give(player, id, why)` (S, new): `profile.owned.Glider[id] = true`; equipped if none is;
  `DataService:push`; `Net "AdminAbuse" "skyGlider" { id = id, why = why }`. Saved for good [COORD].
- **`SkydiveService:lend`, `SkydiveService.lentTo`, the `lent` table and AdminSky's `lend` helper and its five calls (stepFilm
  314 / 328, stepPlayer 385, finish 345, leave 222) are REMOVED** [MINE: one rule: has a glider = owns a row]. `owns` no longer
  reads `lent`.
- **The pop** (U, `AdminAbuseController` on "skyGlider"): held while a film owns the screen (`SkyIntro` / `AdminCine` set), then
  shown once: the event bar's toast line with the glider's swatch disc and "CLASSIC GLIDER", or, when the bar is not up, a small
  pill at the top centre (the Notice pill's look, a cyan tint, 2.4 s) [MINE].
- Once per account (a row can't be owned twice); an alternate account gets its own (no transfer).

---

## 2. R: RINGS, THE EVENT'S END

### R7. LEAP OF FAITH needs 20

- `SkydiveConfig.Mission.Need = 20` (a plain number; was `floor(#Rings.List / 2) + 1` = 23) [COORD].
- `66b_quests_skydive.lua` (S): `QUEST.need = 20`, `NEED_WORD = "twenty"`; JETT's `jett_sell` convo and
  `SkydiveConfig.Shop.Convo` go (G5). The lines (only JETT, 4 .. 16 words, no brand) [MINE]:
  - jett_hello: "Highest jump in the world: you start above the clouds." / "Get a glider at the shop, then my bouncer throws you up."
  - jett_offer: "Vest on. My bouncer sends you over the cloud sea." / "Fly through twenty of my rings, then land in the target."
  - jett_progress: "Twenty of my rings, then land in the target on the islet!" / "Missed? My SKYDIVE pad by the bouncer sends you up again."
  - jett_done: "Twenty rings and a landing in the target. Born to fly."
  - Its checks: need 20 = `SkydiveConfig.Mission.Need` and at most the course's 45 (was "a majority"); the lines hold "twenty",
    "glider", "target"; no "parachute", "twenty-three", "ten".
- The quest's flow is otherwise today's: 20 rings in ONE dive, the islet landing, back in the car (`SkyCar`), the clear
  [CODE MissionService.skydiveEvent 1817-1863].

### R8. RING RUN: the goal is 20; the last mark is the target landing

- `SkyConfig.Goal = 20`; `SkyConfig.goal()` returns it (`GoalPerNeed` goes) [COORD].
- **The marks** (`SkyConfig.Marks`, at = i / 10): rings 2, 4, ..., 18 pay today's nine (cash 1,000 / 2,500, Street, 7,500,
  Street, 15,000, Pro, 30,000, Pro) as today [COORD]. **Mark 10 = `{ at = 1.0, land = true, glider = "Admin", rims = true }`:
  THE ONE ROW: delete `rims = true` and the rims are no longer given** [COORD].
- New `SkyConfig.ringMarks()` = the marks without `land` (9) and `SkyConfig.landMark()` = its index (10); `isPrize(mark)` =
  `mark.land == true`; `gifts(n)` adds `glider`; `barSpec()` adds `prizeGlider = "Admin"`; `marksPassed` stays the plain count.
- `Lib/AdminSky.onDive` [CODE 255-284]:
  - "ring": counts as today; pays `min(marksPassed(rings, goal), ringMarks())`: a ring never pays the landing's mark.
  - **"land"** (an islet landing: `SkydiveService.landIslet`'s missionEvent [CODE 1247]): `if rec.rings >= goal and
    rec.paid == 9` -> mark 10: `rec.paid = 10` written FIRST, then `own(profile, "Glider", "Admin")` (equipped only if none is
    [MINE]) and `own(profile, "Rims", "SkyRing")` when the row says so, `DataService:push`, `Net "skyPaid" { from = 10, to = 10 }`.
  - "putback" (sea, ground, judge, area, time): today's put-back, DIVE AGAIN or a pad again; the count is kept (`rec.rings`
    never goes down) [COORD].
- **A dive under way at the end** [COORD for "time"; MINE: "stop" and "replaced" the same]: `finish(why)` keeps a
  `late[player] = { rec, goal, id, from }` for every member who is in an intro or a dive (`SkydiveService:isDiving`) with
  `rec.rings >= goal and rec.paid < 10`; their attributes SkyEvent / SkyRings / SkyPaid stay; their "skyOver" waits until that
  dive ends: "land" pays mark 10, then "skyOver"; "putback" / a leave: "skyOver" with what they have; at most
  `SkydiveConfig.Judge.MaxTime` s. Rings after `untilT` never count (as today). `Sky.onDive` reads `late` while `current` is nil.
- The bar (U, `UI/AdminEventBar` with the sky spec): the 10th circle = the ADMIN GLIDER in 3D (`ItemPreview "Glider"`, else its
  swatch disc) + "EXCLUSIVE"; while `SkyRings >= 20 and SkyPaid < 10` it pulses gold with the target's glyph [MINE]. The bar
  reads `n / 20`.
- The results (U, `UI/AdminRunResults.showSky`): the cash total, each crate kind, an ADMIN GLIDER card and (when given) the rims
  card. Gamepad: the OK button shows the A glyph and A / Return / B close it, for `showSky` only [MINE: MONEY RUN's results
  untouched].

### R9. LAND IN TARGET (the quest and the event)

D, `UI/SkydiveHud`:
- **When:** in a course dive, once per dive, when `view.quest and view.rings >= view.need` (this dive's count against Need) or
  `SkyEvent == true and SkyRings >= SkyConfig.goal() and SkyPaid < SkyConfig.landMark()`.
- **THE PROMPT:** a gold pill (fill 255,196,40; stroke 150,104,10 on its edge; dark ink 40,26,0) with the bull's-eye glyph and
  the words **LAND IN TARGET** [USER's words], centred at 34 % of the safe area's height; pops in 0.3 s (Back), holds 2.4 s,
  then shrinks over 0.35 s toward the target marker. The sting `targetSting` with it.
- **THE STANDING MARKER:** from then on the islet's bull's-eye marker (`stepTarget`) is gold and pulses; under the cloud band
  as today (the islet can't be seen above it); above the band a gold edge arrow toward the islet's bearing [MINE].

---

## 3. D: THE DIVE

### D10. The glider opens and closes at any height, any time

- `SkydiveConfig.Canopy` (S): `OpenMaxY` and `CutMinY` REMOVED; `Cooldown = 0.35` (the debounce) [COORD]; `AutoOpenY = 220`
  stays; NEW `AutoOpenH = 60` [MINE]. `Judge.OpenSlack` REMOVED.
- `Shared/Skydive` (S):
  - `canOpen(d) = d.phase == "fall" and (d.cutAt == nil or d.t - d.cutAt >= Cooldown)`;
    `canCut(d) = d.phase == "canopy" and (d.openAt == nil or d.t - d.openAt >= Cooldown)`.
  - **THE AUTO-OPEN RULE:** `Skydive.step` [CODE 363-410] opens by itself at `floor = d.floor or Canopy.AutoOpenY` only
    `if not d.noAuto` (the in-step crossing search kept). NEW `Skydive.markSwitch(d)`: called by every hand switch; sets
    `d.noAuto = true` when `d.p.Y <= floor`. So a diver who never touched the switch below the floor opens there by itself; a
    diver who closed (or opened) it by hand below the floor is left alone [COORD]. `newDive` adds `floor = nil, noAuto = false`.
  - **D's client sets `d.floor` every frame** from ONE ray down (length 300) [MINE]: a course dive `max(AutoOpenY, the ground
    under the body + AutoOpenH)` (the islet and the sea keep today's 220; over Cloud Nine's deck at 420 or a roof it opens 60
    over it); a free dive `the ground under the body + AutoOpenH` alone (AutoOpenY is world height: most free dives start under
    it and would open at once). Nothing under the ray: the course dive's 220, the free dive's last floor.
- **A FREE-FALL TOUCH-DOWN** [MINE]: a landing like any other. The rig's teardown takes the speed off (at most 16 across, 20
  down [CODE TEARDOWN_FLAT / TEARDOWN_DOWN]); the body stands where it touched; the game has no fall damage. A course dive: on
  the islet = `landIslet` (counts for LAND IN TARGET and the quest); the sea or the ground = today's put-back. A free dive: it
  ends there (D14).
- **Server** (S, `onSkydive` 1499-1549): "open": the height test (1524-1528) REMOVED; "cut": the `CutMinY - 25` test REMOVED;
  both keep the debounce with `SLACK = 0.1` (was 0.4: it must stay under the 0.35 debounce) [MINE]; a hand switch from a root at
  or below `AutoOpenY` sets `st.noAuto`; `judge`'s fallback auto-open (1423-1425) runs only when `not st.noAuto and not st.free`.
- **The judge's time-out: `Judge.MaxTime` 540 -> 1500 s.** The slowest honest glide from the top: the glider opened at 10,003 and
  braked all the way: (10,003 - 25) / `BrakeDown` 7 + 25 / `FlareDown` 3 = 1,434 s [CODE Canopy numbers] + margin.
  `Judge.MinSink` 2 holds (the brake sinks 7).
- The HUD's padlock and `view.locked` / `view.low` go (D: SkydiveController 459-461, SkydiveHud 284-304 and 933-941).
- The course dive's `Area` box stays: a diver who opens high and drifts out of it is put back ("area"), as today [MINE].
  (With the canopy's 70 deg/s turn a glider circles in 66 studs; the box is 1,300+ round the course.)

### D11. The glider button

One round button, sized in the HUD's units (section 7), its picture says what a press does [COORD]:
- **OPEN** (free fall): a cyan face (the SKY DIVE family: top 168,242,255 -> bottom 58,196,240 [CODE buildScreen 281-284]), a
  darker lip, a soft shadow, the canopy glyph (a dome, three lines, the jumper: the SKY DIVE button's own drawing [CODE
  314-336]) with two small arrows pointing OUT; dark ink 8,40,58.
- **CLOSE** (under the glider): an amber face (255,186,70; lip 140,100,38; ink 70,36,0), the same glyph with the arrows pointing
  IN.
- The device's own control on it: keyboard a SPACE keycap under the glyph; gamepad the A image (`UIKit.padImage(ButtonA)`);
  touch: the button itself (no glyph). No words [COORD].
- It dims for the 0.35 s debounce only. The key binding stays `SWITCH_ACTION` (Space, ButtonA) [CODE bindSwitch 197-208].
- **Touch placement:** CLEAR of Roblox's jump button and the thumbstick [COORD]: centred on the jump button's x, its bottom 12
  units above the jump button's top (read from `TouchGui.JumpButton`'s Absolute* as `alignSwitch` does today, every 0.5 s); when
  the jump button is hidden, at the place it would be. (Today the switch sits ON the jump button [CODE 516-553].)
- **Keyboard / gamepad placement:** at the bottom, its centre 200 units right of the screen's centre, on the readout's baseline.

### D12. The HUD

- **The controls' cross is removed on every device** (SkydiveHud: `cross`, `keys`, the four words, `drawGlyphs`' first half,
  their branch in `step` 909-926; `view.first`'s words) [COORD].
- **THE READOUT:** one pill at the bottom centre: [down chevron] the height in metres | [ring glyph] got / need. In the event:
  the event's `SkyRings / 20`; outside it this dive's count / Need (as today); a free dive: the height alone [MINE].
  Reached = the glyph filled, both cyan (today's rule).
- **ONE RATIO:** SkydiveHud's ScreenGui gets a root Frame with a UIScale = `UIController`'s `ui.scale` (re-read on every
  AbsoluteSize change, as the panel does [CODE AdminAbusePanel 544-565]); every size below is in the HUD's units (the design
  sizes 844 x 390 on phones, 1280 x 720 else [CODE UIController._resize 448-453]); tablets use `ui.tabletK` / the round
  buttons' 1.3 as the HUD does. Screen-space reads (`stepTarget`, `stepRing`) divide by the scale. The numbers: section 7.
- DIVE AGAIN, the next-ring marker, the target marker, LAND IN TARGET: in the same units (section 7).

### D13. More sound in the dive

- **The table** (S writes it, ids 0; the coordinator fills and measures them): `SkydiveConfig.Sfx = { [name] = { id = 0,
  volume, pitch, loop, start } }`. A row with id 0 plays nothing and nothing breaks [COORD]. Names, what each must sound like,
  length, loop: `reports\V5_sounds.md`.
- **The player** (D, NEW `Shared/SkySfx`): pooled Sounds through the SoundGroup RoadsterSfx [CODE boostSound 157-160]; API in
  section 9.
- **The dive's soundscape** (D, SkydiveController): `windFall` loop in free fall: volume 0.25 + 0.75 x speed / (Down x DiveMul),
  pitch 0.8 + 0.4 x the same share; a flare (lean < -0.5) x 0.6; under the glider `windCanopy` (0.15 + 0.35 x the forward
  share) + `flutter` (0.3 + 0.5 x the same); written only when a value moves by 0.02 or more (no per-frame allocation).
- **One-shots:** `gliderOpen` (the switch or the auto-open), `gliderClose` (a close); a ring by its kind: S adds to each
  `Rings.Kinds[k]` an `sfx` and a `pitch`: big / easy / breakout / canopy -> `ringSoft`; slalom / hard / gate / gap / mover ->
  `ringSharp`; chain -> `ringChain` (pitch +0.06 a ring down the chain) [MINE]; the ring's old boost sound (FeatureConfig.Effects
  [CODE 139-166]) plays when the kind's row has id 0; `cloudBand` once per pass through the white-out (SkydiveSkyController,
  when the white goes over 0.5); `landSoft` (a glider landing) / `landThud` (a free-fall touch-down); `targetSting` (R9).

### D14. Skydive + glider ANYWHERE: the free dive

- **The trigger is already wired** [CODE]: `CharacterService.onExit` (669-709) asks `SkydiveService:canBail(player, car)` for
  every driver's EXIT and calls `bail` when it says yes. Nothing changes in CharacterService.
- `SkydiveService:canBail` (S): inside `JumpZone`: today's course bail, unchanged (and `scanEdge`'s auto-bail) [COORD].
  Outside it: **THE FREE DIVE** when all hold: owns a glider; `blockedStart(player, car, true)` passes (the STATES: off, busy, car,
  chase, race, tutorial, arrest, passenger [CODE 489-545]); no film (`SkyIntro`, `AdminCine`); not in MONEY RUN (`AdminEvent`)
  or the CIA run (`AdminRun`) [MINE: the two older events keep EXIT exactly]; **in the air = nothing solid within
  `Free.AirProbe` = 16 studs under the chassis's centre** (one ray, water counts as nothing, as `airborne` [CODE 468-473])
  [MINE]. Anything else: today's EXIT. **A player without a glider gets today's EXIT, unchanged.**
- `SkydiveService:bail` for a free dive (S): the radio carried (`RadioService:carry`); `CS:unseat(player, nil, true)`; the body
  put at the chassis's frame x `Free.Out` = (0, 4.7, -1) (over the roof) with the car's velocity + `Free.Up` 8 studs/s up; **the
  car is NOT despawned** (it flies on as an empty car does today); `dives[player] = newDiveState(...)` with `free = true` and
  `car = <the car>` (so `judge`'s "another car" rule [CODE 1356-1361] leaves it alone); attributes `Skydive = "Fall"`,
  `SkyPaint`, `SkyGlider`, **`SkyFree = true`**; `focus(player, false)` (never the far focus [CODE askGround header]); the ground
  asked for at once (low: today's `bail` rule [CODE 676-679]); `vestOn`; `countDive`; `Net "Skydive" "start" { pos, vel, look,
  hint, total = 0, need = 0, auto = false, free = true, glider }`. **No missionEvent**: the quest and RING RUN never hear a free
  dive [MINE].
- **What the server judges in a free dive** [COORD: speed plausibility only]: `Skydive.plausibleStep` (teleport, fast, rise) and
  `Skydive.sinking`; no rings; no `Area` box: the world's bounds = the Map's attributes `WorldMin` / `WorldMax` (x, z, and y
  only below) [CODE VehicleService.worldBounds 142-176 reads the same]; `MaxTime`; no server auto-open. A strike-out, the bounds or
  the time: **the dive just ends where it is** (`endFree`): no put-back, no placing [MINE].
- **Its end** (S, `endFree(player, st, why)`): a touch-down (`Skydive.classify`: islet, sea, ground; or the client's "land" + 1 s
  with nothing found) or the judge: `clearAttrs` (Skydive, SkyPaint, SkyGlider, SkyFree), `vestOff`, `radioBack`, focus off,
  `Net "Skydive" "end" { result = "free", where }`. The body stands where it touched (a roof, the ground); in water it swims:
  the game has no rule for a body in the sea [CODE: none found].
- The car meanwhile: VehicleService's sanity leaves a diver's car alone while `Skydive` is set [CODE 1169-1182]; after the
  landing its rules run again (in the sea 1.5 s -> returnToRoad; out of bounds -> returnToRoad). The same end as today, a
  little later.
- `SpawnGuardController` exempts a body while `Skydive` is Fall / Canopy [CODE 57-68]; the body moves 4.7 (under its JUMP 30).
- The client (D): "start" with `free = true`: the same rig, camera and glider; `d.floor` = the ground under the body + 60 (it
  free-falls, then opens by itself 60 over what is under it, unless the switch was touched below that; an exit already under
  60 opens at once: a short glide down); no ring count, no target, no next-ring marker; the readout shows the height alone.

---

## 4. B: THE BOUNCER, THE PADS' BOARDS

### B15. A car driven into the bouncy castle

**Why not a plain launch plate [CODE]:** a RaceLaunch push is capped at `LAUNCH_MAXACC` 420 studs/s^2 and `LAUNCH_FRAME_DV` 21
studs/s a frame (RaceFeatureController 84-92); turning a 258 studs/s car around before the castle takes 54+ studs at 30 fps: it
would hit the castle's solid parts (they stay solid [CODE 81: "a car cannot drive through the castle"]) and wreck. **The nearest
workable thing: a RaceLaunch zone of a new kind, a KICK** (the driver's client sets its own car's velocity at once and tells
AChassis/Arcade it is its own change, so Arcade's impact rule [CODE Arcade 680-693] never sees it) **with a SOFT LANDING.**

- **The zone** (S, `81_skydive_launch.lua` "apply", in `Map.MXLand.Skydive2.Bounce`): ONE Part "BounceZone": tag `RaceLaunch`,
  Transparency 1, CanCollide / CanQuery / CanTouch false, size 30 x 10 x 6, its middle plane ON the castle's front face: centre
  (2000, 425.4, 5361.2) (the footprint's near edge [CODE `Intro.Bouncer`]), LookVector +Z (the way a car drives in).
  Attributes (from `SkydiveConfig.Bounce`, the one table): `LaunchV = -30` (back north), `LaunchU = 250`, `LaunchTime = 0`,
  `MaxAngle = 55`, `MinSpeed = 30`, **`Kick = true`, `KickGap = 0.3`, `SoftLand = 18`, `SoftAcc = 1260`, `Bounce = "castle"`**
  [MINE all].
- **The kick** (D, `Controllers/RaceFeatureController`): for a zone with `Kick`, the crossing is detected AHEAD: in the frame
  before the car's nose (chassis centre + half its length along the arrow) would pass the plane (`nose + v dt >= -KickGap`), moving
  along the arrow within MaxAngle at MinSpeed or more, the chassis inside the box's X / Y half sizes. Then: the velocity
  `arrow x LaunchV + Y x LaunchU` (sideways 0) is set AT ONCE on EVERY assembly of the car (the chassis's and each wheel's: the
  wheels hang on constraints, and a chassis set alone would yank the suspension) [MINE];
  `DriveController.sim().arcade.lastVel` = the same (Arcade sees no change: no impact, no crash sound, no wreck) and
  `.blockUntil = now + 0.6`; the kicks cleared; the zone's 1.5 s cooldown; `BouncerController.kicked(zone)` (the castle at once
  on this client). (RaceFeatureController already reads `DriveController.sim()` and writes into its arcade state: the
  column's `tilt.yaw` [CODE 828-835]: no AChassis file changes.)
- **The soft landing** (D, the same file; attribute `SoftLand`): from the kick until the tyres touch (or 12 s): while falling, one
  ray down a frame (length = need + 20); when the height left <= need = (vy^2 - SoftLand^2) / (2 (a - 90)) + |vy| dt + 1, with
  a = min(SoftAcc, 21 / dt), the car is pushed up by a (its weight held) until it sinks at SoftLand, then held at that to the
  touch [MINE]. Every frame's change is at most 21 studs/s (under Arcade's ImpactMin 22 [CODE DriveConfig 677]): no impact; the
  touch-down 18: no wreck (WreckSpeed 60 [CODE DriveConfig 97]).
- **A zone with neither attribute runs exactly as today** (the G2 replay `tools\g2_check.luau` gives the same force frame for
  frame).
- **The numbers** (`v5_bounce_sim.py`; gravity 90 = AChassis GravComp [CODE DriveConfig 130]; entry 30 .. 258 studs/s at 60 / 30
  / 20 fps): the kick with the nose 1.3 .. 5.6 short of the castle; **apex 341 .. 345 studs over the runway** (y 763 .. 767);
  **air time 5.8 .. 6.2 s**; **lands z 5,161 .. 5,178**, 175 .. 190 back north on the runway (z 5,100 .. 5,400); the fastest fall
  239 studs/s; the brake starts 29 (60 fps) / 62 (30 fps) / 99 (20 fps) studs over the deck; touch-down 18 studs/s; at most 21
  studs/s change in a frame. **The biggest bounce in the game by ten times**: the next highest launch is an activity pad's U 77
  (apex 33 studs) [data: `tools\g2_data\parts.json`], the bay jumps' U 44 (apex 11) [CODE 82].
- **The server lets it be** [CODE VehicleService.sanity 1248-1259]: the rise averaged over its 1 s window is 205 studs/s, under
  `max(MaxRise 170, cap x 1.45 + 70)` = 305 or more for every car; the apex y 767 is under `WorldMax` y 960.
- **Pad 1 still works** (z 5,335 .. 5,357): a car stopped on it is under MinSpeed; one rolling on under 30 studs/s bumps the mat
  as today.
- **The castle on every client** (D, NEW `Controllers/BouncerController`): the driver's own client at the kick; every other
  client when a car of `workspace.Cars` within `SeeNear` 45 studs of the castle's front climbs at `SeeRise` 150 studs/s or more
  (looked at 10 times a second while a car is within 120 studs; else nothing); once per castle per 1.5 s [MINE]. **The squash is
  the film's own curve**: `SkydiveIntro.squashAt(s)` (F's), its press-in sped up (s' = 3 s up to the film's deepest 0.32, then
  s' = 0.32 + (s - 0.107)), applied as the film's `poseCastle` does (the mesh's local Size and CFrame; put back exactly)
  [CODE SkydiveIntroController 1579-1601]; never while this client's own film is up (`SkydiveIntroController.active()`).
  **Sounds:** `castleBoing` + `castleAir` at the mat, `whooshUp` at the car, `airBrake` as the brake starts, `bounceLand` at the
  touch (V5_sounds.md).
- **The film's own bounce is unchanged** [COORD].
- Farming: 6 s of air gives the AIR multiplier as any jump (x1.5 cap, 0.75^n for repeats within 30 s [CODE ChaseConfig 1539]) on
  driving income only: no new pay.

### B16. The pads' SKYDIVE boards

**Today** [CODE 81 929-937]: BillboardGui "Label", 18 x 4.5 studs, `StudsOffsetWorldSpace` (0, 15, 0) over the pad's disc,
MaxDistance 700, AlwaysOnTop false. Pad 1 at (2000, 420.4, 5346): the board spans y 433.2 .. 437.7, 15.2 in front of the castle,
whose top is y 436.3 (the 18.42 mesh sunk 2.5 = **15.9 over the runway, not 18**): the board sits in the castle's own top band,
so behind a car it reads as stuck in the castle's front.

**New** [MINE]:
- **Pad 1:** `StudsOffsetWorldSpace` (0, 26, -7): y 444.2 .. 448.7, 7.9 over the castle's top, 22.2 in front of it: against
  the sky from the runway.
- **Pad 2 (the islet):** (0, 20, 0): y 18.2 .. 22.7 over the islet's top; the car slots keep 21 from the pad [CODE IsletPad].
- **Both:** AlwaysOnTop **false** (a world sign: in the scene, hidden by what really stands in front, never drawn through walls);
  MaxDistance 700 -> **420** (the boards are for drivers on the runway and the islet; from far off a studs-sized board is a
  speck over whatever stands between); LightInfluence 0.
- 81's "check" adds: nothing of the map (but the pad's own parts) inside a 20 x 6 x 4 box round each board.
- **The kiosk** (31_skyshop.lua's sign: a SurfaceGui "Words" on a part over the awning, not a billboard [CODE 31 324-358]): 81
  "apply" sets its TextLabel to **GLIDERS** (attribute `TextWas` keeps "PARACHUTES"; "undo" puts it back) [MINE].
- **Not checkable without the place:** JETT's board (the Missions talk board, drawn over walls by design: its height over JETT
  and whether it meets the kiosk's awning sign), the props round each pad (81's check measures them), the sign read from the
  avenue.

---

## 5. F: THE FILMS (`Shared/SkydiveIntro`, `Shared/SkydiveIntroClips`, `Controllers/SkydiveIntroController`)

### F17. The cuts

| cut | shots (s) | to the hold |
|---|---|---|
| **full** (LEAP OF FAITH, first time) | A1 2.2, A2 2.0, A3 1.8, A4 2.0, **G 3.2**, B 2.6, C 2.0, D1 2.4, D2 2.0 | **20.2** (`Intro.Cuts.full` 17.0 -> 20.2) |
| **event** (RING RUN's PLAY) | E2 3.2, **E4 2.4 (re-timed)**, A1 2.2, A2 2.0, A3 1.8, A4 2.0, **G 3.2**, B 2.6, C 2.0, D1 2.4, D2 2.0 | **25.8** (`Intro.Cuts.event` 19.2 -> 25.8) |
| run / bounce / jets | unchanged | 9.0 / 7.0 / 6.0 |

`Intro.Cuts` is S's file (the server's hold times follow it: `holdAt`, `SkyConfig.fromFor`, the panel's PLAYING light all read
it [CODE]); F's `SkydiveIntro.sums()` must equal it.

**E1 and E3 go** [COORD]: `Shots.E1 / E3`, `Cam.E1 / E3`, `N.Event.E1 / E3`, `ScreenFace`, the call card (`callCard`,
`callHead`, `buildCall`, `ctx.screen`, the CenterScreen measuring in `build`), `Clips.Call` and `seat(ev.call)`, their cues.
**E2 stays as it is** [COORD].

**E4 does NOT join as it is** [CODE]: it runs into B's flying start (`N.EventRun`: z 4,991.5 at 120 into the mat). With the
gear-on after it, **E4 brakes to a stop at the runway's head**: along x 2000 from z 4,984 at 120 studs/s to rest at
`Car.Runway` z 5,128 over its 2.4 s (z = 4,984 + 120u - 25u^2); the convoy stops in a row behind it (gap 18, lanes +-8) and is
gone from A1 on; the lens moved so the car stays 9 % or more of the frame (F's GUESS, e.g. eye (2030, 427, 5000) -> (2024, 425,
5104)). `N.EventRun` and B's flying start go: **B is the run cut's B in every cut** (from z 5,128 at 15 -> 120), so C, D1, D2 and
the hold are identical in every cut.

**The gear-on in the event cut** is shot at the runway's head: the set is FIXED there (the car at `Car.Runway`, facing the
bouncer; the copy at `BodyInCar`; the vest on the bonnet), not `placeSet`'s search [MINE]. The quest's full cut keeps
`placeSet` (where the player stands).

**THE NEW SHOT G "GET IN"** (3.2 s, both cuts, at the set) [COORD shot; MINE every number, GUESSES]:
- 0.00 .. 0.95 the standing copy, continuing the vest take's last frame (`Clips.vest` at 8.0: turned 80 deg, the first step),
  walks round the nose's left corner to the driver's door: 3 steps, about 8.2 studs (from `BodyInCar` (-1.5, 0, -9.3) to
  (-5.0, 0, 0.2) in the car's frame), facing the car at the end.
- 0.95 .. 1.35 the door opens the way that car's doors open: `Visuals.animate(car, dt, { doors = "Open", doorStyle =
  look.DoorStyle })` [CODE: the DoorState / DoorStyle path CarVisualController 912-917]; a body whose doors don't animate:
  nothing moves (the copy gets in).
- 1.35 .. 2.05 it turns its back to the seat and sits: the standing rig's new clip `Clips.getIn` ends EXACTLY in the seated
  copy's pose at the seat's frame (DriverPose's seat base + the seat take at that instant, `BodyKits.seat(body)`); at 2.05 the
  seated copy is shown and the standing one hidden (THE SWAP: every limb part within 0.05 studs, by forward kinematics).
- 2.05 .. 2.45 the door shuts. 2.45 .. 3.20 the engine starts: the starter, the body rocks 0.6 deg / 0.05 studs, the car's lights
  on (`thrust` 0.2); the hands on the yoke.
- The lens: the car's frame, eye (-11.5, 3.6, -7.5), at (-3.2, 2.6, -0.4), FOV 48, a 6 % push; the copy, the door and the whole
  car in frame.
- G -> B: the quest's cut jumps place (the set -> the runway, as A4 -> B today); the event's is the same place (the runway's
  head). B starts at 15 studs/s: a cut on the action.

**The driver copy:** seated in E2 / E4 WITHOUT the vest (it goes on in A) [MINE]; hidden from A1 to G's swap; from the swap on
with its vest (`s.seatVest`) as today. The seat take (`Clips.seat`) starts at E2 (event) or at the swap (full); the same
instant on both sides of every cut.

**FK at every cut** [COORD]: E2 -> E4 (seated, both), E4 -> A1 (a different framing and a time jump: the seated driver far and
small, then an insert of the bonnet: no limb seen on both sides), A1 .. A4 (one take), A4 -> G (one take), G's swap, G -> B, B -> C
.. as today. The check measures every limb at every cut and the swap.

### F18. Sound for every shot from E2 on

The rows are `SkydiveConfig.Sfx`'s (S); F maps them in `SkydiveIntro.SoundRows`: `{ sfx = "<name>", from = "<CineSounds row>" }`:
the Sfx row when its id is not 0, else today's CineSounds row (`from`), else nothing [MINE: the film never goes silent while the
ids are being found]. CineAudio's row is `{ id = "rbxassetid://" .. id, volume, pitch, loop, timePos = start }` [CODE CineAudio
112-126]. Per shot what plays when (film seconds) and the hand-over between shots: `reports\V5_sounds.md` section 3.

**THE FLOW RULES** (F's check proves them): each loop's level at a shot's first moment equals its level at the previous shot's
last moment (the mix keys in `mixFor`); no loop jumps by more than 0.15 in 0.1 s; at every moment at least one loop is at 0.15 or
more (no silence); a one-shot is never stopped by a cut (its tail plays out); a cue falls at least 0.05 s after a cut.

---

## 6. A: THE ADMIN PANEL (`Client/UI/AdminAbusePanel.lua`)

**Today** [CODE]: 440 units wide (`PANEL_W` 43), header 46; its UIScale from `Panel.fitFor(screen, rows)` (327-334: clamp(min(W /
470, H / 585), 0.72, 3.2), lowered until every row fits, never under 0.72; then the rows scroll); dragged by any part that is no
control (`dragZone` 144-166), `dragOffset` px from the screen's centre, not kept; the ScrollingFrame "Scroll" with a 4-unit bar
in `C.dim` (425-428); the sections in `Config.Panel` order (LayoutOrder = i, 432-437).

**New** [MINE all, but the three asks [USER] and "saved, checked on the server, the admin only" [COORD]]:
- **(a) SIZE: a corner grip** (bottom-right, 26 x 26 units, three diagonal lines in `C.dim` on a raised square, its hit area at
  least 44 screen px). Dragging it right / left changes the panel's SCALE: `k` (the size multiplier on `fitFor`'s scale)
  between 0.6 and 1.6, the panel's edge following the finger; dragging it down / up changes the visible HEIGHT `h` (units)
  between the header + 2 rows (about 160) and all rows; the rows scroll inside. `keepOnScreen` [CODE 133-141] after each move.
- **(b) SCROLL:** the wheel and touch as the ScrollingFrame gives them; **the bar visible**: `ScrollBarThickness` 8 units,
  `ScrollBarImageColor3` = `C.silver`, `ScrollBarImageTransparency` 0.15, `VerticalScrollBarInset` = ScrollBar (no row under the
  bar); a gamepad's right stick scrolls while the panel is open (700 units/s at full tilt).
- **(c) ORDER:** each section's title line gets a grip at its right end (2 x 3 dots, 18 x 22 units; hit area 44 px): press and
  drag up / down: the card lifts (its lip deeper, a 0.5-transparent copy follows the pointer), a 3-unit cyan line shows where it
  will drop; release: the LayoutOrders rewritten. Without a pointer (the last input a gamepad): two 22-unit arrow buttons (up /
  down) beside the grip, selectable; A moves the section one place.
- **(d) KEPT between sessions:** `profile.adminPanel = { ax, ay, k, h, order }` (ax / ay = the panel's centre as a share of the
  screen 0 .. 1; k; h = units, 0 = every row; order = the section ids). Sent at each drag's end / arrow press, at most once a
  second: `Net.send("AdminAbuse", "panel", { ax, ay, k, h, order })` (the existing remote, rate 8 [CODE NetDefs 70]; a new
  command word; Net checks only the first argument's type [CODE Net 92-107]). **Server** (S): `commands.panel(player, data)` in
  `AdminAbuseService`, behind `onCommand`'s `isAdmin` [CODE 778-783]: finite numbers clamped (ax, ay 0 .. 1; k 0.6 .. 1.6; h 0 or
  120 .. 4000); order = known `Config.Panel` ids, no duplicate, at most 40; `profile.adminPanel = <clean>`; no push (the client
  holds it); DataService keeps the field as stored [CODE 393-406]. **Client:** at `build` the panel reads
  `UIController.profile.adminPanel` (the Profile push carries every field [CODE DataService.push 452]); unknown ids are dropped,
  new rows appended in `Config.Panel` order.
- Nothing of the commands changes [COORD]. Phones: the 0.72 floor and the scroll stay; every grip's hit area 44 px or more.

---

## 7. DEVICE LAYOUT: THE NUMBERS PER DEVICE CLASS

**Units:** the HUD's own (UIController._resize [CODE 443-494]): the gui = the safe area (CoreUISafeInsets, under Roblox's top
bar); phone = its short side under 520; design 844 x 390 (phone) or 1280 x 720; scale s = clamp(min(w / dx, h / dy), 0.5, 3.2);
a TV (IsTenFootInterface, not a phone) x1.15; tablets (touch, not phone): `tabletK` 1.5 for the HUD's touch things, 1.3 for its
round buttons [CODE Hud 2083-2088]. **Every element of the dive, the film's two buttons and DIVE AGAIN are sized in these units
and multiplied by s: ONE RATIO with the game's HUD.** The touch glider button IS the BOOST button's size (ratio 1.0).

| element (units) | phone (touch) | tablet (touch) | PC (keyboard) | TV (gamepad) |
|---|---|---|---|---|
| readout: height / text | 34 / 22 | 60 / 39 | 40 / 26 | 40 / 26 |
| readout: bottom offset | 6 | 10 | 10 | 10 inside the title-safe frame |
| glider button | diameter 84 (= BOOST), above Roblox's JUMP: centre x = JUMP's, bottom = JUMP's top - 12 | diameter 109 (84 x 1.3), the same rule | diameter 76; centre 200 right of the screen's centre; bottom = the readout's | as PC, the A image |
| its key glyph | none | none | SPACE keycap 24 | A image 30 |
| LAND IN TARGET: height / text, centre | 46 / 24 at 34 % | 56 / 30 at 34 % | 56 / 30 | 56 / 30 |
| next-ring marker | box 60, 46 from the safe edge | the same | the same | the same, inside title-safe |
| target marker | 40 | 52 (x1.3) | 40 | 40 |
| DIVE AGAIN: face / bottom | 150 x 54 (+5 lip) / 52 | 195 x 70 (x1.3) / 18 | 184 x 64 (+6) / 56 | 184 x 64 / 56, the L3 image |
| film: SKY DIVE | 256 x 60 (+5) | 348 x 78 (+6) | 348 x 78 | 348 x 78, the A image |
| film: SKIP pill / its corner | 34 tall, 12 in / 8 down | 40, 18 / 12 | 40, 18 / 12 | 40, inside title-safe, the B image |

Title-safe on a TV: 5 % a side (96 / 54 px at 1080p) [MINE]; every TV element sits inside it; every action is on a pad button
with its glyph shown; nothing needs a pointer (the film's SKIP B, SKY DIVE A, the glider A, DIVE AGAIN L3, the results' OK A).

**In pixels** (`v5_layout.py`; ASSUMED insets: the top bar 36 px on phones, 58 on tablets / PC; notches 47 (844) / 59 (932) a
side and 21 at the bottom; iPad Pro 20 at the bottom; the builders read the real ones at run time):

| device | s | readout (w x h px) | glider (px) | LAND IN TARGET (px) | checks |
|---|---|---|---|---|---|
| iPhone SE 667 x 375 | 0.790 | 205 x 27 | 66 | 238 x 36 | inside, clear of cash / map / JUMP |
| iPhone 12-14 844 x 390 | 0.854 | 221 x 29 | 72 | 258 x 39 | ok |
| iPhone Pro Max 932 x 430 | 0.956 | 248 x 33 | 80 | 289 x 44 | ok |
| Android 640 x 360 | 0.758 | 196 x 26 | 64 | 229 x 35 | ok |
| iPad 1024 x 768 | 0.800 | 350 x 48 | 87 | 286 x 45 | ok |
| iPad Pro 1366 x 1024 | 1.067 | 467 x 64 | 117 | 381 x 60 | ok |
| PC 1920 x 1080 | 1.419 | 427 x 57 | 108 | 507 x 79 | ok |
| TV 1920 x 1080 | 1.725 | 519 x 69 | 131 | 616 x 97 | ok (title-safe) |

**The event's bar and results card, the notice** (U): the RING RUN bar is MONEY RUN's bar with the sky spec [CODE
AdminEventBar]; MONEY RUN's bar and results must not change by a hair [COORD], so any layout fix is a field of the sky spec:
its width at most 92 % of the safe width on phones, at most 560 units elsewhere, its top under the top bar (inside title-safe on
a TV); the results card inside 90 % of the safe area, OK with the A glyph on a gamepad (R8). The notice keeps UI/Notice's own
place (top centre, under the HUD's top row and any bar [CODE Notice 77-113]).

---

## 8. INTERFACE (one table)

| kind | name | written by | read by | values |
|---|---|---|---|---|
| saved | `profile.owned.Glider[id]` | GarageService (buy), SkydiveService (`give`, the migration), AdminSky (the landing) | all | true |
| saved | `profile.equipped.Glider` | GarageService (equip), SkydiveService (`give` / migration when none), AdminSky (when none) | SkydiveService.gliderOf, Garage | a row id |
| saved | `profile.skydive.chute` | (kept as stored) | the migration | true = owns CLASSIC |
| saved | `profile.adminSky` | AdminSky | AdminSky | as today; `paid` 10 = the landing paid |
| saved | `profile.adminPanel` | AdminAbuseService `commands.panel` | AdminAbusePanel | `{ ax, ay, k, h, order }` |
| player attr | `SkyGlider` | SkydiveService (every dive's start; cleared with SkyPaint) | SkydiveController (every client) | a glider id |
| player attr | `SkyFree` | SkydiveService (free dive) | SkydiveHud, SkydiveController | true |
| player attr | `Skydive`, `SkyPaint`, `SkyIntro`, `SkyCar`, `SkyArm`, `SkyPad` | as today | as today | unchanged |
| player attr | `SkyEvent`, `SkyRings`, `SkyPaid` | AdminSky (late landers keep them until their dive ends) | SkydiveHud, AdminAbuseController, ChaseService | unchanged names; SkyPaid 10 = landed |
| state attr | `SkyGoal` | AdminSky | the bar | 20 |
| remote word | Skydive ToServer "buy" | (ignored) | | removed |
| remote word | Skydive ToClient "start" | SkydiveService | SkydiveController, SkydiveIntroController | + `free` (true), + `glider` (id) |
| remote word | Skydive ToClient "end" | SkydiveService | SkydiveController | result + "free" |
| remote word | Skydive ToClient "offer" | (never sent) | | removed |
| remote word | AdminAbuse ToServer "panel" | AdminAbusePanel | AdminAbuseService | `{ ax, ay, k, h, order }` |
| remote word | AdminAbuse ToClient "skyGlider" | SkydiveService `give` | AdminAbuseController | `{ id, why = "event" }` |
| remote word | AdminAbuse ToClient "skyPaid" / "skyOver" | AdminSky | AdminAbuseController | as today; "skyOver" + `glider` when paid |
| notice key | `needGlider` | SkydiveService, MissionService (send) | UI/Notice | "YOU NEED A GLIDER", icon glider, fallback shop |
| config | `Config.Cosmetics.Glider`, `Config.AnimPalettes.gliderNeon`, `newProfile`'s default rule | S | all | G1 |
| config | `SkydiveConfig.Mission.Need` | S | all | 20 |
| config | `SkydiveConfig.Canopy` | S | Skydive, D | `Cooldown 0.35`, `AutoOpenY 220`, `AutoOpenH 60`; no OpenMaxY / CutMinY |
| config | `SkydiveConfig.Judge.MaxTime` | S | SkydiveService, AdminSky (late) | 1500; no OpenSlack |
| config | `SkydiveConfig.Free` | S | SkydiveService | `{ AirProbe = 16, Out = (0, 4.7, -1), Up = 8 }` |
| config | `SkydiveConfig.Bounce` | S | 81, BouncerController | `{ Centre (2000, 425.4, 5361.2), Size (30, 10, 6), V -30, U 250, MinSpeed 30, MaxAngle 55, KickGap 0.3, SoftLand 18, SoftAcc 1260, SeeNear 45, SeeRise 150, Again 1.5 }` |
| config | `SkydiveConfig.Sfx` | S (ids 0; the coordinator fills) | SkySfx, SkydiveIntro | `{ [name] = { id, volume, pitch, loop, start } }` (V5_sounds.md) |
| config | `SkydiveConfig.Rings.Kinds[k].sfx / .pitch` | S | SkydiveController | D13 |
| config | `SkydiveConfig.Intro.Cuts` | S | server timing, F | full 20.2, event 25.8 |
| config | `SkydiveConfig.Shop` | S | (the price reference) | `Price 25000` kept; `Convo` removed |
| config | `SkyConfig.Goal`, `Marks[10]`, `ringMarks()`, `landMark()`, `barSpec().prizeGlider` | S | AdminSky, D, U | R8 |
| config | `ProgressConfig.Icons.glider` | U | Garage, Notice | "" until the art |
| zone attrs | RaceLaunch `Kick`, `KickGap`, `SoftLand`, `SoftAcc`, `Bounce` | 81 | RaceFeatureController | B15 |
| API | `Gliders.*` | D | U (shop), D | section 9 |
| API | `SkySfx.*` | D | D | section 9 |
| API | `SkydiveIntro.squashAt(s)` | F | D (BouncerController) | `(height, width)` |
| API | `SkydiveService:give`, `.gliderOf`, `:owns` | S | AdminSky (S), MissionService (S) | G4 / G6 |
| API | `Skydive.markSwitch(d)`, `d.floor`, `d.noAuto` | S | D | D10 |

---

## 9. THE SPLIT: FOUR JOBS, DISJOINT FILES

One stage `fixes\stage_v5\` (`pre\src\` = today's, never edited; `src\` = each job's own files), one report each
(`reports\V5_S.md` / `V5_D.md` / `V5_F.md` / `V5_U.md`), hunks marked `V5 2026-11-28`, `--!strict` kept, no new remote. Each job
reads the others' fields WITH DEFAULTS and fits late. Every file below has ONE owner. Checks run with Lune 0.10.5:
`C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`; today's sims and fixtures to start from:
`tools\v4_skydive_sim.luau` (+ `v4_pilot.luau`), `tools\a2_sky_sim.luau`, `fixes\stage_skydive4\checks\` (`v4_c_check`,
`v4_intro_check`, `v4_host`), `fixes\stage_a2\checks\` (`a2_c_check`, `a2_intro_check`, `a2_ui_check`, `a2_host`, `a2_fake`,
`fake\`), `tools\g2_check.luau` (the launch plates' replay), and this design's models `tools\v5_data\v5_bounce_sim.py`,
`v5_layout.py` (their numbers are the targets the Lune checks must meet).

### S: the server, the shared rules, the data, the two map builders
**Files:** `src\Shared\Config.lua`, `src\Shared\SkydiveConfig.lua`, `src\Shared\Skydive.lua`,
`src\Server\Services\SkydiveService.lua`, `src\Server\Services\MissionService.lua`, `src\Server\Lib\AdminSky.lua`,
`src\Shared\AdminAbuse\SkyConfig.lua`, `src\Server\Services\AdminAbuseService.lua`, `src\Shared\NetDefs.lua` (comments),
`[update 2 tree\map-expansion\81_skydive_launch.lua`, `66b_quests_skydive.lua`.
**Work:** G1 (rows, `newProfile`, the palette), G2 (the migration), G4 (`owns`, `gliderOf`, `SkyGlider`), G5 (the sale's
removal, `needGlider` from MissionService and the pads, `buy` / `onBuy` removed), G6 (`give`, `lend` removed, "skyGlider"),
R7 (Need 20, 66b's lines and checks), R8 (SkyConfig, AdminSky's landing mark and late landers), D10 (Canopy, Skydive's rules,
the server's open / cut, noAuto, MaxTime), D13 (the Sfx table, the kinds' `sfx` / `pitch`), D14 (the free dive: canBail, bail,
judge, endFree), B15 (`SkydiveConfig.Bounce`, the zone in 81), B16 (the boards, the kiosk's sign in 81), A19 (`commands.panel`),
`Intro.Cuts`.
**Offers:** the config fields of section 8; `SkydiveService:give(player, id, why)`, `.gliderOf(player)`, `:owns(player)`;
`Skydive.markSwitch(d)`; `d.floor`, `d.noAuto`; the attributes and words of section 8.
**Checks (Lune 0.10.5):** a new `tools\v5_s_sim.luau` (the real SkydiveService / AdminSky / AdminAbuseService / MissionService
on v4's fakes): the migration (chute -> Classic owned and equipped; idempotent; nothing taken); `newProfile` identical for the
eleven old slots and Glider empty; a buy through the real GarageService (cash, owned, equipped; not enough cash; the fine kept);
`needGlider` from an ACCEPT and a pad (and no "offer" ever); JETT's talk with no sale; the event's gift (once, saved, "skyGlider",
no lend left anywhere); marks at 2 .. 18 paid, mark 10 never by a ring, paid by an islet landing with 20+, written before its
reward, once; a miss keeps the count; a late lander after "time" / "stop" paid on landing, skyOver after; the free dive (canBail
in / out of the zone, every refusal incl. AdminEvent / AdminRun, the air probe, the car kept and not judged, no missionEvent, the
world bounds, endFree on every end, no far focus ever); open at 10,000 and close at 100 accepted with the 0.35 debounce; noAuto
(a hand close under 220 stays closed, one above it re-opens at 220); the slowest glide from 10,003 (braked all the way) inside
MaxTime; `commands.panel` clamps and refuses a non-admin; the builders compile and their data checks (Need 20, the lines' words,
the zone's attributes = `SkydiveConfig.Bounce`, the boards' offsets). Then today's `tools\v4_skydive_sim.luau` and
`tools\a2_sky_sim.luau` with the changed numbers (section 10).

### D: the dive's client, the one style builder, the HUD, the bouncer's client, the sound player
**Files:** NEW `src\Shared\Gliders.lua`, NEW `src\Shared\SkySfx.lua`, NEW `src\Client\Controllers\BouncerController.lua`;
`src\Client\Controllers\SkydiveController.lua`, `src\Client\Controllers\SkydiveSkyController.lua`,
`src\Client\UI\SkydiveHud.lua`, `src\Client\Controllers\RaceFeatureController.lua`, `src\Shared\SkydiveView.lua` (only if the
canopy's pose needs a touch; owned here).
**Work:** G4 (the canopy through Gliders), G5 (the pad card's removal on the client), R9 (LAND IN TARGET, the gold marker),
D10 (`d.floor` by the ray, `markSwitch` on every hand switch, the padlock gone), D11 (the button), D12 (the readout, the cross
gone, one ratio, DIVE AGAIN in units), D13 (the soundscape, the one-shots, `cloudBand` in SkydiveSkyController), D14 (the free
dive's client), B15 (Kick + SoftLand in RaceFeatureController; the castle and its sounds in BouncerController).
**Offers (for U):**
```lua
-- Shared/Gliders (no clock of its own, no players; parts: Anchored, Massless, no collide / query / touch, no shadow)
Gliders.Styles                                     -- { [style] = shape numbers } (D's data)
Gliders.row(id: string) -> any?                    -- the Config.Cosmetics.Glider row
Gliders.colors(id: string, paint: Color3?) -> (Color3, Color3, Color3?)   -- main, accent, third (Classic: paint or Red, White)
Gliders.swatch(id: string) -> { main: Color3, accent: Color3, kind: "band" | "checker" | "gradient", seq: ColorSequence? }
Gliders.model(id: string, paint: Color3?) -> Model -- a static OPEN copy: pivot = where the body's root hangs (-Z forward, +Y up),
                                                   -- attribute GliderUp = the canopy's height over the pivot; the caller parents /
                                                   -- destroys it (ItemVisual, ItemPreview "Glider", Showroom:setGlider)
Gliders.build(id: string, paint: Color3?, parent: Instance) -> Rig        -- the dive's live canopy
Gliders.place(rig: Rig, base: CFrame, open: number, sway: number, t: number, parts: { BasePart }, cfs: { CFrame })  -- appends
Gliders.lines(rig: Rig, body: BasePart) -> { Instance }                   -- the beams to the shoulders
Gliders.destroy(rig: Rig)
Gliders.parts(id: string) -> number                                       -- (checks)
-- Shared/SkySfx (the client's; id 0 or no row = nothing, never an error)
SkySfx.row(name: string) -> any?
SkySfx.play(name: string, at: (BasePart | Vector3)?, opts: { volume: number?, pitch: number? }?) -> Sound?
SkySfx.loop(name: string, parent: Instance?) -> { set: (volume: number, pitch: number?) -> (), stop: (fade: number?) -> () }
```
**Needs:** `SkydiveIntro.squashAt(s)` (F); S's config fields with defaults (`Canopy.Cooldown` 0.35, `AutoOpenH` 60, `Sfx`, the
kinds' `sfx`, `Bounce`, `SkyConfig.goal()` / `landMark()`); UIController's `ui.scale`, `ui.phone`, `ui.tablet`.
**Checks:** `fixes\stage_v5\checks\v5_d_check.luau` (+ v4's host and fakes): every style builds, part counts (9 / 9 / 11 / 4 / 8 /
12 / 18 / 9 / 14), every flag (no shadow, collide, query, touch, Neon, Light, SurfaceGui), symmetric open frames, `place`
allocates no table and no Instance per call (a counting fake), the palette precomputed (no Color3 made per frame); the switch
(0.35 s; open at 10,000; noAuto both ways; `d.floor` from a fake ray); the free dive's HUD (height only); LAND IN TARGET's two
triggers, once per dive; the HUD on the eight devices of section 7 (inside the safe area / title-safe, clear of the cash bar, the
minimap, JUMP and each other; sizes = units x s; the touch button = BOOST's); the bounce replayed on a frame model at 60 / 30 /
20 fps for entry 30 .. 258 (the nose never past the face, no frame over 21 studs/s, touch-down 18, apex 341 .. 345, lands z
5,161 .. 5,178) and **`tools\g2_check.luau` unchanged (zones without the new attributes: the same force frame for frame)**;
BouncerController's squash = `squashAt`'s curve, put back exactly, nothing while a film is up; SkySfx with id 0 rows;
`v4_c_check` carried with its changed numbers.

### F: the films
**Files:** `src\Shared\SkydiveIntro.lua`, `src\Shared\SkydiveIntroClips.lua`,
`src\Client\Controllers\SkydiveIntroController.lua`.
**Work:** F17 (the cuts, G, E4 re-timed, E1 / E3 / the call / the flying start removed, the event's fixed set, the vest only from
A on, the swap), F18 (`SoundRows` from `SkydiveConfig.Sfx` with the CineSounds fallback, `mixFor` / `cuesFor` per V5_sounds.md),
the SKY DIVE and SKIP buttons in the HUD's units (section 7: `buildScreen`), `SkydiveIntro.squashAt`.
**Offers:** `SkydiveIntro.squashAt(s: number) -> (height: number, width: number)` (s = seconds since a contact; under 0 = 1, 1);
`SkydiveIntro.squash(plan, t)` = `squashAt(t - plan.ev.contact)`, its numbers unchanged.
**Needs:** S's `Intro.Cuts.full` 20.2 / `event` 25.8 (read with the shots' sums as the default) and `SkydiveConfig.Sfx`.
**Checks:** `fixes\stage_v5\checks\v5_intro_check.luau` (from `a2_intro_check.luau`): the sums (full 20.2, event 25.8, the
others unchanged); FK continuity at every cut AND at G's swap (every limb part within 0.05 studs); the door's timing; the car 9 %
or more of the frame in E4 and G; the convoy only in E2 / E4; B / C / D1 / D2 / the hold identical in every cut (car and lens); the
streaming spots (E2, E4, the runway's head, the mat) within FilmFocus's reach; the flow rules of F18 (levels continuous across
cuts, no silence, no cut-off tail, cues 0.05 s after a cut); every Sfx row with id 0 falls back or drops without an error.

### U: the shop tab, the admin panel, the event bar and results, the notices
**Files:** `src\Client\UI\Garage.lua`, `src\Client\UI\CardArt.lua`, `src\Client\UI\ItemVisual.lua`,
`src\Client\UI\ItemPreview.lua`, `src\Shared\Showroom.lua`, `src\Client\Controllers\MenuController.lua`,
`src\Client\UI\AdminAbusePanel.lua`, `src\Client\UI\AdminEventBar.lua`, `src\Client\UI\AdminRunResults.lua`,
`src\Client\Controllers\AdminAbuseController.lua`, `src\Shared\NoticeConfig.lua`, `src\Client\UI\Notice.lua`,
`src\Shared\ProgressConfig.lua`.
**Work:** G3 (the tab, the icon key, the cards and swatches, ItemVisual, ItemPreview "Glider", the showroom's glider), G5
(`needGlider`, the icon fallback, `skyOpen`'s word), G6 (the "skyGlider" pop), R8 (the prize circle, the pulse, the results'
glider card, the OK glyph for `showSky`), A19 (the panel), section 7's bar / results numbers in the sky spec only.
**Offers:** the notice key `needGlider` (S sends it).
**Needs:** `Config.Cosmetics.Glider` (S), `SkyConfig` (S), `Gliders.model / swatch / colors` (D).
**Checks:** `fixes\stage_v5\checks\v5_u_check.luau` (from `a2_ui_check.luau`): **MONEY RUN's bar and results byte for byte as
today (sections M / R)**; the TABS order (GLIDER right after TINT); a Glider card with `card = 0` = the swatch, non-zero =
CardArt; the Admin row hidden from a non-owner; `fitFor` unchanged at k 1 / h all; the saved layout round-trips; an order with
unknown and new ids; every grip's hit area 44 px or more on touch; the panel on 667 x 375 and 1920 x 1080; the sky bar and results
on the eight devices inside the safe area / title-safe; the notice key present with its fallback icon.

---

## 10. TODAY'S CHECKS WHOSE EXPECTED NUMBERS CHANGE

| check | what changes |
|---|---|
| `tools\v4_skydive_sim.luau` (S) | Need 23 -> 20 ("a majority of 45" -> 20); "an open at 10,000 refused" and "one at 2,000 refused" -> accepted; OpenMaxY / OpenSlack gone; Judge.MaxTime 540 -> 1500 (its "slowest honest dive 356 s" stands, the new slowest = the glide from the top, 1,434 s); the cooldown 1.5 -> 0.35; no pad "offer" / BUY (the card's section -> needGlider); "no parachute" refusals read the gliders; section G's "pre = src" lines (already stale) |
| `tools\a2_sky_sim.luau` (S) | goal 58 -> 20 (the 53 / 55 / 58 / 63 table goes); marks 6 .. 58 -> 2 .. 20; mark 10 paid by the landing, not the count; lend / owns -> give / owns (no `lentTo`); the two perfect dives' 82 rings: all nine ring marks in the first dive, the tenth at its landing |
| `fixes\stage_skydive4\checks\v4_c_check.luau` / `fixes\stage_a2\checks\a2_c_check.luau` (D) | the padlock / `view.locked` / `view.low`, the cross and its words gone; the switch's spot (over JUMP -> above it); need 23 -> 20; the canopy from Gliders; DIVE AGAIN in units |
| `fixes\stage_a2\checks\a2_intro_check.luau` / `v4_intro_check.luau` (F) | full 17.0 -> 20.2, event 19.2 -> 25.8; E1 / E3 / the call card / B's flying start (z 4,991.5) gone; the contact still 0.444 s into C in every cut; E4's car brakes to z 5,128 |
| `fixes\stage_a2\checks\a2_ui_check.luau` (U, D) | section H (SkydiveHud out of the event "the same") no longer holds: the HUD changes; M / R (MONEY RUN) MUST still hold; A (DIVE AGAIN, the pill) moves to units |
| `66b_quests_skydive.lua` "check" (S) | need 23 -> 20, the words "twenty-three" -> "twenty", "glider", "target"; the sale's lines gone |
| `81_skydive_launch.lua` "check" (S) | + the bounce zone, the boards' offsets, the kiosk's word |

---

## 11. WHAT THE CODE CONTRADICTS IN THE READINGS

1. **"The canopy of `Shared/SkydiveView`"**: the canopy is built in `Controllers/SkydiveController.buildCanopy` from
   `SkydiveConfig.Look.Canopy`; SkydiveView only poses the body. Gliders replaces `buildCanopy`.
2. **"The game's launch-plate way" for the bounce**: a RaceLaunch push is capped at 420 studs/s^2 and 21 studs/s a frame; a fast
   car can't be turned round before the solid castle (54+ studs at 30 fps). Nearest workable: a RaceLaunch zone of a new kind
   (Kick: the velocity set at once with Arcade's `lastVel`) and a soft-landing brake: still the driver's client forcing its own
   car, laid by the map builder.
3. **"Pad 1 is 15 studs from an 18-high castle"**: 15.2 from its footprint, but the mesh is sunk 2.5: its top is 15.9 over the
   runway, which is the board's own band (433.2 .. 437.7 vs 436.3).
4. **"E4 stays unless it no longer joins"**: as it is, it runs into B's flying start at 120 studs/s; with the gear-on after it,
   it must brake to a stop at the runway's head, and B becomes the run cut's B.
5. **Adding `Config.Cosmetics.Glider`** would give every new profile CLASSIC free (`newProfile` + `defaultItem`'s first-row
   fallback): `newProfile` needs the default-row rule.
6. **"The glider opens by itself at AutoOpenY"**: 220 is world height; Cloud Nine's streets are at 420 and most free dives start
   under 220: the floor must also be over the ground under the body (`AutoOpenH` 60).
7. **"A notice ... and nothing else"**: `Lib/Notices.tell` drops a key NoticeConfig does not hold, and `UI/Notice` shows no icon
   for an Icons key that is `""`: the key and its fallback icon are U's, S's sends need them.
8. **"The judge's time-out must let the slowest honest glide from 10,000 land"**: that glide is 1,434 s; MaxTime 540 -> 1500.
9. **"The car does what a car left in the air does today"**: during the dive VehicleService's sanity skips a diver's car
   (`Skydive` set), so the sea / bounds rules run only after the landing: a delay, not a change.
10. **The free dive's refusals**: the coordinator's STATES leave MONEY RUN and the CIA run open; to keep those two events exactly
    as they are, EXIT is today's there (AdminEvent / AdminRun) [MINE].
11. **`NoticeConfig.skyOpen` ("JUMP: PARACHUTE")** is read by no code: it only changes its word.

---

## 12. ONLY A PLAY TEST SHOWS

- Every style's look at dive distance (26 behind the canopy), the kite's ribbon, the delta over an upright body, the neon wave.
- The glider button above JUMP on a real phone (the jump button's real place in each TouchGui; whether a thumb reaches it).
- The kick and the soft brake at real latency on a phone; the castle's squash seen from another client (about 0.1 .. 0.2 s late);
  whether 345 studs of air feels "a lot" or too much.
- G's walk, door and sit on each body (KitCar bodies without door animation), the swap's seam, E4's lens.
- The sounds' mix (no id is known yet); the wind's levels at 176 studs/s.
- A free dive over the city at low height (the auto-open 60 over a roof), over the sea, during a sky-run quest.
- The admin panel's grips on a phone at the 0.72 floor.

---

## 13. FARMING (the user's rule: adversarial)

- **The gift:** CLASSIC once per account, never twice; an alternate account gets its own and can't pass it on.
- **RING RUN's marks:** with the goal at 20 every diver collects the nine ring marks ($56,000, 2 Street, 2 Pro crates) inside their
  first dive (about 2 minutes) instead of over two or three; the most one player can take from one event is unchanged, but
  nearly everyone now takes all of it (before, the course's sloppy diver missed the last marks); how often it pays is the
  admin's PLAY. The ADMIN GLIDER still needs the islet landing.
- **The landing prize:** once per account (a row can't be owned twice); the cash before it is per event as today.
- **The free dive:** pays nothing, counts no ring, starts no quest or mark.
- **The bouncer:** no pay of its own; 6 s of air raises the AIR multiplier as any jump (x1.5 cap, decaying with repeats inside
  30 s) on driving income only.
- **LEAP OF FAITH:** 20 instead of 23 rings: a little easier; its pay and repeat rule unchanged.

---

## 14. EVERY NUMBER OF MINE (short list)

Prices and looks of 8 styles + the Admin's (G1); `SLOT_TEXT.Glider`; the showroom view's numbers; the pop; `AutoOpenH` 60; the
ground ray 300; `SLACK` 0.1; `Free.AirProbe` 16, `Out` (0, 4.7, -1), `Up` 8; the bounce zone's every attribute (V -30, U 250,
MinSpeed 30, MaxAngle 55, KickGap 0.3, SoftLand 18, SoftAcc 1260, SeeNear 45, SeeRise 150); the boards' offsets (0, 26, -7) /
(0, 20, 0) and MaxDistance 420; G's 3.2 s and its timings and lens; E4's braking path; the fixed event set; the vest only from A;
the sound rows and levels (V5_sounds.md); the readout / button / prompt / marker units and the title-safe 5 %; the panel's
grips, ranges and saved shape; the late-lander rule for "stop" / "replaced"; the JETT lines; the needGlider fallback icon.
