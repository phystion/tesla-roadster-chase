# Cops reward timer: moving it into the main game

**The codes + crews section below was ported into the main place on 2026-11-06 ~16:3xZ** (the user: "port changes to live game Tesla Roadster Chase. do not port the police changes as we mentioned"). It went in with `port\merge.py` + `port\push_main.lua`; NOTES.md has the details. **The police chase change is never to be ported** (the user, 2026-11-06 ~12:5xZ: "what i mean by that is we wont port this police chase change into actual game"): every section below about the escape timers, the escape bar, the chase panel and the escape times is a record only. The main game's `src` keeps changing (another session tuned ChaseConfig twice while this was built), so **merge the hunks below into main's current files; never copy whole files over**. Every change is an addition except two header comments.

## New file
- `StarterPlayer/StarterPlayerScripts/UI/EscapeBar` = `src\StarterPlayer\StarterPlayerScripts\UI\EscapeBar.lua` (main: `src\Client\UI\EscapeBar.lua`).

## ChaseConfig (`src\Shared\ChaseConfig.lua`)
1. Header, the "A chase ends when ..." sentence (was "There is no escaping: ...").
2. After the `ChaseConfig.Difficulty = { ... }` table, before `-- d with the quicker arrest of Difficulty.Weak`: the whole `-- Escape timers, the "cops reward timer"` comment, `ChaseConfig.Escape`, and `ChaseConfig.escapeMarks`.

## ChaseService (`src\Server\Services\ChaseService.lua`)
1. Header comment: the "A chase runs until ..." sentence, `escape` in the API list, the Escape attributes and events, the "Escape timers" paragraph.
2. `type State`: `escRun`, `escStage`, `escMarks`, `escPaused`; `stateOf` sets them (0, 0, nil, false).
3. `writeAttrs`: the three `put`s for `EscapeTime`, `EscapeStage`, `EscapePaused` at its end.
4. `startChase`: the four `st.esc*` lines after `st.held = false` (no marks while `TutorialActive`).
5. `reset`: the four `st.esc*` lines.
6. After `ChaseService:caught`: `ChaseService:escape` and `local function passEscape`.
7. `tick`: the earnings `if` becomes `local pressed = ...` / `if pressed then`, followed by the escape-timer block (`local marks = st.escMarks ...`, ends with `continue -- escaped`).

## Hud (`src\Client\UI\Hud.lua`)
1. Header: the "A chase ends when ..." lines.
2. `Hud.new`, just before `ui:_anim("hud", ...)`: the EscapeBar block (`script.Parent:FindFirstChild("EscapeBar")`, `self.escapeBar`).
3. `Hud:step`, just before its final `return true`: the `self.escapeBar` step in a pcall.
4. `Hud:event`: the `elseif kind == "Escape" or kind == "Escaped"` branch before `ChaseOff`.
5. `Hud:destroy`: the `self.escapeBar` destroy before `self.root:Destroy()`.

## After merging
- Run `tools\escape_sim.lua` with its `HERE` pointed at main's files (it loads ChaseConfig, ChaseService and EscapeBar from disk), then main's `police_sim.lua` (the pot and the cops must come out as before: nothing of theirs changed).
- Update CLAUDE.md (main) with what moved and the numbers table from NOTES.md.

## If Admin Abuse is merged too
Its run (`Lib/AdminRun`) starts chases and has "no fine and no chase pot during the run", plus its own bar in the same place. Decide with the user; the plain fit: no escape timer in a run chase (`st.escMarks = nil` when the run is on, like the tutorial line in `startChase`) and EscapeBar hidden while `AdminRunHud`.

