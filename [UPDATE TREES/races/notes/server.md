# server agent notes (races local copy, 2026-11-06)

## What
The server side of races, pushed into races.rbxl (push tool ok, read back, `pushed\` updated, dry run after: all 11 "already new",
review tabs closed). Never saved, never published, nothing in the project's `src\`.

New (`src\`):
- `ReplicatedStorage/Shared/Race/RaceConfig` every number + the derived functions (slotAt, nextSlot, rotation, raceLength, maxTime,
  minTime, payMinutes, decayCount, decayMult, reward). Public: nothing secret.
- `ServerScriptService/Services/RaceService` remotes, the context (state tables, lazy RaceTracks / TrackKit), the Heartbeat loop,
  hooks for other services, the Studio-only debug entry.
- `ServerScriptService/Lib/RaceSchedule` eligibility + the scheduled race every 15 min + the overflow race (179 lines).
- `ServerScriptService/Lib/RaceLobby` custom lobbies + invites (285).
- `ServerScriptService/Lib/RaceFlow` one race: count, grid, GO, referee loop, finish, results, return, respawns, leaving (411).
- `ServerScriptService/Lib/RaceReferee` the rules as maths, no instances (172).
- `ServerScriptService/Lib/RaceRig` per racer: police hold, ghosting, RaceNoFly, placing, going home (221).

Changed (from `pre\`): `Shared/NetDefs` (7 ToServer + ToClient "Race"), `Services/ChaseService` (raceHold), `Services/VehicleService`
(teleport opts exact / hold, release, spawn exact, stopAbilities, no FLY with RaceNoFly, race hooks), `Services/CharacterService`
(no exit / call / despawn / ride-along while racing, onCharacter hook). Not touched: DataService, PoliceService, ArrestService,
TutorialService (not needed).

## Contract as built (SPEC 4.4 / 4.5)
Remotes exactly as SPEC 4.4. Messages ("Race", kind, data) exactly as SPEC 4.4, with these details:
- `"lobby"` goes to every member on each change; `nil` = no lobby (also sent to the members when START turns the lobby into a race,
  right after their `"count"`).
- `RaceCreate` from the host of a lobby = change that lobby's track (members get "lobby"). From a member: leaves and hosts a new one.
- `RaceInvite` works for any member of the lobby (not only the host). 0 = up to 12 free players with RACES on, not in a lobby.
- `RaceReply` accept while in another lobby moves you; joining drops your other invites ("inviteGone" each).
- A host who leaves / disconnects hands the lobby to the next member; empty = closed; 180 s without START / join / invite = closed.
- `"inviteGone"` is also sent on reply (accept or decline) and when the lobby closes.
- `"cp"` `{ index, lap, time }`: lap = the lap the checkpoint was in; time = s since GO.
- `"finish"` cash is already paid (and x the CashMulti pass) when it is sent.
- `"results"` rows: `{ userId, name (DisplayName), pos, time (nil for DNF), dnf, cash }`, finishers by time, then DNF by progress.
- `"respawn"` reason: "catch" | "fall" | "water" | "bounds" | "destroyed" | "death" | "ask" | "reset" | "road".
- Player attributes as SPEC; RaceState goes nil after "end". RacePos = slot on the grid, live position while racing, finishing
  position once finished. RaceStartAt = T + GridHold at the count, the real GO time from the grid on.
- `ReplicatedStorage.RaceState` NextAt / NextTrack: nil while there are 0 tracks (today: RaceTracks / TrackKit don't exist yet).
  NextTrack skips a track that is running a custom race.
- Car attributes RaceGhost / RaceNoFly as SPEC (nil when off, not false).
- Timing as SPEC 4.5. If the track model isn't built by T, the grid waits for it (goAt = grid time + 2.5); not built 15 s after T =
  called off ("end"). A track is "busy" from its count to everyone home.

Hooks (lazy, pcall'd by the callers): `RaceService:isRacing(p)`, `:onCarEvent(p, why)`, `:onCharacter(p)`, `:raceOf(p)`.
Studio only: `RaceService.debugStart(trackId, players?)`, and `game.ServerStorage.RaceDebug:Invoke("start", "<trackId>")` /
`("soon")` (next scheduled race in 35 s) / `("state")` from the command bar in a play test (a BindableFunction made only when
`RunService:IsStudio()`; never a remote). Use the BindableFunction: requiring RaceService from the command bar gives a fresh copy.

## Rules worth knowing
- Eligible for a scheduled race: RACES on, not skipped, profile loaded, tutorialDone and not TutorialActive, heat 0 (no chase),
  not arrested / Cuffed / Arrest, not VehicleService:isAway (menu / garage), has a car or a living character, not in a lobby / race.
  The server can't see ClientMode (client-only attribute): **the client should send RaceSkip on "soon" while in Menu / Intro / Garage**.
- Up to 8 per race (shuffled); 2+ left over = a second race on the next free track in the rotation; 1 left over gets "soonGone".
- Invites: RACES on and free (same as above). Hosting works with RACES off.
- Police: `ChaseService:raceHold(p, true)` at the count remembers the mode and sets NO POLICE (PoliceMode attribute reads "None");
  refuses a player with heat > 0 / held / cuffed / being arrested (they are dropped from the race). A POLICE pick during the race
  becomes the mode that comes back (saved as usual). After the race the mode comes back; a chase can start 8 s later (PoliceGrace).
- Ghosting: body parts PlayerCars -> "RaceCars"; RaceCars collides with what PlayerCars collides with (Default = world + track),
  never PlayerCars / Police / RaceCars; wheels stay CarWheels (so RideAssist keeps working). Re-set at every race start (groups
  registered later default to colliding).
- Grid: `VehicleService:teleport(p, slot, true, { exact = true, hold = true })` (no spawn guard: a start arch over a sky grid
  would have pushed the car to the Home lot), held anchored and server-owned until GO. Respawns are exact too. Going home uses the
  normal spawn guard to the car's ground CFrame saved at the count (covered flag saved too), else `lotPoint`.
- The referee samples at 15 Hz; a checkpoint counts when the segment between two samples crosses its box going forward
  (dot with LookVector > 0), only the next one; a jump of 260+ studs between samples (teleport) counts nothing.
- Respawns: asked (RaceRespawn, RESET CAR, TELEPORT TO ROAD) 2.5 s cooldown; automatic (catch pad, killY, water, out of the
  track's bounds + 400) 1.2 s apart; catch waits 0.35 s first. VehicleService's own world-bounds check leaves a racer alone while
  the car is inside its track's bounds + 400 (sky tracks can be over Map.WorldMax.Y = 960); its speed check still runs.
- Finish: the first finisher starts the 30 s window; then DNF. MaxTime = clamp(raceLength / 35 + 45, 120, 600) s (or ById).
  Results, 6 s later everyone goes home and the track model is destroyed.
- No FLY on ground tracks: the server refuses Ability "Fly" / "FlyBoost" down while the car has RaceNoFly, and stops BOOST / FLY
  when it is set.

## Rewards (RaceConfig.Pay) and the adversarial model (`tools\server_race_model.py`)
- Cash = PerMinute 1000 x payMinutes x share, rounded to $10. payMinutes = raceLength / AvgSpeed 100 / 60, clamped 0.5 .. 5.
  Shares by position 1, 0.75, 0.6, 0.5, 0.42, 0.36, 0.31, 0.27; DNF 0.
- Scheduled: full; alone = 1st x SoloShare 0.6. Custom: x CustomShare 0.5, only with 2+ racers at GO, x decayMult =
  max(0.15, 0.85 ^ count), count = custom races paid recently, halving every 900 s, saved in `profile.raceFarm = { n, t }`
  (sanitizer owner "RaceService"; rejoining doesn't reset it). Finishing faster than raceLength / 400 studs/s pays nothing.
  x the CashMulti pass (2x Cash / VIP) like every other earning.
- Examples: a 6,000-stud race (1 min at 100): scheduled 1st $1,000, 2nd $750, solo $600; custom 1st $500, 2nd $380.
- Two friends farming custom races back to back for an hour (per player, trading wins, a fast car; cycle = race + 3 + 2.5 + 6 + 6 s):
  3,000-stud races $60-80/min, 6,000 $90-120, 12,000 $165-175, 30,000 $290-390. The best of every length and speed: **$408/min**
  ($816 with 2x Cash); always winning $463/min; the second hour $229/min. A NORMAL chase is ~1.2k/min, HARD ~2.5k/min: races
  stay fun money, never the best farm. (Driving income keeps running during a race, as when driving anywhere.)
- Scheduled races can't be farmed (once per 15 min): a 1st on a 12,000-stud race is $2,000, ~$133/min over the 15 minutes.
- Tuning knob if the user wants races to pay more: `Pay.PerMinute` (everything scales with it).

## Code checks: `tools\server_race_sim.lua` (edit mode, fake world / players / clock, the real modules) - 143 pass, 0 fail
Runs in races.rbxl from execute_luau, 3-6 scenarios per call (`only = {...}`): notracks 3, schedule 15, rotation 4, eligible 8,
overflow 6, invites 15, lobby 8, order 8, positions 4, respawn 14, finish 9, rewards 11, decay 5, home 12, police 9, leave 6,
twice 4, ghost 2. Real: RaceService, Lib/Race*, RaceConfig, ChaseService (src) with the place's Config / ChaseConfig.
Fakes: VehicleService (instant teleport + 0.2 s wait, hold / release), CharacterService, ArrestService, DataService, Net,
PhysicsService, RaceTracks (2 ground circuits, 2 sky sprints), stub TrackKit.
What it proved: slot moments (NextAt multiple of 900, soon at T-30, count at T-3 with at = T, grid at T, go at T+2.5), rotation by
order over 5 slots and skipping a busy track, eligibility (setting off, skip, tutorial, chased by the real ChaseService, arrested,
in a lobby, garage) with only the free player taken, overflow 11 -> 8 + 3 and 9 -> 8 + 1 left out with soonGone, invites (data,
expiry 20 s, setting off, racing, tutorial, INVITE ALL, accept / decline, START), lobby (host re-picks track, host leaves /
disconnects -> next host, last leaves -> closed, idle 180 s), checkpoint order (no skipping, backwards not counted, 2 laps = 8 cps
then finish, no double counting), positions mid-race and at the finish, results rows, catch pad / killY / RESET CAR / TELEPORT TO
ROAD / RaceRespawn cooldowns / bounds on a sky track left alone / destroyed car / death, FinishWindow DNF, MaxTime DNF, return +
track destroyed, rewards (scheduled solo, custom alone 0, custom 1st / 2nd, 2x pass, MinTime cheat 0, sanitizer), decay
(250, 210, 180, 160 on back-to-back wins; halving; floor), home (saved spot with the spawn guard, ghost / RaceNoFly / attributes
cleared, seated, passenger put out, on foot -> seated on the grid, no car -> spawned on the slot, lot point fallback), police
(NORMAL picked -> None during the race, no chase, a pick during the race comes back, no chase within 8 s, chase after; chased
player not invited; a member under arrest left out at START), leaving (disconnect mid-race, everyone gone -> cleaned up, host
disconnect withdraws invites, leaving in the count moves nothing), two races at once, RaceCars collision pairs.

## NOT checked
- The real TrackKit / RaceTracks: they don't exist yet (no `notes\sky.md` "TrackKit READY" when I finished). Run
  `server_race_sim.lua` with `kit = "real"` once they do, and check catch-box semantics (I read `catch[i].cf` as the box CENTRE and
  count a car up to 12 studs over its top face) and checkpoint `cf` = road surface centre.
- Anything in a play test: the real VehicleService (anchored hold, exact teleport onto a sky road, release at GO, the Ability refusal
  with RaceNoFly), CharacterService seating on the grid, streaming, collision groups in the physics engine, timing feel. Not one
  play test was run (the user tests).
- The client side (ui agent): RACE IN 3-2-1, lights, HUD, popups.
- Several real players at once, server performance of the 15 Hz referee with 16 racers (cheap maths, not measured).

## What the client must do (ui agent)
- Traffic is client-only: while my car has `RaceGhost == true`, TrafficController must skip its overlap hits (no crash, jolt,
  knock or wreck proxy) for my car. The server can't ghost traffic.
- PoliceController's synthetic cop hits (copHitCheck / blockAhead) should skip while my car has `RaceGhost` (racers have no cops of
  their own; patrol / other players' cops are physically ghosted by the RaceCars group, the synthetic hits are client-side).
- FLY: DriveController treats FLY as unavailable while my car has `RaceNoFly` (the server refuses it anyway).
- Send `RaceSkip` on "soon" while ClientMode is Menu / Intro / Garage.

## Update 2026-11-06 (later): checked against the REAL TrackKit / RaceTracks (all 15 tracks)
Supersedes the first "NOT checked" bullet above (the real kit now exists and is checked).
- `server_race_sim.lua` reworked: `kit = "real"` requires RaceTracks / TrackKit from a CLONE of Shared outside the DataModel
  (an edit-mode require of the place's own module can be stale), resolves every track, builds each race's track for real
  (TrackKit.build into a Model with no parent, destroyed at once; parts counted), uses TrackKit.crossedGate / inCatch, and the
  scenarios are generic: cars drive straight lines through every gate (15 behind, 15 past), catch / killY tests use the track's
  own catch boxes and killY. Default tracks: city CityDowntown, sky SkyHalo (circuit with 28 catch boxes), city2 CityPark, sky2
  SkyForge (`names = {...}` picks others). New scenario `tracks`: per track data checks + a whole 2-player race through the
  real service (finish 1st / 2nd with every checkpoint of every lap, paid, home, track destroyed).
- **Results, kit = "real": 324 pass, 0 fail** (all 18 rule scenarios on the defaults: 148; order / respawn / finish again on
  CityPark + SkyStratos: 33; `tracks` on all 15: 143). Fake kit (the referee's own fallback maths): 148 pass, 0 fail.
- Sim-only fixes (no service bug behind them): the rotation expectation is over RaceTracks.all() (15), not 4; the real build
  can't go into a fake folder (now built parentless); "order" crashed on the fake track ids (now real ids); the MinTime cheat
  test drove at 2000 studs/s, which cuts corners between 15 Hz samples (now ~3/4 of the believable minimum time).
- Service changes (pushed, ok, `pushed\` updated, tabs closed, dry run all 11 "already new"):
  - RaceReferee / RaceFlow: one copy of the gate and catch maths: a checkpoint counts when the car moved forward along the gate's
    LookVector AND `TrackKit.crossedGate(cp, a, b)` (plane crossing inside the rectangle, or ended inside the box); catch =
    `TrackKit.inCatch(res, pos)`. My own maths stays only as the fallback without a TrackKit.
  - Catch convention fixed: I had counted a car up to 12 studs OVER the catch box's top (my guess that the box was the pad
    slab); TrackKit's box is already the volume pad top - 6 .. + 22, centred on cf. `Respawn.CatchTop` removed from RaceConfig.
  - Checkpoint box convention: TrackKit's stands on cf (local Y -4 .. size.Y), as the referee already assumed.
  - Defensive: `Referee.respawnPoint` skips a respawn that isn't upright (UpVector.Y < 0.7) for the one before (a gate on a loop
    top or a wall ride would otherwise drop the car upside down). Today every respawn of all 15 tracks is upright, so it changes
    nothing now.
- Track data checks (all 15): 8 grid slots, every circuit's grid behind its start / finish line, respawns above killY, out of the
  catch boxes and upright, sky tracks have catch boxes + killY, city respawns and grid slots all on the map's ground (raycast in
  edit mode, read-only). Gates whose LookVector points back toward the gate before (INFO, not errors): loop-top hoops
  (UpVector down: CityDowntown 14, CityCoast 2, CityUptown 11, CityIndustry 3, CityPark 13, CityViaduct 10), helix gates
  (SkySpiral 2, 3, 10; SkyStratos 5) and CityPark 6 (upright, the gate before sits beside it, the next dead ahead): all raced
  through in order. **Nothing for the track agents to fix.**
- Pay on the real tracks (sim, custom 2 racers, no pass): sky circuits 1st $680-810 / 2nd $510-610; CityDowntown $650 / $480;
  CityViaduct $1,360 / $1,020; CityRing $1,550 / $1,160. Scheduled 1st: sky ~$1,330-1,630, CityRing ~$3,090 (alone x 0.6).
  Real race lengths 7.6k-18.5k studs put the custom farm model at roughly $100-250 / min per player (best case still $408).
- Still NOT checked: anything in play (the user's / the coordinator's 2-player test), SkySpiral and SkyCoaster after the sky
  agent's re-work (re-run `only = {"tracks"}, tracks = {"SkySpiral", "SkyCoaster"}, kit = "real"` when they land).

## 2-player play test, races.rbxl (2026-11-06 ~03:34-03:52Z; lock held, TestOwner "server", sound groups 0, MockDataStore
## seeded with two finished-tutorial profiles, IntroTestService ForceArm "Direct"; all cleared after, dropdown reset, lock released)
Client-1 was Player2 (UserId -2), client-2 Player1 (-1). ForceArm did not take in the multiplayer test (both got IntroArm Intro and
the title menu); I sent them into the world with MenuController.play(true) on each client. Nothing in my files changed.
Race 1, custom on SkyHalo (via RaceController on the clients, as the panel does):
- create -> "lobby" to the host; invite(-1) -> Player1 got "invite" (expires +20 s), RaceInvites 1, the popup showed HALO / Player2;
  reply(true) -> both in the lobby (members -2, -1); start -> "count" with at = now + 2.94 s, RACE IN shown ("RACE IN", "2", "HALO").
- Server samples (0.1 s): Count at +0.08 s, Grid at +3.08 s (T): both cars anchored on grid slots 1 / 2 of the sky road (1.9 studs
  over the slot = ride height), seated from +3.29 s, RaceCars on 29 body parts (wheels CarWheels), RaceGhost true, RaceNoFly nil
  (sky); Racing / released at +5.56 s (goAt). Track model built (692 parts).
- Gates by server teleports (behind -> past each gate): every gate counted in order, lap 1 -> 2 -> 3, RacePos right on both clients;
  "cp" messages with times; the race HUD visible on both (position, /2, lap, checkpoint x/8, timer).
- Player2 dropped onto the catch pad near gate 4 of lap 2: back at gate 3's respawn within 0.2 s (1.55 studs over it), RaceNext 4.
- Player2's car put exactly onto Player1's: 1.5 s overlapped, neither moved (max 0.2 studs/s): ghosted.
- Finish: Player1 1st 106.1 s $700, Player2 2nd 115.4 s $520 (cash paid; raceFarm n 1 each); "results" rows identical on both
  clients. 6 s later both cars back home 0.00 studs from where they were, seated, RaceGhost / RaceNoFly nil, PlayerCars, every Race
  attribute nil, workspace.Races empty.
- Police: Player2 picked NORMAL during the race (PoliceMode read None meanwhile); after the return it came back, a chase started after
  the 8 s grace and caught the parked car 12 s later (chases 2 -> 3, which resets to NO POLICE as the game does).
Race 2, scheduled on CityRing (RaceDebug "soon", schedule shifted one whole slot to land on a city route):
- "soon" at exactly T - 30 on both clients, banner RING + countdown; Count at T - 2.84 s (0.1 s sampling), Grid at T + 0.08 s on
  CityRing slots 1 / 2, RaceNoFly true, released at T + 2.56 s.
- Ability FLY from the client: Flying stayed false (refused); BOOST worked. HUD 0/19 checkpoints.
- Player1 RaceLeave: "end" at once, home (0.04 studs), flags cleared. Player2 drove 2 x 19 gates: all in order; finish 1st 52.9 s,
  $3,090 (scheduled, full); results at once (nobody else racing): Player2 1ST, Player1 DNF; results card + finish moment visible on
  the client. Home 6 s later, everything cleared, RaceDebug state "no lobbies, no races".
RACES panel: PanelHost.open("Races") showed all 15 track names (RoadsterPanels), no errors.
Logs (feed checked live with markers): no game-script errors, no [Race*] / VehicleService warnings on the server or either client
for the whole test (only Studio plugin / asset-permission noise at start-up).
Not covered in play: death / destroyed-car respawns, RESET CAR / TELEPORT TO ROAD buttons, real driving (all moves were server
teleports), a phone, more than 2 players, the overflow race.

## Round 2 (2026-11-06 later, "server2"): missed checkpoints, fair finish times, best-time boards, two race settings, FLY everywhere
Pushed (push tool ok, `pushed\` updated, dry run after: all 12 "already new", review tabs closed): RaceConfig, NetDefs,
ProgressConfig, Lib/RaceReferee, RaceFlow, RaceSchedule, RaceLobby, RaceRig, RaceBoard (NEW), Services/RaceService,
UI/SettingsPanel (new src copy from `pre\`), Controllers/RaceFadeController. Not saved, not published.

### What and why
1. **Missed checkpoint = sent back** (user: "if someone goes past a checkpoint and then the next one too teleport them back").
   `Referee.advance`: a sample segment that counts nothing but goes through (forward, TrackKit.crossedGate) one of the next
   `Referee.SkipAhead` 2 checkpoints after the one due (race order; the next lap's gates only while laps remain; never past the
   finish; at a circuit's start, with nothing passed yet, the start / finish line is left out: every car crosses it at GO)
   returns `{ kind = "skip", missed, hit, lap }`. RaceFlow: `Flow.respawn(..., "skip")` (exempt from AutoGap: a miss always
   goes back), the existing fade + last checkpoint passed. After every respawn placement `r.sample = nil` (the jump from the
   old spot never counts a gate or a skip, however short). RaceFadeController: "MISSED CHECKPOINT" on the black (Michroma,
   white, one line, max 44 pt, fades with the cover) when the fade's reason is "skip".
2. **Fair finish times**: `r.sampleAt` (time of `r.sample`, also set by Rig.place / release); the finish is cut at
   `Referee.crossFrac` (local Z > 0 -> <= 0 in the gate's space, else 1): `finishTime = sampleAt + k (now - sampleAt) - startAt`.
3. **Best time per map** (user: "add leaderboards for fastest time for each map"): `Lib/RaceBoard` (its header has every rule).
   Every finish of any race kind counts if `finishTime >= raceLength / Board.MaxAvgSpeed` (300 studs/s). Live store
   OrderedDataStore "RoadsterRaceBest_v1" (scope = track id, ms; NEVER RENAME once live); Studio TestStore + "_RaceBest" in a
   published place; else the memory board (races.rbxl is a local file: always memory; seeded from RaceService's
   `MockRaceBoard`). Personal best `profile.raceBest` (sanitized: string keys <= 40, 1,000..3,600,000 ms, <= 64 maps, always a
   table). A new best: profile now, store in the background (UpdateAsync keeping the smaller, SetIncrementSortedAsync budget,
   20 tries 0.5 s apart, never delays the race; live writes only from a profile loaded from the store), the cached list now,
   plus an "overlay" of this server's new bests merged into any list read later (ordered reads can lag a write). Lists:
   GetSortedAsync(true, 50), CacheTtl 60 s, read again when asked and stale, one read per map at a time, ReadReserve 2 of the
   GetSortedAsync budget kept for the game (the memory board never asks the budget); a failed read keeps the old list; names
   from the server's players, else one GetUserInfosByUserIdsAsync batch, cached for the server's life, fallback "Player". The
   track's list is read at the race's count (`Board.prefetch`), so finish messages have the rank. Function `RaceBoard`
   exactly as the brief (one map: ok, track, rows {rank, userId, name, user, ms} <= Show 10, me {ms, rank}, fresh; unknown
   track ok false why "track"; "*": tracks {[id] = {name, userId, ms}}, pending). A map never read before waits up to 3 s for
   its first read in the one-map call. "finish" adds ms, best, prev, rank (the player's board place, in the cached top 50),
   record (a new best that is now #1); "results" rows add best.
4. **Settings** (user: "for races in settings add option for Race Invites, and also Next Race Notification -> put that over
   Race Invites"): key `races` = NEXT RACE NOTIFICATION (scheduled races only now), new `raceInvites` = RACE INVITES (icon
   "invite" = ProgressConfig.Icons.invite = NC_TRC_Icon_Invite 136334399732753; no other code used that key). Invites and
   INVITE ALL check `Schedule.invitesOn`; `Lobby.tick` (the same 0.25 s loop as the schedule) keeps the player attribute
   `RaceInvites` = false while a loaded profile has invites off and withdraws invites already waiting ("inviteGone", off the
   lobby's list); back on = nil (or the count). **RaceInvites now has three readings: a number = pending invites, nil = none,
   false = the setting is off** (Hud's `tonumber(...) or 0` reads false as 0). SettingsPanel labels wrap / shrink (never larger
   than before).
5. **FLY in every race** (user: "no race should have no fly"): RaceRig never sets RaceNoFly and never calls `stopAbilities`
   (the attribute checks elsewhere stay, harmless).
6. **Finished racers who drop off a SKY road fade back** (coordinator, after the user's "Remove them" for the catch pads):
   `Referee.fellOff` = the off-route "fall" only (never "wide"), sky routes only: a finished racer may drive anywhere, and on a
   ground route a car under an overpass beside the line would read as a fall (nothing to fall into there; killY is nil on
   ground). The referee now also runs in Results (falls / killY / catch / seat only; no ranking writes), and `Flow.respawn`
   places the car in Results too, except in its last ~1.25 s (a placement could land after the trip home). They go to their
   last checkpoint = the finish gate's respawn. On a sprint whose road ends right after the finish, a racer who drives off the
   end is sent back each time (at most once per AutoGap 1.2 s) until the results take everyone home.

### Checks (edit mode, the src modules from disk, nothing in the place changed)
- **`tools\skip_check.lua`** (new; header has the one-line call; `{ names = {...} }`, `{ step = 10 }`): every track driven
  through the real `Referee.advance` from the grid (sky = spine stations p + u * 2.3; ground = RoutePaths every 2 studs at the
  segment's lower end + 2.3 ("low"), and at the line's own height + 2.3 ("line")), then a skip test per checkpoint (start just
  past gate N, out of its box, with N due: the next gate must be a skip of N). Result: **all 8 sky tracks clean** (every gate
  in order, every lap, the finish, 0 skips) and **385 / 385 skip tests ok** (sky 158, ground 227). Ground: gates the route
  LINE doesn't go through (26 skip tests not testable because of them):
  - **Air gates** (upright, the box floats over the road: a car must be in the air there): CityRing 2 (60, 8.9, 1003) and
    13 (480, 8.9, -1103); CityCoast 4 (1405, 5.4, 2353) and 5 (1224, 5.5, 2335); CityDowntown 16 (486, 7.8, 401); CityPark 7
    (760, 18, 805) and 15 (1160, 8.7, 486); CityIndustry 17 (-1060, 12, 145). The line at chassis height crosses each plane
    2-19 studs under the box's bottom (box = cf -4 .. cf + size.Y). **With the skip rule a racer who doesn't fly high enough
    through these (or drives round the ramp) is sent back after the next gate**; before, they just stopped progressing. For
    the tracks helper: drop these boxes to the road (or move their cf down) if both should count.
  - **Loop-top hoops** (upside down at the loop's top; the route line shortcuts the loop and never reaches them): CityDowntown
    14, CityCoast 2, CityUptown 11, CityIndustry 3, CityPark 13, CityViaduct 10. Not checkable with a flat line; the earlier
    straight-line race sim drives through them in order.
  - CityRing 11 / CityIndustry 11 (the overpass gate at 24.4) miss only in "low" mode (the line's own height passes): fine.
- **`tools\server_board_sim.lua`** (new): the real RaceBoard on a fake ordered store / players / names / clock / task queue /
  budget: **42 checks, 0 fail** (memory mode with PlaceId 0, ordering and ties, ranks, the Show limit, names: in-server, one
  batch, fallback, me, fresh, exact row keys, read budget reserve, CacheTtl, stale answers, a failed read keeps the list, no
  read without budget, first / slower / record finishes, profile and store values, the store keeps the smaller, too fast,
  unread map + overlay, no write without budget, a live temporary session never writes, "*" summary + pending + no budget,
  sanitize).
- **`tools\server_race_sim.lua`** (updated: RaceBoard and RoutePaths wired in (RoutePaths had been missing since the off-route
  push, so the sim couldn't load RaceReferee; real lines only in `route` worlds now), Net.handle, new scenarios): **all 21
  scenarios with kit = "real": 321 pass, 0 fail.** New: `finishtime` (3 speeds, the finish time against the true plane
  crossing: worst 0.0000 s; the old at-the-sample rule was 0.029 s late in the same runs), `board` (finish fields, results
  best, RaceBoard track / unknown / "*", a slower race's prev, a solo debug race counts), `finishedfall` (SkyHalo: a finished
  racer under the road -> fade, back at the finish respawn; wide -> left alone; in Results the same; the last second -> no
  placement; home after). `order` now checks the skip (fade reason "skip", back at cp 1's respawn, and a second miss inside
  AutoGap goes back too); `invites` checks RACE INVITES off (no invite, RaceInvites false, INVITE ALL skips them, NEXT RACE
  NOTIFICATION off still invitable, turning it off withdraws a waiting invite, back on -> nil); `home` checks no RaceNoFly /
  stopAbilities on a ground track.
- `tools\offroute_check.lua`: unchanged result (6,446 on, 9 verge-grid false-off; 1,111 off, 3 missed).
- **Settings labels** (TextLabels with the panel's exact box under each device's UIScale, GothamBold, TextService): label box
  96 units (iPhone 7, 10 pt), 104 (Galaxy A06), 108 (iPhone 16, 11 pt), 128 (iPad / PC, 13 pt): "NEXT RACE NOTIFICATION"
  wraps to two lines at full size everywhere (69-87 units wide, 20-26 tall in 44-56 tall rows), "RACE INVITES" fits one line,
  no label shrinks; TextFits true on all 24.

### Not checked
- Anything in play (the user's): the MISSED CHECKPOINT screen, the settings rows on a device, a real jump through the air
  gates, a real ordered store (budgets, read lag), names from UserService, Roblox's own leaderboard (not registered).
- The UI side of the boards (races-ui builds it against the function).


## Round 3 (2026-11-06 later): scheduled races are opt-in (JOIN)
User: "dont make the race automatic ... also make it not skip but Join." Pushed (owner server3, compare-and-swap, read back
"already new"): Lib/RaceSchedule, Services/RaceService, Shared/NetDefs, Shared/ProgressConfig (a comment only).
- **RaceJoin** (NetDefs Event, rate 4, args { "boolean" }): true = join the next scheduled race, false = leave. A join is for
  the next slot until its count-in begins (`ctx.slotDone == k` or now >= T - CountIn), then for the slot after
  (`Schedule.joinSlot`). Refused (busy: profile / tutorial / chase / arrest / away / nobody / racing, or "lobby", or "tracks"
  with no tracks) = "joinNo" { why }, no attribute. Joining again for the same slot keeps the join-order place.
- **RaceJoined** player attribute = the joined slot's NextAt (server time); nil when not joined. `ctx.joins[p] = { k, at, n }`
  (n = join order). Cleared: at count-in (everyone on that slot's list), RaceJoin(false), RaceSkip (old clients = a leave),
  every tick for anyone no longer free (`Schedule.free` = not in a lobby and `Schedule.busy` nil; covers chase, arrest, car
  away, lobby, custom race, tutorial, no car and no character) and when the slot has passed (j.k < the next slot's k: a slot
  whose count-in never ran because no track was free). PlayerRemoving drops the entry.
- **"soon"** at T - 30 still goes to every free player with NEXT RACE NOTIFICATION on, joined or not, now with `joined`
  (bool). The setting only controls this heads-up (`Schedule.eligible` = free and racesOn); joining works with it off.
- **Count-in**: the slot's joined players in join order; still free = the pool (MaxRacers race 1 on the slot's track,
  SecondMin+ more = race 2 on the next free track); joined but busy, or left over, get "soonGone"; everyone else who had the
  heads-up gets "soonGone" too. Nobody joined = no race; NextAt moves on.
- The per-slot skip state (`ctx.skips`) is gone. `Schedule.skip` = `unjoin`; it no longer sends soonGone (the old client hides
  its own heads-up on SKIP; the server sends soonGone at count-in).
- RaceDebug (Studio): "soon" now moves existing joins to the renumbered next slot; new "join" [name] joins every player (or
  that one) as RaceJoin(true) would.
- Pay: unchanged code; all 15 tracks are laps = 1 on disk now (the tracks helper), so `RaceConfig.raceLength` and the pay by
  race minutes follow (rewards scenario: SkyHalo solo 1st = 840).
### Checks (server_race_sim, kit = real, 15 tracks): 351 pass, 0 fail over all 23 scenarios
- schedule (join 200 s early, RaceJoined = NextAt, twice = one entry, soon joined = true / false, cleared at count-in, the
  player who didn't join gets soonGone, join after count-in = T + 900, leave), new nojoin (nobody joined: no race, no build,
  soonGone to both, NextAt moves on; the next slot races the one who joined), eligible rewritten (joinNo tutorial / chase,
  setting off may join without a heads-up, busy after joining clears RaceJoined (arrest, car away, lobby, left the game),
  RaceSkip and RaceJoin(false) = leave, busy 0.05 s before count-in = soonGone, only joined + free taken, every RaceJoined
  cleared), overflow (11 joined: the first 8 by join order race together, joins 9..11 = the second race on the next track;
  9 joined: the 9th to join left out with soonGone; the player who never joined isn't taken), notracks (joinNo "tracks"),
  rewards (joins first).
### Not checked
- Anything in play (the user's), the UI (races-ui builds JOIN against this), a player who becomes "nobody" for a moment
  (died with no car) losing their join, more than one server.
