# AP1: ADMIN PURPLE (2026-11-28)

User (today): "do the run for rewards again -> instead of admin green, do a different admin color -> actually a diffferent texture too let me see it", then of the three storm candidates: "actually the purple thunder paint looks good".

Built: RUN FROM THE CIA's last reward is a new moving paint, **Admin Purple** (`AdminPurple`): the purple storm-arc tile the user picked, over a deep violet. Admin Green stays exactly as it was (row, art, tile, ids). The MONEY RUN's own ladder still gives Admin Green (`EventConfig.PaintId` unchanged). Nothing was taken from anyone. Files only: no Studio, no uploads, no play test.

The coordinator's reading matched the code. Two places did not follow from `PaintId` alone:
1. `UI/AdminRunResults` had the run's paint card in green by hand (`CARD.paint`). It now reads `Config.Run.PaintPlate` and `PaintLabelColor`, with the old greens as fallbacks.
2. `Lib/AdminRun` already grants `R.PaintId`. Its only change is a comment.

## Files (stage `fixes\stage_adminpurple\`; `pre\src\` = the project's src at the start, checked equal)

| file | pre bytes | staged bytes | change |
|---|---|---|---|
| `src\Shared\Config.lua` | 56,565 | 57,307 | one hunk: the Paint row `AdminPurple` + 4 comment lines |
| `src\Shared\EventCosmetics.lua` | 21,112 | 22,455 | header words; the images block comment; `Images.AdminPurpleTile / AdminPurpleBucket / AdminPurplePaintIcon = 0`; `Paints.AdminPurple` |
| `src\Shared\AdminAbuse\Config.lua` | 64,015 | 64,786 | `Run.PaintId = "AdminPurple"`, `PaintColor`, `PaintShine`, `PaintLabelColor`, new `PaintPlate` |
| `src\Client\UI\AdminRunResults.lua` | 41,792 | 42,001 | `CARD.paint` from `Config.Run` (fallback = Admin Green's old greens); 2 comments |
| `src\Server\Lib\AdminRun.lua` | 11,851 | 11,920 | comment only |

`push_rows.lua` follows the form of `stage_v5`: 5 `changed` rows, no new module, no remote, no build script.

## The Config.lua hunk, verbatim (merge by hand; it goes right after the `AdminGreen` Paint row, before the Paint table's `},`)

```lua
		-- ADMIN PURPLE 2026-11-28 (RUN FROM THE CIA's last reward in place of Admin Green; user: "instead of admin green, do a different admin color ->
		-- actually a diffferent texture too", then "the purple thunder paint looks good"): Event like Admin Green. A moving paint, purple storm arcs
		-- drifting over this deep violet (assets/paint/galaxy_adminpurple_tile.png = the picked assets/paint/next/galaxy_adminviolet_tile.png); its image
		-- ids in Shared/EventCosmetics.Images (0 until uploaded: the plain colour till then). The door lines the arcs' magenta-violet.
		{ id = "AdminPurple", name = "Admin Purple", galaxy = "AdminPurple", color = { 78, 8, 128 }, accent = { 220, 100, 255 }, rarity = "Event", event = "Admin Abuse event" },
```

That is the only change to Config.lua. The check confirms that the staged file minus these 5 lines equals pre byte for byte. Not touched: `Cosmetics.Glider`, `FirePalettes`, `ProgressConfig.Icons`, `Hud.lua`, `AdminEventBar.lua`.

## Colours (mine)
- Row base **78, 8, 128**: the tile's own dark field is about 79, 5, 130. Door lines **220, 100, 255**, the arcs' magenta-violet (their halo averages 220, 61, 244).
- Run: `PaintColor` 78, 8, 128 (= the row). `PaintShine` **150, 45, 240** and `PaintLabelColor` **220, 100, 255** (= the door lines): the word's waves and the ring's light. `PaintPlate` **86, 26, 148**. The plate's outline is drawn at x 0.55 (47, 14, 81, as measured) and the bar word's edge is the deep colour x 0.4 (31, 3, 51). Both are darker shades of their fills.

## Art (local only, NOT uploaded; made by `fixes\stage_adminpurple\tools\admin_purple_art.py`)

| file | px | Images key | upload name (suggested) |
|---|---|---|---|
| `assets\paint\galaxy_adminpurple_tile.png` (841,622 B) | 1024 x 1024 RGBA | `AdminPurpleTile` | `NC_TRL_Galaxy_AdminPurple` |
| `assets\icons\paintbucket\bucket_galaxy_adminpurple.png` (66,944 B) | 512 x 512 RGBA | `AdminPurpleBucket` | `NC_TRC_Icon_PaintBucket_GalaxyAdminPurple` |
| `assets\event\admin_purple\paint_icon_512.png` (253,969 B) | 512 x 512 RGBA | `AdminPurplePaintIcon` | `NC_TRC_Icon_AdminPurplePaint` |

- **Tile:** a byte-for-byte copy of `assets\paint\next\galaxy_adminviolet_tile.png`, the file the user picked (sha256 prefix fc291ee2bf206c89 for both; pixels equal). Its `seam_report` over the base: wrap x 0.805 (inner pairs 1.162), wrap y 1.391 (inner pairs 1.175). The storm source it came from scores 0.848 / 1.251 and 1.533 / 1.272, so the seam is the source's and is in line with normal pixel-to-pixel steps.
- **Bucket:** `galaxy_bucket.py`'s own `bake` over the base, the same bake Admin Green used.
- **Icon:** Admin Green's Astra paint icon, with only its greens turned per pixel. Deep green goes to 272°, lime to 300° (the storm turn's endpoints). Value and alpha are kept (alpha checked equal); the steel, the handle and the outline are untouched. **Its paint surface keeps Admin Green's circuit traces**, because the shape is kept. A storm-arc can would need new art (codex-images) and the user's go.
- **Fallbacks:** all three ids are 0, the same way Admin Green started. Until each upload:
  - the car wears the plain 78, 8, 128 with its door lines;
  - the shop bucket is the plain layer tinted that colour;
  - the bar's last circle and the results card show the shop's can with the plain layer tinted `PaintColor`.
