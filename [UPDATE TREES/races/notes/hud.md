# hud agent notes (races local copy, 2026-11-06)

## What
HUD second column **CREW / RACES / REWARD** beside SHOP / QUESTS / SETTINGS, every device. Pushed into races.rbxl
(push tool ok, read back, `pushed\` updated, dry run afterwards: all three "already new").

Files (`src\StarterPlayer\StarterPlayerScripts\UI\`):
- `Hud.lua`: `buildMeta` rebuilt around one cell builder (`cell(col, name, order, icon, onActivate, glyph?)`) used for both
  columns. `Side` now holds `Col1` (SHOP / QUESTS / SETTINGS) and `Col2` (CREW / RACES / REWARD) in a horizontal
  UIListLayout (top-aligned, gap `padX`), so everything that already moved `self.side` moves both (phone band, rise for the
  flight joystick, tablet map rule, HIDE HUD loop and ghost, step tween). New: `Hud:col2Shown()` (not TutorialActive),
  `Hud:sideWidth()`, `Hud:flowSide()` (live re-flow on TutorialActive: only the width changes, leftCol follows, tablets
  re-run placeTabletMap), `Hud:stepCol2()` (4 Hz, writes through ui:_put), `cellDot()` (DailyButton's dot: same size,
  pulse 0.63 s to 1.22, same edge-inset rule with margin = padX -> 3 px in). `layoutSide()` lost its `grid` argument
  (the tablet 2 x 2 grid and `hasDailyCell` / `dailyCellShown` / `sideGrid` / `sideIsGrid` are gone). `getElement`
  knows `crew`, `races`, `reward`. PanelHost.adopt gets the three as the first `extra` items (focus order SHOP, QUESTS,
  SETTINGS, CREW, RACES, REWARD, then the rest).
- `padX` = max(20 x size, widest word - cell + 12 x size) (size = tabletK x PC 1.15): phone 20, iPad 30, PC ~28 units.
- `DailyButton.lua`: retired; `Start` does nothing, `state()` = `{ mounted = false }`.
- `ShopIcons.lua`: `DRAW.races` = a start-light tree (upright rounded housing, three round lamps; coordinator's change:
  not a flag, QUESTS' art is a checkered flag), `DRAW.crew` = three people, head and shoulders (a head disc over a dome cut
  from a pill with a UIGradient), middle one bigger. These are FALLBACKS only (user: "hud needs to be astra images"):
  main pushed `ProgressConfig.Icons.races` = rbxassetid://84576933182569 (helmet) and `.crew` = rbxassetid://105899331059417,
  which ShopIcons.draw prefers; both read AssetFetchStatus Success in races Studio (ContentProvider, edit mode).
  REWARD uses "daily" (the gift art id that already exists). ShopIcons re-pushed with comments saying so.

Behaviour:
- REWARD: press = `PanelHost.openDaily()` (toggles); red dot while `LocalPlayer.DailyReady == true`.
- RACES: press = `PanelHost.open("Races")` (until the ui agent adds `MODULE.Races` PanelHost warns "[PanelHost] open Races");
  red dot while `RaceInvites > 0`. (The cyan m:ss chip for the next scheduled race was removed on 2026-11-06 by races-ui,
  fourth pass, user: "dont have hud popup over races": the scheduled races are opt-in and the heads-up card has the
  countdown. See `notes\ui.md` "Fourth pass".)
- CREW: press does nothing (UIKit's click sound only), no toast, no text.
- Col2 hidden while TutorialActive (truthy), re-flowed live.

## Code checks (solo play test in races.rbxl, tagged TestOwner "hud", MockDataStore, sound groups muted, emulator on
client-1; rects = AbsolutePosition space, y 0 = under the topbar; tool `tools\hud_rects.lua`)
Overlap test: every left-HUD button and its drawn word (TextBounds) against cash bar, steering pad, gas, brake, boost,
fly, flight-joystick reach (planFlight circle box), minimap, chase panel / leftCol, CALL CAR, ENTER, top-right row,
speed, Roblox JumpButton / DynamicThumbstickFrame, topbar, leaderboard (approx. 260 px right strip), and word vs word.

| device | state | Side rect | col1 x / col2 x, cell | cash bar | result |
|---|---|---|---|---|---|
| PC HD 1080 (scale 1.418) | foot, drive, tut on | [28,357 198x306] (tut: 85 wide) | 28 / 141, 73 px | [28,924 394x68] | 0 overlaps; SETTINGS word ends 111, REWARD word starts 136 |
| PC 1366x768 (0.983) | foot, drive | [19,247 137x212] | 19 / 98, 51 px | [19,641 273x47] | 0 overlaps |
| iPhone 16 Pro Max landscape (0.977) | drive | [11,32 117x177] | 11 / 76, 44 px | [11,352 124x22] | 0; side bottom 209, pad top 242, joystick reach top 219 |
|  | foot | [11,78 117x177] | | same | only Roblox DynamicThumbstickFrame (activation zone [-100,127 432x354]) |
|  | drive, tut on | [11,32 52x177] | | same | 0; leftCol x 140 units -> 128 px side right |
| Galaxy A06 (0.715, side UIScale 0.874) | drive | [8,4 95x143] | 8 / 59, 38 px | [8,258 90x16] | 0; side bottom 147, joystick top 155, pad top 172 |
|  | foot | [8,52 95x143] | | same | only the DynamicThumbstickFrame zone |
| iPad 10th gen (0.920) | foot, drive, tut on | [29,46 167x259] (tut 73) | 29 / 123, 66 px | [18,715 165x31] | 0 driving; map [29,319 174x174] left edge on the columns', 14 px under them; foot: SETTINGS + REWARD in the thumbstick zone |
| iPad Pro 13 M5 (1.073) | foot, drive, tut on | [34,169 175x273] (tut 76) | 34 / 134, 67 px | [21,920 193x36] | 0 driving; map [34,459 203x203]; leftCol at 218 px, cells end 201; foot: QUESTS/SETTINGS/RACES/REWARD in the thumbstick zone |

- The cash bar has the same rect driving / on foot / tutorial on / off on every device (it never moved).
- The DynamicThumbstickFrame "overlaps" are Roblox's whole on-foot activation zone (the left ~40 % of the lower screen),
  not the drawn stick; column 1 already sat in it before this change (QUESTS / SETTINGS on phones and tablets). A press on
  a HUD button goes to the button; anywhere else in the zone starts the stick. Not changed; the user decides.
- The flight-joystick "overlap" on foot is not real (no joystick on foot); driving, the columns end above its reach
  (planFlight caps it under the column as before; column height unchanged).
- Chip: NextAt = now + 42 showed "0:42" [150,509 56x24] inside RACES [141,462 73x73]; hidden with settings.races = false,
  with RaceState "Lobby", and at 75 s. RaceInvites 1 -> RACES dot; DailyReady -> REWARD dot. (Folder and attributes made
  client-side in the test only.)
- Tutorial: TutorialActive set on the client -> Col2 hidden, Side width 198 -> 85 (PC), 117 -> 52 (phone), 167 -> 73 (iPad);
  back on clear; leftCol follows.
- HIDE HUD (SettingHideHud): Side Visible false and inside the HiddenHud ghost; back after.
- Controller focus (PanelHost.debugFocus): open = Shop, right = Crew, down = Races, down = Reward, left = Settings, up, up = Shop.
- getElement crew / races / reward return the buttons. No Hud / ShopIcons / PanelHost / Bootstrap errors or warnings in the
  client log.
- Screenshots `shots\hud\` (PrintWindow of the races Studio window; the window is narrow, so the view is small). They were
  taken BEFORE the Astra art ids landed, so CREW / RACES show the drawn fallbacks there; the live copy shows the images now.
- Device emulator put back to what it was (edit: not simulating, "default"). MockDataStore cleared. Lock released.

## Not checked
- Real flight (the column's fly position comes from planFlight, called directly; not flown).
- Gamepad layout (metaBadge 10 / 6 px under the cells) and consoles; the chase panel / CAR column while a chase runs
  (only its x was read: right of both columns).
- The look (the user judges): icon readability at phone size, the chip's colour, column spacing.
- The real RACES panel (ui agent) and real server RaceState / RaceInvites.
