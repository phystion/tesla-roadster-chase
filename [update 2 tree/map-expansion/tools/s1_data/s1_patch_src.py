# s1_patch_src.py  (contract S1, phase 2, 2026-11-23): THE CHANGED GAME SCRIPTS, MADE FROM TODAY'S src BY EXACT EDITS.
# For each file: read src\<file>, apply the edits below (each `old` must be found exactly ONCE, or this stops), write
# fixes\stage_stores2\src\<file>, and copy the src file as it was to fixes\stage_stores2\pre\src\<file> (the push's
# compare-and-swap base). So a staged file is today's file plus the hunks listed here and nothing else, and running this
# again after another job changed src re-bases the same hunks onto the new text (or stops and says which hunk no longer
# fits). Every hunk carries the mark "STORES 2 2026-11-23".
#   python -I -B s1_patch_src.py            write the staged copies + pre
#   python -I -B s1_patch_src.py check      only say whether every hunk still fits today's src and whether pre == src
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, "..", ".."))
ROOT = os.path.normpath(os.path.join(MX, "..", ".."))
SRC = os.path.join(ROOT, "src")
ST = os.path.join(MX, "fixes", "stage_stores2", "src")
PRE = os.path.join(MX, "fixes", "stage_stores2", "pre", "src")

EDITS = {}


def edit(rel, old, new):
    EDITS.setdefault(rel, []).append((old, new))


# =====================================================================================================================
# Shared/BankHeist.lua
# =====================================================================================================================
BH = "Shared/BankHeist.lua"
edit(BH, '''	Lasers: { kind, lane, ... }, each a thin beam (or three, "blink"):
''', '''	SHOPS (STORES 2, 2026-11-23, contract S1; user, after playing the Downtown store: "as for the store itself, make them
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
''')
edit(BH, '''local BankHeist = {}

-- THE RULES, by kind of place''', '''local BankHeist = {}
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

-- THE RULES, by kind of place''')
edit(BH, '''--     from 1:20 to the end of the 2:00) and the title are this session's. Since v9 the list holds a store
--     (`downtown1`): its quest row `bankjob_downtown1` reads this row.
''', '''--     from 1:20 to the end of the 2:00) and the title are this session's. Since v9 the list holds a store
--     (`downtown1`): its quest row `bankjob_downtown1` reads this row.
--     STORES 2 2026-11-23: FullBonus = what ALL of a shop's N items pay, as a share of Reward (the user: "if you
--     collect up to all the items you get 50% more of whatever we set"); fewer pay the same share each (BankHeist.pay).
''')
edit(BH, '''	store = { Escape = 120, Reward = 5000, Cooldown = 600, Chase = { from = 1, to = 3, every = 40, grace = 8 }, Title = "STORE ROB" },
''', '''	store = { Escape = 120, Reward = 5000, Cooldown = 600, FullBonus = 1.5, Chase = { from = 1, to = 3, every = 40, grace = 8 }, Title = "STORE ROB" },
''')
edit(BH, '''--   course = "<key>"                  (v9, a store) a key of BankHeist.Store.Courses: its Lasers and its item are
''', '''--   shop = "<key>"                    (STORES 2 2026-11-23, every store today) a key of Shared/StoreShops.Shops: a real
--                                     shop (N things on shelves, a guard): no lasers, no podium item; `N` is filled in
--   course = "<key>"                  (v9, a store) a key of BankHeist.Store.Courses: its Lasers and its item are
''')
edit(BH, '''		path = { "Map", "Stores", "downtown1", "Store", "Heist", "Origin" },
		course = "minimart",
''', '''		path = { "Map", "Stores", "downtown1", "Store", "Heist", "Origin" },
		shop = "minimart", -- STORES 2 2026-11-23 (was course = "minimart": the laser course)
''')
for sid, key in (("jackpot1", "pawn"), ("jackpot2", "chips"), ("coral1", "surf"), ("neon1", "fish"), ("neon2", "electronics"), ("summit1", "ski"), ("summit2", "jeweler"), ("cloud1", "aviator")):
    edit(BH, '''path = { "Map", "Stores", "%s", "Store", "Heist", "Origin" }, floor = "%s", course = "%s", mark''' % (sid, key, key),
         '''path = { "Map", "Stores", "%s", "Store", "Heist", "Origin" }, shop = "%s", mark''' % (sid, key))
