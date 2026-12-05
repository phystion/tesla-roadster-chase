# Races port -> crews / codes port: hand-off (races session, 2026-11-06)

The races port into main is in: main's src, build/manifest.json (220 entries) and the main Studio match (verify 220 / 220,
0 strays, 220 compile). Backups of main's files from just before it: `backups\2026-11-06-races-port\pre\`.

What it changed in the files your port merges into, beyond `[UPDATE TREES\races\PORT.md`'s per-part notes:
- **Hud** (`src\Client\UI\Hud.lua`): the races copy's second column, exactly as in the races copy: CREW / RACES / REWARD
  beside SHOP / QUESTS / SETTINGS (`buildMeta` one cell builder, `self.side` = Col1 + Col2, `layoutSide`, `col2Shown`,
  `sideWidth`, `flowSide`, `stepCol2`, `cellDot`; `getElement` crew / races / reward; `PanelHost.adopt` extra gets
  { Crew, Races, Reward } first), plus the race winnings hold (`cashHold`, `Hud:cashTarget` / `holdCash` / `heldCash` /
  `releaseCash`). Merged on top of Admin Abuse's and heist's Hud hooks (both kept as they were).
- **What CREW does when pressed: nothing.** It is the races copy's CREW cell, left as it was (your plan: wire it to
  PanelHost "Crew" / your CrewPanel). REWARD opens the daily reward for everyone; RACES opens PanelHost "Races".
- **UI/DailyButton** retired (Start no-op, `state()` = { mounted = false }).
- **PanelHost**: `MODULE` gets `Races = "RacesPanel"` (+ its comment line). Nothing else.
- **ShopIcons**: DRAW.races, DRAW.crew (fallbacks under the Astra art), DRAW.raceLights, DRAW.raceInvite.
- **SettingsPanel**: WORD races = "RACE NOTIFICATION", raceInvites = "RACE INVITES"; row labels TextWrapped + TextScaled
  under a UITextSizeConstraint (max = the old size, min 60 %).
- **ProgressConfig**: Icons.races 84576933182569, Icons.crew 105899331059417, Icons.invite 136334399732753; Settings rows
  `races`, `raceInvites` (toggles, default on, icons raceLights / raceInvite); SettingOrder: "races", "raceInvites" after
  "hideHud", before "vibration".
- **NetDefs**: ToServer RaceCreate, RaceInvite, RaceReply, RaceStart, RaceLeave, RaceJoin, RaceSkip, RaceRespawn (after
  Admin Abuse's AdminCine); ToClient "Race" (after "AdminAbuse"); Functions RaceBoard.
- **DataService** FIELD_OWNERS: `raceBest = "RaceService"`, `raceFarm = "RaceService"` (after heist's `missions`).
- **CarVisualController**: race ghosts (GHOST_T 0.6, `ghostOne` / `setGhost`, `meGhost` in `update`); the nameplate is
  hidden on a ghost (`and not rec.ghost` on the nameplate line); `ghostState()` / `debugGhost`. Your "[TAG] " goes on the
  same nameplate.
- **New rules races x heist** (heist files): MissionService.talkCheck refuses "busy" and TalkController hides TALK while
  RaceState is set; RaceSchedule.busy answers "quest" while MissionId is set.
- **build\tools\pack.py** MAP: + Shared/Race, Shared/Race/TrackKit, Shared/Race/Tracks (after heist's Shared/Missions).
- Map: the stunt spots pass ran in main (`build\map\stuntspots.lua`): building A out, two viaduct bents and the yard pole moved.
- After the races port, under its lock: the heist session moved BIG RAY (Places spot_yard) to (-488, 0.36, -936) and his
  workbench behind him, out of the z -900 lane into the yard loop; main = disk 220 / 220 after it. All 7 ground routes
  pass `[UPDATE TREES\races\tools\city_validate.lua` in main; `heist_overlap.lua`: all 15 tracks clear of heist's parts.
