# MAP: porting record (DO NOT PORT)

**DO NOT PORT ANY OF THIS TO THE LIVE GAME** (user, 2026-11-06, twice: "do NOT port to live game ever yet"). This only records what the heist copy has, for the day the user asks in their own words. Nothing here was run anywhere but `[UPDATE TREES\heist.rbxl` (`instance:dce-2h3`).

## New scripts (all ModuleScripts under `StarterPlayer.StarterPlayerScripts.UI`; files under `heist\src\StarterPlayer\StarterPlayerScripts\UI\`)

| DataModel path | File | What |
|---|---|---|
| `UI.MapIcons` | `MapIcons.luau` | the map icon set, drawn from frames in ShopIcons' line language: `draw(name, parent, size, color, pos?)`, `has(name)`, `badge(parent, size, name, color, pos?, ink?)` (the marker look; ink: the grey markers' light icon), `shade(color, k?)`, `inkOn(color)`, `NAMES`. 41 icons. Districts: `home garage downtown uptown stuntpark industrial coast forest venue suburbs`. People: `talk talkOffer talkDone boss`. Head marks: `bang bubble`. Goals: `token ring zone sky target pin clock check`. The map's own: `map nav`. Missions: `m_firstflight m_tipoff m_roadblock m_harbour m_engineer m_cloudring m_skyline m_gala m_crusher m_lookout m_key m_testdrive m_boss m_getaway m_escape`. Unknown names draw a dot |
| `UI.MapMarkers` | `MapMarkers.luau` | the marker registry (DESIGN.md contract): `set`, `clear`, `get`, `all`, `Changed`, plus the player's waypoint, the "ping": `setWaypoint(pos?, exact?)` / `waypoint() -> (Vector3?, exact)` (marker id `"waypoint"`, icon `pin`, pinned; exact = a real place with its real height), `WAYPOINT_COLOR` |
| `UI.MapData` | `MapData.luau` | GENERATED ground layer (`tools\map_data.lua`, edit mode): water (the sea as strips + caps on a smoothed shoreline, the river under the west viaduct, the park pond), sand, forest canopies, the park, plazas / lots / decks, building footprints, stunt structures, the boardwalk path, the shoreline, district marker anchors, the first gate of every stunt. 631 rects, 17.6 KB |
| `UI.MapLayers` | `MapLayers.luau` | the renderer both maps share: draws MapData + the roads (from `Shared.RoadNetwork` at run time: 538 edges joined through plain 2-way nodes and simplified to 228 segments, casing under fill, highways on top, flyovers above) into a canvas, everything in canvas Scale, split into 768-stud tiles per layer (hidden tiles cost nothing, tiles are built the first time they come into view). Round 3: the stunt starts' diamonds off (`MapLayers.STUNTS = false`: "keep map more simple") |
| `UI.MapRoadNames` | `MapRoadNames.luau` | (round 3) street and highway names along the roads, like Apple Maps: the names of the world's own street signs (`build\map\streetfurniture.lua` COLNAME / ROWNAME / ROADNAME, title case: "Aspen Ave", "1st St", "Ring Hwy"... 34 names, every RoadNetwork edge named), each name's edges joined into polylines; `place(k, opts)` puts the labels on straight stretches, turned with the road, never upside down (north-south ones read from the bottom up), repeated every 520 units along long roads, never overlapping one another, the district names or the badges; side streets from k 0.17, dirt roads from 0.24, highways always; `new(layer, X0, Z0, W, H, look)` renders them on a canvas layer (canvas Scale positions, HUD-unit text) |
| `UI.MapPing` | `MapPing.luau` | (round 3, moved in round 5) guidance to the ping: at the BOTTOM of the screen, in the middle, a real 3D arrow (parts in a WorldModel in a ViewportFrame) that points at the ping from the camera and, centred right under it, the distance in metres (2.5 studs = 1 m, ProgressionService's `STUDS_PER_M`; an exact waypoint counts its real height, a map tap the flat distance), nothing behind them (the text has the HUD popups' dark outline: charcoal, 2), sized with the HUD's scale (UIController's) on every device, in its own ScreenGui in the safe area (CoreUISafeInsets). Placed every 0.25 s from the live HUD's real boxes (the HUD's root, MissionHud's Root, Roblox's TouchGui): as low as it goes in the middle, just above what stands there, always right above TELEPORT TO ROAD; never higher than 35 % of the safe area from the top (no room: hidden until there is). A pin badge on a stem in the world at the ping (BillboardGui, AlwaysOnTop, the same size on screen at any distance; an exact waypoint's at its own height, a map tap's on the ground found under it once streamed in); clears the ping on arrival (40 studs on the map, 30 of height for an exact one). Hidden in menus / talks / while a call card is open (`HeistCall`) / the tutorial / with HIDE HUD; the on-screen part also while the world map is open |
| `UI.WorldMap` | `WorldMap.luau` | the full map (see below) |

## Replaced files (full replacements; the game's versions are in `heist\pre\Minimap.lua` / `MinimapPOI.lua`)