edit(BH, '''	{ id = "jackpot1", kind = "store", name = "PAWN SHOP",''', '''	-- (STORES 2 2026-11-23: each names its `shop` of Shared/StoreShops; was floor = "<key>", course = "<key>")
	{ id = "jackpot1", kind = "store", name = "PAWN SHOP",''')
edit(BH, '''	elseif row.floor ~= nil and (row.course == nil or BankHeist.Store.Floors[row.floor] == nil) then
		why = "no such floor in BankHeist.Store.Floors (or a floor with no course)"
	end
''', '''	elseif row.floor ~= nil and (row.course == nil or BankHeist.Store.Floors[row.floor] == nil) then
		why = "no such floor in BankHeist.Store.Floors (or a floor with no course)"
	elseif row.shop ~= nil and (row.course ~= nil or (StoreShops ~= nil and StoreShops.Shops[row.shop] == nil)) then -- STORES 2 2026-11-23
		why = "no such shop in Shared/StoreShops (or a shop with a course)"
	end
''')
edit(BH, '''	row.mission = row.mission or ("bankjob_" .. row.id)
	row.readyAttr = row.readyAttr or ("BankReadyAt_" .. row.id)
''', '''	row.mission = row.mission or ("bankjob_" .. row.id)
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
''')
edit(BH, '''-- a place's numbers: BankHeist.Rules of its kind
function BankHeist.rules(place: any): any
	return BankHeist.Rules[place.kind]
end
''', '''-- a place's numbers: BankHeist.Rules of its kind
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
''')

# =====================================================================================================================
# Shared/NetDefs.lua
# =====================================================================================================================
ND = "Shared/NetDefs.lua"
edit(ND, '''		BankDiamond = { rate = 2, args = {} }, -- I am at the bank's diamond: take it (BankHeistService checks: on foot, beside it, the heist ready)
''', '''		BankDiamond = { rate = 2, args = {} }, -- I am at the bank's diamond: take it (BankHeistService checks: on foot, beside it, the heist ready)
		-- STORES 2 2026-11-23 (contract S1): I held the prompt of item n of the shop I stand in: take it (BankHeistService
		-- checks everything: on foot, in that shop, within reach of that item and on its open side, long enough, not twice,
		-- not during its wait, another quest, a race, the tutorial, or while the guard carries me). Nothing else is sent for
		-- the shops: the guard travels as attributes on the shop's frame part, what I hold as my own attributes.
		StoreTake = { rate = 4, args = { "number" } },
''')

