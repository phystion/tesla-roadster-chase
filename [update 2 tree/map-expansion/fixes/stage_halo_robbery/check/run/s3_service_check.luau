--!nocheck
-- tools/s3_service_check.luau (contract S3, 2026-11-24): tools/s2_service_check.luau on the STORES 4 stage (run by
-- tools/s3_checks.py), CHANGED where it held the homing chase, with the S3 cases added:
--   * THE CARELESS THIEF walks a run of tools/s3_pace.py's (the model of the CHARGE, s3_data/s3_results.json; S2 walked
--     s1_results.json's chase runs): the one caught with the most to spare: "alert > charge > grab > carry > down > back
--     > patrol" (was "... chase ..."); and a run the charge MISSES: "alert > charge > stop > back > patrol", never held.
--   * every one of the model's 72 careless runs walked through the real service: caught or not, the same (a count).
--   * TWO CARRIERS: whoever the line reaches first is caught (S2: "the nearer"; the charge goes for the nearer).
--   * S3 (every shop): the line is straight (every report on it within 0.05) and ends where StoreGuard.chargeLine says
--     (its kind: block / wall / door / max); a carrier on the line is caught where the line first comes within reach;
--     one 1 stud outside the reach beside it is not, one 0.5 inside it is; after a miss he stands ChargeStop, walks back,
--     is on his round within a time this check states and sees again (on his round and on the way back); no second
--     charge before the first's end + ChargeRest.
--   (S2's header follows)
-- tools/s2_service_check.luau (contract S2, 2026-11-24): S1's tools/s1_service_check.luau on the STORES 3 stage (run by
-- tools/s2_checks.py, which points s1_host at today's src with the staged files laid over it), CHANGED where the take's
-- time rule changed, and with the S2 cases added:
--   * the careful thief walks the NEW way (tools/s2_data/s2_results.json: s2_pace.py's, first hold 0.75 x 24 / N, later
--     takes 0.21 s) AND S1's old way (s1_results.json): every take of both accepted.
--   * the refusals' time block is the new rule's (S1's said a take at 0.8 x the hold was too early and a second take at
--     once was refused; both are now allowed by design).
--   * S2: first take refused early / allowed at 0.8 x the first hold; a second take at once; a second refused when out of
--     reach or behind a shelf (and before the sampler has seen the body there); after a catch the next take is a first
--     take again.
-- Everything else is S1's, line for line.
--   (S1's header follows)
-- tools/s1_service_check.luau (contract S1, phase 2): THE TWO REAL STAGED SERVICES on a stand-in world (s1_host: fake
-- clocks, players, the shops' frame parts at their real frames, Net, MissionService): Services/BankHeistService (the
-- takes, the refusals, the getaway and its pay) and Services/StoreGuardService (the guard), on the real staged
-- Shared/BankHeist, StoreShops and StoreGuard. In every one of the nine shops:
--   THE CAREFUL THIEF: the way tools/s1_data/s1_sim.py found (s1_results.json: his place every 0.07 s, his takes) walked
--     by a stand-in player: every take accepted, the guard never once has him in his sight while he carries, never
--     leaves his round; out of the door -> ONE startDirect(the store's mission, pay for all N = $7,500).
--   THE SAME WALK OF THE CARELESS THIEF WITH EMPTY HANDS: the guard never reacts (he looks only at someone carrying).
--   THE CARELESS THIEF: the sim's careless walk (straight to each item, no look at the guard): the real guard notices,
--     "!", chases, catches; every item is back (the bag empty, each can be taken again), the player is held, carried
--     to the door, set down on the sidewalk and let go; no getaway, no pay; the guard is on his round again.
-- And once: every refusal of the contract's point 6 (and the others the server makes), the pay for every count, the
-- wait's attribute, a death and a leave with things in hand.
--   lune run tools/s1_service_check.luau
local H = require("./s1_host")
local luau = require("@lune/luau")
local T = H.tally()
local V3, CF = H.Vector3, H.CFrame
local RES = H.json(H.DATA .. "s1_results.json")
local NEW = H.json(H.DATA .. "s2_results.json") -- (S2: s2_pace.py's careful ways under the new holds)
local S3 = H.json(H.DATA .. "s3_results.json") -- (S3: s3_pace.py's careless runs against the charge)
local FLOORS = luau.load(H.read(H.STAGE .. "build/store_floors.lua"), { debugName = "store_floors" })()

local function frameOf(at, front)
	local up = V3.new(0, 1, 0)
	return CF.fromMatrix(at, up:Cross(front), up, front)
end
local SITE = {}
for _, row in FLOORS.stores do
	SITE[row.id] = frameOf(V3.new(row.at[1], row.at[2], row.at[3]), V3.new(row.front[1], row.front[2], row.front[3]))
end

-- a fresh world with every shop's frame part, both services started, one player
local function newWorld(serverTime: number?, noGuard: boolean?)
	local warns = {}
	local W = H.world({ stage = true, serverTime = serverTime, warn = function(...) table.insert(warns, table.concat({ ... }, " ")) end })
	W.warns = warns
	for id, cf in SITE do
		W:store(id, cf)
	end
	-- (noGuard: the takes and the pay alone, with no guard walking the shop)
	local mods = W:boot(if noGuard then { "BankHeistService" } else { "BankHeistService", "StoreGuardService" })
	W.BHS, W.SGS = mods.BankHeistService, mods.StoreGuardService
	W.BH = W:shared("BankHeist")
	W.Shops = W:shared("StoreShops")
	W.G = W:shared("StoreGuard")
	return W
end
local ROOT_UP = 3 -- a standing root over the floor (HipHeight 2 + half its 2)
local function put(W, p, id, u, d, y)
	p:at(W.BH.toWorld(SITE[id], u, y or ROOT_UP, d))
end
local function take(W, p, i)
	W.Net.handlers.StoreTake(p, i)
	return W.BHS.debug(p).refused
end
local function runFor(W, s, each)
	local n = math.floor(s / 0.05 + 0.5)
	for _ = 1, n do
		if each then each() end
		W:step(0.05)
	end
end

local shopsDone = 0
local caughtShops, missShops = 0, 0 -- (S3)
local R_REACH = 3.5 -- (StoreGuard.Rules.Reach; s3_pace.py's REACH)
for key, res in RES do
	shopsDone += 1
	local W0 = newWorld()
	local shop = W0.Shops.Shops[key]
	local id = shop.id
	local place = W0.BH.place(id)
	local P = W0.G.patrol(shop)
	local du, dd = W0.G.door(shop)
	local hold = W0.Shops.hold(shop)
	T.ok(place and place.shop == key and place.N == shop.N, key .. ": the place row names the shop and carries its N")

	-----------------------------------------------------------------------------------------------------------------
	-- THE CAREFUL THIEF
	-----------------------------------------------------------------------------------------------------------------
	-- (S2: the NEW way first, then S1's old way; each with the client's one retry of a refused press 0.35 s on)
	for _, which in { "new", "old" } do
		local run = if which == "new" then NEW[key].careful.shown else res.careful.shown
		local mean = if which == "new" then NEW[key].careful.mean else res.careful.mean
		local W = newWorld(P.period * 40 + run.t0) -- (his round's clock = server time: GuardT0 is 0)
		local p = W:player("careful", 11)
		local path, takes = run.path, run.takes
		local lastTick = path[#path][1]
		local nextTake, accepted, refusedWhy = 1, 0, nil
		local retryAt, retryItem, retried = nil, nil, 0
		local tau, modes, leftRound = 0, {}, false
		put(W, p, id, path[1][2], path[1][3])
		W:step(0.05) -- (the services look round once)
		tau = 0
		local t0 = W.serverTime
		while true do
			tau = W.serverTime - t0
			local n = math.min(lastTick, math.floor(tau / run.dt + 1e-6))
			local row = path[n + 1]
			put(W, p, id, row[2], row[3])
			if retryAt and tau >= retryAt then
				local why = take(W, p, retryItem)
				retried += 1
				if why == nil then accepted += 1 else refusedWhy = refusedWhy or (why .. " at a retry") end
				retryAt = nil
			end
			while nextTake <= #takes and tau >= takes[nextTake][1] * run.dt - 1e-6 do
				local why = take(W, p, takes[nextTake][2] + 1)
				if why == nil then
					accepted += 1
				elseif why == "fast" and not retryAt then
					retryAt, retryItem = tau + 0.35, takes[nextTake][2] + 1
				else
					refusedWhy = refusedWhy or (why .. " at take " .. nextTake)
				end
				nextTake += 1
			end
			W:step(0.05)
			local dbg = W.SGS.debug(id)
			if dbg.mode ~= "patrol" then leftRound = true end
			if n >= lastTick and nextTake > #takes and not retryAt then break end
			if tau > 200 then break end
		end
		T.ok(accepted == shop.N and refusedWhy == nil, string.format("%s careful (%s way, %.1f s): all %d takes accepted (%d; %s; %d needed the retry)", key, which, run.seconds, shop.N, accepted, tostring(refusedWhy), retried))		local _, count = W.BHS.bagOf(p)
		T.ok(count == shop.N and p:GetAttribute("StoreTaken") == 2 ^ shop.N - 1 and p:GetAttribute("StorePlace") == id, key .. " careful: he holds all N (the attributes say so)")
		local dbg = W.SGS.debug(id)
		T.ok(not leftRound and dbg.seen == 0, string.format("%s careful: the guard never had him in his sight while he carried (%d steps), never left his round", key, dbg.seen))
		T.ok(#W.MS.calls == 0, key .. " careful: no getaway while he is inside")
		-- out of the door: straight through the doorway to the sidewalk at 16 studs/s
		local from = path[#path]
		local dOut = from[3]
		for _ = 1, 80 do
			dOut -= 16 * 0.05
			put(W, p, id, du, math.max(dOut, -3))
			W:step(0.05)
			if #W.MS.calls > 0 then break end
		end
		local call = W.MS.calls[1]
		T.ok(#W.MS.calls == 1 and call and call.player == p and call.mission == place.mission, key .. " careful: ONE getaway started, the store's own quest")
		T.ok(call and call.pay == 7500, string.format("%s careful: all %d carried out pay $7,500 (%s)", key, shop.N, tostring(call and call.pay)))
		T.ok(p:GetAttribute("StoreTaken") == nil and p:GetAttribute("StorePlace") == nil and (select(2, W.BHS.bagOf(p))) == 0, key .. " careful: the bag is gone once the getaway runs")
		T.ok(W.SGS.debug(id).mode == "patrol" and W.SGS.debug(id).seen <= 4, key .. " careful: the guard is still on his round as he leaves")
		runFor(W, 2)
		T.ok(#W.MS.calls == 1, key .. " careful: the getaway is started once, not again")
		T.ok(#W.warns == 0, key .. " careful: no warning (" .. tostring(W.warns[1]) .. ")")
		T.near(run.seconds, mean, 12, key .. " careful (" .. which .. " way): the walked run is the sim's (its mean)")
	end

	-----------------------------------------------------------------------------------------------------------------
	-- THE CARELESS THIEF (a run of the sim's that ended caught), with empty hands, then taking
	-----------------------------------------------------------------------------------------------------------------
	-- (S3: the model of the CHARGE's caught run with the most to spare: the line came furthest inside his reach)
	local log, spare = nil, -1
	for _, c in S3[key].new do
		local last = c.charges[#c.charges]
		local sp = if last then R_REACH - (last.closest or R_REACH) else -1
		if c.result == "caught" and c.events[1][1] == "take" and sp > spare then
			log, spare = c, sp
		end
	end
	if S3[key].new_caught > 0 then
		T.ok(log ~= nil and spare >= 0.3, string.format("%s: the model has a careless run the charge catches with %.2f to spare", key, spare))
	end
	if log and spare >= 0.3 then
		caughtShops += 1
		local tour = res.tour
		-- (a) empty hands
		do
			local W = newWorld(P.period * 40 + log.t0)
			local p = W:player("looker", 12)
			put(W, p, id, log.thief[1][2], log.thief[1][3])
			W:step(0.05)
			local t0 = W.serverTime
			local away = false
			while true do
				local tau = W.serverTime - t0
				local k = math.min(#log.thief, math.floor(tau / 0.1 + 1e-6) + 1)
				put(W, p, id, log.thief[k][2], log.thief[k][3])
				W:step(0.05)
				if W.SGS.debug(id).mode ~= "patrol" then away = true end
				if k >= #log.thief then break end
			end
			local dbg = W.SGS.debug(id)
			T.ok(not away and dbg.seen == 0 and dbg.meter == 0, key .. " empty hands: the same walk with nothing taken: he never reacts")
		end
		-- (b) taking
		do
			local W = newWorld(P.period * 40 + log.t0)
			local p = W:player("careless", 13)
			put(W, p, id, log.thief[1][2], log.thief[1][3])
			W:step(0.05)
			local t0 = W.serverTime
			local seq, was = {}, "patrol"
			local taken, takeIdx = 0, 1
			local events = {}
			for _, e in log.events do
				if e[1] == "take" then table.insert(events, e[2]) end
			end
			local grabbed, atGrab = false, nil
			local maskBefore = 0
			local putDown = nil
			local guardEnd = nil
			for _ = 1, 20 * 120 do
				local tau = W.serverTime - t0
				if not p.root.Anchored and not putDown then
					local k = math.min(#log.thief, math.floor(tau / 0.1 + 1e-6) + 1)
					put(W, p, id, log.thief[k][2], log.thief[k][3])
					while takeIdx <= #events and tau >= events[takeIdx] - 1e-6 do
						if take(W, p, tour[takeIdx] + 1) == nil then
							taken += 1
							maskBefore = p:GetAttribute("StoreTaken")
						end
						takeIdx += 1
					end
				end
				W:step(0.05)
				local dbg = W.SGS.debug(id)
				if dbg.mode ~= was then
					was = dbg.mode
					table.insert(seq, dbg.mode)
					if dbg.mode == "grab" then
						grabbed = true
						atGrab = { anchored = p.root.Anchored, carried = p:GetAttribute("StoreCarried"), mask = p:GetAttribute("StoreTaken"), count = select(2, W.BHS.bagOf(p)), pos = p.root.Position }
					end
					if dbg.mode == "back" and grabbed and not putDown then
						putDown = { anchored = p.root.Anchored, carried = p:GetAttribute("StoreCarried"), pos = p.root.CFrame.Position, look = p.root.CFrame.LookVector }
					end
					if dbg.mode == "patrol" and grabbed then
						guardEnd = { u = dbg.u, d = dbg.d, t0 = dbg.t0, at = W.serverTime }
						break
					end
				end
			end
			local s = table.concat(seq, " > ")
			T.ok(taken >= 1, string.format("%s careless: he took %d before the guard had him", key, taken))
			T.ok(s == "alert > charge > grab > carry > down > back > patrol", key .. " careless (S3): noticed, \"!\", charged, caught on the line, carried, set down, back on his round (" .. s .. ")")
			if atGrab then
				T.ok(atGrab.anchored == true and atGrab.carried == id, key .. " careless: caught = held still, StoreCarried set")
				T.ok(atGrab.mask == nil and atGrab.count == 0 and maskBefore ~= 0, key .. " careless: every item back on its shelf at the catch (the bag empty)")
			else
				T.ok(false, key .. " careless: never caught")
			end
			if putDown then
				local want = W.BH.toWorld(SITE[id], du, -0.3 + ROOT_UP + 0.2, W.G.Rules.PutDownD)
				T.ok(putDown.anchored == false and putDown.carried == nil, key .. " careless: set down = let go, StoreCarried cleared")
				T.ok((putDown.pos - want).Magnitude < 0.01, key .. " careless: set down on the sidewalk in front of the door")
				T.ok(not W.BH.inside(place, SITE[id], putDown.pos), key .. " careless: that spot is outside the shop")
				T.ok((putDown.look - SITE[id].ZVector).Magnitude < 0.01, key .. " careless: facing the street")
			else
				T.ok(false, key .. " careless: never set down")
			end
			T.ok(#W.MS.calls == 0, key .. " careless: no getaway, no pay")
			if guardEnd then
				local gu, gd = W.G.pose0(shop, guardEnd.at - guardEnd.t0)
				T.ok(math.abs(gu - guardEnd.u) < 0.7 and math.abs(gd - guardEnd.d) < 0.7, key .. " careless: his round goes on from where he joined it")
				local part = W.workspace:FindFirstChild("Map"):FindFirstChild("Stores"):FindFirstChild(id):FindFirstChild("Store"):FindFirstChild("Heist"):FindFirstChild("Origin")
				T.ok(part:GetAttribute("GuardMode") == nil and part:GetAttribute("GuardAt") == nil and part:GetAttribute("GuardWho") == nil and part:GetAttribute("GuardT0") == guardEnd.t0, key .. " careless: the frame part's attributes say patrol again, with his new clock")
			else
				T.ok(false, key .. " careless: the guard never got back to his round")
			end
			-- every item can be taken again at once (no wait): walk in and take the first of the tour
			local it = shop.items[tour[1] + 1]
			local cu, cd = nil, nil
			local g = W.G.grid(shop)
			for j = 0, g.H - 1 do
				for i = 0, g.W - 1 do
					if not cu and g.free[j * g.W + i + 1] and W.G.canTake(shop, tour[1] + 1, g.u0 + i + 0.5, ROOT_UP, g.d0 + j + 0.5, W.Shops.Take.Reach) then
						cu, cd = g.u0 + i + 0.5, g.d0 + j + 0.5
					end
				end
			end
			put(W, p, id, cu, cd)
			-- (S2: after the catch the next take is a FIRST take again: refused before 0.8 x the first hold)
			runFor(W, 0.3)
			T.ok(take(W, p, tour[1] + 1) == "fast", key .. " careless (S2): after the catch, a take at once is refused: it is a first take again")
			runFor(W, hold + 0.3)
			T.ok(take(W, p, tour[1] + 1) == nil and (select(2, W.BHS.bagOf(p))) == 1, key .. " careless: the same item can be taken again at once (it is back; no wait)")
			T.ok(it ~= nil and #W.warns == 0, key .. " careless: no warning (" .. tostring(W.warns[1]) .. ")")
		end
	end
	-----------------------------------------------------------------------------------------------------------------
	-- (S3) THE CARELESS THIEF THE CHARGE MISSES: the model's run with a miss and the most room between the line and him
	-----------------------------------------------------------------------------------------------------------------
	local mlog, mroom = nil, -1
	for _, c in S3[key].new do
		local first = c.charges[1]
		if first and first.hit == false and #c.charges == 1 and string.sub(c.result, 1, 8) == "out with" then
			local room = (first.closest or 0) - R_REACH
			if room > mroom then
				mlog, mroom = c, room
			end
		end
	end
	if mlog and mroom >= 0.5 then
		missShops += 1
		local W = newWorld(P.period * 40 + mlog.t0)
		local p = W:player("dodger", 14)
		put(W, p, id, mlog.thief[1][2], mlog.thief[1][3])
		W:step(0.05)
		local t0 = W.serverTime
		local seq, was = {}, "patrol"
		local takeIdx, events = 1, {}
		for _, e in mlog.events do
			if e[1] == "take" then table.insert(events, e[2]) end
		end
		local out = false
		local held = false
		local stopAt, patrolAt = nil, nil
		for _ = 1, 20 * 90 do
			local tau = W.serverTime - t0
			if not out then
				local k = math.min(#mlog.thief, math.floor(tau / 0.1 + 1e-6) + 1)
				put(W, p, id, mlog.thief[k][2], mlog.thief[k][3])
				while takeIdx <= #events and tau >= events[takeIdx] - 1e-6 do
					take(W, p, res.tour[takeIdx] + 1)
					takeIdx += 1
				end
				if k >= #mlog.thief then
					-- out of the door: straight on to the sidewalk (the getaway starts)
					put(W, p, id, du, -3)
					out = true
				end
			end
			W:step(0.05)
			if p.root.Anchored then held = true end
			local dbg = W.SGS.debug(id)
			if dbg.mode ~= was then
				was = dbg.mode
				table.insert(seq, dbg.mode)
				if dbg.mode == "stop" then stopAt = W.serverTime end
				if dbg.mode == "patrol" and stopAt and out then
					patrolAt = W.serverTime
					break
				end
			end
		end
		local s = table.concat(seq, " > ")
		local k = tonumber(string.match(mlog.result, "(%d+)$"))
		T.ok(s == "alert > charge > stop > back > patrol" and not held, string.format("%s careless (S3): the charge misses him (%.2f outside its reach in the model): \"!\", charge, stop, back, his round; never held (%s)", key, mroom, s))
		T.ok(#W.MS.calls == 1 and W.MS.calls[1].pay == W.BH.pay(place, k), string.format("%s careless (S3): out of the door with %d of %d: the getaway, $%d (%s)", key, k, shop.N, W.BH.pay(place, k), tostring(W.MS.calls[1] and W.MS.calls[1].pay)))
		T.ok(#W.warns == 0, key .. " careless (S3, missed): no warning (" .. tostring(W.warns[1]) .. ")")
	end
	print(string.format("  %-12s careful: all %d unseen, out in %.1f s, $7,500; careless: caught on the line (%s), missed (%s)", key, shop.N, res.careful.shown.seconds,
		if log and spare >= 0.3 then "yes" else "no such run", if mlog and mroom >= 0.5 then "yes" else "no such run"))
end
T.ok(shopsDone == 11, "eleven shops (" .. shopsDone .. ")")

---------------------------------------------------------------------------------------------------------------------
-- THE REFUSALS (the Mini Mart): the contract's point 6 and the rest
---------------------------------------------------------------------------------------------------------------------
do
	local W = newWorld(nil, true)
	local id = "downtown1"
	local shop = W.Shops.ById[id]
	local place = W.BH.place(id)
	local p = W:player("thief", 21)
	local hold = W.Shops.hold(shop)
	-- item 6 (Gondola1's east face, u -3.5, d 22.47, open toward +u) and item 7 (Gondola2's west face, u 3.5, open toward -u):
	-- the spot (0, 22.47) is 3.5 from both, on the open side of both
	local A, B = 6, 7
	T.ok(shop.items[A].nu == 1 and shop.items[B].nu == -1 and math.abs(shop.items[A].d - shop.items[B].d) < 0.01, "the two items of the refusal tests face each other across an aisle")
	local function fresh()
		p.hum.Health, p.hum.SeatPart = 100, nil
		for _, a in { "MissionId", "StoreCarried", "Cuffed", "Arrest", "TutorialActive", "RaceState" } do p:SetAttribute(a, nil) end
		W.MS.left[p] = nil
	end
	-- standing at the aisle's middle long enough: both could be taken
	-- (S2: the first take's floor is 0.8 x the FIRST hold = 0.8 x 0.75 x the hold; S1 tested 0.8 x the hold)
	local first = W.Shops.holdFor(shop, 0)
	T.ok(math.abs(first - 0.75 * hold) < 1e-9 and W.Shops.holdFor(shop, 1) == 0 and W.Shops.holdFor(shop, nil) == first, "S2: holdFor: the first take 0.75 x 24 / N, any later 0")
	put(W, p, id, 0, 22.47)
	runFor(W, 0.3)
	T.ok(take(W, p, A) == "fast", "refused: a take the moment he arrives (has not stood within reach for the first hold)")
	runFor(W, 0.8 * first - 0.3 - 0.25)
	T.ok(take(W, p, A) == "fast", "refused: still sooner than 0.8 of the FIRST hold (S2)")
	runFor(W, 0.5)
	-- every refusal that depends on his state, with everything else right
	p:SetAttribute("StoreCarried", id); T.ok(take(W, p, A) == "held", "refused: while the guard carries him"); fresh()
	p:SetAttribute("Cuffed", -1); T.ok(take(W, p, A) == "held", "refused: cuffed"); fresh()
	p:SetAttribute("Arrest", 0.4); T.ok(take(W, p, A) == "held", "refused: being arrested"); fresh()
	p:SetAttribute("MissionId", "theo_run"); T.ok(take(W, p, A) == "quest", "refused: during another quest"); fresh()
	p:SetAttribute("MissionId", "bankjob_downtown1"); T.ok(take(W, p, A) == "quest", "refused: during a getaway"); fresh()
	p:SetAttribute("TutorialActive", true); T.ok(take(W, p, A) == "busy", "refused: in the tutorial"); fresh()
	p:SetAttribute("RaceState", "Racing"); T.ok(take(W, p, A) == "busy", "refused: in a race"); fresh()
	p.hum.SeatPart = {}; T.ok(take(W, p, A) == "body", "refused: in a seat"); fresh()
	p.hum.Health = 0; T.ok(take(W, p, A) == "body", "refused: dead"); fresh()
	W.MS.left[p] = { [place.mission] = 300 }; T.ok(take(W, p, A) == "wait", "refused: during the store's wait"); fresh()
	T.ok(take(W, p, 0) == "index" and take(W, p, shop.N + 1) == "index" and take(W, p, 2.5) == "index", "refused: no such item (0, N + 1, 2.5)")
	T.ok((select(2, W.BHS.bagOf(p))) == 0 and p:GetAttribute("StoreTaken") == nil, "nothing was taken by any refused call")
	runFor(W, 0.4) -- (the stand had been broken by the seat / death above: stand again)
	runFor(W, hold)
	T.ok(take(W, p, A) == nil, "accepted: on foot, in the shop, in reach, on the open side, stood for the hold, the shop ready")
	T.ok(p:GetAttribute("StoreTaken") == 2 ^ (A - 1) and p:GetAttribute("StorePlace") == id, "his attributes: StoreTaken has that item's bit, StorePlace the store")
	T.ok(take(W, p, A) == "taken", "refused: the same item twice")
	-- (S2: S1 refused a second item at once; now a later take is instant by design)
	T.ok(take(W, p, B) == nil and (select(2, W.BHS.bagOf(p))) == 2, "S2 accepted: a second item AT ONCE (later takes are instant)")
	-- from further than reach
	put(W, p, id, 0, 22.47 - 8)
	runFor(W, hold + 0.5)
	T.ok(take(W, p, 5) ~= nil, "(the far test's item is not in reach from here)")
	local it = shop.items[5] -- (Gondola1's west face, u -10.26, d 16.49)
	put(W, p, id, it.u - 7.5, it.d)
	runFor(W, hold + 0.5)
	T.ok(take(W, p, 5) == "far", "refused: from further than reach (7.5 studs)")
	put(W, p, id, it.u - 3, it.d)
	runFor(W, hold + 0.5)
	T.ok(take(W, p, 5) == nil, "accepted: the same item from 3 studs on its open side")
	-- the next item's own aisle: the wall shelf's item 3 faces +u at u -17.12 (the blind side and "through a shelf" are
	-- tried on every item of every shop by the rule itself, in the next block)
	local i3 = shop.items[3]
	put(W, p, id, i3.u + 3, i3.d)
	runFor(W, hold + 0.5)
	T.ok(take(W, p, 3) == nil, "accepted: the wall shelf's item from its open side")
	-- outside the shop: on the sidewalk in front of the window, 5 studs from nothing; and out of the door with 4 -> the getaway
	local calls = #W.MS.calls
	put(W, p, id, 0, -3)
	runFor(W, 0.5)
	T.ok(#W.MS.calls == calls + 1 and W.MS.calls[#W.MS.calls].pay == W.BH.pay(place, 4) and W.BH.pay(place, 4) == 3750, "out of the shop with 4 of 8: the getaway, $3,750")
	p:SetAttribute("MissionId", nil)
	T.ok(take(W, p, 1) == "outside", "refused: from outside the shop")
	-- inside a BANK's building a StoreTake is refused too (it is no shop)
	W:part(W.BH.place("downtown").path, CF.new(5000, 2.3, 5000))
	p:at(W.BH.toWorld(CF.new(5000, 2.3, 5000), 0, ROOT_UP, 20))
	runFor(W, 0.5)
	T.ok(take(W, p, 1) == "outside", "refused: in a bank (no shop)")
	T.ok(#W.warns == 0, "the refusals: no warning (" .. tostring(W.warns[1]) .. ")")
end

---------------------------------------------------------------------------------------------------------------------
-- THROUGH A SHELF / THE BLIND SIDE, by the rule itself on every item of every shop: from 3 studs on its open side it
-- can be taken; from 3 studs behind its shelf's face it cannot
---------------------------------------------------------------------------------------------------------------------
do
	local W = newWorld()
	local G, Shops = W.G, W.Shops
	local front, behind, tops = 0, 0, 0
	for key, shop in Shops.Shops do
		for i, it in shop.items do
			if it.nu ~= 0 or it.nd ~= 0 then
				T.ok(G.canTake(shop, i, it.u + 3 * it.nu, ROOT_UP, it.d + 3 * it.nd, Shops.Take.ServerReach), string.format("%s item %d: taken from 3 studs in front of its shelf", key, i))
				T.ok(not G.canTake(shop, i, it.u - 3 * it.nu, ROOT_UP, it.d - 3 * it.nd, Shops.Take.ServerReach), string.format("%s item %d: not from 3 studs behind its shelf's face", key, i))
				front += 1
				behind += 1
			else
				tops += 1
			end
			T.ok(not G.canTake(shop, i, it.u + 7, ROOT_UP, it.d, Shops.Take.ServerReach) and not G.canTake(shop, i, it.u, ROOT_UP, it.d - 7, Shops.Take.ServerReach), string.format("%s item %d: not from 7 studs", key, i))
		end
	end
	T.ok(front + tops == 84, "84 items in all (" .. (front + tops) .. ")")
end

---------------------------------------------------------------------------------------------------------------------
-- THE PAY, for every count: BankHeist.pay on every shop; and through the service on the Mini Mart (k = 1 .. 8 carried out)
---------------------------------------------------------------------------------------------------------------------
do
	local W = newWorld(nil, true)
	local BH = W.BH
	local want8 = { 938, 1875, 2813, 3750, 4688, 5625, 6563, 7500 }
	for _, place in BH.Places do
		if place.shop then
			local n = place.N
			local last = 0
			for k = 0, n do
				local pay = BH.pay(place, k)
				local exact = 5000 * 1.5 * k / n
				T.ok(pay == math.floor(exact + 0.5) and math.abs(pay - exact) <= 0.5 and pay >= last, string.format("%s: %d of %d pay $%d", place.id, k, n, pay))
				last = pay
				if n == 8 and k >= 1 then
					T.ok(pay == want8[k], string.format("%s: %d of 8 = $%d (the note's table)", place.id, k, want8[k]))
				end
			end
			T.ok(BH.pay(place, n) == 7500 and BH.pay(place, n + 3) == 7500 and BH.pay(place, -2) == 0 and BH.pay(place, 0 / 0) == 0, place.id .. ": all N = $7,500 = 150 % of the store's $5,000; never more, never under 0")
		else
			T.ok(BH.pay(place, 3) == 25000 and place.N == nil, place.id .. ": a bank's pay is its reward, whatever the count")
		end
	end
	T.ok(BH.Rules.store.FullBonus == 1.5 and BH.Rules.store.Reward == 5000, "Rules.store: Reward 5000 (the user's), FullBonus 1.5 (the user's \"50% more\")")
	-- through the service: k items carried out of the Mini Mart
	local id = "downtown1"
	local shop = W.Shops.ById[id]
	local place = BH.place(id)
	local hold = W.Shops.hold(shop)
	local G = W.G
	local g = G.grid(shop)
	local spot = {}
	for i = 1, shop.N do
		for j = 0, g.H - 1 do
			for ii = 0, g.W - 1 do
				if not spot[i] and g.free[j * g.W + ii + 1] and G.canTake(shop, i, g.u0 + ii + 0.5, ROOT_UP, g.d0 + j + 0.5, W.Shops.Take.Reach) then
					spot[i] = { g.u0 + ii + 0.5, g.d0 + j + 0.5 }
				end
			end
		end
	end
	for k = 1, shop.N do
		local p = W:player("k" .. k, 100 + k)
		for i = 1, k do
			put(W, p, id, spot[i][1], spot[i][2])
			runFor(W, hold + 0.25)
			T.ok(take(W, p, i) == nil, string.format("pay run %d: item %d taken", k, i))
		end
		local before = #W.MS.calls
		put(W, p, id, 0, -3)
		runFor(W, 0.5)
		local call = W.MS.calls[#W.MS.calls]
		T.ok(#W.MS.calls == before + 1 and call.player == p and call.pay == want8[k] and call.mission == "bankjob_downtown1", string.format("out of the Mini Mart with %d of 8: startDirect(bankjob_downtown1, $%d)", k, want8[k]))
		W:leave(p)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- THE WAIT'S ATTRIBUTE, A DEATH, A LEAVE, A REFUSED GETAWAY
---------------------------------------------------------------------------------------------------------------------
do
	local W = newWorld(nil, true)
	local id = "coral1"
	local shop = W.Shops.ById[id]
	local place = W.BH.place(id)
	local hold = W.Shops.hold(shop)
	local p = W:player("x", 31)
	local it = shop.items[1]
	put(W, p, id, it.u + 3 * it.nu, it.d + 3 * it.nd)
	W.MS.left[p] = { [place.mission] = 420 }
	runFor(W, 1.3)
	T.near(p:GetAttribute(place.readyAttr), W.unix + 420, 2.5, "the wait: the store's own attribute (" .. place.readyAttr .. ") says when it is ready again, as before")
	T.ok(place.readyAttr == "BankReadyAt_coral1" and place.mission == "bankjob_coral1", "the store's attribute and quest ids are what they were")
	W.MS.left[p] = nil
	runFor(W, 1.3)
	T.ok(p:GetAttribute(place.readyAttr) == nil, "the wait over: the attribute is cleared")
	runFor(W, hold)
	T.ok(take(W, p, 1) == nil, "a take in the surf shop")
	p.hum.Health = 0
	runFor(W, 0.5)
	T.ok((select(2, W.BHS.bagOf(p))) == 0 and p:GetAttribute("StoreTaken") == nil and #W.MS.calls == 0, "died with something taken: it is back, no getaway, no wait")
	p.hum.Health = 100
	runFor(W, hold + 0.5)
	T.ok(take(W, p, 1) == nil, "alive again: the item can be taken at once")
	W:leave(p)
	runFor(W, 0.5)
	T.ok(W.BHS.debug(p) == nil and #W.MS.calls == 0, "left the game with something taken: nothing is paid, nothing kept")
	-- a getaway the quest service refuses: the things are lost, nothing else
	local q = W:player("y", 32)
	put(W, q, id, it.u + 3 * it.nu, it.d + 3 * it.nd)
	runFor(W, hold + 0.5)
	T.ok(take(W, q, 1) == nil, "a take")
	W.MS.refuse = "busy"
	put(W, q, id, 0, -3)
	runFor(W, 0.5)
	T.ok(#W.MS.calls == 1 and (select(2, W.BHS.bagOf(q))) == 0 and #W.warns == 1, "a refused getaway: asked once, the things lost, one warning")
end

---------------------------------------------------------------------------------------------------------------------
-- TWO CARRIERS (the Mini Mart's middle aisle): he goes for the nearest he sees; the catch takes back only that one's
---------------------------------------------------------------------------------------------------------------------
do
	local W = newWorld(40 * 25.89 + 4) -- (his round's clock at 4 s: walking up the left aisle, the middle one unseen)
	local id = "downtown1"
	local shop = W.Shops.ById[id]
	local hold = W.Shops.hold(shop)
	local A, B = W:player("near", 41), W:player("far", 42)
	put(W, A, id, -0.6, 24)
	put(W, B, id, 0.6, 20)
	runFor(W, hold + 0.2)
	T.ok(take(W, A, 6) == nil and take(W, B, 7) == nil, "two players each take a thing in the middle aisle (each their own shelves: the same items are there for both)")
	local target, atGrab = nil, nil
	for _ = 1, 20 * 60 do
		W:step(0.05)
		local dbg = W.SGS.debug(id)
		if dbg.mode == "alert" and not target then
			target = dbg.target
		end
		if dbg.mode == "grab" then
			atGrab = { who = dbg.target, a = select(2, W.BHS.bagOf(A)), b = select(2, W.BHS.bagOf(B)), aHeld = A.root.Anchored, bHeld = B.root.Anchored, aCarried = A:GetAttribute("StoreCarried"), bCarried = B:GetAttribute("StoreCarried") }
			break
		end
	end
	T.ok(target == "near", "he comes down the aisle and both are in his light: he goes for the nearer (" .. tostring(target) .. ")")
	T.ok(atGrab ~= nil and atGrab.who == "near" and atGrab.aHeld == true and atGrab.aCarried == id, "the nearer one is caught and held")
	T.ok(atGrab ~= nil and atGrab.a == 0 and atGrab.b >= 1 and atGrab.bHeld == false and atGrab.bCarried == nil, "only the caught player's things go back: the other still holds theirs and is free")
end

---------------------------------------------------------------------------------------------------------------------
-- HIS HOLD GIVES WAY (the Mini Mart, the catch of the block above with one carrier): the police's cuffs, a seat, or a
-- move by anything else take the body out of his arms WHERE IT IS (no put-down); a cuffed carrier is never looked at.
-- (Why: Services/ArrestService cuffs a player on foot too, CharacterService seats whoever asks within range, and the
-- teleport buttons, races and admin commands move a root: none of them knows StoreCarried.)
---------------------------------------------------------------------------------------------------------------------
do
	local id = "downtown1"
	-- one carrier in the middle aisle; run until the guard's mode is `until_` (false = it never came in 60 s)
	local function caught(until_: string, cuffedFirst: boolean?)
		local W = newWorld(40 * 25.89 + 4)
		local shop = W.Shops.ById[id]
		local A = W:player("held", 51)
		put(W, A, id, -0.6, 24)
		runFor(W, W.Shops.hold(shop) + 0.2)
		local okTake = take(W, A, 6) == nil
		if cuffedFirst then
			A:SetAttribute("Cuffed", -1)
		end
		local reached = false
		for _ = 1, 20 * 60 do
			W:step(0.05)
			if W.SGS.debug(id).mode == until_ then
				reached = true
				break
			end
		end
		return W, A, okTake, reached
	end
	local function sidewalk(W)
		local du = W.G.door(W.Shops.ById[id])
		return W.BH.toWorld(SITE[id], du, -0.3 + ROOT_UP + 0.2, W.G.Rules.PutDownD)
	end
	-- after the event: his next step lets go where the body is and he walks back; the body is never put on the sidewalk
	local function released(W, A, what: string, at: any)
		W:step(0.05)
		W:step(0.05)
		W:step(0.05)
		local dbg = W.SGS.debug(id)
		T.ok(dbg.mode == "back" or dbg.mode == "patrol", what .. ": he lets go and walks back (" .. tostring(dbg.mode) .. ")")
		T.ok(A.root.Anchored == false and A:GetAttribute("StoreCarried") == nil, what .. ": the body is free (not anchored, StoreCarried cleared)")
		runFor(W, 8) -- (past the moment the put-down would have come)
		T.ok((A.root.CFrame.Position - at).Magnitude < 0.01, what .. ": the body stays where it was let go")
		T.ok((A.root.CFrame.Position - sidewalk(W)).Magnitude > 3, what .. ": ... which is not the put-down spot on the sidewalk")
		T.ok(A.root.Anchored == false and A:GetAttribute("StoreCarried") == nil and #W.MS.calls == 0 and #W.warns == 0, what .. ": still free 8 s on; no getaway, no warning (" .. tostring(W.warns[1]) .. ")")
	end
	do
		-- (the baseline: with nothing in the way this start is a catch) then THE POLICE CUFF THEM in his arms
		local W, A, okTake, reached = caught("carry")
		T.ok(okTake and reached and A.root.Anchored == true and A:GetAttribute("StoreCarried") == id, "the baseline: one carrier in the middle aisle is caught and carried")
		local at = A.root.CFrame.Position
		A:SetAttribute("Cuffed", -1)
		released(W, A, "cuffed by the police while he carries them", at)
	end
	do
		-- A SEAT (a car's, however they got into it) while he lifts them
		local W, A, _, reached = caught("grab")
		T.ok(reached and A.root.Anchored == true, "caught again (the lift)")
		local at = A.root.CFrame.Position
		A.hum.SeatPart = { Name = "DriverSeat" }
		released(W, A, "put in a seat while he lifts them", at)
	end
	do
		-- MOVED BY SOMETHING ELSE (a teleport button, a race, an admin) while he sets them down
		local W, A, _, reached = caught("down")
		T.ok(reached and A.root.Anchored == true, "caught again (the set-down)")
		local far = A.root.CFrame.Position + V3.new(900, 40, -300)
		A:at(far)
		released(W, A, "teleported away while he sets them down", far)
	end
	do
		-- A CARRIER THE POLICE HAVE CUFFED is never looked at
		local W, A, okTake, reached = caught("grab", true)
		local dbg = W.SGS.debug(id)
		T.ok(okTake and not reached and dbg.mode == "patrol" and dbg.seen == 0 and A.root.Anchored == false and A:GetAttribute("StoreCarried") == nil,
			"a cuffed carrier at the same spot for 60 s: never looked at, never caught (" .. tostring(dbg.mode) .. ", seen " .. tostring(dbg.seen) .. ")")
	end
end

---------------------------------------------------------------------------------------------------------------------
-- S2: THE NEW TAKE RULE, in every shop (no guard walking: the takes alone)
---------------------------------------------------------------------------------------------------------------------
do
	local W = newWorld(nil, true)
	local Shops, G = W.Shops, W.G
	local s2 = 0
	for key, shop in Shops.Shops do
		local id = shop.id
		local hold, first = Shops.hold(shop), Shops.holdFor(shop, 0)
		local g = G.grid(shop)
		local function spotOf(i)
			for j = 0, g.H - 1 do
				for ii = 0, g.W - 1 do
					local cu, cd = g.u0 + ii + 0.5, g.d0 + j + 0.5
					if g.free[j * g.W + ii + 1] and G.canTake(shop, i, cu, ROOT_UP, cd, Shops.Take.Reach) then
						return cu, cd
					end
				end
			end
			return nil, nil
		end
		local p = W:player("s2" .. key, 600 + s2)
		s2 += 1
		local u1, d1 = spotOf(1)
		put(W, p, id, u1, d1)
		runFor(W, 0.8 * first - 0.25)
		T.ok(take(W, p, 1) == "fast", string.format("%s: the first take is refused before 0.8 x the first hold (%.2f s)", key, 0.8 * first))
		runFor(W, 0.5)
		T.ok(take(W, p, 1) == nil, string.format("%s: the first take is allowed at 0.8 x the first hold + a sample (%.2f s; the old floor was %.2f)", key, 0.8 * first + 0.25, 0.8 * hold))
		-- the second: at once, once the sampler has seen him within reach (one 0.2 s look). First a spot out of the server's
		-- reach of it (so no earlier sample counts), then straight to it
		local au, ad
		for j = 0, g.H - 1 do
			for ii = 0, g.W - 1 do
				local cu, cd = g.u0 + ii + 0.5, g.d0 + j + 0.5
				if not au and g.free[j * g.W + ii + 1] and not G.canTake(shop, 2, cu, ROOT_UP, cd, Shops.Take.ServerReach) then
					au, ad = cu, cd
				end
			end
		end
		put(W, p, id, au, ad)
		runFor(W, 0.25)
		local u2, d2 = spotOf(2)
		put(W, p, id, u2, d2)
		T.ok(take(W, p, 2) == "fast", key .. ": a later take before the 0.2 s sampler has seen him there is refused (the client's retry covers it)")
		runFor(W, 0.25)
		T.ok(take(W, p, 2) == nil and (select(2, W.BHS.bagOf(p))) == 2, key .. ": a later take is allowed at once (0.25 s after arriving: one sample)")
		-- the third: from out of reach, and from behind its shelf (a shelf's face item), never
		local it = shop.items[3]
		put(W, p, id, it.u + (if it.u >= 0 then -7.5 else 7.5), it.d)
		runFor(W, 0.5)
		T.ok(take(W, p, 3) == "far", key .. ": a later take from 7.5 studs is refused (far)")
		if it.nu ~= 0 or it.nd ~= 0 then
			put(W, p, id, it.u - 3 * it.nu, it.d - 3 * it.nd)
			runFor(W, 0.5)
			T.ok(take(W, p, 3) == "far", key .. ": a later take from behind its shelf's face is refused (far)")
		end
		-- the guard's catch puts everything back (BankHeistService.returnItems, as StoreGuardService calls it): the next
		-- take is a FIRST take again
		local back = W.BHS.returnItems(p)
		T.ok(back == 2 and p:GetAttribute("StoreTaken") == nil and Shops.holdFor(shop, p:GetAttribute("StoreTaken")) == first, key .. ": a catch puts both back; the hold is the first one again")
		local u3, d3 = spotOf(3)
		put(W, p, id, u3, d3)
		runFor(W, 0.25)
		T.ok(take(W, p, 3) == "fast", key .. ": after the catch a take at once is refused (a first take again)")
		runFor(W, 0.8 * first)
		T.ok(take(W, p, 3) == nil, key .. ": ... and allowed at the first hold")
		W:leave(p)
	end
	T.ok(s2 == 11, "S2: eleven shops")
	T.ok(#W.warns == 0, "S2: no warning (" .. tostring(W.warns[1]) .. ")")
end


---------------------------------------------------------------------------------------------------------------------
-- S3: EVERY ONE OF THE MODEL'S 72 CARELESS RUNS through the real service: caught or not, the same as the model
---------------------------------------------------------------------------------------------------------------------
do
	local same, total, robustSame, robust, notes = 0, 0, 0, 0, {}
	for key, res in RES do
		local W0 = newWorld()
		local shop = W0.Shops.Shops[key]
		local id = shop.id
		local P = W0.G.patrol(shop)
		local du = W0.G.door(shop)
		for runNo, c in S3[key].new do
			local W = newWorld(P.period * 40 + c.t0)
			local p = W:player("model" .. runNo, 300 + runNo)
			put(W, p, id, c.thief[1][2], c.thief[1][3])
			W:step(0.05)
			local t0 = W.serverTime
			local events = {}
			for _, e in c.events do
				if e[1] == "take" then table.insert(events, e[2]) end
			end
			local takeIdx, held, out = 1, false, false
			for _ = 1, 20 * 130 do
				local tau = W.serverTime - t0
				if not p.root.Anchored and not held and not out then
					local k = math.min(#c.thief, math.floor(tau / 0.1 + 1e-6) + 1)
					put(W, p, id, c.thief[k][2], c.thief[k][3])
					while takeIdx <= #events and tau >= events[takeIdx] - 1e-6 do
						take(W, p, res.tour[takeIdx] + 1)
						takeIdx += 1
					end
					if k >= #c.thief and c.result ~= "caught" then
						put(W, p, id, du, -3)
						out = true
					end
				end
				W:step(0.05)
				if p.root.Anchored then held = true end
				if held or (out and tau > c.seconds + 1) or tau > c.seconds + 3 then break end
			end
			local modelCaught = c.result == "caught"
			local last = c.charges[#c.charges]
			local margin = if last then math.abs((last.closest or 99) - R_REACH) else 99
			total += 1
			if held == modelCaught then same += 1 end
			if margin >= 0.5 then
				robust += 1
				if held == modelCaught then robustSame += 1 end
			end
			if held ~= modelCaught and #notes < 8 then
				table.insert(notes, string.format("%s start %.1f: model %s (line %.2f from him), service %s", key, c.t0, c.result, last and last.closest or -1, if held then "caught" else "not caught"))
			end
		end
	end
	for _, s in notes do print("    " .. s) end
	print(string.format("  (S3) the model's careless runs through the real service: %d of %d the same (caught or not); %d of %d where the line passed 0.5 or more inside / outside his reach", same, total, robustSame, robust))
	T.ok(total == 88 and robustSame == robust, string.format("(S3) every careless run of the model where the line passed him by 0.5 or more either way ends the same in the real service (%d of %d; all runs: %d of %d)", robustSame, robust, same, total))
end

---------------------------------------------------------------------------------------------------------------------
-- S3: THE CHARGE IN EVERY SHOP, step by step: the line, its end, the catch on it, beside it, the way back, the rest
---------------------------------------------------------------------------------------------------------------------
do
	local G0 = newWorld().G
	local R = G0.Rules
	local function rh(h) return math.floor(h * 10 + 0.5) / 10 end
	local kindsSeen = { block = 0, wall = 0, door = 0, max = 0 }
	local offLine, endOff, reports, attrOff = 0, 0, 0, 0
	local backTimes = {}
	local okHit, okBesideOut, okBesideIn, okRound, okSeeRound, okSeeBack, okRest = 0, 0, 0, 0, 0, 0, 0
	local trials, warnsAll = 0, 0
	local restDelays = {}
	local shopNo = 0
	local ORDERNO = { minimart = 1, pawn = 2, chips = 3, surf = 4, fish = 5, electronics = 6, ski = 7, jeweler = 8, aviator = 9, robots = 10, balloons = 11 } -- (S4b)
	for key, _ in RES do
		shopNo = ORDERNO[key]
		-- a world, a carrier: item 1 taken where the take rule allows
		local function start(tStart, uid)
			local W = newWorld(tStart)
			local shop = W.Shops.Shops[key]
			local id = shop.id
			local G = W.G
			local g = G.grid(shop)
			local p = W:player("s3" .. key .. uid, uid)
			local su, sd
			for j = 0, g.H - 1 do
				for ii = 0, g.W - 1 do
					local cu, cd = g.u0 + ii + 0.5, g.d0 + j + 0.5
					if not su and g.free[j * g.W + ii + 1] and G.canTake(shop, 1, cu, ROOT_UP, cd, W.Shops.Take.Reach) then
						su, sd = cu, cd
					end
				end
			end
			put(W, p, id, su, sd)
			runFor(W, 0.8 * W.Shops.holdFor(shop, 0) + 0.35)
			local why = take(W, p, 1)
			return W, shop, id, G, g, p, why
		end
		-- a free spot near (u, d) within `r` that he sees from there (a clear line): for the Near rule (all round)
		local function nearSpot(G, g, shop, u, d, r)
			for k = 0, 15 do
				local a = math.rad(k * 22.5)
				local cu, cd = u + math.cos(a) * r, d + math.sin(a) * r
				local ci, cj = G.cellOf(shop, cu, cd)
				if g.free[cj * g.W + ci + 1] and G.inRoom(shop, cu, cd) and G.los(shop, u, d, cu, cd) then
					return cu, cd
				end
			end
			return nil, nil
		end
		-- until he gives the "!": the carrier kept 3 studs from him (seen all round, Near 5)
		local function toAlert(W, shop, id, G, g, p)
			for _ = 1, 20 * 8 do
				local dbg = W.SGS.debug(id)
				if dbg.mode == "alert" then return true end
				local gu, gd
				if dbg.mode == "patrol" then
					gu, gd = G.pose0(shop, W.serverTime + 0.05 - dbg.t0)
				else
					gu, gd = dbg.u, dbg.d
				end
				local cu, cd = nearSpot(G, g, shop, gu, gd, 3)
				if cu then put(W, p, id, cu, cd) end
				W:step(0.05)
			end
			return false
		end
		-- a spot P for the line to aim at from (gu, gd): its end of the wanted kind, P at 6 .. 30 studs, the line running at
		-- least `past` beyond P (nil: any); the cell list in a fixed order
		local function aim(G, g, shop, gu, gd, want, past)
			local best, bestL = nil, -1
			for j = 0, g.H - 1 do
				for ii = 0, g.W - 1 do
					if g.free[j * g.W + ii + 1] then
						local cu, cd = g.u0 + ii + 0.5, g.d0 + j + 0.5
						local dist = math.sqrt((cu - gu) ^ 2 + (cd - gd) ^ 2)
						if dist >= 6 and dist <= 30 then
							local h = rh(math.deg(math.atan2(cd - gd, cu - gu)))
							local L, why = G.chargeLine(shop, gu, gd, h)
							if (want == nil or why == want) and (past == nil or L >= dist + past) and L > bestL then
								best, bestL = { cu, cd, h, L, why, dist }, L
							end
						end
					end
				end
			end
			return best
		end
		-- until the charge starts (the carrier held at P); its line as the service has it
		local function toCharge(W, id, p, P)
			for _ = 1, 20 * 2 do
				put(W, p, id, P[1], P[2])
				W:step(0.05)
				local dbg = W.SGS.debug(id)
				if dbg.mode == "charge" then return dbg end
			end
			return nil
		end
		-- each step of a charge: the report on the line, the attributes = the service's line
		local function watch(W, id, run)
			local part = W.workspace:FindFirstChild("Map"):FindFirstChild("Stores"):FindFirstChild(id):FindFirstChild("Store"):FindFirstChild("Heist"):FindFirstChild("Origin")
			local at = part:GetAttribute("GuardAt")
			local gr, gl, gh = part:GetAttribute("GuardRun"), part:GetAttribute("GuardLen"), part:GetAttribute("GuardH")
			if at then
				reports += 1
				local a = math.rad(run.h)
				local side = math.abs((at.X - run.u) * -math.sin(a) + (at.Y - run.d) * math.cos(a))
				local along = (at.X - run.u) * math.cos(a) + (at.Y - run.d) * math.sin(a)
				if side > 0.05 or along < -0.05 or along > run.len + 0.05 then offLine += 1 end
			end
			if not gr or math.abs(gr.X - run.u) > 1e-3 or math.abs(gr.Y - run.d) > 1e-3 or gl ~= run.len or math.abs(gh - run.h) > 1e-9 then attrOff += 1 end
		end
		local base = 40 * 60 + shopNo * 7.3
		---------------------------------------------------------------------------------------------------------------
		-- (1) A HIT: the carrier stands at P on the line; (2) BESIDE IT, 1 stud outside the reach: not caught; (3) 0.5
		-- inside it: caught
		---------------------------------------------------------------------------------------------------------------
		for variant = 1, 3 do
			trials += 1
			local W, shop, id, G, g, p, why = start(base + variant * 3.1, 1000 + shopNo * 10 + variant)
			if why ~= nil or not toAlert(W, shop, id, G, g, p) then
				T.ok(false, string.format("%s (S3) hit %d: the setup failed (take %s)", key, variant, tostring(why)))
				continue
			end
			local dbg = W.SGS.debug(id)
			local P = aim(G, g, shop, dbg.u, dbg.d, nil, 0) -- (the line reaches past P)
			if not P then
				T.ok(false, key .. " (S3): no spot with a line running past it")
				continue
			end
			local run = toCharge(W, id, p, P)
			if not run then
				T.ok(false, key .. " (S3): no charge came")
				continue
			end
			run = run.run
			-- where he stands: P, or beside it
			local a = math.rad(run.h)
			local nx, ny = -math.sin(a), math.cos(a)
			local along = (P[1] - run.u) * math.cos(a) + (P[2] - run.d) * math.sin(a)
			local Q = { P[1], P[2] }
			if variant == 2 then
				Q = { run.u + math.cos(a) * along + nx * (R.Reach + 1), run.d + math.sin(a) * along + ny * (R.Reach + 1) }
				if not G.inRoom(shop, Q[1], Q[2]) then
					Q = { run.u + math.cos(a) * along - nx * (R.Reach + 1), run.d + math.sin(a) * along - ny * (R.Reach + 1) }
				end
			elseif variant == 3 then
				Q = { run.u + math.cos(a) * along + nx * (R.Reach - 0.5), run.d + math.sin(a) * along + ny * (R.Reach - 0.5) }
			end
			local caught, catchAt, stopped = false, nil, false
			for _ = 1, 20 * 4 do
				if not p.root.Anchored then put(W, p, id, Q[1], Q[2]) end
				W:step(0.05)
				local d2 = W.SGS.debug(id)
				if d2.mode == "charge" then watch(W, id, run) end
				if d2.mode == "grab" and not caught then
					caught, catchAt = true, { d2.u, d2.d }
				end
				if d2.mode == "stop" then stopped = true end
				if caught or stopped then break end
			end
			local L, w = G.chargeLine(shop, run.u, run.d, run.h)
			if math.abs(L - run.len) > 1e-9 or w ~= run.why then endOff += 1 end
			if variant == 1 then
				local dist = catchAt and math.sqrt((catchAt[1] - Q[1]) ^ 2 + (catchAt[2] - Q[2]) ^ 2) or -1
				local side = catchAt and math.abs((catchAt[1] - run.u) * nx + (catchAt[2] - run.d) * ny) or -1
				if caught and math.abs(dist - R.Reach) < 0.02 and side < 1e-6 then okHit += 1 else
					print(string.format("    %s hit: caught %s, %.3f from him, %.3f off the line", key, tostring(caught), dist, side)) end
			elseif variant == 2 then
				if not caught and stopped and not p.root.Anchored then okBesideOut += 1 else
					print(string.format("    %s beside (reach + 1): caught %s, stopped %s", key, tostring(caught), tostring(stopped))) end
			else
				if caught then okBesideIn += 1 else
					print(string.format("    %s beside (reach - 0.5): caught %s, stopped %s", key, tostring(caught), tostring(stopped))) end
			end
			warnsAll += #W.warns
		end
		---------------------------------------------------------------------------------------------------------------
		-- (4) A MISS, the carrier out of the door at the charge's start: the line's end of a wanted kind; he stands
		-- ChargeStop, walks back, is on his round; then a new take and in his sight: a new "!" from his round
		---------------------------------------------------------------------------------------------------------------
		for variant, want in { "max", "block", "wall", "door" } do
			trials += 1
			local W, shop, id, G, g, p, why = start(base + 20 + variant * 4.7, 2000 + shopNo * 10 + variant)
			if why ~= nil or not toAlert(W, shop, id, G, g, p) then
				T.ok(false, string.format("%s (S3) miss %s: the setup failed (take %s)", key, want, tostring(why)))
				continue
			end
			local dbg = W.SGS.debug(id)
			local P = aim(G, g, shop, dbg.u, dbg.d, want, nil) or aim(G, g, shop, dbg.u, dbg.d, nil, nil)
			local d1 = P and toCharge(W, id, p, P)
			if not d1 then
				T.ok(false, key .. " (S3) miss: no charge")
				continue
			end
			local run = d1.run
			local du = W.G.door(shop)
			put(W, p, id, du, -3) -- (out of the door: a getaway; nobody to catch)
			local stopAt, backAt, patrolAt, endAt = nil, nil, nil, nil
			for _ = 1, 20 * 40 do
				W:step(0.05)
				local d2 = W.SGS.debug(id)
				if d2.mode == "charge" then watch(W, id, run) end
				if d2.mode == "stop" and not stopAt then
					stopAt = W.serverTime
					endAt = { d2.u, d2.d }
				end
				if d2.mode == "back" and not backAt then backAt = W.serverTime end
				if d2.mode == "patrol" and stopAt then
					patrolAt = W.serverTime
					break
				end
			end
			local L, w = G.chargeLine(shop, run.u, run.d, run.h)
			local eu, ed = G.chargeAt(run.u, run.d, run.h, L)
			if math.abs(L - run.len) > 1e-9 or w ~= run.why or not endAt or math.abs(endAt[1] - eu) > 1e-6 or math.abs(endAt[2] - ed) > 1e-6 then
				endOff += 1
				print(string.format("    %s miss: the end (%s) is not chargeLine's (%.3f %s)", key, tostring(run.why), L, w))
			end
			kindsSeen[run.why] += 1
			if stopAt and backAt and patrolAt and math.abs(backAt - stopAt - R.ChargeStop) <= 0.1 + 1e-9 then
				okRound += 1
				table.insert(backTimes, patrolAt - stopAt)
			else
				print(string.format("    %s miss (%s): stop %s back %s patrol %s", key, tostring(run.why), tostring(stopAt), tostring(backAt), tostring(patrolAt)))
			end
			-- on his round again: a new take, and in his sight -> a new "!" from his round
			if patrolAt then
				local again = false
				local g2 = G.grid(shop)
				local su, sd
				for j = 0, g2.H - 1 do
					for ii = 0, g2.W - 1 do
						local cu, cd = g2.u0 + ii + 0.5, g2.d0 + j + 0.5
						if not su and g2.free[j * g2.W + ii + 1] and G.canTake(shop, 2, cu, ROOT_UP, cd, W.Shops.Take.Reach) then
							su, sd = cu, cd
						end
					end
				end
				W.MS.left[p] = nil
				p:SetAttribute("MissionId", nil) -- (the getaway of the stand-in MissionService is over)
				put(W, p, id, su, sd)
				runFor(W, 0.8 * W.Shops.holdFor(shop, 0) + 0.35)
				if take(W, p, 2) == nil then
					local from = W.SGS.debug(id).mode
					again = toAlert(W, shop, id, G, g, p) and (from == "patrol")
				end
				if again then okSeeRound += 1 else print(string.format("    %s: back on his round, no new \"!\"", key)) end
			end
			warnsAll += #W.warns
		end
		---------------------------------------------------------------------------------------------------------------
		-- (5) THE REST, AND HIS SIGHT ON THE WAY BACK: the carrier dodges the line (moved far off it), then from the line's
		-- end on stays 3 studs from him (seen all round): the meter is full by end + Notice, but the "!" comes only at the
		-- end + ChargeRest, from "back"; the next charge starts at end + ChargeRest + Alert at the earliest
		---------------------------------------------------------------------------------------------------------------
		do
			trials += 1
			local W, shop, id, G, g, p, why = start(base + 40, 3000 + shopNo)
			if why ~= nil or not toAlert(W, shop, id, G, g, p) then
				T.ok(false, key .. " (S3) rest: the setup failed")
			else
				local dbg = W.SGS.debug(id)
				-- (not toward the doorway: a line ending there walks back in blind first)
				local P = aim(G, g, shop, dbg.u, dbg.d, "max", nil) or aim(G, g, shop, dbg.u, dbg.d, "wall", nil) or aim(G, g, shop, dbg.u, dbg.d, "block", nil)
				local d1 = P and toCharge(W, id, p, P)
				if d1 then
					local run = d1.run
					-- a hiding place: a free spot in the room more than reach + 2 from every point of the line and more than
					-- Near + 2 from its end
					local a = math.rad(run.h)
					local hide
					for j = 0, g.H - 1 do
						for ii = 0, g.W - 1 do
							local cu, cd = g.u0 + ii + 0.5, g.d0 + j + 0.5
							if not hide and g.free[j * g.W + ii + 1] then
								local along = math.clamp((cu - run.u) * math.cos(a) + (cd - run.d) * math.sin(a), 0, run.len)
								local lu, ld = G.chargeAt(run.u, run.d, run.h, along)
								local eu, ed = G.chargeAt(run.u, run.d, run.h, run.len)
								if math.sqrt((cu - lu) ^ 2 + (cd - ld) ^ 2) > R.Reach + 2 and math.sqrt((cu - eu) ^ 2 + (cd - ed) ^ 2) > R.Near + 2
									and not G.seen(shop, eu, ed, run.h, cu, cd) then
									hide = { cu, cd }
								end
							end
						end
					end
					local stopAt, alertAt, alertFrom, chargeAt2, last = nil, nil, nil, nil, "charge"
					for _ = 1, 20 * 12 do
						local d2 = W.SGS.debug(id)
						if d2.mode == "stop" or d2.mode == "back" or d2.mode == "alert" then
							local cu, cd = nearSpot(G, g, shop, d2.u, d2.d, 3)
							if cu then put(W, p, id, cu, cd) end
						elseif hide then
							put(W, p, id, hide[1], hide[2])
						end
						W:step(0.05)
						local d3 = W.SGS.debug(id)
						if d3.mode == "charge" and not stopAt then watch(W, id, run) end
						if d3.mode == "stop" and not stopAt then stopAt = W.serverTime end
						if d3.mode == "alert" and stopAt and not alertAt then alertAt, alertFrom = W.serverTime, last end
						if d3.mode == "charge" and alertAt then
							chargeAt2 = W.serverTime
							break
						end
						last = d3.mode
					end
					local ok = hide ~= nil and stopAt and alertAt and chargeAt2
						and alertAt - stopAt >= R.ChargeRest - 1e-9 and alertAt - stopAt <= R.ChargeRest + 1.0
						and chargeAt2 - stopAt >= R.ChargeRest + R.Alert - 1e-9 and alertFrom == "back" and W.SGS.debug(id).charges == 2
					if ok then
						okRest += 1
						okSeeBack += 1
						table.insert(restDelays, alertAt - stopAt)
					else
						print(string.format("    %s rest: hide %s, stop %s, \"!\" %.2f s after (from %s), the next charge %.2f s after",
							key, tostring(hide ~= nil), tostring(stopAt), (alertAt or 0) - (stopAt or 0), tostring(alertFrom), (chargeAt2 or 0) - (stopAt or 0)))
					end
				else
					T.ok(false, key .. " (S3) rest: no charge")
				end
			end
			warnsAll += #W.warns
		end
	end
	local worstBack, sumBack = 0, 0
	for _, t in backTimes do
		worstBack = math.max(worstBack, t)
		sumBack += t
	end
	print(string.format("  (S3) %d charge trials in nine shops; ends met: block %d, wall %d, door %d, max %d; %d reports in charges; back on his round %.1f s after a miss on average, %.1f at most",
		trials, kindsSeen.block, kindsSeen.wall, kindsSeen.door, kindsSeen.max, reports, sumBack / math.max(1, #backTimes), worstBack))
	T.ok(reports > 100 and offLine == 0 and attrOff == 0, string.format("(S3) the line is straight: all %d reports in a charge lie on it within 0.05 (%d not); GuardRun / GuardLen / GuardH carry the service's line (%d not)", reports, offLine, attrOff))
	T.ok(endOff == 0, string.format("(S3) every charge's length and end are StoreGuard.chargeLine's from its start and heading; a miss stops exactly at that end (%d not)", endOff))
	T.ok(kindsSeen.block > 0 and kindsSeen.wall > 0 and kindsSeen.max > 0, string.format("(S3) misses that end at a block (%d), a wall (%d), ChargeMax (%d) (and the doorway's edge: %d)", kindsSeen.block, kindsSeen.wall, kindsSeen.max, kindsSeen.door))
	T.ok(okHit == 11, string.format("(S3) a carrier standing on the line is caught, the guard where the line first came within Reach of him (%d of 9 shops)", okHit))
	T.ok(okBesideOut == 11, string.format("(S3) a carrier 1 stud outside the reach beside the line is not caught: the line runs out, he stops (%d of 9)", okBesideOut))
	T.ok(okBesideIn == 11, string.format("(S3) a carrier 0.5 inside the reach beside the line is caught (%d of 9)", okBesideIn))
	T.ok(okRound == 44 and worstBack <= 15, string.format("(S3) after a miss he stands ChargeStop, walks back and is on his round again within 15 s (%d of 36 misses; at most %.1f s)", okRound, worstBack))
	T.ok(okSeeRound == 44, string.format("(S3) back on his round he sees again: a new take in his sight brings a new \"!\" from his round (%d of 36)", okSeeRound))
	local rlo, rhi = math.huge, 0
	for _, x in restDelays do
		rlo, rhi = math.min(rlo, x), math.max(rhi, x)
	end
	print(string.format("  (S3) the rest: the \"!\" %.2f .. %.2f s after a missed line's end", rlo, rhi))
	T.ok(okRest == 11 and okSeeBack == 11, string.format("(S3) no second charge without the rest: a carrier kept 3 studs from him from the line's end on gets the \"!\" %.2f .. %.2f s after the end (never before ChargeRest %.1f), from \"back\" (he sees on the way back), the next charge Alert later (%d of 9)", rlo, rhi, R.ChargeRest, okRest))
	T.ok(warnsAll == 0, "(S3) the charge trials: no warning")
end

local fails = T.done("s3_service_check")
if fails > 0 then
	error("s3_service_check failed")
end