## Escape clock counting up, EXTREME / INSANE 15 min, the chase panel = the pot, CODES' dots, the amounts' size cap (2026-11-06 ~12:3xZ)
Same rule: merge into main's current files. `removed\pushed_esc2\` holds each script before (ChaseConfig, ChaseService, EscapeBar, Hud, ShopIcons), `removed\pushed_esc3\EscapeBar.lua` the EscapeBar in between.
- **ChaseConfig:** the `Escape` rows Extreme / Insane (Total 900, the new Rewards) and the comment block above them.
- **ChaseService:** the header's escape lines (15 / 15, TestEscapeSpeed), `local ESCAPE_TEST = RunService:IsStudio()` after the RunService line, the `st.escRun +=` line in the tick (two lines).
- **EscapeBar:** the header's ESCAPE bullet; the clock line in `step` (`clockText(math.min(self.t, u.total))`); the amounts' UITextSizeConstraint in `build` (`k` = the HUD's scale when over 1).
- **Hud:** the header's chase panel lines; `buildLeft` (no stars row, no fine row, the earned row at LayoutOrder 1, `chaseBox` from the row); `step` (the panel block, the text block); the HeatUp `else` branch gone.
- **ShopIcons:** `DRAW.codes`.
- **After merging:** escape_sim + hud_sim with their `HERE` pointed at main.

## Escape times 5 / 10 / 25 / 45 min + the chase HUD on every device (2026-11-06 ~11:2xZ)
Same rule: merge into main's current files. `removed\pushed_esc1\` holds each of the four scripts as it was before.
- **ChaseConfig:** the escape comment block, `ChaseConfig.EscapeSplit`, the `ChaseConfig.Escape` rows (`Total` + `Rewards`; `Last` gone) and `escapeMarks` (marks from `Total` x the split, no longer the cops' `Levels`).
- **ChaseService:** the "Escape timers" paragraph of the header comment only (the code reads the marks).
- **EscapeBar:** the whole file (new in main anyway): `sizes`, `closest`, `spot`, `clearUnder` (replaces `setShift`), `place`, the folded check in `step`, the Roadster never past the bar's left edge (`CAR_NOSE`, `carMin`), the amounts fitting their room.
- **Hud:** `POP_HALF` after `MAX_STARS`; in `buildLeft` the `clockW` / `starGap` / `self.chaseBox` lines after `panel.Visible = false`; after `self.topRight = tr` the `self.topRowW` line; `BAND_GAP`, `Hud:bandSpan`, `Hud:chaseRect`, `Hud:clearOfChase`; in `buildCentre` the caught bar at `caughtX` and the popups at `popsY` / `popsX`; the header's chase lines.
- **After merging:** `tools\hud_sim.lua` and `tools\escape_sim.lua` with their `HERE` pointed at main's files (hud_sim also uses Studio's own UIKit / TouchControls / ShopIcons: run it in main's Studio).

## Codes + crews + the CREW / REWARD column (2026-11-06 ~02:3xZ)
Same rule: merge into main's current files, never copy whole ones. `removed\pre_crew\` holds what each changed script was before.
- **New files** (main path in brackets): `Shared/CrewConfig` (src\Shared), `Shared/CodeConfig` (src\Shared), `Lib/CrewStore` (src\Server\Lib), `Lib/RewardCodes` (src\Server\Lib: the real codes go in here), `Services/CrewService` (src\Server\Services), `Services/CodeService` (src\Server\Services), `UI/TextField`, `UI/CrewPanel` (src\Client\UI; the JOIN / CREATE version, round 3 of 11-06 ~08:4xZ; earlier ones in `removed\pushed_crew_v1\` and `removed\pushed_crew_v2\`), `Controllers/CrewNametagController` (src\Client\Controllers: the names over crew members' characters, [TAG] in blue brackets). Add each to main's manifest (`build\tools\pack.py`).
- **NetDefs:** the six Functions rows `CrewCreate`, `CrewJoin`, `CrewLeave`, `CrewInfo`, `CrewTop`, `RedeemCode`.
- **CarVisualController:** the nameplate's crew tag in blue brackets (RichText, `layoutPlate(..., plain)`), on top of the earlier `CrewTag` hunk.
- **SettingsPanel (CODES):** the community line is plain words with Roblox's own Discord icon (no button, no GroupService).
- **DataService:** the FIELD_OWNERS row `crew = "CrewService", codes = "CodeService"`.
- **PanelHost:** `Crew = "CrewPanel"` in MODULE, and its API comment line.
- **CarVisualController:** `refreshName`'s "[TAG] " before the name (from the owner's `CrewTag`) and its CrewTag change connection.
- **ShopIcons:** DRAW.crew and DRAW.codes (and DRAW.races if the races copy comes too).
- **SettingsPanel:** the CODES header lines, the requires (Net, CodeConfig, TextField, GroupService), the emblem / CODE_WHY block, `y = self:renderCodes(...)` in `render`, and the three new methods (`renderCodes`, `showAnswer`, `redeem`).
- **ProgressConfig:** the `Icons.crew` line and its comment (see After merging).
- **Hud + DailyButton: the second column comes from the races copy** (`[UPDATE TREES\races\`), where it is CREW / RACES / REWARD. Port it from there once, with RACES, and keep CREW wired to PanelHost "Crew" as here. This copy's Hud = main's Hud + the escape hooks + that column without RACES (its comments say so).
- **After merging:** run `tools\crew_sim.lua` with its `HERE` pointed at main's files; the store names stay `RoadsterCrews_v1` / `RoadsterCrewChase_v1` (never rename); the CREW icon: this copy and the races copy both wear NC_TRC_Icon_Crew 105899331059417 (`assets\icons\crew.png`; the user, 11-06: "Yes, use brushed"), one `ProgressConfig.Icons.crew` line; the glossy NC_TRC_Icon_CrewGlossy 122177251911334 (`crew-v2.png`) is uploaded but unused.