# =====================================================================================================================
# Server/Services/MissionService.lua
# =====================================================================================================================
MS = "Server/Services/MissionService.lua"
edit(MS, '''	approach: Vector3?, -- SKYDIVE 2026-11-22: where the quest's ping goes first when no course gives one (the jump runway's end)
}''', '''	approach: Vector3?, -- SKYDIVE 2026-11-22: where the quest's ping goes first when no course gives one (the jump runway's end)
	pay: number?, -- STORES 2 2026-11-23: this run's own pay (a shop's getaway: by the things carried out); nil = the quest's reward
}''')
edit(MS, '''	player:SetAttribute("MissionEnds", a and a.ends or nil)
	player:SetAttribute("MissionTarget", a and a.target or nil)
end
''', '''	player:SetAttribute("MissionEnds", a and a.ends or nil)
	player:SetAttribute("MissionTarget", a and a.target or nil)
	player:SetAttribute("MissionPay", a and a.pay or nil) -- STORES 2 2026-11-23: a run that carries its own pay (UI/MissionChaseBar shows it)
end
''')
edit(MS, '''	local amount, first = Rules.payout(m.reward, n, a.id)
	local seconds = math.floor((os.clock() - a.started) * 10 + 0.5) / 10
''', '''	local amount, first = Rules.payout(m.reward, n, a.id)
	if type(a.pay) == "number" then
		amount = a.pay -- STORES 2 2026-11-23: a shop's getaway pays by the things carried out (startDirect's `pay`)
	end
	local seconds = math.floor((os.clock() - a.started) * 10 + 0.5) / 10
''')
edit(MS, '''local function start(player: Player, st: State, id: string): boolean
	local a, why = makeActive(id)
	if not a then
		Net.fire(player, "Mission", "fail", { id = id, reason = why or "missing" })
		return false
	end
''', '''local function start(player: Player, st: State, id: string, pay: number?): boolean -- (STORES 2 2026-11-23: + pay)
	local a, why = makeActive(id)
	if not a then
		Net.fire(player, "Mission", "fail", { id = id, reason = why or "missing" })
		return false
	end
	if type(pay) == "number" and pay == pay and pay >= 0 and pay < math.huge then
		a.pay = math.floor(pay) -- STORES 2 2026-11-23: only startDirect hands one in (a server call: no remote reaches it)
	end
''')
edit(MS, '''-- that one ends without a fine as this quest's chase starts (chaseStep). (ok, why?)
function MissionService.startDirect(player: Player, id: string): (boolean, string?)
''', '''-- that one ends without a fine as this quest's chase starts (chaseStep). (ok, why?)
-- STORES 2 2026-11-23: `pay` (optional) = what THIS run pays on its clear in place of the quest's reward (a shop's
-- getaway: BankHeist.pay by the things carried out). Server-side only; left out, everything is as it was.
function MissionService.startDirect(player: Player, id: string, pay: number?): (boolean, string?)
''')
edit(MS, '''	return start(player, stateOf(player), id), nil
end

-- Seconds until a mission can be started again''', '''	return start(player, stateOf(player), id, pay), nil
end

-- Seconds until a mission can be started again''')

# =====================================================================================================================
# Client/UI/MissionChaseBar.lua
# =====================================================================================================================
CB = "Client/UI/MissionChaseBar.lua"
edit(CB, '''	local m = Config.Missions[id]
	if not m then
		return 0
	end
	local MC = lazy("Controllers", "MissionController")
''', '''	local m = Config.Missions[id]
	if not m then
		return 0
	end
	-- STORES 2 2026-11-23: a run that carries its own pay (a shop's getaway: by the things carried out) shows that
	local own = player:GetAttribute("MissionPay")
	if type(own) == "number" and player:GetAttribute("MissionId") == id then
		return own
	end
	local MC = lazy("Controllers", "MissionController")
''')

# =====================================================================================================================
# Client/Controllers/OnFootController.lua
# =====================================================================================================================
OF = "Client/Controllers/OnFootController.lua"
edit(OF, '''		if player:GetAttribute("Skydive") ~= nil then
			a.call, a.despawn, a.enter = false, false, false
		end
''', '''		if player:GetAttribute("Skydive") ~= nil then
			a.call, a.despawn, a.enter = false, false, false
		end
		-- STORES 2 2026-11-23: inside a shop (Controllers/StoreShelfController sets StoreInside on this client) E / X take
		-- things off the shelves: no ENTER or RIDE through the shop's wall into a car parked at its front; nor from the
		-- guard's shoulder on his way out of the door (StoreCarried: the server's, Services/StoreGuardService)
		if player:GetAttribute("StoreInside") ~= nil or player:GetAttribute("StoreCarried") ~= nil then
			a.enter, a.ride = false, nil
		end
''')


