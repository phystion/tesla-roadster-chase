--!nocheck
-- check/s4b_offline.luau (contract S4b, 2026-11-25; Lune, run by check/s4b_store_checks.py from check/run/): HALO CITY'S THREE
-- PLACES ON THE STAGED SCRIPTS, and the standing fourteen as they were, in S1's stand-in worlds (s1_host: TODAY'S src
-- beside THIS STAGE's src laid over it). What S1's s1_banks_check does not hold already (it holds every standing bank row,
-- every shared table and function, the standing quest rows and a scripted Downtown bank job: run with it):
--   * StoreShops: the nine shops (every field), Room, Take and every Kinds row of today's deep-equal; the new: Kinds robot /
--     gadget / balloon only; robots and balloons: ids halo1 / halo2, N 8, the eight items, three client lamps each (the
--     builder's spots, angles, range 24, brightness x 2.6 at most 3.2, y 16.3); holdFor as today's on every shop
--   * BankClerk: Look and the four standing Looks deep-equal; helix: IntroCast's free lists, the Man Face head, no other
--     bank's hair / shirt / trousers
--   * BankHeist: RoomLamps = the bank builder's own B.lamps (read from backups/2026-11-20-garage-bank/build_garage_bank.lua's
--     text: u, d, angle, range, brightness, cool) at y 14.1 (its ceiling 16.6 - 0.2 - the floor 2.3); the three rows:
--     ids, kinds, names, paths, missions bankjob_halo / bankjob_halo1 / bankjob_halo2, readyAttrs, marks = their frames'
--     doors; halo: clientLamps, item core, clerk helix, 11 lasers on the shared hall; halo1 / halo2: shops robots /
--     balloons; no standing row carries clientLamps
--   * Missions/Config (the real one, the staged BankHeist): the three quest rows by its ROBBERY PLACES loop (a bank's
--     300 / 25,000 / 1,800 BANK ROB; a store's 120 / 5,000 / 600 STORE ROB), 17 robbery rows in all
--   * BankHeistService (the real staged service): A HALO BANK JOB as s1_banks_check walks Downtown's: the lobby, a take too
--     soon (refused), too far (refused), the take (BankDiamond, BankPlace = halo), out of the building -> ONE startDirect
--     of bankjob_halo with no pay of its own; on its wait a take is refused
--   lune run s4b_offline.luau   (from check/run/)
local H = require("./s1_host")
local fs = require("@lune/fs")
local T = H.tally()
local V3, CF = H.Vector3, H.CFrame

local OLD = H.world({ stage = false })
local NEW = H.world({ stage = true })
local A, B = OLD:shared("BankHeist"), NEW:shared("BankHeist")
local SA, SB = OLD:shared("StoreShops"), NEW:shared("StoreShops")

local function same(a: any, b: any, path: string, out: { string }): boolean
	local ta, tb = H.typeof(a), H.typeof(b)
	if ta ~= tb then
		table.insert(out, path .. ": " .. ta .. " against " .. tb)
		return false
	end
	if ta == "table" then
		local ok = true
		for k, v in a do
			if not same(v, b[k], path .. "." .. tostring(k), out) then ok = false end
		end
		for k in b do
			if a[k] == nil then
				table.insert(out, path .. "." .. tostring(k) .. ": only in the staged one")
				ok = false
			end
		end
		return ok
	end
	if ta == "function" then return true end
	if a ~= b then
		table.insert(out, path .. ": " .. tostring(a) .. " against " .. tostring(b))
		return false
	end
	return true
end
local function eq(a, b, what)
	local out = {}
	local ok = same(a, b, what, out)
	T.ok(ok, what .. " as it was" .. (if ok then "" else " (" .. table.concat(out, "; ", 1, math.min(#out, 4)) .. ")"))
end

-- StoreShops
local nine = 0
for key, sa in SA.Shops do
	nine += 1
	eq(sa, SB.Shops[key], "StoreShops.Shops." .. key)
	T.ok(SB.Shops[key].lamps == nil, key .. ": no client lamps (it lays its own, as before)")
	for _, mask in { 0, 1, 5, 255 } do
		T.ok(SA.holdFor(sa, mask) == SB.holdFor(SB.Shops[key], mask), key .. ": holdFor(" .. mask .. ") as today's")
	end
end
T.ok(nine == 9, "today's StoreShops has the nine (" .. nine .. ")")
eq(SA.Room, SB.Room, "StoreShops.Room")
eq(SA.Take, SB.Take, "StoreShops.Take")
for k, v in SA.Kinds do eq(v, SB.Kinds[k], "StoreShops.Kinds." .. k) end
local newKinds = {}
for k in SB.Kinds do
	if SA.Kinds[k] == nil then table.insert(newKinds, k) end
end
table.sort(newKinds)
T.ok(table.concat(newKinds, ",") == "balloon,gadget,robot", "the new Kinds: balloon, gadget, robot (" .. table.concat(newKinds, ",") .. ")")
T.ok(SB.Kinds.robot.prop == "ToyRobot" and SB.Kinds.robot.draw == "phone" and SB.Kinds.balloon.prop == "HotAirBalloon" and SB.Kinds.gadget.draw == "phone", "robot = the toy robot (the phone drawing without the template), gadget = the phone drawing, balloon = the hot-air balloon")
local WANT = { robots = { id = "halo1", lamps = { { -10.25, 11, 49 }, { 10.25, 11, 49 }, { 0, 36, 39 } }, robots = 4 },
	balloons = { id = "halo2", lamps = { { -10.25, 12, 54 }, { 10.25, 12, 54 }, { 0, 34, 49 } }, robots = 0 } }
for key, w in WANT do
	local s = SB.Shops[key]
	T.ok(s ~= nil and s.id == w.id and s.N == 8 and #s.items == 8 and SB.ById[w.id] == s, key .. ": shop " .. w.id .. ", N 8, eight items")
	if not s then continue end
	local robots = 0
	for _, it in s.items do
		if it.kind == "robot" then robots += 1 end
	end
	T.ok(robots == w.robots, string.format("%s: %d toy robots shown at most (4 is the triangle cap)", key, robots))
	local lampsOk = #s.lamps == 3
	for i, l in s.lamps do
		local want = w.lamps[i]
		local bright = math.min(3.2, (if i == 1 then 1.2 else 1.0) * 2.6)
		lampsOk = lampsOk and want ~= nil and l.u == want[1] and l.d == want[2] and l.angle == want[3] and l.range == 24 and math.abs(l.bright - bright) < 1e-9
			and l.y == 16.3 and (l.cool == true) == (i > 1)
	end
	T.ok(lampsOk, key .. ": three client lamps at the builder's spots and angles, range 24, brightness x 2.6, 16.3 over the floor")
	local outer = s.U + SB.Room.Wall
	for i, l in s.lamps do
		local near = math.min(outer - math.abs(l.u), l.d - SB.Room.Face, s.D + SB.Room.Back - l.d)
		local foot = math.tan(math.rad(l.angle / 2)) * (l.y + 1.1)
		T.ok(foot <= near + 1e-6, string.format("%s lamp %d: its cone's foot at the ground (%.2f) inside the nearest outer wall face (%.2f)", key, i, foot, near))
	end
	T.ok(SB.holdFor(s, 0) == SB.Take.FirstShare * SB.Take.All / 8, key .. ": the first take holds FirstShare x 24 / 8")
end

-- BankClerk
-- (BankClerk is loaded as data with Roblox's datatypes: the stand-in world has no Vector2; it requires nothing at load)
local roblox = require("@lune/roblox")
local luauLib = require("@lune/luau")
local function data(path: string): any
	local env = setmetatable({ Vector2 = roblox.Vector2, Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, UDim2 = roblox.UDim2,
		UDim = roblox.UDim, Enum = roblox.Enum, NumberRange = roblox.NumberRange, script = nil, workspace = nil,
		-- (a service stand-in that answers nothing: IntroCast asks for four services at load and uses them only later)
		game = { GetService = function() return setmetatable({}, { __index = function() return function() return nil end end }) end } }, { __index = _G })
	return luauLib.load(H.read(path), { debugName = path, environment = env })()
end
local CA, CB = data(H.SRC .. "Shared/BankClerk.lua"), data(H.ST .. "Shared/BankClerk.lua")
eq(CA.Look, CB.Look, "BankClerk.Look")
for k, v in CA.Looks do eq(v, CB.Looks[k], "BankClerk.Looks." .. k) end
local hx = CB.Looks.helix
local okIC, IC = pcall(function() return data(H.SRC .. "Shared/IntroCast.lua") end)
T.ok(okIC and type(IC) == "table", "IntroCast loads in the stand-in world (" .. tostring(IC):sub(1, 80) .. ")")
if not okIC or type(IC) ~= "table" then IC = { Config = {} } end
local function has(list, v)
	for _, x in list or {} do
		if x == v then return true end
	end
	return false
end
local Cfg = IC.Config or IC
T.ok(hx ~= nil and hx.head == CB.Look.head and has(Cfg.Hair, hx.hair) and has(Cfg.Shirts, hx.shirt) and has(Cfg.Pants, hx.pants) and has(Cfg.Skin, hx.skin),
	"helix: the Man Face head, hair / shirt / trousers / skin from IntroCast's free lists")
local own = true
for _, other in { CB.Look, CB.Looks.croupier, CB.Looks.summer, CB.Looks.nightshift, CB.Looks.lodge } do
	if other.hair == hx.hair or other.shirt == hx.shirt or other.pants == hx.pants then own = false end
end
T.ok(own, "helix: its hair, shirt and trousers are no other bank's clerk's")

-- BankHeist.RoomLamps = the builder's B.lamps
do
	local src = fs.readFile(H.ROOT .. "backups/2026-11-20-garage-bank/build_garage_bank.lua")
	local block = src:match("\tlamps = {\n(.-)\n\t},\n")
	local lamps = {}
	for line in (block or ""):gmatch("[^\n]+") do
		local u, d, angle, range, bright = line:match("u = ([%-%d%.]+), d = ([%-%d%.]+), angle = ([%d%.]+), range = ([%d%.]+), bright = ([%d%.]+)")
		if u then
			table.insert(lamps, { tonumber(u), tonumber(d), tonumber(angle), tonumber(range), tonumber(bright), line:find("cool = true", 1, true) ~= nil })
		end
	end
	local RL = B.RoomLamps
	local okL = #lamps == 8 and RL and #RL.List == 8
	for i, l in (if RL then RL.List else {}) do
		local b = lamps[i]
		okL = okL and b ~= nil and l.u == b[1] and l.d == b[2] and l.angle == b[3] and l.range == b[4] and l.bright == b[5] and (l.cool == true) == b[6] and l.y == 14.1
	end
	T.ok(okL, string.format("BankHeist.RoomLamps = the bank builder's B.lamps (%d read from it), 14.1 over the floor", #lamps))
	T.ok(RL and RL.Warm == H.Color3.fromRGB(255, 244, 226) and RL.Cool == H.Color3.fromRGB(210, 220, 255), "RoomLamps' colours = downLamp's warm and the builder's cool")
end

-- the three rows
local function frameOf(at, front)
	local up = V3.new(0, 1, 0)
	return CF.fromMatrix(at, up:Cross(front), up, front)
end
local FR = {
	halo = frameOf(V3.new(12192, 2.3, -4584), V3.new(0, 0, 1)),
	halo1 = frameOf(V3.new(12384, 1.1, -4504), V3.new(0, 0, -1)),
	halo2 = frameOf(V3.new(12230, 1.1, -4504), V3.new(0, 0, -1)),
}
local hb = B.place("halo")
T.ok(hb and hb.kind == "bank" and hb.name == "HALO CITY BANK" and table.concat(hb.path, ".") == "Map.Banks.halo.Bank.Heist.Origin" and hb.mission == "bankjob_halo"
	and hb.readyAttr == "BankReadyAt_halo" and hb.clientLamps == true and hb.item.kind == "core" and hb.clerk == true and hb.clerkLook == "helix" and #hb.Lasers == 11,
	"halo: a bank, its path, bankjob_halo, BankReadyAt_halo, client lamps, item core, clerk helix, 11 lasers")
T.ok(hb and (hb.mark - FR.halo * V3.new(0, 0, -10)).Magnitude < 0.01, "halo: its mark is its front door (frame * (0, 0, -10))")
T.ok(hb and hb.Lanes == B.Lanes and hb.Hall == B.Hall and hb.Bounds == B.Bounds and hb.Start == B.Start and hb.Diamond == B.Diamond and hb.MinRun == B.MinRun,
	"halo: the shared hall's tables (Lanes, Hall, Bounds, Start, Diamond, MinRun)")
for id, key in { halo1 = { "robots", "ROBOT WORKS", -4.25 }, halo2 = { "balloons", "BALLOON OUTFITTER", 3.25 } } do
	local p = B.place(id)
	T.ok(p and p.kind == "store" and p.shop == key[1] and p.name == key[2] and p.mission == "bankjob_" .. id and p.readyAttr == "BankReadyAt_" .. id and p.N == 8
		and #p.Lasers == 0 and p.item.kind == "none", id .. ": a shop (" .. key[1] .. "), its quest and attribute, N 8, no lasers")
	T.ok(p and (p.mark - FR[id] * V3.new(key[3], 0, -2.5)).Magnitude < 0.01, id .. ": its mark is its doorway (frame * (" .. key[3] .. ", 0, -2.5))")
end
local lit = 0
for _, p in B.Places do
	if p.clientLamps then lit += 1 end
end
T.ok(lit == 1 and #B.Places == 17 and B.Places[15].id == "halo" and B.Places[16].id == "halo1" and B.Places[17].id == "halo2", "17 places, the three new ones last; only halo has clientLamps on its row")

-- the quest rows
local MC = NEW:sharedSub("Missions", "Config")
local MO = OLD:sharedSub("Missions", "Config")
local rb = MC.Missions.bankjob_halo
T.ok(rb and rb.escape == 300 and rb.reward == 25000 and rb.cooldown == 1800 and rb.title == "BANK ROB" and rb.direct == true, "bankjob_halo: 5:00, $25,000, 30 minutes, BANK ROB, direct")
for _, id in { "halo1", "halo2" } do
	local r = MC.Missions["bankjob_" .. id]
	T.ok(r and r.escape == 120 and r.reward == 5000 and r.cooldown == 600 and r.title == "STORE ROB" and r.direct == true, "bankjob_" .. id .. ": 2:00, $5,000, 10 minutes, STORE ROB, direct")
end
local nRows, nOld = 0, 0
for id in MC.Missions do
	if id:sub(1, 7) == "bankjob" then nRows += 1 end
end
for id in MO.Missions do
	if id:sub(1, 7) == "bankjob" then nOld += 1 end
end
T.ok(nRows == 17 and nOld == 14, string.format("robbery quest rows: %d (today %d)", nRows, nOld))
for id, row in MO.Missions do
	eq(row, MC.Missions[id], "quest row " .. id)
end

-- a HALO BANK JOB through the real staged BankHeistService (s1_banks_check's Downtown job, at Halo City's frame)
do
	local W = NEW
	local BH = B
	local place = BH.place("halo")
	local frame = FR.halo
	W:part(place.path, frame)
	local mods = W:boot({ "BankHeistService", "StoreGuardService" })
	local S = mods.BankHeistService
	local p = W:player("robber", 77)
	local function at(u, y, d) p:at(BH.toWorld(frame, u, y, d)) end
	local function run(s) for _ = 1, math.floor(s / 0.05 + 0.5) do W:step(0.05) end end
	at(BH.Start.u, 3, BH.Start.d)
	run(0.6)
	at(BH.Diamond.u, 3, BH.Diamond.d)
	run(0.4)
	W.Net.handlers.BankDiamond(p)
	T.ok(p:GetAttribute("BankDiamond") ~= true, "halo job: a take too soon after the lobby is refused")
	at(BH.Diamond.u + 20, 3, BH.Diamond.d)
	run(4.2)
	W.Net.handlers.BankDiamond(p)
	T.ok(p:GetAttribute("BankDiamond") ~= true, "halo job: a take from too far is refused")
	at(BH.Diamond.u, 3, BH.Diamond.d)
	run(0.2)
	W.Net.handlers.BankDiamond(p)
	T.ok(p:GetAttribute("BankDiamond") == true and p:GetAttribute("BankPlace") == "halo", "halo job: the take at the CORE's podium is accepted (BankDiamond, BankPlace halo)")
	run(1.0)
	at(0, 3, -6)
	run(0.6)
	local calls = W.MS.calls
	T.ok(#calls == 1 and calls[1].mission == "bankjob_halo" and calls[1].pay == nil, "halo job: out of the building -> ONE getaway, bankjob_halo, the quest's own reward (" .. tostring(calls[1] and calls[1].mission) .. ")")
	p:SetAttribute("MissionId", nil)
	W.MS.left[p] = { bankjob_halo = 1500 }
	run(1.4)
	at(BH.Start.u, 3, BH.Start.d)
	run(0.6)
	at(BH.Diamond.u, 3, BH.Diamond.d)
	run(4.4)
	W.Net.handlers.BankDiamond(p)
	T.ok(p:GetAttribute("BankDiamond") ~= true and #W.MS.calls == 1, "halo job: on its 30-minute wait a take is refused")
end

T.done("s4b_offline")
