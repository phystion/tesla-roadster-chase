# Review of contract V (the parachute and the skydive), 2026-11-22

## VERDICT: SAFE TO PUSH (with this review's fixes, already written into the staged files)
Nothing found that breaks a player who never dives, the save, or server authority. Eight small fixes were made (below,
each marked `-- SKYDIVE review`); the open issues are design choices or edge cases for the planning session, none a
blocker. All 17 Luau files compile; the author's offline checks pass again on the fixed files (sim 102 / 0 with one new
case, MissionService on fakes 16 / 0, `66b` dry / apply / check / undo 23 / 23 / 22 / byte-exact). How to push:
`stage_skydive\APPLY.md`; the push tool's argument table: `stage_skydive\push_rows.lua`; the "before" set:
`stage_skydive\pre\src\`.

## 1. MERGE CHECK (staged vs today's src\)
`src\` has not moved since the author copied it: every base size equals today's file, and `diff` shows only marked hunks
(`SKYDIVE 2026-11-22`, plus this review's one `SKYDIVE review` edit inside the author's CharacterService hunk). No re-merge
was needed. Lines are counted on the final staged file against today's `src\`.

| file | based on (report) | today's src\ | staged now | lines + / - | re-merged |
|---|---|---|---|---|---|
| Shared\NetDefs | 12,955 | 12,955 | 13,610 | +7 / -0 | no |
| Shared\NoticeConfig | 5,889 | 5,889 | 6,057 | +2 / -0 | no |
| Server\Services\DataService | 35,602 | 35,602 | 35,736 | +1 / -0 | no |
| Server\Services\CharacterService | 31,867 | 31,867 | 33,246 (was 33,051) | +31 / -3 | no (review fix inside) |
| Server\Services\MissionService | 84,831 | 84,831 | 91,840 | +179 / -12 | no |
| Client\Controllers\OnFootController | 10,965 | 10,965 | 11,480 | +7 / -0 | no |
| Client\Controllers\TalkController | 73,655 | 73,655 | 74,380 | +9 / -4 | no |
| Client\UI\TalkPanel | 82,730 | 82,730 | 83,159 | +7 / -0 | no |
| Client\UI\Notice | 9,056 | 9,056 | 9,171 | +2 / -1 | no |

(Raw bytes on disk; four of the files are CRLF, consistently, in both src\ and staged.) Missions Config / Places / Cast
(written by `66b` in Studio) are also unchanged since: 76,157 / 56,412 / 25,033. The 9 bases are copied byte for byte into
`stage_skydive\pre\src\`.

## 2. FIXES MADE (file, line in the staged file, what, why)
1. **CharacterService.lua 583-588**: `SD:canBail(...)` in `onExit` is now called through `pcall`. Why: it ran unprotected
   on EVERY driver's EXIT; any error in it (a profile read, a service missing) would have made the Net handler error and
   taken the exit away from every player in every car.
2. **SkydiveService.lua 226-233** (`canBail`): the jump-zone test now comes before the parachute test. Why: `owns()` makes
   `profile.skydive` when it is missing, so before this every EXIT anywhere wrote a default skydive record into the
   profile of every player who ever got out of a car. Now a profile is only touched by an EXIT inside the jump zone (or a
   talk with JETT). Every refusal reason in the sim is unchanged.
3. **SkydiveService.lua 464-471** (`judge`): a diver who has a car again or a `RaceState` (a scheduled race took them to
   its grid, an admin move) has the dive dropped quietly. Why: `RaceSchedule.busy` lets an on-foot diver be taken into a
   scheduled race (no Heat, no MissionId on a fun dive, a root, no car is not "nobody"); the judge then saw a teleport out
   of the area and put them back: a car spawned on the runway and the racer seated in it, out of the race. A new sim case
   checks it (no put-back car, no seat, no fade).
4. **SkydiveController.lua 254-258** (`stepRig`): seated again = the rig goes at once. Why: the rig's LinearVelocity
   (MaxForce infinite) on a root welded into a car would drag that car until the next server word.
5. **SkydiveController.lua 128-133** (`teardown`): no `ChangeState(GettingUp)` while seated. Why: it would stand the
   character out of the seat it was just put in (same case as 3 / 4).
6. **SkydiveController.lua 154-157** (`begin`): the wait loop also waits for the `Skydive` attribute. Why: the remote
   "start" can arrive a frame before the attribute replicates; the old code then returned at once and the dive never
   flew on this client (no rig, no canopy: the character just dropped under gravity until the server put it back).
7. **SkydiveController.lua 240-243**: the touch-down ray has `RespectCanCollide = true`. Why: the server's judge already
   respects CanCollide; a queryable non-solid part under the feet (a zone, a marker, a non-solid prop with CanQuery on)
   ended the client's rig in mid-air, the server found nothing under it and put the diver back as "stuck" a second later.
8. **SkydiveController.lua 426-429** (`poseAll`) and **SkydiveHud.lua 31-45**: per-frame cost when nobody dives. `poseAll`
   now stops at one attribute read per player (it did a `FindFirstChild("HumanoidRootPart")` per player per frame); the
   HUD finds the controller module once (it did two `FindFirstChild` + a `pcall(require)` every RenderStepped).
Also: `checks\skydive_sim.lua` 1168-1178: the new case for fix 3.

## 3. OPEN ISSUES (not changed; ranked by harm)
1. **A chase started DURING a dive is not refused** (the POLICE picker; the author noted it). The put-back then moves a
   chased player from the sea to the runway's head, 420 up (a free teleport away from the cops), and the islet landing
   puts the car down on the islet. Smallest fix: `ChaseService` refuses `PoliceMode` while the player attribute
   `Skydive` is set, or `SkydiveService.putBack` drops instead of placing when `Heat > 0`. A design call: not changed.
2. **The islet landing is accepted on an implausible sample.** A cheating client that has flown 6 rings plausibly can
   teleport onto the islet: one strike, then "islet" in the same judge pass (quest cleared, $9,000 / $2,250). It saves only
   the descent; the rings cannot be faked. Tightening it (no landing on a strike sample) only delays it one sample, since
   the next sample is still on the islet; a real fix would compare the landing with the predicted glide. Listed.
3. **The touch JUMP button under PlatformStand** (the author's risk): if Roblox hides it, phone players can't open the
   canopy themselves; it still opens by itself at y 90. Only a phone test shows it.
4. **Other divers under the feet**: the client's touch-down ray does not exclude other players' characters; two divers
   stacked within ~4 studs end the upper one's rig and the server puts them back ("stuck") a second later. Rare.
5. **`Despawn` (menu / garage) during a dive** is not refused by VehicleService (only Heat is checked): `away` is set,
   then the islet landing spawns a car anyway. Whether any UI can send it mid-dive was not traced.
6. **`owns()` still makes `profile.skydive`** for anyone who talks to JETT (defaults; older servers keep the unknown
   field). Harmless; noted because it is a save write for a non-buyer.
7. **Lag**: three bad samples in a row (0.3 s at 10 Hz) put a diver back; a long hitch on a bad connection can do it.
8. **`build\tools\mission_sim.lua` has never seen kind "skydive"** (the author's note); run it after 66b's apply and add
   a line if it complains.
9. **Inside the quest, MissionController sounds a ring for a car FLYing through one** (it predicts for any body; nothing is
   counted). Cosmetic.
10. Looks only (play test): the R15 pose angles are guesses, R6 gets the canopy but no pose.

## Checked and fine (the brief's list)
- Runtime: every API used exists with the argument order used (Net.on / fire / send / listen, DataService get / spendCash /
  addSanitizer(fn, owner), CharacterService isDriving / unseat(player, at, noPlace) / seat / root / placeBeside,
  VehicleService spawn(player, ground) / despawn / getCar, ChaseService:isChased, ArrestService:isArresting, MissionHud's
  "fall" fade, Notice.show, UIKit.chevron "down" / crownIcon / commas / stroke / pad / list, UISounds.play,
  RingStreak.pass, MapIcons `m_cloudring`, the Notice keys talkAgain / closer / busy / cash / buyFirst / skyOpen). Both
  Bootstraps load every module in Services / Controllers / UI, so the five new scripts start.
- Players who never dive: EXIT = one pcall'd `canBail` that returns at the zone test; the talk card for every other
  person gets `price = nil` (no new row); the six mission kinds get the same "start" payload (`startPayload` builds the
  same fields; `pingAt` falls back exactly as before); DataService gains one FIELD_OWNERS row; Notice changes only for
  icon "none"; OnFootController changes only while the attribute is set.
- Authority: the parachute only through MissionAccept of the sale id after the server's own talk set `st.offer`
  (range-checked again, cash checked, flag set and taken back if the spend fails); quest credit only from SkydiveService
  (server); rings only on plausible segments; the car placed only at the two fixed spots; no bail in a chase (Heat or
  ChaseService), a race or its lobby, the tutorial, cuffed or an arrest under way, with a passenger, or by a passenger.
- Save: a profile without the field gets defaults (sanitizer); garbage / NaN / negatives dropped; an older server keeps
  the field as stored (unknown field); the owner row keeps it if SkydiveService fails to load.
- Leaks: dives / placing cleared on leave, death (CharacterRemoving), every end; the controller's rig on CharacterRemoving
  and on the attribute; looks on PlayerRemoving / character change; all connections are one-per-module or per player.
- Standing rules: no camera code (Roblox's own camera); only JETT talks, no player lines; no new button (one readout pill,
  a Notice hint); no "coming soon"; no "Tesla" in any line; the quest is arc-less (THE BOSS not held back).

## What I could not check
- Anything in Studio (no MCP by brief): `31_skyshop.lua` has never run anywhere (no fake Studio for it); `66b` only on the
  author's fake Studio; the push itself; `verify_all`.
- Runtime engine behaviour: the order the "start" remote and the attribute arrive in, the touch JUMP button, LinearVelocity
  / AlignOrientation on a PlatformStand R15, `.Transform` in PreSimulation over the Animator, the feel, phones' cost with
  several divers.
- Whether the "nothing solid within 120 of a ring" check passes in the place as built (the sim checks planned surfaces).

## The offline runs (this review)
- Compile: Lune 0.10.5 `luau.compile`, 17 files, 0 failed (harness `compile.luau`).
- Harness still present: `C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\a97a133f-102d-4c53-ae8f-953c4e45b1e8\scratchpad\sky\`
  (`runsim.luau`, `runm.luau`, `runb.luau`, `host.luau`, `compile.luau`; also `review_sums.py`, `rows_check.luau` of this
  review). A scratch folder: a reboot or a cleanup can clear it.
  - `runsim.luau`: `skydive_sim: 102 passed, 0 failed` (101 before + the new race case).
  - `runm.luau` (the staged MissionService on fakes): 16 passed, 0 failed.
  - `runb.luau` (66b on a fake Studio with today's Missions scripts): dry 23 / 0, apply 23 / 0, check 22 / 0, undo gives
    the three scripts back byte for byte; JETT at (2033.0, 420.60, 4690.0), the road 8 ahead.
- `push_rows.lua` loads, 14 rows, every `file` and `pre` exists on disk.