# =====================================================================================================================
# Server/Services/BankHeistService.lua
# =====================================================================================================================
BS = "Server/Services/BankHeistService.lua"
edit(BS, '''	API (tests): BankHeistService.debug(player) -> { holding, place (id carried from), lobbyAt, lobbyPlace, readyAt
	(Downtown's), ready (place id -> time) }.
]]
''', '''	API (tests): BankHeistService.debug(player) -> { holding, place (id carried from), lobbyAt, lobbyPlace, readyAt
	(Downtown's), ready (place id -> time) }.

	SHOPS (STORES 2, 2026-11-23, contract S1; user: "Make it so that players caln pick things off shelves up to x amount of
	items ... if you collect up to all the items you get 50% more of whatever we set ... so lets say its 8 items, then its
	1/8th per each item"). A store's row names a `shop` (Shared/StoreShops): N things on its shelves, no walk-up item.
	  * taking one (remote StoreTake(n)): REFUSED unless they are on foot and alive; not over the guard's shoulder, cuffed
	    or being arrested; not in the tutorial or a race; no quest of any kind running (a getaway is one); not holding a
	    bank's item; standing in a shop's building; n one of its items, not taken already; that shop ready for them
	    (MissionService.cooldownLeft of its mission, as a bank); within Take.ServerReach of the item's spot, on its shelf's
	    open side, no shelf between (StoreGuard.canTake); at least Take.GapShare x the hold since their last take AND
	    since the server first saw them within reach of THAT item (sampled every 0.2 s below). Then player attributes
	    StorePlace = the place's id and StoreTaken = a bit per item taken (their own client hides those; each player has
	    their own shelves).
	  * the getaway: out of the shop's building with k things -> MissionService.startDirect(the place's mission,
	    BankHeist.pay(place, k)): the same chase quest as before, paying by the count. Nothing is paid by any remote.
	  * the things are back on their shelves (no wait) when they die, leave the game, or the guard catches them
	    (Services/StoreGuardService calls BankHeistService.returnItems).
	API (the guard): BankHeistService.bagOf(player) -> (place?, count), BankHeistService.returnItems(player) -> count.
	debug(player) also gives bag = { place, mask, count } and refused = why the last StoreTake did nothing.
]]
''')
edit(BS, '''local Net = require(Shared:WaitForChild("Net"))
local BankHeist = require(Shared:WaitForChild("BankHeist"))

local BankHeistService = {}
''', '''local Net = require(Shared:WaitForChild("Net"))
local BankHeist = require(Shared:WaitForChild("BankHeist"))
local StoreShops = require(Shared:WaitForChild("StoreShops")) -- STORES 2 2026-11-23
local StoreGuard = require(Shared:WaitForChild("StoreGuard")) -- STORES 2 2026-11-23

local BankHeistService = {}
''')
edit(BS, '''type Rec = { place: any?, lobbyAt: number?, lobbyPlace: string?, ready: { [string]: number } }
''', '''-- STORES 2 2026-11-23: bag = what they have taken in a shop (nil = nothing): its place, a bit per item, how many, when
-- the last was taken (os.clock); dwell = since when the server has seen them within its reach of each item of the shop
-- `dwellPlace` they have not taken; refused = why their last StoreTake did nothing (tests)
type Bag = { place: any, mask: number, count: number, last: number }
type Rec = { place: any?, lobbyAt: number?, lobbyPlace: string?, ready: { [string]: number }, bag: Bag?, dwell: { [number]: number }, dwellPlace: string?, refused: string? }
''')
edit(BS, '''		r = { place = nil, lobbyAt = nil, lobbyPlace = nil, ready = {} }
''', '''		r = { place = nil, lobbyAt = nil, lobbyPlace = nil, ready = {}, bag = nil, dwell = {}, dwellPlace = nil, refused = nil }
''')
edit(BS, '''	local place, origin = BankHeist.placeAt(root.Position, BankHeist.origins(origins))
	if not place or not origin then
		return -- (in no place's building)
	end
	local D = place.Diamond
''', '''	local place, origin = BankHeist.placeAt(root.Position, BankHeist.origins(origins))
	if not place or not origin then
		return -- (in no place's building)
	end
	if place.shop ~= nil then
		return -- STORES 2 2026-11-23: a shop has no walk-up item (StoreTake, below)
	end
	local D = place.Diamond
''')
edit(BS, '''	setHolding(player, r, place)
end

local acc, slow = 0, 0
''', '''	setHolding(player, r, place)
end

---------------------------------------------------------------------------------------------------------------------
-- STORES 2 2026-11-23 BEGIN (contract S1): THE SHOPS. Everything a shop needs of this service; a bank reads none of it.
---------------------------------------------------------------------------------------------------------------------
local T = StoreShops.Take

-- what they hold (nil = nothing), with the two attributes their client reads
local function setBag(player: Player, r: Rec, bag: Bag?)
	r.bag = bag
	local place: any = if bag then bag.place.id else nil
	local mask: any = if bag then bag.mask else nil
	if player:GetAttribute("StorePlace") ~= place then
		player:SetAttribute("StorePlace", place)
	end
	if player:GetAttribute("StoreTaken") ~= mask then
		player:SetAttribute("StoreTaken", mask)
	end
end

-- remote StoreTake(n): item n of the shop they stand in (the header's list of refusals, in this order)
local function onStoreTake(player: Player, index: number)
	local r = recOf(player)
	r.refused = nil
	local function no(why: string)
		r.refused = why
	end
	if index % 1 ~= 0 then
		return no("index")
	end
	local root = onFoot(player)
	if not root then
		return no("body") -- (dead, or in a seat)
	end
	if player:GetAttribute("StoreCarried") ~= nil or player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil then
		return no("held") -- (over the guard's shoulder, cuffed, or being arrested)
	end
	if player:GetAttribute("TutorialActive") or player:GetAttribute("RaceState") ~= nil then
		return no("busy")
	end
	if player:GetAttribute("MissionId") ~= nil then
		return no("quest") -- (another quest, or a robbery's getaway, is running)
	end
	if r.place then
		return no("carrying") -- (a bank's item in hand)
	end
	local place, origin = BankHeist.placeAt(root.Position, BankHeist.origins(origins))
	if not place or not origin or place.shop == nil then
		return no("outside") -- (in no shop's building)
	end
	local shop = StoreShops.Shops[place.shop]
	local bag = r.bag
	if bag and bag.place ~= place then
		return no("outside")
	end
	if index < 1 or index > shop.N then
		return no("index")
	end
	local bit = bit32.lshift(1, index - 1)
	if bag and bit32.band(bag.mask, bit) ~= 0 then
		return no("taken") -- (twice for one item)
	end
	local MS = svc("MissionService")
	local left = MS and MS.cooldownLeft and MS.cooldownLeft(player, place.mission)
	if left ~= 0 then
		return no("wait") -- (the shop is on its wait for this player, or the profile is not loaded)
	end
	local u, y, d = BankHeist.toLocal(origin, root.Position)
	if not StoreGuard.canTake(shop, index, u, y, d, T.ServerReach) then
		return no("far") -- (out of reach, on the shelf's blind side, or through a shelf)
	end
	local now = os.clock()
	local floor = T.GapShare * StoreShops.hold(shop)
	if bag and now - bag.last < floor then
		return no("fast") -- (sooner after the last take than a hand can)
	end
	local since = if r.dwellPlace == place.id then r.dwell[index] else nil
	if not since or now - since < floor then
		return no("fast") -- (has not stood within reach of it for the hold)
	end
	local have: Bag = bag or { place = place, mask = 0, count = 0, last = now }
	have.mask = bit32.bor(have.mask, bit)
	have.count += 1
	have.last = now
	r.dwell[index] = nil
	setBag(player, r, have)
end

-- one player's shop state, every 0.2 s (from step): the bag lost or carried out, and since when they have stood
-- within the server's reach of each item they could take
local function stepShop(player: Player, r: Rec, root: BasePart?, MS: any)
	local bag = r.bag
	if bag then
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local body = char and char:FindFirstChild("HumanoidRootPart")
		local frame = origins[bag.place.id]
		if not hum or hum.Health <= 0 or not body or not body:IsA("BasePart") or not frame then
			setBag(player, r, nil) -- (died, gone, or the shop left the map: the things are back, no wait)
		elseif player:GetAttribute("StoreCarried") == nil and not BankHeist.inside(bag.place, frame, body.Position) then
			-- out of the shop with something taken: the getaway, paid by the count
			local place, count = bag.place, bag.count
			setBag(player, r, nil)
			if MS and MS.startDirect then
				local ok, started, why = pcall(MS.startDirect, player, place.mission, BankHeist.pay(place, count))
				if not ok then
					warn("[BankHeistService] startDirect", started)
				elseif not started then
					warn("[BankHeistService] getaway refused:", why)
				end
			end
		end
	end
	local at: any, o: CFrame? = nil, nil
	if root then
		at, o = BankHeist.placeAt(root.Position, origins)
	end
	if root and at and o and at.shop ~= nil and (r.bag == nil or r.bag.place == at) then
		local shop = StoreShops.Shops[at.shop]
		if r.dwellPlace ~= at.id then
			r.dwellPlace = at.id
			table.clear(r.dwell)
		end
		local u, y, d = BankHeist.toLocal(o, root.Position)
		local mask = if r.bag then r.bag.mask else 0
		local now = os.clock()
		for i = 1, shop.N do
			if bit32.band(mask, bit32.lshift(1, i - 1)) == 0 and StoreGuard.canTake(shop, i, u, y, d, T.ServerReach) then
				r.dwell[i] = r.dwell[i] or now
			else
				r.dwell[i] = nil
			end
		end
	elseif r.dwellPlace then
		r.dwellPlace = nil
		table.clear(r.dwell)
	end
end

-- (Services/StoreGuardService) what `player` holds of a shop: (its place, how many); nil, 0 = nothing
function BankHeistService.bagOf(player: Player): (any?, number)
	local r = recs[player]
	local bag = r and r.bag
	if bag then
		return bag.place, bag.count
	end
	return nil, 0
end

-- (Services/StoreGuardService: the guard has caught them) every item back on its shelf; how many they were
function BankHeistService.returnItems(player: Player): number
	local r = recs[player]
	local bag = r and r.bag
	if not r or not bag then
		return 0
	end
	local n = bag.count
	setBag(player, r, nil)
	table.clear(r.dwell) -- (they are in his arms: the next take starts its own stand)
	return n
end
-- STORES 2 2026-11-23 END

local acc, slow = 0, 0
''')
edit(BS, '''		-- when each place is ready again for this player (once a second)
''', '''		stepShop(player, r, root, MS) -- STORES 2 2026-11-23
		-- when each place is ready again for this player (once a second)
''')
edit(BS, '''		readyAt = r.ready[BankHeist.place().id],
		ready = table.clone(r.ready),
	}
''', '''		readyAt = r.ready[BankHeist.place().id],
		ready = table.clone(r.ready),
		bag = if r.bag then { place = r.bag.place.id, mask = r.bag.mask, count = r.bag.count } else nil, -- STORES 2 2026-11-23
		refused = r.refused, -- STORES 2 2026-11-23
	}
''')
edit(BS, '''	Net.on("BankDiamond", onDiamond)
''', '''	Net.on("BankDiamond", onDiamond)
	Net.on("StoreTake", onStoreTake) -- STORES 2 2026-11-23
''')


