-- RaceBoard check (races local copy, server agent, 2026-11-06). Edit mode, READS ONLY: the real Lib/RaceBoard and
-- RaceConfig from DISK (src\) on fakes: an in-memory ordered store (RaceBoard's own memory board, seeded by JSON like
-- MockRaceBoard), fake players, a fake name service, a fake clock, a deferred task queue, a stub budget.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/server_board_sim.lua?x=" .. os.clock(), true))()()
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/src/"

local function fromDisk(path: string, env: { [string]: any }): any
	local src = HS:GetAsync(BASE .. path .. "?x=" .. os.clock(), true)
	local fn = assert(loadstring(src, "=" .. path))
	setfenv(fn, setmetatable(env, { __index = getfenv(0) }))
	return fn()
end

return function()
	local results, fails = {}, 0
	local function check(name: string, ok: boolean, info: any?)
		if not ok then
			fails += 1
		end
		table.insert(results, (if ok then "pass " else "FAIL ") .. name .. (if info ~= nil then " (" .. tostring(info) .. ")" else ""))
	end

	local RaceConfig = fromDisk("ReplicatedStorage/Shared/Race/RaceConfig.lua", {})
	local function stub(name: string): any
		return { Name = name, WaitForChild = function(_, child: string)
			return stub(child)
		end }
	end
	local warnings = {}
	local fakeGame = {
		PlaceId = 0,
		GetService = function(_, name: string)
			if name == "HttpService" then
				return HS
			elseif name == "RunService" then
				return { IsStudio = function()
					return true
				end }
			end
			return stub(name)
		end,
	}
	local Board = fromDisk("ServerScriptService/Lib/RaceBoard.lua", {
		game = fakeGame,
		require = function(m: any)
			if m.Name == "RaceConfig" then
				return RaceConfig
			end
			error("unexpected require " .. tostring(m.Name))
		end,
		warn = function(...)
			table.insert(warnings, table.concat({ ... }, " "))
		end,
	})

	-- fakes
	local clock = 1000
	local q = {}
	local function flush()
		local guard = 0
		while #q > 0 and guard < 200 do
			guard += 1
			local job = table.remove(q, 1)
			job.f(table.unpack(job.args))
		end
	end
	local players = {}
	local function P(id: number, name: string): any
		return { UserId = id, Name = name, DisplayName = name .. "D" }
	end
	local infoCalls = {}
	local budgetOk = { read = true, write = true }
	local budgetArgs = {}
	local function setFakes()
		Board.setDeps({
			players = function()
				return players
			end,
			userInfos = function(ids: { number }): any
				table.insert(infoCalls, table.clone(ids))
				local out = {}
				for _, id in ids do
					if id ~= 4 then -- Roblox doesn't answer for 4: the "Player" fallback
						table.insert(out, { Id = id, Username = "user" .. id, DisplayName = "Disp" .. id })
					end
				end
				return out
			end,
			clock = function()
				return clock
			end,
			spawn = function(f, ...)
				table.insert(q, { f = f, args = { ... } })
			end,
			wait = function(s: number?)
				clock += s or 0.03
			end,
			budget = function(kind: any, reserve: number): boolean
				table.insert(budgetArgs, { kind = kind, reserve = reserve })
				if kind == Enum.DataStoreRequestType.GetSortedAsync then
					return budgetOk.read
				end
				return budgetOk.write
			end,
		})
	end
	setFakes()
	local seed = { A = { ["1"] = 50000, ["2"] = 40000, ["3"] = 60000, ["4"] = 40000 }, B = { ["9"] = 70000 } }
	local bigSeed = {}
	for i = 100, 114 do
		bigSeed[tostring(i)] = 30000 + (114 - i) * 100 -- 15 entries: 114 fastest
	end
	seed.Big = bigSeed
	Board.init({ seed = HS:JSONEncode(seed) })
	check("memory board in Studio with PlaceId 0", Board.mode() == "mock", Board.mode())
	-- count store reads
	local topCalls = 0
	local store = nil
	do
		-- reach the store through a read: wrap it via setDeps
		local inner = nil
		-- Board keeps deps.store; re-init gives a fresh one we can wrap by replacing deps.store with a proxy
		Board.init({ seed = HS:JSONEncode(seed) })
		-- build our own memory store through init then wrap: there is no getter, so make a proxy from scratch
		inner = { raw = {} }
		for track, list in seed do
			inner.raw[track] = {}
			for k, v in list do
				inner.raw[track][k] = v
			end
		end
		store = {
			mode = "mock",
			raw = inner.raw,
			fail = false,
			update = function(track: string, key: string, fn: (any) -> any)
				inner.raw[track] = inner.raw[track] or {}
				local v = fn(inner.raw[track][key])
				if v ~= nil then
					inner.raw[track][key] = v
				end
			end,
			top = function(track: string, count: number)
				topCalls += 1
				if store.fail then
					error("store down")
				end
				local list = {}
				for k, v in inner.raw[track] or {} do
					table.insert(list, { key = k, value = v })
				end
				table.sort(list, function(x, y)
					if x.value ~= y.value then
						return x.value < y.value
					end
					return x.key < y.key
				end)
				while #list > count do
					table.remove(list)
				end
				return list
			end,
		}
		Board.setDeps({ store = store })
	end

	-- 1. first query of a map never read: waits for the read when asked to (the queue runs it here)
	players = { P(2, "Two") }
	local r0 = Board.query("A", nil, nil, 0)
	check("never-read map without wait: empty rows, fresh false", #r0.rows == 0 and r0.fresh == false and r0.ok == true)
	flush()
	local r1 = Board.query("A", players[1], 40000, 0)
	check("ordering fastest first, ties by userId", r1.rows[1].userId == 2 and r1.rows[2].userId == 4 and r1.rows[3].userId == 1 and r1.rows[4].userId == 3,
		("%d %d %d %d"):format(r1.rows[1].userId, r1.rows[2].userId, r1.rows[3].userId, r1.rows[4].userId))
	check("ranks 1..4", r1.rows[1].rank == 1 and r1.rows[4].rank == 4)
	check("in-server name from the player", r1.rows[1].name == "TwoD" and r1.rows[1].user == "Two", r1.rows[1].name)
	check("others from one name batch", #infoCalls == 1 and #infoCalls[1] == 3, #infoCalls)
	check("name fallback Player", r1.rows[2].name == "Player", r1.rows[2].name)
	check("looked-up name", r1.rows[3].name == "Disp1" and r1.rows[3].user == "user1", r1.rows[3].name)
	check("me = my best + my rank", r1.me.ms == 40000 and r1.me.rank == 1)
	check("fresh after the read", r1.fresh == true)
	check("payload keys", r1.track == "A" and type(r1.rows) == "table" and type(r1.me) == "table")
	local keys = {}
	for k in r1.rows[1] do
		table.insert(keys, k)
	end
	table.sort(keys)
	check("row keys exactly ms,name,rank,user,userId", table.concat(keys, ",") == "ms,name,rank,user,userId", table.concat(keys, ","))
	check("read budget asked with the reserve", budgetArgs[1] and budgetArgs[1].kind == Enum.DataStoreRequestType.GetSortedAsync and budgetArgs[1].reserve == RaceConfig.Board.ReadReserve)
	-- 2. Show limit
	Board.query("Big", nil, nil, 0)
	flush()
	local rb = Board.query("Big", nil, nil, 0)
	check("at most Board.Show rows", #rb.rows == RaceConfig.Board.Show and rb.rows[1].userId == 114, #rb.rows)
	-- 3. cache TTL: no new read before CacheTtl, one after
	local before = topCalls
	Board.query("A", nil, nil, 0)
	flush()
	check("no read inside CacheTtl", topCalls == before, topCalls - before)
	clock += RaceConfig.Board.CacheTtl + 1
	local stale = Board.query("A", nil, nil, 0)
	check("stale list still answered, fresh false", #stale.rows == 4 and stale.fresh == false)
	flush()
	check("one read after CacheTtl", topCalls == before + 1, topCalls - before)
	-- 4. a failed read keeps the old list
	clock += RaceConfig.Board.CacheTtl + 1
	store.fail = true
	Board.query("A", nil, nil, 0)
	flush()
	store.fail = false
	local kept = Board.query("A", nil, nil, 0)
	check("failed read keeps the old list", #kept.rows == 4)
	flush()
	-- 5. budget gating: no read while the budget is at the reserve
	budgetOk.read = false
	local before2 = topCalls
	Board.query("C", nil, nil, 0)
	flush()
	check("no read without budget", topCalls == before2)
	budgetOk.read = true

	-- submits
	local profile = { settings = {}, raceBest = {} }
	local ctx = { svc = function(name: string)
		if name == "DataService" then
			return { get = function()
				return profile
			end, isPersistent = function()
				return true
			end }
		end
		return nil
	end }
	local me = P(5, "Five")
	players = { me, P(2, "Two") }
	clock += 100
	Board.query("A", nil, nil, 0)
	flush() -- fresh A
	local s1 = Board.submit(ctx, me, "A", 45.0004, 5000)
	flush()
	check("first finish: ms, best, no prev", s1.ms == 45000 and s1.best == true and s1.prev == nil, s1.ms)
	check("first finish: rank 3 behind the two 40 s", s1.rank == 3 and s1.record == false, s1.rank)
	check("profile.raceBest set", profile.raceBest.A == 45000)
	check("store written", store.raw.A["5"] == 45000, store.raw.A["5"])
	local q1 = Board.query("A", me, profile.raceBest.A, 0)
	check("cached list shows the new best at once", q1.rows[3].userId == 5 and q1.me.rank == 3)
	local s2 = Board.submit(ctx, me, "A", 46, 5000)
	flush()
	check("slower: no best, prev 45000, rank = board place", s2.best == false and s2.prev == 45000 and s2.rank == 3 and s2.ms == 46000)
	check("slower: profile and store unchanged", profile.raceBest.A == 45000 and store.raw.A["5"] == 45000)
	local s3 = Board.submit(ctx, me, "A", 30, 5000)
	flush()
	check("record: best, rank 1, record", s3.best == true and s3.rank == 1 and s3.record == true and s3.prev == 45000)
	check("record: store 30000", store.raw.A["5"] == 30000)
	local sumKeys = {}
	for k in s3 do
		table.insert(sumKeys, k)
	end
	table.sort(sumKeys)
	check("finish fields best,ms,prev,rank,record", table.concat(sumKeys, ",") == "best,ms,prev,rank,record", table.concat(sumKeys, ","))
	-- too fast for the map
	local s4 = Board.submit(ctx, me, "A", 50, 30000) -- 600 studs/s
	check("too fast: no ms, no best", s4.ms == nil and s4.best == false)
	-- the store keeps the smaller value (another server wrote a faster one)
	store.raw.A["5"] = 20000
	Board.submit(ctx, me, "A", 25, 5000)
	flush()
	check("store keeps the smaller value", store.raw.A["5"] == 20000 and profile.raceBest.A == 25000, store.raw.A["5"])
	-- a map whose list isn't read yet: the new best goes in through the overlay once read
	local s5 = Board.submit(ctx, me, "D", 33, 5000)
	check("unread map: rank nil, record false", s5.rank == nil and s5.record == false and s5.best == true)
	store.raw.D = nil -- the write "lagged": the store doesn't have it yet
	for i = #q, 1, -1 do -- drop the queued write
		table.remove(q, i)
	end
	Board.query("D", nil, nil, 0)
	flush()
	local qd = Board.query("D", me, 33000, 0)
	check("overlay: own new best in the list read later", qd.rows[1] and qd.rows[1].userId == 5 and qd.rows[1].ms == 33000)
	-- write budget: none for 20 tries = no write
	budgetOk.write = false
	Board.submit(ctx, me, "E", 40, 5000)
	flush()
	check("no write without write budget", store.raw.E == nil or store.raw.E["5"] == nil)
	budgetOk.write = true
	-- live mode: a temporary session (not persistent) never writes
	local liveStore = setmetatable({ mode = "live" }, { __index = store })
	Board.setDeps({ store = liveStore })
	setFakes()
	Board.setDeps({ store = liveStore })
	local ctxTemp = { svc = function()
		return { get = function()
			return { settings = {}, raceBest = {} }
		end, isPersistent = function()
			return false
		end }
	end }
	Board.submit(ctxTemp, P(77, "Temp"), "F", 40, 5000)
	flush()
	check("live, temporary session: no store write", store.raw.F == nil)
	Board.setDeps({ store = store })

	-- "*" summary: maps read one at a time in the background
	clock += 1000
	local sum1 = Board.summary({ "A", "B", "G" })
	check("summary first: pending, nothing yet", sum1.pending == true and next(sum1.tracks) == nil and sum1.ok == true)
	flush()
	local sum2 = Board.summary({ "A", "B", "G" })
	check("summary after: A and B records, empty G absent, not pending", sum2.pending == false and sum2.tracks.A and sum2.tracks.B and sum2.tracks.G == nil)
	check("summary record shape", sum2.tracks.A and sum2.tracks.A.userId == 5 and sum2.tracks.A.ms == 20000 and type(sum2.tracks.A.name) == "string", sum2.tracks.A and sum2.tracks.A.ms)
	-- summary under a budget that refuses: still answers from cache, nothing new read, pending
	clock += 1000
	budgetOk.read = false
	local before3 = topCalls
	local sum3 = Board.summary({ "H" })
	flush()
	check("summary without budget: no read, pending", topCalls == before3 and sum3.pending == true)
	budgetOk.read = true

	-- sanitize
	local raw = { ["ok"] = 45000, [("x"):rep(41)] = 45000, low = 500, high = 4000000, bad = "x", [7] = 40000 }
	for i = 1, 70 do
		raw["t" .. i] = 10000 + i
	end
	local s = Board.sanitize(raw)
	local n = 0
	for _ in s do
		n += 1
	end
	check("sanitize: 64 kept, fastest first", n == RaceConfig.Board.MaxProfile and s.t1 == 10001 and s.ok == nil, n)
	check("sanitize: bad keys and values out", s.low == nil and s.high == nil and s.bad == nil and s[7] == nil)
	check("sanitize: nil -> empty table", type(Board.sanitize(nil)) == "table")

	table.insert(results, 1, ("server_board_sim: %d checks, %d fail (warnings %d)"):format(#results, fails, #warnings))
	for _, w in warnings do
		table.insert(results, "  warn: " .. w)
	end
	return table.concat(results, "\n")
end
