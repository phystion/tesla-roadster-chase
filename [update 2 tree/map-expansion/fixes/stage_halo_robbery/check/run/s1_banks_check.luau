--!nocheck
-- tools/s1_banks_check.luau (contract S1, phase 2, point 9): BANKS UNTOUCHED, and the stores' getaway and wait as before.
-- Two stand-in worlds side by side: TODAY'S src (Shared/BankHeist + Services/BankHeistService as they are in src\) and
-- the STAGED ones. Held equal:
--   every bank's row (deep: every field, every laser), the bank's rules, every shared table (Bounds, Hall, Lanes,
--   Lasers, Emitter, Alarm, the laser stores' kit kept as data), every function's answer on the banks (beams at 12
--   clock times, touched on a grid, lamp, inside, placeAt, nearest, the RUN word's numbers);
--   the whole of a scripted bank job through both services (the lobby, a take too soon, the take, a second take, out of
--   the building, the wait): the same player attributes in the same order, the same startDirect;
--   the stores' rows: id, kind, name, path, mark, readyAttr, mission (what the map badges and the quests read) as they
--   were; their quest rows in Shared/Missions/Config (escape, reward, cooldown, chase, title, direct, fullRepeat) as
--   they were; Rules.store's old numbers as they were.
--   lune run tools/s1_banks_check.luau
local H = require("./s1_host")
local T = H.tally()
local V3, CF = H.Vector3, H.CFrame

local OLD = H.world({ stage = false })
local NEW = H.world({ stage = true })
local A, B = OLD:shared("BankHeist"), NEW:shared("BankHeist")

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
	if ta == "function" then
		return true
	end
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

-- the rows
local banks = 0
for _, pa in A.Places do
	local pb = B.place(pa.id)
	T.ok(pb ~= nil, pa.id .. ": the place is still in the list")
	if pb then
		if pa.kind == "bank" then
			banks += 1
			eq(pa, pb, "bank row " .. pa.id)
			T.ok(pb.shop == nil and pb.N == nil, pa.id .. ": a bank names no shop")
		else
			for _, f in { "id", "kind", "name", "path", "mark", "readyAttr", "mission" } do
				eq(pa[f], pb[f], "store row " .. pa.id .. "." .. f)
			end
			T.ok(pb.shop ~= nil and pb.course == nil and pb.floor == nil and #pb.Lasers == 0 and pb.item.kind == "none", pa.id .. ": a shop now: no course, no floor, no lasers, no podium item")
			T.ok(pb.Diamond.reach == 0 and pb.Diamond.serverReach == 0, pa.id .. ": nothing is taken by walking up")
			T.ok(pb.Bounds.d0 == 2 and pb.Bounds.u0 < -22 and pb.Bounds.u1 > 22 and pb.Bounds.d1 > 36, pa.id .. ": its box is the shop's (the front's face at d 2)")
			local lu, ly, ld, lr = B.lamp(pb)
			local sh = NEW:shared("StoreShops").Shops[pb.shop]
			T.ok(lr <= sh.U + 2 - math.abs(lu) and lr <= ld - 2 and lr <= sh.D + 1 - ld and ly == 9, pa.id .. ": the alarm lamp reaches no outer wall face")
			T.ok(B.touched(pb, 123.4, 0, 0, 20) == false, pa.id .. ": no beam can touch anyone")
		end
	end
end
T.ok(banks == 5 and #A.Places == 14 and #B.Places == 17, "5 banks, 9 stores, the same order (+ Halo City's 3 after them)")
for i, pa in A.Places do
	T.ok(B.Places[i].id == pa.id, "place " .. i .. " is " .. pa.id)
end
-- the rules and the shared tables
eq(A.Rules.bank, B.Rules.bank, "Rules.bank")
for k, v in A.Rules.store do
	eq(v, B.Rules.store[k], "Rules.store." .. k)
end
T.ok(B.Rules.store.Escape == 120 and B.Rules.store.Reward == 5000 and B.Rules.store.Cooldown == 600 and B.Rules.store.Title == "STORE ROB", "a store: 2:00, $5,000, 10 minutes, STORE ROB (the user's numbers)")
local skipped = { Places = true, Rules = true }
local tables, funcs = 0, 0
for k, v in A do
	if type(v) == "table" and not skipped[k] then
		tables += 1
		eq(v, B[k], "BankHeist." .. k)
	elseif type(v) == "function" then
		funcs += 1
		T.ok(type(B[k]) == "function", "BankHeist." .. k .. " is still a function")
	elseif type(v) ~= "table" then
		eq(v, B[k], "BankHeist." .. k)
	end
end
for k, v in B do
	if A[k] == nil then
		T.ok(k == "pay" or k == "RoomLamps", "new in BankHeist: " .. k .. " (only `pay`, and S4b's `RoomLamps`)")
	end
end
T.ok(tables >= 12 and funcs >= 18, string.format("%d shared tables and %d functions compared", tables, funcs))

-- the functions' answers on the banks
local frame = CF.new(300, 2.3, -700) * CF.Angles(0, 1.1, 0)
for _, pa in A.Places do
	if pa.kind == "bank" then
		local pb = B.place(pa.id)
		local out = {}
		for step = 0, 11 do
			local t = 1000.37 + step * 0.83
			for i, l in pa.Lasers do
				same(A.beams(pa, l, t), B.beams(pb, pb.Lasers[i], t), pa.id .. ".beams[" .. i .. "]", out)
			end
			for u = -19, 19, 3.1 do
				for d = 30, 66, 2.3 do
					for _, feet in { 0, 2.5 } do
						if A.touched(pa, t, u, feet, d) ~= B.touched(pb, t, u, feet, d) then
							table.insert(out, "touched")
						end
					end
				end
			end
		end
		same({ A.lamp(pa) }, { B.lamp(pb) }, pa.id .. ".lamp", out)
		for _, p in { V3.new(0, 3, -20), V3.new(0, 3, -80), V3.new(30, 3, -20), V3.new(0, 30, -20), V3.new(-21, 3, -3.5) } do
			local w = frame * p
			if A.inside(pa, frame, w) ~= B.inside(pb, frame, w) then
				table.insert(out, "inside")
			end
			same({ A.toLocal(frame, w) }, { B.toLocal(frame, w) }, "toLocal", out)
		end
		T.ok(#out == 0, pa.id .. ": beams (12 clock times), touched (a grid), lamp, inside, toLocal answer as before" .. (if #out > 0 then " (" .. out[1] .. ")" else ""))
		T.ok(pa.reach == pb.reach and pa.MinRun == pb.MinRun, pa.id .. ": reach and MinRun as before")
	end
end
for _, h in { 360, 390, 720, 1080, 1440 } do
	T.ok(A.runPx(h) == B.runPx(h) and A.runY(h) == B.runY(h), "RUN's size and place on a " .. h .. " px screen")
end
for _, age in { 0, 0.1, 0.18, 1, 2.6, 2.9, 3.1 } do
	T.ok(A.runPunch(age) == B.runPunch(age) and A.runSee(age) == B.runSee(age), "RUN's punch and fade at " .. age .. " s")
end

-- the quest rows (Shared/Missions/Config's ROBBERY PLACES loop reads BankHeist)
local CA, CB = OLD:sharedSub("Missions", "Config"), NEW:sharedSub("Missions", "Config")
local rows = 0
for _, pa in A.Places do
	rows += 1
	eq(CA.Missions[pa.mission], CB.Missions[pa.mission], "quest row " .. pa.mission)
end
local row = CB.Missions.bankjob_downtown1
T.ok(row and row.kind == "escape" and row.escape == 120 and row.reward == 5000 and row.cooldown == 600 and row.direct == true and row.fullRepeat == true and row.title == "STORE ROB", "the Mini Mart's quest row: escape 120 s, $5,000, 600 s, direct, STORE ROB")
T.ok(rows == 14, "14 quest rows compared")

-- a scripted bank job through both services
local function job(W)
	local BH = W:shared("BankHeist")
	local place = BH.place("downtown")
	W:part(place.path, frame)
	local mods = W:boot(if W.opts.stage == false then { "BankHeistService" } else { "BankHeistService", "StoreGuardService" })
	local S = mods.BankHeistService
	local p = W:player("robber", 77)
	local log = {}
	p.__log = log
	local function at(u, y, d) p:at(BH.toWorld(frame, u, y, d)) end
	local function run(s) for _ = 1, math.floor(s / 0.05 + 0.5) do W:step(0.05) end end
	local function mark(what) table.insert(log, { "--", what, select(1, S.debug(p).holding) }) end
	at(BH.Start.u, 3, BH.Start.d)
	run(0.6)
	at(BH.Diamond.u, 3, BH.Diamond.d)
	run(0.4)
	W.Net.handlers.BankDiamond(p) -- (too soon after the lobby: refused)
	mark("too soon")
	at(BH.Diamond.u + 20, 3, BH.Diamond.d)
	run(4.2)
	W.Net.handlers.BankDiamond(p) -- (too far: refused)
	mark("too far")
	at(BH.Diamond.u, 3, BH.Diamond.d)
	run(0.2)
	W.Net.handlers.BankDiamond(p)
	mark("taken")
	W.Net.handlers.BankDiamond(p)
	mark("again")
	run(1.0)
	at(0, 3, -6) -- out of the building
	run(0.6)
	mark("out")
	p:SetAttribute("MissionId", nil)
	W.MS.left[p] = { bankjob = 1500 }
	run(1.4)
	mark("the wait")
	at(BH.Start.u, 3, BH.Start.d)
	run(0.6)
	at(BH.Diamond.u, 3, BH.Diamond.d)
	run(4.4)
	W.Net.handlers.BankDiamond(p) -- (on its wait: refused)
	mark("during the wait")
	p.hum.Health = 0
	run(0.6)
	mark("dead")
	local calls = {}
	for _, c in W.MS.calls do
		table.insert(calls, { c.player.Name, c.mission, c.pay == nil })
	end
	for _, e in log do
		if e[2] == "BankReadyAt" and type(e[3]) == "number" then
			e[3] = e[3] - W.unix -- (the wait's end, as s from now: the two worlds' clocks are the same anyway)
		end
	end
	return log, calls, S.debug(p)
end
local logA, callsA = job(OLD)
local logB, callsB = job(NEW)
eq(logA, logB, "the bank job's player attributes, in order (" .. #logA .. " entries)")
eq(callsA, callsB, "the bank job's startDirect calls")
T.ok(#callsA == 1 and callsA[1][2] == "bankjob" and callsB[1][3] == true, "one getaway, Downtown's `bankjob`, with no pay of its own (the quest's reward)")
local seen = {}
for _, e in logB do seen[e[2]] = true end
T.ok(seen.BankDiamond and seen.BankPlace and seen.BankReadyAt and not seen.StoreTaken and not seen.StorePlace and not seen.StoreCarried, "the bank job writes BankDiamond, BankPlace, BankReadyAt and nothing of a shop")

-- THE OTHER JOBS' CHECK TOOLS LOAD Shared/BankHeist.lua THEIR OWN WAY (it required nothing until now):
--   the garage-bank job's Studio checks (backups/2026-11-20-garage-bank/tools: place_check, alarm_check, heist_check,
--   service_check, store_check) loadstring it from disk in the command bar: NO `script`, the real `game`;
--   tools/t1_dump.luau loads it as "pure data": no `script`, no `game`, no `require`;
--   tools/m1_env / m2_env give it a stand-in Shared folder that has no StoreShops (that one is run for real below this
--   job's checks: reports/S1.md).
-- Today's file loads in all of them. The staged one must too: its one require (StoreShops) goes by the service path in
-- a pcall. With `game`: the same places as the game loads. Without: every place still there, the banks whole, a
-- store's row with its own fields and `bare = true`.
do
	local W0 = H.world({ stage = false })
	local ok0, BH0 = pcall(function() return W0:bare(H.SRC .. "Shared/BankHeist.lua") end)
	T.ok(ok0 and type(BH0) == "table" and type(BH0.Places) == "table", "today's BankHeist loads with no `script` global (a bare loadstring): " .. tostring(BH0):sub(1, 160))
	local W1 = H.world({ stage = true })
	local ok1, BH1 = pcall(function() return W1:bare(H.ST .. "Shared/BankHeist.lua") end)
	T.ok(ok1 and type(BH1) == "table" and type(BH1.Places) == "table", "the STAGED BankHeist loads with no `script` global (a bare loadstring): " .. tostring(BH1):sub(1, 160))
	if ok1 and type(BH1) == "table" and type(BH1.Places) == "table" then
		local BH = W1:shared("BankHeist")
		local same = #BH1.Places == #BH.Places
		local shops = 0
		for i, p in BH.Places do
			local q = BH1.Places[i]
			if not q or q.id ~= p.id or q.kind ~= p.kind or q.N ~= p.N then
				same = false
			end
			if q and q.shop ~= nil and type(q.N) == "number" then
				shops += 1
			end
		end
		T.ok(same, "... with the same places in the same order as the module the game loads (" .. #BH1.Places .. ")")
		T.ok(shops == 11, "... its eleven stores filled in as shops (" .. shops .. ")")
		T.ok(BH1.pay(BH1.place("downtown1"), 8) == 7500 and BH1.pay(BH1.place("downtown"), 3) == 25000, "... and paying the same (a full Mini Mart $7,500, a bank $25,000)")
	end
	-- with no `game` and no `require` (a "pure data" loader): no error, no warning; the banks whole, the stores bare
	for _, without in { { "game" }, { "require" }, { "game", "require" } } do
		local label = "the STAGED BankHeist with no `script` and no `" .. table.concat(without, "`, no `") .. "`"
		local warned = {}
		local W2 = H.world({ stage = true, warn = function(...) table.insert(warned, table.concat({ ... }, " ")) end })
		local ok2, BH2 = pcall(function() return W2:bare(H.ST .. "Shared/BankHeist.lua", without) end)
		T.ok(ok2 and type(BH2) == "table" and type(BH2.Places) == "table" and #warned == 0, label .. ": loads, no warning (" .. tostring(if ok2 then warned[1] else BH2):sub(1, 160) .. ")")
		if ok2 and type(BH2) == "table" and type(BH2.Places) == "table" then
			local okRows, bare = #BH2.Places == #B.Places, 0
			for i, p in B.Places do
				local q = BH2.Places[i]
				if not q or q.id ~= p.id then
					okRows = false
				elseif p.kind == "bank" then
					eq(p, q, label .. ": bank row " .. p.id)
				else
					for _, f in { "id", "kind", "name", "path", "mark", "readyAttr", "mission", "shop" } do
						local out = {}
						if not same(p[f], q[f], f, out) then
							okRows = false
						end
					end
					if q.bare == true and q.N == nil and #q.Lasers == 0 and #q.Lanes == 0 and q.item.kind == "none" and q.Bounds ~= nil then
						bare += 1
					end
				end
			end
			T.ok(okRows, label .. ": every place in its order, a store's id / kind / name / path / mark / readyAttr / mission / shop as the game's")
			T.ok(bare == 11, label .. ": the nine stores are bare (no room, no lasers, no item): " .. bare)
			T.ok(BH2.place("downtown1") ~= nil and BH2.placeOfMission("bankjob_downtown1") == BH2.place("downtown1") and BH2.rules(BH2.place("coral1")).Reward == 5000, label .. ": place / placeOfMission / rules answer for a bare store")
		end
	end
	-- (and the game's own load never makes a bare row)
	local anyBare = false
	for _, p in B.Places do
		if p.bare ~= nil then
			anyBare = true
		end
	end
	T.ok(not anyBare, "the game's own load: no row is bare")
end

local fails = T.done("s1_banks_check")
if fails > 0 then
	error("s1_banks_check failed")
end
