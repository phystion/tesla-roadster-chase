--!strict
--[[
	BankHeist: the bank job's numbers and its laser course (2026-11-20, user: "bank also needs a system where players have to go
	through a lazer obvstical course, take a diamond , escape the building and escape police for x amount of time", "5k every
	15 min"). Data + pure geometry: the server (Services/BankHeistService) and every client (Controllers/BankHeistController)
	read the same table, and the lasers move on the shared server clock, so everyone sees the same beams.

	THE JOB: walk into the bank (Workspace.Map.GarageBank.Bank, built by backups/2026-11-20-garage-bank/build_garage_bank.lua),
	through the lobby's north door, along the three lanes of the laser hall (west lane north, middle lane south, east lane north),
	into the vault, and take the diamond off its podium. A beam touched = back to the lobby door (nothing else lost). With the
	diamond the beams are off; out of the building, the getaway starts: the chase quest `bankjob` (Missions.Config; MissionService
	.startDirect): Escape s of being chased and moving, then Reward. Caught = failed, no fine (the chase quests' rule). Reward
	and Cooldown were the user's from the start ("5k every 15 min": every clear pays in full, Missions.Config `fullRepeat`);
	Escape was 2:00, this session's. Since 2026-11-21 all three are the user's: 5:00 of escape, $25,000, every 30 minutes
	(user: "lets do 2 min for stores, every 10 min for 5k, and 10min for banks for 25k every 30mins", then "didnt we have way
	different values for it , we said 5 mins and a hiugher cash, same with stores", and for this bank they picked
	"5:00, $25k / 30 min"). The police (LOSE THEM's ladder: stage 1 rising to 3) and "back to the lobby door" are still this
	session's choices, not the user's words.

	THE ALARM (2026-11-21, user: "when the bank alarm goes off play a sfx", "and make on screen that says "RUN"", "use sfx
	"7041558418""): it goes off the moment the player takes the diamond (BankDiamond turns true). Every number is in
	BankHeist.Alarm; Controllers/BankHeistController draws it: the red lamp in the hall (as before), ONE looped 3D Sound on
	the lamp's Attachment (while carrying or in the bank's getaway, the camera within Near), and "RUN" on the screen once per
	take. The title of the getaway on screen is the quest row's (Missions.Config bankjob: "BANK ROB" since 2026-11-21, user:
	"instead of bank job say bank rob"); the id `bankjob` never changes (it is in saved profiles).

	A LIST OF PLACES (v8a, 2026-11-21, user: "add several stores/banks that players can rob, which they have to perform
	parkour to steal whatever item, and then run a way for x amount of time", "make it vary per city so 1 bank, and 1-3 stores
	per city", "lets do 2 min for stores, every 10 min for 5k, and 10min for banks for 25k every 30mins", then for the bank
	"5:00, $25k / 30 min"): the job above is one engine over BankHeist.Places. A place = a row: its id, its kind ("bank" |
	"store": BankHeist.Rules holds each kind's escape time, pay, wait, police and title), where its frame part is, and, only
	if it differs, its own course (Lasers, Lanes, Hall, Bounds, Start, Diamond, PostTop: what a row leaves out is the shared
	table of that name below, today's Downtown course). Each place has its own quest row (Missions.Config makes one per place:
	`mission`), so its own saved clock per player, and its own player attribute for when it is ready again (`readyAttr`).
	Every function that depends on the course takes the place: origin, inside, beams, touched, rules, nearest, placeAt.
	TO ADD A BANK: one row in BankHeist.Places (id, kind, name, path, mark) and its building in the map with a frame part
	at `path`; nothing else (the quest row, the server and the client all read the list). For Downtown nothing changed:
	its mission id `bankjob` and its attribute BankReadyAt are what they were. Since v8b the list holds three banks:
	Downtown, Jackpot City (`jackpot`) and Coral Key (`coral`).

	EACH NEW BANK ITS OWN CONTENT (v8c, 2026-11-21, user, asked "Go on to each new bank's own laser course and vault item
	next?": "Yes, own courses"; their rule: new content is never 1:1, the same systems with each place its own): `jackpot`
	and `coral` carry their own `Lasers` in their rows (the lanes, the hall, the start and the item's spot stay the shared
	ones: the same building), their own `item` (Controllers/BankHeistController ITEMS: chips, pearl) and their own clerk
	(`clerkLook`: Shared/BankClerk.Looks). The same five kinds of laser, each bank its own idea:
	  downtown  the first course (the shared table): one of everything, the hard part eased at the end
	  jackpot   THE CASINO FLOOR: everything on one 2.4 s bar; gates blinking in runs, sweeps: read the beat and go
	  coral     THE TIDE: slow bars rising and falling in a swell, upright beams drifting across: wait for the level
	THE SAME DIFFICULTY, BY MEASUREMENT (the user's rule: a rule change keeps the difficulty):
	backups/2026-11-20-garage-bank/tools/heist_check.lua walks all three with one walker (16 studs/s, jumps a low bar,
	waits at the last safe spot before each laser until 0.6 s of way-through is ahead) and holds each new course within
	15 % of Downtown's time from the lobby door to the item, with no way-through tighter than Downtown's tightest; and
	every floor Downtown's course has (a way through each laser, the last stretch, the room beside both doors, the rest
	spots at the turns) holds at each bank. A course changed = that check run again.
	WHERE A BEAM CAN GO (the builder's hall; a level beam's two emitter housings need a wall behind each end, 0.4 either
	side of the beam): lane 1 d 35.4 .. 55.6 (LaneWall1 runs d 35 .. 56), lane 2 d 41.4 .. 55.6 (between LaneWall1 and
	LaneWall2, d 41 .. 62), lane 3 d 41.4 .. 61.6; and to keep 3.0 to stand beside both hall doors no laser nearer than
	4.92 to the hall's two end walls (lane 1 from d 39.92, lane 3 to d 57.08). The check holds every place to it.

	The frame: each place's own part (Downtown: Bank.Heist.Origin, a Persistent model: on every client). Local (u, y, d):
	u = east of the bank's middle, y = up from the bank's floor, d = into the building from the sidewalk's edge.
	World = Origin.CFrame * Vector3.new(u, y, -d): a building turned any way needs no other number.

	STORES (v9, 2026-11-21, user: "add several stores/banks that players can rob, which they have to perform parkour to
	steal whatever item, and then run a way for x amount of time", "make it vary per city so 1 bank, and 1-3 stores per
	city", "lets do 2 min for stores, every 10 min for 5k"; asked "Start the store robberies next?": "Yes, start stores").
	A store is a place of kind "store" on the same engine: a small one-room shop (the builder
	backups/2026-11-20-garage-bank/build_stores.lua: ONE kit, a row a store) with two aisles of lasers round a shelf wall
	and the item in the cashier's cage behind the counter. Its floor plan, the same in every store, is BankHeist.Store
	(the tables a bank takes from the shared ones); its lasers and its item are a COURSE of BankHeist.Store.Courses, named
	by the row (`course`). TO ADD A STORE: one row in BankHeist.Places (id, kind = "store", name, path, mark, course) and
	its building in the map (a row of the builder's S.stores + one apply); nothing else.
	What was bank-shaped and is now a value per place (a bank's is what it always was):
	  MinRun   s from a place's lobby to its item nobody can beat on foot (was the one BankHeist.MinRun, 4: still every
	           bank's; a store's walk is shorter: BankHeist.Store.MinRun)
	  Lamp     where the alarm's red lamp hangs and how far it reaches (BankHeist.lamp(place); a bank's: its hall's
	           middle, 9 up, Alarm.Lamp.Range 44; a store's own, so it lights nothing outside the shop)
	  (already per place before v9, and a store's own: Lanes, Hall, Bounds, Start, Diamond with its reach and
	  serverReach, PostTop, Lasers, item)

	EVERY CITY (v10, 2026-11-22, user: "make sure to add the quests, and banks/stores in each city ive said it many
	times", "i dont see banks or stores in each city either?"): a bank in Neon Harbor (`neon`) and in Summit City
	(`summit`), each with its own course, item and clerk on the banks' shared hall, as v8c's; and seven stores, each a
	DIFFERENT KIND OF SHOP ON ITS OWN FLOOR (the user's rule: new content is never 1:1; the Mini Mart's two aisles round a
	shelf wall stay the Mini Mart's): Jackpot City's PAWN SHOP and CHIP EXCHANGE, Coral Key's SURF SHOP, Neon Harbor's
	FISH MARKET and ELECTRONICS, Summit City's SKI RENTAL and JEWELER, and Cloud Nine's AVIATOR SUPPLY. A store's row
	names a `floor` (BankHeist.Store.Floors: its Lanes, Hall, Bounds, Start, Diamond, PostTop, MinRun and Lamp, written
	for the room backups/2026-11-20-garage-bank/build_stores.lua builds from store_floors.lua there) and a `course`
	(BankHeist.Store.Courses: its lasers and item). The engine is unchanged: a floor is the same tables a row could carry
	itself, and every floor's lanes are strips along d as the Mini Mart's two aisles and the banks' three lanes are.
	THE SAME DIFFICULTY, BY MEASUREMENT: tools/heist_check.lua's walker (and tools/walker_offline.luau, the same walker
	off Studio) holds each new bank's time from the lobby door to the item inside the range the three standing banks
	span (12.59 .. 12.88 s) and its tightest way-through inside theirs (0.775 .. 1.700 s), and each new store's time
	within 15 % of the Mini Mart's 6.61 s with no way-through tighter than its 1.30 s.

	SHOPS (STORES 2, 2026-11-23, contract S1; user, after playing the Downtown store: "as for the store itself, make them
	like actual stores, no need for lazers, and then the ceilings are too low anyways for them making it so hard. Make it
	so that players caln pick things off shelves up to x amount of items, theres a security guard walking around with a
	light in hand, if he sees you with a stolen item he chases you, picks you up like a police man and then makes you
	return the items. make it so that if you collect up to all the items you get 50% more of whatever we set, and then
	lss then that starts at like howmver % that is up to the amoujnt. so lets say its 8 items, then its 1/8th per each
	item"). Every store's row now names a `shop` (a floor of Shared/StoreShops: a big room of shelves and counters with
	N things to take and a guard's round) in place of a `course` and a `floor`: it has NO lasers and no podium item
	(BankHeist.add gives it empty Lasers and the item kind "none"); its Bounds, its alarm lamp and the spot its wait's
	time stands at are the shop's own. What a player takes, the guard and the pay by the count are
	Services/BankHeistService, Services/StoreGuardService, Controllers/StoreShelfController and
	Controllers/StoreGuardController; the pay is BankHeist.pay(place, k): all N = Rules.store.FullBonus x Reward (the
	user's "50% more"), each item one N-th of that (the user's "1/8th per each item"), to the nearest dollar. The getaway
	(Escape, Cooldown, Chase, Title, the quest row `bankjob_<id>`, `mark`, `readyAttr`) is what it was. A BANK IS
	UNTOUCHED: no bank row, shared table or function below reads anything of a shop. (BankHeist.Store, the laser stores'
	kit, courses and floors, is kept as data: no row names a course any more; a row that did would be built as before.)

	Lasers: { kind, lane, ... }, each a thin beam (or three, "blink"):
	  bar    across the lane at d, y: still. Jump it.
	  sweep  a bar sliding d0 <-> d1 at y, there and back in `period` s.
	  rise   a bar at d going up and down y0 <-> y1: under it while it is up, or over it while it is down.
	  blink  three bars at d (ys) on for `on` s, off for `off` s: through while they are off.
	  post   an upright beam at d sliding across the lane, side to side in `period` s: round it.
	`phase` (0..1) shifts one against the other.

	HALO CITY (HALO ROBBERY 2026-11-25, contract S4b; the user, shown the plan: "Yes, build it"): its bank `halo` (THE
	DOUBLE HELIX, item `core`, clerk `helix`) and two shops `halo1` (ROBOT WORKS) and `halo2` (BALLOON OUTFITTER), rows at
	the end of the list. New for them, read by nothing else: a row's `clientLamps = true` (its building lays no Light; the
	room lamps are made by each client near it: BankHeist.RoomLamps for a bank, the shop's own `lamps` in Shared/StoreShops).
]]

local BankHeist = {}
-- STORES 2 2026-11-23: the shops' floors (Shared/StoreShops: pure data). Asked for by the service path and in a pcall,
-- not by script.Parent: this file required nothing until now, and the jobs' check tools load it from disk with no
-- `script` (the garage-bank Studio checks' loadstring), with no such module in their stand-in Shared (tools/m1_env,
-- m2_env) or with no `game` at all (tools/t1_dump). There a store's row keeps its own fields (id, name, mark, mission,
-- readyAttr) and gets no room (`bare = true`: BankHeist.add). In the game the module stands beside this one (pushed
-- with it); were it missing, this line would wait for it as every other require of a Shared module does, and
-- Services/BankHeistService, which requires it plainly, would not load.
local StoreShops: any = nil
pcall(function()
	StoreShops = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("StoreShops"))
end)

-- THE RULES, by kind of place (BankHeist.rules(place)): Escape = s of chase to survive, Reward = $ every clear, Cooldown =
-- s between paid jobs AT THAT PLACE per player (saved: each place has its own quest row), Chase = Missions.ChaseRules
-- stages, Title = the getaway's title on screen.
--   bank: the user's three numbers (2026-11-21: "5:00, $25k / 30 min"; were $5,000 / 900 s, the user's "5k every 15 min",
--     and 120 s, this session's) and title ("instead of bank job say bank rob"). Chase: LOSE THEM's ladder, this session's
--     choice (not the user's): stage 1, a stage stronger every 40 s up to stage 3 (reached at 1:20, then held to the end of
--     the 5:00), 8 s of grace.
--   store: the user's typed numbers ("lets do 2 min for stores, every 10 min for 5k"); the same ladder for now (stage 3
--     from 1:20 to the end of the 2:00) and the title are this session's. Since v9 the list holds a store
--     (`downtown1`): its quest row `bankjob_downtown1` reads this row.
--     STORES 2 2026-11-23: FullBonus = what ALL of a shop's N items pay, as a share of Reward (the user: "if you
--     collect up to all the items you get 50% more of whatever we set"); fewer pay the same share each (BankHeist.pay).
BankHeist.Rules = {
	-- BANK CHASE 2026-11-24 (the user: "no matter the person bank chases should scale up to 4 stars at last 2 mins"): a stage
	-- stronger every 45 s from stage 1, stage 5 (EXTREME 1 = 4 stars) from 3:00 to the end of the 5:00, for every player and car
	-- (was to = 3, every = 40: HARD 2 from 1:20). The ladder's steps are this session's; a store's row is unchanged.
	-- BANK CHASE 2026-11-24 (later; the user: "the timer and end delay are too slow", "like a maxed caar bank chase is impossible for me
	-- to get caught"): ownFrom = 5: from stage 5 (3:00) the police are EXTREME's own as a free EXTREME chase has them at its level 1
	-- (Missions.ChaseRules.difficulty): its units, speed, catch-up and its caught bar 0.9 + 0.4 + 0.75 s, the same for every car
	-- (the stage row's Timers x Bar gave a stock car 2.6 s and a maxed car 3.5 s). Stages 1 .. 4 keep the row's numbers.
	bank = { Escape = 300, Reward = 25000, Cooldown = 1800, Chase = { from = 1, to = 5, every = 45, grace = 8, ownFrom = 5 }, Title = "BANK ROB" },
	store = { Escape = 120, Reward = 5000, Cooldown = 600, FullBonus = 1.5, Chase = { from = 1, to = 3, every = 40, grace = 8 }, Title = "STORE ROB" },
} :: { [string]: any }

-- THE COURSE, shared: the tables from here to PostTop are the default every place uses (today's Downtown bank, the
-- builder's one floor plan); a place's row may carry its own table of the same name instead.
-- the building, porch included: leaving this box with the diamond starts the getaway
BankHeist.Bounds = { u0 = -21.5, u1 = 21.5, d0 = 3.2, d1 = 76, y0 = -4, y1 = 18 }
BankHeist.Hall = { u0 = -19.5, u1 = 19.5, d0 = 35, d1 = 62 } -- where beams can touch you
BankHeist.Start = { u = -13.5, d = 30, face = 0 } -- the lobby, in front of the hall's door: where a touched beam puts you
BankHeist.Diamond = { u = -8, y = 5.5, d = 68.5, reach = 4.5, serverReach = 9, size = 1.5 }
-- s from the hall's door to the diamond a player cannot beat on foot (server: a take sooner is refused). Every bank's;
-- since v9 the server reads it per place (`place.MinRun`, filled in by BankHeist.add: this number, or a store's own)
BankHeist.MinRun = 4
BankHeist.Body = { radius = 0.9, tall = 5.3 } -- the player against a beam: a standing post this wide and tall
BankHeist.Beam = { radius = 0.12, color = Color3.fromRGB(255, 40, 40), hitColor = Color3.fromRGB(255, 255, 255) }
BankHeist.Near = 170 -- studs from the bank inside which a client draws the beams at all
-- which place a client draws (Controllers/BankHeistController: one at a time, the nearest within Near of the camera),
-- this session's numbers: looked at every PickEvery s; while the camera is still within Near of the place it draws,
-- another takes over only when it is nearer by Swap studs (so standing midway between two never flips back and forth)
BankHeist.PickEvery = 0.5
BankHeist.Swap = 20
-- HALO ROBBERY 2026-11-25 BEGIN: A BANK'S EIGHT ROOM LAMPS, held once here for a place whose row says `clientLamps = true`
-- (Halo City's): its building lays no Light (the phone light cap round Halo City), so Controllers/BankHeistController
-- makes these, while it draws the place, as the builder lays them in every other bank: down cones from the ceiling
-- (SpotLight, Face Bottom, no shadows), at (u, y over the floor, d) of the place's frame, the cone's whole angle, range,
-- brightness; `cool` = the hall's and the vault's colour, else the lobby's warm one. The numbers are the bank builder's own
-- B.lamps (backups/2026-11-20-garage-bank/build_garage_bank.lua v4; y = its ceiling 16.6 - 0.2 - the floor 2.3), so the
-- course reads under the same light as in the five standing banks. A row without `clientLamps` never reads this table.
BankHeist.RoomLamps = {
	Warm = Color3.fromRGB(255, 244, 226),
	Cool = Color3.fromRGB(210, 220, 255),
	List = {
		{ u = -9.75, y = 14.1, d = 23.25, angle = 74, range = 26, bright = 1.6 }, -- the lobby
		{ u = 9.75, y = 14.1, d = 23.25, angle = 74, range = 26, bright = 1.6 },
		{ u = 16.5, y = 14.1, d = 23, angle = 38, range = 22, bright = 1.2 }, -- over the desk's staff side: the sleeping clerk
		{ u = -13.25, y = 14.1, d = 48.5, angle = 58, range = 26, bright = 0.9, cool = true }, -- the three lanes
		{ u = 0, y = 14.1, d = 48.5, angle = 58, range = 26, bright = 0.9, cool = true },
		{ u = 13.25, y = 14.1, d = 48.5, angle = 58, range = 26, bright = 0.9, cool = true },
		{ u = -8, y = 14.1, d = 68.5, angle = 54, range = 26, bright = 1.3, cool = true }, -- the vault: over the item
		{ u = 8, y = 14.1, d = 68.5, angle = 54, range = 26, bright = 0.9, cool = true }, -- and by its door
	},
}
-- HALO ROBBERY 2026-11-25 END

BankHeist.Lanes = {
	{ u0 = -19.5, u1 = -7 }, -- west: north from the lobby door
	{ u0 = -6, u1 = 6 }, -- middle: back south
	{ u0 = 7, u1 = 19.5 }, -- east: north to the vault's door
}

BankHeist.Lasers = {
	{ kind = "bar", lane = 1, d = 40, y = 1.2 },
	{ kind = "rise", lane = 1, d = 46, y0 = 0.4, y1 = 8.4, period = 3.0, phase = 0 },
	{ kind = "sweep", lane = 1, d0 = 49.5, d1 = 54.5, y = 1.2, period = 2.4, phase = 0 },
	{ kind = "post", lane = 2, d = 54, period = 2.6, phase = 0 },
	{ kind = "blink", lane = 2, d = 49, ys = { 1.2, 3.4, 5.6 }, on = 1.5, off = 1.5, phase = 0 },
	{ kind = "post", lane = 2, d = 44, period = 2.0, phase = 0.5 },
	{ kind = "blink", lane = 3, d = 41.5, ys = { 1.2, 3.4, 5.6 }, on = 1.4, off = 1.2, phase = 0.3 },
	-- the last stretch, eased (2026-11-21, user: "for bank the lasers at the very end are too hard"). Each was:
	--   rise d 49 period 2.4 (0.85 s to get under it); posts d 53 and d 56 period 2.2 (10 studs/s across, 0.96 studs to
	--   stand between them); bar d 59.5. Now slower (3.4 s), further apart, 1.46+ studs to stand between any two.
	--   (That made rise d 49, posts d 52.5 and 56.8, bar d 60.3: the second post was asked for at 57, but from there to the
	--   bar at 60.3 was 1.26 to stand.)
	-- Then lane 3 moved south (2026-11-21, user: "for the bank at the very end theres a laser too close to the  door"):
	--   blink d 44 -> 41.5, rise 49 -> 45.7, posts 52.5 -> 49.2 and 56.8 -> 53.5, bar 60.3 -> 57. The bar at 60.3 left no
	--   room to stand between it and the vault's wall (d 62): -0.22, so a jump landed in the beam beside the doorway, and the
	--   vault door's leaf swung into the hall crossed that beam. Now the bar is 5.0 from that wall, as the first bar (d 40)
	--   is from the lobby's (d 35): 3.08 to stand, the leaf 0.57 short of the beam at both doors. The last four keep their
	--   spacing (3.5, 4.3, 3.5); blink -> rise is 4.2 (was 5.0): the blink can't go further south, its west emitter housing
	--   (0.8 across) sits on LaneWall2's east face, which runs d 41 .. 62.
	{ kind = "rise", lane = 3, d = 45.7, y0 = 0.4, y1 = 8.4, period = 3.4, phase = 0.5 },
	{ kind = "post", lane = 3, d = 49.2, period = 3.4, phase = 0 },
	{ kind = "post", lane = 3, d = 53.5, period = 3.4, phase = 0.5 },
	{ kind = "bar", lane = 3, d = 57.0, y = 1.2 },
}
BankHeist.PostTop = 14.3 -- an upright beam's height = the rooms' ceiling above the floor (was 12; its top emitter sits on it)

-- the emitter housings at both ends of every beam (2026-11-21, user: "also on left and right side have a little part where
-- the lazers come out from"): a dark box against the wall / floor / ceiling, a lens on its inner face in the beam's colour.
-- Drawn by each client with its beams (Controllers/BankHeistController); 4 parts a beam.
BankHeist.Emitter = {
	across = 0.8, -- the box, square across the beam
	depth = 0.45, -- the box, along the beam (its back against the wall)
	lens = 0.36, -- the lens disc's width
	lensDepth = 0.08, -- the lens disc's thickness
	color = Color3.fromRGB(30, 32, 36),
	material = Enum.Material.Metal,
	lensOff = Color3.fromRGB(70, 14, 14), -- a lens while its beam is off (SmoothPlastic)
}
BankHeist.PostInset = 0.8 -- how near a lane's wall an upright beam comes

---------------------------------------------------------------------------------------------------------------------
-- THE STORE KIT (v9): the floor every store shares (the builder backups/2026-11-20-garage-bank/build_stores.lua
-- builds exactly this room; tools/store_check.lua measures the built room against these numbers), and the courses.
-- A place row with `course = "<key of Store.Courses>"` takes every table it leaves out from here (BankHeist.add).
-- The frame as a bank's: u to the right of someone facing the door from the street, d into the shop from the
-- sidewalk's inner edge, y up from the shop's floor.
--
--        d 25.5 +---------------------------------------------+  back wall (shelves along it)
--               |                  THE TURN                   |
--        d 21   |   aisle 1          +---+        aisle 2     |
--               |   walked           | s |        walked      |
--               |   north            | h |        back        |
--               |   (lane 1)         | e |        south       |
--               |                    | l |        (lane 2)    |
--               |                    | f |                    |
--               |                    |   |     [safe + ITEM]  |  the cashier's cage: u 7, d 12
--        d 9    |- - lobby line - - -|   |                    |
--        d 8.5  |                    +---+=== counter + glass=|  (glass to the ceiling: no way through)
--               |      ENTRANCE (the engine's "lobby")        |
--        d 4    +------[door]---------------------------------+  front wall, the kit's shop front outside it
--              u -13   -6.25..-2.25  -1   1                  13
--
-- The only way to the item is up aisle 1, round the shelf wall's far end and back down aisle 2. Out again the same
-- way (the beams are off while the item is carried).
-- WHOSE: the plan (one room, two aisles round a shelf wall, the item at the near end of aisle 2 closed off from the
-- entrance) is the planning session's; every number here is the builder's (the agent that wrote v9), fitted to the
-- city's kit (its shop-front pieces are 15 and 7.5 wide and 15 tall, its door 4 x 7.5).
---------------------------------------------------------------------------------------------------------------------
BankHeist.Store = {
	-- the building's box: leaving it with the item starts the getaway (d 2 = the shop front's face: one step out of
	-- the door is out; y 14 = under the roof's top, so nobody on the roof is "inside")
	Bounds = { u0 = -15.5, u1 = 15.5, d0 = 2, d1 = 27, y0 = -4, y1 = 14 },
	-- where beams can touch you. d0 - 1 = THE LOBBY LINE (d 9): south of it is the entrance, the engine's "lobby"
	-- (Services/BankHeistService: a take counts MinRun s from the last moment a body stood there). The counter and its
	-- glass stand d 6.3 .. 9.0, so everywhere a body can stand in the entrance (on the counter's top too) is south of
	-- the line, and everywhere in the cage is north of it.
	Hall = { u0 = -13, u1 = 13, d0 = 10, d1 = 25.5 },
	Lanes = {
		{ u0 = -13, u1 = -1 }, -- aisle 1: north from the entrance (the west wall .. the shelf wall)
		{ u0 = 1, u1 = 13 }, -- aisle 2: back south to the cage (the shelf wall .. the east wall)
	},
	Start = { u = -7, d = 6.5, face = 0 }, -- the entrance, in front of aisle 1: where a touched beam puts you
	-- the item, over the safe in the cage. reach 3.5 (a bank's 4.5): from the entrance's floor the nearest a body
	-- comes is 6.6, standing on the counter against the glass 4.6, so the entrance never asks for it; serverReach 6
	-- (a bank's 9): nothing in aisle 1 is nearer than 8.
	Diamond = { u = 7, y = 4, d = 12, reach = 3.5, serverReach = 6, size = 1.2 },
	PostTop = 10, -- the shop's ceiling over its floor
	-- s. The shortest way on foot from the lobby line to the first spot within serverReach of the item (up aisle 1
	-- hugging the shelf wall, round its end, a little way back down aisle 2) is 22.9 studs on tools/heist_check.lua's
	-- grid: 1.43 s at 16 studs/s, and never under 1.32 s (that check finds the way itself and holds MinRun to it:
	-- not over the 1.32, not under 0.7 of the 1.43). 1.1 is 0.77 of it, as a bank's 4 is of its own 5.2. With the
	-- lasers on, that check's walker takes 3.5 s at the very least and 6.6 s on average.
	MinRun = 1.1,
	-- the alarm's red lamp (BankHeist.lamp): a light without shadows shines through walls, so it hangs in the room's
	-- middle and reaches no further than the nearest outer wall face (the back wall's, 12.0 away; the shop front's
	-- 12.5; the side walls' 15): nothing outside is lit. (Upward it reaches through the roof slab, 6.3 over its top:
	-- there is nothing there but the roof itself, seen only from the air.)
	Lamp = { u = 0, y = 6, d = 14.5, Range = 11.5 },
	-- the alarm's sound at a store (the planning session's numbers; a bank's are Alarm.Sound's 40 / 170, which would
	-- play at full volume across the street from a shop this small): full within Min studs of the lamp (the shop), silent
	-- from Max. The controller reads place.Sound if a place has one.
	Sound = { Min = 12, Max = 60 },
	-- WHERE A BEAM CAN GO (a level beam's housings need a wall behind both ends, 0.4 either side of the beam: the
	-- shelf wall runs d 8.5 .. 21): aisle 1 d 10.02 (clear of the lobby line by a body) .. 20.6; aisle 2 d 16.45
	-- (clear of every spot the item can be taken from) .. 20.6. 3.44 between two beams leaves 1.4 to stand.
	-- EACH STORE ITS OWN IDEA (the user's rule: new content is never 1:1), 5 lasers of the kinds that exist. A low
	-- bar is hopped at once; what takes time is waiting for a level (a rising bar) or for the dark (a gate), so each
	-- course's pace is set by those (tools/heist_check.lua's walker: 6 .. 9 s from the lobby line to the item).
	Courses = {
		-- MINI MART: THE SCANNER. Scan lines: a low one sliding along the floor to hop, then tall scans that run floor
		-- to ceiling and back: walk under each while it is up. The two in aisle 1 scan half a turn apart (one is up
		-- while the other is down), so there is a wait between them in the pocket.
		minimart = {
			item = "cashbag", -- a tied sack of cash, a coin at its foot
			Lasers = {
				-- aisle 1, walked north
				-- 1: THE FLOOR SCAN: a low bar sliding a stud and back: hop it.
				{ kind = "sweep", lane = 1, d0 = 11.4, d1 = 12.4, y = 1.2, period = 2.2, phase = 0 },
				-- 2: PRICE CHECK: a bar scanning floor to ceiling: under it while it is up.
				{ kind = "rise", lane = 1, d = 15.9, y0 = 0.4, y1 = 8.4, period = 3.8, phase = 0 },
				-- 3: THE SECOND SCAN, half a turn behind the first.
				{ kind = "rise", lane = 1, d = 19.4, y0 = 0.4, y1 = 8.4, period = 3.8, phase = 0.5 },
				-- aisle 2, walked south
				-- 4: THE SLOW SCAN: the same, slower.
				{ kind = "rise", lane = 2, d = 20.2, y0 = 0.4, y1 = 8.4, period = 4.2, phase = 0.25 },
				-- 5: THE LINE: a still low bar in front of the cage: hop it.
				{ kind = "bar", lane = 2, d = 16.6, y = 1.2 },
			},
		},
		-- PAWN SHOP: THE BARS. Upright beams, as the bars of the broker's cage, drifting slowly across the aisles: pass
		-- on the side each has left. Between them THE SHUTTERS: heavy bars coming down and going up, slower than any
		-- other store's (6 s and more a turn): wait for the gap.
		-- (v10: RE-FITTED to the pawn shop's own floor, BankHeist.Store.Floors.pawn: lane 1 = the corridor along the right
		-- wall, 5 wide, lane 2 = the back room, 20 wide, walked back toward the street to the display case. The same
		-- idea; every d and period is the v10 agent's. Were, on the Mini Mart's floor (data only, never built): posts d
		-- 11.2 / 19.6 / 20.2 period 5, rises d 15.4 period 6 and d 16.6 period 6.4.)
		pawn = {
			item = "goldbar", -- three small gold bars, stacked
			Lasers = {
				-- the corridor: a bar of the cage drifting across (1 stud/s), THE SHUTTER, another bar drifting the other way
				{ kind = "post", lane = 1, d = 11.5, period = 7, phase = 0 },
				{ kind = "rise", lane = 1, d = 16, y0 = 0.4, y1 = 8.4, period = 5, phase = 0.2 },
				{ kind = "post", lane = 1, d = 21, period = 7, phase = 0.5 },
				-- the back room: one long bar drifting across the whole 20 studs, then THE LAST SHUTTER before the case
				{ kind = "post", lane = 2, d = 23.6, period = 8, phase = 0.25 },
				{ kind = "rise", lane = 2, d = 20.1, y0 = 0.4, y1 = 8.4, period = 5, phase = 0.6 },
			},
		},
		-- JEWELER: THE SHOWCASE. Blinking gates, as a showcase's lights: through each while it is dark. One slow lift
		-- between the first two; the last two take turns (one dark while the other is lit).
		-- (v10: RE-FITTED to the jeweler's own floor, BankHeist.Store.Floors.jeweler: lane 1 = the left aisle, lane 2 = the
		-- right aisle after the step across, both walked away from the door. The same idea; every d is the v10 agent's.
		-- Were, on the Mini Mart's floor (data only): gates d 11.2 / 19.6 / 20.2 / 16.6, the lift d 15.4.)
		jeweler = {
			item = "ringbox", -- an open ring box, a gold ring with a stone in it
			Lasers = {
				-- the left aisle: SPARKLE (a gate), THE LIFT (a slow rising bar), SPARKLE again, out of step
				{ kind = "blink", lane = 1, d = 10.5, ys = { 1.2, 3.4, 5.6 }, on = 1.5, off = 1.5, phase = 0 },
				{ kind = "rise", lane = 1, d = 14, y0 = 0.4, y1 = 8.4, period = 4, phase = 0 },
				{ kind = "blink", lane = 1, d = 17.5, ys = { 1.2, 3.4, 5.6 }, on = 1.5, off = 1.5, phase = 0.5 },
				-- the right aisle: TWO GATES THAT TAKE TURNS
				{ kind = "blink", lane = 2, d = 21.5, ys = { 1.2, 3.4, 5.6 }, on = 2, off = 1.6, phase = 0 },
				{ kind = "blink", lane = 2, d = 24.95, ys = { 1.2, 3.4, 5.6 }, on = 2, off = 1.6, phase = 0.5 },
			},
		},
		-- (v10) THE NEW KINDS OF SHOP, each on its own floor (BankHeist.Store.Floors), each its own idea:
		-- CHIP EXCHANGE (Jackpot City): THE TABLE. The croupier's rake along the floor, the wheel turning (a slow
		-- lift), the ball rolling across the right aisle, the dealer's lamp, the last chip on the booth's step.
		chips = {
			item = "lucky7", -- a gold seven on a black stand
			Lasers = {
				{ kind = "sweep", lane = 1, d0 = 12, d1 = 14, y = 1.2, period = 1.8, phase = 0 },
				{ kind = "rise", lane = 1, d = 18, y0 = 0.4, y1 = 8.4, period = 4, phase = 0 },
				{ kind = "post", lane = 2, d = 21, period = 5, phase = 0.5 },
				{ kind = "blink", lane = 2, d = 16, ys = { 1.2, 3.4, 5.6 }, on = 1.2, off = 1.6, phase = 0 },
				{ kind = "bar", lane = 3, d = 13.5, y = 1.2 },
			},
		},
		-- SURF SHOP (Coral Key): THE BREAK. One room, every beam wall to wall: the shore break to hop, a set of two waves
		-- (slow lifts, the second a beat behind), and a surfer paddling across the whole room.
		surf = {
			item = "surfboard", -- a small gold board standing on its fin
			Lasers = {
				{ kind = "sweep", lane = 1, d0 = 11.2, d1 = 12.4, y = 1.2, period = 2.6, phase = 0 },
				{ kind = "rise", lane = 1, d = 15.9, y0 = 0.4, y1 = 8.4, period = 6, phase = 0 },
				{ kind = "rise", lane = 1, d = 19.4, y0 = 0.4, y1 = 8.4, period = 6, phase = 0.3 },
				{ kind = "post", lane = 1, d = 22.9, period = 6, phase = 0.3 },
			},
		},
		-- FISH MARKET (Neon Harbor): THE ICE LINE. The freezer's light, the conveyor along the floor, the hanging scale,
		-- the freezer's light again, the porter's trolley crossing at the end.
		fish = {
			item = "fish", -- a gold fish on a block of ice
			Lasers = {
				{ kind = "blink", lane = 1, d = 11, ys = { 1.2, 3.4, 5.6 }, on = 2.4, off = 1.5, phase = 0 },
				{ kind = "sweep", lane = 1, d0 = 14.5, d1 = 16.5, y = 1.2, period = 3, phase = 0 },
				{ kind = "rise", lane = 1, d = 20, y0 = 0.4, y1 = 8.4, period = 6, phase = 0.3 },
				{ kind = "blink", lane = 1, d = 24, ys = { 1.2, 3.4, 5.6 }, on = 2.4, off = 1.5, phase = 0.5 },
				{ kind = "post", lane = 1, d = 28, period = 5, phase = 0 },
			},
		},
		-- ELECTRONICS (Neon Harbor): THE SCREENS. Screens flickering (gates), a cable along the floor, the scanner.
		electronics = {
			item = "phone", -- a gold phone on its stand
			Lasers = {
				{ kind = "blink", lane = 1, d = 14, ys = { 1.2, 3.4, 5.6 }, on = 1.3, off = 1.8, phase = 0 },
				{ kind = "sweep", lane = 2, d0 = 20, d1 = 22.5, y = 1.2, period = 2, phase = 0 },
				{ kind = "rise", lane = 2, d = 15.5, y0 = 0.4, y1 = 8.4, period = 4, phase = 0 },
				{ kind = "blink", lane = 3, d = 19, ys = { 1.2, 3.4, 5.6 }, on = 1.4, off = 1.8, phase = 0.5 },
			},
		},
		-- SKI RENTAL (Summit City): THE LIFT. The groomer along the floor, the chairlift's bar, the rack's step, the
		-- swinging gate at the rental counter.
		ski = {
			item = "skis", -- a pair of gold skis crossed, with their poles
			Lasers = {
				{ kind = "sweep", lane = 1, d0 = 13, d1 = 15, y = 1.2, period = 2.4, phase = 0 },
				{ kind = "rise", lane = 2, d = 17, y0 = 0.4, y1 = 8.4, period = 4, phase = 0 },
				{ kind = "bar", lane = 3, d = 16, y = 1.2 },
				{ kind = "post", lane = 4, d = 18.5, period = 5.5, phase = 0 },
			},
		},
		-- AVIATOR SUPPLY (Cloud Nine): THE RUNWAY. Runway lights (gates) at both ends, the windsock's lift, the
		-- propeller crossing the middle bay.
		aviator = {
			item = "compass", -- a gold compass, open
			Lasers = {
				{ kind = "blink", lane = 1, d = 10.5, ys = { 1.2, 3.4, 5.6 }, on = 1.2, off = 1.5, phase = 0 },
				{ kind = "rise", lane = 1, d = 14.2, y0 = 0.4, y1 = 8.4, period = 4, phase = 0 },
				{ kind = "post", lane = 2, d = 19.5, period = 4.2, phase = 0.5 },
				{ kind = "blink", lane = 3, d = 24.7, ys = { 1.2, 3.4, 5.6 }, on = 1.9, off = 1.5, phase = 0.3 },
			},
		},
	} :: { [string]: any },
}

---------------------------------------------------------------------------------------------------------------------
-- THE STORES' OWN FLOORS (v10): for every new store, the tables a store row would otherwise take from BankHeist.Store
-- (the Mini Mart's), written for the room backups/2026-11-20-garage-bank/build_stores.lua builds from that folder's
-- store_floors.lua (tools/store_floor_check.lua holds the two to each other number for number). A row names one by
-- `floor`. The frame is every store's: u across the shop, d into it from the sidewalk's inner edge, y over its floor;
-- the room is u -13 .. 13, d 4 .. its back wall, 10 tall; the lobby line is d 9 in every one (Hall.d0 - 1).
--   Lanes    the aisles in the order they are walked (each a strip u0 .. u1 between two walls, along d)
--   Hall     where beams can touch you: the room north of the lobby line
--   Bounds   the building: leaving it with the item starts the getaway (d 2 = the shop front's face, as the Mini Mart's)
--   Start    where a touched beam puts you: the entrance, in front of the first aisle
--   Diamond  the item's spot, over its plinth (top 2.6); reach 3.5, the server's 6 (a store's)
--   MinRun   s: under the shortest way on foot from the lobby line to the server's reach of the item at 16 studs/s
--            (tools/store_floor_check.lua finds the way on its grid and holds MinRun to 0.7 .. 0.92 of it; each is about
--            0.77 of it, as the Mini Mart's and every bank's)
--   Lamp     the alarm's red lamp: its spot and a range that ends inside the nearest outer wall face
-- WHOSE: every floor and number is the v10 agent's (contract Y, 2026-11-22).
---------------------------------------------------------------------------------------------------------------------
local function floorOf(t: any): any
	t.Hall = { u0 = -13, u1 = 13, d0 = 10, d1 = t.depth }
	t.Bounds = { u0 = -15.5, u1 = 15.5, d0 = 2, d1 = t.depth + 1.5, y0 = -4, y1 = 14 }
	t.Diamond = { u = t.item.u, y = 4, d = t.item.d, reach = 3.5, serverReach = 6, size = 1.2 }
	t.Start.face = 0
	t.PostTop = 10
	t.depth, t.item = nil, nil
	return t
end
BankHeist.Store.Floors = {
	-- PAWN SHOP: the corridor along the right wall, then the back room walked back to the display case in its middle
	pawn = floorOf({ depth = 30, Lanes = { { u0 = 8, u1 = 13 }, { u0 = -13, u1 = 7 } }, Start = { u = 10.5, d = 6.5 }, item = { u = -3, d = 15.5 }, MinRun = 1.35, Lamp = { u = -3, y = 6, d = 18, Range = 11.5 } }),
	-- CHIP EXCHANGE: THE SPIRAL: up the left aisle, behind the booth, down the right aisle, into the booth to its window
	chips = floorOf({ depth = 30, Lanes = { { u0 = -13, u1 = -7 }, { u0 = 7, u1 = 13 }, { u0 = -6, u1 = 6 } }, Start = { u = -10, d = 6.5 }, item = { u = 0, d = 18.5 }, MinRun = 2.4, Lamp = { u = 0, y = 6, d = 16, Range = 12 } }),
	-- SURF SHOP: ONE ROOM, the board rack at the back
	surf = floorOf({ depth = 30, Lanes = { { u0 = -13, u1 = 13 } }, Start = { u = -4.25, d = 6.5 }, item = { u = 0, d = 27.6 }, MinRun = 0.6, Lamp = { u = 0, y = 6, d = 17, Range = 12 } }),
	-- FISH MARKET: THE ICE AISLE between two glass-covered ice counters, the catch at its end
	fish = floorOf({ depth = 36, Lanes = { { u0 = -5, u1 = 5 } }, Start = { u = -1.5, d = 6.5 }, item = { u = 0, d = 33.5 }, MinRun = 0.85, Lamp = { u = 0, y = 6, d = 21, Range = 12 } }),
	-- ELECTRONICS: THREE AISLES, up, down and up to the display at the back right
	electronics = floorOf({ depth = 32, Lanes = { { u0 = -13, u1 = -5 }, { u0 = -4, u1 = 4 }, { u0 = 5, u1 = 13 } }, Start = { u = -9, d = 6.5 }, item = { u = 9.5, d = 29.5 }, MinRun = 2.7, Lamp = { u = 0, y = 6, d = 18, Range = 12 } }),
	-- SKI RENTAL: FOUR RACKS, up, down, up, down to the rental counter at the front right
	ski = floorOf({ depth = 26, Lanes = { { u0 = -13, u1 = -7.25 }, { u0 = -6.25, u1 = -0.5 }, { u0 = 0.5, u1 = 6.25 }, { u0 = 7.25, u1 = 13 } }, Start = { u = -10, d = 6.5 }, item = { u = 10.1, d = 12 }, MinRun = 1.6, Lamp = { u = 0, y = 6, d = 15, Range = 11.5 } }),
	-- JEWELER: THE DOG-LEG: up the left aisle, a step across, up the right aisle to the vault case
	jeweler = floorOf({ depth = 32, Lanes = { { u0 = -13, u1 = -3 }, { u0 = 1, u1 = 13 } }, Start = { u = -8, d = 6.5 }, item = { u = 7, d = 29.5 }, MinRun = 1.05, Lamp = { u = 0, y = 6, d = 19.5, Range = 12 } }),
	-- AVIATOR SUPPLY: THE STAIRS: three bays, each a step right of the last
	aviator = floorOf({ depth = 32, Lanes = { { u0 = -13, u1 = -5 }, { u0 = -4, u1 = 4 }, { u0 = 5, u1 = 13 } }, Start = { u = -9, d = 6.5 }, item = { u = 9, d = 29.5 }, MinRun = 1.1, Lamp = { u = 0, y = 6, d = 20, Range = 12 } }),
} :: { [string]: any }

---------------------------------------------------------------------------------------------------------------------
-- THE PLACES (v8a): an ordered list, one row a place that can be robbed. A NEW BANK OR STORE = ONE ROW HERE.
---------------------------------------------------------------------------------------------------------------------
-- A row needs:
--   id    a short name, never changed once players have robbed it (its quest id and its attribute are made from it)
--   kind  "bank" | "store": a key of BankHeist.Rules
--   name  for the maps (nothing reads it yet)
--   path  the names from Workspace down to its frame part (the builder's Heist.Origin)
--   mark  where its badge goes on the maps (numbers: the map is streamed; nothing reads it yet but Downtown's, which
--         UI/MinimapPOI.PLACES holds as its own copy)
-- A row may carry:
--   clerk = true                      the sleeping clerk is built at its lobby desk (Shared/BankClerk)
--   clerkLook = "<key>"               who that clerk is: a key of Shared/BankClerk.Looks (left out = BankClerk.Look,
--                                     Downtown's clerk)
--   item = { kind = "diamond" }       what is on the podium (Controllers/BankHeistController ITEMS: diamond, chips,
--                                     pearl; a store's: cashbag, goldbar, ringbox; left out: its course's item, or
--                                     with no course the diamond)
--   Lasers, Lanes, Hall, Bounds, Start, Diamond, PostTop    its own course (the shared table of that name if left out)
--   shop = "<key>"                    (STORES 2 2026-11-23, every store today) a key of Shared/StoreShops.Shops: a real
--                                     shop (N things on shelves, a guard): no lasers, no podium item; `N` is filled in
--   course = "<key>"                  (v9, a store) a key of BankHeist.Store.Courses: its Lasers and its item are
--                                     that course's, and every other table it leaves out is BankHeist.Store's (the
--                                     store kit's floor), not the bank's. A row naming a course that is not there
--                                     is refused.
--   MinRun                            (v9) s from its lobby to its item nobody can beat on foot (left out:
--                                     BankHeist.Store.MinRun with a course, else BankHeist.MinRun)
--   Lamp = { u, y, d, Range }         (v9) the alarm lamp's own spot and reach (left out: BankHeist.Store.Lamp with
--                                     a course; else none: BankHeist.lamp gives the hall's middle, 9 up, Alarm.Lamp.Range)
--   root  (checks only) the Instance the path starts at instead of Workspace
-- Filled in for every row by BankHeist.add (so a new row needs only the five above):
--   mission    its quest id in Missions.Config: "bankjob_" .. id. DOWNTOWN'S IS "bankjob" AND NEVER CHANGES (it is in
--              players' saved profiles: profile.missions.done / last).
--   readyAttr  the player attribute holding the server time it is ready again (nil = ready now): "BankReadyAt_" .. id.
--              Downtown's is "BankReadyAt" (UI/MinimapPOI reads it for the Downtown bank's badge).
--   reach      studs from its frame part within which a body can be inside its Bounds at all (the far corner + 1):
--              the server's cheap first test per player (BankHeist.placeAt)
BankHeist.Places = {
	{
		id = "downtown",
		kind = "bank",
		name = "DOWNTOWN BANK",
		mission = "bankjob", -- (never changes: saved profiles)
		readyAttr = "BankReadyAt", -- (never changes: UI/MinimapPOI)
		path = { "Map", "GarageBank", "Bank", "Heist", "Origin" },
		clerk = true,
		item = { kind = "diamond" },
		mark = Vector3.new(-368.5, 2.3, 102.0), -- its front door (UI/MinimapPOI.PLACES Bank)
	},
	-- v8b (2026-11-21, user: "make sure to add the quests, and banks/stores in each city ive said it many times", "make
	-- it vary per city so 1 bank, and 1-3 stores per city"): A BANK IN JACKPOT CITY AND ONE IN CORAL KEY. The same
	-- building in each city's own look (the builder's B.banks / B.styles), standing in Workspace.Map.Banks.<id>.Bank;
	-- `mark` = its front door = its frame * (0, 0, -10) (jackpot's frame (360, 2.3, -5626), front EAST; coral's
	-- (7329, 2.3, 6090), front NORTH: tools/place_check.lua checks both against the built bank). A row whose building
	-- is not in the map yet does nothing (its frame part is not there: BankHeist.origin gives nil).
	-- v8c (2026-11-21, user: "Yes, own courses"): each has its own course, item and clerk (the header's "EACH NEW BANK
	-- ITS OWN CONTENT"). Lanes, Hall, Bounds, Start, Diamond (the item's spot) and PostTop are the shared tables: the
	-- same building. Each course has its floor notes in tools/heist_check.lua PLANS. WHOSE: the two ideas ("the casino
	-- floor": rhythm, blinking gates in runs, sweeps; "the tide": slow rising bars, wide upright beams drifting across)
	-- are the planning session's; every laser, number and name below is the builder's (the agent that wrote v8c),
	-- fitted by the check's walker to Downtown's time (12.7 s from the lobby door to the item on average).
	{
		id = "jackpot",
		kind = "bank",
		name = "JACKPOT BANK",
		path = { "Map", "Banks", "jackpot", "Bank", "Heist", "Origin" },
		clerk = true,
		clerkLook = "croupier",
		item = { kind = "chips" }, -- a stack of gold casino chips
		mark = Vector3.new(350.0, 2.3, -5626.0),
		-- THE CASINO FLOOR. Everything keeps one time: a bar of 2.4 s, four beats of 0.6 s, counted on the shared server
		-- clock (so a gate's `phase` says where in the bar it goes dark: lit while (t / (on + off) + phase) % 1 < on /
		-- (on + off)). Eight gates (three beams each, as Downtown's), two sweeps, one upright beam: 11 lasers.
		Lasers = {
			-- lane 1, walked north. THE MARQUEE: three gates 4 apart going dark one after the other, away from the door,
			-- 0.3 s apart (dark from 0.0, 0.3, 0.6 s of the bar; 1.2 s lit, 1.2 s dark each).
			-- 1: wait in front of it for the dark, then walk: the dark runs ahead of you through all three.
			{ kind = "blink", lane = 1, d = 40, ys = { 1.2, 3.4, 5.6 }, on = 1.2, off = 1.2, phase = 0.5 },
			-- 2: keep walking with the light (or stand in the 2-stud pocket behind gate 1 for its next dark).
			{ kind = "blink", lane = 1, d = 44, ys = { 1.2, 3.4, 5.6 }, on = 1.2, off = 1.2, phase = 0.375 },
			-- 3: the same again: the third light of the run.
			{ kind = "blink", lane = 1, d = 48, ys = { 1.2, 3.4, 5.6 }, on = 1.2, off = 1.2, phase = 0.25 },
			-- 4: THE RAKE: a low bar sliding 4 studs up the lane and back once a bar: jump it as it comes to you.
			{ kind = "sweep", lane = 1, d0 = 51.5, d1 = 55.5, y = 1.2, period = 2.4, phase = 0 },
			-- lane 2, walked south. RED AND BLACK: two gates that take turns, a whole bar each (2.4 s lit, 2.4 s dark,
			-- one dark while the other is lit).
			-- 5: RED: step through while it is dark, into the pocket between the two.
			{ kind = "blink", lane = 2, d = 54.5, ys = { 1.2, 3.4, 5.6 }, on = 2.4, off = 2.4, phase = 0.5 },
			-- 6: BLACK: wait in the pocket until red lights behind you: black goes dark at that moment.
			{ kind = "blink", lane = 2, d = 50.5, ys = { 1.2, 3.4, 5.6 }, on = 2.4, off = 2.4, phase = 0 },
			-- 7: THE BALL: an upright beam rolling across the lane and back once a bar (8.7 studs/s): pass behind it.
			{ kind = "post", lane = 2, d = 45.5, period = 2.4, phase = 0.25 },
			-- lane 3, walked north: THE LAST STRETCH. THE REELS: three gates stopping one, two, three, a beat apart
			-- (dark from 0.0, 0.6, 1.2 s of the bar; 1.1 s lit, 1.3 s dark each).
			-- 8: the first reel: go on its dark; late in it and the next two are dark as you reach them.
			{ kind = "blink", lane = 3, d = 42, ys = { 1.2, 3.4, 5.6 }, on = 1.1, off = 1.3, phase = 11 / 24 },
			-- 9: the second reel, dark a beat after the first (2 studs to stand before and after it).
			{ kind = "blink", lane = 3, d = 46, ys = { 1.2, 3.4, 5.6 }, on = 1.1, off = 1.3, phase = 5 / 24 },
			-- 10: the third reel, a beat after the second.
			{ kind = "blink", lane = 3, d = 50, ys = { 1.2, 3.4, 5.6 }, on = 1.1, off = 1.3, phase = 23 / 24 },
			-- 11: THE LAST RAKE: a low bar sliding 3.5 studs, never nearer the vault's wall than 5.0: jump it; beyond
			-- it there are 3 studs to stand in front of the vault's door.
			{ kind = "sweep", lane = 3, d0 = 53.5, d1 = 57, y = 1.2, period = 2.4, phase = 0.5 },
		},
	},
	{
		id = "coral",
		kind = "bank",
		name = "CORAL KEY BANK",
		path = { "Map", "Banks", "coral", "Bank", "Heist", "Origin" },
		clerk = true,
		clerkLook = "summer",
		item = { kind = "pearl" }, -- a large pearl in an open shell
		mark = Vector3.new(7329.0, 2.3, 6100.0),
		-- THE TIDE. Slow: every rising bar takes 5 s to go up and come down (a bar from y 1 to 11 is over a head, 5.42,
		-- for 2.8 s of it), every upright beam drifts across its lane and back in 6 s (3.6 studs/s; Downtown's fastest
		-- is 10.4). Six rising bars, five upright beams, one sweep: 12 lasers, one beam each.
		Lasers = {
			-- lane 1, walked north. THE SWELL: three bars 4.5 apart, each rising half a second after the one before
			-- it, so the high water rolls away from the door.
			-- 1: wait for the bar to lift over your head, then walk under it.
			{ kind = "rise", lane = 1, d = 40, y0 = 1, y1 = 11, period = 5, phase = 0 },
			-- 2: the swell reaches it half a second later: a short wait in the pocket, then under.
			{ kind = "rise", lane = 1, d = 44.5, y0 = 1, y1 = 11, period = 5, phase = 0.9 },
			-- 3: and again: walk at the swell's pace and none of the three comes down on you.
			{ kind = "rise", lane = 1, d = 49, y0 = 1, y1 = 11, period = 5, phase = 0.8 },
			-- 4 and 5: THE TWIN PILINGS: two upright beams drifting across the lane together, 2.6 apart: one wide
			-- thing to go round. Wait until the pair has drifted off your line, then pass behind it.
			{ kind = "post", lane = 1, d = 54, period = 6, phase = 0 },
			{ kind = "post", lane = 1, d = 54, period = 6, phase = 0.12 },
			-- lane 2, walked south.
			-- 6: THE DEEP: a bar that sinks to the floor and lifts less high (y 0.4 .. 9.4): the shortest level of
			-- the course (2.2 s over a head in every 5): wait for it.
			{ kind = "rise", lane = 2, d = 53.5, y0 = 0.4, y1 = 9.4, period = 5, phase = 0.35 },
			-- 7: THE BUOY: one upright beam drifting across: pass on the side it has left.
			{ kind = "post", lane = 2, d = 49, period = 6, phase = 0.5 },
			-- 8: THE UNDERTOW: a low bar creeping 3.5 studs along the floor and back (1.2 studs/s): jump it.
			{ kind = "sweep", lane = 2, d0 = 41.5, d1 = 45, y = 1.2, period = 6, phase = 0 },
			-- lane 3, walked north: THE LAST STRETCH.
			-- 9: the tide again: wait for the level, walk under.
			{ kind = "rise", lane = 3, d = 43, y0 = 1, y1 = 11, period = 5, phase = 0.4 },
			-- 10 and 11: DRIFTWOOD: two upright beams 4 apart drifting the same way, the second a second behind the
			-- first: follow the first one's wake past both (2 studs to stand between them).
			{ kind = "post", lane = 3, d = 47.5, period = 6, phase = 0.25 },
			{ kind = "post", lane = 3, d = 51.5, period = 6, phase = 0.4 },
			-- 12: THE LAST WAVE, 5.0 from the vault's wall: 3.5 studs to stand in front of it while it lifts, 3 beyond
			-- it in front of the vault's door.
			{ kind = "rise", lane = 3, d = 57, y0 = 1, y1 = 11, period = 5, phase = 0.1 },
		},
	},
	-- v9 (2026-11-21, user: "make it vary per city so 1 bank, and 1-3 stores per city"; "Yes, start stores"): THE
	-- FIRST STORE, Downtown's MINI MART, on the lot the walk-in garage stood on (the builder's S.stores row
	-- `downtown1`: frame (-132, 1.1, 292), front WEST, on the east sidewalk of the street at x -147). `mark` = its
	-- front door = its frame * (-4.25, 0, -2.5). The floor is the store kit's (BankHeist.Store), the lasers and the
	-- item its course's. Until its building is in the map this row does nothing (no frame part: BankHeist.origin
	-- gives nil); its quest row `bankjob_downtown1` is made all the same (Missions.Config: one per place).
	{
		id = "downtown1",
		kind = "store",
		name = "MINI MART",
		path = { "Map", "Stores", "downtown1", "Store", "Heist", "Origin" },
		shop = "minimart", -- STORES 2 2026-11-23 (was course = "minimart": the laser course)
		mark = Vector3.new(-129.5, 1.1, 287.75),
	},
	-- v10 (2026-11-22, user: "i dont see banks or stores in each city either?"): THE BANKS OF NEON HARBOR AND SUMMIT CITY.
	-- The same building in each city's own look (the builder's B.banks / B.styles), on the lots the map session kept
	-- (its note store-lots-from-map-session.md: FillNH.NH_166, FillEW.EW_033). neon's frame (-13866, 2.3, -1608), front
	-- WEST onto the avenue WAv3; summit's (15611.5, 2.3, 160), front SOUTH onto the boulevard EWSt5_1. `mark` = the
	-- front door = frame * (0, 0, -10). Each its own course on the shared hall (Lanes, Hall, Bounds, Start, Diamond,
	-- PostTop: the shared tables), its own item and clerk. Its floor notes: tools/heist_check.lua PLANS. WHOSE: both
	-- ideas, every laser and number are the v10 agent's, fitted by the walker into the range the three banks span.
	{
		id = "neon",
		kind = "bank",
		name = "NEON HARBOR BANK",
		path = { "Map", "Banks", "neon", "Bank", "Heist", "Origin" },
		clerk = true,
		clerkLook = "nightshift",
		item = { kind = "torch" }, -- a gold torch with its flame
		mark = Vector3.new(-13856.0, 2.3, -1608.0),
		-- RUSH HOUR. The city's traffic: crosswalks (two upright beams crossing each other: go when both have reached
		-- the walls), the express under the grate (a fast low sweep to hop), the billboard (a lift), the signal (a gate
		-- lit longer than it is dark), the taxis (upright beams), and at the end the last block before the vault.
		Lasers = {
			-- lane 1, walked north. 1 and 2: THE CROSSWALK: two upright beams at one d, half a turn apart, meeting in
			-- the lane's middle and parting to the walls: wait for the walls, then cross.
			{ kind = "post", lane = 1, d = 41, period = 4, phase = 0 },
			{ kind = "post", lane = 1, d = 41, period = 4, phase = 0.5 },
			-- 3: THE EXPRESS: a low bar running fast along the floor: hop it.
			{ kind = "sweep", lane = 1, d0 = 45.5, d1 = 48.5, y = 1.2, period = 1.6, phase = 0 },
			-- 4: THE BILLBOARD: a lift from the floor to 9.4.
			{ kind = "rise", lane = 1, d = 53, y0 = 0.4, y1 = 9.4, period = 3.2, phase = 0 },
			-- lane 2, walked south. 5: THE SIGNAL: a gate lit 1.8 s, dark 1.2 (DON'T WALK longer than WALK).
			{ kind = "blink", lane = 2, d = 53, ys = { 1.2, 3.4, 5.6 }, on = 1.8, off = 1.2, phase = 0 },
			-- 6 and 7: THE TAXIS: two upright beams a stretch apart, out of step.
			{ kind = "post", lane = 2, d = 48.5, period = 3, phase = 0.25 },
			{ kind = "post", lane = 2, d = 44, period = 3, phase = 0.75 },
			-- lane 3, walked north: THE LAST BLOCK. 8: a lift; 9: a signal; 10: a taxi (6.1 studs/s); 11: the express
			-- again, never nearer the vault's wall than 5.0.
			{ kind = "rise", lane = 3, d = 42.5, y0 = 0.4, y1 = 10.4, period = 3.4, phase = 0.2 },
			{ kind = "blink", lane = 3, d = 46.5, ys = { 1.2, 3.4, 5.6 }, on = 1.8, off = 1.6, phase = 0 },
			{ kind = "post", lane = 3, d = 50.5, period = 3.6, phase = 0 },
			{ kind = "sweep", lane = 3, d0 = 54, d1 = 57, y = 1.2, period = 2, phase = 0.5 },
		},
	},
	{
		id = "summit",
		kind = "bank",
		name = "SUMMIT BANK",
		path = { "Map", "Banks", "summit", "Bank", "Heist", "Origin" },
		clerk = true,
		clerkLook = "lodge",
		item = { kind = "snowflake" }, -- a gold snowflake
		mark = Vector3.new(15611.5, 2.3, 150.0),
		-- THE LIFT LINE. The mountain: chairlift bars rising one after another TOWARD you (the farther bar peaks first:
		-- walk into each as it lifts), the snowplough (a slow wide low sweep to hop as it comes), icicles (gates that
		-- flash for a moment and stay dark), the gondola (a slow upright beam).
		Lasers = {
			-- lane 1, walked north. 1 to 3: THE CHAIRLIFT, three bars 3.5 apart rising from 1 to 11 (high over a
			-- head for 2.4 s of every 4.35), each a tenth of a turn AHEAD of the one before: the high bar comes down the
			-- line toward the door, so each is met as it lifts.
			{ kind = "rise", lane = 1, d = 40.5, y0 = 1, y1 = 11, period = 4.35, phase = 0 },
			{ kind = "rise", lane = 1, d = 44, y0 = 1, y1 = 11, period = 4.35, phase = 0.1 },
			{ kind = "rise", lane = 1, d = 47.5, y0 = 1, y1 = 11, period = 4.35, phase = 0.2 },
			-- 4: THE SNOWPLOUGH: a low bar creeping 4.5 studs along the floor and back (1.5 studs/s): hop it.
			{ kind = "sweep", lane = 1, d0 = 51, d1 = 55.5, y = 1.2, period = 6, phase = 0 },
			-- lane 2, walked south. 5 and 6: ICICLES: gates that flash 0.7 s in every 2.8.
			{ kind = "blink", lane = 2, d = 52, ys = { 1.2, 3.4, 5.6 }, on = 0.7, off = 2.1, phase = 0 },
			{ kind = "blink", lane = 2, d = 47, ys = { 1.2, 3.4, 5.6 }, on = 0.7, off = 2.1, phase = 0.4 },
			-- 7: THE GONDOLA: an upright beam drifting across (4.4 studs/s).
			{ kind = "post", lane = 2, d = 42.5, period = 5, phase = 0 },
			-- lane 3, walked north: THE LAST RUN. 8: a chairlift bar; 9: a longer icicle (lit 1.1 s, dark 1.6);
			-- 10: another bar; 11: the snowplough, never nearer the vault's wall than 5.0.
			{ kind = "rise", lane = 3, d = 42.5, y0 = 1, y1 = 11, period = 4.35, phase = 0 },
			{ kind = "blink", lane = 3, d = 46.5, ys = { 1.2, 3.4, 5.6 }, on = 1.1, off = 1.6, phase = 0 },
			{ kind = "rise", lane = 3, d = 50.5, y0 = 1, y1 = 11, period = 4.35, phase = 0.8 },
			{ kind = "sweep", lane = 3, d0 = 54, d1 = 57, y = 1.2, period = 6, phase = 0.5 },
		},
	},
	-- v10: THE STORES OF EVERY CITY, each a different kind of shop on its own floor (BankHeist.Store.Floors) with its
	-- own course and item (BankHeist.Store.Courses), on the lots the map session kept (Cloud Nine's on a lot of the v10
	-- agent's: see store_floors.lua). Each building: backups/2026-11-20-garage-bank/build_stores.lua from
	-- store_floors.lua's row of the same id. `mark` = the front door = frame * (the doorway's middle u, 0, -2.5).
	-- (STORES 2 2026-11-23: each names its `shop` of Shared/StoreShops; was floor = "<key>", course = "<key>")
	{ id = "jackpot1", kind = "store", name = "PAWN SHOP", path = { "Map", "Stores", "jackpot1", "Store", "Heist", "Origin" }, shop = "pawn", mark = Vector3.new(726.25, 1.1, -6087.5) },
	{ id = "jackpot2", kind = "store", name = "CHIP EXCHANGE", path = { "Map", "Stores", "jackpot2", "Store", "Heist", "Origin" }, shop = "chips", mark = Vector3.new(948.25, 1.1, -6792.5) },
	{ id = "coral1", kind = "store", name = "SURF SHOP", path = { "Map", "Stores", "coral1", "Store", "Heist", "Origin" }, shop = "surf", mark = Vector3.new(7532.75, 1.1, 5617.5) },
	{ id = "neon1", kind = "store", name = "FISH MARKET", path = { "Map", "Stores", "neon1", "Store", "Heist", "Origin" }, shop = "fish", mark = Vector3.new(-13017.25, 1.1, -2424.5) },
	{ id = "neon2", kind = "store", name = "ELECTRONICS", path = { "Map", "Stores", "neon2", "Store", "Heist", "Origin" }, shop = "electronics", mark = Vector3.new(-12798.5, 1.1, -1124.25) },
	{ id = "summit1", kind = "store", name = "SKI RENTAL", path = { "Map", "Stores", "summit1", "Store", "Heist", "Origin" }, shop = "ski", mark = Vector3.new(15352.5, 1.1, 525.75) },
	{ id = "summit2", kind = "store", name = "JEWELER", path = { "Map", "Stores", "summit2", "Store", "Heist", "Origin" }, shop = "jeweler", mark = Vector3.new(18432.5, 1.1, 504.75) },
	{ id = "cloud1", kind = "store", name = "AVIATOR SUPPLY", path = { "Map", "Stores", "cloud1", "Store", "Heist", "Origin" }, shop = "aviator", mark = Vector3.new(1957.5, 421.1, 4686.75) },
	-- HALO ROBBERY 2026-11-25 BEGIN (contract S4b; the user saw reports/S4_plan.png: "Yes, build it"): HALO CITY'S BANK AND
	-- TWO SHOPS, on the Double Helix's lots. New ids only; appended after every standing row, so the list's order for the
	-- fourteen standing places is what it was. Each building: fixes/stage_halo_robbery/build/ (the bank's
	-- build_garage_bank.lua row `halo`, the shops' build_stores.lua rows `halo1` / `halo2`).
	-- HALO CITY BANK, course "THE DOUBLE HELIX" (reports/S4_design.md 1.1): frame (12192, 2.3, -4584), front SOUTH onto
	-- Aero East, +u east; `mark` = its front door = frame * (0, 0, -10). Its own course on the shared hall (Lanes, Hall,
	-- Bounds, Start, Diamond, PostTop: the shared tables), its own item and clerk. The first three crossings are PAIRS that
	-- trade places, as the district's two boulevards do at its four bridges. Measured by heist_check's walker
	-- (tools/s4_data/s4_bank_check.luau): door to item 12.79 s (the five 12.59 .. 12.88), tightest way through 0.900 s.
	-- `clientLamps = true`: its building lays NO light; each client makes its eight room lamps (BankHeist.RoomLamps) while
	-- it draws the place (Controllers/BankHeistController, within BankHeist.Near) and destroys them as it leaves (the
	-- phone light cap: every grid point round Halo City at or over 165 lights is within 1,024 of this lot).
	-- WHOSE: the theme, every laser, number and name are the S4 designer's (phase 1, shown to the user).
	{
		id = "halo",
		kind = "bank",
		name = "HALO CITY BANK",
		path = { "Map", "Banks", "halo", "Bank", "Heist", "Origin" },
		clerk = true,
		clerkLook = "helix",
		item = { kind = "core" }, -- a gold capsule with the helix's cyan and magenta bands
		mark = Vector3.new(12192.0, 2.3, -4594.0),
		clientLamps = true,
		Lasers = {
			-- lane 1, walked north. 1 and 2: THE STRANDS: two bars at one place half a turn apart, one rising while the other
			-- sinks (3 .. 11, 7 s a turn); they cross over your head at 7: walk under in the moment they pass each other.
			{ kind = "rise", lane = 1, d = 41, y0 = 3, y1 = 11, period = 7, phase = 0 },
			{ kind = "rise", lane = 1, d = 42, y0 = 3, y1 = 11, period = 7, phase = 0.5 },
			-- 3 and 4: THE OVERPASS: two low bars sliding toward each other and apart over 8 studs, one 0.9 over the other:
			-- one hop clears both in the moment they cross.
			{ kind = "sweep", lane = 1, d0 = 46, d1 = 54, y = 1, period = 3.2, phase = 0 },
			{ kind = "sweep", lane = 1, d0 = 46, d1 = 54, y = 1.9, period = 3.2, phase = 0.5 },
			-- lane 2, walked south. 5 and 6: THE SPINDLE: an upright beam crossing the lane and a lifting bar at one place, a
			-- quarter turn apart: go when the bar is up and the beam has left the middle.
			{ kind = "post", lane = 2, d = 52, period = 5, phase = 0 },
			{ kind = "rise", lane = 2, d = 52, y0 = 3, y1 = 11, period = 5, phase = 0.25 },
			-- 7: THE RUNG: a gate dark 1.4 s in every 3.0.
			{ kind = "blink", lane = 2, d = 45, ys = { 1.2, 3.4, 5.6 }, on = 1.6, off = 1.4, phase = 0 },
			-- lane 3, walked north: THE LAST STRETCH. 8: THE ORBIT (a slow upright beam, 5.5 studs/s); 9: THE RING (a gate);
			-- 10: THE LIFT (a bar from the floor to over a head); 11: THE SCANNER (a low bar sliding 3 studs, 5.0 from the
			-- vault's wall at its nearest).
			{ kind = "post", lane = 3, d = 42.5, period = 4, phase = 0 },
			{ kind = "blink", lane = 3, d = 46.5, ys = { 1.2, 3.4, 5.6 }, on = 1.4, off = 1.6, phase = 0.3 },
			{ kind = "rise", lane = 3, d = 50.5, y0 = 1, y1 = 11, period = 4.5, phase = 0 },
			{ kind = "sweep", lane = 3, d0 = 54, d1 = 57, y = 1.2, period = 3, phase = 0.5 },
		},
	},
	-- THE TWO SHOPS (Shared/StoreShops `robots` / `balloons`, generated by the stage's gen/s4_emit.py): ROBOT WORKS "THE
	-- CLEAN ROOM" on the Double Helix's shop-1 lot, frame (12384, 1.1, -4504), front NORTH onto Aero East; BALLOON
	-- OUTFITTER "THE BASKET FIELD" in HALO GREEN's south half (the user's pick of plan A), frame (12230, 1.1, -4504), front
	-- NORTH. +u = west for both. `mark` = the front door = frame * (the doorway's middle u, 0, -2.5) (ROBOT WORKS' door is
	-- the kit's M piece, u -6.25 .. -2.25; BALLOON OUTFITTER's the R piece, u 1.25 .. 5.25). Their room lamps are client-made
	-- too (StoreShops' `lamps` on the shop: Controllers/StoreShelfController, within 300).
	{ id = "halo1", kind = "store", name = "ROBOT WORKS", path = { "Map", "Stores", "halo1", "Store", "Heist", "Origin" }, shop = "robots", mark = Vector3.new(12388.25, 1.1, -4501.5) },
	{ id = "halo2", kind = "store", name = "BALLOON OUTFITTER", path = { "Map", "Stores", "halo2", "Store", "Heist", "Origin" }, shop = "balloons", mark = Vector3.new(12226.75, 1.1, -4501.5) },
	-- HALO ROBBERY 2026-11-25 END
} :: { any }

local COURSE = { "Lasers", "Lanes", "Hall", "Bounds", "Start", "Diamond", "PostTop" }
local byId: { [string]: any } = {}
local byMission: { [string]: any } = {}

-- A row made whole and put in the list: its mission id, its attribute, its item and its course filled in. Returns the
-- place, or nil (with a warning; the list is unchanged) for a row with no id, an unknown kind, no path, or an id or
-- mission another place has. (Missions.Config makes its quest rows when it is first required: a place added after that
-- has no quest. The checks add their pretend places before.)
function BankHeist.add(row: any): any?
	local why: string? = nil
	if type(row) ~= "table" or type(row.id) ~= "string" or row.id == "" then
		why = "no id"
	elseif BankHeist.Rules[row.kind] == nil then
		why = "no Rules for its kind"
	elseif type(row.path) ~= "table" then
		why = "no path"
	elseif byId[row.id] ~= nil or byMission[row.mission or ("bankjob_" .. row.id)] ~= nil then
		why = "its id or mission is taken"
	elseif row.course ~= nil and BankHeist.Store.Courses[row.course] == nil then
		why = "no such course in BankHeist.Store.Courses"
	elseif row.floor ~= nil and (row.course == nil or BankHeist.Store.Floors[row.floor] == nil) then
		why = "no such floor in BankHeist.Store.Floors (or a floor with no course)"
	elseif row.shop ~= nil and (row.course ~= nil or (StoreShops ~= nil and StoreShops.Shops[row.shop] == nil)) then -- STORES 2 2026-11-23
		why = "no such shop in Shared/StoreShops (or a shop with a course)"
	end
	if why then
		warn("[BankHeist] place left out (" .. why .. "):", if type(row) == "table" then tostring(row.id) else tostring(row))
		return nil
	end
	row.mission = row.mission or ("bankjob_" .. row.id)
	row.readyAttr = row.readyAttr or ("BankReadyAt_" .. row.id)
	-- STORES 2 2026-11-23 BEGIN: a row with a `shop` is a real shop (Shared/StoreShops): N things to take, no lasers, no
	-- podium item; its box (leaving it with something taken starts the getaway), its alarm lamp and the spot its wait's
	-- time stands at (the engine's "Diamond": nothing is taken there, reach 0) are the shop's own. Everything a bank
	-- reads below is filled in here, so the loop over COURSE finds nothing left out.
	local shop: any = if row.shop ~= nil and StoreShops ~= nil then StoreShops.Shops[row.shop] else nil
	if shop then
		row.N = shop.N
		row.Lasers = {}
		row.Lanes = {}
		row.item = { kind = "none" }
		row.Bounds = shop.Bounds
		row.Hall = shop.Hall
		row.Start = shop.Start
		row.Diamond = { u = shop.Till.u, y = shop.Till.y, d = shop.Till.d, reach = 0, serverReach = 0, size = 1.2 }
		row.PostTop = StoreShops.Room.Ceiling
		row.MinRun = 0
		row.Lamp = shop.Lamp
		row.Sound = BankHeist.Store.Sound
	elseif row.shop ~= nil then
		-- (a check tool's load without Shared/StoreShops, never the game: the row's own fields and an empty room)
		row.bare = true
		row.Lasers = {}
		row.Lanes = {}
		row.item = { kind = "none" }
		row.MinRun = 0
	end
	-- STORES 2 2026-11-23 END
	-- (v9) a row with a course stands on the store kit's floor: what it leaves out is BankHeist.Store's, its lasers
	-- and its item the course's. Any other row (every bank) takes the shared tables, as before.
	local kit: any = nil
	if row.course ~= nil then
		kit = BankHeist.Store
		local course = kit.Courses[row.course]
		row.Lasers = row.Lasers or course.Lasers
		row.item = row.item or { kind = course.item }
	end
	row.item = row.item or { kind = "diamond" }
	row.clerk = row.clerk == true
	-- (v10) a row with a floor stands on that floor (BankHeist.Store.Floors): what it leaves out is the floor's, then
	-- the store kit's. A row with no floor is filled in exactly as before.
	local floor: any = if row.floor ~= nil then BankHeist.Store.Floors[row.floor] else nil
	for _, key in COURSE do
		if row[key] == nil then
			row[key] = if floor and floor[key] ~= nil then floor[key] elseif kit then kit[key] else (BankHeist :: any)[key]
		end
	end
	if row.MinRun == nil then
		row.MinRun = if floor and floor.MinRun then floor.MinRun elseif kit then kit.MinRun else BankHeist.MinRun
	end
	if row.Lamp == nil and floor and floor.Lamp then
		row.Lamp = floor.Lamp
	end
	if row.Lamp == nil and kit then
		row.Lamp = kit.Lamp
	end
	if row.Sound == nil and kit then
		row.Sound = kit.Sound
	end
	local b = row.Bounds
	local far = 0
	for _, u in { b.u0, b.u1 } do
		for _, y in { b.y0, b.y1 } do
			for _, d in { b.d0, b.d1 } do
				far = math.max(far, Vector3.new(u, y, d).Magnitude)
			end
		end
	end
	row.reach = far + 1
	byId[row.id] = row
	byMission[row.mission] = row
	table.insert(BankHeist.Places, row)
	return row
end

do
	local rows = BankHeist.Places
	BankHeist.Places = {}
	for _, row in rows do
		BankHeist.add(row)
	end
end

-- Downtown's own, under the names other files read (UI/MinimapPOI: MissionId; the checks; anything written before the
-- list): the same values as the Downtown row and the bank rules, never a second copy to keep in step.
local DOWNTOWN: any = byId.downtown
BankHeist.MissionId = DOWNTOWN.mission -- "bankjob"
BankHeist.Reward = BankHeist.Rules.bank.Reward
BankHeist.Cooldown = BankHeist.Rules.bank.Cooldown
BankHeist.Escape = BankHeist.Rules.bank.Escape
BankHeist.Chase = BankHeist.Rules.bank.Chase

-- the place with this id (none given = Downtown); nil if there is none
function BankHeist.place(id: string?): any?
	return if id == nil then DOWNTOWN else byId[id]
end

-- the place whose getaway this quest id is; nil for any other quest (or none)
function BankHeist.placeOfMission(missionId: any): any?
	return if type(missionId) == "string" then byMission[missionId] else nil
end

-- a place's numbers: BankHeist.Rules of its kind
function BankHeist.rules(place: any): any
	return BankHeist.Rules[place.kind]
end

-- STORES 2 2026-11-23: what a getaway from `place` pays with k of its things carried out. A shop (a row with N): all N
-- pay FullBonus x Reward (the user: "50% more"), each one N-th of that ("so lets say its 8 items, then its 1/8th per each
-- item"), to the nearest dollar, a half going up (the game's own rounding: Missions.Rules.payout); N 8: 938, 1875, 2813,
-- 3750, 4688, 5625, 6563, 7500. A place with no N (every bank): its Reward, whatever k.
function BankHeist.pay(place: any, k: number): number
	local R = BankHeist.rules(place)
	local n = place.N
	if type(n) ~= "number" or n < 1 then
		return math.floor(R.Reward)
	end
	local have = math.clamp(math.floor(if type(k) == "number" and k == k then k else 0), 0, n)
	return math.floor(R.Reward * (R.FullBonus or 1) * have / n + 0.5)
end

-- THE ALARM (2026-11-21, user: "when the bank alarm goes off play a sfx", "and make on screen that says "RUN"", "use sfx
-- "7041558418""). It goes off when the player takes the diamond (player attribute BankDiamond false -> true). WHOSE: the id
-- and the word are the user's; Volume 0.6, the 40 / 170 roll-off, the 3 s hold, the 0.5 s fade, the 1.6 -> 1 punch over
-- 0.18 s, the pulse on sin(now x 7), the 24 % down and the 12 % height are the coordinator's (the planning session); the
-- red (UIKit's), the stroke's x 0.5 and 0.08 share, the 40 / 140 px caps, MinTop 72, the pulse's 0.04 and DisplayOrder 48 are the
-- builder's (the agent that wrote this, 2026-11-21).
local function shade(c: Color3, k: number): Color3 -- (the same hue, darker: UI strokes are a darker shade of their fill)
	return Color3.new(c.R * k, c.G * k, c.B * k)
end
local RUN_RED = Color3.fromRGB(224, 49, 59) -- UIKit.C.red: MISSION FAILED / BUSTED's red
BankHeist.Alarm = {
	-- The red lamp in the hall's middle, lit while the diamond is carried (2026-11-21, user: "at the door now the glow is
	-- so bright for osme reason at it"). It was a PointLight of range 60 with no shadows pulsing 0 .. 3: under the night
	-- look (Lighting.ExposureCompensation 1.25 = x 2.4; by day 0.23 = x 1.2) it reached both hall doors 19 studs away
	-- through the walls at up to 7.1 and burnt the walls and the door edges out to white-red. Now the pulse is
	-- Low .. High as SEEN: the controller divides by 2 ^ ExposureCompensation each frame, so day and night look the same
	-- (peak 0.8 seen; it was 3.5 by day, 7.1 by night), and it reaches 44 studs, not 60. This session's numbers, from
	-- edit-mode stills under the night look (backups/2026-11-20-garage-bank/stills/v7_alarm_glow_*.jpg).
	-- (v9: WHERE it hangs and its Range are per place: BankHeist.lamp(place). This Range is every bank's; Low, High
	-- and Speed are every place's.)
	Lamp = { Range = 44, Low = 0.2, High = 0.8, Speed = 7 },
	-- One looped 3D Sound on the alarm lamp's Attachment (the hall's middle, 9 up), drawn by each client for itself.
	-- Plays while the player carries the diamond OR a robbery's getaway runs (MissionId = a place's mission:
	-- BankHeist.placeOfMission; with one place, Downtown's `bankjob` as before), at the place being drawn, while the camera is
	-- within Near of it; stopped when neither (caught, quit, died, paid) or the camera is beyond Near; from the top each time
	-- it starts again. The lamp is unchanged (lit only while carrying).
	Sound = {
		Enabled = true, -- false = no Sound instance at all
		-- (the user's) "Bank Alarm Loop" by the user account nwkeppy: Audio, public (IsPublicDomain), loads in edit mode in
		-- 0.7 s, TimeLength 2.2908 s (measured 2026-11-21)
		Id = 7041558418,
		Volume = 0.6,
		Min = 40, -- studs: full volume within this (the whole bank)...
		Max = 170, -- ...silent from this, Linear between (= BankHeist.Near: the alarm carries outside as you run)
		Group = "RoadsterSfx", -- the SoundGroup the settings' SFX volume drives (SettingsController makes it)
	},
	-- "RUN" on the screen, once per take (BankDiamond false -> true; not again in the same carry, not at the getaway's
	-- start), gone at once if the player dies or loses the diamond. The game's banner style: the display font as MISSION
	-- COMPLETE, a red fill with a UIStroke the same red darker, no backdrop, no shadow. Motion by the clock in the
	-- controller's own step (no tweens): BankHeist.runScale / runSee.
	Run = {
		Text = "RUN", -- (the user's)
		Font = Enum.Font.Michroma, -- UIKit.F.display (MISSION COMPLETE's)
		Fill = RUN_RED,
		Line = shade(RUN_RED, 0.5), -- the fill's red x 0.5 (MissionHud's stroke share)
		Stroke = 0.08, -- the outline, a share of the font size (the game's titles' share)
		Y = 0.24, -- its middle, a share of the safe area's height down from its top (top centre)
		Height = 0.12, -- the font size, a share of the safe area's height...
		MinPx = 40, -- ...never under this (screen px: a phone's 390-high screen gives 47)...
		MaxPx = 140, -- ...nor over this (1080p gives 130; 1440p and 4K stop here)
		-- screen px: its top (outline included, at rest) never higher than this from the safe area's top. UI/MissionChaseBar
		-- (a chase quest's bar, top centre) ends 65 px down on every phone (its least sizes); at 24 % RUN's top reached 1-4 px
		-- into it on 360 / 375-high phones, so there it sits a little lower (Android 800x360: middle at 25.6 %). PC and
		-- tablets are untouched (their 24 % is lower than this already).
		MinTop = 72,
		Hold = 3, -- s on screen in all
		Fade = 0.5, -- s: the last part of Hold it fades out over
		Punch = 1.6, -- scale it starts at...
		PunchTime = 0.18, -- ...back to 1 over this (eased out)
		Pulse = 0.04, -- then x (1 +- this) with the lamp: sin(server time x PulseSpeed), as the lamp's brightness
		PulseSpeed = 7,
		DisplayOrder = 48, -- under the HUD (50) and MissionHud / the chase bar (49)
	},
}

-- (v9) Where a place's alarm lamp hangs and how far it reaches: (u, y, d, range) in the place's frame. Its own `Lamp`
-- (a store: BankHeist.Store.Lamp, fitted to the shop so nothing outside is lit), or, for a place with none (every
-- bank), what it always was: the middle of its Hall, 9 up, Alarm.Lamp.Range.
function BankHeist.lamp(place: any): (number, number, number, number)
	local L = place.Lamp
	if L then
		return L.u, L.y, L.d, L.Range or BankHeist.Alarm.Lamp.Range
	end
	local h = place.Hall
	return (h.u0 + h.u1) / 2, 9, (h.d0 + h.d1) / 2, BankHeist.Alarm.Lamp.Range
end

-- the RUN word's font size (screen px) on a safe area `screenH` px high
function BankHeist.runPx(screenH: number): number
	local R = BankHeist.Alarm.Run
	return math.clamp(math.floor(screenH * R.Height + 0.5), R.MinPx, R.MaxPx)
end

-- its middle, screen px down from the safe area's top: Y of the height, or lower if its top (with the outline) would be
-- above MinTop
function BankHeist.runY(screenH: number): number
	local R = BankHeist.Alarm.Run
	local half = BankHeist.runPx(screenH) * (1 + 2 * R.Stroke) / 2
	return math.floor(math.max(screenH * R.Y, R.MinTop + half) + 0.5)
end

-- its punch-in at `age` s (Punch -> 1 over PunchTime, eased out; 1 after) and its pulse at server time `now`
function BankHeist.runPunch(age: number): number
	local R = BankHeist.Alarm.Run
	local k = math.clamp(age / R.PunchTime, 0, 1)
	k = 1 - (1 - k) * (1 - k)
	return R.Punch + (1 - R.Punch) * k
end
function BankHeist.runPulse(now: number): number
	local R = BankHeist.Alarm.Run
	return 1 + R.Pulse * math.sin(now * R.PulseSpeed)
end

-- how see-through it is at `age` s: 0 until the fade, then to 1 at Hold; nil = over (hidden)
function BankHeist.runSee(age: number): number?
	local R = BankHeist.Alarm.Run
	if age >= R.Hold then
		return nil
	end
	local from = R.Hold - R.Fade
	return if age <= from then 0 else math.clamp((age - from) / R.Fade, 0, 1)
end

-- 0 -> 1 -> 0 over one period (a triangle wave), x in periods
local function tri(x: number): number
	local f = x - math.floor(x)
	return if f < 0.5 then f * 2 else 2 - f * 2
end

-- A place's frame (its part's CFrame); nil while the part is not there. No place given = Downtown.
function BankHeist.origin(place: any?): CFrame?
	local p = place or DOWNTOWN
	local at: Instance? = p.root or workspace
	for _, name in p.path do
		at = if at then at:FindFirstChild(name) else nil
	end
	return if at and at:IsA("BasePart") then at.CFrame else nil
end

-- Every place's frame now, into `into` (cleared first): place id -> CFrame; a place whose part is not there is left out.
-- For a caller that tests many points in one go (the server: once a tick, then BankHeist.placeAt per player).
function BankHeist.origins(into: { [string]: CFrame }): { [string]: CFrame }
	table.clear(into)
	for _, place in BankHeist.Places do
		local o = BankHeist.origin(place)
		if o then
			into[place.id] = o
		end
	end
	return into
end

-- The nearest place to `pos` whose frame part is there and within `within` studs of it; `want` (optional) says which
-- places count. Returns (place, its frame, the distance), or nil if there is none.
function BankHeist.nearest(pos: Vector3, within: number, want: ((any) -> boolean)?): (any?, CFrame?, number?)
	local best: any, bestAt: CFrame?, bestDist: number? = nil, nil, nil
	for _, place in BankHeist.Places do
		if not want or want(place) then
			local o = BankHeist.origin(place)
			if o then
				local dist = (pos - o.Position).Magnitude
				if dist <= within and (not bestDist or dist < bestDist) then
					best, bestAt, bestDist = place, o, dist
				end
			end
		end
	end
	return best, bestAt, bestDist
end

function BankHeist.toWorld(origin: CFrame, u: number, y: number, d: number): Vector3
	return origin * Vector3.new(u, y, -d)
end

function BankHeist.toLocal(origin: CFrame, pos: Vector3): (number, number, number)
	local p = origin:PointToObjectSpace(pos)
	return p.X, p.Y, -p.Z
end

-- Is `pos` in the place's building (its Bounds, in its frame `origin`)?
function BankHeist.inside(place: any, origin: CFrame, pos: Vector3): boolean
	local u, y, d = BankHeist.toLocal(origin, pos)
	local b = place.Bounds
	return u >= b.u0 and u <= b.u1 and d >= b.d0 and d <= b.d1 and y >= b.y0 and y <= b.y1
end

-- The place whose building `pos` is in, and its frame; nil if none. `origins` = BankHeist.origins' table (the frames,
-- looked up once by the caller); a place is tested against its Bounds only when `pos` is within its `reach` of its frame
-- part, so a place far away costs one distance.
function BankHeist.placeAt(pos: Vector3, origins: { [string]: CFrame }): (any?, CFrame?)
	for _, place in BankHeist.Places do
		local o = origins[place.id]
		if o and (pos - o.Position).Magnitude <= place.reach and BankHeist.inside(place, o, pos) then
			return place, o
		end
	end
	return nil, nil
end

-- The beams of one of the place's lasers at clock t: a list of { a = Vector3(u, y, d), b = Vector3(u, y, d), post =
-- boolean }, empty while a "blink" is off. (Local points; the caller turns them into the world's with toWorld.)
function BankHeist.beams(place: any, l: any, t: number): { any }
	local lane = place.Lanes[l.lane]
	local out = {}
	local x = if l.period then t / l.period + (l.phase or 0) else 0
	if l.kind == "bar" then
		out[1] = { a = Vector3.new(lane.u0, l.y, l.d), b = Vector3.new(lane.u1, l.y, l.d), post = false }
	elseif l.kind == "sweep" then
		local d = l.d0 + (l.d1 - l.d0) * tri(x)
		out[1] = { a = Vector3.new(lane.u0, l.y, d), b = Vector3.new(lane.u1, l.y, d), post = false }
	elseif l.kind == "rise" then
		local y = l.y0 + (l.y1 - l.y0) * tri(x)
		out[1] = { a = Vector3.new(lane.u0, y, l.d), b = Vector3.new(lane.u1, y, l.d), post = false }
	elseif l.kind == "blink" then
		local whole = l.on + l.off
		local f = (t / whole + (l.phase or 0)) % 1
		if f * whole < l.on then
			for i, y in l.ys do
				out[i] = { a = Vector3.new(lane.u0, y, l.d), b = Vector3.new(lane.u1, y, l.d), post = false }
			end
		end
	elseif l.kind == "post" then
		local inset = BankHeist.PostInset
		local u = lane.u0 + inset + (lane.u1 - lane.u0 - 2 * inset) * tri(x)
		out[1] = { a = Vector3.new(u, 0, l.d), b = Vector3.new(u, place.PostTop, l.d), post = true }
	end
	return out
end

-- Does a player standing at the place's local (u, d), feet at y `feet`, touch any of its beams at clock t?
function BankHeist.touched(place: any, t: number, u: number, feet: number, d: number): boolean
	local h = place.Hall
	if u < h.u0 or u > h.u1 or d < h.d0 - 1 or d > h.d1 + 1 then
		return false
	end
	local r = BankHeist.Body.radius + BankHeist.Beam.radius
	local head = feet + BankHeist.Body.tall
	for _, l in place.Lasers do
		for _, beam in BankHeist.beams(place, l, t) do
			if beam.post then
				local du, dd = u - beam.a.X, d - beam.a.Z
				if du * du + dd * dd < r * r and feet < beam.b.Y then
					return true
				end
			elseif math.abs(d - beam.a.Z) < r and u > beam.a.X - r and u < beam.b.X + r then
				local y = beam.a.Y
				if y > feet - BankHeist.Beam.radius and y < head + BankHeist.Beam.radius then
					return true
				end
			end
		end
	end
	return false
end

return BankHeist