- After an upload only its id in `EventCosmetics.Images` changes. For `backups\2026-11-13-event-cosmetics\tools\pack_event_images.py` `IMAGES` (not edited here):
  ```python
  "AdminPurpleTile": ("assets/paint/galaxy_adminpurple_tile.png", "NC_TRL_Galaxy_AdminPurple", "Tesla Roadster Chase: Admin Purple paint tile"),
  "AdminPurpleBucket": ("assets/icons/paintbucket/bucket_galaxy_adminpurple.png", "NC_TRC_Icon_PaintBucket_GalaxyAdminPurple", "Tesla Roadster Chase: Admin Purple paint bucket layer"),
  "AdminPurplePaintIcon": ("assets/event/admin_purple/paint_icon_512.png", "NC_TRC_Icon_AdminPurplePaint", "Tesla Roadster Chase: Admin Purple paint reward icon"),
  ```

Contact picture: `reports\AP1_admin_purple.png` (1900 x 1320). It shows:
- the tile as the sheet showed it;
- the tile over the base, as the car wears it;
- the sheet's two car renders;
- the bucket (baked, and plain until upload) at four sizes;
- the icon at four sizes;
- a **mock** of the bar's last circle with EXCLUSIVE in three states, and of the results card;
- the colour swatches.

**Note on the look:** the tile is ~95 % low-alpha. The user's sheet showed its RGB with alpha dropped (glow halos and cloudy blobs). On the car, alpha-composited over the base, mostly the thin bright arcs show over a flat violet. The sheet's car renders look like that too. The picture shows both side by side.

