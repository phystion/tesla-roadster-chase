# Run F2 report (2026-11-21, restarted run, finished)

All edits are in `stage\src` only. Nothing was pushed or uploaded. No play test was run. Check tool: `future-cars\f2\f2_check.lua`, with the parts compile / item1v / item1g / stats / nostat / crates / idzero. Every part ends 0 failed. No `_FC_F2` was left in the copy (searched: 0).

## 1. BODY tab 3D car
**Cause:** `Visuals.ready(kitBody)` stays false until something loads KitCar (`D.modOf(body, false)` never loads it). `Garage.new` only prefetched "V2", so for every kit car the detail fell back to its picture and the showcase returned early. `whenBodyReady` then polled for 30 s with nothing ever loading KitCar.
**Proof in Studio (item1v):** on a fresh module, ready is false for V2 and every kit car. After prefetch("V2") alone, every kit car is still false. After prefetching each one, all are true.
**Fix:** `Garage.lua` ~367-372. Garage.new prefetches every `Config.Cosmetics.Body` row instead of "V2" alone. No change to Visuals.
**Proof on the real Garage (item1g, PC):**
- Before the fix: 24 fails. No kit car had a ViewportFrame in the detail or in the showcase.
- After the fix: 39 / 0. For all 7 bodies, the detail and the showcase are each a ViewportFrame holding that car (Roadster 164 parts, V2 121, Orbit 19, Cyclone 18, NeonRider 30, Solo 20, Devlo 20). Both cameras move between two steps (2.5-5.3 studs over 0.6 s). The grid cards keep their pictures.

## 2. Per-body boost
- `Config.stats`: adds `boostScale = bs.boost or 1` and `boostTop`. Config now requires its sibling DriveConfig for TopSpeedBonus (~442, ~474-478).
- `VehicleService`: sets the attribute `BoostScale` (:672). The server sanity cap now uses `TopSpeedBonus * BoostScale` (:1188).
- `Tune.forCar`: adds `t.BoostScale` (:267-268).
- `Arcade`: the flip cap (:550) and the thrust and its cap (:1064) are multiplied by the tune's BoostScale. The thrust multiplies with `boostPower` (FlyPower).
- `DriveController`: the re-tune condition also checks BoostScale, and the block sets `c.arcade.tune = c.tune` (:625-631).
- `ProgressionService`: the mph record filter is `top*(1.5+0.35*(scale-1))` (:443, requires DriveConfig :45). Without this, Devlo's boosted top (x1.525) would never count as a record.

Boost sites that were not changed:
- ProgressionService :430 miles filter: x1.6+20 is still above x1.525.
- FeatureConfig.sanityLimit: not called anywhere in src.
- Race pad CapBonus.
- DriveController :540, the power passed to `setBoost`: Arcade applies the scale.
- Police / Camera / EngineSound / Blur / Chase / CarPhysics / Traffic: these use shares of top speed, not boost caps.

**Bit-exact check (nostat):** against `pushed\src` Config, 4,320 Roadster and V2 stat fields are equal and boostScale is 1. Tune.forCar is identical with the attribute set to 1 or absent. At scale 1, all five boost expressions equal the old ones.
**BOOST bar:** one row added to `TIER_STATS.Body`. Nothing else was needed.

## 3. Rows (Config)
- Order: Roadster, V2, Orbit, Cyclone, NeonRider, Solo, Devlo. The Pod row is removed.
- The stats are exactly as in the brief.
- NeonRider is Mythic with crate, and has no pass or ownedOnly.
- The comment quotes the user (11-21) and says whose each number is.
- The ProgressConfig Exotic comment is updated.

