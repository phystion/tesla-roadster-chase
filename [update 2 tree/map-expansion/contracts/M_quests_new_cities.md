# Contract M: QUESTS FOR THE NEW CITIES (Jackpot City and Coral Key first)

You write ONE Roblox Studio builder (Luau) that adds quests to the game's existing quest system, plus a report. You do
NOT run anything in Studio: the planning session reads every line, runs it and fixes what running shows. Files only.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase").
Work folder: `[update 2 tree\map-expansion\`.

## What the user asked (many times, 2026-11-21; word for word)
"make sure to add the quests, and banks/stores in each city ive said it many times"; "are you adding the quests, and
everything else we needed too for each city?". Banks and stores are another session's (do not touch
`Shared/BankHeist`, `BankHeistService`, `BankHeistController`, the `bankjob` row). **This contract is the quests.**

## Read first
- `HANDOVER.md` (rules; never read the root's `CLAUDE.md` whole: 1.7 MB; grep it for "Missions" if you need history).
- The quest system: `src\Shared\Missions\Config.lua`, `Places.lua`, `Cast.lua`, `Rules.lua`, `ChaseRules.lua`,
  `TaskTrails.lua`, `Reveal.lua`; `src\Server\Services\MissionService.lua`; `src\Client\Controllers\MissionController.lua`
  and the UI it drives; `[UPDATE TREES\heist\DESIGN.md` and `PORT.md` (the design: people who give quests, quest
  kinds, the talk card, pings, checkpoint pads).
- **How a city's quests were added before, your model: `[update 2 tree\city2\65_quests.lua` and `66_codequests.lua`**
  (Halo City's: people PIPER, ARIA, ZED; data quests written into marked blocks `CITY2 QUESTS` of Config / Places /
  Cast by a builder that edits the scripts IN STUDIO; its "dry" / "apply" / "undo"; its own checks). NEVER re-run or
  edit those two files (they hold old reward numbers). Note what `MissionService` and `mission_sim` expect of a row.
- `build\tools\mission_sim.lua` (the rules run on a fake world: say how the planning session runs it on your rows).
- The new cities as built: `layouts\main.lua` (Jackpot City: the Strip x 400 from z -4,200 to -7,400, back streets
  x -300 and 1,300, six cross streets, district "Jackpot"; the Mesa Road in from the east on z -5,480, the North
  Spur at x -700) and `layouts\south.lua` (Coral Key: its ring road and grid, district "CoralKey"; NOTE: the island
  is going to be moved by about (-800, -1800) later, so every Coral Key place must come from ONE offset table at the
  top of your file that the planning session can change in one line); `57_fill.lua` (how their buildings stand: the
  roofs are solid and climbable; `Map.MXBuildings.FillJ` / `FillC`, each model has attributes `C2Rect` and `Height`:
  your builder may read them in Studio at "apply" time to stand a person on a real sidewalk or a token on a real
  roof); `61_stuntbays.lua` and `63_stops.lua` (stunt bays and roadside stops on the highways: quests may use them).

## What to build: `66_quests_mx.lua` (modes "dry" | "apply" | "undo"; edits the three Missions scripts in Studio
inside its own marked blocks `MX QUESTS BEGIN / END`, as City 2's builder does; everything it adds comes out again)
- **Jackpot City: 4 quests and 2 people. Coral Key: 4 quests and 2 people.** New people with their own names and
  looks (Cast rows as the existing ones; only Roblox-made catalog items, as the existing cast), standing OUTSIDE on a
  sidewalk beside a street (people are talked to from the car; nobody indoors), never on a road.
- Use the quest KINDS the system already has (read Config for the full list: token runs, reach / delivery, timed
  runs, chase quests with `ChaseRules`, rooftop / air courses with checkpoint pads). No new quest engine. Each city's
  four must differ in kind, and each must use what is special there: Jackpot = the long Strip, the neon roofs (a roof
  run over its solid roofs: every hop proven for a stock car by the game's own reach rules: find them:
  `world_reach` in the heist tools), the desert round it, the stunt bays on the Mesa Road; Coral Key = the ring
  road lap, the two sea bridges, the beach blocks. Not 1:1 with any existing quest: same systems, new content.
- Rewards on today's scale: the user tripled story quests on 2026-11-21 ($1,800 .. $9,000 in the old city; Halo
  City's eight total $49,500): a new city's four total $18,000 .. $26,000, the hardest the most. Repeats follow
  `Config.Repeat` as every quest does. Quest cash is not multiplied by passes: say what an hour of repeating all
  eight pays at most, against the game's other income (grep `ProgressConfig` / the PUBLISH STATE notes for rates).
- People talk, the player has no lines (the game's rule). Short lines, in the tone of the existing ones. No real
  brand or casino names. "Jump" not "XP" does not apply here; do not invent new HUD.
- The maps mark people automatically (`UI/MinimapPOI.Marks.people`): check nothing else is needed.
- Order: where the new quests sit in `Config.Order` / the story arcs so they unlock sensibly for a new player and
  for one who has finished everything (read how Halo City's were added).

## Checks you write
A check mode or a second small file the planning session runs in Studio's edit mode: every person stands on a
sidewalk part (ray), not on a deck, within talk reach of a street; every token / pad / target is reachable (the
game's reach rule or on a road); rewards and repeats read back from the pushed Config; the rows pass whatever
`mission_sim` asserts of a row; nothing of the old quests changed (a diff of the three scripts outside your blocks is
empty).

## Files you own
`66_quests_mx.lua`, an optional `66_quests_mx_check.lua`, `reports\M.md`. Touch nothing else (no `src\` edits: the
builder edits the scripts in Studio; the planning session reads them back to `src\`). Helpers stay outside the
project; write files with your file tool, never a shell heredoc. Compile-check in a real Luau (Lune at
`C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`, another project's tool, execute
only); an if-expression used as a value takes no `end`; `string.format("%d")` needs a whole number.

## Done means
The builder compiles; `reports\M.md` opens with "STATE" (keep it true as you go: a usage limit may cut you off) and
gives: each person (name, look, where) and each quest (title, kind, what the player does, reward, where it sits in
the order), the hour's-income figure, every assumption that needs Studio with its line, how to run and check it, and
what the same builder needs to add Neon Harbor's and Summit City's later. Then stop.
