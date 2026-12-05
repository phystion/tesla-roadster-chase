# V5 job U: the GLIDER tab, the admin panel, the RING RUN bar and results, the notices (2026-11-28)

Builder U of `contracts\V5b_gliders_build.md`, to `reports\V5_design.md` (G3, G5, G6, R8, section 6, section 7, section 8, section 9 "U").
Everything is in the stage `fixes\stage_v5\src\`. Nothing was written into the project's `src\`; no Studio, no MCP tool, no play
test, no upload. Every hunk is marked `V5 2026-11-28`; `--!strict` is where it was.

**Files: only the 13 of job U.** No file was copied in from outside the list. No hunk is needed in another job's file (section
"FOR other jobs" below).

## 1. Checks and counts

| check | file | result |
|---|---|---|
| compile (Lune 0.10.5 `luau.compile`, every job U file) | `checks\v5_u_compile.luau` | **13 / 0** |
| job U's check, run on the STAGED files (job U's + S's, D's and F's as they stood at 2026-11-28 ~08:5x local) | `checks\v5_u_check.luau` (+ `v5_u_fake.luau`, `v5_u_fakes\Net.lua`) | **359 passed / 0 failed** |

`v5_u_check` by section (the fake world is a2's `a2_fake.luau` carried over, plus Model methods, stub services, and a
`task.wait` that yields a spawned thread to the check):

- **M 3: MONEY RUN's bar, before (src + `pre\src`) / after (src + `src`): every instance, property, tween and delay the same**, 4
  screens x 5 counts + a toast + hide (2,720 instance rows, 460,774 bytes of dump).
- **R 3: the results the same before / after**: RUN FROM THE CIA (caught 0 / 4, done 10), MONEY RUN (showEvent x3, showEventMarks
  x2), a reward code (cash, crate, boost, item), on 3 screens, with their delays run and their tweens compared (301,033 bytes).
- **C 6: every panel command the same**: every row's every button pressed with its boxes empty and filled (37 presses): the same
  Net sends before / after. `fitFor` the same on 8 screens x 8 row heights; `layoutFor(k 1, h 0)` = `fitFor` everywhere.
- **L 48: the panel's new layout** on 667 x 375 (touch) and 1920 x 1080: a kept order read (unknown id and a repeat dropped, a new
  row appended in Config.Panel order), LayoutOrders follow it, k / h / place read back; every grip's hit area >= 44 px (least 44.1
  px at the phone's scale, 45.3 px on PC); the order grips' hit areas lie under the line's buttons; the scroll bar (8, silver, 0.15,
  inset); a drop re-orders and sends `AdminAbuse "panel" {...}`; a second change within the second is queued and goes with the
  latest order; the arrows move one place and stop at the top; the size grip keeps k in 0.6 .. 1.6, the scale never under 0.72,
  never wider than the screen, the height never under the header + two rows, past every row = h 0; the right stick scrolls 70
  units in 0.1 s and never past the top; the arrows shown only with a gamepad as the last input; no warning.
- **T 2**: the TABS are today's with GLIDER right after TINT; the row's fields as the design's.
- **G 41**: **every other category's card, every row, flat and not, the same before / after** (130,233 bytes); each of the 9 glider
  rows with `card = 0` draws THE SWATCH (fill = main, the white-to-grey gradient, the accent band; CHECKER 8 squares; NEON PULSE its
  palette; CLASSIC red / white), no words on any; `card = 12345` draws CardArt's `rbxassetid://12345`; `equippedId` the same for
  the 11 old slots, nil for Glider with none equipped, the equipped one when set; the Admin row `ownedOnly`; SLOT_TEXT.
