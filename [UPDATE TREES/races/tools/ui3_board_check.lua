-- races-ui (races local copy, 2026-11-06): checks RaceController's best-time boards (board / boards / best, the fetch queue,
-- the cache, the retries, "board" / "boards" messages) and the race-start camera calls on the REAL module from disk, with
-- stand-in services, a stand-in Net (scripted RaceBoard replies with a latency) and a fake clock + scheduler: nothing in the
-- place is touched, no remote is called, no instance is made.
-- Run with execute_luau on races.rbxl:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/ui3_board_check.lua", true))()()
-- opts.base = "pushed" checks the last pushed copy.
local HS = game:GetService("HttpService")
local ROOT = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"

local function noop() end
local function signal()
	return { Connect = function() return { Disconnect = noop } end }
end

return function(opts: any?)
	opts = opts or {}
	local base = if opts.base == "pushed" then "pushed/" else "src/"
	local function get(path: string): string
		return (string.gsub(HS:GetAsync(ROOT .. base .. path, true), "\r", ""))
	end
	local rcSrc = get("StarterPlayer/StarterPlayerScripts/Controllers/RaceController.lua")
	local cfgSrc = get("ReplicatedStorage/Shared/Race/RaceUIConfig.lua")

	-- the fake clock + scheduler -----------------------------------------------------------------------------
	local now = 1000
	local sleepers = {}
	local errors = {}
	local function resume(co: thread, ...)
		local ok, err = coroutine.resume(co, ...)
		if not ok then
			table.insert(errors, tostring(err))
		end
	end
	local fakeTask = {}
	function fakeTask.spawn(fn: any, ...)
		local co = if type(fn) == "thread" then fn else coroutine.create(fn)
		resume(co, ...)
		return co
	end
	function fakeTask.defer(fn: any, ...)
		local co = coroutine.create(fn)
		table.insert(sleepers, { co = co, at = now, args = table.pack(...) })
		return co
	end
	function fakeTask.delay(t: number?, fn: any, ...)
		local co = coroutine.create(fn)
		table.insert(sleepers, { co = co, at = now + (t or 0), args = table.pack(...) })
		return co
	end
	function fakeTask.wait(t: number?)
		local co = coroutine.running()
		table.insert(sleepers, { co = co, at = now + (t or 0) })
		coroutine.yield()
		return t or 0
	end
	local function advance(dt: number)
		local target = now + dt
		while true do
			local best, bi = nil, nil
			for i, s in sleepers do
				if s.at <= target and (not best or s.at < best.at) then
					best, bi = s, i
				end
			end
			if not best then
				break
			end
			table.remove(sleepers, bi)
			now = math.max(now, best.at)
			if best.args then
				resume(best.co, table.unpack(best.args, 1, best.args.n))
			else
				resume(best.co)
			end
		end
		now = target
	end

	-- stand-ins ----------------------------------------------------------------------------------------------
	local attrs: { [string]: any } = { RaceTrack = "SkyHalo" }
	local fakePlayer = {
		UserId = 1, Name = "You", DisplayName = "You",
		GetAttribute = function(_, k) return attrs[k] end,
		GetAttributeChangedSignal = function() return signal() end,
		FindFirstChildOfClass = function() return nil end,
	}
	local cfgToken, netToken = { Name = "RaceUIConfig" }, { Name = "Net" }
	local raceFolder = {
		WaitForChild = function(_, n) return if n == "RaceUIConfig" then cfgToken else nil end,
		FindFirstChild = function(_, n) return if n == "RaceUIConfig" then cfgToken else nil end,
	}
	local Shared = {
		WaitForChild = function(_, n) return if n == "Race" then raceFolder elseif n == "Net" then netToken else nil end,
		FindFirstChild = function(_, n) return if n == "Race" then raceFolder elseif n == "Net" then netToken else nil end,
	}
	local hasBoardRemote = true
	local boardRemoteObj = { IsA = function(_, c) return c == "RemoteFunction" end }
	local remotes = {
		FindFirstChild = function(_, n)
			if n == "Race" then
				return {}
			elseif n == "RaceBoard" then
				return if hasBoardRemote then boardRemoteObj else nil
			end
			return nil
		end,
	}
	local RS = {
		WaitForChild = function(_, n) return if n == "Shared" then Shared elseif n == "Remotes" then remotes else nil end,
		FindFirstChild = function(_, n) return if n == "Remotes" then remotes elseif n == "Shared" then Shared else nil end,
	}
	local services = {
		Players = { LocalPlayer = fakePlayer },
		ReplicatedStorage = RS,
		StarterPlayer = { FindFirstChild = function() return nil end },
	}
	local fakeGame = { GetService = function(_, n) return services[n] end }
	local fakeWorkspace = { GetServerTimeNow = function() return now end }
	local fakeOs = { clock = function() return now end, time = os.time, date = os.date }

	-- RaceBoard replies: replies[key] = a list (one a call, the last repeats) or a function(n) -> reply
	local replies: { [string]: any } = {}
	local asks: { { key: string, at: number } } = {}
	local raceListener: any = nil
	local latency = 0.1
	local fakeNet = {
		listen = function(name, fn)
			if name == "Race" then
				raceListener = fn
			end
			return { Disconnect = noop }
		end,
		invoke = function(name, key)
			table.insert(asks, { key = key, at = now })
			fakeTask.wait(latency)
			local r = replies[key]
			local n = 0
			for _, a in asks do
				if a.key == key then
					n += 1
				end
			end
			if type(r) == "function" then
				return r(n)
			elseif type(r) == "table" and #r > 0 then
				return r[math.min(n, #r)]
			end
			return nil
		end,
		send = noop,
		on = noop,
	}
	local cfgFn = assert(loadstring(cfgSrc, "=RaceUIConfig"))
	local RaceUIConfig = cfgFn()
	local function fakeRequire(m: any)
		if m == cfgToken then
			return RaceUIConfig
		elseif m == netToken then
			return fakeNet
		end
		error("unexpected require: " .. tostring(m and m.Name))
	end
	local env = setmetatable({
		game = fakeGame, workspace = fakeWorkspace, os = fakeOs, task = fakeTask, require = fakeRequire,
		script = { Parent = nil, Name = "RaceController" },
		warn = function(...)
			local t = {}
			for i = 1, select("#", ...) do
				t[i] = tostring((select(i, ...)))
			end
			table.insert(errors, "warn: " .. table.concat(t, " "))
		end,
	}, { __index = getfenv() })
	local fn = assert(loadstring(rcSrc, "=RaceController"))
	setfenv(fn, env)
	local RC = fn()

	-- the stand-in screens / profile / camera
	local profileTbl = { settings = {}, raceBest = { SkyHalo = 81000, SkyLoop = 70000 } }
	local stubs = setmetatable({}, { __index = function() return noop end })
	RC.debugUI = { RaceMoments = stubs, RaceHud = stubs, RaceAlerts = stubs, RacesPanel = stubs, UIController = { profile = profileTbl } }
	local camCalls = {}
	RC.debugCamera = { snapForward = function(s) table.insert(camCalls, s) end }
	RC:Init()
	advance(0.05)

	-- a stand-in screen: "re-renders" (asks again) on every board message while open
	local msgs: { { kind: string, data: any, at: number } } = {}
	local openBoard: string? = nil
	local boardsOpen = false
	RC.on(function(kind, data)
		if kind == "board" or kind == "boards" then
			table.insert(msgs, { kind = kind, data = data, at = now })
			if kind == "board" and data == openBoard then
				RC.board(data)
			elseif kind == "boards" and boardsOpen then
				RC.boards()
			end
		end
	end)
	local function count(list: { any }, pred: (any) -> boolean): number
		local n = 0
		for _, v in list do
			if pred(v) then
				n += 1
			end
		end
		return n
	end
	local function asksFor(key: string): number
		return count(asks, function(a) return a.key == key end)
	end
	local function msgsFor(kind: string, key: string?): number
		return count(msgs, function(m) return m.kind == kind and (key == nil or m.data == key) end)
	end
	local function rowsOf(list: { { number } }): { any }
		local rows = {}
		for i, r in list do
			table.insert(rows, { rank = i, userId = r[1], name = "P" .. r[1], user = "p" .. r[1], ms = r[2] })
		end
		return rows
	end
	local out: { [string]: any } = {}
	local ok = true
	local function check(name: string, cond: boolean, detail: any?)
		out[name] = (if cond then "ok" else "FAIL") .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else "")
		if not cond then
			ok = false
		end
	end

	-- 1. first look: nothing yet, one ask, then the list and one "board" message
	replies.SkyHalo = { { ok = true, track = "SkyHalo", rows = rowsOf({ { 7, 75000 }, { 1, 81000 }, { 9, 90000 } }), me = { ms = 81000, rank = 2 }, fresh = true } }
	local d0, f0 = RC.board("SkyHalo")
	check("1a_first_look_nil", d0 == nil and f0 == false)
	check("1b_one_ask_at_once", asksFor("SkyHalo") == 1, asksFor("SkyHalo"))
	advance(0.3)
	local d1, f1 = RC.board("SkyHalo")
	check("1c_list_in", d1 ~= nil and f1 == true and #d1.rows == 3 and d1.rows[1].ms == 75000 and d1.me.rank == 2,
		d1 and (#d1.rows .. " rows, first " .. tostring(d1.rows[1] and d1.rows[1].ms)))
	check("1d_one_message", msgsFor("board", "SkyHalo") == 1, msgsFor("board", "SkyHalo"))
	-- 2. cached for Fresh s; after that asked again, an unchanged fresh list sends no message
	advance(5)
	RC.board("SkyHalo")
	check("2a_cached", asksFor("SkyHalo") == 1, asksFor("SkyHalo"))
	advance(11)
	RC.board("SkyHalo")
	advance(0.3)
	check("2b_asked_after_fresh_s", asksFor("SkyHalo") == 2, asksFor("SkyHalo"))
	check("2c_unchanged_no_message", msgsFor("board", "SkyHalo") == 1, msgsFor("board", "SkyHalo"))

	-- 3. a list the server hasn't read yet: messages and asks every Retry s while the screen is open, then the list
	local t3 = now
	replies.SkyLoop = {
		{ ok = true, track = "SkyLoop", rows = {}, me = {}, fresh = false },
		{ ok = true, track = "SkyLoop", rows = {}, me = {}, fresh = false },
		{ ok = true, track = "SkyLoop", rows = rowsOf({ { 4, 68000 } }), me = { ms = 70000 }, fresh = true },
	}
	openBoard = "SkyLoop"
	RC.board("SkyLoop")
	advance(10)
	local d3, f3 = RC.board("SkyLoop")
	check("3a_three_asks_until_read", asksFor("SkyLoop") == 3, asksFor("SkyLoop"))
	check("3b_messages_until_read", msgsFor("board", "SkyLoop") == 3, msgsFor("board", "SkyLoop"))
	check("3c_list_in", d3 ~= nil and f3 == true and #d3.rows == 1)
	local gaps = {}
	for _, a in asks do
		if a.key == "SkyLoop" then
			table.insert(gaps, string.format("%.2f", a.at - t3))
		end
	end
	out["3d_ask_times"] = table.concat(gaps, " ")
	advance(12)
	check("3e_no_more_asks_when_fresh", asksFor("SkyLoop") == 3, asksFor("SkyLoop"))
	openBoard = nil

	-- 4. a screen that looked once and closed: a list never read is asked again only within Wanted s of that look
	replies.SkyForge = { { ok = true, track = "SkyForge", rows = {}, me = {}, fresh = false } }
	RC.board("SkyForge")
	advance(30)
	check("4a_retries_stop", asksFor("SkyForge") == 3, asksFor("SkyForge"))

	-- 5. two lists asked at once: one ask at a time, Gap s apart
	replies.CityRing = { { ok = true, track = "CityRing", rows = rowsOf({ { 3, 99000 } }), me = {}, fresh = true } }
	replies.CityPark = { { ok = true, track = "CityPark", rows = rowsOf({ { 3, 99500 } }), me = {}, fresh = true } }
	RC.board("CityRing")
	RC.board("CityPark")
	advance(2)
	local aR, aP = nil, nil
	for _, a in asks do
		if a.key == "CityRing" then
			aR = a.at
		elseif a.key == "CityPark" then
			aP = a.at
		end
	end
	check("5a_gap_between_asks", aR ~= nil and aP ~= nil and aP - aR >= RaceUIConfig.Board.Gap - 1e-6,
		if aR and aP then string.format("%.2f s", aP - aR) else "missing")

	-- 6. every map's record: pending -> read -> unchanged
	replies["*"] = {
		{ ok = true, tracks = { SkyHalo = { name = "P7", userId = 7, ms = 75000 } }, pending = true },
		{ ok = true, tracks = { SkyHalo = { name = "P7", userId = 7, ms = 75000 }, CityRing = { name = "P3", userId = 3, ms = 99000 } }, pending = false },
	}
	boardsOpen = true
	RC.boards()
	advance(5)
	local s6, sf6 = RC.boards()
	check("6a_summary_read", s6 ~= nil and sf6 == true and s6.tracks.CityRing ~= nil and s6.pending == false)
	check("6b_messages", msgsFor("boards") == 2, msgsFor("boards"))
	boardsOpen = false
	advance(16)
	RC.boards()
	advance(0.5)
	check("6c_unchanged_no_message", msgsFor("boards") == 2 and asksFor("*") == 3, msgsFor("boards") .. " msgs, " .. asksFor("*") .. " asks")

	-- 7. bad replies: no message, no error, asked again
	replies.SkyCoaster = { "garbage", { ok = false }, { ok = true, track = "SkyCoaster", rows = { { ms = "x" }, { rank = 2, userId = 5, name = "A", ms = 81000 } }, me = {}, fresh = true } }
	openBoard = "SkyCoaster"
	RC.board("SkyCoaster")
	advance(10)
	local d7 = RC.board("SkyCoaster")
	check("7a_bad_rows_dropped", d7 ~= nil and #d7.rows == 1 and d7.rows[1].userId == 5, d7 and #d7.rows)
	check("7b_asked_until_good", asksFor("SkyCoaster") == 3, asksFor("SkyCoaster"))
	openBoard = nil
	-- more than ten rows: ten kept, by rank
	local many = {}
	for i = 12, 1, -1 do
		table.insert(many, { rank = i, userId = 100 + i, name = "R" .. i, user = "r" .. i, ms = 60000 + i * 100 })
	end
	replies.SkyStratos = { { ok = true, track = "SkyStratos", rows = many, me = {}, fresh = true } }
	RC.board("SkyStratos")
	advance(1)
	local d8 = RC.board("SkyStratos")
	check("7c_ten_rows_by_rank", d8 ~= nil and #d8.rows == 10 and d8.rows[1].rank == 1 and d8.rows[10].rank <= 12,
		d8 and (#d8.rows .. " rows, first rank " .. d8.rows[1].rank))

	-- 8. no RaceBoard remote: nothing asked, nothing breaks
	hasBoardRemote = false
	local before = #asks
	local d9 = RC.board("SkySpiral")
	advance(20)
	check("8a_no_remote_no_ask", #asks == before and d9 == nil and RC.board("SkySpiral") == nil)
	hasBoardRemote = true

	-- 9. a finish with a new best: my best at once, the lists asked again at the next look
	local asksHalo = asksFor("SkyHalo")
	advance(1)
	raceListener("finish", { pos = 1, time = 74.9, ms = 74900, best = true, prev = 81000, record = true, rank = 1 })
	check("9a_best_from_finish", RC.best("SkyHalo") == 74900, RC.best("SkyHalo"))
	check("9b_profile_best_elsewhere", RC.best("SkyLoop") == 70000 and RC.best("CityPark") == nil)
	replies.SkyHalo = { { ok = true, track = "SkyHalo", rows = rowsOf({ { 1, 74900 }, { 7, 75000 } }), me = { ms = 74900, rank = 1 }, fresh = true } }
	RC.board("SkyHalo")
	advance(0.5)
	check("9c_asked_again_after_best", asksFor("SkyHalo") == asksHalo + 1, asksFor("SkyHalo") - asksHalo)
	local d10 = RC.board("SkyHalo")
	check("9d_new_list_message", d10 ~= nil and d10.rows[1].ms == 74900 and msgsFor("board", "SkyHalo") == 2, msgsFor("board", "SkyHalo"))
	profileTbl.raceBest.SkyHalo = 74000
	check("9e_lower_profile_best_wins", RC.best("SkyHalo") == 74000, RC.best("SkyHalo"))
	local keyBefore = RC.bestKey()
	raceListener("finish", { pos = 2, time = 80, ms = 80000, best = false })
	check("9f_not_a_best_keeps", RC.best("SkyHalo") == 74000 and RC.bestKey() == keyBefore)

	-- 10. the camera at the race start
	raceListener("grid", { goAt = now + 2.5, track = "SkyHalo" })
	raceListener("go", { at = now })
	raceListener("grid", { track = "SkyHalo" })
	raceListener("grid", { goAt = now + 30, track = "SkyHalo" })
	local cs = {}
	for _, s in camCalls do
		table.insert(cs, string.format("%.2f", s))
	end
	out["10_camera_calls"] = table.concat(cs, " ")
	check("10a_grid_until_go", math.abs((camCalls[1] or 0) - 2.8) < 0.01)
	check("10b_go", math.abs((camCalls[2] or 0) - RaceUIConfig.Time.CameraGo) < 0.01)
	check("10c_grid_no_goAt", math.abs((camCalls[3] or 0) - (RaceUIConfig.Time.GridHoldFallback + RaceUIConfig.Time.CameraHoldExtra)) < 0.01)
	check("10d_grid_capped", math.abs((camCalls[4] or 0) - RaceUIConfig.Time.CameraHoldMax) < 0.01)

	out.errors = if #errors == 0 then "none" else table.concat(errors, " | ")
	out.asks = #asks
	out.base = base
	out.ALL_OK = ok and #errors == 0
	return out
end
