-- HALO ROBBERY 2026-11-25: A COPY of backups/2026-11-20-garage-bank/tools/heist_check.lua for Halo City's bank (contract S4b), written by
-- fixes/stage_halo_robbery/check/make_studio_checks.py: 2 lines changed there (each marked HALO ROBBERY 2026-11-25); every other line is the standing tool's.
-- heist_check.lua: the bank job's rules, by code (edit mode, the main place, read-only; modules read through clones).
--   return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/backups/2026-11-20-garage-bank/tools/heist_check.lua", true))()
-- _G.GB_HEIST_FROM_DISK = true first: Shared/BankHeist is loadstring'd from the relay (src/Shared/BankHeist.lua on disk)
-- instead of the Studio module, and (v6) the clone's Shared.BankHeist and Missions.Config are given the disk sources before
-- they are required, so Missions.Config (and the BankHeist it reads) are the disk files too; Rules still comes from Studio.
-- (Only the unparented clone is changed, never the place.)
-- v7 (2026-11-21, the hall's vault door): with _G.GB_HEIST_FROM_DISK the clone's Shared.DoorConfig is the disk file too.
-- NEXT TO A DOOR reads each door's swing by DoorConfig.read (its own attributes, its kind's row, the defaults); a door with
-- a WAY is checked only on the side it can swing to, and must never have a point on the hall side of its wall face.
-- _G.GB_VAULT_PREVIEW = the Model the builder's "vault_preview" mode returns (parented nowhere): its HallDoor stands in
-- for the Downtown bank's HallDoor in NEXT TO A DOOR (to check the vault door before the rebuild; needs GB_HEIST_FROM_DISK
-- or a pushed DoorConfig, or its kind is not known).
--
-- v8a (2026-11-21, BankHeist.Places: one engine over a list of places). TWO PARTS:
--   1. PER PLACE, for every row of BankHeist.Places (today: Downtown): every check this file had before, with the place's
--      own tables (P.Lasers, P.Lanes, P.Hall, P.PostTop, its frame, its bank model = its frame part's Heist model's parent,
--      its doors and walls, its quest row P.mission, its kind's numbers). What only one bank's floor can say is in PLANS
--      below, keyed by the place's id (the rest spots, the still bar to jump, the last stretch and its history): a place
--      with no PLANS row FAILS (one failed check naming it) and gets the checks that need no such notes. A new bank = a
--      PLANS row here beside its BankHeist.Places row. Downtown's count is what it was (79 on the place as it stands) and
--      its printed lines are the same; each place's own count is printed ("PLACE <id>: checks n, fails m").
--   2. PRETEND PLACES (made in this check only, on a second clone, never in the place or the game): "test" (a bank whose
--      frame is an unparented part 500 studs east of Downtown's, turned 90 degrees, with its own lasers and PostTop) and
--      "shop" (a store): BankHeist.add fills a row in and refuses a bad one; place / placeOfMission / origin / origins /
--      placeAt / nearest give the right place by id, by quest id and by position; touched / beams use its lasers, its
--      PostTop and its frame; Missions.Config makes `bankjob_test` and `bankjob_shop` from the kinds' numbers; each
--      place's clock is its own (Downtown ready while test waits, and the reverse); and Downtown's row `bankjob` is field
--      for field the one in backups/2026-11-20-garage-bank/pre_v8 (its Config + BankHeist read from the relay).
--      It needs a BankHeist with places (the disk file, or Studio's once v8a is pushed): on an older one it says so and
--      fails. _G.GB_HEIST_NO_PRETEND = true leaves part 2 out.
-- v8b (2026-11-21: the banks of Jackpot City and Coral Key are rows of BankHeist.Places; the builder's B.banks):
--   * PLANS has their rows: both use the shared course for now, so their rows are Downtown's floor notes (less its
--     history), and one more check per such place says its course tables ARE the shared ones (the day a bank gets its
--     own course that check fails until its PLANS row is written);
--   * a place that is NOT BUILT (its frame part is not in the place: BankHeist.origin gives nil, the game leaves it out)
--     gets every check that needs no building and a line "NOT BUILT"; the two that need its doors and frame (NEXT TO A
--     DOOR; origin / porch / steps) are not run and not failed. Downtown must always stand: for it they fail as before;
--   * _G.GB_PREVIEWS = { <id> = the Folder the builder's "preview" mode returns for that bank, ... } (read once and
--     cleared; never destroyed here): this check's own copy of that place's row is pointed at the preview (root = the
--     Folder, path Bank.Heist.Origin), so the building checks run on a bank before it is built. Nothing is parented;
--   * _G.GB_HEIST_ONLY = "<id>" (read once and cleared): part 1 runs for that place alone (each place costs what
--     Downtown costs; the places are run one after another with a yield between them).
-- v8c (2026-11-21, user, asked "Go on to each new bank's own laser course and vault item next?": "Yes, own courses";
-- their rules: new content is never 1:1, and a rule change keeps the difficulty): JACKPOT's and CORAL's rows of
-- BankHeist.Places carry their own Lasers.
--   * PLANS has their own rows (their last stretch's kinds; the rest spots are the same hall's). THE LAST STRETCH is no
--     longer worded for Downtown's shape: it is the last four lasers of the PLANS row's lane before the vault door,
--     whatever their kinds (a sweep is taken over the whole stretch it slides: the room to stand is measured from its
--     near end); the four kinds are the place's own PLANS row (Downtown's still says rise, post, post, bar), and the
--     laser before the four is checked only where the row names one (`lead`: Downtown's blink). Downtown's checks, their
--     count (79) and its printed numbers are what they were: for a laser that stays at one d every formula is the same.
--   * A SECOND SECTION PER PLACE, counted apart ("PLACE <id>, v8c: checks n, fails m"; Downtown's 79 stay 79):
--       - (Downtown) its course, numbers and row are field for field those of pre_v8c's BankHeist (read from the relay);
--         (the others) the place carries its own Lasers and every other course table is the shared one;
--       - THE HOUSINGS' WALLS: a wall behind both ends of every level beam, the whole stretch it moves along and up
--         (HALLPLAN: the builder's LaneWall1 d 35 .. 56 and LaneWall2 d 41 .. 62, and the hall's two outer walls; a
--         housing is BankHeist.Emitter.across wide), and every upright beam's housings over the hall's floor; where the
--         bank is built (or previewed) the two lane walls are measured in it and must be HALLPLAN's;
--       - THE WALKER, the same for every place (WALK holds its numbers): a player who walks the middle of each lane
--         at 16 studs/s, door -> lane 1 north -> lane 2 south -> lane 3 north -> the vault -> within reach of the item;
--         who stands at the last safe spot before each laser (0.1 outside its reach; lasers whose reaches run into each
--         other are one crossing) until the next moment from which it could set off at any time in the next 0.6 s and
--         cross untouched (BankHeist.touched itself, every 0.0125 s of the crossing); who jumps (take-off 50, gravity
--         196.2) a beam that never rises over 2.0, with a stud of run-up, and otherwise stays on the ground; who never
--         side-steps (an upright beam is waited for on the lane's middle line) and lands before it goes on. 240 starts
--         0.37 s apart on the lasers' own clock. Checked: nothing is in reach between the crossings, every start
--         arrives, 12 of the walks replayed step by step against ALL the lasers are never touched; and for a place that
--         is not Downtown: its mean time within 15 % of Downtown's, its tightest way-through (the longest stretch of
--         start times a crossing offers, the least over the crossings; and the shortest the walker took) not tighter
--         than Downtown's.
--   * after the places' sections: THE WALKER'S TABLE for every place of the list, whatever GB_HEIST_ONLY says (a walk
--     needs no building): lasers, beams, time (mean, least, most), walking, waiting, tightest way-through, against
--     Downtown's time.
--   * _G.GB_HEIST_PART = "floors" | "walker" (read once and cleared; none = both): the first section alone (the checks
--     this file had), or the v8c section alone (well under a second): two short calls a place instead of one long one.
-- v9 (2026-11-21, user: "Yes, start stores": THE STORES; build_stores.lua, Shared/BankHeist.Store). A place of kind
-- "store" whose PLANS row says `store` (the store kit's floor: STOREPLAN) gets ITS OWN two sections instead of a bank's
-- (the two hall doors, the last stretch before the vault, HALLPLAN and the comparison with Downtown's time are a
-- bank's only); every bank's sections, counts and printed lines are what they were:
--   * "PLACE <id>: checks n" (GB_HEIST_PART "floors"): its tables are the store kit's and its course's; 4 or 5 lasers;
--     nobody standing in the entrance (the lobby), where a touched beam puts you, or anywhere the item can be taken
--     from is ever touched; a way through each laser 0.45 s+; 1.4+ to stand between neighbouring lasers (sampled and
--     by arithmetic); the first laser clear of the lobby line and the last clear of the item's spot by a body; its
--     rest spots (the turn, the cage); every housing backed (STOREPLAN's walls: the side walls and the shelf wall,
--     the floor and the ceiling); the item cannot be asked for from the entrance (its floor or the counter's top) and
--     nothing in aisle 1 is within the server's reach; MinRun against the shortest way on foot (found here on a
--     grid); the alarm lamp reaches no outer wall face; the quest row and the pay; and, where it is built or a preview
--     is given (_G.GB_PREVIEWS[<id>] = build_stores.lua's "preview"), the shelf wall, the side walls, the counter, its
--     glass and the safe measured in it against the plan, its front door's leaf clear of every beam, the entrance
--     inside its Bounds and the apron outside.
--   * "PLACE <id>, v9 walker" (GB_HEIST_PART "walker"): THE WALKER, the same one, on the store's own route (the lobby
--     line -> aisle 1 north -> the turn -> aisle 2 south to where the item can be taken): every start arrives, 12
--     replays untouched, its mean time within the plan's 6 .. 9 s (no comparison with the banks), MinRun under its
--     least time.
--   * THE WALKER'S TABLE has the stores' lines too (their last column "-").
--   * after it, "STORE COURSES" (unless _G.GB_HEIST_NO_PRETEND): every course of BankHeist.Store.Courses that no
--     place of the list uses yet (the styles kept as data) is put on a pretend store (this check's own copy, a frame
--     part parented nowhere) and gets the same laser floors and the walker; and BankHeist.add / lamp / MinRun by kind.
-- The last line is the total: "checks N, fails M".
local clock0 = os.clock()
local ONLY, PREVIEWS, PART = _G.GB_HEIST_ONLY, _G.GB_PREVIEWS, _G.GB_HEIST_PART
_G.GB_HEIST_ONLY, _G.GB_PREVIEWS, _G.GB_HEIST_PART = nil, nil, nil
local Http = game:GetService("HttpService")
local function disk(path) return Http:GetAsync("http://127.0.0.1:58761/" .. path .. "?t=" .. os.clock(), true) end
local fails, n, lines = {}, 0, {}
local function ok(c, what) n += 1 if not c then fails[#fails + 1] = what end end
local FROM_DISK = _G.GB_HEIST_FROM_DISK
-- (v10) _G.GB_HEIST_STAGE = true (with GB_HEIST_FROM_DISK): Shared/BankHeist is the STAGED file of v10
-- (backups/2026-11-20-garage-bank/stage_v10/src/Shared/BankHeist.lua) instead of src's, before its push
local BH_FILE = if _G.GB_HEIST_STAGE then "%5Bupdate%202%20tree/map-expansion/fixes/stage_halo_robbery/src/Shared/BankHeist.lua" else "src/Shared/BankHeist.lua" -- (HALO ROBBERY 2026-11-25: the stage's)
local function sharedClone(note)
	local t = game.ReplicatedStorage.Shared:Clone()
	if FROM_DISK then
		t.BankHeist.Source = disk(BH_FILE)
		t.Missions.Config.Source = disk("src/Shared/Missions/Config.lua")
		if note then lines[#lines + 1] = "Missions.Config from disk" end
		if t:FindFirstChild("DoorConfig") then
			t.DoorConfig.Source = disk("src/Shared/DoorConfig.lua")
			if note then lines[#lines + 1] = "DoorConfig from disk" end
		end
	end
	return t
end
local tmp = sharedClone(true)
local Config, Rules = require(tmp.Missions.Config), require(tmp.Missions.Rules)
local BH
if FROM_DISK then
	BH = assert(loadstring(disk(BH_FILE), "BankHeist(disk)"))()
	lines[#lines + 1] = "BankHeist from disk: " .. BH_FILE
else
	BH = require(tmp.BankHeist)
end
if type(BH.Places) ~= "table" then
	tmp:Destroy()
	return "heist_check (v8a): this BankHeist has no Places (the module from before v8a): run backups/2026-11-20-garage-bank/pre_v8/tools/heist_check.lua on it, or set _G.GB_HEIST_FROM_DISK = true"
end

-- the numbers of each kind, the user's (2026-11-21: a bank "5:00, $25k / 30 min", were 120 / 5000 / 900; a store "lets do
-- 2 min for stores, every 10 min for 5k"): change them here and in Shared/BankHeist.Rules together. The title of a bank's
-- getaway (2026-11-21, user: "instead of bank job say bank rob"); a store's is this session's.
local USERS = {
	bank = { escape = 300, reward = 25000, cooldown = 1800, title = "BANK ROB" },
	store = { escape = 120, reward = 5000, cooldown = 600, title = "STORE ROB" },
}

-- WHAT ONLY ONE BANK'S FLOOR CAN SAY, by place id:
--   bar    a still bar across the way in: touched standing at (u, d), cleared by a jump (feet at `jump`)
--   rest   spots (u, d) no beam ever touches in 30 s (v5, 2026-11-21: + the turn from lane 2 into lane 3 right before the
--          blink, and the hall in front of the vault wall on both sides of its doorway, now that lane 3's lasers stand
--          further south)
--   last   THE LAST STRETCH: the last four lasers of `lane` by d must be `kinds`; `door` = the vault doorway (u 10.5 ..
--          15.5, through the wall d 62 .. 63) less a body's radius; `wall` = that wall's hall-side face; `lead` (v8c) =
--          the kind of the laser before the four, where the lane has one (it must leave 1.4 to stand before the four);
--          no `lead` = the lane has exactly its four
--   own    (v8c) the place carries its own Lasers (checked in the v8c section; `shared` is the opposite)
--   before, v4   the stretch's history, for the printed columns and NEXT TO A DOOR's "before" (see there)
local PLANS = {
	downtown = {
		bar = { u = -13, d = 40, jump = 1.5 },
		rest = { { -13.5, 36.2 }, { -13, 57.5 }, { -6.5, 59 }, { 0, 58.5 }, { 0, 38 }, { 6.5, 38 }, { 13, 38.5 }, { 13, 39.4 }, { 13, 62.0 }, { 8.5, 61.0 }, { 18, 61.0 } },
		last = { lane = 3, kinds = { "rise", "post", "post", "bar" }, lead = "blink", door = { u0 = 11.4, u1 = 14.6, far = 63 }, wall = 62 },
		-- the numbers before 2026-11-21 (spots by arithmetic from the old d's; the user's 0.96 and 1.46 among them)
		before = {
			{ kind = "rise", d = 49, period = 2.4, window = 0.85 },
			{ kind = "post", d = 53, period = 2.2, speed = 10.0, window = 1.95 },
			{ kind = "post", d = 56, period = 2.2, speed = 10.0, window = 1.95 },
			{ kind = "bar", d = 59.5 },
			spots = { 1.96, 0.96, 1.46, 2.48 }, -- rise|post, post|post, post|bar, bar|vault doorway
		},
		-- lane 3 as it was in v4 (2026-11-21, after the easing, before "a laser too close to the door"): its blink + the last
		-- four. Used for the printed v4 column and, as a patched copy of the laser list, for NEXT TO A DOOR's "before".
		v4 = {
			{ kind = "blink", lane = 3, d = 44, ys = { 1.2, 3.4, 5.6 }, on = 1.4, off = 1.2, phase = 0.3 },
			{ kind = "rise", lane = 3, d = 49, y0 = 0.4, y1 = 8.4, period = 3.4, phase = 0.5 },
			{ kind = "post", lane = 3, d = 52.5, period = 3.4, phase = 0 },
			{ kind = "post", lane = 3, d = 56.8, period = 3.4, phase = 0.5 },
			{ kind = "bar", lane = 3, d = 60.3, y = 1.2 },
		},
	},
}
-- v8c: JACKPOT CITY's and CORAL KEY's banks have their own courses (their BankHeist.Places rows carry their own Lasers)
-- in the same hall, the same building turned. So: the rest spots are Downtown's (the hall's door, the two turns, the
-- vault wall: the same floor), in their own frame; the last stretch's four kinds are each course's own; neither has a
-- still bar across the way in (`bar`: not checked there) nor a fifth laser in lane 3 (`lead`). No history (`before`,
-- `v4`: those were Downtown's lasers of earlier days; the columns print "-" / "nan"). (A place still on the shared
-- course would say `shared = true` and take Downtown's `bar` and `last`: v8b's rows did.)
PLANS.jackpot = {
	own = true,
	rest = PLANS.downtown.rest,
	-- the reels (three gates) and the last rake (a sweep)
	last = { lane = 3, kinds = { "blink", "blink", "blink", "sweep" }, door = PLANS.downtown.last.door, wall = 62 },
}
PLANS.coral = {
	own = true,
	rest = PLANS.downtown.rest,
	-- the tide, the two pieces of driftwood, the last wave
	last = { lane = 3, kinds = { "rise", "post", "post", "rise" }, door = PLANS.downtown.last.door, wall = 62 },
}

-- v9: THE STORE KIT's floor (build_stores.lua S.plan; Shared/BankHeist.Store is written for it), in a store's frame.
-- One plan for every store: a new store = one line `PLANS.<id> = STOREPLAN`.
--   walls    what a level beam's housing can stand on: the face's u, the stretch of d it runs, the part's name
--   room     the inside; outer = the outer wall faces (the alarm lamp must not reach them)
--   solids   what a body cannot stand in: u0, u1, d0, d1 (top = how high it stands, none = to the ceiling)
--   line     the lobby line (Hall.d0 - 1): south of it is the entrance
--   counter  the counter's top: where a body can stand highest in the entrance (its height; d up to the glass)
--   rest     spots no beam ever touches: the entrance, the turn (both ends and its middle), the cage
--   route    the walker's: from the lobby line up aisle 1, across the turn's middle line, down aisle 2 to `last`
--            (south of every laser's reach, north of the safe); time = the mean it must take, s
--   door     the front door's doorway (u) and the leaf's reach into the shop, from the builder's plan
local STOREPLAN = {
	store = true,
	walls = {
		{ name = "WallA", face = -13, d0 = 4, d1 = 25.5 },
		{ name = "ShelfWall", face = -1, d0 = 8.5, d1 = 21 },
		{ name = "ShelfWall", face = 1, d0 = 8.5, d1 = 21 },
		{ name = "WallB", face = 13, d0 = 4, d1 = 25.5 },
	},
	room = { u0 = -13, u1 = 13, d0 = 4, d1 = 25.5, top = 10 },
	outer = { u = 15, d0 = 2, d1 = 26.5 },
	solids = {
		{ name = "ShelfWall", u0 = -1, u1 = 1, d0 = 8.5, d1 = 21 },
		{ name = "Counter", u0 = 1, u1 = 13, d0 = 6.1, d1 = 9, top = 3.25 },
		{ name = "CageGlass", u0 = 1, u1 = 13, d0 = 8.5, d1 = 8.7 },
		{ name = "Safe", u0 = 5.8, u1 = 8.2, d0 = 10.9, d1 = 13.1, top = 2.6 },
		{ name = "BackShelf", u0 = -12, u1 = 12, d0 = 24.9, d1 = 25.5, top = 8.2 },
	},
	line = 9,
	counter = { top = 3.25, d1 = 8.5 },
	rest = { { -7, 6.5 }, { -4.25, 5 }, { -7, 9 }, { -7, 23.25 }, { 0, 23.25 }, { 7, 23.25 }, { 7, 14.6 }, { 3, 10.5 }, { 11, 10.5 } },
	route = { door = 9, turns = { 23.25 }, last = 15.4, dir = { 1, -1 } },
	time = { 6, 9 },
	door = { u0 = -6.25, u1 = -2.25, d = 2.5 },
}
PLANS.downtown1 = STOREPLAN
-- v10 (2026-11-22, contract Y): NEON HARBOR's and SUMMIT CITY's banks: their own courses in the same hall (the rest spots
-- are Downtown's; neither has a still bar across the way in nor a fifth laser in lane 3)
PLANS.neon = {
	own = true,
	rest = PLANS.downtown.rest,
	-- the last block: a lift, a signal, a taxi, the express
	last = { lane = 3, kinds = { "rise", "blink", "post", "sweep" }, door = PLANS.downtown.last.door, wall = 62 },
}
PLANS.summit = {
	own = true,
	rest = PLANS.downtown.rest,
	-- the last run: a chairlift bar, an icicle, another bar, the snowplough
	last = { lane = 3, kinds = { "rise", "blink", "rise", "sweep" }, door = PLANS.downtown.last.door, wall = 62 },
}
-- HALO ROBBERY 2026-11-25: HALO CITY's bank, THE DOUBLE HELIX, on the same hall (Downtown's rest spots); its last stretch: THE ORBIT, THE
-- RING, THE LIFT, THE SCANNER (no bank's order before it)
PLANS.halo = {
	own = true,
	rest = PLANS.downtown.rest,
	last = { lane = 3, kinds = { "post", "blink", "rise", "sweep" }, door = PLANS.downtown.last.door, wall = 62 },
}
-- v10: THE STORES ON THEIR OWN FLOORS (a place whose row names a `floor`): its PLANS row is made from its floor plan
-- (backups/2026-11-20-garage-bank/store_floors.lua, through the relay: `v10` = the floor; `route` = the walker's), its
-- floors checked by tools/store_floor_check.lua (the Mini Mart's own section's checks, worded for any floor) and its
-- walker held to the Mini Mart's: mean within WALK.within of its, no way-through tighter than its.
local FLOORS10 = assert(loadstring(disk("backups/2026-11-20-garage-bank/store_floors.lua"), "=store_floors"))()
local FLOORCHECK10 = assert(loadstring(disk("backups/2026-11-20-garage-bank/tools/store_floor_check.lua"), "=store_floor_check"))()
for _, P in BH.Places do
	local f = P.floor and FLOORS10.floors[P.floor]
	if f then
		PLANS[P.id] = { v10 = f, route = f.route }
	end
end

local function longest(test)
	local best, run = 0, 0
	for i = 0, 600 do if test(i * 0.05) then run += 0.05 best = math.max(best, run) else run = 0 end end
	return best
end
local function dOf(l) return l.d or (l.d0 + l.d1) / 2 end
-- (v8c) where a laser's beam can be along its lane: a sweep slides d0 .. d1, every other kind stays at its d (for which
-- loOf = hiOf = d, and dText prints d as it always was printed)
local function loOf(l) return if l.d then l.d else math.min(l.d0, l.d1) end
local function hiOf(l) return if l.d then l.d else math.max(l.d0, l.d1) end
local function dText(l) return if l.d then tostring(l.d) else tostring(l.d0) .. ".." .. tostring(l.d1) end
local R = BH.Body.radius + BH.Beam.radius

-----------------------------------------------------------------------------------------------------------------------
-- 1. PER PLACE
-----------------------------------------------------------------------------------------------------------------------
local function checkPlace(P)
	local plan = PLANS[P.id]
	if not plan then
		ok(false, P.id .. ": no PLANS row in heist_check for this place (its rest spots, its still bar, its last stretch): only the checks that need none ran")
	end
	local USER = USERS[P.kind] or {}
	-- v8b: a whole-bank preview stands in for a bank that is not built (this check's own copy of the row is re-pointed)
	local pv = if type(PREVIEWS) == "table" then PREVIEWS[P.id] else nil
	if typeof(pv) == "Instance" and pv:FindFirstChild("Bank") and pv:GetAttribute("BankId") == P.id then
		P.root, P.path = pv, { "Bank", "Heist", "Origin" }
		lines[#lines + 1] = "  (" .. P.id .. ": the builder's preview, parented nowhere, stands in for its building)"
	end
	-- v8b: is its building there? (Downtown's must be: its building checks fail without it, as they always did)
	local built = BH.origin(P) ~= nil
	local needsBuilding = built or P.id == "downtown"
	if not built then
		lines[#lines + 1] = string.format("  NOT BUILT: no frame part at %s: %s", table.concat(P.path, "."),
			if needsBuilding then "its building checks FAIL" else "NEXT TO A DOOR and origin / porch / steps were not run (the game leaves such a place out)")
	end
	if plan and plan.shared then
		local same = true
		for _, key in { "Lasers", "Lanes", "Hall", "Bounds", "Start", "Diamond", "PostTop" } do
			if P[key] ~= BH[key] then same = false end
		end
		ok(same, P.id .. ": its PLANS row is the shared course's, but the place has a course table of its own: write its own PLANS row")
	end
	local function everHit(d, us)
		for _, u in us do
			for i = 0, 600 do if BH.touched(P, i * 0.05, u, 0, d) then return true end end
		end
		return false
	end
	-- the longest stretch of d in [dA, dB] never touched at any of the u's: a scan every `step` (0.1 unless given), then both
	-- ends by bisection. Returns its length, its low end and its high end.
	local function spot(dA, dB, us, step)
		step = step or 0.1
		local bestA, bestB, a = nil, nil, nil
		local d = dA
		while d <= dB + 1e-9 do
			if not everHit(d, us) then
				a = a or d
				if not bestA or d - a > bestB - bestA then bestA, bestB = a, d end
			else
				a = nil
			end
			d += step
		end
		if not bestA then return 0, dA, dA end
		local lo, hi = math.max(dA, bestA - step), bestA -- lo hit (or the range's end), hi free
		if lo < bestA and everHit(lo, us) then
			for _ = 1, 10 do local m = (lo + hi) / 2 if everHit(m, us) then lo = m else hi = m end end
		else
			hi = lo
		end
		local top0, top1 = bestB, math.min(dB, bestB + step) -- top0 free, top1 hit (or the range's end)
		if top1 > bestB and everHit(top1, us) then
			for _ = 1, 10 do local m = (top0 + top1) / 2 if everHit(m, us) then top1 = m else top0 = m end end
		else
			top0 = top1
		end
		return top0 - hi, hi, top0
	end
	-- (v5) to keep the new sampled checks cheap: the lasers whose beams come within R (in u) of u0 .. u1 at any of everHit's
	-- times; no other laser can touch a body standing there (BH.touched's own tests), so running BH.touched on these alone
	-- gives the same answer for those u's. withLasers runs f with the place's Lasers swapped for `list` (BH is this check's
	-- own copy, and so are its place rows).
	local function lasersNear(u0, u1)
		local out = {}
		for _, l in P.Lasers do
			local near = false
			for i = 0, 600 do
				for _, beam in BH.beams(P, l, i * 0.05) do
					if beam.post then
						near = beam.a.X > u0 - R and beam.a.X < u1 + R
					else
						near = beam.a.X - R < u1 and beam.b.X + R > u0
					end
					if near then break end
				end
				if near or not (l.period or l.on) then break end
			end
			if near then out[#out + 1] = l end
		end
		return out
	end
	local function withLasers(list, f)
		local keep = P.Lasers
		P.Lasers = list
		local res = table.pack(pcall(f))
		P.Lasers = keep
		if not res[1] then error(res[2], 0) end
		return table.unpack(res, 2, res.n)
	end

	-- the course: beams only in the hall (never where a touched beam puts you, the lobby in front of the hall's door, nor
	-- at the item); a still bar is jumped; every laser leaves a way through for 0.45 s or more; the doors and the two
	-- turns are never hit
	ok(not BH.touched(P, 0, P.Start.u, 0, P.Start.d - 10), "lobby touched") ok(not BH.touched(P, 0, P.Diamond.u, 0, P.Diamond.d), "vault touched")
	if plan and plan.bar then
		local b = plan.bar
		ok(BH.touched(P, 0, b.u, 0, b.d), "bar standing") ok(not BH.touched(P, 0, b.u, b.jump, b.d), "bar jumped")
	end
	local window = {}
	for i, l in P.Lasers do
		local lane = P.Lanes[l.lane]
		local mid, d = (lane.u0 + lane.u1) / 2, l.d or (l.d0 + l.d1) / 2
		local w
		if l.kind == "post" then
			w = math.max(longest(function(t) return not BH.touched(P, t, lane.u0 + 1.2, 0, d) end), longest(function(t) return not BH.touched(P, t, lane.u1 - 1.2, 0, d) end))
		elseif l.kind == "blink" or l.kind == "rise" then
			w = longest(function(t) return not BH.touched(P, t, mid, 0, d) end)
		else
			w = longest(function(t) return not BH.touched(P, t, mid, 1.6, d) end)
		end
		window[i] = w
		lines[#lines + 1] = string.format("%d %s lane %d: free for %.2f s at a time", i, l.kind, l.lane, w)
		ok(w >= 0.45, "laser " .. i .. " window " .. w)
	end
	-- rest spots (the place's PLANS row)
	for _, s in (if plan then plan.rest else {}) do
		local free = true
		for i = 0, 600 do if BH.touched(P, i * 0.05, s[1], 0, s[2]) then free = false break end end
		ok(free, string.format("rest spot u %.1f d %.1f is hit", s[1], s[2]))
	end

	-- THE LAST STRETCH (the last four lasers of lane 3 by d: rise, post, post, bar; 2026-11-21, user: "for bank the lasers at the
	-- very end are too hard"), raised floor:
	-- each laser leaves a way through for 1.2 s or more at a time; an upright beam crosses the lane at 7 studs/s or slower;
	-- between neighbouring lasers (and from the last one to the vault's doorway) a standing spot 1.4+ long that no beam ever
	-- touches in 30 s (sampled), and the same by arithmetic: centre spacing - 2 * (Body.radius + Beam.radius).
	-- (v5, 2026-11-21, user: "for the bank at the very end theres a laser too close to the  door": lane 3 moved south, so the
	-- stretch is found as lane 3's last four by d, no longer by d >= 49.)
	-- (v8a: the lane, the four kinds, the doorway and the history are the place's PLANS row; no row = not run.)
	-- (v8c: THE LAST FOUR LASERS BEFORE THE VAULT DOOR, WHATEVER THEIR KINDS: the four kinds are the place's own PLANS
	-- row; a sweep counts over the whole stretch it slides (loOf / hiOf: the room to stand is measured from its near
	-- end); the laser before the four is checked where the row names one (`lead`). For Downtown, whose last four each
	-- stay at one d, every number below is computed as it was.)
	local V4 = plan and plan.v4
	if plan and plan.last then
		local L = plan.last
		local BEFORE = plan.before or { spots = {} }
		local lane3 = P.Lanes[L.lane]
		local DOOR = L.door
		local lane3all = {}
		for i, l in P.Lasers do
			if l.lane == L.lane then lane3all[#lane3all + 1] = i end
		end
		table.sort(lane3all, function(a, b) return dOf(P.Lasers[a]) < dOf(P.Lasers[b]) end)
		local last = {}
		for k = math.max(1, #lane3all - 3), #lane3all do last[#last + 1] = lane3all[k] end
		ok(#last == 4, "last stretch has " .. #last .. " lasers, expected 4")
		local KINDS = L.kinds
		for k, i in last do
			ok(P.Lasers[i].kind == KINDS[k], string.format("last stretch laser %d is a %s, expected a %s", k, P.Lasers[i].kind, KINDS[k]))
		end
		local laneU = { lane3.u0 + 1.2, (lane3.u0 + lane3.u1) / 2, lane3.u1 - 1.2 }
		local spotsNow, spotsArith = {}, {}
		for k, i in last do
			local l = P.Lasers[i]
			local nextD = if last[k + 1] then loOf(P.Lasers[last[k + 1]]) else nil
			if nextD then
				spotsNow[k] = spot(hiOf(l), nextD, laneU)
				spotsArith[k] = nextD - hiOf(l) - 2 * R
			else
				spotsNow[k] = spot(hiOf(l), DOOR.far, { DOOR.u0, (DOOR.u0 + DOOR.u1) / 2, DOOR.u1 })
				spotsArith[k] = DOOR.far - hiOf(l) - R
				lines[#lines + 1] = string.format("  (against the vault wall beside the doorway, d %g: %.2f to stand, v4 %s; the NEXT TO A DOOR section checks it)",
					L.wall, L.wall - BH.Body.radius - (hiOf(l) + R), if V4 then string.format("%.2f", L.wall - BH.Body.radius - (V4[5].d + R)) else "-")
			end
			ok(spotsNow[k] >= 1.4, string.format("last stretch spot %d sampled %.2f", k, spotsNow[k]))
			ok(spotsArith[k] >= 1.4, string.format("last stretch spot %d arithmetic %.2f", k, spotsArith[k]))
		end
		local spotsV4 = {}
		if V4 then
			for k = 2, 5 do
				spotsV4[k - 1] = if V4[k + 1] then V4[k + 1].d - V4[k].d - 2 * R else DOOR.far - V4[k].d - R
			end
		end
		-- (v8c: named from the lasers themselves; Downtown's are "rise|post", "post|post", "post|bar", "bar|vault doorway")
		local spotName = {}
		for k, i in last do
			spotName[k] = P.Lasers[i].kind .. "|" .. (if last[k + 1] then P.Lasers[last[k + 1]].kind else "vault doorway")
		end
		lines[#lines + 1] = string.format("LAST STRETCH (lane %d's last four): d before 11-21 -> v4 -> now", L.lane)
		for k, i in last do
			local l, b, v = P.Lasers[i], BEFORE[k] or {}, (V4 and V4[k + 1]) or {}
			local speed
			if l.kind == "post" then
				local fastest, prev = 0, nil
				for s = 0, 3000 do
					local u = BH.beams(P, l, s * 0.01)[1].a.X
					if prev then fastest = math.max(fastest, math.abs(u - prev) / 0.01) end
					prev = u
				end
				speed = fastest
				ok(speed <= 7 + 1e-6, string.format("post %d crosses at %.2f studs/s", i, speed))
			end
			local w = window[i]
			if l.kind == "bar" then
				w = longest(function(t) return not BH.touched(P, t, (lane3.u0 + lane3.u1) / 2, 1.6, l.d) end)
			end
			ok(w >= 1.2, string.format("last stretch laser %d (%s) way through %.2f s", i, l.kind, w))
			lines[#lines + 1] = string.format("  %-4s d %s -> %s -> %s  period %s -> %s  across %s -> %s studs/s  way through %s -> %.2f s",
				l.kind, tostring(b.d), tostring(v.d), dText(l), tostring(b.period or "-"), tostring(l.period or "-"),
				if b.speed then string.format("%.1f", b.speed) else "-", if speed then string.format("%.2f", speed) else "-",
				if b.window then string.format("%.2f", b.window) else (if l.kind == "bar" then "jump" else "-"), w)
		end
		for k = 1, #last do
			lines[#lines + 1] = string.format("  spot %-17s %.2f -> %.2f -> %.2f sampled, %.2f arithmetic", spotName[k] or tostring(k), BEFORE.spots[k] or 0, spotsV4[k] or 0, spotsNow[k], spotsArith[k])
		end
		-- the blink before the last four (v5: it could move only 2.5 south, its west housing sits on LaneWall2, d 41 .. 62)
		-- (v8c: `lead` = the kind of the laser before the last four, where the PLANS row names one: Downtown's blink.
		-- A row that names none must have exactly its four lasers in the lane.)
		if L.lead then
			local blinkClock = os.clock()
			do
				local bi = lane3all[#lane3all - 4]
				local bl, ri = bi and P.Lasers[bi], last[1]
				ok(bl ~= nil and bl.kind == L.lead, string.format("lane %d's fifth laser from the end is not the %s", L.lane, L.lead))
				if bl then
					local rd, bd = loOf(P.Lasers[ri]), hiOf(bl)
					local s = withLasers(lasersNear(laneU[1], laneU[3]), function() return spot(bd, rd, laneU, 0.25) end)
					local a = rd - bd - 2 * R
					local pair = bl.kind .. "|" .. P.Lasers[ri].kind
					ok(s >= 1.4, string.format("%s spot sampled %.2f", pair, s))
					ok(a >= 1.4, string.format("%s spot arithmetic %.2f", pair, a))
					local v1, v2 = (V4 and V4[1].d) or 0 / 0, (V4 and V4[2].d) or 0 / 0
					lines[#lines + 1] = string.format("  %s: d %.1f|%.1f -> %.1f|%.1f, spacing %.1f -> %.1f, spot %.2f -> %.2f sampled, %.2f arithmetic",
						pair, v1, v2, bd, rd, v2 - v1, rd - bd, v2 - v1 - 2 * R, s, a)
				end
			end
			lines[#lines + 1] = string.format("  (%s|%s: %.3f s CPU)", L.lead, P.Lasers[last[1]].kind, os.clock() - blinkClock)
		else
			ok(#lane3all == 4, string.format("lane %d has %d lasers and its PLANS row names no `lead` (the laser before the last four)", L.lane, #lane3all))
		end
	end
	lines[#lines + 1] = string.format("  PostTop %.1f", P.PostTop)

	-- NEXT TO A DOOR (v5, 2026-11-21, user: "for the bank at the very end theres a laser too close to the  door"): a floor that
	-- cannot come back, for both doorways into the hall (HallDoor: its hall-side wall face d = Hall.d0; VaultDoor: d = Hall.d1).
	-- The doors are read from the place (Bank.Doors: hinge = the pivot, the leaf's box from its parts' corners in the pivot's
	-- frame), the doorway from the two wall parts beside it, the swing from DoorConfig (or the model's SwingAngle / SwingNear).
	--  a. standing depth in the hall beside the door, across the whole lane the door opens into (u at lane.u0 + 1.2, the middle,
	--     lane.u1 - 1.2, and the doorway less a body's radius at both ends and the middle), from the wall face + Body.radius
	--     toward the nearest laser, never touched in 30 s: 3.0+ sampled (spot: a 0.5 scan + bisection, on lasersNear's list)
	--     AND by arithmetic (wall face to the nearest beam - Body.radius - R); the stretch must start at the wall;
	--  b. the leaf at every angle -Angle .. Angle (1 degree steps: both swing sides), at every sampled time (still lasers once,
	--     moving ones over one period at 0.05 s; beams further than reach + 3 from the hinge skipped): 0.5+ from every beam's
	--     surface and 0.5+ from every emitter housing (a ball of across * sqrt(2) / 2 at each end of each beam). The leaf is its
	--     true box (x, z extents in the pivot's frame, the leaf's height), turned about the hinge;
	--  c. every point of that standing zone within Near (level) of the leaf's middle: the door is opening before anyone has
	--     cleared the last laser, so nobody waits in a beam for it.
	-- "before" = the same arithmetic and leaf gap on a patched copy of the laser list (lane 3 = V4), not a table of old numbers.
	-- v7: b. runs over the angles the door can take: both sides for a door that swings away from its opener; for a door with a
	-- WAY (the vault door) only 0 .. Angle on its one side, and then also
	--  d. no corner of the leaf's box is on the hall side of its wall face (d = the spec's wall) at any of those angles: the
	--     door never enters the hall, where the beams are.
	-- c. uses the door's own Near (its attribute, its kind's row, the default).
	-- v8a: the bank model is the place's own: its frame part (the path of its row) is Bank.Heist.Origin, so Bank = the part's
	-- parent's parent; the doors and walls keep the builder's names. A place with no V4 history prints "nan" as its before.
	local doorClock = os.clock()
	local O = BH.origin(P)
	local originPart = P.root or workspace
	for _, name in P.path do
		originPart = originPart and originPart:FindFirstChild(name)
	end
	local bank = originPart and originPart.Parent and originPart.Parent.Parent
	local doorsFolder = bank and bank:FindFirstChild("Doors")
	local DoorMod = tmp:FindFirstChild("DoorConfig")
	if needsBuilding then
		ok(O ~= nil and doorsFolder ~= nil and DoorMod ~= nil, "next to a door: origin, Bank.Doors or Shared.DoorConfig missing")
	end
	if O and doorsFolder and DoorMod then
		local DoorConfig = require(DoorMod)
		-- a door's swing: DoorConfig.read (v7), or, on a DoorConfig from before v7, its attributes over the defaults (no kinds)
		local function swingOf(m)
			if type(DoorConfig.read) == "function" then return DoorConfig.read(m) end
			return { angle = m:GetAttribute("SwingAngle") or DoorConfig.Angle, near = m:GetAttribute("SwingNear") or DoorConfig.Near, way = 0 }
		end
		local preview = if P.id == "downtown" then _G.GB_VAULT_PREVIEW else nil
		local HOUSE = BH.Emitter.across * math.sqrt(2) / 2
		local LASERS_V4 = nil
		if V4 and plan and plan.last then
			LASERS_V4 = {}
			for _, l in P.Lasers do if l.lane ~= plan.last.lane then LASERS_V4[#LASERS_V4 + 1] = l end end
			for _, l in V4 do LASERS_V4[#LASERS_V4 + 1] = l end
		end

		-- level geometry in the bank frame, Vector2(u, d)
		local function pointSeg(p, a, b)
			local e = b - a
			local L = e:Dot(e)
			local s = if L > 0 then math.clamp((p - a):Dot(e) / L, 0, 1) else 0
			return (p - (a + e * s)).Magnitude
		end
		local function cr(a, b, c) local x, y = b - a, c - a return x.X * y.Y - x.Y * y.X end
		local function segsCross(a, b, c, d) return cr(a, b, c) * cr(a, b, d) <= 0 and cr(c, d, a) * cr(c, d, b) <= 0 end
		local function inQuad(q, p)
			local pos, neg = false, false
			for k = 1, 4 do
				local c = cr(q[k], q[k % 4 + 1], p)
				if c > 0 then pos = true elseif c < 0 then neg = true end
			end
			return not (pos and neg)
		end
		local function quadPoint(q, p)
			if inQuad(q, p) then return 0 end
			local best = math.huge
			for k = 1, 4 do best = math.min(best, pointSeg(p, q[k], q[k % 4 + 1])) end
			return best
		end
		local function quadSeg(q, a, b)
			if inQuad(q, a) or inQuad(q, b) then return 0 end
			local best = math.huge
			for k = 1, 4 do
				local c, e = q[k], q[k % 4 + 1]
				if segsCross(a, b, c, e) then return 0 end
				best = math.min(best, pointSeg(a, c, e), pointSeg(b, c, e), pointSeg(c, a, b))
			end
			return best
		end
		local function partBox(p) -- level extents of a part in the bank frame
			local u0, u1, d0, d1 = math.huge, -math.huge, math.huge, -math.huge
			for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do
				local u, _, d = BH.toLocal(O, p.CFrame * Vector3.new(sx * p.Size.X / 2, 0, sz * p.Size.Z / 2))
				u0, u1, d0, d1 = math.min(u0, u), math.max(u1, u), math.min(d0, d), math.max(d1, d)
			end end
			return u0, u1, d0, d1
		end

		local SPECS = {
			{ name = "HallDoor", wall = P.Hall.d0, dir = 1, w = "LobbyNorthW", e = "LobbyNorthE" },
			{ name = "VaultDoor", wall = P.Hall.d1, dir = -1, w = "HallNorthW", e = "HallNorthE" },
		}
		lines[#lines + 1] = "NEXT TO A DOOR: before (v4, lane 3's bar at 60.3) -> now"
		for _, spec in SPECS do
			local m = doorsFolder:FindFirstChild(spec.name)
			if spec.name == "HallDoor" and typeof(preview) == "Instance" and preview:FindFirstChild("HallDoor") then
				m = preview:FindFirstChild("HallDoor")
				lines[#lines + 1] = "  (HallDoor: the builder's vault_preview stands in for the place's)"
			end
			local W, E = bank:FindFirstChild(spec.w, true), bank:FindFirstChild(spec.e, true)
			ok(m ~= nil and m:IsA("Model") and W ~= nil and E ~= nil, spec.name .. ": the door or its walls are missing")
			if m and m:IsA("Model") and W and E then
				-- the hinge and the leaf's box in the pivot's frame
				local pv = m:GetPivot()
				ok(math.abs(pv.UpVector:Dot(O.UpVector)) > 0.9999, spec.name .. ": hinge not upright")
				local x0, x1, y0, y1, z0, z1, reach = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge, 0
				for _, p in m:GetDescendants() do
					if p:IsA("BasePart") then
						for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
							local c = pv:PointToObjectSpace(p.CFrame * Vector3.new(sx * p.Size.X / 2, sy * p.Size.Y / 2, sz * p.Size.Z / 2))
							x0, x1, y0, y1, z0, z1 = math.min(x0, c.X), math.max(x1, c.X), math.min(y0, c.Y), math.max(y1, c.Y), math.min(z0, c.Z), math.max(z1, c.Z)
							reach = math.max(reach, math.sqrt(c.X * c.X + c.Z * c.Z))
						end end end
					end
				end
				local half = math.max(math.abs(z0), math.abs(z1))
				local hu, hy, hd = BH.toLocal(O, pv.Position)
				local mu, _, md = BH.toLocal(O, (m:GetBoundingBox()).Position)
				local ly0, ly1 = hy + y0, hy + y1 -- the leaf's height in the bank frame
				local sw = swingOf(m)
				local angle, near, way = sw.angle, sw.near, sw.way or 0
				local leafSign = if (x0 + x1) / 2 < 0 then -1 else 1 -- (the controller's: which side of the hinge the leaf lies)
				-- the doorway: between the two wall parts; their hall-side faces = the wall face we were told
				local wu0, wu1, wd0, wd1 = partBox(W)
				local eu0, _, ed0, ed1 = partBox(E)
				local face = if spec.dir > 0 then wd1 else wd0
				ok(math.abs(face - spec.wall) < 0.01 and math.abs((if spec.dir > 0 then ed1 else ed0) - spec.wall) < 0.01,
					string.format("%s: the walls' hall-side face is d %.2f, expected %.2f", spec.name, face, spec.wall))
				local dw0, dw1 = wu1, eu0
				local laneIx, lane
				for i, ln in P.Lanes do
					if (dw0 + dw1) / 2 >= ln.u0 and (dw0 + dw1) / 2 <= ln.u1 then laneIx, lane = i, ln end
				end
				ok(lane ~= nil, spec.name .. ": its doorway opens into no lane")
				if lane then
					-- a. standing depth
					local function arith(lasers)
						local nearest = math.huge
						for _, l in lasers do
							if l.lane == laneIx then
								for _, d in (if l.d then { l.d } else { l.d0, l.d1 }) do
									local g = (d - spec.wall) * spec.dir
									if g > 0 then nearest = math.min(nearest, g) end
								end
							end
						end
						return nearest - BH.Body.radius - R, nearest
					end
					local depth, nearest = arith(P.Lasers)
					local depthV4 = if LASERS_V4 then arith(LASERS_V4) else 0 / 0
					local us = { lane.u0 + 1.2, (lane.u0 + lane.u1) / 2, lane.u1 - 1.2, dw0 + BH.Body.radius, (dw0 + dw1) / 2, dw1 - BH.Body.radius }
					local dStart, dNear = spec.wall + spec.dir * BH.Body.radius, spec.wall + spec.dir * nearest
					local uMin, uMax = math.huge, -math.huge
					for _, u in us do uMin, uMax = math.min(uMin, u), math.max(uMax, u) end
					local startFree, sampled, sLo, sHi = withLasers(lasersNear(uMin, uMax), function()
						return not everHit(dStart, us), spot(math.min(dStart, dNear), math.max(dStart, dNear), us, 0.5)
					end)
					local atWall = math.abs((if spec.dir > 0 then sLo else sHi) - dStart) < 1e-6
					if not (startFree and atWall) then sampled = 0 end
					ok(sampled >= 3.0, string.format("%s: standing depth sampled %.2f", spec.name, sampled))
					ok(depth >= 3.0, string.format("%s: standing depth arithmetic %.2f", spec.name, depth))

					-- b. the leaf against the beams and their housings
					local quads = {}
					local steps = math.ceil(angle)
					-- (the controller turns the pivot by side x leaf x angle about Y; a door with a way has side = its way)
					local kLo, kHi = -steps, steps
					if way ~= 0 then
						if way * leafSign > 0 then kLo = 0 else kHi = 0 end
					end
					for k = kLo, kHi do
						local cf = pv * CFrame.Angles(0, math.rad(math.clamp(k, -angle, angle)), 0)
						local q = {}
						for c, xz in { { x0, z0 }, { x1, z0 }, { x1, z1 }, { x0, z1 } } do
							local u, _, d = BH.toLocal(O, cf * Vector3.new(xz[1], 0, xz[2]))
							q[c] = Vector2.new(u, d)
						end
						quads[#quads + 1] = q
					end
					local hinge = Vector2.new(hu, hd)
					local function vgap(lo, hi) return math.max(0, ly0 - hi, lo - ly1) end
					local function leafGap(lasers)
						local beamBest, beamWhat, houseBest, houseWhat = math.huge, "-", math.huge, "-"
						for _, l in lasers do
							local per = l.period or (if l.on then l.on + l.off else nil)
							for s = 0, (if per then math.ceil(per / 0.05) else 0) do
								for _, beam in BH.beams(P, l, s * 0.05) do
									local a, b = Vector2.new(beam.a.X, beam.a.Z), Vector2.new(beam.b.X, beam.b.Z)
									if pointSeg(hinge, a, b) <= reach + 3 then
										local v = vgap(math.min(beam.a.Y, beam.b.Y), math.max(beam.a.Y, beam.b.Y))
										for _, q in quads do
											local h = if beam.post then quadPoint(q, a) else quadSeg(q, a, b)
											local g = math.sqrt(h * h + v * v) - BH.Beam.radius
											if g < beamBest then beamBest, beamWhat = g, string.format("%s lane %d d %.1f", l.kind, l.lane, dOf(l)) end
											for _, e in { beam.a, beam.b } do
												local he, ve = quadPoint(q, Vector2.new(e.X, e.Z)), vgap(e.Y, e.Y)
												local ge = math.sqrt(he * he + ve * ve) - HOUSE
												if ge < houseBest then houseBest, houseWhat = ge, string.format("%s lane %d d %.1f end u %.1f y %.1f", l.kind, l.lane, dOf(l), e.X, e.Y) end
											end
										end
									end
								end
							end
						end
						return beamBest, beamWhat, houseBest, houseWhat
					end
					local gap, gapWhat, house, houseWhat = leafGap(P.Lasers)
					local gapV4 = if LASERS_V4 then leafGap(LASERS_V4) else 0 / 0
					ok(gap >= 0.5, string.format("%s: leaf %.2f from a beam (%s)", spec.name, gap, gapWhat))
					ok(house >= 0.5, string.format("%s: leaf %.2f from a housing (%s)", spec.name, house, houseWhat))
					-- d. (a door with a way) never a point on the hall side of its wall face
					local past = -math.huge
					for _, q in quads do
						for _, c in q do past = math.max(past, (c.Y - spec.wall) * spec.dir) end
					end
					if way ~= 0 then
						ok(past <= 0, string.format("%s: the leaf comes %.3f past its wall face (d %.2f) into the hall", spec.name, past, spec.wall))
					end

					-- c. the standing zone within Near of the leaf's middle
					local zoneU0, zoneU1 = uMin, uMax
					local far = 0
					for _, u in { zoneU0, zoneU1 } do
						for _, d in { dStart, dStart + spec.dir * math.max(sampled, depth) } do
							far = math.max(far, math.sqrt((u - mu) ^ 2 + (d - md) ^ 2))
						end
					end
					ok(far <= near, string.format("%s: the standing zone reaches %.2f from the leaf's middle (Near %.1f)", spec.name, far, near))

					lines[#lines + 1] = string.format("  %s: lane %d, wall face d %.2f, doorway u %.2f .. %.2f, hinge u %.2f d %.2f, leaf x %.2f..%.2f z %.3f..%.3f y %.1f..%.1f (reach %.3f, half thickness %.3f), swing %s%g, Near %.1f%s",
						spec.name, laneIx, spec.wall, dw0, dw1, hu, hd, x0, x1, z0, z1, ly0, ly1, reach, half, if way ~= 0 then (if kLo == 0 then "0 .. +" else "0 .. -") else "+-", angle, near,
						if way ~= 0 then string.format(", kind %s, way %d (%d angles)", tostring(sw.kind), way, #quads) else "")
					lines[#lines + 1] = string.format("    a. standing depth %.2f -> %.2f arithmetic, %.2f sampled (u %.1f .. %.1f, d %.2f .. %.2f)",
						depthV4, depth, sampled, zoneU0, zoneU1, sLo, sHi)
					lines[#lines + 1] = string.format("    b. leaf to a beam %.2f -> %.2f (%s); to a housing %.2f (%s)", gapV4, gap, gapWhat, house, houseWhat)
					lines[#lines + 1] = string.format("    c. standing zone to the leaf's middle (u %.2f d %.2f) at most %.2f (Near %.1f)", mu, md, far, near)
					lines[#lines + 1] = string.format("    d. the leaf's box against its wall face: %.3f at the nearest (%s)", -past, if way ~= 0 then "a one-way door: must never pass it" else "swings both ways: it enters the hall by design, b. keeps it off the beams")
				end
			end
		end
	end
	lines[#lines + 1] = string.format("  (next to a door: %.3f s CPU)", os.clock() - doorClock)

	-- the quest row and the pay: the place's own row (P.mission) with its kind's numbers (USERS, the user's).
	-- (one literal line: the user's bank numbers pinned through the Downtown names other files read, so a drift in
	-- BankHeist alone fails even if USERS drifts with it; and the place's own rules = its kind's)
	local RU = BH.rules(P)
	ok(BH.Escape == 300 and BH.Reward == 25000 and BH.Cooldown == 1800
		and RU.Escape == USER.escape and RU.Reward == USER.reward and RU.Cooldown == USER.cooldown,
		string.format("BankHeist's numbers drifted from the user's 300 / 25000 / 1800: %s / %s / %s (this place's rules: %s / %s / %s)",
			tostring(BH.Escape), tostring(BH.Reward), tostring(BH.Cooldown), tostring(RU.Escape), tostring(RU.Reward), tostring(RU.Cooldown)))
	local id = P.mission
	local m = Config.Missions[id]
	ok(m and m.kind == "escape" and m.escape == USER.escape and m.reward == USER.reward and m.cooldown == USER.cooldown and m.direct and m.fullRepeat and m.giver == nil, id .. " row")
	ok(m and m.title == USER.title, id .. " title " .. tostring(m and m.title) .. ", expected " .. tostring(USER.title))
	ok(table.find(Config.Order, id) == nil, id .. " in Order")
	ok(Rules.payout(USER.reward, 0, id) == USER.reward and Rules.payout(USER.reward, 7, id) == USER.reward, "every clear pays " .. tostring(USER.reward))
	ok(Rules.payout(2000, 1, "losethem") == 500 and Rules.payout(2000, 1) == 500, "other quests' repeats still 25 %")
	local now = 2000000000
	ok(Rules.canStart(id, {}, {}, now) == true, "never cleared")
	ok(Rules.canStart(id, { [id] = 1 }, { [id] = now - (USER.cooldown - 1) }, now) == false, (USER.cooldown - 1) .. " s: cooldown")
	ok(Rules.canStart(id, { [id] = 1 }, { [id] = now - USER.cooldown }, now) == true, USER.cooldown .. " s: ready")
	local all = {} for _, oid in Config.Order do all[oid] = 1 end
	ok(Rules.arcsDone(all) == true, "arcs complete without the bank job")
	local o = BH.origin(P)
	if needsBuilding then
		ok(o ~= nil and BH.inside(P, o, o * Vector3.new(0, 3, -9)) and not BH.inside(P, o, o * Vector3.new(0, 3, -1)), "origin, porch inside, steps outside")
	end
end

-----------------------------------------------------------------------------------------------------------------------
-- 1b. v8c, PER PLACE, COUNTED APART: its own course (Downtown: unchanged); the housings' walls; the walker
-----------------------------------------------------------------------------------------------------------------------
-- The builder's hall (build_garage_bank.lua buildBank: the same in every bank), bank frame: the two walls between the
-- lanes. Behind a level beam's end stands the lane wall whose face is that end of its lane, or one of the hall's two
-- outer walls (they run the hall's whole depth).
local HALLPLAN = {
	{ name = "LaneWall1", u0 = -7, u1 = -6, d0 = 35, d1 = 56 },
	{ name = "LaneWall2", u0 = 6, u1 = 7, d0 = 41, d1 = 62 },
}
-- THE WALKER's numbers (the header's v8c part says who it is). The same for every place.
local WALK = {
	speed = 16, -- studs/s on foot (StarterPlayer.CharacterWalkSpeed)
	jump = 50, gravity = 196.2, -- a jump's take-off speed and gravity (CharacterJumpPower, Workspace.Gravity): 6.4 up, 0.51 s
	low = 2.0, -- a level beam that never rises over this is a low bar: jumped; every other laser is passed on the ground
	runup = 1.0, -- studs before a low bar's reach from which the jump may start
	margin = 0.1, -- the last safe spot: this far outside a laser's reach (Body.radius + Beam.radius)
	need = 0.6, -- s: it sets off at the first moment from which every start in the next `need` s crosses untouched
	grid = 0.025, -- s between the start times looked at
	step = 0.0125, -- s between the body's samples while it moves (0.2 studs)
	starts = 240, every = 0.37, -- the walks: their start times on the lasers' clock
	replays = 12, -- of them walked again, step by step, against ALL the lasers
	root = 3.0, -- the body's root over its feet (the item's reach is measured from the root)
	within = 0.15, -- a new course's mean time: within this share of Downtown's, either way
	-- THE ROUTE (the builder's hall): in at the lobby's door, lane 1 north to the first turn, across, lane 2 south to
	-- the second turn, across, lane 3 north through the vault's door, on into the vault, then straight for the item
	door = 34.5, turn1 = 59, turn2 = 38, vault = 62.5, inside = 66,
	dir = { 1, -1, 1 },
}
-- (v9) THE WALKER'S ROUTE on place P: { legs = { { d from, d to } a lane }, dir = { +1 / -1 a lane }, vault, inside }.
-- A place whose PLANS row has a `route` (a store): the lobby line, its turns, its last d. Any other: the shared
-- hall's (WALK), exactly as before, and none for a place with its own lanes or hall (nil).
local function routeOf(P)
	local plan = PLANS[P.id]
	local r = plan and plan.route
	if r then
		local pts = { r.door }
		for _, t in r.turns do pts[#pts + 1] = t end
		pts[#pts + 1] = r.last
		local legs = {}
		for i = 1, #pts - 1 do legs[i] = { pts[i], pts[i + 1] } end
		if #legs ~= #P.Lanes or #r.dir ~= #P.Lanes then return nil end
		return { legs = legs, dir = r.dir, vault = r.last, inside = r.last }
	end
	local W = WALK
	if P.Lanes ~= BH.Lanes or P.Hall ~= BH.Hall or #P.Lanes ~= #W.dir then return nil end
	return { legs = { { W.door, W.turn1 }, { W.turn1, W.turn2 }, { W.turn2, W.vault } }, dir = W.dir, vault = W.vault, inside = W.inside }
end
local function sameDeep(a, b)
	if type(a) ~= type(b) then return false end
	if type(a) ~= "table" then return a == b end
	for k, v in a do if not sameDeep(v, b[k]) then return false end end
	for k in b do if a[k] == nil then return false end end
	return true
end
-- (v8b's preview pointing, for a run of this section alone: the same two lines checkPlace has)
local function pointAtPreview(P)
	local pv = if type(PREVIEWS) == "table" then PREVIEWS[P.id] else nil
	if typeof(pv) == "Instance" and pv:FindFirstChild("Bank") and pv:GetAttribute("BankId") == P.id and P.root ~= pv then
		P.root, P.path = pv, { "Bank", "Heist", "Origin" }
	end
end

-- The walker on place P: { problems = { text }, crossings = { ... }, and (when it could walk) mean, min, max, walking,
-- waitMean, waitMax, stuck, offered, offeredWhat, taken, replays, replayHits, replaySamples, cpu }. Kept per place id.
local walked = {}
local function walkerOf(P)
	if walked[P.id] then return walked[P.id] end
	local clock = os.clock()
	local W = WALK
	local res = { problems = {}, crossings = {} }
	walked[P.id] = res
	local route = routeOf(P)
	if not route then
		res.problems[1] = "this place has its own lanes or hall: the walker's route is the shared hall's"
		return res
	end
	res.dir = route.dir
	local air = 2 * W.jump / W.gravity
	local function feetAt(tj)
		if tj <= 0 or tj >= air then return 0 end
		return W.jump * tj - W.gravity / 2 * tj * tj
	end
	local function cycleOf(l) return if l.kind == "blink" then l.on + l.off else l.period end
	local function isLow(l)
		if l.kind == "bar" or l.kind == "sweep" then return l.y <= W.low end
		if l.kind == "rise" then return math.max(l.y0, l.y1) <= W.low end
		return false
	end
	local mids = {}
	for i, lane in P.Lanes do mids[i] = (lane.u0 + lane.u1) / 2 end
	local legs = route.legs

	-- the crossings, in the order they are walked: each laser's reach along its lane (+ the margin; + the run-up on the
	-- side a low bar is walked from); reaches that run into each other are one crossing
	local cs = {}
	for lane = 1, #P.Lanes do
		local dir = route.dir[lane]
		local zones = {}
		for i, l in P.Lasers do
			if l.lane == lane then
				local a, b = loOf(l) - R - W.margin, hiOf(l) + R + W.margin
				if isLow(l) then
					if dir > 0 then a -= W.runup else b += W.runup end
				end
				zones[#zones + 1] = { lane = lane, a = a, b = b, lasers = { l }, ids = { i } }
			end
		end
		table.sort(zones, function(x, y) if x.a ~= y.a then return x.a < y.a end return x.ids[1] < y.ids[1] end)
		local merged = {}
		for _, z in zones do
			local m = merged[#merged]
			if m and z.a < m.b - 1e-9 then
				m.b = math.max(m.b, z.b)
				m.lasers[#m.lasers + 1] = z.lasers[1]
				m.ids[#m.ids + 1] = z.ids[1]
			else
				merged[#merged + 1] = z
			end
		end
		local lo, hi = math.min(legs[lane][1], legs[lane][2]), math.max(legs[lane][1], legs[lane][2])
		for k = 1, #merged do
			local z = merged[if dir > 0 then k else #merged + 1 - k]
			if z.a < lo - 1e-9 or z.b > hi + 1e-9 then
				res.problems[#res.problems + 1] = string.format("lane %d: a laser's reach (d %.2f .. %.2f) runs out of the lane's walk (d %g .. %g), into a turn or a door", lane, z.a, z.b, lo, hi)
			end
			cs[#cs + 1] = z
		end
	end
	res.crossings = cs

	-- nothing in reach between the crossings (the walk's points outside every crossing, every 0.25 studs, against each
	-- laser's reach whatever the time and the body's height: BankHeist.touched's own level tests)
	local inReach, points = 0, 0
	local inset = BH.PostInset
	local function reachable(u, d)
		for _, l in P.Lasers do
			local lane = P.Lanes[l.lane]
			if l.kind == "post" then
				if u > lane.u0 + inset - R and u < lane.u1 - inset + R and math.abs(d - l.d) < R then return true end
			elseif u > lane.u0 - R and u < lane.u1 + R and d > loOf(l) - R and d < hiOf(l) + R then
				return true
			end
		end
		return false
	end
	for lane = 1, #P.Lanes do
		local from, to = legs[lane][1], legs[lane][2]
		local len = math.abs(to - from)
		for k = 0, math.floor(len / 0.25) do
			local d = from + (to - from) * math.min(1, k * 0.25 / len)
			local crossing = false
			for _, c in cs do
				if c.lane == lane and d >= c.a and d <= c.b then crossing = true break end
			end
			if not crossing then
				points += 1
				if reachable(mids[lane], d) then inReach += 1 end
			end
		end
		if lane < #P.Lanes then
			local across = math.abs(mids[lane + 1] - mids[lane])
			for k = 0, math.floor(across / 0.25) do
				points += 1
				if reachable(mids[lane] + (mids[lane + 1] - mids[lane]) * math.min(1, k * 0.25 / across), to) then inReach += 1 end
			end
		end
	end
	if inReach > 0 then
		res.problems[#res.problems + 1] = string.format("%d of the walk's %d points between the crossings are in a laser's reach", inReach, points)
	end
	res.points = points

	-- one crossing walked from its near end at time t, one jump starting j s in (nil = none): never touched?
	local function crossOk(c, t, j)
		local lane = P.Lanes[c.lane]
		local u = (lane.u0 + lane.u1) / 2
		local T = (c.b - c.a) / W.speed
		local steps = math.ceil(T / W.step)
		local dir = route.dir[c.lane]
		local from = if dir > 0 then c.a else c.b
		for i = 0, steps do
			local s = math.min(i * W.step, T)
			if BH.touched(P, t + s, u, if j then feetAt(s - j) else 0, from + dir * s * W.speed) then return false end
		end
		return true
	end
	-- every start time of one cycle of the crossing: open or not (and the jump it takes). A crossing's lasers alone can
	-- touch a body in it (the check above), so BankHeist.touched runs on those alone here.
	local keep = P.Lasers
	local okScan, errScan = pcall(function()
		for _, c in cs do
			local cyc, same = nil, true
			for _, l in c.lasers do
				local p = cycleOf(l)
				if p then
					if cyc and math.abs(p - cyc) > 1e-9 then same = false end
					cyc = cyc or p
				end
			end
			local horizon = if not cyc then W.grid elseif same then cyc else 60
			local nG = math.max(1, math.round(horizon / W.grid))
			c.exact = (not cyc) or (same and math.abs(nG * W.grid - horizon) < 1e-6)
			c.cycle, c.n = horizon, nG
			local low = false
			for _, l in c.lasers do low = low or isLow(l) end
			c.low = low
			local T = (c.b - c.a) / W.speed
			local G, J = table.create(nG, false), table.create(nG, false)
			P.Lasers = c.lasers
			for i = 0, nG - 1 do
				local t = i * W.grid
				if low then
					local j = 0
					while j <= T + 1e-9 do
						if crossOk(c, t, j) then G[i + 1], J[i + 1] = true, j break end
						j += W.grid
					end
				else
					G[i + 1] = crossOk(c, t, nil)
				end
			end
			P.Lasers = keep
			c.G, c.J = G, J
			-- its way-throughs: the stretches of open start times (the cycle goes round)
			local open, first = 0, nil
			for i = 1, nG do
				if G[i] then open += 1 elseif not first then first = i end
			end
			c.open = open / nG
			if not first then
				c.longest, c.shortest = math.huge, math.huge
			else
				local longest, shortest, run = 0, math.huge, 0
				for k = 1, nG do
					if G[(first + k - 1) % nG + 1] then
						run += 1
					else
						if run > 0 then longest, shortest = math.max(longest, run * W.grid), math.min(shortest, run * W.grid) end
						run = 0
					end
				end
				c.longest, c.shortest = longest, if shortest == math.huge then 0 else shortest
			end
		end
	end)
	P.Lasers = keep
	if not okScan then
		res.problems[#res.problems + 1] = "the scan stopped on an error: " .. tostring(errScan)
		return res
	end

	-- the walks
	local D = P.Diamond
	local reach = math.sqrt(math.max(0, D.reach * D.reach - (D.y - W.root) ^ 2))
	local tail = math.abs(route.inside - route.vault) + math.max(0, math.sqrt((mids[#mids] - D.u) ^ 2 + (route.inside - D.d) ^ 2) - reach)
	local walking = tail
	for lane = 1, #P.Lanes do
		walking += math.abs(legs[lane][2] - legs[lane][1]) + (if lane < #P.Lanes then math.abs(mids[lane + 1] - mids[lane]) else 0)
	end
	res.walking = walking / W.speed
	local need = math.round(W.need / W.grid)
	local sum, least, most, waitSum, waitMost, stuck, taken = 0, math.huge, 0, 0, 0, 0, math.huge
	local kept = {}
	local every = math.max(1, W.starts // W.replays)
	for sIx = 0, W.starts - 1 do
		local t0 = sIx * W.every
		local t, waited, landAt, alive = t0, 0, -math.huge, true
		local events = {}
		local ci = 1
		for lane = 1, #P.Lanes do
			local dir = route.dir[lane]
			local pos = legs[lane][1]
			while alive and cs[ci] and cs[ci].lane == lane do
				local c = cs[ci]
				local near, far = (if dir > 0 then c.a else c.b), (if dir > 0 then c.b else c.a)
				t += math.abs(near - pos) / W.speed
				if landAt > t then -- (it lands before it goes on)
					waited += landAt - t
					t = landAt
				end
				local found = nil
				local k = math.ceil(t / W.grid - 1e-9)
				local limit = k + 2 * c.n + need + 2
				while k <= limit do
					local good = true
					for q = 0, need do
						if not c.G[(k + q) % c.n + 1] then good = false break end
					end
					if good then found = k break end
					k += 1
				end
				if not found then
					alive = false
					break
				end
				local go = found * W.grid
				waited += go - t
				-- the way-through it took: the whole stretch of open start times round the one it used
				if c.longest ~= math.huge then
					local run, b, f = 1, found - 1, found + 1
					while run < c.n and c.G[b % c.n + 1] do run += 1 b -= 1 end
					while run < c.n and c.G[f % c.n + 1] do run += 1 f += 1 end
					taken = math.min(taken, run * W.grid)
				end
				local j = c.J[found % c.n + 1]
				if j then landAt = go + j + air end
				events[#events + 1] = { c = c, go = go, j = j or nil }
				t = go + math.abs(far - near) / W.speed
				pos = far
				ci += 1
			end
			if not alive then break end
			t += math.abs(legs[lane][2] - pos) / W.speed
			if lane < #P.Lanes then t += math.abs(mids[lane + 1] - mids[lane]) / W.speed end
		end
		if alive then
			t += tail / W.speed
			local took = t - t0
			sum += took
			least, most = math.min(least, took), math.max(most, took)
			waitSum += waited
			waitMost = math.max(waitMost, waited)
			if sIx % every == 0 and #kept < W.replays then kept[#kept + 1] = { t0 = t0, events = events } end
		else
			stuck += 1
		end
	end
	local arrived = W.starts - stuck
	res.stuck, res.arrived = stuck, arrived
	if arrived == 0 then
		res.problems[#res.problems + 1] = "no walk arrives: a crossing never offers " .. W.need .. " s of way-through"
		return res
	end
	res.mean, res.min, res.max = sum / arrived, least, most
	res.waitMean, res.waitMax = waitSum / arrived, waitMost
	res.taken = taken
	res.offered, res.offeredWhat = math.huge, "-"
	for _, c in cs do
		if c.longest < res.offered then
			local names = {}
			for _, l in c.lasers do names[#names + 1] = l.kind end
			res.offered, res.offeredWhat = c.longest, string.format("%s, lane %d d %s", table.concat(names, " + "), c.lane, dText(c.lasers[1]))
		end
	end

	-- some of the walks again, step by step, against ALL the lasers, the body's height the jump's own (it may still be
	-- in the air past the crossing it jumped)
	local hits, samples = 0, 0
	for _, w in kept do
		local jumpAt = -math.huge
		local function seg(tA, tB, uA, dA, uB, dB)
			local T = tB - tA
			local steps = math.max(1, math.ceil(T / W.step))
			for i = 0, steps do
				local f = i / steps
				local t = tA + T * f
				samples += 1
				if BH.touched(P, t, uA + (uB - uA) * f, feetAt(t - jumpAt), dA + (dB - dA) * f) then hits += 1 end
			end
		end
		local t, e = w.t0, 0
		for lane = 1, #P.Lanes do
			local dir, u = route.dir[lane], mids[lane]
			local pos = legs[lane][1]
			for _, c in cs do
				if c.lane == lane then
					e += 1
					local ev = w.events[e]
					local near, far = (if dir > 0 then c.a else c.b), (if dir > 0 then c.b else c.a)
					local arrive = t + math.abs(near - pos) / W.speed
					seg(t, arrive, u, pos, u, near)
					seg(arrive, ev.go, u, near, u, near)
					if ev.j then jumpAt = ev.go + ev.j end
					local done = ev.go + math.abs(far - near) / W.speed
					seg(ev.go, done, u, near, u, far)
					t, pos = done, far
				end
			end
			local out = t + math.abs(legs[lane][2] - pos) / W.speed
			seg(t, out, u, pos, u, legs[lane][2])
			t = out
			if lane < #P.Lanes then
				local across = t + math.abs(mids[lane + 1] - u) / W.speed
				seg(t, across, u, legs[lane][2], mids[lane + 1], legs[lane][2])
				t = across
			end
		end
	end
	res.replays, res.replayHits, res.replaySamples = #kept, hits, samples
	res.cpu = os.clock() - clock
	return res
end

local function slots(P)
	local c = 0
	for _, l in P.Lasers do c += if l.kind == "blink" then #l.ys else 1 end
	return c
end
local function secs(x) return if x == math.huge then "always" else string.format("%.3f", x) end

local function checkV8c(P)
	local plan = PLANS[P.id]
	local W = WALK
	pointAtPreview(P)
	-- a. Downtown: nothing of it changed. Any other place with its own course: its Lasers are its own, 10 to 12 of
	-- them, and every other course table is the shared one (the same building)
	if P.id == "downtown" then
		local okPre, pre = pcall(function()
			return assert(loadstring(disk("backups/2026-11-20-garage-bank/pre_v8c/src/Shared/BankHeist.lua"), "=BankHeist(pre_v8c)"))()
		end)
		local differ, compared = {}, 0
		if okPre and type(pre) == "table" then
			for _, key in { "Lasers", "Lanes", "Hall", "Bounds", "Start", "Diamond", "PostTop", "PostInset", "MinRun", "Body", "Beam", "Emitter", "Near", "PickEvery", "Swap", "Rules", "Alarm",
				"MissionId", "Reward", "Cooldown", "Escape", "Chase" } do
				compared += 1
				if not sameDeep(BH[key], pre[key]) then differ[#differ + 1] = key end
			end
			local row0 = if type(pre.place) == "function" then pre.place() else nil
			for _, key in { "id", "kind", "name", "mission", "readyAttr", "path", "clerk", "clerkLook", "item", "mark", "reach" } do
				if not (key == "path" and P.root ~= nil) then -- (a preview stands in for its building: its path is this check's)
					compared += 1
					if not row0 or not sameDeep(P[key], row0[key]) then differ[#differ + 1] = "its row's " .. key end
				end
			end
			for _, key in { "Lasers", "Lanes", "Hall", "Bounds", "Start", "Diamond", "PostTop" } do
				compared += 1
				if P[key] ~= BH[key] then differ[#differ + 1] = "its row's " .. key .. " is not the shared table" end
			end
		end
		ok(okPre and type(pre) == "table" and #differ == 0, "v8c: Downtown's course, numbers or row are not pre_v8c's: " .. (if okPre then table.concat(differ, ", ") else tostring(pre)))
		lines[#lines + 1] = string.format("  DOWNTOWN AGAINST pre_v8c's BankHeist (through the relay): %d tables, numbers and row fields compared field for field, %d differ", compared, #differ)
	elseif plan and plan.own then
		local notShared = {}
		for _, key in { "Lanes", "Hall", "Bounds", "Start", "Diamond", "PostTop" } do
			if P[key] ~= BH[key] then notShared[#notShared + 1] = key end
		end
		ok(P.Lasers ~= BH.Lasers and #P.Lasers >= 10 and #P.Lasers <= 12 and #notShared == 0,
			string.format("v8c: %s must carry its own Lasers (10 to 12: it has %d%s) and share every other course table (not shared: %s)", P.id, #P.Lasers,
				if P.Lasers == BH.Lasers then ", the shared table" else "", table.concat(notShared, ", ")))
		lines[#lines + 1] = string.format("  ITS OWN COURSE: %d lasers (%d beams, so %d housing parts); item \"%s\", clerk look \"%s\"; lanes, hall, bounds, start, the item's spot, PostTop: the shared tables",
			#P.Lasers, slots(P), slots(P) * 4, tostring(P.item and P.item.kind), tostring(P.clerkLook))
	end

	-- b. THE HOUSINGS' WALLS
	local half = BH.Emitter.across / 2
	local function wallAt(u) -- the stretch of d of the wall whose face is at u
		for _, w in HALLPLAN do
			if math.abs(w.u0 - u) < 0.01 or math.abs(w.u1 - u) < 0.01 then return w.d0, w.d1, w.name end
		end
		if math.abs(u - P.Hall.u0) < 0.01 or math.abs(u - P.Hall.u1) < 0.01 then return P.Hall.d0, P.Hall.d1, "the hall's outer wall" end
		return nil
	end
	local bad, level, upright, tight, tightAt = {}, 0, 0, math.huge, "-"
	for i, l in P.Lasers do
		local lane = P.Lanes[l.lane]
		local lo, hi = loOf(l), hiOf(l)
		if l.kind == "post" then
			upright += 1
			local room = math.min(lo - half - P.Hall.d0, P.Hall.d1 - (hi + half), BH.PostInset - half)
			if room < -1e-6 then bad[#bad + 1] = string.format("%d post lane %d d %s (its floor / ceiling housing %.2f out of the hall or its lane)", i, l.lane, dText(l), -room) end
			if room < tight then tight, tightAt = room, string.format("%d post lane %d d %s", i, l.lane, dText(l)) end
		else
			level += 1
			local y0, y1
			if l.kind == "rise" then y0, y1 = math.min(l.y0, l.y1), math.max(l.y0, l.y1)
			elseif l.kind == "blink" then y0, y1 = math.min(table.unpack(l.ys)), math.max(table.unpack(l.ys))
			else y0, y1 = l.y, l.y end
			local room = math.min(y0 - half, P.PostTop - (y1 + half))
			for _, u in { lane.u0, lane.u1 } do
				local d0, d1 = wallAt(u)
				room = if d0 then math.min(room, lo - half - d0, d1 - (hi + half)) else -math.huge
			end
			if room < -1e-6 then bad[#bad + 1] = string.format("%d %s lane %d d %s (%s)", i, l.kind, l.lane, dText(l), if room == -math.huge then "no wall at an end of its lane" else string.format("%.2f off a wall's end, the floor or the ceiling", -room)) end
			if room < tight then tight, tightAt = room, string.format("%d %s lane %d d %s", i, l.kind, l.lane, dText(l)) end
		end
	end
	ok(#bad == 0, "v8c: emitter housings with no wall (or floor / ceiling) behind them: " .. table.concat(bad, "; "))
	lines[#lines + 1] = string.format("  HOUSINGS: %d level beams' lasers (a wall behind both ends, all the way they slide or rise) and %d upright ones (floor and ceiling), a housing %.1f across: %d without; the nearest to a wall's end: %.2f (%s)",
		level, upright, BH.Emitter.across, #bad, tight, tightAt)
	local O = BH.origin(P)
	local originPart = P.root or workspace
	for _, name in P.path do
		originPart = originPart and originPart:FindFirstChild(name)
	end
	local bank = originPart and originPart.Parent and originPart.Parent.Parent
	if O and bank then
		local off, seen = {}, {}
		for _, w in HALLPLAN do
			local part = bank:FindFirstChild(w.name, true)
			if not part or not part:IsA("BasePart") then
				off[#off + 1] = w.name .. " is missing"
			else
				local u0, u1, d0, d1 = math.huge, -math.huge, math.huge, -math.huge
				for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do
					local u, _, d = BH.toLocal(O, part.CFrame * Vector3.new(sx * part.Size.X / 2, 0, sz * part.Size.Z / 2))
					u0, u1, d0, d1 = math.min(u0, u), math.max(u1, u), math.min(d0, d), math.max(d1, d)
				end end
				seen[#seen + 1] = string.format("%s u %.2f .. %.2f d %.2f .. %.2f", w.name, u0, u1, d0, d1)
				if math.abs(u0 - w.u0) > 0.01 or math.abs(u1 - w.u1) > 0.01 or math.abs(d0 - w.d0) > 0.01 or math.abs(d1 - w.d1) > 0.01 then
					off[#off + 1] = seen[#seen] .. string.format(" (the plan: u %g .. %g d %g .. %g)", w.u0, w.u1, w.d0, w.d1)
				end
			end
		end
		ok(#off == 0, "v8c: the lane walls in the place are not the plan's (HALLPLAN): " .. table.concat(off, "; "))
		lines[#lines + 1] = "  the lane walls, measured in the " .. (if P.root then "preview" else "place") .. ": " .. table.concat(seen, "; ")
	else
		lines[#lines + 1] = "  (not built: the lane walls were not measured; HALLPLAN is the builder's)"
	end

	-- c. THE WALKER
	local w = walkerOf(P)
	ok(#w.problems == 0, "v8c walker, " .. P.id .. ": " .. table.concat(w.problems, "; "))
	for _, c in w.crossings do
		if c.G then
			local names = {}
			for k, l in c.lasers do names[k] = string.format("%d %s d %s", c.ids[k], l.kind, dText(l)) end
			lines[#lines + 1] = string.format("    lane %d  %-34s stands at d %.2f, clear at %.2f; way-through %s%s, open %.0f %% of %s%s%s", c.lane, table.concat(names, " + "),
				(if W.dir[c.lane] > 0 then c.a else c.b), (if W.dir[c.lane] > 0 then c.b else c.a), if c.longest == math.huge then "always" else secs(c.longest) .. " s at the longest",
				if c.shortest ~= c.longest then " (" .. secs(c.shortest) .. " at the shortest)" else "", c.open * 100,
				if c.cycle > W.grid then string.format("its %.1f s", c.cycle) else "the time", if c.low then ", jumped" else "", if c.exact then "" else " (lasers of different periods: 60 s looked at, taken as going round)")
		end
	end
	ok(w.mean ~= nil and w.stuck == 0, string.format("v8c walker, %s: %s of %d walks never arrive", P.id, tostring(w.stuck), W.starts))
	ok(w.mean ~= nil and w.replays > 0 and w.replayHits == 0, string.format("v8c walker, %s: touched at %s of %s samples of %s walks replayed against all the lasers", P.id, tostring(w.replayHits), tostring(w.replaySamples), tostring(w.replays)))
	if w.mean then
		lines[#lines + 1] = string.format("  WALKER %s: lobby door -> item %.2f s on average (%.2f .. %.2f over %d starts; %.2f s of it walking), waiting %.2f s on average (%.2f at most); tightest way-through offered %s s (%s), taken %s s; %d points between the crossings out of every reach; %d walks replayed against all lasers: %d samples, %d touched  (%.3f s CPU)",
			P.id, w.mean, w.min, w.max, w.arrived, w.walking, w.waitMean, w.waitMax, secs(w.offered), w.offeredWhat, secs(w.taken), w.points, w.replays, w.replaySamples, w.replayHits, w.cpu)
	end
	if P.id ~= "downtown" then
		local dt = BH.place("downtown")
		local d = if dt then walkerOf(dt) else { problems = {} }
		local okBoth = w.mean ~= nil and d.mean ~= nil
		ok(okBoth and math.abs(w.mean - d.mean) <= W.within * d.mean, if okBoth
			then string.format("v8c walker: %s takes %.2f s on average, Downtown %.2f: %+.1f %% (want within %g %%)", P.id, w.mean, d.mean, (w.mean / d.mean - 1) * 100, W.within * 100)
			else "v8c walker: no time for " .. P.id .. " or for Downtown to compare")
		ok(okBoth and w.offered >= d.offered - 1e-6 and w.taken >= d.taken - 1e-6, if okBoth
			then string.format("v8c walker: %s's tightest way-through is %s s offered / %s s taken, tighter than Downtown's %s / %s", P.id, secs(w.offered), secs(w.taken), secs(d.offered), secs(d.taken))
			else "v8c walker: no way-through for " .. P.id .. " or for Downtown to compare")
		if okBoth then
			lines[#lines + 1] = string.format("  AGAINST DOWNTOWN: time %.2f s against %.2f (%+.1f %%; allowed %g %%); tightest way-through offered %s s against %s, taken %s s against %s",
				w.mean, d.mean, (w.mean / d.mean - 1) * 100, W.within * 100, secs(w.offered), secs(d.offered), secs(w.taken), secs(d.taken))
		end
	end
end

-----------------------------------------------------------------------------------------------------------------------
-- 1c. v9, A STORE (a place whose PLANS row is the store kit's: STOREPLAN). Counted apart, as a bank's two sections.
-----------------------------------------------------------------------------------------------------------------------
-- (a store's preview: build_stores.lua's Folder, child `Store`, attribute StoreId)
local function pointStorePreview(P)
	local pv = if type(PREVIEWS) == "table" then PREVIEWS[P.id] else nil
	if typeof(pv) == "Instance" and pv:FindFirstChild("Store") and pv:GetAttribute("StoreId") == P.id and P.root ~= pv then
		P.root, P.path = pv, { "Store", "Heist", "Origin" }
		lines[#lines + 1] = "  (" .. P.id .. ": the builder's preview, parented nowhere, stands in for its building)"
	end
end

-- THE LASER FLOORS of a store's course (place P on the store kit's floor, `plan` = STOREPLAN): what a bank's course
-- must hold, in the form that fits one room with two aisles. Needs no building.
local function storeLasers(P, plan)
	local D = P.Diamond
	local function everHit(u, d, feet)
		for i = 0, 600 do if BH.touched(P, i * 0.05, u, feet or 0, d) then return true end end
		return false
	end
	local function withLasers(list, f)
		local keep = P.Lasers
		P.Lasers = list
		local res = table.pack(pcall(f))
		P.Lasers = keep
		if not res[1] then error(res[2], 0) end
		return table.unpack(res, 2, res.n)
	end
	-- a. 4 or 5 lasers, of the kinds that exist, each in one of the two aisles
	local KINDS = { bar = true, sweep = true, rise = true, blink = true, post = true }
	local odd, byLane = {}, {}
	for i, l in P.Lasers do
		if not KINDS[l.kind] or not P.Lanes[l.lane] then
			odd[#odd + 1] = string.format("%d %s lane %s", i, tostring(l.kind), tostring(l.lane))
		else
			byLane[l.lane] = byLane[l.lane] or {}
			table.insert(byLane[l.lane], i)
		end
	end
	ok(#P.Lasers >= 4 and #P.Lasers <= 5 and #odd == 0 and #P.Lanes == 2, string.format("%s: a store's course is 4 or 5 lasers of the five kinds in its two aisles: it has %d (%s)", P.id, #P.Lasers, table.concat(odd, "; ")))
	for _, list in byLane do
		table.sort(list, function(a, b) return dOf(P.Lasers[a]) < dOf(P.Lasers[b]) end)
	end
	-- b. never touched: a body on the lobby line at any u (the entrance is south of it), where a touched beam puts
	-- you, and anywhere the item can be taken from (within its reach, level, of its spot: a 0.75 grid)
	local lineHit, linePts = 0, 0
	for u = plan.room.u0 + 1, plan.room.u1 - 1, 1 do
		linePts += 1
		if everHit(u, plan.line) or everHit(u, plan.line, plan.counter.top) then lineHit += 1 end
	end
	ok(lineHit == 0, string.format("%s: a body on the lobby line (d %g) is touched at %d of %d places across the shop", P.id, plan.line, lineHit, linePts))
	ok(not everHit(P.Start.u, P.Start.d) and P.Start.d < plan.line, P.id .. ": the spot a touched beam puts you (Start) is touched, or not in the entrance")
	local lvl = math.sqrt(math.max(0, D.reach ^ 2 - (D.y - WALK.root) ^ 2)) -- the item's reach, level, from a standing body's root
	local zoneHit, zonePts = 0, 0
	local u = D.u - lvl
	while u <= D.u + lvl + 1e-9 do
		local d = D.d - lvl
		while d <= D.d + lvl + 1e-9 do
			if (u - D.u) ^ 2 + (d - D.d) ^ 2 <= lvl * lvl + 1e-9 and u > plan.room.u0 and u < plan.room.u1 and d >= plan.line then
				zonePts += 1
				if everHit(u, d) then zoneHit += 1 end
			end
			d += 0.75
		end
		u += 0.75
	end
	ok(zoneHit == 0 and zonePts > 0, string.format("%s: a body where the item can be taken from (within %.2f of its spot, level) is touched at %d of %d points", P.id, lvl, zoneHit, zonePts))
	-- c. a way through each laser, 0.45 s or more at a time (as a bank's)
	for i, l in P.Lasers do
		local lane = P.Lanes[l.lane]
		if lane and KINDS[l.kind] then
			local mid, d = (lane.u0 + lane.u1) / 2, dOf(l)
			local w
			if l.kind == "post" then
				w = math.max(longest(function(t) return not BH.touched(P, t, lane.u0 + 1.2, 0, d) end), longest(function(t) return not BH.touched(P, t, lane.u1 - 1.2, 0, d) end))
			elseif l.kind == "blink" or l.kind == "rise" then
				w = longest(function(t) return not BH.touched(P, t, mid, 0, d) end)
			else
				w = longest(function(t) return not BH.touched(P, t, mid, 1.6, d) end)
			end
			lines[#lines + 1] = string.format("  %d %s aisle %d d %s: free for %.2f s at a time", i, l.kind, l.lane, dText(l), w)
			ok(w >= 0.45, string.format("%s: laser %d way through %.2f s", P.id, i, w))
		end
	end
	-- d. between neighbouring lasers of an aisle: 1.4+ to stand, by arithmetic and sampled (the longest stretch of d
	-- never touched in 30 s at three places across the aisle: a 0.1 scan, both ends by bisection)
	local function stretch(dA, dB, us)
		local function hit(d)
			for _, uu in us do if everHit(uu, d) then return true end end
			return false
		end
		local bestA, bestB, a = nil, nil, nil
		local d = dA
		while d <= dB + 1e-9 do
			if not hit(d) then
				a = a or d
				if not bestA or d - a > bestB - bestA then bestA, bestB = a, d end
			else
				a = nil
			end
			d += 0.1
		end
		if not bestA then return 0 end
		local lo, hi = math.max(dA, bestA - 0.1), bestA
		if lo < bestA and hit(lo) then
			for _ = 1, 10 do local m = (lo + hi) / 2 if hit(m) then lo = m else hi = m end end
		else
			hi = lo
		end
		local t0, t1 = bestB, math.min(dB, bestB + 0.1)
		if t1 > bestB and hit(t1) then
			for _ = 1, 10 do local m = (t0 + t1) / 2 if hit(m) then t1 = m else t0 = m end end
		else
			t0 = t1
		end
		return t0 - hi
	end
	for laneIx, list in byLane do
		local lane = P.Lanes[laneIx]
		local us = { lane.u0 + 1.2, (lane.u0 + lane.u1) / 2, lane.u1 - 1.2 }
		for k = 1, #list - 1 do
			local a, b = P.Lasers[list[k]], P.Lasers[list[k + 1]]
			local arith = loOf(b) - hiOf(a) - 2 * R
			local sampled = withLasers({ a, b }, function() return stretch(hiOf(a), loOf(b), us) end)
			ok(arith >= 1.4, string.format("%s: between lasers %d and %d (aisle %d) %.2f to stand, by arithmetic", P.id, list[k], list[k + 1], laneIx, arith))
			ok(sampled >= 1.4, string.format("%s: between lasers %d and %d (aisle %d) %.2f to stand, sampled", P.id, list[k], list[k + 1], laneIx, sampled))
			lines[#lines + 1] = string.format("  to stand between %d %s and %d %s (aisle %d): %.2f sampled, %.2f arithmetic", list[k], a.kind, list[k + 1], b.kind, laneIx, sampled, arith)
		end
	end
	-- e. the first laser clear of the lobby line, the nearest laser clear of the item's spot, every laser clear of
	-- the turn's middle line: each by a body (arithmetic)
	local nearLine, nearItem, nearTurn = math.huge, math.huge, math.huge
	for _, l in P.Lasers do
		nearLine = math.min(nearLine, loOf(l) - R - plan.line)
		nearTurn = math.min(nearTurn, plan.route.turns[1] - BH.Body.radius - (hiOf(l) + R))
		local lane = P.Lanes[l.lane]
		if lane and D.u >= lane.u0 and D.u <= lane.u1 then
			nearItem = math.min(nearItem, loOf(l) - R - (D.d + lvl))
		end
	end
	ok(nearLine >= 0, string.format("%s: a laser reaches %.2f south of the lobby line: into the entrance", P.id, -nearLine))
	ok(nearItem >= 0 and nearItem ~= math.huge, string.format("%s: a laser reaches %.2f into where the item is taken from (or its aisle has no laser)", P.id, -nearItem))
	ok(nearTurn >= 0, string.format("%s: a laser reaches %.2f into the walk round the shelf wall's end", P.id, -nearTurn))
	lines[#lines + 1] = string.format("  the nearest beam's reach: %.2f north of the lobby line (d %g), %.2f north of where the item can be taken (d %.2f), %.2f short of a body on the turn's middle line (d %g)",
		nearLine, plan.line, nearItem, D.d + lvl, nearTurn, plan.route.turns[1])
	-- f. the rest spots
	for _, s in plan.rest do
		ok(not everHit(s[1], s[2]), string.format("%s: rest spot u %.1f d %.1f is hit", P.id, s[1], s[2]))
	end
	-- g. THE HOUSINGS' WALLS: behind both ends of every level beam a wall of the plan, the whole stretch it moves along
	-- and up; every upright beam's housings on the room's floor and ceiling, inside its aisle
	local half = BH.Emitter.across / 2
	local function wallAt(uu)
		for _, w in plan.walls do
			if math.abs(w.face - uu) < 0.01 then return w.d0, w.d1 end
		end
		return nil
	end
	local bad, level, upright, tight, tightAt = {}, 0, 0, math.huge, "-"
	for i, l in P.Lasers do
		local lane = P.Lanes[l.lane]
		if lane then
			local lo, hi = loOf(l), hiOf(l)
			local room
			if l.kind == "post" then
				upright += 1
				room = math.min(lo - half - plan.room.d0, plan.room.d1 - (hi + half), BH.PostInset - half)
				for _, sd in plan.solids do -- (its floor housing must not stand in a counter or a shelf)
					if lane.u1 > sd.u0 and lane.u0 < sd.u1 and hi + half > sd.d0 and lo - half < sd.d1 then room = -math.huge end
				end
			else
				level += 1
				local y0, y1
				if l.kind == "rise" then y0, y1 = math.min(l.y0, l.y1), math.max(l.y0, l.y1)
				elseif l.kind == "blink" then y0, y1 = math.min(table.unpack(l.ys)), math.max(table.unpack(l.ys))
				else y0, y1 = l.y, l.y end
				room = math.min(y0 - half, P.PostTop - (y1 + half))
				for _, uu in { lane.u0, lane.u1 } do
					local d0, d1 = wallAt(uu)
					room = if d0 then math.min(room, lo - half - d0, d1 - (hi + half)) else -math.huge
				end
			end
			if room < -1e-6 then bad[#bad + 1] = string.format("%d %s aisle %d d %s (%s)", i, l.kind, l.lane, dText(l), if room == -math.huge then "no wall at an end of its aisle, or it stands in a counter" else string.format("%.2f off a wall's end, the floor or the ceiling", -room)) end
			if room < tight then tight, tightAt = room, string.format("%d %s aisle %d d %s", i, l.kind, l.lane, dText(l)) end
		end
	end
	ok(#bad == 0, P.id .. ": emitter housings with no wall (or floor / ceiling) behind them: " .. table.concat(bad, "; "))
	lines[#lines + 1] = string.format("  HOUSINGS: %d level beams' lasers (a wall behind both ends: the side walls, the shelf wall d %g .. %g) and %d upright ones (floor and ceiling), a housing %.1f across: %d without; the nearest to a wall's end: %.2f (%s)",
		level, plan.walls[2].d0, plan.walls[2].d1, upright, BH.Emitter.across, #bad, tight, tightAt)
end

local function checkStore(P, real)
	local plan = PLANS[P.id]
	local K = BH.Store
	local USER = USERS[P.kind] or {}
	pointStorePreview(P)
	local O = BH.origin(P)
	if not O then
		lines[#lines + 1] = string.format("  NOT BUILT: no frame part at %s: the checks that measure its building were not run (the game leaves such a place out)", table.concat(P.path, "."))
	end
	local D = P.Diamond
	-- its tables are the store kit's, its lasers and its item its course's; the kit's numbers are the plan's
	local course = if type(K) == "table" and P.course then K.Courses[P.course] else nil
	local notKit = {}
	for _, key in { "Lanes", "Hall", "Bounds", "Start", "Diamond", "PostTop", "MinRun", "Lamp" } do
		if not K or P[key] ~= K[key] then notKit[#notKit + 1] = key end
	end
	ok(course ~= nil and P.Lasers == course.Lasers and P.item.kind == course.item and #notKit == 0 and P.clerk == false,
		string.format("%s: its course \"%s\" (lasers, item \"%s\") or its floor is not the store kit's (not BankHeist.Store's: %s)", P.id, tostring(P.course), tostring(P.item and P.item.kind), table.concat(notKit, ", ")))
	local w1, w2, w3, w4 = plan.walls[1], plan.walls[2], plan.walls[3], plan.walls[4]
	ok(#P.Lanes == 2 and P.Lanes[1].u0 == w1.face and P.Lanes[1].u1 == w2.face and P.Lanes[2].u0 == w3.face and P.Lanes[2].u1 == w4.face
		and P.Hall.d0 - 1 == plan.line and P.Hall.u0 == plan.room.u0 and P.Hall.u1 == plan.room.u1 and P.Hall.d1 == plan.room.d1 and P.PostTop == plan.room.top
		and P.Bounds.u0 < -plan.outer.u and P.Bounds.u1 > plan.outer.u and P.Bounds.d1 > plan.outer.d1 and P.Bounds.d0 >= plan.outer.d0 - 0.001 and P.Bounds.d0 < plan.room.d0 and P.Bounds.y1 > plan.room.top,
		P.id .. ": the store kit's Lanes / Hall / PostTop / Bounds are not the builder's plan (the aisles between the walls' faces, the lobby line, the room, the shop front's face)")
	lines[#lines + 1] = string.format("  ITS COURSE \"%s\": %d lasers (%d beams, so %d housing parts); item \"%s\"; floor = the store kit's (BankHeist.Store): lobby line d %g, item at u %g d %g (reach %g, server %g), MinRun %g s, PostTop %g",
		tostring(P.course), #P.Lasers, slots(P), slots(P) * 4, tostring(P.item and P.item.kind), plan.line, D.u, D.d, D.reach, D.serverReach, P.MinRun, P.PostTop)
	storeLasers(P, plan)

	-- THE ITEM CANNOT BE HAD FROM THE ENTRANCE. Every place a body can stand south of the lobby line (the floor; the
	-- counter's top, up to the glass), a 0.25 grid: none within the item's reach (so that client never asks), and all
	-- of it is the server's "lobby" (a take is refused MinRun s from the last moment there). Aisle 1: nothing within
	-- the server's reach.
	local function inSolid(u, d, grow)
		for _, sd in plan.solids do
			if u > sd.u0 - grow and u < sd.u1 + grow and d > sd.d0 - grow and d < sd.d1 + grow then return sd end
		end
		return nil
	end
	local nearFloor, nearTop, nearAisle1 = math.huge, math.huge, math.huge
	local u = plan.room.u0 + 0.5
	while u <= plan.room.u1 - 0.5 + 1e-9 do
		local d = plan.room.d0 + 0.5
		while d <= plan.room.d1 - 0.5 + 1e-9 do
			local level2 = (u - D.u) ^ 2 + (d - D.d) ^ 2
			if d < plan.line then
				local sd = inSolid(u, d, 0)
				if sd and sd.name == "Counter" and d <= plan.counter.d1 - 0.5 then
					nearTop = math.min(nearTop, math.sqrt(level2 + (plan.counter.top + WALK.root - D.y) ^ 2))
				elseif not inSolid(u, d, 0.5) then
					nearFloor = math.min(nearFloor, math.sqrt(level2 + (WALK.root - D.y) ^ 2))
				end
			elseif u <= P.Lanes[1].u1 then
				nearAisle1 = math.min(nearAisle1, math.sqrt(level2)) -- (level: a jump may bring the root to the item's height)
			end
			d += 0.25
		end
		u += 0.25
	end
	ok(nearFloor > D.reach and nearTop > D.reach, string.format("%s: the item can be asked for from the entrance: %.2f from its floor, %.2f from the counter's top (reach %g)", P.id, nearFloor, nearTop, D.reach))
	ok(nearAisle1 > D.serverReach, string.format("%s: aisle 1 comes within %.2f of the item (the server's reach %g)", P.id, nearAisle1, D.serverReach))
	ok(plan.counter.d1 < plan.line and plan.solids[2].d1 + 0.5 >= plan.line, P.id .. ": the counter's top is not all south of the lobby line, or a body in the cage can stand south of it")
	lines[#lines + 1] = string.format("  the item from the entrance: nearest %.2f from the floor, %.2f standing on the counter against the glass (reach %g: never asked for; all of it is the lobby); nearest from aisle 1 %.2f (server reach %g)",
		nearFloor, nearTop, D.reach, nearAisle1, D.serverReach)

	-- MinRun, honestly: THE SHORTEST WAY ON FOOT from anywhere south of the lobby line to the first spot within the
	-- server's reach of the item (level: as if the root were at the item's height), round everything a body cannot
	-- walk through. A 0.25 grid, a body Body.radius wide, steps to the 8 neighbours (such a way is at most 8.24 % longer
	-- than the true shortest: the way's length / 1.0824 is a floor under it). MinRun must not be over that floor at
	-- 16 studs/s (nobody on foot is ever refused) nor under 0.7 of the grid's way (or it means nothing).
	local step, rad = 0.25, BH.Body.radius
	local nu = math.floor((plan.room.u1 - plan.room.u0) / step + 0.5) + 1
	local nd = math.floor((plan.room.d1 - plan.room.d0) / step + 0.5) + 1
	local free, dist = table.create(nu * nd, false), table.create(nu * nd, math.huge)
	local function cellOf(iu, id) return (id - 1) * nu + iu end
	for id = 1, nd do
		local d = plan.room.d0 + (id - 1) * step
		for iu = 1, nu do
			local uu = plan.room.u0 + (iu - 1) * step
			free[cellOf(iu, id)] = uu >= plan.room.u0 + rad and uu <= plan.room.u1 - rad and d >= plan.room.d0 + rad and d <= plan.room.d1 - rad and inSolid(uu, d, rad) == nil
		end
	end
	-- (Dijkstra with a plain binary heap of { distance, cell })
	local heap, hn = {}, 0
	local function push(x, c)
		hn += 1
		local i = hn
		heap[i] = { x, c }
		while i > 1 do
			local p = i // 2
			if heap[p][1] <= heap[i][1] then break end
			heap[p], heap[i] = heap[i], heap[p]
			i = p
		end
	end
	local function pop()
		local top = heap[1]
		heap[1] = heap[hn]
		heap[hn] = nil
		hn -= 1
		local i = 1
		while true do
			local l, r, m = 2 * i, 2 * i + 1, i
			if l <= hn and heap[l][1] < heap[m][1] then m = l end
			if r <= hn and heap[r][1] < heap[m][1] then m = r end
			if m == i then break end
			heap[m], heap[i] = heap[i], heap[m]
			i = m
		end
		return top[1], top[2]
	end
	for id = 1, nd do
		if plan.room.d0 + (id - 1) * step < plan.line then
			for iu = 1, nu do
				local c = cellOf(iu, id)
				if free[c] then dist[c] = 0 push(0, c) end
			end
		end
	end
	local way, wayU, wayD = math.huge, 0, 0
	while hn > 0 do
		local x, c = pop()
		if x <= dist[c] then
			local id = (c - 1) // nu + 1
			local iu = c - (id - 1) * nu
			local uu, d = plan.room.u0 + (iu - 1) * step, plan.room.d0 + (id - 1) * step
			if d >= plan.line and (uu - D.u) ^ 2 + (d - D.d) ^ 2 <= D.serverReach ^ 2 then
				way, wayU, wayD = x, uu, d
				break
			end
			for du = -1, 1 do
				for dd = -1, 1 do
					local ju, jd = iu + du, id + dd
					if (du ~= 0 or dd ~= 0) and ju >= 1 and ju <= nu and jd >= 1 and jd <= nd then
						local j = cellOf(ju, jd)
						-- (a diagonal step only where both squares beside it are free: no corner is cut)
						if free[j] and (du == 0 or dd == 0 or (free[cellOf(ju, id)] and free[cellOf(iu, jd)])) then
							local y = x + step * (if du ~= 0 and dd ~= 0 then math.sqrt(2) else 1)
							if y < dist[j] then dist[j] = y push(y, j) end
						end
					end
				end
			end
		end
	end
	local floorS, gridS = way / 1.0824 / WALK.speed, way / WALK.speed
	ok(way < math.huge and P.MinRun <= floorS and P.MinRun >= 0.7 * gridS,
		string.format("%s: MinRun %g s against the shortest way on foot from the lobby to the server's reach of the item: %.2f studs on the grid = %.2f s at %g studs/s (at least %.2f s): want %.2f .. %.2f", P.id, P.MinRun, way, gridS, WALK.speed, floorS, 0.7 * gridS, floorS))
	lines[#lines + 1] = string.format("  MinRun %g s: the shortest way on foot from the lobby line to the server's reach of the item is %.2f studs on the grid (ends at u %.2f d %.2f): %.2f s at %g studs/s, never under %.2f s (the grid's way / 1.0824); MinRun is %.0f %% of it",
		P.MinRun, way, wayU, wayD, gridS, WALK.speed, floorS, P.MinRun / gridS * 100)

	-- THE ALARM LAMP: its light has no shadows, so it must end inside every outer wall face (level)
	if type(BH.lamp) == "function" then
		local lu, ly, ld, lr = BH.lamp(P)
		local room = math.min(lu + plan.outer.u, plan.outer.u - lu, ld - plan.outer.d0, plan.outer.d1 - ld)
		ok(P.Lamp ~= nil and lr <= room and ly > 0 and ly < plan.room.top, string.format("%s: the alarm lamp (u %g, y %g, d %g, range %g) reaches %.2f past an outer wall face, or hangs outside the room", P.id, lu, ly, ld, lr, lr - room))
		lines[#lines + 1] = string.format("  ALARM LAMP: at u %g, %g over the floor, d %g, range %g: the nearest outer wall face is %.2f away (%.2f to spare; a bank's: its hall's middle, 9 up, range %g); it reaches %.1f over the ceiling (through the roof slab: the roof's own top)",
			lu, ly, ld, lr, room, room - lr, BH.Alarm.Lamp.Range, ly + lr - plan.room.top)
	else
		ok(false, P.id .. ": this BankHeist has no lamp()")
	end

	if real then
		-- the quest row and the pay: the place's own row with its kind's numbers (USERS: the user's)
		local RU = BH.rules(P)
		ok(RU.Escape == USER.escape and RU.Reward == USER.reward and RU.Cooldown == USER.cooldown and BH.Escape == 300 and BH.Reward == 25000 and BH.Cooldown == 1800,
			string.format("%s: a store's rules drifted from the user's %s / %s / %s: %s / %s / %s (or a bank's from 300 / 25000 / 1800)", P.id, tostring(USER.escape), tostring(USER.reward), tostring(USER.cooldown), tostring(RU.Escape), tostring(RU.Reward), tostring(RU.Cooldown)))
		local id = P.mission
		local m = Config.Missions[id]
		ok(m and m.kind == "escape" and m.escape == USER.escape and m.reward == USER.reward and m.cooldown == USER.cooldown and m.direct and m.fullRepeat and m.giver == nil, tostring(id) .. " row")
		ok(m and m.title == USER.title, tostring(id) .. " title " .. tostring(m and m.title) .. ", expected " .. tostring(USER.title))
		ok(table.find(Config.Order, id) == nil, tostring(id) .. " in Order")
		ok(Rules.payout(USER.reward, 0, id) == USER.reward and Rules.payout(USER.reward, 7, id) == USER.reward, "every clear pays " .. tostring(USER.reward))
		local now = 2000000000
		ok(Rules.canStart(id, {}, {}, now) == true, id .. ": never cleared")
		ok(Rules.canStart(id, { [id] = 1 }, { [id] = now - (USER.cooldown - 1) }, now) == false, id .. ": " .. (USER.cooldown - 1) .. " s: cooldown")
		ok(Rules.canStart(id, { [id] = 1 }, { [id] = now - USER.cooldown }, now) == true, id .. ": " .. USER.cooldown .. " s: ready")
		ok(Rules.canStart("bankjob", { [id] = 1 }, { [id] = now - 10 }, now) == true and Rules.canStart(id, { bankjob = 1 }, { bankjob = now - 10 }, now) == true, id .. ": its clock and Downtown's bank's are not each its own")
		local all = {} for _, oid in Config.Order do all[oid] = 1 end
		ok(Rules.arcsDone(all) == true, "arcs complete without the store's quest")
		ok(P.mission == "bankjob_" .. P.id and P.readyAttr == "BankReadyAt_" .. P.id, P.id .. ": quest id / attribute " .. tostring(P.mission) .. " / " .. tostring(P.readyAttr))
		lines[#lines + 1] = string.format("  QUEST %s: \"%s\", escape %s s, $%s every clear, every %s s; attribute %s", tostring(id), tostring(m and m.title), tostring(m and m.escape), tostring(m and m.reward), tostring(m and m.cooldown), tostring(P.readyAttr))
	end

	-- ITS BUILDING (the place's, or the builder's preview): the plan measured in it
	if O then
		local originPart = P.root or workspace
		for _, name in P.path do
			originPart = originPart and originPart:FindFirstChild(name)
		end
		local store = originPart and originPart.Parent and originPart.Parent.Parent
		ok(BH.inside(P, O, O * Vector3.new((plan.door.u0 + plan.door.u1) / 2, 3, -3.5)) and BH.inside(P, O, O * Vector3.new(P.Start.u, 3, -P.Start.d)) and BH.inside(P, O, O * Vector3.new(D.u, 3, -D.d))
			and not BH.inside(P, O, O * Vector3.new((plan.door.u0 + plan.door.u1) / 2, 3, -1)), P.id .. ": the doorway, the entrance and the cage inside its Bounds, the apron outside")
		local function boxOf(part) -- extents of a part in the store's frame: u0, u1, d0, d1, top over the floor
			local u0, u1, d0, d1, top = math.huge, -math.huge, math.huge, -math.huge, -math.huge
			for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
				local uu, y, d = BH.toLocal(O, part.CFrame * Vector3.new(sx * part.Size.X / 2, sy * part.Size.Y / 2, sz * part.Size.Z / 2))
				u0, u1, d0, d1, top = math.min(u0, uu), math.max(u1, uu), math.min(d0, d), math.max(d1, d), math.max(top, y)
			end end end
			return u0, u1, d0, d1, top
		end
		local off, seen = {}, 0
		local function want(name, u0, u1, d0, d1, top, solid)
			local part = store and store:FindFirstChild(name, true)
			if not part or not part:IsA("BasePart") then
				off[#off + 1] = name .. " is missing"
				return
			end
			seen += 1
			local a0, a1, b0, b1, t = boxOf(part)
			local same = (u0 == nil or math.abs(a0 - u0) < 0.01) and (u1 == nil or math.abs(a1 - u1) < 0.01) and (d0 == nil or math.abs(b0 - d0) < 0.01) and (d1 == nil or math.abs(b1 - d1) < 0.01) and (top == nil or math.abs(t - top) < 0.01)
			if not same or (solid and not part.CanCollide) then
				off[#off + 1] = string.format("%s u %.2f .. %.2f d %.2f .. %.2f top %.2f%s", name, a0, a1, b0, b1, t, if solid and not part.CanCollide then " (does not collide)" else "")
			end
		end
		local T = plan.room.top
		want("WallA", nil, plan.walls[1].face, plan.walls[1].d0, nil, T, true)
		want("WallB", plan.walls[4].face, nil, plan.walls[4].d0, nil, T, true)
		want("WallBack", nil, nil, plan.room.d1, plan.outer.d1, T, true)
		want("ShelfWall", plan.solids[1].u0, plan.solids[1].u1, plan.solids[1].d0, plan.solids[1].d1, T, true)
		want("CounterTop", plan.solids[2].u0, plan.solids[2].u1, plan.solids[2].d0, plan.solids[2].d1, plan.solids[2].top, true)
		want("CageGlass", plan.solids[3].u0, plan.solids[3].u1, plan.solids[3].d0, plan.solids[3].d1, T, true)
		want("Safe", plan.solids[4].u0, plan.solids[4].u1, plan.solids[4].d0, plan.solids[4].d1, plan.solids[4].top, true)
		want("BackShelf", plan.solids[5].u0, plan.solids[5].u1, plan.solids[5].d0, plan.solids[5].d1, plan.solids[5].top, true)
		want("Floor", plan.room.u0, plan.room.u1, plan.room.d0, plan.room.d1, 0, true)
		want("Roof", nil, nil, plan.room.d0, nil, nil, true)
		ok(#off == 0 and seen == 10, P.id .. ": its building is not the plan's (STOREPLAN): " .. table.concat(off, "; "))
		local roof = store and store:FindFirstChild("Roof", true)
		if roof then
			local _, y = BH.toLocal(O, roof.Position - Vector3.new(0, roof.Size.Y / 2, 0))
			ok(math.abs(y - P.PostTop) < 0.01, string.format("%s: the ceiling is %.2f over the floor, PostTop %g", P.id, y, P.PostTop))
		end
		-- the front door's leaf (a SwingDoor: it swings both ways about its hinge) never comes within 0.5 of a beam or a housing
		local door = store and store:FindFirstChild("Doors") and store.Doors:FindFirstChild("FrontDoor")
		ok(door ~= nil and door:IsA("Model"), P.id .. ": no Doors.FrontDoor")
		if door and door:IsA("Model") then
			local pv = door:GetPivot()
			local reach = 0
			for _, p in door:GetDescendants() do
				if p:IsA("BasePart") then
					for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do
						local c = pv:PointToObjectSpace(p.CFrame * Vector3.new(sx * p.Size.X / 2, 0, sz * p.Size.Z / 2))
						reach = math.max(reach, math.sqrt(c.X * c.X + c.Z * c.Z))
					end end
				end
			end
			local hu, _, hd = BH.toLocal(O, pv.Position)
			local first = math.huge
			for _, l in P.Lasers do first = math.min(first, loOf(l)) end
			local gap = first - BH.Emitter.across * math.sqrt(2) / 2 - (hd + reach)
			ok(gap >= 0.5 and math.abs(hu - plan.door.u0) < 0.01 and math.abs(hd - plan.door.d) < 0.3, string.format("%s: the front door's leaf (hinge u %.2f d %.2f, reach %.2f) comes within %.2f of a beam's housing", P.id, hu, hd, reach, gap))
			lines[#lines + 1] = string.format("  ITS BUILDING (%s): %d parts of the plan measured, %d off; the front door's hinge u %.2f d %.2f, the leaf reaches d %.2f at the most: %.2f short of the first beam's housing (d %s)",
				if P.root then "the builder's preview" else "the place", seen, #off, hu, hd, hd + reach, gap, tostring(first))
		end
	end
end

-- THE WALKER on a store (its own route; no comparison with the banks)
local function checkStoreWalker(P)
	local plan = PLANS[P.id]
	local W = WALK
	local w = walkerOf(P)
	ok(#w.problems == 0, "v9 walker, " .. P.id .. ": " .. table.concat(w.problems, "; "))
	for _, c in w.crossings do
		if c.G then
			local names = {}
			for k, l in c.lasers do names[k] = string.format("%d %s d %s", c.ids[k], l.kind, dText(l)) end
			lines[#lines + 1] = string.format("    aisle %d  %-28s stands at d %.2f, clear at %.2f; way-through %s%s, open %.0f %% of %s%s", c.lane, table.concat(names, " + "),
				(if w.dir[c.lane] > 0 then c.a else c.b), (if w.dir[c.lane] > 0 then c.b else c.a), if c.longest == math.huge then "always" else secs(c.longest) .. " s at the longest",
				if c.shortest ~= c.longest then " (" .. secs(c.shortest) .. " at the shortest)" else "", c.open * 100,
				if c.cycle > W.grid then string.format("its %.1f s", c.cycle) else "the time", if c.low then ", jumped" else "")
		end
	end
	ok(w.mean ~= nil and w.stuck == 0, string.format("v9 walker, %s: %s of %d walks never arrive", P.id, tostring(w.stuck), W.starts))
	ok(w.mean ~= nil and w.replays > 0 and w.replayHits == 0, string.format("v9 walker, %s: touched at %s of %s samples of %s walks replayed against all the lasers", P.id, tostring(w.replayHits), tostring(w.replaySamples), tostring(w.replays)))
	ok(w.mean ~= nil and w.mean >= plan.time[1] and w.mean <= plan.time[2], string.format("v9 walker, %s: %s s on average from the lobby line to the item (the plan: %g .. %g s)", P.id, if w.mean then string.format("%.2f", w.mean) else "no time", plan.time[1], plan.time[2]))
	ok(w.min ~= nil and P.MinRun < w.min, string.format("v9 walker, %s: MinRun %g s is not under the walker's least time %s", P.id, P.MinRun, tostring(w.min)))
	if w.mean then
		lines[#lines + 1] = string.format("  WALKER %s: lobby line -> item %.2f s on average (%.2f .. %.2f over %d starts; %.2f s of it walking), waiting %.2f s on average (%.2f at most); tightest way-through offered %s s (%s), taken %s s; %d points between the crossings out of every reach; %d walks replayed against all lasers: %d samples, %d touched  (%.3f s CPU)",
			P.id, w.mean, w.min, w.max, w.arrived, w.walking, w.waitMean, w.waitMax, secs(w.offered), w.offeredWhat, secs(w.taken), w.points, w.replays, w.replaySamples, w.replayHits, w.cpu)
	end
end

-- (v10) A STORE ON ITS OWN FLOOR: its floors (tools/store_floor_check.lua) and the quest row; its walker against the
-- Mini Mart's (downtown1)
local function checkStore10(P)
	local plan = PLANS[P.id]
	local USER = USERS[P.kind] or {}
	FLOORCHECK10(BH, P, plan.v10, FLOORS10.shell, { ok = ok, line = function(t) lines[#lines + 1] = t end, WALK = WALK })
	local RU = BH.rules(P)
	ok(RU.Escape == USER.escape and RU.Reward == USER.reward and RU.Cooldown == USER.cooldown, P.id .. ": a store's rules drifted from the user's")
	local id = P.mission
	local m = Config.Missions[id]
	ok(m and m.kind == "escape" and m.escape == USER.escape and m.reward == USER.reward and m.cooldown == USER.cooldown and m.direct and m.fullRepeat and m.giver == nil and m.title == USER.title, tostring(id) .. " row")
	ok(table.find(Config.Order, id) == nil and P.mission == "bankjob_" .. P.id and P.readyAttr == "BankReadyAt_" .. P.id, tostring(id) .. ": in Order, or its quest id / attribute are not its own")
	lines[#lines + 1] = string.format("  QUEST %s: \"%s\", escape %s s, $%s every clear, every %s s; attribute %s", tostring(id), tostring(m and m.title), tostring(m and m.escape), tostring(m and m.reward), tostring(m and m.cooldown), tostring(P.readyAttr))
end
local function checkStore10Walker(P)
	local W = WALK
	local w = walkerOf(P)
	local mm = BH.place("downtown1")
	local d = if mm then walkerOf(mm) else { problems = {} }
	ok(#w.problems == 0, "v10 walker, " .. P.id .. ": " .. table.concat(w.problems, "; "))
	ok(w.mean ~= nil and w.stuck == 0, string.format("v10 walker, %s: %s of %d walks never arrive", P.id, tostring(w.stuck), W.starts))
	ok(w.mean ~= nil and w.replays > 0 and w.replayHits == 0, string.format("v10 walker, %s: touched at %s of %s samples of %s walks replayed against all the lasers", P.id, tostring(w.replayHits), tostring(w.replaySamples), tostring(w.replays)))
	ok(w.min ~= nil and P.MinRun < w.min, string.format("v10 walker, %s: MinRun %g s is not under the walker's least time %s", P.id, P.MinRun, tostring(w.min)))
	local okBoth = w.mean ~= nil and d.mean ~= nil
	ok(okBoth and math.abs(w.mean - d.mean) <= W.within * d.mean, if okBoth then string.format("v10 walker: %s takes %.2f s, the Mini Mart %.2f: %+.1f %% (want within %g %%)", P.id, w.mean, d.mean, (w.mean / d.mean - 1) * 100, W.within * 100) else "v10 walker: no time for " .. P.id .. " or the Mini Mart")
	ok(okBoth and w.offered >= d.offered - 1e-6 and w.taken >= d.taken - 1e-6, if okBoth then string.format("v10 walker: %s's tightest way-through %s / %s, tighter than the Mini Mart's %s / %s", P.id, secs(w.offered), secs(w.taken), secs(d.offered), secs(d.taken)) else "v10 walker: no way-through to compare")
	if w.mean then
		lines[#lines + 1] = string.format("  WALKER %s: lobby line -> item %.2f s on average (%.2f .. %.2f; %.2f s walking), waiting %.2f s (%.2f at most); tightest way-through offered %s s (%s), taken %s s; against the Mini Mart's %.2f s: %+.1f %%",
			P.id, w.mean, w.min, w.max, w.walking, w.waitMean, w.waitMax, secs(w.offered), w.offeredWhat, secs(w.taken), d.mean or 0 / 0, ((w.mean / (d.mean or w.mean)) - 1) * 100)
	end
end

local ran = 0
for _, P in (if PART == "courses" then {} else BH.Places) do -- (v9: "courses" = the STORE COURSES section alone)
	if ONLY == nil or P.id == ONLY then
		if ran > 0 then task.wait() end -- (v8b: a breath between places)
		ran += 1
		lines[#lines + 1] = string.format("PLACE %s (%s, quest %s, attribute %s)", P.id, P.kind, tostring(P.mission), tostring(P.readyAttr))
		if PLANS[P.id] and PLANS[P.id].v10 then
			-- (v10) a store on its own floor: its two sections, counted apart
			if PART ~= "walker" then
				local n0, f0 = n, #fails
				checkStore10(P)
				lines[#lines + 1] = string.format("PLACE %s (floor %s): checks %d, fails %d", P.id, tostring(P.floor), n - n0, #fails - f0)
			end
			if PART ~= "floors" then
				if PART ~= "walker" then task.wait() end
				local n1, f1 = n, #fails
				checkStore10Walker(P)
				lines[#lines + 1] = string.format("PLACE %s, v10 walker (against the Mini Mart): checks %d, fails %d", P.id, n - n1, #fails - f1)
			end
		elseif PLANS[P.id] and PLANS[P.id].store then
			-- (v9) a store: its own two sections (the header's v9 part), counted apart as a bank's are
			if PART ~= "walker" then
				local n0, f0 = n, #fails
				checkStore(P, true)
				lines[#lines + 1] = string.format("PLACE %s: checks %d, fails %d", P.id, n - n0, #fails - f0)
			else
				lines[#lines + 1] = string.format("PLACE %s: its first section was not run (_G.GB_HEIST_PART = \"walker\")", P.id)
			end
			if PART ~= "floors" then
				if PART ~= "walker" then task.wait() end
				local n1, f1 = n, #fails
				checkStoreWalker(P)
				lines[#lines + 1] = string.format("PLACE %s, v9 walker (the same walker on the store's own route): checks %d, fails %d", P.id, n - n1, #fails - f1)
			else
				lines[#lines + 1] = string.format("PLACE %s: its walker section was not run (_G.GB_HEIST_PART = \"floors\")", P.id)
			end
		elseif PART ~= "walker" then
			local n0, f0 = n, #fails
			checkPlace(P)
			lines[#lines + 1] = string.format("PLACE %s: checks %d, fails %d", P.id, n - n0, #fails - f0)
		else
			lines[#lines + 1] = string.format("PLACE %s: its first section was not run (_G.GB_HEIST_PART = \"walker\")", P.id)
		end
		-- (v8c) the second section, counted apart
		if PLANS[P.id] and (PLANS[P.id].store or PLANS[P.id].v10) then
			-- (v9: a store's two sections ran above; v10: a store on its own floor too)
		elseif PART ~= "floors" then
			if PART ~= "walker" then task.wait() end
			local n1, f1 = n, #fails
			checkV8c(P)
			lines[#lines + 1] = string.format("PLACE %s, v8c (its course kept or its own, the housings' walls, the walker): checks %d, fails %d", P.id, n - n1, #fails - f1)
		else
			lines[#lines + 1] = string.format("PLACE %s: its v8c section was not run (_G.GB_HEIST_PART = \"floors\")", P.id)
		end
	else
		lines[#lines + 1] = string.format("PLACE %s: not run (_G.GB_HEIST_ONLY = \"%s\")", P.id, tostring(ONLY))
	end
end
if ONLY ~= nil and ran == 0 and PART ~= "courses" then
	ok(false, "_G.GB_HEIST_ONLY = \"" .. tostring(ONLY) .. "\": BankHeist.Places has no such place")
end
-- (v8c) THE WALKER'S TABLE: every place of the list, whichever was checked above (a walk needs no building)
if PART ~= "floors" and PART ~= "courses" then
	local W = WALK
	lines[#lines + 1] = string.format("THE WALKER'S TABLE (lobby door -> within reach of the item; %d starts %.2f s apart; %g studs/s, jumps a bar that never rises over %g, sets off with %.1f s of way-through ahead, never side-steps)",
		W.starts, W.every, W.speed, W.low, W.need)
	lines[#lines + 1] = "  place     lasers beams  time s: mean (least .. most)  walking  waiting s: mean (most)  tightest way-through s: offered / taken (where)          against Downtown's time"
	local dt = BH.place("downtown")
	local d = if dt then walkerOf(dt) else { problems = {} }
	for _, P in BH.Places do
		local w = walkerOf(P)
		if w.mean then
			lines[#lines + 1] = string.format("  %-9s %5d %5d      %6.2f (%5.2f .. %5.2f)      %5.2f       %5.2f (%5.2f)          %s / %s (%s)   %s", P.id, #P.Lasers, slots(P), w.mean, w.min, w.max, w.walking, w.waitMean, w.waitMax,
				secs(w.offered), secs(w.taken), w.offeredWhat, if P.id == "downtown" or not d.mean or (PLANS[P.id] and (PLANS[P.id].store or PLANS[P.id].v10)) then "-" else string.format("%+.1f %%", (w.mean / d.mean - 1) * 100))
		else
			lines[#lines + 1] = string.format("  %-9s the walker could not walk it: %s", P.id, table.concat(w.problems, "; "))
		end
	end
end
-----------------------------------------------------------------------------------------------------------------------
-- 1d. v9, STORE COURSES: the courses of BankHeist.Store.Courses no place uses yet (the styles kept as data), each on a
-- pretend store of this check's own (a frame part parented nowhere; never in the place or the game), with the same
-- laser floors and the walker; and BankHeist.add / lamp / MinRun by kind. In a whole run, or alone with
-- _G.GB_HEIST_PART = "courses".
-----------------------------------------------------------------------------------------------------------------------
if (PART == "courses" or (PART == nil and ONLY == nil)) and not _G.GB_HEIST_NO_PRETEND then
	local n0, f0 = n, #fails
	local holder = Instance.new("Folder") -- (unparented: the pretend frames)
	local okRun, err = pcall(function()
		local K = BH.Store
		ok(type(K) == "table" and type(K.Courses) == "table" and type(BH.lamp) == "function", "store courses: this BankHeist has no Store kit / lamp()")
		if type(K) ~= "table" then return end
		-- by kind: every bank is what it was (MinRun = the one number, no Lamp of its own: its hall's middle, 9 up, range 44)
		local banks, banksOff = 0, {}
		for _, P in BH.Places do
			if P.kind == "bank" then
				banks += 1
				local lu, ly, ld, lr = BH.lamp(P)
				if P.MinRun ~= BH.MinRun or P.MinRun ~= 4 or P.Lamp ~= nil or P.course ~= nil or lu ~= (P.Hall.u0 + P.Hall.u1) / 2 or ly ~= 9 or ld ~= (P.Hall.d0 + P.Hall.d1) / 2 or lr ~= BH.Alarm.Lamp.Range or lr ~= 44 then
					banksOff[#banksOff + 1] = P.id
				end
			end
		end
		ok(banks >= 3 and #banksOff == 0, "store courses: a bank's MinRun is not 4 or its alarm lamp is not its hall's middle, 9 up, range 44: " .. table.concat(banksOff, ", "))
		local used = {}
		for _, P in BH.Places do
			if P.course then used[P.course] = P.id end
		end
		local names = {}
		for name in K.Courses do names[#names + 1] = name end
		table.sort(names)
		local items = {}
		for i, name in names do
			local course = K.Courses[name]
			items[#items + 1] = name .. " = " .. tostring(course.item)
			if used[name] then
				lines[#lines + 1] = string.format("COURSE %s (item %s): the place %s has it (its own sections)", name, tostring(course.item), used[name])
			else
				local part = Instance.new("Part")
				part.Name = "Course_" .. name
				part.Anchored = true
				part.CFrame = CFrame.new(40000 + 400 * i, 1.1, 0) * CFrame.Angles(0, math.pi / 2 * i, 0)
				part.Parent = holder
				local T = BH.add({ id = "course_" .. name, kind = "store", name = "COURSE " .. name, root = holder, path = { part.Name }, mark = part.Position, course = name })
				ok(T ~= nil and T.Lasers == course.Lasers and T.item.kind == course.item and T.Hall == K.Hall and T.Lanes == K.Lanes and T.Bounds == K.Bounds and T.Start == K.Start
					and T.Diamond == K.Diamond and T.PostTop == K.PostTop and T.MinRun == K.MinRun and T.Lamp == K.Lamp and T.clerk == false and T.mission == "bankjob_course_" .. name,
					"store courses: a row with course \"" .. name .. "\" was not filled in from the store kit")
				if T then
					PLANS[T.id] = STOREPLAN
					lines[#lines + 1] = string.format("COURSE %s (item %s; on a pretend store): %d lasers (%d beams, so %d housing parts)", name, tostring(course.item), #T.Lasers, slots(T), slots(T) * 4)
					storeLasers(T, STOREPLAN)
					task.wait()
					checkStoreWalker(T)
				end
			end
		end
		-- a course that is not there: refused (it warns once in the Output, by design); a store with no course: the
		-- shared (bank) tables, as before v9
		local count = #BH.Places
		local stray = Instance.new("Part")
		stray.Name = "Stray"
		stray.Parent = holder
		ok(BH.add({ id = "course_none", kind = "store", name = "X", root = holder, path = { "Stray" }, course = "nosuchcourse" }) == nil and #BH.Places == count and BH.place("course_none") == nil,
			"store courses: a row naming a course that is not there was not refused")
		local plain = BH.add({ id = "course_plain", kind = "store", name = "X", root = holder, path = { "Stray" } })
		ok(plain ~= nil and plain.Hall == BH.Hall and plain.Lasers == BH.Lasers and plain.Diamond == BH.Diamond and plain.MinRun == BH.MinRun and plain.Lamp == nil and plain.item.kind == "diamond",
			"store courses: a store row with no course is not on the shared tables (as before v9)")
		lines[#lines + 1] = "  the courses and their items: " .. table.concat(items, ", ")
	end)
	ok(okRun, "store courses: the part stopped on an error: " .. tostring(err))
	holder:Destroy()
	lines[#lines + 1] = string.format("STORE COURSES (the store kit's courses not built yet; add / lamp / MinRun by kind): checks %d, fails %d", n - n0, #fails - f0)
end
tmp:Destroy()

-----------------------------------------------------------------------------------------------------------------------
-- 2. PRETEND PLACES (this check's own, on a second clone; nothing of it is in the place or the game)
-----------------------------------------------------------------------------------------------------------------------
if not _G.GB_HEIST_NO_PRETEND and PART ~= "courses" then
	local n0, f0 = n, #fails
	local tmp2 = sharedClone(false)
	local B2 = require(tmp2.BankHeist)
	local holder = Instance.new("Folder") -- (unparented: the pretend frames)
	local okRun, err = pcall(function()
		ok(type(B2.add) == "function" and type(B2.Places) == "table", "pretend: this BankHeist (the clone's) has no add / Places")
		local D = B2.place()
		local OD = B2.origin()
		ok(D ~= nil and D.id == "downtown" and D.mission == "bankjob" and D.readyAttr == "BankReadyAt" and D.kind == "bank" and D.clerk == true and D.item.kind == "diamond",
			"pretend: Downtown's row is not id downtown / bankjob / BankReadyAt / bank / clerk / diamond")
		ok(B2.MissionId == "bankjob" and B2.Reward == 25000 and B2.Cooldown == 1800 and B2.Escape == 300 and B2.Chase == B2.Rules.bank.Chase,
			"pretend: the Downtown names (MissionId, Reward, Cooldown, Escape, Chase) are not the bank's")
		ok(D.Lasers == B2.Lasers and D.Lanes == B2.Lanes and D.Hall == B2.Hall and D.Bounds == B2.Bounds and D.Start == B2.Start and D.Diamond == B2.Diamond and D.PostTop == B2.PostTop,
			"pretend: Downtown's course is not the shared tables")
		ok(OD ~= nil, "pretend: Downtown's frame part is missing")
		if not OD then return end
		-- "test": a bank 500 studs east of Downtown's frame, turned 90 degrees, its own lasers and PostTop
		local part = Instance.new("Part")
		part.Name = "Origin"
		part.Anchored = true
		part.CFrame = OD * CFrame.new(500, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
		part.Parent = holder
		local before = #B2.Places
		local T = B2.add({ id = "test", kind = "bank", name = "TEST BANK", root = holder, path = { "Origin" }, mark = part.Position, PostTop = 10,
			Lasers = { { kind = "bar", lane = 1, d = 58, y = 1.2 }, { kind = "post", lane = 2, d = 40, period = 2, phase = 0 } } })
		ok(T ~= nil and #B2.Places == before + 1 and B2.Places[#B2.Places] == T, "pretend: add did not put the row at the end of the list")
		if not T then return end
		ok(T.mission == "bankjob_test" and T.readyAttr == "BankReadyAt_test", "pretend: test's quest / attribute are " .. tostring(T.mission) .. " / " .. tostring(T.readyAttr))
		ok(T.item.kind == "diamond" and T.clerk == false, "pretend: test's item / clerk not filled in (diamond, no clerk)")
		ok(T.Lanes == B2.Lanes and T.Hall == B2.Hall and T.Bounds == B2.Bounds and T.Start == B2.Start and T.Diamond == B2.Diamond, "pretend: what test left out is not the shared table")
		ok(T.Lasers ~= B2.Lasers and #T.Lasers == 2 and T.PostTop == 10 and D.PostTop == B2.PostTop, "pretend: test's own Lasers / PostTop were replaced, or Downtown's changed")
		ok(type(T.reach) == "number" and T.reach > 76 and T.reach < 90, "pretend: reach " .. tostring(T.reach) .. " (the far corner of Bounds is 81.0 from the frame part)")
		-- "shop": a store (no store exists in the game yet), 900 studs east
		local part2 = Instance.new("Part")
		part2.Name = "ShopOrigin"
		part2.Anchored = true
		part2.CFrame = OD * CFrame.new(900, 0, 0)
		part2.Parent = holder
		local S = B2.add({ id = "shop", kind = "store", name = "TEST STORE", root = holder, path = { "ShopOrigin" }, mark = part2.Position })
		ok(S ~= nil and S.mission == "bankjob_shop" and S.readyAttr == "BankReadyAt_shop" and B2.rules(S) == B2.Rules.store and B2.rules(T) == B2.Rules.bank and B2.rules(D) == B2.Rules.bank,
			"pretend: the store's row or the rules by kind")
		-- rows that must be refused (each warns once in the Output, by design): a taken id, a kind with no rules, no path
		local count = #B2.Places
		ok(B2.add({ id = "test", kind = "bank", name = "X", path = { "Origin" }, root = holder }) == nil
			and B2.add({ id = "casino", kind = "casino", name = "X", path = { "Origin" }, root = holder }) == nil
			and B2.add({ id = "nopath", kind = "bank", name = "X" }) == nil
			and B2.add({ id = "thief", kind = "bank", name = "X", mission = "bankjob", path = { "Origin" }, root = holder }) == nil
			and #B2.Places == count and B2.place("casino") == nil and B2.placeOfMission("bankjob") == D,
			"pretend: a bad row (taken id, unknown kind, no path, Downtown's quest id) was not refused")
		-- by id and by quest id
		ok(B2.place("test") == T and B2.place("downtown") == D and B2.place("shop") == S and B2.place("nowhere") == nil, "pretend: place(id)")
		ok(B2.placeOfMission("bankjob_test") == T and B2.placeOfMission("bankjob") == D and B2.placeOfMission("bankjob_shop") == S
			and B2.placeOfMission("losethem") == nil and B2.placeOfMission(nil) == nil and B2.placeOfMission(12) == nil, "pretend: placeOfMission")
		-- the frames
		local OT = B2.origin(T)
		ok(OT == part.CFrame and B2.origin(D) == OD and B2.origin(S) == part2.CFrame, "pretend: origin(place)")
		ok(math.abs((part.Position - OD.Position).Magnitude - 500) < 1e-3 and math.abs(part.CFrame.RightVector:Dot(OD.RightVector)) < 1e-4, "pretend: test's frame is not 500 away, turned 90 degrees")
		local frames = B2.origins({ junk = CFrame.new() })
		ok(frames.downtown == OD and frames.test == OT and frames.shop == part2.CFrame and frames.junk == nil, "pretend: origins()")
		-- by position: inside / placeAt (the server's) and nearest (the clients')
		local function at(o, u, y, d) return B2.toWorld(o, u, y, d) end
		ok(B2.inside(T, OT, at(OT, 0, 3, 9)) and not B2.inside(T, OT, at(OT, 0, 3, 1)) and not B2.inside(T, OT, at(OD, 0, 3, 9)) and not B2.inside(D, OD, at(OT, 0, 3, 9)),
			"pretend: inside(place, frame, pos): test's porch in test only, its steps outside")
		local pA, oA = B2.placeAt(at(OD, 0, 3, 20), frames)
		local pB, oB = B2.placeAt(at(OT, 0, 3, 20), frames)
		local pC = B2.placeAt(at(OD, 250, 3, 20), frames)
		local pD = B2.placeAt(at(OT, 0, 3, 1), frames)
		local pE = B2.placeAt(at(OT, -8, 5.5, 68.5), frames)
		ok(pA == D and oA == OD and pB == T and oB == OT and pC == nil and pD == nil and pE == T, "pretend: placeAt: Downtown's lobby, test's lobby, between them, test's steps, test's podium")
		-- (a point in test's building is NOT in Downtown's local box, and the reverse: turned 90 degrees, 500 away)
		local farCorner = 0
		for _, u in { T.Bounds.u0, T.Bounds.u1 } do for _, y in { T.Bounds.y0, T.Bounds.y1 } do for _, d in { T.Bounds.d0, T.Bounds.d1 } do
			farCorner = math.max(farCorner, (at(OT, u, y, d) - OT.Position).Magnitude)
			ok(B2.placeAt(at(OT, u * 0.999, y * 0.999, if d == T.Bounds.d0 then d + 0.01 else d - 0.01), frames) == T, "pretend: a corner of test's Bounds is not found by placeAt (reach too short?)")
		end end end
		ok(farCorner <= T.reach and T.reach <= farCorner + 1.001, string.format("pretend: reach %.3f against the far corner %.3f", T.reach, farCorner))
		local nA, noA, ndA = B2.nearest(at(OD, 0, 5, 40), B2.Near)
		local nB, noB, ndB = B2.nearest(at(OT, 0, 5, 40), B2.Near)
		local nC = B2.nearest(at(OD, 250, 5, 0), B2.Near)
		-- (v9: among this part's three places only: the list's other places, once built, may be nearer to that point)
		local nD = B2.nearest(at(OD, 260, 5, 0), 1e6, function(p) return p == D or p == T or p == S end)
		local nE = B2.nearest(at(OT, 0, 5, 40), 1e6, function(p) return p.clerk == true end)
		ok(nA == D and noA == OD and math.abs(ndA - (at(OD, 0, 5, 40) - OD.Position).Magnitude) < 1e-6 and nB == T and noB == OT and ndB < B2.Near,
			"pretend: nearest: in Downtown's hall = Downtown, in test's hall = test")
		ok(nC == nil and nD == T and nE == D, "pretend: nearest: 250 from both within Near = none; 260 / 240 with no limit = test; only places with a clerk = Downtown")
		part.Parent = nil -- (its frame part streamed out)
		ok(B2.origin(T) == nil and B2.nearest(at(OT, 0, 5, 40), B2.Near) == nil and B2.origins({}).test == nil and B2.placeAt(at(OT, 0, 3, 20), B2.origins({})) == nil,
			"pretend: with its frame part gone test still has a frame / is found")
		part.Parent = holder
		ok(B2.origin(T) == OT and B2.nearest(at(OT, 0, 5, 40), B2.Near) == T, "pretend: test not found again once its frame part is back")
		-- touched / beams: its own lasers, its PostTop, its frame
		ok(B2.touched(T, 0, -13, 0, 58) and not B2.touched(D, 0, -13, 0, 58), "pretend: test's bar (lane 1, d 58) touches in test only")
		ok(B2.touched(D, 0, -13, 0, 40) and not B2.touched(T, 0, -13, 0, 40), "pretend: Downtown's bar (lane 1, d 40) touches in Downtown only")
		local hitT, hitD = false, false
		for i = 0, 80 do
			hitT = hitT or B2.touched(T, i * 0.05, 0, 0, 40)
			hitD = hitD or B2.touched(D, i * 0.05, 0, 0, 40)
		end
		ok(hitT and not hitD, "pretend: test's post (lane 2, d 40) crosses the lane's middle in test only")
		local bar = B2.beams(T, T.Lasers[1], 0)
		local post = B2.beams(T, T.Lasers[2], 0)
		local postD
		for _, l in D.Lasers do if l.kind == "post" then postD = B2.beams(D, l, 0) break end end
		ok(#bar == 1 and bar[1].a == Vector3.new(T.Lanes[1].u0, 1.2, 58) and bar[1].b == Vector3.new(T.Lanes[1].u1, 1.2, 58) and bar[1].post == false, "pretend: beams(test, its bar)")
		-- (a Vector3 holds single-precision numbers: 14.3 comes back as 14.3000002)
		ok(#post == 1 and post[1].post == true and post[1].b.Y == 10 and postD and math.abs(postD[1].b.Y - B2.PostTop) < 1e-4 and B2.PostTop ~= 10, "pretend: an upright beam's top: test's PostTop 10, Downtown's the shared one")
		local wa, wb = at(OT, bar[1].a.X, bar[1].a.Y, bar[1].a.Z), at(OT, bar[1].b.X, bar[1].b.Y, bar[1].b.Z)
		ok(wa == part.CFrame * Vector3.new(bar[1].a.X, 1.2, -58) and math.abs((wb - wa).Unit:Dot(OD.RightVector)) < 1e-4 and (wa - OD.Position).Magnitude > 400,
			"pretend: test's bar in the world is not in test's frame (across Downtown's lanes, 400+ away)")
		local lu, ly, ld = B2.toLocal(OT, wa)
		ok(math.abs(lu - bar[1].a.X) < 1e-3 and math.abs(ly - 1.2) < 1e-3 and math.abs(ld - 58) < 1e-3, "pretend: toLocal(test's frame) does not give the beam's own numbers back")

		-- the quest rows (Missions.Config required AFTER the pretend places were added, as the game requires it after BankHeist)
		local C2, R2 = require(tmp2.Missions.Config), require(tmp2.Missions.Rules)
		local function same(a, b)
			if type(a) ~= type(b) then return false end
			if type(a) ~= "table" then return a == b end
			for k, v in a do if not same(v, b[k]) then return false end end
			for k in b do if a[k] == nil then return false end end
			return true
		end
		local OLD = { kind = "escape", escape = 300, reward = 25000, cooldown = 1800, direct = true, fullRepeat = true,
			title = "BANK ROB", icon = "m_escape", iconAlt = "m_getaway", chase = { from = 1, to = 3, every = 40, grace = 8 }, convo = {} }
		ok(same(C2.Missions.bankjob, OLD), "pretend: Downtown's quest row is not field for field the row written before v8a")
		local rt, rs = C2.Missions.bankjob_test, C2.Missions.bankjob_shop
		ok(same(rt, OLD) and rt ~= C2.Missions.bankjob, "pretend: bankjob_test is not a bank's row of its own")
		ok(rs ~= nil and same(rs, { kind = "escape", escape = 120, reward = 5000, cooldown = 600, direct = true, fullRepeat = true,
			title = "STORE ROB", icon = "m_escape", iconAlt = "m_getaway", chase = { from = 1, to = 3, every = 40, grace = 8 }, convo = {} }), "pretend: bankjob_shop is not the store's row (120 / 5000 / 600, STORE ROB)")
		ok(table.find(C2.Order, "bankjob_test") == nil and table.find(C2.Order, "bankjob_shop") == nil and rt.giver == nil and rs.giver == nil, "pretend: a pretend place's quest is in Order or has a giver")
		local all = {} for _, oid in C2.Order do all[oid] = 1 end
		ok(R2.arcsDone(all) == true, "pretend: arcs not complete without the places' quests")
		-- against the files before v8a (pre_v8, through the relay): Downtown's row field for field; every other quest too
		local pre = Instance.new("Folder")
		local preBH, preM, preC = Instance.new("ModuleScript"), Instance.new("Folder"), Instance.new("ModuleScript")
		preBH.Name, preM.Name, preC.Name = "BankHeist", "Missions", "Config"
		preBH.Source = disk("backups/2026-11-20-garage-bank/pre_v8/src/Shared/BankHeist.lua")
		preC.Source = disk("backups/2026-11-20-garage-bank/pre_v8/src/Shared/Missions/Config.lua")
		preBH.Parent, preM.Parent, preC.Parent = pre, pre, preM
		local C0 = require(preC)
		ok(same(C0.Missions.bankjob, C2.Missions.bankjob) and same(C0.Missions.bankjob, Config.Missions.bankjob), "pretend: Downtown's quest row differs from pre_v8's")
		-- (printed, not judged: another session may be adding quests to this file meanwhile)
		local other, missing, extra = 0, 0, 0
		for id, row in C0.Missions do
			if C2.Missions[id] == nil then missing += 1 elseif not same(row, C2.Missions[id]) then other += 1 end
		end
		for id in C2.Missions do if C0.Missions[id] == nil and not B2.placeOfMission(id) then extra += 1 end end
		lines[#lines + 1] = string.format("  against pre_v8's Missions.Config: bankjob the same; of the other quests %d differ, %d are gone, %d are new (another session's, if any); Order %s, People %s",
			other, missing, extra, if same(C0.Order, C2.Order) then "the same" else "differs", if same(C0.People, C2.People) then "the same" else "differs")
		pre:Destroy()

		-- each place's own clock (Rules on the clone: profile.missions.done / last are per quest id)
		local now = 2000000000
		local done, last = { bankjob = 1 }, { bankjob = now - 10 } -- Downtown robbed 10 s ago, test never
		ok(R2.canStart("bankjob", done, last, now) == false and R2.canStart("bankjob_test", done, last, now) == true and R2.canStart("bankjob_shop", done, last, now) == true,
			"pretend: Downtown waiting must leave test and the store ready")
		done, last = { bankjob_test = 1 }, { bankjob_test = now - 10 } -- the reverse
		ok(R2.canStart("bankjob", done, last, now) == true and R2.canStart("bankjob_test", done, last, now) == false, "pretend: test waiting must leave Downtown ready")
		done, last = { bankjob = 2, bankjob_test = 1, bankjob_shop = 4 }, { bankjob = now - 1799, bankjob_test = now - 1800, bankjob_shop = now - 599 }
		ok(R2.canStart("bankjob", done, last, now) == false and R2.canStart("bankjob_test", done, last, now) == true and R2.canStart("bankjob_shop", done, last, now) == false,
			"pretend: 1799 s / 1800 s / a store's 599 s")
		ok(R2.cooldownLeft(now - 10, now, "bankjob_test") == 1790 and R2.cooldownLeft(now - 10, now, "bankjob_shop") == 590 and R2.cooldownLeft(now - 600, now, "bankjob_shop") == 0,
			"pretend: cooldownLeft: a bank's 1800, a store's 600")
		ok(R2.payout(25000, 3, "bankjob_test") == 25000 and R2.payout(5000, 9, "bankjob_shop") == 5000 and R2.payout(2000, 1, "losethem") == 500, "pretend: every clear pays in full at a place; other quests' repeats 25 %")
	end)
	ok(okRun, "pretend: the part stopped on an error: " .. tostring(err))
	holder:Destroy()
	tmp2:Destroy()
	lines[#lines + 1] = string.format("PRETEND PLACES (test, shop): checks %d, fails %d", n - n0, #fails - f0)
end
lines[#lines + 1] = string.format("(whole check: %.3f s CPU)", os.clock() - clock0)
return table.concat(lines, "\n") .. "\nchecks " .. n .. ", fails " .. #fails .. "\n" .. table.concat(fails, "\n")