**`UI.Minimap`.** Same API and fields other code reads (`Minimap.new(ui, parent, size, pos, anchor)`, `:update(heat)`, `:destroy()`, `root` = a Frame named `Minimap` under the HUD root with `Size = size x size` offset, `size`, `range`, `k`, `canvas`, `rim`, `arrow`, `dots`), so Hud, DayNightBadge, DailyButton, TutorialOverlay and PanelHost need no change (checked by grep in the heist Studio: they read `root`, its Position / AnchorPoint / Size offsets, and find it by name under `HUD`). What changed and why:
- the look: a raised bezel (darker lip under it, a soft 3-frame shadow, a top-lit gradient, its rim a darker shade of it with `BorderStrokePosition.Center`) round a map window sunk into it (a top shade); the window clips exactly (square, so ClipsDescendants matches it; the old rounded frame let roads show in its corners). The user's request: "improve the map".
- the ground: the real map from `MapData` (water, sand, forest, the park, plazas, buildings, the boardwalk); the old one had roads only.
- roads: drawn at 0.62 of their real width with a dark casing (highways wider and lighter, flyovers on top), from the same RoadNetwork. The old roads were 2-4 px lines.
- the player: a bold navigation chevron (white over a dark copy, a soft cyan glow), not a circle with a chevron.
- North stays up (a turning window can't clip), with N, E, S and W on the bezel (round 3; the first build had only the N).
- the stunt starts came from MapData (baked in edit mode), not from `StuntGate` tags (only streamed-in gates were ever shown); since round 3 they are not drawn at all (`MapLayers.STUNTS`).
- rim red in a chase (heat > 0), as before; silver on mouse hover. Cops (Shared/CopView), other players and the parked car keep their old rules; dots clamp to the square rim.
- click / tap opens the WorldMap (a transparent button over it).
- hidden while the LocalPlayer attribute `TalkActive` is true (its body frame, not `root.Visible`, which the HUD owns for HIDE HUD).
- new fields for MinimapPOI: `window`, `half`, `marks` (a layer on the canvas), `overlay`, `hereX` / `hereZ`, `X0 / Z0 / W / H`, `hook(key, fn)` (fn(minimap) after every update), `toWindow(x, z)`; `Minimap.navArrow` (WorldMap uses it); `debugPose` (previews only).
- `update` stays at the HUD's ~15 Hz; the canvas moves in whole pixels (everything on it moves together); tiles are checked again only after 48 studs of movement; dot properties go through `ui:_put`.

**`UI.MinimapPOI`.** Same self-mounting pattern (re-mounts when the HUD is rebuilt; no Hud hook). What changed and why:
- markers are MapIcons badges (a disc in the place's colour, rim and lip a darker shade of it, the icon in dark ink or white by the colour's brightness) instead of glyphs on charcoal circles (the user: "logos on map -> see what we did for the quest").
- district anchors come from `MapData.districts` (computed in edit mode; hand picks for Downtown, Forest and Coast in `tools\map_data.lua`), not from whatever had streamed in (the old Forest marker sat in the city: the Forest folder spans the whole world). Suburbs added. Since round 3 the districts are names only (no badge, no colour), and Home / Garage are grey place badges with their icons, not pinned. `MinimapPOI.DISTRICTS`, `anchor(id)`, `lit(id, marker)`, `LitChanged`, `GREY` / `GREY_INK` / `QUIET`, `nameLabel`, `pointer` are shared with the WorldMap (and MapPing uses `pointer` for its stem).
- every `MapMarkers` marker shows (people, course starts, the active objective, the waypoint), in its colour while it has a quest for you now (`lit`), else a smaller grey badge under the coloured ones; `pinned` ones (the objective, the waypoint) sit on the rim with a pointer outside them, `pulse` ones pulse (a looping UIScale tween), `z` orders them; a marker on Home's / Garage's badge moves to that badge's upper right.
- unpinned badges ride the canvas (no per-update work); far ones (past 1.6 x range) are hidden; pinned ones are placed in the minimap's own update (`Minimap:hook`), in step with the map.

## Round 3 (2026-11-06, the user's map feedback from their play test)

The user's words: "for map opening it should automatically open cursor on console/cconmtroller.", "Scale top of map better for mobile view.", "make it so clicking on a map icon you can do and directs you to that place.", "for streets and highways add text like apple maps.", "For pings also put a gyroscope arrow on screen and put how many m away.", "ping should be a billboard gui in map.", "lets keep map more simple.", "For places with a quest, make them have a color, ones with out one make them grey.", "Some things like locations no need to have icons for them just text."; then, to the coordinator's two questions: compass "Add E, S and W", Home and Garage "Hide when off the minimap".

| Asked | Done |
|---|---|
| gamepad: the cursor on opening | WorldMap: opened with a pad (the last input) or with the HUD's cursor on, Roblox's virtual cursor comes on over the map through `PanelHost.cursorAt(window)` (PanelHost counts it as its own: its watcher doesn't move it to SHOP); off when the map closes (unless it was on before). While on: every place / marker / district name has a Selectable hit area (the cursor slows over it, a cyan ring shows), the X / zoom / re-centre buttons are Selectable; A on a place puts the waypoint on it, A on a button lets the cursor click it, A on the open map pins where the cursor is (`GetMouseLocation` follows the virtual cursor), A outside the panel closes. Right stick pans, LB / RB zoom, D-pad down / Select turn the cursor off / on, B / D-pad right close. No pad (Roblox declines): the old cross + A |
| phone title row | slim on phones: 26 units (was the 44 px touch floor: about 56 units on an iPhone 7, a sixth of the screen), the icon 16, MAP 12, the X 26 with an invisible 44 px tap area behind it. Tablets / PC as before |
| tap an icon: go there | a tap (or the cursor's A) on a person, a course start, the objective, Home, Garage or a district name puts the waypoint ON that place (exact for markers: their real height) and MapPing guides you; a tap on the waypoint or the place it's on removes it; the open map still pins the spot; a pinned place's chip on the edge brings the view to it. The waypoint on another badge sits at its upper left so both show and both can be tapped |
| road names | MapRoadNames on the world map (not on the minimap: at its zoom the names would be 7-8 px on a phone and crowd the little window) |
| ping: arrow + metres + world marker | MapPing (above) |
| simpler; quest places coloured, the rest grey | `MinimapPOI.lit`; grey badges are smaller (x 0.82) with a light icon and under the coloured ones. Cut: the district icons (names now), the stunt starts' white diamonds (43, unlabelled), Home / Garage on the minimap's rim |
| locations as text | districts are names only, small spaced capitals (Michroma) on both maps; on the world map a name moves under / over its anchor or is left out at that zoom if it would cover a badge or another name |
| compass | N, E, S, W on the minimap's bezel (N in silver, the rest a step dimmer) |
| Home / Garage | grey places with their icons, never pinned: off the minimap they don't show; on the world map like the rest |

## Round 4 (2026-11-06): click feedback on every place of the world map

The user's words: "make it so for each location on map add click effects and ability to click on them to go to them". The coordinator's reading: every location stays clickable as in round 3 (a click puts the ping on it and MapPing guides you there; "go to them" = the ping, not a teleport), plus clear feedback; text-only places get a soft highlight behind the name; phones too (touch has no hover); anything still not clickable made clickable. Only `UI.WorldMap` changed (the minimap still opens the world map on a click).

| Asked | Done (`UI.WorldMap`) |
|---|---|
| hover (PC) | the place under the mouse grows to x1.15 over 0.09 s and its face goes 24 % toward white (the hover tick, `UIKit.sound("hover")`, at most every 0.08 s). Found by the same `hitAt` a tap uses (so what grows is what a click picks); none while the mouse is over the zoom / re-centre buttons or off the window. The pad's virtual cursor: the same, from the hit areas' MouseEnter / SelectionGained, plus round 3's cyan ring |
| press, pop | pressed (mouse button / finger down on it) it shrinks to x0.84 and brightens; dragging past the tap distance lets it go; released as a tap it pops (x1.22 in 0.08 s, then settles back with a small overshoot, 0.22 s Back) and `pick` puts your waypoint on it (the confirm sound; the back sound when it removes it). The pad's A: a quick shrink (0.06 s) then the pop. Released off the place or too late: it just goes back |
| names (text-only places) | the district name's own background is the highlight: silver at 0.82 transparency hovered, 0.7 pressed, none at rest, rounded (6), padded 7 / 3; the letters a step brighter; the name scales like a badge |
| the ping landing | the waypoint's pin drops in from 0.9 of its size above its spot with a small bounce (0.45 s Bounce, on a UIPadding inside the badge so the badge's own place is never fought: AnchorPoint stops at 1), and 0.17 s later (when the bounce first touches down) a ring in the pin's colour ripples out from the spot: x1 -> x3.2 the pin's size, fading, 0.55 s, under the pin, then removed. Only for a new spot while the map is open (moves under a stud don't replay it; opening the map with a waypoint already set doesn't) |
| phones | touch has no hover (the mouse hover needs `UserInputService.MouseEnabled`, a finger clears any hover left from a mouse, and the hit areas only exist for the pad's cursor): the press, the pop, the drop, the ripple |
| still not clickable | your parked car (on foot) was a plain dot: now its own white square (9 / 10 units, phone / PC) that a tap or the cursor's A picks: the waypoint goes exactly on it; the waypoint pin then sits at the car's upper left (like on Home / Garage) so both show and both can be tapped. Police and other players are moving things, not places: still not tappable. A road name tap pins the road where you tapped (the open-map rule), with the drop and the ripple |

Kept from round 3: the objective's pulse (it now runs on the same `Fx` UIScale: stopped while the objective is hovered / pressed / popping, started again from wherever the scale is, so it never jumps); a chip on the window's edge (a pinned place out of view) gets the same hover / press / pop and still brings the view to the place (the click sound).

## Round 5 (2026-11-06): the ping's indicator at the bottom, and `m_escape`

The user's words (through the coordinator): "make indicator bottom of screen not top and dont add backdrop or anything behind it. should be centered arrow and m text under it", then, after a test that still had the old one (the new one was on disk, not yet pushed): "why is the hud arrow i talked about you didnt change to bottom of screen or scaling/designing as i asked". The coordinator's reading: bottom centre; no pill, shadow or panel; the arrow turning as before; the metres right under it, both centred, a dark outline on the text; sized with the HUD's scale on every device; clear of the touch pad / pedals / BOOST / FLY, the tablet speed pill, TELEPORT TO ROAD (just above it while it shows), TalkPanel during a talk (hidden), MissionHud's banners, the PC gauges; the world pin unchanged. And MISSION will set quest objectives as the ping (`MapMarkers.setWaypoint(pos, true, tag)`, some in mid-air): an exact waypoint keeps its real height.

| Asked | Done (`UI.MapPing`) |
|---|---|
| bottom centre, nothing behind | the `Indicator` frame (transparent) in its own ScreenGui (`HeistPing`, CoreUISafeInsets, DisplayOrder 49): the arrow's ViewportFrame (58 units, phones 50) and under it the distance (19 units, phones 16, BuilderSansBold, silver, `UIStroke` charcoal 2 at 0.15 like the HUD's bare popup text), both centred on the middle of the whole screen (UIController's back layer), kept inside the safe area |
| scaling | a `UIScale` on the indicator = UIController's `ui.scale` (the HUD's), so the arrow, the text and the gaps grow with the HUD: 1.419 at 1920 x 1080, 0.919 at 1280 x 720, 0.797 / 0.790 on the two phones, 0.922 on the iPad (the topbar and the safe area's insets counted). The old pill was squeezed into the top bar band instead (at most x1.25) |
| clear of what's at the bottom | every 0.25 s from the live boxes (AbsolutePosition / AbsoluteSize): the HUD's root (looked into where a layer is big and see-through, like the drive layer and the tablet's touch cluster), MissionHud's `Root` (tracker, banners), Roblox's `TouchGui.TouchControlFrame`. The spot = the lowest of the safe area's bottom (12 units over it, phones 8) and "just above" (10 units) each box in the middle column that touches nothing; up at once, back down eased (0.18 s); never higher than 35 % of the safe area from its top (no room = hidden until there is) |
| TELEPORT TO ROAD | always right above it while it shows (RoadButton's `ToRoad` holder on the HUD's drive layer), never in a gap under it (on a tablet with the leaderboard on, the speed pill moves right and there is room under it) |
| TalkPanel | hidden in a talk (TalkActive, as before) and while a call card is open (TalkPanel's `HeistCall` ScreenGui enabled: a talk from afar, which keeps the HUD and takes the bottom centre first) |
| MissionHud's banners | they sit 30 % down: the indicator only comes near one when stacked over TELEPORT TO ROAD on a small phone; checked with a TIME'S UP banner up on both phones: it fits under it. With no room it would hide for the banner's few seconds |
| world pin | unchanged; an exact waypoint's pin, arrow and metres keep its real height (a token in mid-air stays there; the metres count the height: a token 290 studs up and 141 across reads 130 m); a map tap's pin stands on the ground under it |

`m_escape` (MapIcons): MISSION's LOSE THEM names it (`icon = "m_escape"`, `iconAlt = "m_getaway"`). The QUESTS panel's police car with its red and blue roof lights, as the coordinator asked. Tried beside it on the cards (big, the offer card's wells, the tracker's): flashes off the light bar (read as ears at 72 px, specks at 24) and speed lines behind it; the plain car read best.

## The WorldMap

- (Round 3 changes: the section above.) Opens from: a click / tap on the minimap, **M** (keyboard) and **D-pad right** (gamepad). Keys checked first by grepping every `KeyCode.` / `BindAction` in the heist Studio: nothing binds M (MENU lost M on 2026-10-24: "pressing m takes you to menu it shouldnt"; the coordinator's list called M taken, the code doesn't), and D-pad right is only taken while the POLICE picker / radio panel / SETTINGS are open (the map passes it on then). To use another key: `WorldMap.KEY` / `WorldMap.PAD` at the top of the file. G was the other free candidate.
- Closes with: its X (drawn from bars), a tap OUTSIDE the panel (GetGuiObjectsAtPosition check: taps on the panel never close it), Esc, B, the same key / button; also when a PanelHost panel opens, a talk starts (`TalkActive`) or the HUD goes (menu, garage).
- Pan: mouse drag, one-finger drag, right stick. Zoom: wheel, pinch, LB / RB, the + / - buttons (about the pointer / the pinch / the middle). The arrow button re-centres on you. A tap (gamepad: A at the cross in the middle) sets the waypoint there; a tap on it removes it. Bounds: `MapData.bounds` = `workspace.Map` `WorldMin` / `WorldMax`.
- Shows: the same ground and roads (MapLayers) with the road names (MapRoadNames), the district names (round 3: names only; one moves under / over its anchor or is left out at that zoom when it would cover a badge or another name), Home and Garage (grey places), every MapMarkers marker (coloured while it has a quest for you, else grey), police / other players (dots), your parked car (round 4: a place you can tap), you. Pinned markers out of view (the objective, the waypoint) get a copy on the window's edge with a pointer (kept off the zoom column); a tap on that copy brings the view to the place. Round 4: every place answers a hover / press / tap (the section above).
- Two ScreenGuis: `HeistMapDim` (DisplayOrder 60, `ScreenInsets.None`, `IgnoreGuiInset`, a modal dim so a locked mouse is freed) and `HeistMap` (61, `CoreUISafeInsets`, UIScale = `ui.scale` like the HUD): above the HUD (50) and the panels (52 / 53), below PurchaseScreen (70). While open it sets `UI.modal` (the HUD's own keys rest) and binds A / B / Esc / D-pad right / LB / RB above the car's A / B (they'd FLY / BOOST otherwise). The triggers still drive (DriveController reads them straight from UserInputService), so the map doesn't use them.
- Built on the first open and kept hidden; rebuilt when the device class, scale or screen size changes. Phone / PC / console layouts from `ui.phone` / `ui.scale` (consoles get the 10-foot scale the HUD has).

## The quest / mission icons (redrawn 2026-11-06)

User, after seeing the map: the district icons look good; "for the quest icons those need to be improvbed -> not via astra but just look improved use method used in quest to make them make more sense". Done the QUESTS panel's way (2026-11-01): literal pictures from simple shapes, ~40 tries drawn at their real sizes in the edit view (map badges 17 / 22 / 27 / 34 px, MissionHud's 40 px tracker well with the icon at 24, TalkPanel's offer well 76 / 58 px with the icon at 0.6 of it), the clearest kept. All in `UI.MapIcons`; the only other change is in `UI.MapMarkers` (the waypoint's icon `target` -> `pin`, since `target` is now a person).

| Name | Picture | Used by |
|---|---|---|
| `talk` | a person (round head over round shoulders) with a speech bubble | person markers (`npc_<id>`), TALK's head marker for a talk target |
| `talkOffer` | the person with an exclamation mark | person markers, TALK's head marker, the offer card's fallback |
| `talkDone` | the person with a check | person markers |
| `boss` | The Boss in his suit and tie (jacket halves round at the shoulders, a V with the tie down it) with a speech bubble | The Boss's person marker (MISSION) |
| `bang` | head mark: a bold "!" alone (the bar tapering to a round end, the dot under it), a rim in a darker shade of its colour | TALK's 3D marker over a person who has a mission for you (about 88 px on a billboard) |
| `bubble` | head mark: a speech bubble alone with three dots in it (the dots in the rim's colour, from 16 px), the same rim | TALK's 3D marker over someone to talk to |
| `token` | a cut gem (the courses' tokens are cyan gems) | course markers, the active objective |
| `ring` | the car flying through a ring, speed lines behind it | course markers, the active objective |
| `zone` | a flag planted in a ring on the ground | the active objective (reach a place) |
| `sky` | the car up over a cloud | course markers (sky courses) |
| `target` | the person with a map pin beside them (the person to go to) | the active objective of a talk mission |
| `pin` | a map pin | the player's own waypoint (`MapMarkers.setWaypoint`) |
| `clock`, `check` | kept as they were (they read fine) | |
| `m_firstflight` | the Roadster lifting off on one big jet flame, a gem above | the mission's tracker + offer card |
| `m_tipoff` | a megaphone with two sound waves | the same |
| `m_roadblock` | a road barrier with diagonal stripes (clipped in a frame) and a traffic cone | the same |
| `m_harbour` | a banded lighthouse, a dashed hop from pad to pad, waves under them (bands from 24 px, waves from 30 px) | the same |
| `m_engineer` | a jet's flame (two tongues) and a wrench standing beside it, its jaw open (asked: crossed; crossed, the two merged into one blob at 24 px, so side by side) | the same |
| `m_cloudring` | the car through a ring up in the clouds | the same |
| `m_skyline` | two towers, a dashed hop path up to a floating deck | the same |
| `m_gala` | an envelope with a star seal | the same |
| `m_crusher` | a press coming down on a car, crash lines at its sides (arrows down from 30 px) | the same |
| `m_lookout` | binoculars | the same |
| `m_key` | a car key: the fob with two buttons, the blade with teeth | the same |
| `m_testdrive` | a car parked on top of a tall tower (solid under 30 px, windows from 30 px), an arrow up | the same |
| `m_boss` | The Boss, the suit and tie alone, big | the same |
| `m_getaway` | the Roadster speeding away, speed lines behind it, a police car further back (its red and blue lights keep their colours: no `Icon` attribute) | the same |
| `m_escape` | (round 5, MISSION's LOSE THEM) the QUESTS panel's police car (ShopIcons' `DRAW.police`: the coupe with its red and blue roof lights, no `Icon` attribute on them), drawn a touch higher so its ink sits in the middle of the box | the same |

- Centred: every icon's drawn ink sits within 2 px of its box's middle at 72 px (0.7 px at the tracker's 24 px), measured on the sheet (`shift()` nudges the few that weren't).
- Frames per icon (most at any size): person markers 5-8 (`boss` 22), goals 2-9, mission icons 6-23.
- New helpers in the file (all frames, no images): `person`, `suit`, `chat`, `bang`, `tick`, `pin`, `gem`, `cloud`, `fire`, `cone`, `policeCar` (ShopIcons'), `speedLines`, `dome`, `trap`, `arcPart`, `sbox` (a box with mitred stroke joins: a thick stroke on a narrow box no longer rounds it into a pill), `dashes`, `stripes` (diagonal stripes in a clipping frame: works because none of its pieces is turned), `shift`.
- The head marks' rim: the same pieces grown by the rim's width (5 % of the size, at least 1 px), in a darker shade of the colour (x 0.38), drawn first into their own frame `Rim` whose pieces have no `Icon` attribute (UIKit.tint leaves the rim; the bubble's dots are untagged too). Seen at 88 px over the live 3D edit view (bright sky, hazy hills and trees) in five people's colours, pale yellow and cyan included: all read. Frames: `bang` 13, `bubble` 8.
- TalkPanel:offer sets every descendant of the icon to ZIndex 6: the icons only rely on draw order among same-colour pieces, so nothing changes (checked in the real offer card).

## Tools (checks and generators, not game code: they stay out of the live place)

| File | What |
|---|---|
| `heist\tools\map_data.lua` | builds `UI.MapData` in EDIT mode (terrain voxels, district folders, tags; reads only) and POSTs the module source to a local receiver (`opts.post`) or returns it. Re-run after the map changes, then push MapData. |
| `heist\tools\map_recv.py` | the local receiver for map_data's POST (`python -I map_recv.py`: 127.0.0.1:58799, writes `tools\recv\<name>`, plain names only); without it, call map_data without `post` and it returns the source |
| `heist\tools\map_preview.lua` | edit-view previews of the real modules from disk under CoreGui only (fake `ui`, markers set like MissionController sets them from WORLD's Places and MISSION's Config: people `npc_<id>` with The Boss's `boss`, course starts, a talk `target`, the waypoint; patrol cops as parentless models): `icons` (the numbered sheet, in parts), `minimap` (cases; `old = true` draws the game's pre-change minimap from `heist\pre`), `world` (opts `phone`, `scale`, `minT`, `screen`, `view`, `waypoint`), `ping` (MapPing's indicator for five directions side by side along the bottom of the edit view, round 5's look, and its world pin in the 3D view; moves the edit camera and puts it back on `clear`), `fx` (round 4: the world map with the click feedback frozen in place: a person and a district name hovered, Home pressed, the waypoint's ripple half-way, your parked car; opts as `world` + `parked`, `rest = true` for the same layout without effects), `check` / `check3` / `check4` (code checks, nothing visible), `clear`. Holds the shared `HeistView` lock while drawing. |
| `heist\tools\ping_check.lua` | (round 5) the ping's indicator against the REAL HUD at each device's real size (screen px, Roblox's topbar 58, the safe area's insets, UIController's scale / phone / tablet / minT / textK rules, phones' touch layer x0.85 as SettingsController sets it): this Studio's Hud (with its hooks) on a stand-in `ui` and player, Hud:step run for each state; RoadButton and MissionHud mounted by their own code (patched only to expose `mount` / `build`); MapPing and the MAP modules from disk. Devices: PC 1920 x 1080 and 1280 x 720, iPhone 14 844 x 390 (notch 47 each side, home bar 21), iPhone 7 667 x 375, iPad 10th gen 1180 x 820 (home bar 20) with the leaderboard on and off. States: driving, TELEPORT TO ROAD, flying (touch), first person, on foot by the car (ENTER), far from it (CALL CAR; Roblox's jump button where its PlayerModule puts it), TELEPORT TO ROAD + a TIME'S UP banner, a call card, a talk, HIDE HUD. Checks: the indicator covers nothing the HUD / MissionHud / the touch controls draw (a deep scan of what is visible and inked), the text inside the safe area, centred, the arrow and the text on one centre, the lowest free spot, right above TELEPORT TO ROAD, "9,990 m" fits, hidden where it should be; and exact waypoints (metres with the height, the marker at its height, a map tap on the ground, arrival). `opts.only = key`, `opts.see = { device, state, fit }` leaves one on screen over the edit view; `{ part = "clear" }`. Holds `HeistView` while it runs. The technique is the cops-reward-timer copy's `tools\hud_sim.lua` (another agent's) |
| `heist\tools\quest_icons_preview.lua` | numbered icon cards in the edit view (one or two columns): the big icon, then the icon at its real sizes in replicas of the map strip (badges), MissionHud's tracker well and TalkPanel's offer well. `P("cards", { names, labels?, colors?, first, per, cols? })`; `P("heads", { rows?, colors?, size? })` draws the head marks at 88 px over the live 3D edit view (no backdrop) with their small sizes; `P("clear")` |
| `heist\tools\quest_icons_sheet.lua` | the final sheet's 26 cards, each in the colour it really shows in (pages 1-3 on a wide edit view) |
| `heist\tools\quest_icons_inplace.lua` | the icons (disk) inside the REAL MissionHud tracker and the REAL TalkPanel offer card (both from disk) with MISSION's disk Config: `("show")` / `("clear")` |

## Hooks into existing scripts

None into the game's scripts (Minimap and MinimapPOI are full replacements; everything else mounts itself).

One edit in MISSION's `Controllers.MissionController` (heist file, 2026-11-06, at the coordinator's word, so the ping has one guide; MISSION was idle), in `step`:
- removed (the edge arrow pointed at the player's pin when there was no objective, and cleared it on arrival):
```lua
	-- no mission objective: the edge arrow points at the player's own map pin (WorldMap tap), which clears on arrival
	local guide = target
	if not guide and pos then
		local MM = markers()
		local wp = MM and MM.waypoint and MM.waypoint()
		if wp then
			if Vector2.new(wp.X - pos.X, wp.Z - pos.Z).Magnitude < 40 then
				MM.setWaypoint(nil)
			else
				guide = wp
			end
		end
	end
```
- in its place:
```lua
	-- (the player's own map pin, the "ping", is MAP's: UI/MapPing guides it with its own 3D arrow, distance and world
	-- marker and clears it on arrival, since 2026-11-06; this edge arrow is the mission objective's only)
```
- and `stepArrow(guide)` -> `stepArrow(target)`.

## Measured (edit mode, the dev PC; real modules on fake data, `tools\map_preview.lua`)

- Minimap.new 2-6 ms (the game's: 22-28 ms, it built all 538 road frames up front). Update: 0.01-0.05 ms steady; 1-3 ms in an update that builds a tile (one tile per update at most; each tile is built once per session). 400 random jumps across the world: median 0.11 ms, 95th percentile 2.0 ms, worst 6.5 ms (before the one-tile limit; now about half).
- Frames: the whole map is 1,141 frames over 44 tiles (631 ground rects, 228 road segments x casing + fill, 43 stunt diamonds, the boardwalk); a minimap shows 5-13 tiles, 140-500 map frames, 535-930 GuiObjects with the badges (the game's minimap: 634, all roads all the time). Badges past 1.6 x range are hidden.
- World map: first open 45-95 ms in the previews (every tile in view built at once there; the game builds 4 tiles a frame), 700-1,750 GuiObjects (zoomed in / the whole world).
- Code checks (`map_preview.lua` "check"): ALL PASS. Pinned minimap badges stay at least 8 px inside the window over 400 random spots (PC + phone); the world map's zoom keeps the point under the pointer within 0.11 units over 300 random zooms; no view leaves the world; edge chips stay inside the window and off the zoom column; MapMarkers fires once for a 0.3-stud + a 3-stud move.
- Studio = disk for all 7 MAP files, all compile. MapData regenerated after WORLD finished (Map.Missions skipped): identical.

Round 3 (`tools\map_preview.lua` `check3` + `check`): ALL PASS.
- Road names: 34 names (all the world's street signs), every one of the 538 RoadNetwork edges named, 34 polylines. Labels at k 0.06 / 0.14 / 0.2 / 0.3 / 0.45 / 0.6 / 0.85 (the world map's whole range): 2 / 5 / 33 / 43 / 52 / 59 / 78 (PC; phones the same, a hair different), placed in 0.0-5.5 ms; 0 overlapping pairs, 0 upside down, 0 more than 3 units off their road, at every zoom.
- The ping's arrow: ahead / right / left / behind / facing east / the camera pitched / looking straight down all point the right way; the tilt stays under 0.62; the arrow model's tip at (0, 0, -1.5), its base corners at (+-1.15, 0, -0.1), turned toward +X its tip at +X. Metres: 25 studs = "10 m", 3,085 = "1,230 m".
- Taps on the world map (k 0.45): 11 of 11 markers in view picked, each put the waypoint on itself (exact), each removed by a second tap; Home / Garage 2 / 2; district names 2 / 2; a tap on the open map: a not-exact waypoint at the spot.
- The cursor: on = 32 hit areas shown + 4 buttons Selectable; A over a place: the waypoint on it; A over a button: passed on to the cursor; off = none left Selectable.
- The grey / coloured rule: target, waypoint, a person with a mission coloured; a person with nothing, The Boss with nothing, a course whose mission is not on: grey.
- The round 1 checks still pass (pinned badges >= 7.5 px inside the window, minimap update median 0.08-0.10 ms, zoom drift 0.11 units, no view outside the world). The minimap builds 1,098 map frames for the whole world (1,141 before: the 43 stunt diamonds).
- World map at k 0.45 (PC): 52 road names, 1,082 GuiObjects; opening 50-67 ms in the previews.

Round 4 (`tools\map_preview.lua` `check4`, then `check3` + `check` again): ALL PASS. This Studio runs tweens in edit mode (a UIScale tween reached its target and Completed in 0.2 s; checked first), so besides the looks set at once, the real tweens were watched play.
- Every kind of place in view at k 0.45, hover / press / rest (size x1.15 / x0.84 / x1, face 24 % toward white and back, names' highlight 0.82 / 0.7 / none and their letter colour): courses 3/3, district names 8/8, the parked car 1/1, people 8/8, Home 1/1, Garage 1/1. Every name has its highlight ready (UICorner, UIPadding, silver) and hidden at rest.
- Hover by position: a person grows with the hover tick, back to rest when the mouse leaves; a district name highlights and clears. Played: x1.15 and the brighter face after 0.25 s, back to x1 and its own colour after leaving.
- The objective's pulse: running at rest, stopped while hovered, started again a beat after it rests.
- The parked car: shown on foot with a hit area for the cursor; a tap picks it and puts the waypoint exactly on it (exact), the car pops (x1.22) with the confirm sound; the pin starts 20 units up (0.9 x 22) and sits at the car's upper left; the ripple ring at the spot under the pin, growing; after 0.9 s the drop is at its spot, the ring is gone, the pop has settled to rest; a second tap removes the waypoint (the back sound).
- A new waypoint drops in; moved 0.4 studs: no drop; moved 40: drops again.
- The pad's A over a person: the pop and the waypoint on it. A chip on the edge: one stable item, grows when hovered, a tap brings the place into view (the chip goes) with the click sound. Closing: the hovered and the pressed place rest.
- Round 3's checks after the change: 33 hit areas with the cursor on (22 markers + 2 places + 8 names + the parked car), everything else as before.
- Studio = disk: 20 / 20 heist files, 162 scripts compile, hooks 4 / 4 + 8 / 8.

Round 5 (`tools\ping_check.lua`, all six device set-ups, ten states each): 457 passed, 0 failed. Screen px from each screen's top-left corner, (left, top)-(right, bottom); the indicator = the arrow's view with the distance under it; "over X" = the room between its bottom and what it stands on:

| Device (HUD scale) | driving | TELEPORT TO ROAD showing | on foot / first person |
|---|---|---|---|
| PC 1920 x 1080 (1.419) | (892,959)-(1028,1063), 17 over the safe bottom; the gauges at x 1363+, the cash to x 423 | (892,772)-(1028,876), 14 over its button (900,890)-(1019,1009) | as driving (the gauges move up to the right in first person) |
| PC 1280 x 720 (0.919) | (596,642)-(684,709), 11 over the safe bottom | (596,521)-(684,588), 9 over its button (601,597)-(679,674) | as driving |
| phone 844 x 390, notch 47 + home bar 21 (0.797) | (384,285)-(460,334), 8 over the speed pill (378,342)-(465,365) (5 over its gear letter's box) | (384,197)-(460,246), 8 over its button (382,254)-(461,334) | (384,314)-(460,363), 6 over the safe bottom (369) |
| phone 667 x 375 (0.790) | (296,291)-(372,340), 8 over the speed pill (293,348)-(374,371) | (296,204)-(372,253), 8 over its button (294,261)-(373,340) | (296,320)-(372,369), 6 over the safe bottom |
| iPad 1180 x 820, home bar 20, leaderboard on (0.922) | (546,722)-(634,789), 11 over the safe bottom (the speed pill moved right: (677,735)-(852,790)) | (546,489)-(634,556), 9 over its button (513,565)-(667,718) | (546,722)-(634,789); ENTER at (472,619)-(708,694) above it |
| iPad, leaderboard off (0.922) | (546,658)-(634,725), 10 over the speed pill (622,735)-(797,790) | (546,489)-(634,556) | (546,722)-(634,789) |

- Every state: covers nothing drawn by the HUD, MissionHud or the touch controls (the flight joystick included), the text inside the safe area, centred across within 1 px, the arrow and the text on one centre, the distance right under the arrow, the lowest free spot, right above TELEPORT TO ROAD while it shows, "9,990 m" fits its box. With a TIME'S UP banner up and TELEPORT TO ROAD showing it still fits (no hiding needed on any of the six). Hidden: a call card open, a talk, HIDE HUD.
- Sizes: the arrow's view 58 units (phones 50), text 19 (phones 16): at 1080p 82 px and a 27 px font, on the iPhone 14 40 px and 13 px.
- Exact waypoints: a token 290 studs up and 141 across: "130 m" (the 3D distance), its world marker at its own height (+1.5), never the ground; the arrow tilts up at it; the quest tag stays (`MapMarkers.waypointBy`). A map tap at the same spot: the flat distance, its marker on the ground under it. Arrival: within 40 flat and 30 up clears an exact one, 50 up doesn't.
- `m_escape`: drawn without error at every size the cards use (72, 45, 34, 24, 20) and as badges; Studio's Missions.Config names it (LOSE THEM).
- Pushed with compare-and-swap (Studio's MapIcons and MapPing were the copies this round started from, checked by length and an FNV hash), read back equal to disk; verify: 22 / 22 heist files match, 164 scripts compile, hooks 18 / 18 + 8 / 8.

## Shots (`heist\shots\`)

Round 5: `map_r5_ping_bottom_phone_road.png` (the iPhone 14 layout from `ping_check` `see`, at 0.83 over the live edit view (a city from above): the arrow with "970 m" under it, right above TELEPORT TO ROAD, above the speed pill; no backdrop), `map_r5_m_escape_cards.png` (`m_escape` big, in the offer card's wells and the tracker's, beside `m_getaway`).

Round 4: `map_r4_click_feedback_rest_vs_fx.png` (3x crops, at rest and with the effect: a person hovered, a district name's highlight, Home pressed, the waypoint's ripple, the parked car), `map_r4_world_rest_vs_fx_pc.png` (the whole PC panel at 1:1 both ways; several effects frozen at once for the shot: in play only one place is hovered at a time).

Round 3: `map_r3_world_phone_iphone17pro.png`, `map_r3_world_phone_iphone7.png` (the slim title row, road names, district names, grey and coloured markers, the waypoint on a person), `map_r3_world_pc_scale1.png` (PC at 1:1 units on a small screen), `map_r3_world_ipad_half_size.png` (an iPad's layout at half size), `map_r3_minimap_compass_grey.png` (N / E / S / W, names, grey places, the pinned objective and waypoint), `map_r3_ping_arrow_and_world_pin.png` (MapPing: the pill's 3D arrow for five directions and the pin in the world over the buildings). Earlier: `map_quest_icons_sheet.png` (the 26 quest / mission icons, numbered: big + real size on the map strip, in the tracker well and in the offer well, in their real colours), `map_head_marks_sheet.png` (`bang` / `bubble` at 88 px over the live 3D edit view in five people's colours, their small sizes, and their cards 27 / 28), `map_icons_sheet.png` (the first 22 icons; its people / goal icons are the old ones), `map_minimap_before.png` / `map_minimap_after.png` (the same four spots: PC at 1080p scale, a chase at the pier, phone Downtown, phone harbour; the before has no dots: the old module placed them round the edit camera), `map_minimap_pc_before_after.png`, `map_minimap_phone_before_after.png`, `map_world_pc.png`, `map_world_pc_overview.png`, `map_world_phone.png` (the PC panels are drawn at 0.53 scale to fit the edit view: proportions true, pixels half size).

## For other agents

- Round 5: MapPing's indicator is at the bottom centre now, and keeps clear of the HUD's root, MissionHud's `Root` and Roblox's `TouchGui` by their live boxes: anything new drawn at the bottom in another ScreenGui would need adding to `blockers()` (MissionChaseBar is at the top: no conflict). It hides while TalkPanel's call card is open (by the ScreenGui's name `HeistCall`: if TALK renames it, MapPing must follow). MISSION: `MapMarkers.setWaypoint(pos, true, tag)` keeps `pos`'s real height for the arrow, the metres and the world pin (no change was needed in MapMarkers: the third argument was already `by`, read back with `waypointBy()`); MissionHud now draws `m_escape` for LOSE THEM. A comment in MISSION's `MissionController` (line ~501) still says the ping's arrow and metres are "at the top" (theirs to change).
- Round 4: nothing for other agents (WorldMap only: hover / press / pop on its places, the ping's drop and ripple, the parked car as a place; MapMarkers / MinimapPOI / MapPing unchanged).
- Round 3: MISSION's `MissionController` no longer guides or clears the player's pin (MapPing does both); its edge arrow and beacon are the objective's only. The maps draw MISSION's markers grey unless `MinimapPOI.lit` says they have a quest for you now (MISSION's colours / icons unchanged). `MapMarkers.waypoint()` now also returns `exact`.

- MISSION: course markers keyed by the course id, people `npc_<id>`, `target` (pinned, pulse) all show on both maps as specified. The player's own waypoint is the marker `"waypoint"` (`MapMarkers.waypoint()` -> Vector3?): MissionController could point its edge arrow at it when there is no active objective (not done: MISSION's file).
- TALK: the minimap hides itself while `TalkActive`; the WorldMap closes when it turns on.
- Anyone drawing with MapIcons: `MapIcons.badge` is the marker look (used by MinimapPOI and WorldMap); plain `MapIcons.draw` follows ShopIcons' tint rules.
- Since the quest icon redraw: `target` is a person with a pin (the person to go to), so the player's waypoint uses the new `pin`. TALK's head markers: use `bang` (has a mission for you) and `bubble` (someone to talk to), the marks alone (made at the coordinator's go-ahead; `talkOffer` / `talk` include a person and are for the map).