# =====================================================================================================================
# Client/Controllers/BankHeistController.lua
# =====================================================================================================================
BC = "Client/Controllers/BankHeistController.lua"
edit(BC, '''	API (tests): BankHeistController.debug() -> { place (the id drawn, nil = none), ready, holding, beams, shown, emitters (housing parts), lensesLit,
''', '''	STORES 2 (2026-11-23, contract S1; user: "make them like actual stores, no need for lazers"): a store's row is a SHOP
	now (BankHeist.Places `shop`): it has no lasers and no podium item, so this file builds no rod, no housing and the
	item kind `none` for it. What it still draws at a shop: the time left over the till while the shop is on its wait
	(the row's Diamond spot: the engine's old podium), the alarm lamp, the siren and RUN. A SHOP'S ALARM GOES OFF AS I
	LEAVE IT WITH SOMETHING TAKEN (its getaway's start: nobody "holds" a diamond in a shop), not at a take: RUN comes up
	then, the lamp pulses through the getaway, the siren as before. The things on the shelves, the prompts and the
	readout are Controllers/StoreShelfController's (it reuses this file's item drawings: BankHeistController.ITEMS);
	the guard is Controllers/StoreGuardController's. A BANK IS DRAWN EXACTLY AS BEFORE.
	API (tests): BankHeistController.debug() -> { place (the id drawn, nil = none), ready, holding, beams, shown, emitters (housing parts), lensesLit,
''')
edit(BC, '''local ITEMS: { [string]: ItemKind } = {}
''', '''local ITEMS: { [string]: ItemKind } = {}

-- STORES 2 2026-11-23: a shop has no podium item (its things are on its shelves: Controllers/StoreShelfController)
ITEMS.none = {
	build = function(_folder: Instance, _D: any): any
		return {}
	end,
	show = function(_it: any, _on: boolean) end,
	spin = function(_it: any, _at: Vector3, _now: number) end,
}
''')
edit(BC, '''	local holding = player:GetAttribute("BankDiamond") == true
	if holding ~= wasHolding then
		wasHolding = holding
		if holding then
			runStart(clock)
		else
			runHide()
		end
	end
''', '''	local holding = player:GetAttribute("BankDiamond") == true
	-- STORES 2 2026-11-23: a shop's alarm goes off as I leave it with something taken (its getaway's start); a bank's at
	-- the take, as before (`alarmed` is `holding` for everything but a shop's getaway)
	local escaping = BankHeist.placeOfMission(player:GetAttribute("MissionId"))
	local alarmed = holding or (escaping ~= nil and escaping.shop ~= nil)
	if alarmed ~= wasHolding then
		wasHolding = alarmed
		if alarmed then
			runStart(clock)
		else
			runHide()
		end
	end
''')
edit(BC, '''	if alarm then
		if alarm.Enabled ~= holding then
			alarm.Enabled = holding
		end
		if holding then
''', '''	if alarm then
		local lampOn = holding or (robbed == P and P.shop ~= nil) -- STORES 2 2026-11-23: a shop's lamp pulses through its getaway
		if alarm.Enabled ~= lampOn then
			alarm.Enabled = lampOn
		end
		if lampOn then
''')
edit(BC, '''function BankHeistController:Init() end
''', '''-- STORES 2 2026-11-23: the item drawings, for Controllers/StoreShelfController (a shop's things on its shelves are
-- these same drawings, smaller, with no light)
BankHeistController.ITEMS = ITEMS

function BankHeistController:Init() end
''')


