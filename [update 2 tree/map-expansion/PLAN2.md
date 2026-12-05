# Map expansion: the plan, second version (2026-11-21; APPROVED by the user the same day: the themes "Yes, that mapping", the strip city "Jackpot City", the detail "Yes, Downtown's level"; replaces PLAN.md where they differ)

Why a second version: the user saw stage 1's frame and one sample block and said, the same day (word for word in
`NOTES.md`): the highways need merging like real ones, at ground level; no breakdown lane; "expand map in all directions
now"; the minimap has to follow; "the new city isnt bad but its way too simple and i dont like the buildings used they
dont look detailed enough"; "there also needs to have more things to do like quests., parkour for car, etc"; and, asked
what they want: "use ones i have , im looking in toolbox now but if you can make more like the ones i provided that
would be great -> and in different styles based on the city. that means adjusting the futuristic city too the buildings
dont look as good as initial city in spawn"; layout: districts with their own look, street variety, landmarks;
"be careful with stunt park and landmark to climb. I mean like make a snowy city that is snowing, and another one
with futuristic buildings . we have this city already but its poorly made the futuristic buildings dont look
futuristic, add cool more things like sports stadiums, ramps , jumps , different style of buildings, maybe houses and
streets with houses, so varying rural/suburban cities, etc a beach city, almost like miami, vs new york, vs las vegas".

## What stays from PLAN.md
World 60,000 x 24,000 with today's map in the middle; sea bridges; one border in the sea outside the outer shores; built
straight in the main place; low-end phones the limit (no place heavier round the player than Downtown: 14,816 parts and
228 lights within 1,024 studs); every building solid and climbable; nothing copied from the reference maps.

## Decided today (not open)
- **Highways:** ground level; where a street or another highway meets one: an exit lane and a merge lane (built on the
  island: `HIGHWAYS.md`); **no breakdown lane anywhere: every highway 66 wide (six lanes), barriers at the lanes' edge**.
  That includes the ones standing: the island's ring road and both bridges (96 -> 66), and **Halo City's beltway, the
  Midway and the Bayline's wide part (11-14), which the user asked to narrow too**.
- **Order: the frame everywhere first** (land, sea, highways, ring roads, street layouts, border, maps), so the whole
  world can be driven; then the cities are filled one by one.
- **The minimap and the world map cover whatever is built** (under way for the south).
- **Buildings:** the user's own (the Downtown kit towers A, B, E, G, H, I, K, M, 108 .. 456 parts each, and the pack
  of 12, in `ServerStorage.MapProps.Buildings`) and whatever they add from the Toolbox, plus more made like them in a
  style per city. The plain one-body towers of the first sample are dropped. **Halo City's buildings are redone.**

