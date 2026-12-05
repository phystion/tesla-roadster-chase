# Roadster V2 into the main game (2026-11-06)

User: "add the car in upgrades as a crate item in live game. Should be named Roadster V2. It should be the rarest crate item. .01% in 10k crate and .05% in the
25k crate. Should be its own rarity, and it should have the accelaration, top speed addition, look, and hitting cars twice as far. Add a Premium Crate -> use
Astra to make it look cool and make it so its a 1% chance of the Roadster V2, 4% of the rainbow pulse, 10% of the rainbow trail, 25% of the Plasma Pink Jet,
60% of the 24k Gold wheels. Each crate should cost 129 robux, and 499 for x5"; then "for the car image use astra".

## State
- **PUSHED to the main place 2026-11-06 17:38Z, NOT published** (the user publishes): under `build\PORT_LOCK.txt` (17:37:08-17:38:49Z) main's Studio was
  checked = disk first (229 / 229), then `merge_main.py` (89 hunks over 17 of main's scripts) + `stage\src\` (3 new scripts: Shared/VisualsV2,
  Shared/RoadsterGeometryV2, Client/Controllers/AirFlowFxController; `stage_extra.py` makes the last one and VisualsV2's plate tag) into main's src, pack.py,
  then a compare-and-swap push (each replaced script = `backups\2026-11-06-roadster-v2\pre\`, new ones absent); read back 232 / 232, 0 strays, 232 compile;
  waypoints "Before Roadster V2 + Premium crate port" / "Roadster V2 + Premium crate port". Undo: the pre copies + delete the 3 new scripts, or the waypoint.
- **Products (made 17:15Z through Open Cloud with the user's key, per-command env var, never on disk):** "Premium Crate" 3728936538 (129), "x5 Premium
  Crates" 3728936560 (499); for sale, managed pricing on (RegionalPricing read back); Roblox's default icon. Their ids are in the hunks.
- **Art (Astra / Codex, 34 px #101318 outline by build/tools/finish_set_icon.py), NOT uploaded:** `assets\icons\crate_premium.png` (Premium crate),
  `assets\icons\cardart\body_v2.png`, `assets\icons\cardart\body_roadster.png` (from our own renders: `assets\icons\raw\cardart\body_*_ref_front34.png`, made in
  the [TEST] Studio from the merged modules / its own Visuals, front three-quarter, then removed; waypoints "Before/After ... reference render").
  Preview: `[UPDATE TREES\car\shots\v2_card_art_preview.png`. Ids go in ProgressConfig.Icons.crate_premium and CardArt.Ids.body_v2 / body_roadster ("" until then:
  the drawn crate; the 3D car on a garage card, a drawn car on a flat one).

## What it does
- Config: slot **Body** (`Config.SlotOrder` after Engine; rows Roadster (default) and V2 = "Roadster V2", rarity **Exotic**, crate only,
  `stat = { topMul = 1.13, accelMul = 2.5, throw = 2 }`); `Config.stats` multiplies the whole top speed and acceleration (upgrades and engines included; the
  Aurora pass's +10 MPH on top). Stock V2 122 MPH / accel 95 (Roadster 108 / 38), kW 1288 (maxed Roadster 1204, maxed V2 3401). Gloss Black rims: `v2` finish.
- ProgressConfig: rarity Exotic (red-white-silver flowing gradient, duplicate refund 50,000); Street Common 59.99 + Exotic 0.01; Pro Rare 43.95 + Exotic 0.05;
  crate **Premium** (Robux only, odds per item: V2 1, Pulse 4, Rainbow trail 10, Plasma Pink jets 25, 24K Gold rims 60; `odds` per rarity derived);
  products Crate_Premium (x1), Crate_Premium5 (x5); `crateTable` per-item branch.
- ShopService: per-item roll for item crates; buyCrate refuses a crate with no cash cost.
- Garage: UPGRADES shows a card per car after the three upgrades (upSel "Body:<id>"), detail = the items' own (TOP / 0-60 bars against the car you drive,
  EQUIP / EQUIPPED / CRATES); `itemMarks` shared with renderItems; bars measured on the car you drive (`bestStats(body)`); showcase shows the picked car.
- ShopCrates: Premium card (Robux x1 where BUY is, x5 in the usual spot; hidden where paid random items are restricted unless held); odds as written
  (59.99, 0.01); six odds packed closer; a car row in the odds list; Exotic reveal pitch 1.5.
- Visuals: dispatcher at the end (VisualsV2 loaded on the first V2; model functions go to the module that built the car; ensureMesh/Cabin(body), ensureWheels).
  CarVisualController: Body in LOOK_KEYS, a Body change rebuilds the visual, V2's wing by speed and wheel spin by rate, per-body mesh upgrade check.
  CosmeticTiers.kitFor(body) (the glow / trail kit on V2's geometry); CosmeticFx: the mesh wheel's rim glow plate, V2 Track wing 0.18, Gloss Black v2.
  ItemVisual / ItemPreview: per-body cars (Body view and kind); DoorLoop: V2's whole glass swaps while doors open. Showroom / LobbyShowcase rebuild on a body change.
  TrafficController: my throws x sqrt(Body stat.throw) (V2: twice as far). AirFlowFxController: V2 cars only.

## Checks (code only; nobody has played it)
- 20 scripts compile (merged copy in `check\src`, loadstring in the [TEST] Studio).
- Real modules (merged Config / ProgressConfig): odds sums 100; rows; products; stats above.
- Real ShopService roll (stubs for its services): Street x1,000,000 -> V2 94 (0.0094 %), Pro x200,000 -> 107 (0.054 %), Premium x100,000 -> V2 0.99 %,
  Pulse 3.89 %, Rainbow 9.94 %, Pink 24.80 %, Gold 60.37 %.
- V2 built in the [TEST] Studio from the merged Visuals: BodyMode Asset, WheelMode Mesh, RearMode Mesh, CabinMode Mesh, Body "V2", owned by VisualsV2, 435
  instances, 1.2 s for the first build; a Roadster look builds the Roadster; routed calls ok; V2 nozzles 4.

## Images (done)
- User: "Upload them", then "Upload the other two". From the [TEST] Studio, one per call, each read back (Image, North & Co. Games 427251353, pixels
  match the packed file, checksums `build\upload\v2port_checksums.json`), no anomaly: `NC_TRC_Card_Car_V2` 140418666909755, `NC_TRC_Card_Car_Roadster`
  138251805099212, `NC_TRC_Icon_CratePremium` 105128485570932. The last two ids went in by `ids_followup.py` (main's src + merge_main.py's hunks) and a second
  compare-and-swap push under the lock (pre copies `backups\2026-11-06-roadster-v2\pre_ids\`); Studio = disk 232 / 232, 232 compile.

- Products' own icons (user: "Set the icons"): `assets\products\Crate_Premium.png` (= the crate art, 1024, transparent, like Crate_Street / Crate_Pro.png)
  through Open Cloud PATCH imageFile (the user's key, env var only; scratchpad premium_icons.mjs), 204 each: Premium Crate 3728936538 -> icon
  84567565416418, x5 Premium Crates 3728936560 -> icon 100704205952281 (default was 88963008124478). Studio's GetProductInfo reports them and both load
  (150 x 150); prices there 104 / 400 = managed pricing (base 129 / 499 unchanged).

## Fixes, 2026-11-07 ~03:0xZ (pushed, NOT published; relayed from the "Tesla Roadster Chase mobile optimization" session)
- User: "in live ggame update the old car to have the new wheels", "clicking on the roadster v2 in shop sometimes is delayed and glitched", "For premum
  adjust it so its 60% is the blue, 25% is purple etc, even if it doesnt match their rarities". `merge_fix2.py` (27 hunks, 9 scripts), under the lock
  03:00:40-03:02:02Z, compare-and-swap against `backups\2026-11-07-v2-fixes\pre\`, main = `instance:3y3-d2c` (its edit DataModel; the user's test untouched);
  232 / 232, 232 compile. What and the checks: CLAUDE.md's block of that time. Geometry profile tool: `prof\make_prof.py` (V2 hi build 110 ms).

## Left
- Play (the user's) and the publish (the user's).
- Tell the user: old servers drop "Premium" crate counts and Body equips until they restart; the V2's kW unlocks the 4 / 5 star modes; the lobby's Chase scene
  (not in use) keeps the old body until its next start; small things on V2 aimed at the Roadster (showcase shots, the Admin Abuse film's flares, the VIP plate
  close-up, the collider's tail 0.8 longer).