def norm(s):
    return s.replace("\r\n", "\n").replace("\r", "\n")


def main(check_only):
    bad = 0
    for rel, edits in EDITS.items():
        p = os.path.join(SRC, rel)
        raw = open(p, "rb").read()
        s = norm(raw.decode("utf-8"))
        out = s
        for (old, new) in edits:
            n = out.count(old)
            if n != 1:
                bad += 1
                print("STOP: %s: a hunk is found %d times (must be once): %r" % (rel, n, old[:90]))
                continue
            out = out.replace(old, new)
        pre_p = os.path.join(PRE, rel)
        if check_only:
            same = os.path.exists(pre_p) and open(pre_p, "rb").read() == raw
            st_p = os.path.join(ST, rel)
            cur = os.path.exists(st_p) and norm(open(st_p, "rb").read().decode("utf-8")) == out
            print("%-44s %d hunks fit; pre %s src; staged %s" % (rel, len(edits), "==" if same else "IS NOT", "== src + hunks" if cur else "IS NOT src + hunks (hand edits on top, or stale)"))
            continue
        for q, data in ((os.path.join(ST, rel), out.encode("utf-8")), (pre_p, raw)):
            os.makedirs(os.path.dirname(q), exist_ok=True)
            open(q, "wb").write(data)
        print("%-44s %d hunks, %d -> %d bytes" % (rel, len(edits), len(raw), len(out.encode("utf-8"))))
    if bad:
        print("NOT DONE: %d hunk(s) do not fit" % bad)
        sys.exit(1)


if __name__ == "__main__":
    main(len(sys.argv) > 1 and sys.argv[1] == "check")