## The cities and their themes (MY MAPPING of the user's list: this is what the yes is for)
| City | Where | Theme (the user's words) | Layout | Its own things to do |
|---|---|---|---|---|
| **CORAL KEY** (built: frame) | south island | "a beach city, almost like miami" | the Strip along the south beach, hotels facing the sea, a marina, palms; low pastel blocks inland | a beach run and pier jumps; a boardwalk parkour line |
| **NEON HARBOR** | west | "new york" | the densest and tallest: a tight grid, one diagonal avenue, a central park, docks on its east shore | roof-to-roof parkour over the towers; a stadium |
| **JACKPOT CITY** (new; named by the user) | mainland north, on the North Spur | "las vegas" | one long neon boulevard of big blocks, desert round it | a jump line down the strip; a landmark with a ramp |
| **SUMMIT CITY** | east | "a snowy city that is snowing" | on a ridge, snow on the ground and roofs, snow falling there only | ramps and jumps off the ridge; a ski-jump style launch |
| **HALO CITY** (exists) | middle east | "futuristic buildings" done properly | streets kept; every building replaced | its eight quests stay |
| **Towns** (2-3) | beside the Westway, the Eastway and the North Spur | "houses and streets with houses, so varying rural/suburban" | a few streets of the game's houses, a main street | small jumps, a school-yard style lot |
Each city: two or three districts with their own look, streets that are not one grid (a diagonal, a plaza, different
block sizes), one or two landmarks. Hills only where the theme has them (the snowy ridge). "Sports stadiums": one in
Neon Harbor, one more where it fits best after the first is seen.

## Not 1:1 (the user, 2026-11-21: "try not to do things 1:1 of whatalready exsists, take the premise, and do it unique in a
similar style but not 1:1 the same")
Same systems, new content. Each new thing below is planned with one line: what it shares with the nearest thing the
game has, and what is different. The engines (quests, the pad's push, the reveal, the checks) are reused; the looks,
the ideas and the layouts are new, per city. Buildings: new designs in the style of the user's, not re-stamps.

## Things to do (per city, in the game's own systems)
- **Quests with new people:** two or three characters a city, token / ring / delivery / chase quests as data, as Halo
  City's were added; only the people talk; courses hidden until their quest, with the camera reveal; pay set against
  the existing quests (repeats 25 %).
- **Car parkour:** roof-to-roof runs, wall-ride lines on the solid towers, ramps and gaps, checkpoint pads; every hop
  proven makeable in a stock car by the existing reach checks; no FLY needed unless the quest says so.
- **Ground boosts** (the user, 2026-11-21: "boosts are also good the ground boosts"): shares with the race pad at the
  six loops its engine (drive over it, your own car is pushed, never past the same top-speed cap); different: its own
  look per city and its own twist (to be shown as two or three designs with their numbers before any is laid), on the
  highways' long runs and before the parkour lines' big jumps, at places shown per region first.
- **A stunt park or bowl, and a landmark climb with a reward: one of each at most per city, small, and only after you
  have seen the first** (your "be careful").

## Buildings: how, and what they cost
- **Step 1, a sample row (cheap, before any city is filled):** on the island, one street of about ten buildings: the
  Downtown kit towers and pack buildings re-proportioned and re-dressed in the Miami style (pastel walls, white
  bands, balconies, ground-floor shopfronts, roof plant), beside two of them as they stand in Downtown for comparison,
  each with its part count; plus any model you bring from the Toolbox, vetted (no scripts, solid walls). Stills to
  you; you pick the level.
- **The cost is real:** Downtown's 57 buildings are 8,898 parts (156 each). At that detail a city of about 200
  buildings is about 25,000 .. 30,000 parts, and stays just inside the phone limit only with four to six buildings a
  block (not ten) and the heaviest ones on the boulevards. Whole world then: about 54,000 parts today -> roughly
  170,000 .. 190,000 (the two reference maps hold 196,000 and 266,000, with no streaming). What a phone loads is what
  is near the player, and that stays at Downtown's level; join time and memory on the server grow. Measured city by
  city; if a city breaks the limit its back-street buildings drop to the lighter pack.
- Snow falling in Summit City is new client code (a small local effect while you are there); its snow on roofs and
  ground uses what the game already has from its snowy version.

## Tunnels and underground (the user, 2026-11-21: "add tunnels too maybe more undferground"; asked which: all three)
Each its own design (shares with the Coast tunnel: a lit tube a car drives through; different: its own section, portals
and lights per place).
- **Four highway tunnels through hills:** the two rock islands on the Northern Causeway, the snowy ridge at Summit
  City, the hills on the way to Jackpot City. About 250 parts each. Laid with the frames.
- **One tunnel under the sea:** Bayshore East (Coral Key -> Summit City) dives under the water for about 3,000 studs
  instead of being a bridge all the way. About 600 parts. Laid with the frames.
- **An underground level under Neon Harbor's core:** lower streets and underpasses with ramps down from the surface,
  for chases and parkour. About 1,500 parts. Its own stage after the frames: the maps (a layer for roads under roads),
  the police routes and teleports, the helicopter, the fall floors, the camera in a tube and the lights at night are
  each checked by code first (the list is in NOTES.md).

## Robberies (the user, 2026-11-21: "add several stores/banks that players can rob, which they have to perform parkour to
steal whatever item, and then run a way for x amount of time")
- **Per city: 1 bank and 1 to 3 stores** (the user: "make it vary per city"). **Stores: 2:00 on the run, $5,000, once
  per 10 minutes. Banks: 10:00 on the run, $25,000, once per 30 minutes** (their numbers).
- Shares with the Downtown bank job: its engine (take the item, the getaway as a chase quest with no fine, pay per
  clear, a saved cooldown). Different: every place its own way in and its own parkour (a rooftop entry, a vault shaft
  to climb, moving platforms, a timed run, parkour with the car), its own item, its own building in its city's style.
- Needs the bank's code made data-driven (one table of places) by the session that owns it; asked through the
  coordinator. The money is modelled against the game's other income before any is built (looping all of them with
  the cash multipliers), and the table is shown to you if the model says it would be the best money in the game.

## The sky city, the parachute and the skydive (the user, same message)
- **Its own floating city** over the sea, reached by a long climbing road from the mainland; solid ground and
  buildings like everywhere. A shop there sells the parachute (cash; bought once and kept, unless you say otherwise).
- **The skydive: you drive off its edge, jump out of the car in the air, free-fall on foot, steer through rings, open
  the parachute and land on a target; the car is waiting where you land.** New movement code, made to sit beside FLY
  and the air quests' fall-and-put-back without changing them; the camera follows as it does today.
- Shares with the Sky Park and the sky quests: being high up and a way down. Different: a whole place to live in up
  there, and falling as the point instead of the failure.
- Its own stage, after the frames and the first city: where it floats, how high, its size and the road up are shown to
  you first.

## Order of work
1. **Now, no more questions needed:** the minimap / world map for the south; the shoulders out of the island's ring
   road and bridges, and out of Halo City's beltway, the Midway and the Bayline's wide part (each checked: lamps,
   barriers, the roadside plaza and field on the Bayline, traffic).
2. **After your yes on the table above:** the frame of every region (terrain and sea, highways with exits and merges,
   ring roads, each city's street layout in its theme, towns' streets, the border), the maps extended over it. Each
   region's numbers and stills to you.
3. **The sample row** (Miami style on Coral Key) -> your pick of the building level.
4. Cities filled one at a time in the picked style, each with its districts, landmark(s), quests and parkour; Halo
   City's buildings replaced. Pedestrians where sidewalks are (the number of people settled first).

## Open, for your answer
- Is the mapping of themes to cities right (table above)?
- A name for the strip city.
- What happens to the first sample block's plain towers: removed (my suggestion).
