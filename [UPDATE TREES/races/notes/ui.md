# ui agent notes (races local copy, 2026-11-06)

## ICONS NEEDED (user: "hud needs to be astra images")
Every race icon goes through `RaceKit.icon(name)`: when `ProgressConfig.Icons[name]` holds an id, ShopIcons.draw shows that
image; until then a frame-drawn stand-in shows. Nothing uploaded by me. Sizes are UI units (x UIController scale: PC 1080p 1.5,
iPhone 13 0.85-0.89, iPad 10th 0.92). Same set style as the other icons (chrome + cyan edge, dark outline), transparent PNG.

| name | shows | used in | size on screen (units) |
|---|---|---|---|
| `raceSky` | a SKY track (flying road / wing over clouds) | panel cards + NEXT card well, invite popup, heads-up well, RACE IN line, results header, lobby track card | 14-44 |
| `raceGround` | a GROUND track (city road / street) | same places as raceSky | 14-44 |
| `raceLap` | laps (a loop / circuit arrow) | race HUD lap row, panel cards ("x2"), NEXT card, lobby track card | 14-20 |
| `raceCheckpoint` | a checkpoint gate (arch) | race HUD checkpoint row | 16-20 |
| `racePosition` | position / podium (or trophy) | race HUD position row, results header, lobby "3/8" | 18-30 |
| `raceTimer` | a stopwatch | race HUD time row, NEXT card countdown, "1ST" line | 16-28 |
| `raceHost` | host crown | lobby member avatars (host) | 16-22 |
| `raceFriend` | a friend mark (person, green) | lobby player list rows; empty list well | 14-20 |
| `raceFinish` | checkered finish flag | the 3D marker over the LAST checkpoint (billboard, ink on white) | 44 of a 100 box (20 studs) |

Already art (used as is): `races` (helmet, ProgressConfig.Icons) = panel title, CREATE / START buttons, heads-up row, empty
states; `invite` (MenuKit.Icons NC_TRC_Icon_Invite 136334399732753) = INVITE / INVITE ALL; `cash` = every money amount
(ShopIcons.money). Kept drawn on purpose: ACCEPT check / DECLINE X / SKIP X (the user's rule: X and + drawn from bars), the
start-light lenses, the 3D marker diamond + chevron and the screen-edge chevron (shapes, not icons), the FLY strike-through.

## What (all pushed into races.rbxl, push tool ok, read back, `pushed\` updated, review tabs closed; never saved / published)
New:
- `ReplicatedStorage/Shared/Race/RaceUIConfig` colours, sizes, timings, sound ids + levels, display functions (ordinal, raceTime,
  clock, miles, shade, kindColor, posColor).
- `StarterPlayer/StarterPlayerScripts/Controllers/RaceController` state from the "Race" messages + Player attributes, senders for the
  7 remotes, tracks read in its own thread (RaceTracks + TrackKit.resolve; never blocks a screen), friends cache, drives the UI.
  Sends RaceSkip on "soon" while ClientMode is Menu / Intro / Garage (server request).
- `UI/RaceKit` shared pieces: layers (own ScreenGuis scaled like UIController), card with depth (shadow, lip, gradient on a white
  face), wells, strokes with BorderStrokePosition Center, icons (above), avatars (rbxthumb), round flat buttons (PanelHost register
  for gamepad A), big text (TextSize 100 under a UIScale: TextSize stops at 100), sounds through RoadsterSfx.
- `UI/RaceAlerts` heads-up banner + invite popups (top centre, the HUD's caught-bar slot `Hud.centreTop`).
- `UI/RaceMoments` RACE IN 3-2-1, start lights + GO, the "1ST" moment, results card.
- `UI/RaceHud` race readout (top-left, the chase-panel slot `Hud.leftCol`), 3D checkpoint marker, screen-edge chevron, minimap
  diamond, respawn flash, FLY dimmed with RaceNoFly.
- `UI/RacesPanel` the RACES panel (main view, lobby view).
Changed (from `pre\`): `UI/PanelHost` (MODULE.Races), `Controllers/DriveController` (RaceNoFly: no FLY, no FLY jump / flip),
`Controllers/TrafficController` (no traffic contacts while my car has RaceGhost), `Controllers/PoliceController` (no synthetic cop
hits while RaceGhost), `UI/RoadButton` (TELEPORT TO ROAD sends RaceRespawn while RaceState is Racing / Grid).
Tools: `tools\ui_preview.lua` (every screen from disk in the edit view, fake data, no server), `tools\ui_audio.lua` (sound
check: FFT, A-weighted level), `tools\ui_grab.ps1` (PrintWindow of the races Studio), `tools\ui_crop.py`, `tools\ui_cp_pushed.sh`.

## Screens (shots in `shots\ui\`)
- RACES panel: `pc_races_panel` (live), `phone_races_panel` (live), `pc_panel_invite_preview` (an invite in the NEXT slot),
  `pc_panel_off_no_tracks_preview` (RACES setting off + 0 tracks: dimmed card with a power mark, an empty well, no CREATE).
- Lobby: `phone_lobby` (live), `pc_lobby_preview` (host: START + LEAVE, members with the crown, friends first, invited = check,
  a racing player's INVITE dimmed).
- Heads-up + invites: `pc_alerts`, `phone_alerts`, `ipad_alerts` (live; the tutorial's own top banner overlaps them in those shots:
  only because my test sat in the tutorial; invites and scheduled races never reach tutorial players).
- RACE IN: `pc_race_in` (live), `phone_race_in_preview`. Lights / GO: `pc_lights_go` (live), `phone_lights_preview`.
- Race HUD: `pc_race_hud`, `phone_race_hud`, `phone_race_hud_nofly` (FLY dimmed + struck), `ipad_race_hud` (all live).
- Finish: `ipad_finish_1st` (live; the version pushed after it adds text outlines to the time / cash line). Results: `pc_results`
  (live), `phone_results_preview` (the narrower phone card).

## Code checks (numbers)
Measured in a play test (lock held, TestOwner "ui", sound groups at 0, the test's client emulator set and put back to "default"
= off, the edit emulator back to off as the user had it), with the real HUD (tutorial state, driving, touch input forced on the
emulators) and the live race modules fed fake messages / attributes (`RaceController.debugAttrs` etc.). Overlap = my rect vs every
named HUD element (Hud.getElement: shop, quests, settings, radio, police, exit, camera, cash, minimap, boost, fly, speed, steer,
gas, brake ...) + every visible HUD GuiButton + Roblox's TouchGui jump / thumbstick:
- PC (HD 1080 emulator, scale 1.42): race panel 28,20 186x218 px (SHOP starts y 357): 0 overlaps. Alerts 725..1193 x 20..340 px,
  top row starts x 1257: 0 overlaps. Results 562,308 794x404: 0. Lights 772,207 374x281: 0.
- iPhone 13 (touch, scale 0.846, minT 52): race panel 68,17 82x98 px, right of the side column (x 10..54), above the steering pad
  (y 210): 0 overlaps. Alerts 256..493 x 17..198 px, buttons 44x44 px: 0 overlaps (pedals from y 219, BOOST/FLY y 141+ at x 582+).
  Results card (8 rows) at the old 430 width hit the steering pad by 14 px -> width 376 now: x from 254.5 units, pad ends 245
  units (by numbers; the card has no buttons). Panel / lobby: no touch target under 40 px.
- iPad 10th (touch, tablet, scale 0.92): race panel 110,22 114x142 px (column x 29..95, minimap from y 319): 0. Alerts end x 741
  px, Roblox's leaderboard cut starts ~853 px: 0 overlaps.
- FLY dim overlay: GetGuiObjectsAtPosition at the FLY centre doesn't list it first (Active false; FLY is off anyway).
- Sounds in the client: all 7 Race_* sounds IsLoaded true, TimeLength as probed, SoundGroup RoadsterSfx.
- Edit preview: 0 labels over their box (TextFits) in the panel, 0 elements outside the panel (the scrolling player list excepted).

## Sounds (ids, levels by measurement, `tools\ui_audio.lua`)
Reference: the game's reward stinger (Roblox_UI_Tonal_Stinger 15675043410 at 0.4) = -26.4 dBA (loudest 85 ms, A-weighted FFT).
| cue | id | what | raw dBA | speed | volume | at volume |
|---|---|---|---|---|---|---|
| beep (RACE IN 3/2/1, red lights) | 9117060347 Nasa Transmission Beep 1 (Pro Sound Effects) | pure 2.5 kHz tone, 0.35 s steady | -23.0 | 0.6 (1.5 kHz) | 0.6 | -27.4 |
| go | 9117060347 | the same an octave and a bit up | -23.0 | 1.2 (3 kHz) | 0.65 | -24.9 |
| whoosh (GO, respawn) | 15674975792 Roblox_UI_Whoosh_03 | 1.1 s | -18.5 | 1 | 0.35 | -27.6 |
| cp (checkpoint) | 15675085146 Roblox_UI_Indicator | 609 Hz chime, peak at 0.28 s | -20.2 | 1.25 | 0.5 | -26.2 |
| alert (heads-up, invite) | 15675085146 | the same chime | -20.2 | 1 | 0.45 | -27.1 |
| win (finish 1ST) | 1842141543 Victory Lap (sting), APM | 4.1 s, hits at once, bass heavy (L86 %) | -17.7 | 1 | 0.4 | -25.7 |
| finish (2nd or lower) | 15675043410 Roblox_UI_Tonal_Stinger (the game's reward sound) | 1.5 s | -18.4 | 1 | 0.4 | -26.4 |
Runner-up for win: 133000497392138 Kinetic Victory (Sting). Numbers can't say what a sound IS: the likeliest to be judged wrong is
the beep (a NASA transmission tone, chosen for its clean single pitch) and "Victory Lap" (bass heavy: thin on phone speakers).

## Contract notes / assumptions
- `invite.expires` read as server time; outside now+0.5 .. now+120 the popup uses 20 s.
- "count".at = the teleport time (RACE IN counts to it); the lights run to "grid".goAt (else RaceStartAt): three reds spread over
  the hold (0.35-0.8 s apart), GO exactly at goAt; a late "go" without lights shows GO alone.
- Checkpoint shown = passed = RaceNext - 1 of #cps (the HUD reads "3/12" after 3 passed). Lap row hidden on sprints (laps 1).
- The race readout sits where Hud.leftCol is (the chase panel). If the hud agent's second column moves leftCol, the panel follows;
  if it doesn't, check the panel against CREW / RACES / REWARD (not on screen in my test: Hud wasn't changed there yet).
- RaceCreate while hosting = change the track (server): not offered in the lobby view yet (leave + create works).
- RaceTracks / TrackKit: none existed while I worked; a TrackKit seen during my test waited forever on `Race.FeatureConfig`
  (sky agent's), which is why the tracks are read in their own thread.

## NOT checked
- Nothing was played: no real race ran (no tracks), so the real message flow, the referee's attributes, the respawn flash after a
  real respawn, the 3D marker over a real gate and the chevron while driving are checked only with fake data.
- Gamepad: PanelHost's A presses the registered buttons (cards, CREATE, START, LEAVE, INVITE, ACCEPT / DECLINE in the panel), but
  no real pad was used. The HUD popups (invite / heads-up) have no pad binding: a pad player answers from the RACES panel (the
  invite shows in its NEXT slot).
- The traffic / police ghosting hooks and the RaceNoFly block in DriveController: code read, not driven.
- Galaxy A06 / other phones and tablets: only iPhone 13 and iPad 10th were measured.
- Sounds were judged by numbers only.

## 2026-11-06 redesign (ui2 agent)
User, 2026-11-06 (word for word): "for races make other player cars lower opacity -> obviously not colldible and no names over
cars in this racing mode / for races -> dont use icons -> use actual low opacity screenshots as backdrop for each map. Overall for
the ui in game and hud for racing make it look cleaner and more presentible", then (relayed by main) "for races stop using icons as
much and use the screenshots i told you about. For the layout of races ui, make it so theres a menu -> next race in: and timer ->
then a way to Invite to Race option each shoulkd have their own uis i dont like this current layout". (The ghost cars / no
nameplates line is main's: CarVisualController. "ICONS NEEDED" above is obsolete: the race screens use no icons now.)

### What changed, per screen (pushed into races.rbxl, push tool ok, read back = pushed\, compiles; never saved / published)
- RACES panel = a small hub + one screen per job (RacesPanel rewritten; own shell, no PanelHost.shell, so no helmet in the title):
  - menu: two big tiles over screenshots: NEXT RACE IN + the live m:ss + the next track (-> next), INVITE TO RACE (-> pick; "YOUR
    LOBBY n/8" and -> lobby while in one; dimmed while racing). A pending invite shows as a strip on top (headshot, INVITE + host,
    track, JOIN / X). In a race: an IN A RACE strip with LEAVE.
  - next: the next track big (screenshot at 0.18), NEXT RACE IN + the countdown, name + "2 LAPS . 2.3 MI . GROUND", SKIP (OFF /
    SKIPPED tag when the RACES setting is off / skipped), LATER: the next 3 tracks of the rotation (RaceSchedule: slot k + 1 = the
    next track by order; a custom race running on one can shift it) with their countdowns (NextAt + 900 k).
  - pick: PICK A MAP, the 15 screenshot cards (5 x 3; SKY / GROUND tag, NEXT on the next scheduled one, name, laps . miles), a
    footer with the picked map and CREATE (RaceCreate) -> invite once the server's "lobby" arrives. From the lobby MAP (host) comes
    back here with the current map picked; CHANGE (the host's RaceCreate again = the server changes the lobby's track) -> lobby.
  - invite: the lobby's track + RACERS n/max on top, the server's players (friends first: green ring + FRIEND), INVITE per row
    (INVITED / RACING tags instead of icons), footer INVITE ALL + DONE (-> lobby).
  - lobby: track hero, RACERS n/max, all 8 places in one row (headshots, HOST tag on the host's, the open places as faint rings),
    footer INVITE (-> invite), MAP (host), LEAVE, START (host).
  - Header: < (back: next / pick -> menu, invite -> lobby, lobby -> menu) and X, both drawn from rounded bars; the title in the
    menu's heavy italic with the police light bar under it. The panel follows the server (a lobby appears / goes) and closes itself
    on "count" (RACE IN 3, 2, 1 drew under it before: panels sit at DisplayOrder 53, the moments at 51). Each screen sizes the panel
    to what it holds; a screen bigger than the view is scaled down as a whole (UIScale "Fit").
- Alerts (heads-up + invites): each card over its track's screenshot (scrim from the left), NEXT RACE / INVITE + host in small caps,
  the name in heavy italic, the countdown, SKIP / JOIN (pearl) / X; the invite's 20 s is a slim bar along the bottom (green, red
  under 5 s) instead of the tick ring. A soft drop shadow under each card. Phones 340 wide (was 300: long names were cut).
- RACE IN: RACE IN in small caps with the light bar, the big number (1 in gold), the track name + a SKY / GROUND tag, over a soft
  dark band that runs edge to edge under the HUD (the full-screen layer, it follows the moment: no hard edge at a phone's notch).
- Start lights: a smoked-glass housing; a lit lens glows (a soft disc behind it); GO as before.
- Finish: FINISHED + light bar, the place (gold / silver / bronze / white), the time and +cash (heavy italic) over the same band.
- Results: a glass card; the header is the track's screenshot with RESULTS + the name; rows with the place, headshot, name, the
  time (upright GothamSSm in a fixed box), cash; my row lit with a cyan edge. No podium / kind icons.
- Race HUD: a smoked-glass readout of fixed width (PC 176, phones 122 units): "2" big + "ND" small at its top in the place colour,
  "/5" on the right, a hairline, then LAP / CP / TIME as short labels left and values right-aligned (nothing moves as numbers tick).
- 3D checkpoint marker: the diamond + chevron as before; the finish is a light plate reading FINISH (no checkered flag drawing).
  Screen-edge chevron: the disc in a darker shade of the target's colour, its stroke darker still, a white chevron (ink on the
  finish's light disc).
- Respawn: the whoosh only (main: the server sends "fade" before a respawn and Controllers\RaceFadeController fades to black; a
  white flash would blink under / after it). RaceUIConfig.Time.RespawnFlash is unused now.
- Kept: every remote and message, PanelHost register / focus (A presses the selected control, B closes, D-pad moves), sounds and
  their timing, RaceController's API and debug hooks (unchanged file), the handles (Track_<id>, Create, Leave, Start, InviteAll,
  Invite rows P_<id>, Players, Accept / Decline, Skip, Close; alerts Soon / Invite_<id>; moments RaceIn / Lights / Finish / Results;
  HUD RaceHud, RaceCheckpointMarker, RaceEdge, RaceNext, RaceNoFly). New handles: Back, MenuNext, MenuInvite, Done, InvitePlayers,
  Map. RacesPanel:show(view) goes to a screen (menu / next / pick / invite / lobby).

### TrackShots contract (RaceUIConfig.TrackShots; RaceKit.trackShot is the one helper every screen uses)
- ONE 1024 x 1024 image, fixed layout (the trackshots agent packs it: tools\shots_atlas.py -> upload\trackshots.png / .b64 /
  .json): cell index = track.order - 1, col = index % 3, row = index // 3, ImageRectOffset = (col * 342, row * 204),
  ImageRectSize = (340, 192). RaceUIConfig.shotCell(order) gives offset + size (nil for no order / outside the atlas).
- atlas = "" until the upload: every backdrop is then a dark gradient tinted blue (SKY) or amber (GROUND) toward the top-right
  corner (RC.skyTint / groundTint -> shotLow), with the same hover / picked / dim answers (a faint white lift / see-through). Paste
  atlas = "rbxassetid://<id>" and nothing else changes; RaceKit.preload adds it to the client's preload.
- Crop, never stretch: trackShot computes the part of the 16:9 cell that matches the frame's aspect (full width + a band of the
  height, or full height + a band of the width; focusY picks the band) and re-fits on AbsoluteSize changes; ScaleType Stretch on
  that rect. Opacity = ImageTransparency over shotBase: cards 0.42 at rest, 0.26 hover / selected, 0.12 picked, banners 0.32
  (heroes 0.18-0.24), dimmed 0.72; a black scrim gradient under the text (bottom for cards, left for banners). Text sits on the
  holder at ZIndex 5+.
- Preview before the upload: tools\ui_preview.lua atlasFile = true loads upload\trackshots.b64 into an EditableImage (edit mode
  only) and RaceKit.debugAtlas makes trackShot use it; atlas = "rbxassetid://..." previews an uploaded id.

### RaceKit (rewritten)
Removed: icon / kindIcon / racesIcon / inviteIcon / flag / gate / podium / crown / person / check / well / dimImages (no icons).
New: F (fonts: title = MenuKit.Font heavy italic, caps = Gotham Bold, body = BuilderSans Bold, time = GothamSSm Bold upright),
title / caps, glass, catchLight, dropShadow, tone, lightBar, pill, kindTag, trackShot, setShot, detailLine, chromeButton (MenuKit's
pearl / smoked 9-slice art; the word kept in the art's clear middle: the pearl art's red strip lives in its left margin, 0.18-0.36
of the height; words shrink to fit; disabled / focus ring / PanelHost register), band, bandBehind, t (touch floor). Kept: layer,
size, rectIn, stroke (BorderStrokePosition Center), card / tintCard, z, cross, roundButton (X or a chevron from bars), avatar,
bigText, play / preload / muted / played, insetY, ui / rc / hud / phone / scale.

### How to preview (edit view, no play test)
tools\ui_preview.lua (its header lists the screens): panel (hub), panelInvite, panelOff, panelSkipped, panelRacing, panelLobby,
next, pick (opts.picked), pickChange, invite, lobby, lobbyMember, alerts, count, lights, go, hud, hudBehind, respawn, finish,
finish3, results; opts phone / touch / tablet, atlas / atlasFile, base = "pushed" (the last pushed copies). It returns rects,
text-overflow lists, panel-outside lists and the smallest button in px, and snaps entrance pops to their end for pictures. Hold
locks\screen while it is on screen; ("clear") after. Run tools\ui_grab.ps1 / ui_crop.py from a path without "[" (PowerShell reads
the bracket as a wildcard: copy them to a scratch folder first).

### Second pass, 2026-11-06 ~08:0x-08:40Z (ui2 agent)
User, relayed by main after looking at the new screens: "light ui needs to be improved others look good", "obviously add images
to the maps too you didnt do that". Main: the start lights / GO need a better look; the other screens stay as they are apart
from the images.
- Track pictures: `RaceUIConfig.TrackShots.atlas = "rbxassetid://135683232126692"` (the trackshots agent's atlas, North & Co.,
  read back pixel-exact; the fixed layout above). Every card, the NEXT RACE hero, the LATER cards, the INVITE TO RACE tile, the
  invite strip, the invite summary, the lobby hero, alerts and the results header now show their track (checked in the edit
  view, PC + phone). Nothing else changed for it.
- Start lights (RaceMoments: lamp / setLamp / paintLens, numbers in its LIGHT table, sizes x RaceUIConfig.Size.lens, so phones
  get the same look smaller): a smoked gantry (the glass face, catch light, soft drop shadow) over the moment band (as RACE IN and
  FINISHED; it fades with the lights after GO); each light in a dark cup inside a chrome rim (a light-to-dark gradient fill, not a
  stroke), the lens darker at the top and brighter low, a glass glint; lit = a white-hot middle (4 stacked discs) and a soft glow
  on the housing (5 stacked discs, wide and faint to small and strong: no rings; the widest stays inside the housing) and a
  0.22 s pop; LEDs snap on (no transparency tweens). Three reds, a hairline, the green; GO as before. Behaviour and timing
  unchanged (3 reds one by one with the low beep, then green + GO + go beep + whoosh, fade and slide up after GoShow).
  PC gantry 332 x 97 units (was 266 x 80), phones 226 x 66.
- Small fixes found in the review before main's message (pushed 08:25Z): the INVITE TO RACE tile's caption sat a line above its
  title (the title box was two lines tall for one line of text: now AutomaticSize Y); the results card had no margin under its
  last row (its height missed one pad); RACE IN 16 -> 21 (phones 12 -> 15) and FINISHED 16 -> 19 (14) so the caption reads with
  the number; the lobby's HOST tag 3 units higher (it touched the name); a racer who isn't the host sees WAITING FOR HOST in the
  lobby footer between INVITE and LEAVE.
- Pushed (push tool ok, `pushed\` = src, Studio = src for all six race UI files, they compile, no review tabs left): RacesPanel,
  RaceMoments (twice), RaceUIConfig. Never saved / published.
- Pictures (edit view, races window 697 x 1047, so a 675 x 752 view: PC = phone false at scale 0.8, phone = phone true, touch):
  `shots\ui2\after_*.png` (pc / phone: menu, menu_invite, menu_racing, next, pick, invite, lobby, lobby_member, alerts, race_in,
  lights, go, hud, hud_behind, finish, results) and `after_pc_lights_closeup.png`; the `before_*` shots are the old screens.
  Text checks on every screen: 0 labels that don't fit, nothing outside a panel, smallest phone button 44.8 px.
- New tools: `tools\ui_dump.lua` (dumps what ui_preview drew as JSON) + `tools\ui_render.py` (draws it offline: Studio's fonts,
  Montserrat for Gotham squeezed to the widths Studio measured, gradients, strokes, corners, the menu's 9-slice art; avatars and
  other images grey). With `ui_preview` `hidden = true` the screens are laid out but never drawn, so they can be checked while
  someone else's shots use the viewport (not hud / hudBehind / respawn: their 3D marker shows). Approximate; real pictures:
  `tools\ui2_capture.lua` with the capture server.
- NOT checked: the lights / any screen in a real play test (the user's), a real phone or tablet, a gamepad, the pop on a slow
  device, how the gantry reads over the city tracks (only seen over the sky), sounds by ear.

### Third pass, 2026-11-06 ~09:3x-11:4xZ (races-ui, push owner "ui3")
User, via main: "add leaderboards for fastest time for each map"; "for the no fly the icon indication looks weird and the
darkened circle too" (FLY is now allowed in every race: the server no longer sets RaceNoFly); "when starting a race player
should always be looking forward in car". Server side (races-server): the RaceBoard function, profile.raceBest, "finish" adds
ms / best / prev / rank / record, "results" rows add best, Player attribute RaceInvites = false when race invites are off
(a number = invites waiting, nil = none: only false means "can't be invited").
Pushed into races.rbxl (push tool ok, read back = `pushed\`, all compile, no review tabs left; never saved / published). The
user's own play test was running during the push: their next Play gets it.
- `RaceUIConfig`: colours `best` (cyan) / `record` (gold); `Time.CameraHoldExtra` 0.3, `CameraHoldMax` 8, `CameraGo` 0.35;
  `RaceUIConfig.Board` = { Fresh 15, Retry 3, Wanted 8, Gap 0.4, Rows 10 }; `panelW` menu 820 / 610 (three tiles now),
  boards 780 / 610, board 700 / 600; `boardTime(ms)` = m:ss.mmm ("-:--.---" for none), `gain(ms, prev)` = "-1.234".
- `RaceController`: `board(trackId)` / `boards()` never yield: they answer from a cache and ask the server in a thread of
  their own, one ask at a time, at least Gap s apart, only when `ReplicatedStorage.Remotes.RaceBoard` exists. A list is kept
  Fresh s. Replies are checked field by field (bad rows dropped, sorted by rank, then the top 10). A "board" (track id) /
  "boards" message goes out when a list changed, or while the server is still reading it (that screen's redraw asks again,
  so asks go on every Retry s while it stays open; they stop Wanted s after the last look). `best(trackId)` = the profile's
  raceBest or a new best "finish" just reported, whichever is lower; `bestKey()` (the panel redraws when it changes); a
  "finish" with best = true marks the map's list and the summary to be asked again at the next look. Camera: at "grid"
  `CameraController.snapForward(time to GO + 0.3, at most 8 s)`, at "go" `snapForward(0.35)`; nowhere else.
- `CameraController` (new src copy, started from `pre\`): `snapForward(seconds)`. While it lasts (and for at least the next
  frame): free look back at the middle, the chase view straight behind the car with no ease (heading, distance, FOV, roll,
  up), first person level with the car (`fpRot` reset, pitch from the chassis). It reads the car's own nose: on the grid the
  server holds the car anchored, so DriveController doesn't step and its heading is still the one from before the teleport
  (without the snap a held car's chase view stayed 90 degrees off in the check). `debugState` adds snapping / snapLeft /
  snapCalls.
- `RaceKit`: `textWidth(str, size, font?)`; `trackCollage(parent, tracks, props)` (several shots side by side as one
  backdrop: upright slices, dark hairlines, one scrim / stroke); `setShot` works on a collage.
- `RacesPanel`:
  - The hub is three tiles: NEXT RACE IN, INVITE TO RACE, LEADERBOARDS ("FASTEST TIMES" over three maps' shots side by side).
  - boards (LEADERBOARDS): the 15 maps as cards, 5 x 3: map name, the record (holder headshot + m:ss.mmm; the holder's name
    under the time on PC / tablets, headshot only on phones), a YOU pill with my best (gold when the record is mine). A card
    opens that map's board; back returns to that card (gamepad selection too).
  - board (LEADERBOARD): the map over its shot, the ten fastest in two columns of five (1st-3rd gold / silver / bronze,
    headshot, name, time; my row lit cyan; open places = faint rings). No rows: "NO TIMES YET" once the server has read the
    list, "LOADING" before that. When I'm not in the ten: a "Me" row under them (my place from the server or "-", my best or
    "-:--.---").
  - NEXT RACE: the map's record and my best on smoked glass, top right (phones: RECORD and the time on one line, so it stays
    clear of SKIP). PICK A MAP footer: RECORD / YOU rows for the picked map.
  - INVITE list: RaceInvites == false reads INVITES OFF (no button), listed after the players who can be invited; INVITE ALL
    is off when nobody can be invited (or the lobby is full).
  - A redraw of the same screen keeps the gamepad selection on the same control (the boards redraw when their lists come).
- `RaceMoments`: finish: the time in m:ss.mmm when the server sends ms; on a new best a NEW BEST (cyan) or NEW RECORD (gold)
  pill under it with how much faster ("-1.786"), popping in after 0.35 s. Results: a NEW BEST pill on the rows with best.
- `RaceHud`: the FLY dim / strike-through is gone (setFlyDim and its cleanup removed); nothing marks FLY now.
- `RaceAlerts`: unchanged.
Checks (by code):
- `tools\ui3_camera_check.lua` (the real CameraController on a stand-in car / services, nothing in the place touched),
  pushed copy: "grid" first frame 0.00 degrees off the nose (15.25 behind, 0 to the side, free look 0), still 0.00 after 1 s
  held, first person at GO 0.00, the hold ends at 2.85 s and the free look works again after it; without the snap the held
  car's view is 90 degrees off after 2.5 s; `pre\` (the original): 166.87 degrees off at the grid's first frame.
- `tools\ui3_board_check.lua` (the real RaceController on stand-ins, a fake clock and scheduler, scripted RaceBoard replies
  with 0.1 s latency, no remote called): 30 checks, 0 fail, no errors. First look nil then one ask; cached 15 s; an unchanged
  fresh list sends no message; a list not read yet is asked at 0.10 / 3.20 / 6.30 s while its screen is open, then stops; a
  screen that looked once stops being asked after 3 asks (Wanted); two lists asked together go 0.40 s apart; the summary
  pending -> read -> unchanged (2 messages, 3 asks); bad replies dropped and asked again; 12 rows -> the top 10 by rank; no
  RaceBoard remote = no ask, no error; a "finish" best -> `best()` at once, the list asked again, the new list messaged; a
  lower profile best wins; camera calls 2.80 / 0.35 / 2.80 (no goAt) / 8.00 (capped). It caught one bug in the first push
  (rows cut to ten before sorting by rank; the server sends them in order, so only a guard), fixed and pushed again.
- `tools\ui_preview.lua` new screens (boards, boardsEmpty, board, boardMe, boardEmpty, nextEmpty, finishBest, finishRecord,
  cameraCheck; opts.textK, opts.board, invite rows with Jane = RaceInvites false), hidden checks on the device emulator
  (edit view): iPhone 7, iPhone 17 Pro, iPad 10th gen, HD 1080; panel, boards, board, boardMe, boardEmpty, next, pick,
  invite, finishBest, finishRecord, results: 0 labels that don't fit, 0 outside a panel; smallest button 44.19 px (iPhone 7),
  44.4 (17 Pro), 44.2 (iPad), 60-63 (1080p); the NEXT RACE record box clear of SKIP by 9 px (iPhone 7), 16 (17 Pro), 54
  (iPad), 92 (1080p). 1080p sizes (units): hub 820 x 296, boards 780 x 450, board 700 x 432 (with the Me row 700 x 488),
  next 660 x 467, pick 780 x 509, invite 620 x 468, results 840 x 564. Invite rows: builderman / Drift King / John INVITE,
  Roblox INVITED, Jane INVITES OFF, Speedy RACING; INVITE ALL on.
- Pictures (device emulator in the edit view, cropped to the device screen, x2): `shots\ui3\dev_<device>_<screen>.png`:
  iPhone 7 menu / next / pick / invite / invite_end / boards / board / boardMe / boardEmpty / finishBest / results; iPhone 17
  Pro menu / next / boards / board / finishRecord; iPad 10th gen menu / next / boards / board; HD 1080 menu / boards / board.
  Taken before the last small edits (LOADING on an empty board, messages only on a change, the sort before the cut).
- NOT checked: anything in a real play test (the user's), a real phone / tablet / controller, the live RaceBoard round trip
  and its store, the LOADING note on screen, sounds by ear (nothing new), the camera hold in real driving (by code only).

### Fourth pass, 2026-11-06 ~11:5x-12:5xZ (races-ui, push owner "ui3")
User, via main: "dont make the race automatic - dont have hud popup over races -> also make it not skip but Join. Make races
1 lap. dont say cp just say Checkpoint. And get rid of lap too instead make it Place # in race.", "when you come back from
race have a vfx that shows the money + you got and it going into your balence". Server side (races-server, owner "server3"):
NetDefs Event `RaceJoin(boolean)`, Player attribute `RaceJoined` = the NextAt of the slot joined (a join after a slot's
count-in has begun is for the slot after), "soon" { at, track, joined } (only with NEXT RACE NOTIFICATION on; anyone may join
from RACES with it off), a refused join = "joinNo" { why = profile / tutorial / chase / arrest / away / nobody / racing /
lobby / tracks }, RaceSkip = a leave from old clients (no longer sent). The tracks helper sets every track to 1 lap.
Pushed into races.rbxl (push tool ok, read back = `pushed\`, all compile, no review tabs; never saved / published), no play
test running at the push.
- `RaceController`: `join(on)` (RaceJoin; my press shows at once for JOIN_PENDING 3 s, then the server's attribute rules: a
  "join" message when it times out so screens redraw), `joined(at?)` (RaceJoined against NextAt, or my pending press for
  its slot), `joinedAt()`, `joinNoText()` (the reason for 3.5 s after "joinNo", then a "joinNo" message to redraw),
  `schedule()` (RaceConfig.Schedule CountIn / Every: a JOIN inside the count-in is for the slot after, as on the server),
  `modeChanged()` (ClientMode Menu / Intro / Garage while joined = RaceJoin false; also checked at "soon"), the
  missing-remote guard in every send (a remote the server doesn't have yet is not sent: Net.send would wait 10 s, then
  error; one warning), `skip()` is now a leave (RaceSkip never sent), `state.skipped` / `skippedAt` gone. "finish" with
  cash > 0 -> `RaceMoments.holdPay(cash)`; "end" -> `RaceMoments.payout()`. ATTRS + RaceJoined.
- `RaceAlerts` heads-up card: JOIN (pearl) or, once in, the heading JOINED (green), the card's edge green and LEAVE
  (smoked) in the button's place; a refused JOIN shows its reason in the heading (red) for a moment. State from
  `rc.joined(at)` at 10 Hz with the countdown. No SKIP; the card is no longer removed by a press.
- `RacesPanel`: NEXT RACE screen: JOIN (greyed while in a lobby / race), or a JOINED pill + LEAVE; a refused JOIN shows a red
  reason pill in the button's place for 3.5 s; a LATER card shows JOINED when RaceJoined is that later slot. The hub's NEXT
  RACE IN tile: a JOINED pill. No OFF / SKIPPED states and no dimming (the setting is the heads-up only now). Redraws on
  "join" / "joinNo" too.
- `Hud` (the hud agent's file; main asked me): the RACES button's m:ss chip is gone (stepCol2 keeps the invite dot and
  REWARD's dot; CYAN_DEEP / chip / chipText removed). The race winnings hold: `Hud.cashHold` (module level, so a rebuilt
  HUD keeps it), `Hud:cashTarget(raw, now)` (the step's cash bookkeeping, moved out to be testable), `Hud:holdCash(amount,
  now?)`, `Hud:heldCash()`, `Hud:releaseCash()`. A held credit never pops "+$x" and stays off the shown balance; a credit
  that came a moment before the hold (the profile push is fired before "finish") is taken back from the waiting pop and
  the balance goes back; a hold whose credit never comes is forgotten after 10 s, a bank is never held past 75 s.
- `RaceMoments`: `holdPay(cash)` (hud:holdCash) and `payout()`: 0.75 s after "end" (the car home and seated), if any
  winnings are held: "+[cash] 1,234" pops up in the middle (green, title type, a soft green glow, the game's "confirm"
  pop), holds 0.9 s, then flies into the HUD's balance (the middle of its digits) in 0.6 s with five cash icons trailing;
  on landing the HUD lets the credit go (the balance counts up from there, no "+$x" pop), the cash bar flashes green and
  the game's coin sounds play (UISounds coin + coin2, as a coin pick-up). The balance hidden (HIDE HUD): the money fades
  where it is and the balance counts up. Nothing held = nothing shown.
- `RaceHud` readout: three rows, PLACE "#2" (its place colour, a little bigger, "/5" smaller after it; a pop when it gets
  better), CHECKPOINT 3/12 (of the whole race: more laps would count on, so no LAP row), TIME m:ss.d. The big "2ND /5" and
  the hairline are gone (the place shows once). `RaceUIConfig.Size.hudW` 176 / 122 -> 184 / 132 (CHECKPOINT needs the room),
  `hudPos` removed.
- `RaceKit.playUI(kind)`: the game's own UI sounds (UI/UISounds), quiet with `RaceKit.muted`.
- `RaceUIConfig`: `JoinNo` (the reasons: END THE CHASE FIRST, NOT WHILE ARRESTED, FINISH THE TUTORIAL, CAR NOT READY, CALL
  YOUR CAR FIRST, ALREADY RACING, LEAVE THE LOBBY FIRST, NO RACES YET, LOADING, CAN'T JOIN NOW), `Time.PayoutDelay`
  0.75 / `PayoutHold` 0.9 / `PayoutFly` 0.6, `Time.SoonChip` removed.
Checks (by code):
- `tools\ui3_join_check.lua` (new; the real RaceController and the real Hud on stand-ins with a fake clock): 43 checks, 0
  fail, no errors, on src and on the pushed copy. JOIN sent / shown at once / the server agrees; LEAVE; no answer = back to
  the server's state after 3 s with a redraw message; a stale JOIN answer doesn't end a newer LEAVE's pending; "joinNo" ->
  not joined + the reason, gone after 3.5 s (unknown reasons: CAN'T JOIN NOW), a new press clears it; a JOIN inside the
  count-in is for the slot after (not shown as this slot's, shown on the slot after; the server's later RaceJoined
  agrees); Menu / Garage while joined = RaceJoin false, not while racing or not joined, also at "soon" (the card is still
  made); "finish" with cash holds once, with 0 doesn't; "end" pays out; no RaceJoin remote = nothing sent, one warning;
  RaceSkip never sent. Hud: hold before the credit (no pop, balance unchanged), release (balance target = real, no pop),
  credit before the hold (taken back from the waiting pop, the counted-up part snapped back), another credit at the same
  moment still pops, a hold forgotten after 10 s, a bank shown after 75 s, a rebuilt HUD starts at the held balance, a fine
  while held pops red, zero holds nothing.
- `tools\ui3_board_check.lua` again on the new RaceController (pushed): 30 checks, 0 fail.
- `tools\ui_preview.lua` new screens panelJoined, nextJoined, nextRefused (opts.why), nextLater, alerts opts.joined /
  opts.why, hud opts.finished (the readout with no 3D marker: safe hidden), payout (opts.amount, a stand-in HUD cash bar);
  panelSkipped is gone. All run hidden (laid out, never drawn; the device emulator untouched): PC (scale 1.5) and phones
  (scale 0.887, and 0.789 + textK 0.88 = iPhone 7): 0 labels that don't fit, 0 outside a panel. The right buttons / pills
  in each state (JOIN; LEAVE + JOINED; the red reason; JOINED on the LATER card and the hub tile; the card's heading NEXT
  RACE blue / JOINED green / the reason red, JOIN or LEAVE). Every reason fits the card's heading (PC 119-170 px of 225,
  phone 52-74 of 143). The NEXT RACE record box stays clear of the JOIN / LEAVE button (9 px iPhone 7) and the reason (24);
  the JOINED pill / reason stay 150+ px clear of the track's name and detail line. The readout: PLACE "#2" "/5",
  CHECKPOINT, TIME all fit; CHECKPOINT's word to its value 65 px (PC), 21 (iPhone 17 Pro), 28 (iPhone 7). The payout: the
  money in the middle, half way to the bar mid-flight, released once on landing, gone after, the flash over the bar,
  sounds confirm -> coin + coin2, no text overflow.
- NOT checked: anything on screen (no pictures this pass: the user's play tests come and go, and the user does the visual
  checks), the real server's join / joinNo / slot-after round trip in play, the payout after a real race (the profile push vs
  "finish" order is only reasoned: DataService:addCash pushes before RaceFlow fires "finish"), how the coin sounds sit by
  ear, a controller on the new buttons (they register with PanelHost like the old SKIP), a real phone. The race cards'
  detail line still says "1 LAP" (left: the user named the HUD's LAP).
