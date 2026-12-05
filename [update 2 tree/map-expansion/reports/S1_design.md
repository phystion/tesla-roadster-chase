# S1 phase 1: the stores as real shops with a guard. DESIGN NOTE (2026-11-23, files only)

Picture: **`reports\S1_plan.png`** (3000 x 2290; drawn to scale from the numbers below by `tools\s1_data\s1_plan.py`).
Nothing is built, staged or pushed; no Studio, no `src\`, no builder touched. **(U) = the user's number or rule. (P) =
the planning session's default, kept unless a line says otherwise. Every other number, name, floor plan and choice is
the S1 agent's proposal.** The numbers live in one file, `tools\s1_data\s1_floors.py` (`RULES`, `FLOORS`).

## 0. In short
- A shop is one big room behind the city kit's glass front (you see in from the street), **16.5 clear** (today 10), with
  shelves 7.5 tall, low counters, a till, 6 .. 10 **gold items** on the shelves. No lasers, no cage.
- You take an item by **holding its prompt** (24 s / N: 3 s each for 8). A readout shows the pips and the pay so far.
- One guard walks a round that repeats, **torch in hand**; the lit patch on the floor is exactly what he sees. He cares
  only about someone carrying. 0.6 s in his light = "!", 0.5 s later he runs (21 against your 16). Caught = over his
  shoulder, every item back on its shelf, set down outside the door; no fine, no wait.
- Out of the door with 1+ items = today's getaway (alarm, police, 2:00, 10 minute wait); pay = $7,500 x items / N.
- Scripted on the three floors drawn: a careful thief takes ALL and walks out unseen in **48 / 53 / 57 s**; the quickest
  possible is 32 / 39 / 31 s; a careless one is caught in 50 of 72 runs.

## 1. The rules, every number

| Rule | Number | Whose |
|---|---|---|
| Pay for all N items | 150 % of `Rules.store.Reward` $5,000 = **$7,500** (`Rules.store.FullBonus = 1.5`) | U |
| Pay for k of N | `floor(5000 x 1.5 x k / N + 0.5)`: the nearest dollar, a half goes up (the game's own rounding, `Rules.payout`). N 8: 938, 1,875, 2,813, 3,750, 4,688, 5,625, 6,563, 7,500 | U (rounding mine) |
| Getaway, wait, police, title, caught by the police | 120 s, 600 s per store per player, the ladder 1..3, STORE ROB, failed: all as today | U / as today |
| The alarm (siren, lamp, RUN) | goes off as the carrier steps out of the door (today: at the take). Taking is silent | mine |
| Ceiling | **16.5 clear** (P: at least 16). Front: the kit's 15 + a sign band to 18.5. Roof slab 1.2 | P / mine |
| Tall and low | 6.5+ hides a body and stops his sight (shelves 7.5, coolers 9, pillars to the ceiling); under it (counters, cases 3.25) is in the way but he sees over it | mine |
| Items | N per store, 6 .. 10 (P; 8 = the user's example). Each player has their own shelves (P) | P |
| Taking | Roblox's hold prompt in the game's own board style (key E / pad X / tap: the board is the button; no words). Hold **24 s / N** (N 8: 3.0 s; 6: 4.0; 10: 2.4), within 4 studs of the item (server 6.5); letting go or stepping away cancels | mine |
| Guard: walk / run / carry | 6 / 21 / 12 studs/s (a player runs 16; the game's pedestrians walk 7; officers run 15 .. 30) | mine |
| Sight | from his place, a cone **26 long, 32 degrees either side** of the torch; the torch swings 20 degrees either side of his way every 3.2 s while he walks; plus **5 all round** him; always with a clear line over the floor's own blocks (tall ones and walls) | mine |
| Who counts | only a player carrying 1+ items (U). A body whose feet are 4.5+ over the floor (on a shelf, at the top of a jump) is seen over shelves | U / mine |
| Noticing | a meter per carrier: full after **0.6 s** in sight, empty again 1.2 s after; full = "!" over his head for **0.5 s** (he stops and points the torch), then the chase | mine |
| Chase | the shortest way over the floor's grid, 21 studs/s; in a chase a clear line within 45 is enough. He gives up after **3 s** without one, or when the player is out of the door (P: he never passes the porch), and walks back to his round | P / mine |
| Catch | within **3.5** studs (flat; up to 9 over him, so no shelf top is safe): 0.6 s to lift, carried at 12 studs/s to the door, 0.5 s to set down on the sidewalk 2 studs out. That player's items fly back as he is lifted. Several carriers: the nearest he sees; only the caught one's items go back | U (the catch) / P / mine (numbers) |
| After a catch | no fine, no wait, the door is open at once (U: "Keep retry at once") | U |
| Refused by the server | a take from over 6.5, from outside the shop's box, of an item already taken, sooner than 0.8 x the hold after the last take or without having stood in reach for the hold, during the 10 minute wait, during another quest / race / tutorial / getaway, while carried or cuffed | P |
| Saved | nothing new. The taken items are session state: gone on leaving, dying, being caught | P |

## 2. The scripted thieves (`tools\s1_data\s1_sim.py`; 8 starts spread over his round; grid 1 stud, tick 0.07 s)
- **careful**: goes item to item, the nearest next, as a person would; never in his sight while carrying, with 1.5 s and
  2 studs to spare; stands unseen for every whole hold. He knows the round (it repeats).
- **quickest possible**: any order, a tick and a stud to spare: the floor on the time, for the pay model.
- **careless**: walks straight to each item, never looks; runs for the door at the "!" (`s1_extra.py`: 24 starts each,
  his round's clearance, sight spot checks: unseen behind a tall block, seen over a low one, 9 of 9).

| Floor (drawn) | N | hold | his round | careful: all N, out | quickest | careless x 24 |
|---|---|---|---|---|---|---|
| MINI MART 41 x 34 | 8 | 3.0 s | 33.6 s, 145 studs | **48 s** (36 .. 61): walks 139 studs, takes 24 s, waits 17 s | 32 s | caught 16, out with part 4, never seen 4 |
| CHIP EXCHANGE 56 x 41 | 10 | 2.4 s | 20.9 s, 102 studs | **53 s** (45 .. 59) | 39 s | caught 20, out 3, never seen 1 |
| JEWELER 41 x 32 | 6 | 4.0 s | 28.7 s, 148 studs | **57 s** (47 .. 68) | 31 s | caught 14, out 9, never seen 1 |

The aim was 45 .. 100 s (P): the three means are inside it; four of the Mini Mart's eight starts are under (36 .. 45 s).
**A finding, not hidden: one guard cannot slow a perfect thief much (he lights about 15 % of the standing floor at any
moment); the time is mostly the holds (24 s) and the walk.** So the hold is the dial for how long a shop takes, the
guard for how risky it is.
Who gets out after the "!": roughly those whose door is nearer than three times the gap he must close (he gains 5
studs/s) and not past him.
His round keeps 1.75+ studs off every wall and block; every standing spot is lit at some moment in the Mini Mart (96 ..
98 % in the other two: corners behind slot banks and the cases).

## 3. The nine stores (ids, names, frames, doors, marks, quests unchanged; only `floor` data and the building change)

| id | Name | Trade | N | Gold items (three shapes a shop; today's item among them where it fits) | Floor plan, in a line | Room inside | Lot |
|---|---|---|---|---|---|---|---|
| downtown1 | MINI MART | groceries | 8 | soda, tins, cereal | **THE AISLES** (drawn): three tall gondolas, coolers along the back, a gap in the middle one | 41 x 34 | 62 x 43 |
| jackpot1 | PAWN SHOP | second-hand valuables | 7 | gold bars, watch, trophy | THE BACK ROOM: a showroom and a store room joined by one archway; his round is a figure of eight through it | 41 x 38 | 79 x 54 |
| jackpot2 | CHIP EXCHANGE | chips, prizes | 10 | gold 7, chip rack, dice | **THE WHEEL** (drawn): one room round the cashier's cage, slot banks make bays | 56 x 41 | 89 x 89 |
| coral1 | SURF SHOP | surf gear | 6 | board, fins, wax | THE RACKS: board racks standing at an angle (slanted sight lines), low clothes tables | 41 x 34 | 85 x 62 |
| neon1 | FISH MARKET | fish | 8 | fish, lobster, oysters | THE STALLS: two long low ice counters, crate towers, a cold room at the back with one door | 41 x 38 | 82 x 56 |
| neon2 | ELECTRONICS | electronics | 9 | phone, headphones, console | THE COMB: tall screen walls stand out from one wall: dead-end bays off one spine aisle | 41 x 38 | 89 x 89 |
| summit1 | SKI RENTAL | ski gear | 6 | skis, boots, goggles | THE HERRINGBONE: short ski racks staggered in two rows, fitting benches (low) between | 41 x 34 | 63 x 63 |
| summit2 | JEWELER | jewellery | 6 | ring box, necklace, watch | **THE SHOWROOM** (drawn): low glass cases in a U, four pillars and a showcase the only cover | 41 x 32 | 66 x 66 |
| cloud1 | AVIATOR SUPPLY | pilot gear | 8 | compass, goggles, model plane | THE HANGAR: tall crate stacks in a zigzag, a plane hung under the high ceiling | 41 x 34 | not kept: to measure |

Outside every one: 45 wide (jackpot2: 60), walls 2, back wall 1; the door piece stays where it is (door u -6.25 .. -2.25
or 1.25 .. 5.25), so each row's `mark` and frame stand. Three are fitted and proven (the picture); the other six are
ideas with a size: fitted and proven with the same sim in phase 2. Lots: the boxes of the map session's note of 11-22
(`57_fill.lua` TAKEN), each beginning 6 behind the sidewalk's edge (the shop's front already stands on that strip); for
Downtown the old garage lot from the edge. The deepest shop needs d 0 .. 46.3 of its lot's 95, the Mini Mart 39.3 of 43.

## 4. Dollars an hour (the progression note: the best farmer; before cash multipliers)
One robbery = time in the shop + the 2:00 getaway (the drive to the next shop fits inside it) + 5 s; each store has its
own 10 minute clock, nine stores, so the clock never binds (4 in rotation are enough).

| Farmer | In the shop | $ / hour |
|---|---|---|
| Today: the laser course, $5,000 | 9 s | 134,300 |
| New, all N, quickest possible | 32 .. 39 s | **164,600 .. 172,000** (+23 .. 28 %) |
| New, all N, careful | 48 .. 57 s | 148,400 .. 156,100 |
| New, 6 of 8 and out | about 26 s | 134,100 |
| New, 3 of 8 / 1 of 8 and out | 12 s / 5 s | 73,900 / 26,000 |

Against: a NORMAL chase $21,600 an hour at its start rate ($32,400 after 20 minutes), HARD $81,000, EXTREME $202,500;
**the banks $250,000** (five banks, each twice an hour, $25,000). So the +50 % lifts the stores' best by about a quarter
and the game's best robbery income (the banks') not at all. Taking all is always the best rate; a guard's catch costs
the items in hand and 10 .. 25 s. If the stores should not out-earn today: a hold of about 68 s / N (8.5 s an item)
would do it; I did not: it is dull.

## 5. How it works (phase 2)
- **Data** in `Shared/BankHeist`: `Rules.store.FullBonus`, `Store.Guard` / `Store.Take` (section 1), `Store.Shops[<key>]`
  = a floor: room, door, blocks { u0, u1, d0, d1, h, look }, items { u, d, face }, route { u, d, look }, lamps. A store
  row names its `shop`; N = its items. The store builder reads the same floor from its own data file.
- **Pure maths** in a new `Shared/StoreGuard`: his pose on the round at server time t (no message needed while he
  patrols), `seen(floor, pose, point)`, the lit fan's polygon, the grid path. Server, client and the Lune checks use it.
- **Server** (`Services/StoreGuardService`, 10 Hz, only for stores with a player within 120 studs): the meters, "!",
  chase, catch, carry, put-down, the walk back; positions in a chase by unreliable reports, drawn 0.12 s behind (the
  fast-NPC note; catches measured that same 0.12 s back). `BankHeistService`: the takes, the refusals, leaving with k
  items -> `MissionService.startDirect(player, mission, pay)`; the pay rides in the quest's own state (no remote pays).
- **Client**: the N gold items, the hold prompt, the pips + "3 / 8" + the pay at the top centre where the getaway's bar
  comes next, a bag on every carrier's back (1 part, grows), the wait's m:ss over the till; the guard (Robloxian 2.0 x 1.3
  built as the clerks are, Roblox's stock walk / run clips as the pedestrians use, arms posed for the torch and the
  carry); his light = 14 flat beams cut exactly as `seen` cuts (no parts) + one SpotLight of range 12 at most, shortened
  so it never reaches an outer wall; a caught player is held still by the server (as the arrest holds one) and
  placed on his shoulder by each client.
- **Budget**: a store about 60 .. 85 parts in the place (today 35 .. 49; the cap 150; +90 at coral1 / neon1 / neon2
  holds) and 4 down lamps (today 3). Only while a client is near ONE store: the guard about 20 parts, the items 4 parts
  each at most, 1 light, 14 beams. No Neon, small parts without shadows, nothing touched or queried that need not be.

## 6. Files (phase 2)
- **Add**: `Shared/StoreGuard`, `Services/StoreGuardService`, `Controllers/StoreGuardController`,
  `Controllers/StoreShelfController`; Lune checks `tools\s1_*.luau`.
- **Change** (marked lines): `Shared/BankHeist` (rules, shops, the nine rows), `Services/BankHeistService` (the store
  branch), `Services/MissionService` (`startDirect`'s pay, `complete`), `UI/MissionChaseBar` (shows the run's own pay),
  `Controllers/BankHeistController` (a store: no beams, item or countdown here; its alarm from the getaway),
  `Shared/NetDefs` (+ `StoreTake`, + the guard's reports). Builders as copies: `build_stores.lua`, `store_floors.lua`.
- **Removed**: the nine stores' laser courses (`Store.Courses`), their lane floors (`Store.Floors`), the cage and its
  pane, the one item on its plinth (its shape lives on as a gold item), a store's `MinRun`, the store parts of
  `heist_check` / `store_floor_check` / the walker. **Banks: nothing** (proved `same_check` style in phase 2).

## 7. To measure in Studio (please write the answers at the end of the contract)
1. **Each lot today**, in the store's frame: what stands in the box u +-(25; jackpot2 33), d -1 .. 43 (jackpot1, neon1,
   neon2 47; jackpot2 50), up to 20: kerb trees, lamps, yards of the scale fix, neighbours' eaves; the ground's level at
   9 points. Above all **cloud1** (no lot was kept; I assumed the same 45 x 39 box is free there).
2. Parts and lights within 1,024 of each store today (caps 12,500 / 165), to hold the +90 rule (my estimate: +25 .. +45
   parts, +1 light a store).
3. The kit: the 15-wide WINDOW ground pieces of families C and B (names, part counts, where their glass is), so the
   wall behind the kit can be glass there (today it is solid: nobody sees in).
4. On foot in the place: walk speed and jump (I used 16 and 6.4 studs), and whether the camera pops in beside a 7.5 shelf.
5. The guard built once in a spare Studio as drawn, for a still: a FREE Roblox-made cap that loads and fits "Man Face"
   (the two police caps the game knows, 22588878 and 20721308, are Roblox's but priced), the stock clips at 6 and 21.
6. Whether a Beam can lie flat on a floor as a lit sector (else 14 thin client wedges), and which sound the game
   already has for the "!" (no new upload; no icon upload either: the readout is pips and numbers).

## 8. Choices that are mine, and where I left a default
- **A hold prompt, not a walk-up take.** The bank's item today has no prompt: it is taken by walking within 3.5 studs.
  With eight items along the aisles that would take things nobody chose. Walk-up is one flag away if the user prefers.
- **The alarm on leaving, not on the first take** (P said "exactly as today" for the getaway; inside, silence is the game).
- **The hold is 24 s / N**, so every store costs the same 24 s of taking whatever its N.
- **Shelves 7.5, counters low**: cover is something you can point at; open floors (the Jeweler) are the hard shops.
- **N differs by store** (6 .. 10) and the Chip Exchange is 60 wide; the rest 45.
- Under the aim: half of the Mini Mart's starts (36 .. 45 s). Not done on purpose: a second guard, a random round.

## 9. Not 1:1 (the nearest thing that exists, what is different)
- The shops: nearest today's stores (one kit shell, lasers on lane floors). Now each a floor of shelves and counters
  with its own round; nothing is dodged, things are taken.
- The guard: nearest the arresting officer (a server Humanoid who runs to you and cuffs you). The guard is data on the
  server and drawn by each client, patrols by the clock, sees by a cone, carries you out and takes nothing.
- The catch: nearest the arrest (hands up, cuffs, a fine). Here: over the shoulder, the items fly home, the door, again.
- The readout: nearest the chase bar (one bar, one reward). Here pips that fill and the pay growing with them.

Least sure of: how the guard FEELS (the sim says a perfect thief hardly meets him; people are not perfect), the 3 s
hold, the camera in the aisles, cloud1's lot.
