# Report W: the skydive's police-chase hole (2026-11-22)

Files only: nothing in Studio, nothing pushed, nothing under `src\` or in `CLAUDE.md` edited, no play test. Everything is
staged in `stage_skydive_chase\`; the check `checks\skydive_sim.lua` has a new section G.

## 1. What I traced: every way a chase can start (Heat 0 -> 1) for a player

`ChaseService:startChase` (`src\Server\Services\ChaseService.lua:474`) is the only place that takes `Heat` from 0 to a
chase (`st.heat = 1`, :551). The other writes, :1075 and :1100, only raise a chase that is already running, and so does
`escalate` (:569, which refuses `heat <= 0`). `PoliceService.lua:420` sets `Heat` on a police car model, not on a player.
So every road ends at `startChase`. Here is who calls it, and whether a diver can reach it today (a diver has no car: the
bail takes it; `CharacterService:bodyOf` then gives the root, so `startChase`'s `bodyOf` test passes mid-dive):

| road | where | reachable mid-dive today? |
|---|---|---|
| The POLICE picker | `Net.on("PoliceMode")` ChaseService:1205 -> `setMode` :835 (stores the mode) -> the loop's auto-start `tick` :1037-1043 -> `startChase` | **YES.** A press mid-dive is taken and the chase starts on the next look (the review's open issue 1). **Also yes, a second way:** a pick made up to 1.5 s before the bail (`setMode` caps the cooldown at now + 1.5, :902) leaves Heat 0 at the bail, `canBail` lets them go, and the chase starts in the air. |
| Hit-and-run | `WantedService.lua:146` (`escalate`, chase already running) / `:148` (`setMode` -> the same auto-start) | **Not by itself.** `onHit` needs `CharacterService:isDriving` and the player's own car (:101-104), and a diver has neither. A hit counted just before the bail can set the mode, and then it is the 1.5 s pick case above. |
| A chase quest | `MissionService.lua:1650` (`pcall(CS.startChase ...)`, `Rules.Chase.StartDelay` 0.6 s after ACCEPT; it retries for `Rules.Chase.Retry` 20 s, then fails the quest "police", :1654) | **Only in theory.** You accept at a person on the ground, and JETT is about 400 studs from the runway's end, so the 0.6 s window can't hold a bail. With the fix: refused while diving, and after 20 s the quest fails "police" (its own path for a chase that could not start). |
| Bank and store robberies | `BankHeistService.lua:164` -> `MissionService.startDirect` -> the same chase quest path | **No.** The getaway starts when the player carries the item out of the building on foot. |
| Admin Abuse's run | `Server\Lib\AdminRun.lua:200` (`pcall(C.startChase ...)` every look while `heat <= 0`) | **Yes** (an admin can start a run for someone who is diving). With the fix it is refused and retried every look, so it starts once the dive is over. |
| Admin Abuse's MONEY RUN event | `Server\Lib\AdminEvent.lua:618` (the same, every look) | **Yes** (an event that starts during a dive). Fixed the same way: it starts after the dive. |
| The tutorial's chase | the client sends `PoliceMode` (`TutorialController.lua:1068`); `TutorialService.lua:154` only reads it | **No.** `canBail` refuses during the tutorial. |
| `AdminAbuseService`, the other `AdminAbuse\*` scripts, races | no `startChase` call (grep of all `src\`); `raceHold` only turns the police off | n/a |

## 2. What changed (staged files; line numbers are in the staged file)

**`stage_skydive_chase\src\Server\Services\ChaseService.lua`** (52,378 -> 53,042 bytes; +7 lines, every one marked):
- **:478-480, `startChase`:** `if player:GetAttribute("Skydive") ~= nil then return false end`. This is the refusal at the
  source. It closes every road in the table, because all of them go through `startChase`, and it returns the same
  `false` that a cooldown or the cuffs return. Every caller already handles `false` by trying again on its next look, so a
  mode picked earlier, Admin Abuse's run or event, or a quest's chase all start once the dive is over.
  The sign: the player attribute `Skydive`. SkydiveService sets it at the bail ("Fall", then "Canopy") and clears it only
  when the dive is over: at the islet landing, at a drop, or at the end of the put-back ("Back" until the car is placed).
  Its lifetime is the same as `SkydiveService:isDiving` (dives or placing). **My choice:** the attribute rather than
  requiring SkydiveService from ChaseService. It is the same state, it costs one attribute read, and it adds no
  dependency between the two modules.
- **:842-845, `setMode`:** a POLICE pick other than NO POLICE, from the player (`not fromProfile`), while `Skydive` is set:
  the player gets `notice(player, "busy")` and the function returns. That is the same return and the same notice path as
  the picker's other refusals ("upgrade", "quest", "eventChase", "arrest"). The mode is not touched, so `PoliceMode`
  (written only by `writeAttrs`/`put`) reads back what it read before the press. The client picker is not optimistic: it
  highlights from the attribute (`Hud.lua:1320`), so nothing needs to be re-sent. **Notice row: the existing `busy` =
  "NOT RIGHT NOW"** (my choice; a row that fits, so `NoticeConfig` is unchanged). **My choices:** (a) NO POLICE is still
  taken mid-dive, because it starts nothing and clears a pick made just before the bail; (b) the check comes before the
  lock and quest checks, so a diver always hears "NOT RIGHT NOW"; (c) `fromProfile` calls (`setMode("None", true)` from
  DataService, MissionService and the safety net below) are never refused.

**`stage_skydive_chase\src\Server\Services\SkydiveService.lua`** (21,046 -> 22,800 bytes; +24 lines, all marked but one
blank):
- **:340-360, `endChaseFirst(player)`, the safety net.** If the diver has `Heat > 0` (the attribute, else
  `ChaseService:heatOf`), it calls **`ChaseService:setMode(player, "None", true)`**. This is an existing path, not a new
  rule: `MissionService.lua:1647` uses it ("a chase of their own ... it ends, no fine"). It goes to `endChase` (:796):
  `reset` drops the pot, no `addCash`, no `fine`, the police are released, the event is `ChaseOff`, there is a 2 s
  cooldown, and the mode becomes NO POLICE. The whole thing runs in a pcall with a `warn`. **Why this path and not the
  others:** `caught` pays the pot and fines. `safeEnd` and `backToNoPolice` are local and not reachable from outside.
  `Despawn` does not end a chase. A failed bank getaway or quest goes through this same `setMode("None", true)` or through
  a catch. Exported as `SkydiveService.endChaseFirst` for checks.
- **:375 (`landIslet`)**, just before the islet car is spawned, and **:407 (`putBack`'s `place`)**, just before the
  runway car is spawned: both call `endChaseFirst(player)`. After that, placing goes on exactly as today. If the end is
  refused (`endChase` refuses while an officer is already arresting, ChaseService:798), the player is still placed: the
  net never strands anyone (my choice).

Not changed: `NoticeConfig` (an existing row is used), the client (the picker already reads the attribute; it has a
client-side refusal only for the cuffs, so a grey-out is optional, and I left it out), every `SkydiveConfig` number,
saved fields, every remote's shape, and the dive's feel.

## 3. The review's open issue 5 (`Despawn` mid-dive): no change

There is no UI that sends `Despawn`. A grep of `src\` finds the string only in `NetDefs.lua:11` and its handler
`VehicleService.lua:1240`. The menu and the garage use `EnterGarage` / `Spawn` (`MenuController.lua:641` / `:696`).
`EnterGarage` needs a car on a garage pad, and a diver has no car. The on-foot button sends `DespawnCar`
(`OnFootController.lua:185` -> `CharacterService.lua:801`). That needs your car within reach (`despawnable`, :796-798),
and a diver has none. So only a hand-made remote call could send `Despawn` mid-dive. Its effect then is the review's
`away` flag, and the islet landing spawns a car anyway. As the contract says, I changed nothing for it.

## 4. The check: `checks\skydive_sim.lua`

Additions only: sections A-F are unchanged, apart from the changed lines all marked `SKYDIVE chase-hole 2026-11-22`.
- New switch `host.fix` + `host.src` (both or neither; written into the header's Studio call). With them:
  - SkydiveService is loaded from `stage_skydive_chase\`, so A-F also run on the fixed service.
  - Section G loads **the staged ChaseService** for real, with today's `src\Shared` ChaseConfig / Config / DriveConfig /
    SafeZone (`loadSrc`, a second fake Shared folder) and its own Heartbeat (`Wd.chaseTick`).
  - Offline, `host.types` passes Roblox datatypes those modules use (Vector2, ColorSequence). Lune's `luau.load` does not
    follow an environment's `__index` to a custom table.
- Without the switch: exactly contract V's run, with G skipped and a note saying so.
- Fakes added (none is called by SkydiveService, so A-F are not affected): `DS:addCash` / `DS:fine` recorders,
  `CS:bodyOf` / `rideOf`, `AS:airGap` / `begin`, a `PoliceService` with no cop ever near, and `Lib.Notices` reachable by
  indexing (ChaseService's `notice` indexes it).
- **G cases (21):**
  - **Non-diver:** a non-diver's pick is taken at once and the chase is on at the next look, with no notice; NO POLICE
    ends it with no pay and no fine.
  - **Mid-dive:** POLICE pressed mid-fall, mid-glide and in the put-back's fade is refused ("busy"), the mode reads back
    as before, and Heat stays 0 over 2 s of looks. `startChase` called directly mid-dive (the quest / Admin Abuse road)
    is refused. NO POLICE mid-dive is still taken. The put-back itself is as today.
  - **Pick just before the bail:** no chase in the air, and the chase starts right after the dive.
  - **After each end:** a chase is possible again right after the sea, the islet and the stuck ends.
  - **In a chase:** a bail is still refused ("chase"), and nothing changes.
  - **Safety net:** Heat forced > 0 mid-dive (the refusal sidestepped, $150 in the pot). For the sea and for the islet:
    ended with no pay ($0 paid, cash unchanged), no fine, no Busted and one ChaseOff, and placed as today.
  - **Chase module throwing:** with no chase, the put-back happens as today and `setMode` is never called. With Heat
    forced to 3, the put-back still happens and the islet landing still puts the car on the islet.

## 5. Counts I actually got (offline, Lune 0.10.5, this PC, 2026-11-22 ~21:1xZ)

| run | result |
|---|---|
| contract V's way (no switch: `stage_skydive\` only) | **102 passed, 0 failed** (G skipped) |
| with the switch (staged SkydiveService + ChaseService) | **123 passed, 0 failed** (A-F 102 + G 21) |
| G against the UNFIXED pair (`stage_skydive_chase\pre\` as `fix`) | 113 passed, **10 failed**: every refusal and net case fails as it should. The 11 that pass there hold before the fix too: the non-diver's two, the two "placed as today" checks, the islet / stuck ends and their chase-again cases, bail in a chase, the no-chase throwing case, the islet with a throwing module. |
| compile (`luau.compile` in a pcall) | ChaseService, SkydiveService, `push_rows.lua`, `checks\skydive_sim.lua`: 4 / 4 ok |
| `push_rows.lua` | loads; 2 rows; every `file` and `pre` exists |

Harness (scratch, a cleanup can clear it):
`C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\18d21277-e879-46bb-a3e8-6c2c4369aa42\scratchpad\w\`:
- `host.luau`, `runsim.luau` (arg `base` = no switch), `runsim_pre.luau`, `compile.luau`
- outputs `sim_base.txt` / `sim_fix.txt` / `sim_pre.txt`

The sim also runs in Studio by its header (edit mode, any idle Studio). I did not run it there.

## 6. The pre copies (byte for byte = `src\` at the end of this job)

| file | `src\` = `pre\` | staged |
|---|---|---|
| `Server\Services\ChaseService.lua` | 52,378 bytes (sha1 b5877f98...) | 53,042 |
| `Server\Services\SkydiveService.lua` | 21,046 bytes (sha1 f10e8ef2...) | 22,800 |

Both are LF, and `src\` did not move while I worked (checked again at the end). `src\SkydiveService.lua` equals
`stage_skydive\src\`, so contract V's push is what this builds on.

## 7. What I chose not to do, and why
- **No client change.** The server refuses, and the picker reads the attribute. The only client-side refusal the picker
  has is for the cuffs; a grey-out for divers would be optional, so I left it out.
- **No new NoticeConfig row.** `busy` fits.
- **NO POLICE is not refused mid-dive** (it starts nothing).
- **Issue 5 left as it is** (section 3).
- **The safety net does not leave the player unplaced** when ChaseService refuses to end the chase (an arrest under
  way). Stranding is worse, and an arrest can't begin while they are in the air in practice.
- **A chase quest's chase that falls due mid-dive** is refused, and after 20 s the quest fails "police" (its own path). It
  can't really happen (the 0.6 s window, the distance from JETT), so I left it.

## APPLY
1. Under `build\PORT_LOCK.txt`, with the relay on 58761 serving the project root, in Studio edit mode: the call in the
   header of `stage_skydive_chase\push_rows.lua`, first `args.dry = true`, then `false`. It is one push of both scripts.
   Studio must equal `pre\` (today's `src\`, which includes contract V's push).
2. Copy the two staged files into `src\Server\Services\`, then `pack.py`.
3. Checks after it: `checks\skydive_sim.lua` with the switch (expect 123 / 0) and without it (102 / 0). `verify_all`.
   Then, as for V, `31_skyshop.lua` "check" and `66b_quests_skydive.lua` "check" if anything else moved.
4. Undo: push `stage_skydive_chase\pre\src\` back over both.
