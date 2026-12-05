# Main session notes (races local copy)

## Settings row (2026-11-06)
- `ProgressConfig.Settings.races` (toggle, default on, icon "races") + "races" in `SettingOrder` after hideHud. Row label falls back to
  `string.upper(key)` = "RACES" in SettingsPanel. Old profiles without the key read as on (`settings.races ~= false`).

## HUD icons (2026-11-06)
- User: "hud needs to be astra images", then "upload north and co".
- Codex / Astra art (style ref `assets\icons\raw\settings.png`, finished by `build\tools\finish_set_icon.py`, 34 px #101318 outline):
  - RACES = racing helmet: `assets\icons\races.png` (raw `assets\icons\raw\races.png`). QUESTS already uses a checkered flag.
  - CREW = three people: `assets\icons\crew.png` (raw `assets\icons\raw\crew.png`).
- Packed at 512 by `tools\main_pack_icons.py` (`upload\helmet|crew.b64` + `.json` pixel sums), uploaded one per call by
  `tools\main_upload_icon.lua` from the races Studio to North & Co. Games (427251353):
  - NC_TRC_Icon_Helmet **84576933182569** (asset named Helmet, not "Races": the word has an identity reading for moderation)
  - NC_TRC_Icon_Crew **105899331059417**
  - Both: CreateAssetResult Success, GetProductInfo Image / Group 427251353, EditableImage read-back pixel sums equal the local pack.
- `ProgressConfig.Icons.races` / `.crew` set and pushed (Studio = src for ProgressConfig). ShopIcons.draw prefers the ids; the hud agent's
  DRAW.races / DRAW.crew are only the fallback.
- Preview sheet: `shots\main\races_crew_icons_preview.png`.

## Stunt spots map pass (2026-11-06)
- From the city agent's "Map facts found". Card "Fix four live-map spots that block city stunts"; user: "we are working in
  local game now then will port to live game" -> races.rbxl only. Approved: remove building A, move both viaduct pier
  sets, move the yard pole. NOT approved: two more beach openings (x 1000, 1800): the coast is unchanged.
- `tools\stuntspots.lua` (`"dry"` / `"apply"` / `"undo"` / `"check"`, waypoints round apply and undo, refuses non-races
  places). Every changed instance has attribute StuntSpots (+ StuntSpotsWas / StuntSpotsSize / StuntSpotsParent /
  StuntSpotsTags / StuntSpotsBase for undo).
- Applied in races.rbxl (edit mode), NOT saved by me:
  - building A (box (-360.7, -414.4), 508 parts) -> ServerStorage.StuntSpotsRemoved, RideWall tag removed;
  - bents z 852 -> 814 and z 1252 -> 1290 (columns + caps; columns 29.0-29.3 tall now, bottoms 0.8 below the ground);
  - yard pole z -650 -> -660 (north, not south as I first wrote to the user), Base attribute moved, wires re-aimed.
- Checks (collidable map parts at car height): before 13 blockers on the run-up (building A), 12 up the ramp, 1 on each
  causeway diagonal (a column), 1 in the yard gate (the pole); after: all 5 clear. Columns 4.4 / 3.8 studs off the
  causeway's edge; the moved pieces touch nothing new; the ground where A stood is pavement, grass and the run-up.
- The main Studio was only read (the same four spots exist there).

## Race ghosts (2026-11-06)
- User: "for races make other player cars lower opacity -> obviously not colldible and no names over cars in this
  racing mode". `Controllers\CarVisualController` (races copy): while I race (RaceState Grid / Racing / Finished, or my
  car has RaceGhost) every other player's car is drawn with LocalTransparencyModifier 0.6 on its visual's parts, decals
  and textures, its SurfaceGuis (lamp faces, plate, strips) stop drawing (MaxDistance 0.01, put back after), and no
  nameplate; a RaceGhost car (a racer) looks the same to everyone else. Collision was already off (RaceRig RaceCars).
  Writes only when a car's ghost state changes; parts added to a ghosted visual later follow (DescendantAdded).
- Checked in edit mode on a real Visuals car (Galaxy Violet paint, Sport wing, plate set, unparented): ghost on = 197 /
  197 parts at 0.6, 30 / 30 textures at 0.6, 26 / 26 SurfaceGuis hidden; ghost off = all back, MaxDistance exactly as
  before. Pushed (owner main), Studio = pushed, compiles. Not played (the user checks it in a race).

## Off the route = fade to black and back (2026-11-06)
- User: "for races as soon as someone veers off of path either by falling or driving somewhere else have the players
  screen fade black and fade back to correct position".
