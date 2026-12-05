# Admin Abuse: porting to the live place

Everything was built in `[UPDATE TREES\Admin abuse + garage.rbxl` (Studio `instance:6yk-huz`, place 0). Sources are in `[UPDATE TREES\admin-abuse\src\` (the path under `src` is the DataModel path; `.luau` = ModuleScript). `tools\push.lua` copies them into a Studio and compile-checks them; `tools\hooks.lua` applies the hooks below. **Check them against what's live before running either: it finds exact strings, and says NOT FOUND rather than guessing.**

## Round 15 into Tesla Roadster Chase (2026-11-07 ~03:2xZ; pushed, NOT published)

Both films x1.12, the verified badge's UserService fallback, the all-servers fixes, the crowd's full wait (`NOTES.md`, top block). 11 scripts: Shared/AdminAbuse Config, CineDirector, CineAudio; Shared/IntroCast; Server/Services/AdminAbuseService; Server/Lib AdminAbuseSync, AdminRun; Client/UI/AdminAbusePanel; and the intro's Shared/Cinematic, IntroAudio, IntroAudioConfig (`tools\intro_rate.py`'s hunks on main's own text). Disk: `tools\port_round15.py write` (compare-and-swap against `port_live\round15\pre\`, pack.py, each manifest entry checked); Studio: `tools\port_round15.lua` mode "push" (compare-and-swap, 11 / 11 read back, waypoints "Before Admin Abuse round 15" / "Admin Abuse round 15"); verify 232 / 232, 0 strays, 232 compile. The live Config still has `OpenToAll = nil` and `TestTools = nil` (checked by the push: Cedar_RB alone, no money tools). Undo: `port_round15.py undo` + `port_round15.lua` mode "undo", or the waypoint.

## DONE: into Tesla Roadster Chase, the main place (2026-11-06 ~15:5xZ; pushed, NOT published)

The user: "port all of this to tesla roadster chase -admin abuse panel all of that. Just make sure - > you dont give admin panel to everyone, ONLY me Cedar_rb and also make it so admin panel cant give me money like in [TEST] does"; asked: no new wheels, the intro's R15 cast in. `tools\port_live.lua` (refuses any place but PlaceId 122379697375766 / GameId 10772217708; `{ mode = "dry" }`, then `"push"`): the 23 new scripts below (main's `src` layout), every hook in `tools\hooks.lua` (31 in 11 scripts) on main's `src` text, compare-and-swap, 34 / 34 read back; `tools\port_live_write.py` wrote the same texts into `Roadster Escape\src`, added `Shared/AdminAbuse` to `build\tools\pack.py`'s MAP and rebuilt the manifest (160). Studio = disk 160 / 160, `verify.lua` intact. **The live Config has `OpenToAll = nil` and `TestTools = nil`** (made and checked by `liveConfig`): the panel is Cedar_RB's alone there and gives no money. The new Admin Blue (shield badges) and Career Gold paints went in with it (`NOTES.md`, top block). Main's `CLAUDE.md` has the block for every session. **What's still to do live: "Must be tested live" at the end of this file, and the user's publish.**

## Done once: into [TEST] Tesla Roadster Game (2026-11-06 ~11:4xZ)

The user: "port these changes minus the car model changes to [Test] Tesla roadster game", "add the wheels though not the car body though". `tools\port_test.lua` does all of this file in one go for that place only (PlaceId 128232781147140): the 23 new scripts, every hook in `tools\hooks.lua`, and the copy's Blender wheels from `port_test\` (Visuals, CarVisualController, CosmeticFxController, Config: `src` + only the wheel blocks), never the copy's body (`RoadsterGeometry` and Visuals' rear, plate and body blocks). `{ mode = "dry" }` first, then `{ mode = "push" }`: compare-and-swap, every game script it touches must be `src`'s. Done: 35 / 35 read back, 0 compile errors in 182 scripts, not saved or published by me (`NOTES.md`, top block). The main place and the live game don't have it.

**Rounds 8, 8b, 9, 10, 11, 12 (11-06 ~13:xx-15:xxZ), [TEST] only:** `tools\cas_push.lua` rounds `pre_round8` (IntroCast, Config, CineShots, CineAudio), `pre_round8b` (Config, CineAudio), `pre_round9` (UI/AdminRunBar), `pre_round10` (CineShots, CineFx, CineDirector, Config), `pre_round11` (Config, UI/AdminRunBar), `pre_round12` (CineShots, CineFx, CineDirector, CineClips, CineRig, Config, UI/AdminAbusePanel, Services/AdminAbuseService); no hooks changed (`NOTES.md` top blocks).
**MY CASH (round 12) is a [TEST]-only tool:** `Config.TestTools` opens it only where both [TEST] ids match, and the live game is refused by name. **When porting to the live game, also set `Config.TestTools = nil`**, and check there that `Config.testTools(game.PlaceId, game.GameId)` is false (the row isn't drawn, the command is refused).
**Round 7 (11-06 ~12:2xZ), [TEST] only:** `tools\cas_push.lua` round `pre_round7` (9 scripts, 3 hooks; `NOTES.md` top block). New hooks: `ReplicatedStorage.Shared.Visuals` (`GALAXY.textures.AdminBlue` = NC_TRL_Galaxy_AdminBlue 97179163496937) and `StarterPlayer.StarterPlayerScripts.UI.MenuKit` (`BucketGalaxy.AdminBlue` = 102917906623004); the Config paint row hook now `galaxy = "AdminBlue"`, base `{ 8, 24, 78 }`.
**THE ADMIN PANEL AND THE LIVE GAME (user, 11-06: "When this is ported to the actual game there should ABSOLUTELY no way be everyone that can use it ONLY me Cedar_rb. This is VERY important."):** `Config.OpenToAll` opens the panel to everyone only where BOTH `game.PlaceId` 128232781147140 and `game.GameId` 10772883442 match ([TEST]); the live game is refused by name (`NeverOpenGames` 10772217708, `NeverOpenPlaces` 122379697375766) even if its ids were typed into `OpenToAll`; `sync_sim` checks both. **When porting to the live game, also set `Config.OpenToAll = nil`** (it can't open there anyway; this makes it plain in the file), and check after the port, in that place, that `Config.openToAll(game.PlaceId, game.GameId)` is false.

## New scripts (23, all ModuleScripts)

| Path | What |
|---|---|
| `ReplicatedStorage.Shared.AdminAbuse.Config` | every number, id, panel row, sound |
| `ReplicatedStorage.Shared.AdminAbuse.State` | what's running (attributes), `cashMulti()` |
| `ReplicatedStorage.Shared.AdminAbuse.CineShots` | the film as data, shot by shot |
| `ReplicatedStorage.Shared.AdminAbuse.CineClips` | the R15 keyframes |
| `ReplicatedStorage.Shared.AdminAbuse.CineRig` | R15 model to Motor6Ds, plays clips through `.Transform` |
| `ReplicatedStorage.Shared.AdminAbuse.CineCast` | picks the friend; builds chief and officers |
| `ReplicatedStorage.Shared.AdminAbuse.CineStage` | shows the copy of the real streets for the film, the ground, the crash's and barricade's smoke |
| `ReplicatedStorage.Shared.AdminAbuse.CineFx` | BOOST flames on the film's car (the game's only burn on cars in `workspace.Cars`) |
| `ReplicatedStorage.Shared.AdminAbuse.CineAudio` | the film's mix |
| `ReplicatedStorage.Shared.AdminAbuse.CineDirector` | plays and restores |
| `ServerScriptService.Lib.AdminAbuseSync` | MessagingService + MemoryStore (loopback in Studio / place 0) |
| `ServerScriptService.Lib.AdminFreeze` | holds a player still, gives it back |
| `ServerScriptService.Lib.AdminFilmSet` | copies the real map's streets for the film (`Config.FilmSet`) |
| `ServerScriptService.Services.AdminAbuseService` | commands, state |
| `StarterPlayer.StarterPlayerScripts.Controllers.AdminAbuseController` | client side |
| `StarterPlayer.StarterPlayerScripts.UI.AdminBanner` | announcement, countdown, $ timer |
| `StarterPlayer.StarterPlayerScripts.UI.AdminAbusePanel` | the admin panel |
| `ReplicatedStorage.Shared.AdminAbuse.RunRules` | RUN FOR REWARDS: marks passed, the car's power, the cops' table per stage |
| `ServerScriptService.Lib.AdminRun` | RUN FOR REWARDS on a server: who's in it, the bar's time, paying the marks, the paint |
| `StarterPlayer.StarterPlayerScripts.UI.AdminRunBar` | RUN FOR REWARDS: the top bar |
| `StarterPlayer.StarterPlayerScripts.UI.AdminRunResults` | RUN FOR REWARDS: the screen after the run (caught or the 30 minutes): what it gave, card by card |
| `ReplicatedStorage.Shared.AdminAbuse.RunMusic` | RUN FOR REWARDS: the film's music while the run's on, the car radios quiet under it (client only) |
| `ReplicatedStorage.Shared.IntroCast` | the intro premiere's people as R15 avatars (client only; see "Intro cast" below). Needs `Shared.AdminAbuse.CineRig` |

The server makes at boot (no need to port): `ReplicatedStorage.AdminAbuseState`, and `ServerStorage.AdminAbuseSet`: the film's streets, copied off that server's own `workspace.Map`, so it follows the live map by itself. It goes to `ReplicatedStorage` when a film or a countdown is ordered, not before. `ReplicatedStorage.AdminAbuseKit` is gone.

`tools\sync_sim.lua`, `tools\run_sim.lua`, `tools\reward_run_sim.lua`, `tools\results_sim.lua`, `tools\audio_sim.lua`, `tools\gone_path.py`, `tools\audio_probe.lua`, `tools\set_check.lua`, `tools\real_look.lua` and `tools\ui_preview.lua` are checks, not game code: they stay out of the live place. Before porting, run both sims against the files you're about to port.

## Existing scripts touched (exact lines)

`ReplicatedStorage.Shared.NetDefs`, in `ToServer`, after `ClaimDaily`:
```lua
AdminAbuse = { rate = 8, args = { "string" } }, -- the admin panel's commands (AdminAbuseService: admins only, the rest logged)
AdminCine = { rate = 3, args = { "string", "string" } }, -- my client about its own Admin Abuse film: "freeze" | "skip" | "done", film id
```
in `ToClient`, after `"PedHitFx"`:
```lua
"AdminAbuse", -- ("message" | "rsvp", data): Admin Abuse one-shots (AdminAbuseController)
```

`StarterPlayer.StarterPlayerScripts.Controllers.MenuController`, in its RenderStepped:
```lua
if inIntro or player:GetAttribute("AdminCine") then -- was: if inIntro then
```

`ServerScriptService.Services.ChaseService`, under the requires:
```lua
local AdminAbuseState = require(Shared:WaitForChild("AdminAbuse"):WaitForChild("State"))
```
and the last line of `passMulti`:
```lua
return (if type(m) == "number" and m == m and m >= 1 and m <= 10 then m else 1) * AdminAbuseState.cashMulti() -- (x the Admin Abuse $ multiplier)
```

**RUN FOR REWARDS (2026-11-05), the rest of `tools\hooks.lua`.** The live copies are newer than this place's, so read each line there before hooking:

`ServerScriptService.Services.ChaseService`, in `startChase`, after `st.d = CC.weakened(st.d, share)`:
```lua
if ChaseService.override then -- (Admin Abuse's run: its cops by its stage and the car, Lib/AdminRun)
	local od, oname = ChaseService.override(player)
	if od then
		st.d = od
		st.name = oname or st.name
	end
end
```
and in `tick`, just before `local level = CC.level(d, seconds - (st.levelBase or 0))`:
```lua
if ChaseService.override then -- (Admin Abuse's run: the stage moves on as the run does, Lib/AdminRun)
	local od, oname = ChaseService.override(player)
	if od and od ~= st.d then
		st.d, d = od, od
		st.name = oname or st.name
	end
end
```
`StarterPlayer.StarterPlayerScripts.UI.Hud`, in `Hud:step`, the loop over `cashBar, side, topRight, leftCol, minimap`:
```lua
ui:_put(g, "Visible", not hidden and not (player and player:GetAttribute("AdminRunHud") == true)) -- was: not hidden
```
`ReplicatedStorage.Shared.Config`, in `Cosmetics.Paint`, after Career Yellow (blue since 11-06; the id stays "Blaze"):
```lua
{ id = "Blaze", name = "Admin Blue", color = { 18, 70, 220 }, accent = { 70, 225, 255 }, rarity = "Event", event = "Admin Abuse event" },
```
`ReplicatedStorage.Shared.ProgressConfig`, in `Rarity`, after `Career`:
```lua
Event = { color = { 60, 150, 255 }, refund = 20000, gradient = { { 18, 70, 220 }, { 70, 225, 255 }, { 30, 110, 255 } } },
```
`StarterPlayer.StarterPlayerScripts.UI.Garage`: the tag `elseif item.career then` -> `elseif item.career or item.event then`; in `describe`, `elseif item.event then item.event` before the career line; and before `if item.career then` in the action button, an `if item.event then` block: a locked EVENT button (hooks.lua has it word for word). **And (11-06) the event paint shows only to those who have it:** at the top of the loop over the catalog in `renderItems`, `if item.event and not isOwned(profile, cat, item) then continue end`.

`StarterPlayer.StarterPlayerScripts.UI.Hud`, two more for the run (2026-11-05, second pass): in `Hud:stepAir`, `local air = m > 1.001 and driving and not (pl and pl:GetAttribute("AdminRunHud") == true)`; at the top of `Hud:popup`, return when `AdminRunHud` is on and the popup carries a $ amount, an x amount or a multiplier (hooks.lua has both word for word).

Saved: `profile.adminRun = { id = <the run's id>, paid = <marks paid>, done = true once caught or finished }`, written by `Lib/AdminRun`; no DataService change (it keeps fields it doesn't know). The paint lands in `profile.owned.Paint.Blaze`.

Assets: `NC_TRC_Icon_RunCar` 129347045714000 (the bar's car, North & Co., `assets\icons\runcar_512.png`), in `Config.Run.CarIcon`; `NC_TRC_Icon_EventPaint` 122095376748430 (the blue paint's picture on the results screen, North & Co., `assets\icons\paint_admin_blue_512.png`), in `Config.Run.PaintImage`.

**More hooks (11-06, round 4; word for word in `tools\hooks.lua`, the entries appended at its end):** `ReplicatedStorage.Shared.Cinematic` `play`: the premiere drawn behind the black first (`IntroCast.settle`); `ServerScriptService.Services.ChaseService` `stock`: the run table's `RunGentle` turns on the first-ever-chase rules with its own `GentleGap`; `ServerScriptService.Services.PoliceService` (the gentle aim): `S.GentleGap or FC.KeepGap`. Both need the game's `ChaseConfig.FirstChase` code (in `src` since 11-06 ~08:00Z).

**Round 5 (11-06):** a Hud hook in the caught bar's update (`tools\hooks.lua`, mark "the caught bar goes below it, never behind it"): the cuffs bar goes under the run bar while the player attribute `AdminRunBottom` is set. Asset `NC_TRC_Icon_EventBucket` 114612721228949 (`Config.Run.PaintBucket`, `PaintImage`). A cash boost posts its own announcement from the server (`AdminAbuseService` `boostText`). The run is 10 minutes (`Config.Run.Total`, a mark a minute).

**The run's cops are the game's own (11-06):** this copy's 26 game scripts in `tools\main_sync.lua`'s LIST were copied from `Roadster Escape\src` at ~07:4xZ with the hooks above put back, so nothing of those scripts ports but the hooks. The run's first stage plays plain NORMAL (`Config.Run.Stages[1]`, `own = true`).

Nothing else. `Visuals`, `RoadsterGeometry`, `CarVisualController`, `CosmeticFxController` are read and called, not edited.

**What the new scripts read from the game, with no hook in it (check these names still exist before porting):** `UI/AdminAbusePanel`: `UI.hud.side`, `UI.scale` (admins only). The film: `DriverPose.measure`, `fitScale`, `rootIn`, `pose`, `ROOF_Y`, `CUSHION_Y`, `Visuals.createRoadster`, `setInteriorView`, `animate` (`setFlight` only if the next one is missing), `ExhaustFxController.display` (the garage turntable's FLY jets), the car's `RearPort1..4` parts, `VfxTextures`, `Config.findCosmetic`, `defaultItem`, `PoliceCar.create`, `DayNightConfig`, `WorldQuiet`. The run's music: SettingsController's `SoundService.RoadsterMusic` and `RoadsterRadio` groups (by name) and `workspace.Cars`.

## Intro cast (the premiere's people as R15 avatars, 2026-11-06)

Not part of the event: it changes the game's intro for good. It can go over with Admin Abuse or on its own, the user's call.
- **New:** `ReplicatedStorage.Shared.IntroCast`. It needs `ReplicatedStorage.Shared.AdminAbuse.CineRig` (the film's rig): moving the intro over without Admin Abuse means taking `CineRig` too (it requires nothing else). Without either module the intro plays exactly as before.
- **Hook in `StarterPlayer.StarterPlayerScripts.Controllers.MenuController`** (1, the last entry in `tools\hooks.lua`, mark `MenuController.introWarm = true`): at the end of `adoptProfile`, a first visit on the Intro arm calls `IntroCast.warm()` once the loading screen is done (`MenuReady`) while the title screen is up, so the cast downloads before PLAY. `hooks({ MenuController = true })` also applies Admin Abuse's own MenuController line (the `AdminCine` one): to move the intro alone, paste this entry by hand.
- **Hooks in `ReplicatedStorage.Shared.Cinematic`** (5, word for word in `tools\hooks.lua`, the five entries before the MenuController one; apply them alone with `hooks({ Cinematic = true })`): after `Cinematic.__index = Cinematic` the module is loaded if there; the first line of `prepare()` calls `IntroCast.warm()` once a premiere (`prepare` runs twice); before `self:_stageReset()` at the end of `prepare()` `IntroCast.attach(self.stage)` (once); the top of `_posePresenter` and the crowd loop of `_poseCrowd` send R15 people to `IntroCast.pose` / `face` / `guestFace`. The live `Cinematic.lua` matched the copy's byte for byte when hooked (`removed\pre_intro_cast\Cinematic.lua`).
- **Catalog items it uses (nothing uploaded; all Roblox's own, free, except the presenter's, which are the film's chief's):** in `IntroCast.Config`.
- **Numbers:** `Config.Guests` (PC 30, phone or tablet 20 (the user kept it), Low graphics 12), `Config.Wait` 3 s (from the build's start: the title screen on a first visit; a person counts once its content has downloaded, `PreloadAsync`), `Config.Map` (the presenter's hands), `Config.Elbow`, `PhoneElbow`, `Seed`.

## Config to fill in

- `Config.Voice1Id`, `Config.Voice2Id` (see below).
- `Config.Admins`: `[79943553]` (Cedar_RB) only. Add others by user id. **`Config.OpenToAll` and `Config.TestTools`: set both to nil in the live game's copy (they open the panel to everyone, and MY CASH, in [TEST] only; see "Done once" above).** **Everyone on this list gets Roblox's verified badge on their announcements: Cedar_RB holds the real one; an admin who doesn't shouldn't show it (`UI/AdminBanner`, `VERIFIED`).**
- `ProgressConfig.EventRsvp.id` is the panel's default event (already the ADMIN ABUSE event).
- `Config.Voices` rows 3-7 (11-06): other people's public Creator Store clips, which their owners or moderation could take down (then that line is silent, its subtitle still shows): "Oh no" 129017022022696 (Kat_WildClaw), "phew" 110193355920242 (santipansy), and the user's picks "bye" 109141386783978 (nylneraa), the laugh 154157543, "police, stop your car" 76369592350467, the officer's "Oh no, the boss is not going to like this..." 119001653758473. Copy them to a group item if that matters.
- `Config.CastBody`, `Config.CastLooks`: the film's chief, officers and stand-in friend, by catalog id, loaded at runtime through a HumanoidDescription (nothing uploaded or owned). Roblox's own: Robloxian 2.0 body parts, dynamic heads 85263717490387, 96229607001945, 108310669562716, 11308945948, hair 9243992729, 9243976603. **Community items, which their owners or moderation could take down (then that piece just doesn't show; the body's colours are still a dark suit):** shirts 18520922678, 7879918693, pants 6276658612, 480837364, cap 108976348042112. Copy them to a group item if that matters.
- `Config.Cine`: `Aspect`, `MinBar` (a bar's least share of the screen: the subtitle lives in the bottom one), `SubtitleShare`, `ArrestWait`, `ReadyLimit`, `LoadBy` (how long the black waits for the film's downloads, 20 s from the press), `Grace`, `LateWindow`, `HeroLights`. (No wait after PLAY since 11-05: `removed\pre_no_delay\` has the version with one.)

**The wheel and its crate and cash rewards were removed on the user's word (2026-11-04), so nothing of them ports.** Admin Abuse writes nothing to a player's saved profile.

## What the user must upload

Studio can't upload audio files; nothing here was uploaded. Two sounds, to the group that owns the live game (North & Co. 427251353):
- Line 1: `refernece\audio\1.mp3` recorded again (2.19 s, "Ugh! You still haven't got that car!?"), uploaded by the user as **93077849944457** -> `Config.Voice1Id` (in). The first take's upload, 127884610510150 ("ARH!" and an insult), got the user's account suspended for Harassment on 2026-11-05: **never use that id, never upload those words again.**
- Line 2: `refernece\audio\2.mp3` (4.44 s, "Call backup and get the CIA! You guys will get me that car!"), uploaded again as **129762351498917** -> `Config.Voice2Id` (in; the same file as the earlier 111173900108078).

Both are North & Co. uploads, so they play in the live game as they do here. If an id is 0, Roblox text-to-speech says that line instead.

Other people's public sounds the film uses (picked by the user, in `Config.CineSounds`; if one is taken down it just goes silent): `scream` 75049633628598, `pullOver` 1114347480, `woah` 89349263625057. The shots are cut to these exact files' word times: a new take needs `Config.Voices[i].lines` and `env` re-measured.

## Must be tested live (cannot be tested in place 0)

R. **RUN FOR REWARDS with a full server:** the cops are under `ChaseConfig.Chase.GlobalPoliceCap` (22), shared out evenly between everyone being chased (`fairShares`). In a full event server everybody is chased at once, so each player gets about one or two cops whatever the stage; the later stages still bring faster cops, flying ones, oncoming ones and roadblocks. Raising the cap costs server physics: the user's call. Also live: a mark's cash, crates and the paint landing in the saved profile, a rejoin mid-run keeping what was paid, two servers at once.

0. **The film's streets over a real network:** about 5,800 parts and 13,800 instances go to every player at once when a film or a countdown is ordered. In Studio they arrive at once, and that says nothing about a phone on a real server. A client waits `Config.FilmSet.WaitMax` (15 s) and then starts with what has come. **So start a COUNTDOWN before the film at the event: the streets are then already there when PLAY is pressed.** Read `[AdminCine] the film's streets:` in a client's console if a street looks empty.
1. **All servers:** `MessagingService` and `MemoryStore` have never run for this feature. `tools\sync_sim.lua` checks the rules on fake services (133 of 133, lost, late and repeated messages), so what's left to prove is Roblox's side. Two live servers, the admin on one, a friend on the other: a message reaches both, typed, once; PLAY starts the bars closing on both within about a second, each film whole; STOP ends both; a cash timer shows on both; a server opened after a cash timer started picks it up within about 6 s. Read a client's log for `[AdminAbuse] film skipped here:`, a server's for `[AdminAbuse] ... will retry`.
2. **Rig calls on a real client:** `CreateHumanoidModelFromDescription` (with the catalog ids above), `GetHumanoidDescriptionFromUserId`, `GetFriendsAsync`, `IsFriendsWith` worked from a Studio test client; check on a live client (if refused, the driver falls back to a copy of the character, the friend to a stock R15). Writing `FaceControls` properties from a LocalScript: the mouths and brows move in a Studio test, check them live.
3. **`SocialService` prompt** on an account that hasn't answered.
4. **Sound permissions** in the live universe: `Config.CineSounds`. New on 11-05: Pro Sound Effects, APM and Epic Score rows are Roblox's licensed library. **Bare uploads could be refused live: `step1` / `step2` 73316535929963, `heel` 90239756821422, `boots` 79094616383085 (not played any more: the shot of officers running out was cut) (no library footstep or running feet found), `cloth` 79022491459208.** If one is refused only that one sound goes quiet: every row is one line in `Config.CineSounds`. (11-06: all 99 of the port's sound ids fetched in [TEST]'s Studio, a North & Co. game: 99 Success; a live server is still the real test.)
5. A real phone: FPS through the film, Atmosphere and lights at low graphics, **and how long the black lasts between the screen going black and the picture opening** (2.4-3.4 s from the press on this PC).
6. **Round 15 (11-07):** the verified badge on a live server (Cedar_RB's message should show it; Studio tests now do too, through UserService); the films' kept pitch by ear (PitchShiftSoundEffect / AudioPitchShifter at 1 / 1.12 on the voices, the score, the fanfare and the crowd); two live servers: PLAY, STOP, then a server opened after it runs the hour; PLAY again right after the film on a server that heard the first late. `sync_sim` checks these rules on fake services (208 / 0).