## Checks: `checks\ap1_check.luau` (Lune 0.10.5, on `checks\v5_u_fake.luau`, a copy of stage_v5's fake): **97 passed, 0 failed** (log `checks\ap1_check.out.txt`)
- **K 13/0:**
  - all 5 staged files compile;
  - every pre equals the project's src;
  - the Config hunk is the one marked block (staged minus it = pre).
- **D 38/0** (the real Shared modules, before vs after):
  - The row's fields: owned-only; no cost / crate / pass / robux.
  - Every cosmetic row from before is identical and in the same place, Admin Green's Paint and BOOST rows included. `FirePalettes` same.
  - All earlier `Images` ids same; the new ones are 0 and `image()` gives "".
  - `Paints.AdminGreen` / `AdminGold` same; `paintPrize("AdminGreen")` same; `paintPrize("AdminPurple")` = nil.
  - `Run.PaintId` changed. Only the paint colour fields and `PaintPlate` differ in `Config.Run`; the rest of AdminAbuse/Config is the same.
  - The MONEY RUN's `PaintId` / `BoostId` are still AdminGreen and `paintLayers()` is the same.
  - `runPaintLayers` in three image states: nothing, bucket, icon.
  - `MenuKit.BucketGalaxy.AdminPurple` = "" and the other buckets are the same.
  - Visuals does not load on the fake (an Enum limit). Its tile table comes from the same unchanged `EventCosmetics.Paints` loop.
- **B 15/0** (the real AdminRunBar, 1920 x 1080):
  - the last circle is the can plus the layer tinted 78, 8, 128;
  - EXCLUSIVE's gradient is purple and bright (brightest ≥ 0.5) on every frame over 3 s, with a dark purple edge;
  - the ring, sheen and both glows are purple; the title is still red;
  - every other part of the bar (a 16 KB dump) is identical before and after.
- **R 10/0** (the real AdminRunResults):
  - 8 other popups are identical before and after (90 KB dump): caught at 0/4/9, both MONEY RUN popups, a code's items including an Admin Green item card;
  - the run's paint card: plate 86, 26, 148, outline darker, word 220, 100, 255, glow in the light.
  - Noted, unchanged code: this word has no outline of its own, as before.
- **S 15/0** (the real Lib/AdminRun on fakes; paint writes counted through a proxy):
  - a fresh player, an Admin Green + Admin Blue owner with an earlier run's finished record, and an Admin Green-only owner each get `owned.Paint.AdminPurple` written **exactly once** and keep what they had;
  - $56,000 and 2 Street + 2 Pro as before; one `runPaid` with `paint = "AdminPurple"` each;
  - a finished record of this run gives nothing;
  - before (src): Admin Green.
- **G 6/0:**
  - the garage's owned-only hiding rule is in place (Garage.lua unchanged) and the row is owned-only;
  - its card draws the plain layer tinted 78, 8, 128, with no words.

## What nobody has seen
- **In the game:** nothing was played or rendered by the engine. Not seen:
  - the paint on a car (needs the tile uploaded);
  - the bar and results in Roblox's real fonts and layout (the picture is a PIL mock);
  - the icon at real size on a phone;
  - how the plain violet looks before the upload.
- **Purples:** all are mine, not the user's.
- **Icon:** it still shows circuit lines.
- **Mixed live event:** an event running when this goes live is mixed (old servers give Admin Green). Start a new run once every server has it.
- **Stale comment:** Admin Green's Config row comment "(both events give it since 2026-11-21 ...)" is now out of date. It was left as is (the row stays exactly as it is).


---

# ROUND 2: ADMIN RED (2026-11-28)

The user added this request (quoted exactly): "and then for the group reward admin abuse item -> just give me a different color trail for it a special one like the admin trail but a red color -> i wont run it but just do it in case I ever do since no 2 admin abuse events can give the same items".