- **S 169: the RING RUN bar on the 8 devices of design section 7** (S's real SkyConfig: goal 20): the width cap, clear of the
  notches, the top under the top bar, TV title-safe, inside the safe height, the 10th circle the ADMIN GLIDER + EXCLUSIVE, `12 /
  20`, 6 marks lit at 12; at 20 rings / SkyPaid 9: the bull's-eye shown, the 10th not lit, pulsing, gold words, the nine ring marks
  lit; SkyPaid 10: lit, bull's-eye gone; the glider toast with its disc, a plain toast hides it; `Bar.show()` = MONEY RUN's again.
- **Y 51: the results**: `itemsForSky(10)` = `cash:56000 crate:Streetx2 crate:Prox2 prizeGlider:Admin prizeRims`; 9 = no glider /
  rims; on the 8 devices: the card inside 90 % of the safe area, the ADMIN GLIDER card, the A glyph on a gamepad (PC with a pad, TV),
  none on touch, A / Return / B bound while it shows, a press closes and unbinds.
- **N 8**: needGlider's words / icon / fallback; skyOpen "JUMP: GLIDER"; Icons.glider ""; the notice shows the SHOP art, then the
  glider's art once it has one; every other notice key the same as today.
- **P 15**: the pop with no bar = the cyan pill (CLASSIC GLIDER + disc) after the grace; once per id; with the controller started and a
  RING RUN on: the bar's spec carries the layout and prize glider, the pop is the bar's line ("SUNSET DOME GLIDER" + disc), no pill;
  the landing's skyPaid line "ADMIN GLIDER  EXCLUSIVE RIMS" with the disc; a ring mark's line as before; MONEY RUN's line as before.
- **V 13**: ItemPreview "Glider" (D's real `Gliders.model` on the fake: the Admin model 14 parts); no id = nil; ItemVisual's glider
  view (TWIN ARC 12 parts, only the camera moves); `Showroom:setGlider` (in the set, x0.75, the canopy's middle 13 over the floor,
  turns with the turntable, the same id = no rebuild, nil removes); the Glider view's numbers.

**Today's checks of section 10 that touch my files:** `fixes\stage_a2\checks\a2_ui_check.luau`: its M (MONEY RUN's bar) and R (the
results) are carried into `v5_u_check` M / R with "before" = `stage_v5\pre\src`; its S (RING RUN's bar) and Y (its results) are
carried to the new numbers (goal 20, the glider prize) in `v5_u_check` S / Y. Its H and A are SkydiveHud's (job D). The original
`a2_ui_check` itself reads `stage_a2` and was not re-run.

## 2. What changed, file by file (sizes in bytes, before -> after)

- **`Shared/ProgressConfig.lua`** 79,471 -> 79,733: `Icons.glider = ""` (the Astra id goes here later).
- **`Shared/NoticeConfig.lua`** 6,057 -> 6,457: `Reasons.needGlider = { text = "YOU NEED A GLIDER", icon = "glider", fallback = "shop" }`;
  `skyOpen` "JUMP: PARACHUTE" -> "JUMP: GLIDER".
- **`Client/UI/Notice.lua`** 9,171 -> 9,407: `Notice.show`: a reason whose icon art is "" shows its `fallback` key's art.
- **`Client/UI/CardArt.lua`** 14,939 -> 21,442: `has` / `draw` know "Glider" (a row's `card`: a non-zero number or a non-empty
  string, drawn as the Body images); NEW `gliderSwatch(id | row)` (D's `Gliders.swatch`, else the row's colours; CLASSIC red /
  white), `gliderBand(card, id | row)` (the accent band across the lower third; CHECKER 2 x 8 cells = 8 accent squares; NEON the
  palette), `gliderDisc(parent, id | row, d)` (a round swatch, its stroke a darker shade of it on its edge).
- **`Client/UI/Garage.lua`** 127,619 -> 129,350: `TABS` + the GLIDER row after TINT; `equippedId`: nil for Glider when nothing is
  equipped (every other slot as before); `drawCard`: the Glider swatch branch (after CardArt's own branch, so art wins once there);
  `SLOT_TEXT.Glider = "Opens in a dive."`; `renderItems`: nothing equipped -> the first card shown is the one picked.
- **`Client/UI/ItemPreview.lua`** 15,199 -> 16,690: kind "Glider" (`attach(card, "Glider", { Glider = id })`: `Gliders.model` in a
  ViewportFrame, `VIEW.Glider` dir (-0.6, 0.55, -1) fill 0.86, no CosmeticFx); a failure warned once per id.
- **`Client/UI/ItemVisual.lua`** 61,192 -> 63,194: `VIEWS.Glider`, `KIND_SWAY.Glider` 0.25; the detail view = ItemPreview "Glider";
  `spec.whole` with a glider: the car in your look, the glider's canopy 9 over its roof, its box framed at every angle of the turn.
- **`Shared/Showroom.lua`** 29,618 -> 31,624: `GARAGE_VIEWS.Glider` (eye (10, 13, 30), look (0, 7, 0), screenX 0.32, fov 52,
  present -0.55); `setGlider(id?)`; `_poseTable` turns it (one PivotTo); `destroy` removes it.
- **`Client/Controllers/MenuController.lua`** 55,476 -> 56,360: `showroomGlider()` (in `refreshShowroomCar` and on "garageView").
- **`Client/UI/AdminEventBar.lua`** 27,216 -> 35,294: a mark with `glider` = the glider in 3D (else its swatch disc); a mark with
  `land` = reached only once paid (`Bar.reached`), the TARGET state (gold pulse, the bull's-eye); `spec.layout` (width cap, under
  the top bar, title-safe; `Bar.debugInset` / `debugTV` for tools); `Bar.toast(text, gliderId?)` with the swatch disc.
- **`Client/UI/AdminRunResults.lua`** 36,028 -> 41,792: card kind "prizeGlider"; `eventCards` adds it (before the rims) for a mark
  with `glider`; `present(..., opts)`: `opts.safe` (the probe ScreenGui's safe area, 90 %, centred there, `Results.debugSafe`),
  `opts.pad` (the A glyph, A / Return / B bound while it shows, unbound by `hide`); `showSky` passes both.
- **`Client/Controllers/AdminAbuseController.lua`** 34,058 -> 40,669: `stepSky` adds `layout` / `prizeGlider` to the RING RUN spec;
  NEW `gliderName`, `markGlider`, `giftPill`, `showGift` (+ `Controller.showGift`); `markWords` says a glider mark's name; the
  "skyPaid" toast carries the glider; the "skyGlider" word.
- **`Client/UI/AdminAbusePanel.lua`** 22,321 -> 42,289: the size grip, the order grips + gamepad arrows, the drag / re-order / stick
  input, `Panel.layoutFor`, `cleanOrder`, `layoutState`, the kept layout read at build and sent (once a second), the scroll bar.
  `fit` uses `layoutFor` (= `fitFor` at k 1 / h 0); the commands' code is untouched.

## 3. Numbers and guesses that are mine

- The swatch's band: y 0.54 .. 0.74 of the card; the disc's accent centre 46 %; the toast disc = the toast's text size + 4.
- The showroom: "open over the car at (0, 13, 0)" read as **the canopy's middle at y 13** (pivot = 13 - 0.75 x GliderUp); the shop
  turntable's view "glider open 9 over its roof" read as **the canopy's top line 9 over the roof** (pivot = roof + 9 - GliderUp).
- The menu turntable shows a glider not only for a PICKED glider (the design's rule) but also, while the Glider view is up and nothing
  is picked, the equipped one or the first row (else the view opened on an empty sky). Every other view: none.
- The pop: a 1.5 s grace before it looks for a film (the film's order comes right after the gift), 180 s at most waiting; the pill's
  cyan 90, 220, 255, its words in that tint over a 78 % darkened fill, 2.4 s; a name without the word GLIDER gets it
  ("CLASSIC GLIDER", "SUNSET DOME GLIDER").
- The panel: MIN_H 160 units; the order grip at the card's right, 6 in, 1 down; arrows 22 units left of it; k's width rule (the
  corner follows the finger, the top-left stays); a kept h is read back clamped to 120 .. 4000.
- The bar layout's HUD scale from the screen (UIController's rule): on a TV the top bar is subtracted (UI 1.632 at 1080p; the design's
  table says 1.725, which did not subtract it). The bar on a TV: 914 px wide, top 64 (title-safe 54).

## 4. Where I left the design, and why

- **The order grips' 44 px hit area cannot fit the title line on a phone** (44 px = 61 units at the 0.72 floor; the title line is 20
  units, the line's buttons start 3 under it): the hit area is 44 px square but sits UNDER the line's buttons (ZIndex 1), so those
  keep every press and the grip takes the rest (title band, padding, gap). The panel's scroll / drag elsewhere are as before.
- **The results' safe area** is read by a short-lived probe ScreenGui (CoreUISafeInsets) because the results' own ScreenGui ignores
  every inset (its dim must cover the whole screen); the card is then centred in that area and scaled to 90 % of it at most.
- **The A glyph on OK**: the button's text becomes "   OK" (room at its left for the glyph); only for `showSky`.
- The bar's prize uses `m.glider` / `m.land` on the marks (S's rows) rather than `spec.landMark`, so it needs no field of S's spec;
  `spec.prizeGlider` is the fallback id.

## 5. What only a play test shows

The swatch cards and the 3D glider in the detail card and both turntables (framing, light, the glider's lines in a ViewportFrame:
Beams do not draw there); the showroom glider's place over the car; the bar's narrower width on PC / tablet (560 units: PC 794 px
against MONEY RUN's ~1,050) and its new top under the top bar; the pulsing target circle; the pill and the toast with the disc; the
results' A glyph and keys on a real pad; the panel's grips on a phone at the 0.72 floor (a finger on the STOP button's top edge), the
corner resize feel, the re-order drag with the ghost (a CanvasGroup copy of the card) and the drop line, the right stick; the kept
layout across a rejoin (needs S's `commands.panel`).

## 6. Faults found and not fixed / for the coordinator

- **I killed two `lune.exe` processes** with `taskkill /IM lune.exe` while stopping my own hung run (~08:4x local): one of them may
  have been another builder's check run. If S, D or F reports a check that died without output at that time, that is why: re-run it.
- `Garage:renderItems`' first-card pick and `MenuController.showroomGlider` are checked by reading the code only (the fake cannot
  build the whole shop page or the menu).
- In a ViewportFrame the glider's lines (Beams) do not render: the shop shows the canopy without lines.

## 7. FOR other jobs

Nothing needed. Job U reads: S's `Config.Cosmetics.Glider` (rows as built), `SkyConfig.Marks[10] = { land, glider, rims }`,
`barSpec().prizeGlider`, `Net "AdminAbuse" "skyGlider" { id, why }`, `"skyPaid" { from, to }`; D's `Gliders.model / swatch` (with
fallbacks to the rows when it is missing). S must send "needGlider" (NoticeConfig holds it now) and keep `commands.panel` accepting
`{ ax, ay, k, h, order }` (the client clamps the same ranges).
