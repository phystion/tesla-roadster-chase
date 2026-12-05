# A2: a THIRD Admin Abuse event: the sky dive (2026-11-27). PHASE 1 = DESIGN ONLY

Game: "Tesla Roadster Chase" (folder `Roadster Escape`). Coordinator: the skydive3 session. This phase ends with a
design document, ONE plan picture and a short list of questions for the user. Nothing is written into `src\`, nothing
touches Studio, no play test, no upload.

## The user's words

"then add an new admin abuse event a third one, where the player we have an animation where they drive up to the city,
then we have the regular parachute animation -> and they need to get x amount of rings in the event for a furthur rare
item."

Readings that are the coordinator's, not the user's (say so wherever the design leans on one):
- "a third one" = beside the two that exist: RUN FROM THE CIA (the cinematic + RUN FOR REWARDS: `Server\Lib\AdminRun.lua`,
  `Shared\AdminAbuse\Config.lua` `Run`, `RunRules`) and MONEY RUN (`Server\Lib\AdminEvent.lua`,
  `Shared\AdminAbuse\EventConfig.lua` / `EventRules.lua`, the drop film `DropFilm*.lua`, bags by `Server\Lib\AdminDrop.lua`,
  the count across servers `Server\Lib\EventTally.lua`, the bar `Client\UI\AdminEventBar.lua`).
- "the city" = Cloud Nine, the sky city the skydive starts from (centre (2000, 4700), streets at y 420.4, reached by the
  road that winds up round the rock: `SkydiveConfig.World.Turn`, `Pier`, `Bend`).
- "the regular parachute animation" = the skydive's opening that was just built (SKYDIVE 3): the bounce off THE BOUNCER,
  the sky, the car hanging at the apex, the SKY DIVE button, then the dive. REUSE IT: no second film system, no second dive.
- "x amount of rings ... for a further rare item" = while the event is on, a player's rings passed in dives add up; at X
  they get a new exclusive item, beside the rewards the two older events gave. X and the item are NOT given: propose
  them (below).

## What exists (read before designing)

- The project's record: `CLAUDE.md` (2 MB: grep for "Admin Abuse", "MONEY RUN", "RUN FROM THE CIA", "SKYDIVE 3" and read
  only those bullets; the top bullet of the PUBLISH STATE list is SKYDIVE 3 = how the skydive works today and the two
  faults that broke it before: NEVER move a flying body's ReplicationFocus, and the spawn guard).
- Admin Abuse: `src\Server\Services\AdminAbuseService.lua` (commands, the packet every server hears, PLAY / START / STOP),
  `src\Server\Lib\Admin*.lua`, `src\Shared\AdminAbuse\*` (Config with the panel rows, State, CineFilms / CineDirector /
  CineShots / CineClips / CineCast / CineRig / CineStage / CineAudio / CineFx), `src\Client\Controllers\
  AdminAbuseController.lua`, `src\Client\UI\AdminAbusePanel.lua`, `AdminEventBar.lua`. Only the admin Cedar_RB can start
  anything. The rewards those events give and how an exclusive item is granted and saved (find it: the wing, the
  marks, `OwnerGrants`, ShopService / ProgressConfig cosmetics rows): the new item must come in the SAME format.
- The skydive: `src\Shared\SkydiveConfig.lua` (blocks `Intro`, `Course`, `Launch`, `Mission`), `Shared\Skydive.lua`,
  `Shared\SkydiveIntro.lua` + `SkydiveIntroClips.lua` (the film as data: cuts "full" / "run" / "bounce" / "jets"),
  `Client\Controllers\SkydiveIntroController.lua`, `Server\Services\SkydiveService.lua` (`intro(player, from, pad)`,
  the dive, `SkyCar`), `Server\Services\MissionService.lua` `skydiveEvent`. Contract and reports:
  `contracts\V3_skydive_intro.md`, `reports\V3_S.md`, `V3_F.md`, `V3_C.md`, picture `reports\V3_storyboard.png`.

## What the design must settle (each with the reason, in plain words)

1. THE EVENT'S SHAPE, modelled on MONEY RUN's machinery where it fits (one id / from / until on every server, a film
   for everyone present and once for joiners, never twice, saved marks written before their reward, STOP ends it
   everywhere): its name (two or three words, in the style of the other two), its length, who is in it, what a player
   does minute by minute, what the bar on screen shows (rings so far against X: icons and numbers, no sentences).
2. THE FILM: "an animation where they drive up to the city" then the parachute opening. Where the drive is shot (the
   real sky road, on copies, as SKYDIVE 3's film is; or CineDirector's own stage: say which and why), its shots as one
   event with cause and effect (the admin's call -> the convoy up the road -> Cloud Nine -> the bouncer -> the sky ->
   SKY DIVE), its length, how it joins the existing cuts of `Shared\SkydiveIntro` (a new cut? a prefix?), what a player
   far from Cloud Nine sees and where their real car and body are meanwhile and after (streaming: the place streams
   1,024 studs round the body; the film's set must be on the client), what a player in a race / garage / tutorial gets.
3. THE DIVES DURING THE EVENT: does a player need the $25,000 parachute (proposal expected: no, the event lends one);
   how they go again (pad 2 on the islet, pad 1, a button?); whether the police / chases are off for them; how rings
   count (per dive, summed over the event, saved so a rejoin keeps them); cheating (the server already judges rings on
   the swept path of a plausible flight: keep that the only source).
4. X AND THE ITEM. Propose X from the course's numbers (18 rings a dive; the sim's average diver passes 17, a sloppy one
   13; a dive with its film is about 1.5 .. 2 minutes) so that an ordinary player gets the item inside the event's
   length without it being free. Propose the rare item IN THE FORMAT OF THE EXISTING ADMIN ABUSE REWARDS, preferring
   one that needs NO new upload (a recolour or a combination of things the game already draws); if the best item needs
   new art, say exactly what would have to be uploaded and give the no-upload fallback. Also what a player who misses X
   gets (the smaller marks on the way, as the other events have: propose them from the existing reward tables).
5. THE PANEL: the new row for the admin (PLAY / START / STOP as the MONEY RUN row), what each press does on every
   server, what happens if another event is on.
6. WHAT IT TOUCHES: every script and which lines, new files, new saved fields (`profile.adminSky`?), new remotes if any
   (prefer none), what the build phase would cost in files, and the three riskiest parts.

## Standing rules

- The user publishes and play-tests; nothing shown to players is a placeholder, a "soon" card or an internal error.
- Minimal text, icons and numbers; a stroke is a darker shade of its fill; phones inside the safe area.
- A cutscene tells one event with cause and effect; the subject in every outside shot; a pose jump at a cut reads as a
  flicker; the player's own avatar stays whole.
- Never auto-move the player's camera outside a film. No new asset without the user's go.
- Props from what the place already holds (the bouncer, the lifejacket, the rings); no decoration nobody asked for.

## Deliver (files only)

- `reports\A2_design.md`: the design by the six points above, the numbers with where each comes from, your own choices
  marked as yours, and at its top THE QUESTIONS FOR THE USER (at most four, each answerable in a few words, each with
  your recommended answer).
- `reports\A2_plan.png` (python with PIL or matplotlib, `python -I`): one picture a non-programmer reads in half a
  minute: the event's timeline (film -> dives -> X rings -> the item), the film's shots as a strip, the bar, the item.
  Few words, large.
- Your final message to the coordinator: under 250 words: the event in five lines, X, the item, the questions.