The coordinator read it as a new edition of the Admin Abuse rewards:
- **Both events' paint is Admin Purple.** The MONEY RUN's own ladder now gives it too (`EventConfig.PaintId`).
- **The MONEY RUN's shared bar ends in a new trail, Admin Red** (`Config.Cosmetics.Trail` row `AdminRed`). It uses a fourth prize kind, `trail`, wired end to end the way `boost` is.
- **No event gives Admin Green's paint or BOOST any more.** Their rows, art and ids stay, and owners keep and can equip them.
- **What the events give now:** RUN FROM THE CIA Paint.AdminPurple; MONEY RUN Paint.AdminPurple (own ladder) and Trail.AdminRed (shared bar); RING RUN Glider.Admin and Rims.SkyRing.
- **One overlap is left:** the CIA run and the MONEY RUN's own ladder both give Admin Purple, as the coordinator asked ("as Admin Green is today").

The bar's look is unchanged: the MONEY RUN's prize circles are gold-themed, so nothing there carries the paint's colour.

## Files (stage `fixes\stage_adminpurple\`; round 2's `pre\src\` copies taken from the project's src at the start of round 2; round 1's checked still equal to src)

| file | pre bytes | staged bytes | round 2 change |
|---|---|---|---|
| `src\Shared\Config.lua` | 56,565 | 58,127 | + 2 blocks (the Trail row, the palette) |
| `src\Shared\EventCosmetics.lua` | 21,112 | 23,468 | `Images.AdminRedTrailIcon = 0` + its doc lines; header words |
| `src\Shared\AdminAbuse\Config.lua` | 64,015 | 64,908 | comment only (both events' paint) |
| `src\Shared\AdminAbuse\EventConfig.lua` | 33,008 | 36,238 | `PaintId "AdminPurple"`, `PaintColor 78, 8, 128`, `PaintBucketKey "AdminPurpleBucket"`; `TrailSlot / TrailId / TrailColor / TrailIconKey`; `Shared.Marks[10] = { at = 1.00, trail = true }`; `Icons.trailArt / trailBase / trailFx / trailTop`; `trailLayers()`; `isPrize` + trail |
| `src\Shared\CosmeticTiers.lua` | 16,057 | 16,715 | `Sparkle.adminred` (Admin Blue's own twinkle / glint tables, red colours, `cardGlint`); `Span.adminred = 2.4` |
| `src\Client\UI\AdminRunResults.lua` | 41,792 | 42,552 | card kind `prizeTrail` (eventCards, its picture = `trailLayers()`, the prize sound) |
| `src\Client\UI\AdminEventBar.lua` | 37,839 | 38,265 | one 12-line block: `rewardIcon` `elseif m.trail` (the coordinator's EVENT BAR TOP / END ICON hunks byte for byte) |
| `src\Client\UI\CardArt.lua` | 21,442 | 21,878 | a trail card's every other glint = the row's sparkle `cardGlint` (none = Admin Blue's 170, 240, 255 as before) |
| `src\Client\Controllers\AdminAbuseController.lua` | 40,669 | 40,843 | toast word "EXCLUSIVE TRAIL" |
| `src\Server\Lib\AdminEvent.lua` | 31,138 | 31,277 | one 3-line block: `grant` `if mark.trail` -> `owned.Trail.AdminRed` |
| `src\Server\Lib\AdminRun.lua` | 11,851 | 11,920 | (round 1) |

`push_rows.lua` now has 11 rows, all existing modules: no new module, no remote, no build script.

## The Config.lua hunks, verbatim (round 1's ADMIN PURPLE block as above; round 2 adds these two, each marked `ADMIN RED 2026-11-28`)

Right after the `AdminBlue` Trail row, before the Trail table's `},`:
```lua
		-- ADMIN RED 2026-11-28 (the MONEY RUN's shared bar's last reward; user: "a different color trail for it a special one like the admin
		-- trail but a red color"): Admin Blue's trail in reds. Event, no price / crate / pass / code: only the event grants it (Lib/AdminEvent);
		-- shown only to owners. Palette "adminred" flows back along the ribbons; sparkle "adminred" = Admin Blue's twinkles and glints in red / white.
		{ id = "AdminRed", name = "Admin Red", color = { 255, 48, 40 }, rarity = "Event", event = "Admin Abuse event", anim = "adminred", sparkle = "adminred" },
```
Right after the `adminblue` line in `Config.AnimPalettes`:
```lua
	-- ADMIN RED 2026-11-28 (the Admin Red trail): adminblue's four steps in reds: deep crimson, hot red, a pale glint, red-orange
	adminred = { period = 3.2, colors = { { 190, 14, 30 }, { 255, 48, 40 }, { 255, 196, 176 }, { 255, 104, 44 } } },
```
The check confirms that the staged file minus all three blocks (5 + 4 + 2 lines) equals pre byte for byte. Not touched: `Cosmetics.Glider`, `Hud.lua`, `Shared/Gliders.lua`.

## The look (mine)
- **Palette `adminred`:** 190, 14, 30 / 255, 48, 40 / 255, 196, 176 / 255, 104, 44. That is Admin Blue's deep, bright, pale glint and mid steps in reds, with the same 3.2 s period and the same Span 2.4 along the ribbons.
- **Sparkle `adminred`:** the very same `twinkle` and `glint` tables as "admin" (shared references, so every rate, size and life is identical). Its colours are white -> 255, 170, 150 -> 255, 60, 40, and the card glint is 255, 190, 175.
- **The sparkle was blue in one fixed place:** CardArt tinted every other card glint 170, 240, 255 by hand. That tint now comes from the row's sparkle `cardGlint`; Admin Blue's table has none, so its cards come out identical (checked).
- The car's effects (CosmeticFxController) and the shop's 3D preview (ItemVisual) already read the colours from the row's sparkle table.

## Art (local only, NOT uploaded; made by `tools\admin_red_art.py`)

| file | px | Images key | upload name (suggested) |
|---|---|---|---|
| `assets\event\admin_red\trail_red_512.png` (187,468 B) | 512 x 512 RGBA | `AdminRedTrailIcon` | `NC_TRC_Icon_AdminRedTrail` |

- **How it was made:** it is the TRAIL tab's Astra icon (`assets\icons\trail.png`, `ProgressConfig.Icons.trail`) with its cyans turned red per pixel (deep cyan to 352°, bright cyan to 4°; value and alpha kept). The Admin Blue trail's own Astra glint (`assets\icons\cardart\trail_glint_256.png`, turned the same way) is laid six times on the ribbons, every other one pale red, as the shop card does.
- **Side effect:** the icon's dark halo had a cyan tint, so it turned dark red-brown.
- **Stand-in while the id is 0** (`EventConfig.trailLayers`): the shop's own TRAIL card art (`CardArt.Ids` trail_base / trail_fx / trail_top), its ribbon layer tinted 255, 48, 40, the white top over it. It is a real, working picture with no placeholder text. In the circle it reads mostly as the white car with thin red ribbons, which is weaker than the uploaded picture would be.
- For `backups\2026-11-13-event-cosmetics\tools\pack_event_images.py` (not edited):
  ```python
  "AdminRedTrailIcon": ("assets/event/admin_red/trail_red_512.png", "NC_TRC_Icon_AdminRedTrail", "Tesla Roadster Chase: Admin Red trail reward icon"),
  ```
- **The trail itself needs no image:** the car draws it from the palette and sparkle.

Contact picture: `reports\AP1_admin_red.png` (1600 x 1180). It shows:
- the palette as a strip, with adminblue under it;
- the sparkle's colours;
- the prize picture at four sizes, and the stand-in at four sizes;
- a **mock** of the MONEY RUN's shared bar's last circle (stand-in, uploaded, phone size).

The sheet's stand-in is composed from the local `assets\icons\cardart\planb\trail_*.png`. I assumed those equal the uploaded `CardArt.Ids`.

## Checks
**`checks\ap2_check.luau` (new; Lune, real modules on `v5_u_fake.luau` + `checks\ap2_fakes\` Net / DataService / EventTally): 99 passed, 0 failed** (log `checks\ap2_check.out.txt`). `ap1_check.luau` was rerun after round 2 (its Config hunk check now also takes out round 2's two blocks): **97 / 0**.

- **K 29/0:**
  - all 11 staged files compile, and every pre equals the project's src;
  - Config.lua minus its 3 blocks = pre;
  - AdminEventBar minus its one block = pre, with the coordinator's EVENT BAR TOP and END ICON marks all there;
  - Lib/AdminEvent minus its block = pre;
  - CosmeticTiers minus its block and the one Span line = pre.
- **D 31/0:**
  - **The new rows:** the AdminRed row (owned-only; no price, crate, pass, robux or code anywhere names it); palette reds with adminblue's period; Span the same; the sparkle shares Admin Blue's tables; the tier style is Event, exclusive and flowing.
  - **Admin Blue unchanged:** its row, palette, sparkle, Span and style are unchanged, and every earlier cosmetic row, palette and sparkle table is identical.
  - **EventConfig:** only PaintId / PaintColor / PaintBucketKey / Shared / Icons changed and the trail fields were added. Own marks are identical, shared marks 1-9 are identical, and isPrize behaves as before for the old kinds.
  - **Pictures:** `trailLayers` in both states, and `paintLayers` = the CIA run's stand-in.
  - **All three events' prizes:** exactly Glider.Admin, Paint.AdminPurple, Rims.SkyRing, Trail.AdminRed.
- **S 13/0** (the real Lib/AdminEvent, the same scenario before and after; three players: fresh A, B owning the green paint + BOOST + Admin Blue's paint and trail, C a late joiner; B caught at 2:30; the shared 10th reached by the late count after the end):
  - A gets `Paint.AdminPurple` written once, after `rec.own = 10`;
  - all three get `Trail.AdminRed` written once, after `rec.shared = 10`, by the eventLate path;
  - 0 Admin Green writes; nothing taken;
  - all 87 calls (chases, cash, crates, eventPaid / eventLate / eventOver, grants) are identical before and after, player by player, except the two prize ids.
- **G 9/0:**
  - the real GarageService: green paint, green BOOST and Admin Red owners equip them; a non-owner can neither equip nor buy Admin Red or equip the green paint;
  - every other Trail card is identical before and after, Admin Blue's included;
  - Admin Red's card has 8 glints in white / pale red and its ribbons in the red palette.
- **B 6/0:**
  - the MONEY RUN bar's last circle draws the 3 trail layers tinted 255, 48, 40, with EXCLUSIVE and the prize ring;
  - everything else in the bar (64 KB dump, 3 counts) is identical before and after.
- **R 8/0:**
  - the whole event's cards are cash, Street, Pro, prizePaint (the can tinted 78, 8, 128) and prizeTrail (the trail art in red); before they were …, prizePaint, prizeBoost;
  - 5 other popups are identical before and after.
- **T 3/0:** the real controller started on the fake. Every toast line is the same as before, except the shared 10th, which now says "EXCLUSIVE TRAIL".

## What nobody has seen
Nothing was played or rendered by the engine. Not seen:
- the red trail on a car (its ribbons, the twinkles and glints in red / white, at speed and at night);
- the shop's Admin Red card and its 3D preview;
- the MONEY RUN bar's last circle, the toast and the results card in the real UI;
- the stand-in's legibility at circle size (it reads mostly as the white car).

**Also not done:**
- The colours are mine.
- An event running when this goes live is mixed: old servers give Admin Green and the BOOST. Start a new one once every server has it.
- **Stale garage words:** the green BOOST row's `event = "Money Run event"` and the green paint's `event = "Admin Abuse event"` describe events that no longer give them. They were left as is.