- Server (`Lib\RaceReferee` `route` / `routeCheck` / `offPath`, `Lib\RaceFlow`, numbers `RaceConfig.OffRoute`): every
  referee sample (15 Hz) of a racer still racing. Sky: the road spine's stations (TrackKit.internal(track).sp): more than
  SkyBelow 8 studs under the road surface (16 over a jump's gap) = fell, back at once; more than SkySide 45 studs past
  the road's edge = wide; loops only count when far from the loop. Ground: the route line (`Race\RoutePaths`, generated
  by `tools\route_paths.py` from the city agent's `city_paths.json`): more than GroundSide 75 flat studs from it = wide,
  more than GroundBelow 18 under the lower end of the nearest segment = fell. Wide for Grace 0.3 s = off. The rule starts
  once the racer has been on the route (`r.joined`): CityCoast / CityPark / CityRing grids sit on a verge up to ~100 studs
  off the line. Then `Flow.respawn` (last checkpoint, AutoGap as before).
- Every respawn now fades: the server sends "fade" (out = 0.25 s), waits FadeOut (a catch pad: CatchDelay 0.35), places
  the car, sends "respawn" ("respawn" with cancelled = true if the race moved on). Client `Controllers\RaceFadeController`
  (new, mine): black over FadeOut, held Settle 0.12 s after "respawn" (never before the fade-out has finished), back over
  FadeIn 0.45 s; MaxBlack 2.5 s clears a lost message; clears at once on "end" or RaceState gone.
- Checks (`tools\offroute_check.lua`, edit mode, the src modules from disk + the real TrackKit / tracks): 6,446 points that
  must be on the route (grid slots, gates, respawns, every spine station, every 10 studs of each ground line): only the 9
  verge grid slots read wide, and `offPath` ignores them until the racer joins; 1,111 off points (sideways past the corridor,
  under the road): 1,108 caught, 2 on SkySpiral read as a fall onto the level below (still sent back), 1 beside SkyStratos
  is near another section of the track (counted on it). Grace 0.3 s and the verge-grid start behave. The fade's order and
  timing checked with a stand-in TweenService (tweens don't step in edit mode). Pushed (owner main), compiles.
- Asked the UI agent to drop RaceHud's white respawn flash (the black fade replaces it; the whoosh stays).
- Not played: the user's own test was running in races.rbxl the whole time (it gets all of this on its next Play).

## Track card screenshots (2026-11-06)
- User: "for races -> dont use icons -> use actual low opacity screenshots as backdrop for each map"; asked "we will only
  have1 screenshot right for each place its not unique each time": yes, one fixed shot per track.
- Shot by an agent in races.rbxl's edit view (the game's daytime look, FOV 45, each 1280 x 720 = 6 stitched captures;
  cameras in `tools{B}shots_views.json`, tools `shots_preview.lua` / `shots_server.py` / `shots_stitch.py` /
  `shots_atlas.py`), place restored after (camera, Lighting, no leftovers). 15 PNGs in `shots{B}cards{B}`.
- The sky shots hide the catch pads (60-80 studs under every sky road they read as a grey floor over the city); a full
  set WITH the pads is ready in `shots{B}cards_with_pads{B}` + `upload{B}alt_with_pads{B}` (one upload away if wanted).
- One atlas, fixed layout (index = track.order - 1, 3 columns, offset (col * 342, row * 204), cell 340 x 192, gaps filled
  from the cell edges): uploaded ONCE to North & Co. as NC_TRC_Races_TrackShots **135683232126692** (CreateAssetResult
  Success, GetProductInfo Image / Group 427251353, read back pixel-exact against `upload{B}trackshots.json`). The UI agent
  sets `RaceUIConfig.TrackShots.atlas`.
- Gate parts poking into map parts (visual, collision off), seen by the shots agent's overlap check, not fixed: VIADUCT
  gates 21 / 23 (house), 14 (deck), 19 (lamp pole); PARK 1 / 2 / 16 (half-pipe), 9 / 10 (tube); INDUSTRY 6 (pine) and
  the start arch (barrier at (-501, -700)); DOWNTOWN 6 (E's awning), 9 (building_01's awning), the east-alley hoop
  (building_09); COAST 7 and UPTOWN 13 (a road part). Float zones show as tall cyan wire boxes (HALO, LEAP).
  (Superseded by tracks2: every gate fitted, 0 gates and 0 rings clipping map parts by its audit.)

## Round 4 (main, 2026-11-06 later): small fixes on top of the helpers' work, all pushed (owner "main")

User, in order: "dont make the race automatic - dont have hud popup over races -> also make it not skip but Join. Make
races 1 lap. dont say cp just say Checkpoint. And get rid of lap too instead make it Place # in race.", "still see the
platforms on ground under neath the sky maps", "when you come back from race have a vfx that shows the money + you got
and it going into your balence", then "make next race in centered invite to reace left side. make next race notification
in settings say Race Notification, and make the 2 icons not like astra images but in the style of the other settings
icons". The JOIN / 1 lap / Place / money / platforms work is the helpers' (server round 3, ui fourth pass, tracks2).
My reading, told to the user: "hud popup over races" = the m:ss chip on the HUD's RACES button (removed by the ui pass);
the NEXT RACE card stays, with JOIN.
- UI/RaceKit `detailLine`: the laps word only on a track with more than one lap (every race is 1 lap: no "1 LAP").
- UI/RaceHud + RaceUIConfig `Size.markerOverArch` 10: the next checkpoint's marker sits 10 over what is drawn (an arch's
  beam arch.h or Gate.ArchHeight 24; a hoop's top cy + r), the box's top + markerOffset only when no arch is drawn. Ground
  boxes are 60 tall now (tracks2), so the box top put the marker ~50 studs up.
- UI/RacesPanel hub, left to right: INVITE TO RACE, NEXT RACE IN (the default gamepad selection), LEADERBOARDS.
- UI/SettingsPanel: the row reads RACE NOTIFICATION. ProgressConfig.Settings: `races` icon "raceLights", `raceInvites` icon
  "raceInvite"; UI/ShopIcons `DRAW.raceLights` (= DRAW.races, the start-light tree) and `DRAW.raceInvite` (a person with a
  plus), drawn like SOUND / NIGHT / HIDE HUD (no Icons entry, so never the Astra art; the HUD RACES button and the lobby
  INVITE keep theirs). Previewed at 80 / 24 / 20 px next to HIDE HUD, NIGHT and VIBRATION (edit-view CoreGui, PrintWindow).
- Lib/RaceReferee `advance`: the finish never counts while the car is still in front of the finish plane (the gate box
  reaches Depth / 2 in front of it). Found by server_race_sim `finishtime`: 2 of 3 runs on the regenerated Downtown
  finished on a sample inside the box before the line (crossFrac = 1): the clock stopped up to 0.056 s early. Now 3 runs,
  worst 0.0000 s.
- tools/server_race_sim.lua: `respawn` now checks no catch boxes + a fall 24 under the road (route rule, reason "fall"),
  `tracks` expects no catch boxes on sky tracks, `finishtime` says why a run didn't count.
- Checks after everything (kit = "real", 15 tracks): server_race_sim 66 + 83 + 41 + 17 + 143 pass, 0 fail; skip_check
  198/198 skip tests (the 6 loop-top gates a flat line can't reach, as before); Studio = src = pushed, 56/56.
- Not checked: any of it in play (the user's), the icons on a real phone.

## Round 5 (main, 2026-11-06 later): stuck, instant missed checkpoint, FORGE checkpoints and wall tops, hub order

User: "actually make next race in on left side fastest times middle and invite all the way right. i just got stuck in
the map on one of the courses fix that. Also, if lets say you miss a checkpoint instantly teleport back too".
- Where: read only in the user's running test (`RaceController.sent` on their client: "RaceCreate SkyForge | RaceStart";
  no RaceRespawn, no best time, no race any more: it ended by MaxTime, 120 s, DNF). So FORGE; the exact spot isn't known.
- FORGE's real bug (found by `tools/miss_check.lua`): its checkpoints 1 (arc 358) and 5 (arc 1728) were the "long
  stretch" fillers of `Spine.checkpoints`, standing BESIDE the two wall rides (260..700, 1585..2025) with boxes as wide as
  the road (42). A car riding the wall past them went round the box, and the next gate's skip rule sent it back: riding
  the first wall put you back on the grid. `TrackKit/Spine` `Spine.checkpoints`: a filler that would stand beside a wall
  goes 20 studs before the wall's start (or there is none). FORGE now 1@240, 5@1565 (8 gates as before); STRATOS unchanged.
- Wall tops (`TrackKit/Pieces` `Pieces.wall`, FORGE's two walls and STRATOS's one): a car that shot up the wall and came
  straight down landed on the flat 5-stud cap (d R..R+5, H + 1) with its wheels in the air: above the road and inside the
  off-route corridor, so nothing sent it back. Two WedgeParts `CapRidge` on the cap make a 45-degree ridge (peak 2.5 over
  its middle); the LED `Coping` lies on the ridge's road side. Checked by code: slopes up 0.71 / toward the road +-0.71,
  bottoms on the cap top, peaks 2.5 over it.
- Stuck rule (`RaceConfig.Stuck` { Time 5, Move 15, Grace 3, Near 25 }, `Referee.stuck`, `RaceFlow` referee): still racing,
  3 s past GO, nothing else sending it back, and the car hasn't got 15 studs from where it was for 5 s = back to the last
  checkpoint (reason "stuck", the usual fade). Not when it sits within 25 of the spot it would go back to (the grid, or
  just put back). `Flow.respawn` clears r.stillPos after placing.
- Instant miss (`RaceConfig.Referee.Miss` { Margin 1.5, Side 30, Above 60, Below 8 }, `Referee.missed`, `Referee.advance`):
  forward through the due checkpoint's plane outside its box (beside, over, under) by more than Margin but within Side /
  Above / Below = { kind "skip", how "miss" } at once (RaceFlow respawns "skip": MISSED CHECKPOINT, the fade). Only on a
  segment that counted nothing (a gate that just became due is never judged on the segment that passed the one before).
- VIADUCT checkpoints 12 and 16 ("skirt wall north / south") count 84 wide (were 60): the skirt wall's foot reaches 37
  off their centre.
- `UI/RacesPanel` hub, left to right: NEXT RACE IN (the default gamepad selection), LEADERBOARDS / FASTEST TIMES,
  INVITE TO RACE (the right tile takes the leftover width).
- Checks (edit mode / sims, kit = real): `tools/miss_check.lua` (new) 1125/1125 gate tests (through / beside / over / far,
  every gate of all 15), offset drives 0 false misses, stunt surfaces (sky: the built tracks' WallRide / LoopSegment parts;
  ground: the map's Stick parts near the route, loops along their GuideAxis) 9474 points, 0 risks (before the fixes: FORGE 1
  and 5, VIADUCT 12 and 16; the 5 loop warnings of the first run were the scan driving loops both ways). skip_check:
  sky 66/66, every drive clean; ground as before (the loop-top gates a flat line can't reach) plus INDUSTRY 18 in "low"
  mode (that line sits 11 under the ravine landing, a real car is on the road). server_race_sim 368 pass, 0 fail (new
  `miss`: beside / over / other side back within 0.033 s, far beside nothing, through counted; new `stuck`: parked back at
  5.03 s, at the respawn not again, grid never, rocking 6 studs back, driving never). offroute_check as before (FORGE
  clean). Studio = src = pushed, 56/56.
- Not checked: play (the user's), a real car on the new ridge.

## Port into the main place (2026-11-06 ~16:10Z on; user: "port changes to live game Tesla Roadster Chase")
Everything is in `..\PORT.md` "PORTED into the main place" (top). The tools it used: `..\tools\port_main_push.lua`
(compare-and-swap into the main place, against `backups\2026-11-06-races-port\pre\`), `build\map\stuntspots.lua` (the
main copy of the stunt spots pass), `..\tools\heist_overlap.lua` (all 15 tracks against the heist's parts, in races.rbxl),
`..\tools\city_validate.lua` (read-only, run in the main Studio too). The hand-off for the crews / codes port that comes
after: `..\PORT_HANDOFF_CREWS.md`. The races copy also got the two quest rules (RaceSchedule "quest", RaceUIConfig
JoinNo.quest), pushed into races.rbxl (owner "main").

## After the port: NEXT RACE card without its shadow (2026-11-06 ~17:2xZ)
User: "dont make the top next race drop shadow ed". `UI/RaceAlerts` `cardOver(..., shadow)`: the scheduled heads-up
(NEXT RACE / JOINED, top centre) no longer gets `RaceKit.dropShadow` (the black frame 0.55 transparent, 3 studs wider each
side, 9 below the card); the invite cards still pass `shadow = true` (the user named only the NEXT RACE card). Text
outlines and the screenshot's dark left fade are unchanged. In both copies: races `src\` and main's
`src\Client\UI\RaceAlerts.lua` (main through `tools\port_main_push.lua` with `pre` = `backups\2026-11-06-next-race-shadow\pre`).
**races.rbxl was closed at ~17:17Z without saving** (its Studio log ends 17:17:02Z with no save or exit line; the heist,
crews and car model copies were saved and closed at 17:17Z): the file on disk is from 2026-11-05 23:55Z (before all of
today's race work), the newest auto-recovery copy is `%LOCALAPPDATA%\Roblox\RobloxStudio\AutoSaves\races_AutoRecovery_0.rbxl`
(2026-11-06 16:18Z). Everything is on disk: `src\` (now 1 file ahead of `pushed\`: RaceAlerts), `pushed\` (what that Studio
held when it closed), the stunt spots pass `tools\stuntspots.lua`. To bring the copy back: open the 11-05 file, push all of
`src\` (push.lua accepts `pre\`), run stuntspots "apply".