| body | stock top / BOOST MPH, 0-60 | max + Hyper top / BOOST MPH, 0-60 |
|---|---|---|
| Roadster | 108 / 146, 1.8s | 162 / 219, 1.1s |
| V2 | 122 / 165, 0.7s | 183 / 247, 0.4s |
| Orbit | 108 / 146, 0.7s | 162 / 219, 0.4s |
| Cyclone | 130 / 157, 1.0s | 194 / 235, 0.6s |
| NeonRider | 119 / 160, 0.8s | 178 / 241, 0.5s |
| Solo | 125 / 169, 0.9s | 188 / 254, 0.5s |
| Devlo | 121 / 184, 0.8s | 181 / 277, 0.5s |

Accel at stock: 38, 95, 98.8, 68.4, 83.6, 76, 83.6.

The order the user asked for holds at stock and at max:
- Boosted top: Devlo > Solo > Cyclone.
- Regular top: Cyclone > Solo > Devlo.
- Orbit has the quickest 0-60 and the lowest top of the four.
- Devlo X has the highest boosted top of all seven.

Orbit's 0-60 (accel 98.8) also beats the V2 (95); the garage shows both as 0.7s.

## 4. Devlo X for Robux; the bike's pass
- Added `Products.Body_Devlo = { id = 0, robux = 1250, item = {"Body","Devlo"} }` and put it in `ProductOrder` after Doors_GullWing.
- Removed `Passes.NeonRider` and its `PassOrder` entry.
- `ShopService` is byte-equal to `pre` again (the TestOwnPass hook is gone).
- Garage: `robuxOf(item)` (:139) returns the key only when the product's id > 0 and it is not retired. It is used in itemMarks (RobuxMark), describe, renderDetail (twoButtons, the offerCash product, the Robux button), and `robuxKeys` now skips `p.id == 0`.

**idzero check, 22 / 0:**
- With id 0: the card has a cash tag and no Robux mark. The detail has one full-width cash button and reads "EXOTIC · Cash". BUY with too little cash calls offerCash with no product and then sends the Buy remote. There is no ROBUX-tab card and no prompt.
- With a made-up id: the Robux mark, both buttons, the "Cash or Robux" line, the prompt and the ROBUX card all appear.

## 5. Crates
Premium's items are now exactly the list in the brief and sum to 100. The comment keeps the old list. The roll, crateTable, the odds fill, the duplicate refund (the item's own rarity) and ShopCrates' Body branch are all generic. Mythic pool: NeonRider, Solo, Pulse, Rainbow.

100,000 rolls per crate, using ShopService's own roll code. All are within 4 sd.

| crate | item | expected | observed |
|---|---|---|---|
| Street | each Mythic | 0.05 % | 0.040-0.049 % |
| Street | V2 | 0.05 % | 0.045 % |
| Pro | each Mythic | 0.75 % | 0.714-0.785 % |
| Pro | V2 | 0.75 % | 0.794 % |
| Premium | V2 | 1 % | 0.983 % |
| Premium | Solo | 4 % | 4.044 % |
| Premium | Cyclone | 10 % | 9.968 % |
| Premium | NeonRider | 25 % | 25.105 % |
| Premium | Orbit | 60 % | 59.900 % |

## 6. Other checks
- All 9 changed files compile.
- No `Pod` or `Passes.NeonRider` / `TestOwnPass` is left in `stage\src` except Run F1's `Shared\BodyKits.lua:134-149` (the Pod row, which F1 is removing). "NeonRider" otherwise appears only as the body id.

## Needed from others
- **Run F1:** remove the BodyKits Pod row. Nothing else.
- **At push time:** the copy's `ServerScriptService.Services.ShopService` still has the attribute `TestOwnPass = "NeonRider"`. It does nothing without the hook, but remove it.
- **Later:** create the Body_Devlo product on Roblox, then set its id.

## Only a play test can show
- The kit cars' first 3D build in the shop: download delay and look. Prefetching all five templates at shop open costs downloads; its cost on a phone is not measured.
- The three-bar detail card on a phone.
- How each car's boost feels: Devlo x1.5 thrust and the Cyclone's weaker boost.
- The 0-60 the car really does. The garage's formula is constant acceleration.
- A Devlo purchase once the product exists.
- The crate reveal for the new cars.
