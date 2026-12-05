-- RUN FOR REWARDS by code: the REAL Shared/AdminAbuse/RunRules and Lib/AdminRun from disk, the real ChaseConfig and Config of this Studio, on fake
-- players, a fake chase, fake data and a fake clock. Edit mode, nothing in the place touched. Checks the rules and the money, never how a chase plays.
-- Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/reward_run_sim.lua", true))()()
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/src/"

local function source(path)
	return (string.gsub(HS:GetAsync(BASE .. path .. ".luau", true), "\r", ""))
end

local function noop() end

return function()
	local fails, oks, notes = {}, 0, {}
	local current = ""
	local function ok(cond, label, detail)
		if cond then
			oks += 1
		else
			table.insert(fails, current .. ": " .. label .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
		end
	end

	-- A Studio without the game (11-07: the [TEST] Studio closed, the main one in the user's test): a stand-in ReplicatedStorage, never parented,
	-- with the main game's Config and ChaseConfig from disk (src\Shared) and mine
	if not (RS:FindFirstChild("Shared") and RS.Shared:FindFirstChild("ChaseConfig") and RS.Shared:FindFirstChild("AdminAbuse")) then
		local MAIN = "http://127.0.0.1:58761/src/Shared/"
		local root = Instance.new("Folder")
		root.Name = "ReplicatedStorage"
		local shared = Instance.new("Folder")
		shared.Name = "Shared"
		shared.Parent = root
		local aa = Instance.new("Folder")
		aa.Name = "AdminAbuse"
		aa.Parent = shared
		local function mod(parent, name, url)
			local m = Instance.new("ModuleScript")
			m.Name = name
			m.Source = (string.gsub(HS:GetAsync(url, true), "\r", ""))
			m.Parent = parent
		end
		mod(shared, "Config", MAIN .. "Config.lua")
		mod(shared, "ChaseConfig", MAIN .. "ChaseConfig.lua")
		mod(aa, "Config", BASE .. "ReplicatedStorage/Shared/AdminAbuse/Config.luau")
		mod(aa, "RunRules", BASE .. "ReplicatedStorage/Shared/AdminAbuse/RunRules.luau")
		RS = root :: any
		table.insert(notes, "no game in this Studio: main's Config and ChaseConfig from disk (src\\Shared)")
	end
	-- the real modules, from disk where they're mine. The game's own from this Studio's sources as they are now (edit mode's require keeps the first copy
	-- it loaded for the whole session, so after a push it would still hand back the old one)
	local function fromStudio(mod: ModuleScript, env: { [string]: any })
		local okE, text = pcall(function()
			return game:GetService("ScriptEditorService"):GetEditorSource(mod)
		end)
		local chunk = assert(loadstring(if okE and text and text ~= "" then text else mod.Source, "=" .. mod.Name))
		setfenv(chunk, setmetatable(env, { __index = getfenv(0) }))
		return chunk()
	end
	local GameConfig = fromStudio(RS.Shared.Config, { script = RS.Shared.Config })
	local CC = fromStudio(RS.Shared.ChaseConfig, {
		script = RS.Shared.ChaseConfig,
		require = function(m) if m == RS.Shared.Config then return GameConfig end return require(m) end,
	})
	local function loadMod(path, name, extra)
		local chunk = assert(loadstring(source(path), name))
		local env = setmetatable(extra or {}, { __index = getfenv(0) })
		setfenv(chunk, env)
		return chunk()
	end
	local Config = loadMod("ReplicatedStorage/Shared/AdminAbuse/Config", "Config", { script = { Parent = RS.Shared.AdminAbuse } })
	local RunRules = loadMod("ReplicatedStorage/Shared/AdminAbuse/RunRules", "RunRules", {
		script = { Parent = { WaitForChild = function() return "Config" end } },
		require = function(m) if m == "Config" then return Config end return require(m) end,
	})
	local R = Config.Run

	-------------------------------------------------------------------------------------------
	current = "the marks"
	do
		local last, lastCash, whole, grows = 0, 0, true, true
		local paintOnly, crateOnly = true, true
		for i, m in R.Marks do
			whole = whole and m.at % 60 == 0 and m.at > last
			if m.paint then
				-- the paint's mark: the paint alone since 11-06 (user: "Drop the $50K"), and the last one
				paintOnly = paintOnly and (m.cash or 0) == 0 and i == #R.Marks
			elseif m.crate then
				-- a crate mark: its crate alone since 11-06 (user: "Crate only")
				crateOnly = crateOnly and (m.cash or 0) == 0
			else
				grows = grows and (m.cash or 0) > lastCash
				lastCash = m.cash or 0
			end
			last = m.at
		end
		ok(whole, "every mark on a whole minute, in order")
		ok(grows, "the cash rewards only grow")
		ok(crateOnly, "a crate mark gives its crate and no cash")
		ok(paintOnly, "the paint's mark is the last and pays no cash")
		ok(R.Marks[#R.Marks].at == R.Total and R.Marks[#R.Marks].paint == true, "the last at the bar's end, with the paint")
		local gaps = {}
		for i = 2, #R.Marks do
			table.insert(gaps, (R.Marks[i].at - R.Marks[i - 1].at) / 60)
		end
		local closer = true
		for i = 2, #gaps do
			closer = closer and gaps[i] >= gaps[i - 1]
		end
		ok(closer, "close together first, further apart later", table.concat(gaps, " "))
		local total, crates = 0, {}
		for _, m in R.Marks do
			total += m.cash or 0
			if m.crate then
				crates[m.crate] = (crates[m.crate] or 0) + 1
			end
		end
		table.insert(notes, string.format("marks at %s min; all of them: $%d, %d Street, %d Pro crates, the paint", (function()
			local t = {}
			for _, m in R.Marks do
				table.insert(t, tostring(m.at // 60))
			end
			return table.concat(t, ", ")
		end)(), total, crates.Street or 0, crates.Pro or 0))
		ok(#R.Stages == #R.Marks, "a cop stage for every go between marks", #R.Stages)
		ok(RunRules.marksPassed(59.9) == 0 and RunRules.marksPassed(60) == 1 and RunRules.marksPassed(R.Total) == #R.Marks, "marks passed by time")
	end

	-------------------------------------------------------------------------------------------
	current = "the cars"
	local cars = {
		{ "stock", {}, {} },
		{ "Speed 3 + Sport, Handling 3, JETS 3", { Speed = 3, Handling = 3, Boost = 3 }, { Engine = "Sport" } },
		{ "every upgrade, stock engine", { Speed = 5, Handling = 5, Boost = 5 }, {} },
		{ "every upgrade + Race", { Speed = 5, Handling = 5, Boost = 5 }, { Engine = "Race" } },
		{ "every upgrade + Hyper (max)", { Speed = 5, Handling = 5, Boost = 5 }, { Engine = "Hyper" } },
		{ "every upgrade + Aurora", { Speed = 5, Handling = 5, Boost = 5 }, { Engine = "Aurora" } },
	}
	local powers = {}
	for i, c in cars do
		local st = GameConfig.stats(c[2], c[3], 0)
		powers[i] = { name = c[1], power = RunRules.power(st), top = st.topSpeed, boost = st.boostSeconds }
	end
	ok(powers[1].power == 0, "stock is 0", powers[1].power)
	ok(math.abs(powers[#powers].power - 1) < 1e-6, "everything with Aurora is 1", powers[#powers].power)
	local rising = true
	for i = 2, #powers do
		rising = rising and powers[i].power >= powers[i - 1].power
	end
	ok(rising, "more car, more power")

	-------------------------------------------------------------------------------------------
	current = "the cops"
	do
		local n = CC.MaxHeat
		local okLists, okLevels, okMoney, okMark, okCache, okUnits, okTop = true, true, true, true, true, true, true
		local prevTop, prevUnits = 0, 0
		for stage = 0, #R.Stages - 1 do
			local d, name = RunRules.difficulty(CC, stage, 1)
			local row = R.Stages[stage + 1]
			okLevels = okLevels and CC.level(d, 1e6) == 1 and CC.ramp(d, 1e6) == 0
			okMoney = okMoney and d.Fine == 0 and d.Earn.PerSecond == 0
			okMark = okMark and d.AdminRun == stage + 1 and name == row.from[1]
			okCache = okCache and (RunRules.difficulty(CC, stage, 1)) == d
			-- (an `own` stage plays its mode as the game does: its own cops, speed and catch-up at that level)
			local base = CC.Difficulty[row.from[1]]
			local lv = row.from[2]
			local wantUnits = if row.own then base.Units[lv] else row.units
			local wantTop = if row.own then base.TopSpeed[lv] else row.top
			local wantCatch = if row.own then base.CatchUpBoost else row.catchUp
			okUnits = okUnits and d.Units[1] == wantUnits and d.Units[1] >= prevUnits
			okTop = okTop and d.TopSpeed[1] == wantTop and d.TopSpeed[1] > prevTop and d.CatchUpBoost == wantCatch
			okLevels = okLevels and d.StockSteps == nil and d.Overtime == nil
			prevTop, prevUnits = d.TopSpeed[1], d.Units[1]
			for _, key in { "Units", "TopSpeed", "Accel", "TrafficAwareness", "RadioPing" } do
				local list = d[key]
				if type(list) == "table" then
					for i = 2, n do
						okLists = okLists and list[i] == list[1]
					end
				end
			end
			if d.Oncoming and d.Oncoming.Count then
				for i = 2, n do
					okLists = okLists and d.Oncoming.Count[i] == d.Oncoming.Count[1]
				end
			end
		end
		ok(okLevels, "the chase never escalates by itself, no time ramp, no stock-car steps or per-minute cops: the stage does")
		ok(okMoney, "no fine, no pot")
		ok(okMark, "the run's own table, the mode named")
		ok(okCache, "one table per stage and car, kept")
		ok(okUnits, "cops: the first minute as the mode's own, more each stage")
		ok(okTop, "faster each stage")
		ok(okLists, "every per-level list held at one value")
		-- the first minute is plain NORMAL, as the game plays it (user 11-06: "like regular medium mode for first minute")
		local s0 = RunRules.difficulty(CC, 0, 1)
		local N = CC.Difficulty.Normal
		ok(R.Stages[1].own == true and s0.Units[1] == N.Units[1] and s0.TopSpeed[1] == N.TopSpeed[1] and s0.CatchUpBoost == N.CatchUpBoost, "the first minute: NORMAL's own cops, speed and catch-up", s0.Units[1] .. " cops at " .. s0.TopSpeed[1])
		ok(math.abs(s0.PullOver.Hold - N.PullOver.Hold) < 1e-6 and s0.PullOver.DoorWait == N.PullOver.DoorWait and s0.PullOver.RunTime == N.PullOver.RunTime, "and NORMAL's caught bar", s0.PullOver.Hold)
		local weak0 = RunRules.difficulty(CC, 0, 0)
		ok(weak0.Units[1] == s0.Units[1] and weak0.PullOver.Hold == s0.PullOver.Hold, "the same for every car in the first minute", weak0.Units[1])
		local s1, weak1 = RunRules.difficulty(CC, 1, 1), RunRules.difficulty(CC, 1, 0)
		ok(weak1.Units[1] == s1.Units[1] + R.WeakUnits, "from the first mark a stock car gets more cops", weak1.Units[1])
		-- the time to pull you out (Config.Run.Bar, user 11-06: "make the timer to pull out player initially slower, obviously it should scale up lots
		-- especially for default car"): hold + the officer's run + his wait at the door, against the stage's own mode at its level
		local function whole(d)
			return d.PullOver.Hold + (d.PullOver.RunTime or 0.5) + (d.PullOver.DoorWait or 0)
		end
		local function gameWhole(stage)
			local row = R.Stages[stage + 1]
			local P = CC.Difficulty[row.from[1]].PullOver
			return P.Hold + (P.RunTime or 0.5) + (P.DoorWait or 0)
		end
		ok(math.abs(whole(s1) - gameWhole(1) * R.Bar.maxed[2]) < 1e-6 and math.abs(whole(weak1) - gameWhole(1) * R.Bar.stock[2]) < 1e-6, "from the first mark: slower than the game's", string.format("%.2f s (the game's %.2f)", whole(s1), gameWhole(1)))
		local lastStage = #R.Stages - 1
		local sL, wL = RunRules.difficulty(CC, lastStage, 1), RunRules.difficulty(CC, lastStage, 0)
		ok(whole(wL) < whole(sL) and math.abs(whole(wL) - gameWhole(lastStage) * R.Bar.stock[#R.Stages]) < 1e-6, "by the last stage far quicker, a stock car quickest", string.format("stock %.2f s, maxed %.2f s", whole(wL), whole(sL)))
		local okDown, prevW = true, math.huge
		local bars = {}
		for stage = 1, lastStage do
			local w = whole(RunRules.difficulty(CC, stage, 0))
			okDown = okDown and w <= prevW + 1e-6
			prevW = w
			table.insert(bars, string.format("%.2f/%.2f", w, whole(RunRules.difficulty(CC, stage, 1))))
		end
		ok(okDown, "a stock car's time to pull out never longer from one stage to the next")
		table.insert(notes, "time to pull out by stage 1-" .. lastStage .. " (stock/maxed, s): " .. table.concat(bars, " "))
		-- the first minute (Config.Run.Opening, user 11-06: "First 30s of the chase police spawn but far away -> 30s after that its very easy they still dont get you")
		local o1, o2 = RunRules.difficulty(CC, 0, 1, 10), RunRules.difficulty(CC, 0, 0, 45)
		ok(o1.RunGentle and o1.RunGentle.Gap == R.Opening[1].gap and o2.RunGentle and o2.RunGentle.Gap == R.Opening[2].gap and o1 ~= o2, "the first minute: far for 30 s, then close", string.format("%s then %s studs", tostring(o1.RunGentle and o1.RunGentle.Gap), tostring(o2.RunGentle and o2.RunGentle.Gap)))
		ok(RunRules.difficulty(CC, 1, 1, 70).RunGentle == nil and o1.EarlyUnits == nil and s1.EarlyUnits == nil, "from the first mark the cops as the stage says (no gentle, no 1-cop start)")
		ok(CC.FirstChase ~= nil and CC.FirstChase.BarCap < 1, "the game's first-ever-chase rules there (the bar never full)", CC.FirstChase and CC.FirstChase.BarCap)
		ok(N.Units[1] == 2 and N.TopSpeed[1] == 90 and N.StockSteps ~= nil, "the game's own tables untouched")
		-- when the cops can pass you to block: the first stage whose top speed is over the car's (BOOST aside), and its minute
		local rows = {}
		for _, p in powers do
			local caughtUp = nil
			for stage = 0, #R.Stages - 1 do
				local d = RunRules.difficulty(CC, stage, p.power)
				if d.TopSpeed[1] >= p.top and not caughtUp then
					caughtUp = stage
				end
			end
			local minute = if caughtUp then (if caughtUp == 0 then 0 else R.Marks[caughtUp].at // 60) else nil
			local last = RunRules.difficulty(CC, #R.Stages - 1, p.power)
			table.insert(rows, string.format("%s: power %.2f, top %.0f; cops as fast %s; at the last stage %d cops at %d (margin %+d)", p.name, p.power, p.top,
				if minute then "from " .. minute .. ":00" else "never", last.Units[1], last.TopSpeed[1], math.floor(p.top - last.TopSpeed[1])))
			p.caughtUp = caughtUp
		end
		for _, r in rows do
			table.insert(notes, r)
		end
		ok(powers[1].caughtUp ~= nil and powers[1].caughtUp <= 3, "stock: cops as fast as it by 5:00", powers[1].caughtUp)
		ok(powers[5].caughtUp == nil and powers[6].caughtUp == nil, "max and Aurora: never slower than the cops")
		ok(powers[6].top - RunRules.difficulty(CC, #R.Stages - 1, 1).TopSpeed[1] > powers[5].top - RunRules.difficulty(CC, #R.Stages - 1, powers[5].power).TopSpeed[1], "Aurora's margin over the last cops bigger than Hyper's")
	end

	-------------------------------------------------------------------------------------------
	-- the server's run, on fakes
	local clock, serverNow = 0, 1000
	local function fakePlayer(id)
		local attrs = {}
		local p = { UserId = id, Name = "P" .. id, Parent = true }
		function p:GetAttribute(k) return attrs[k] end
		function p:SetAttribute(k, v) attrs[k] = v end
		p.attrs = attrs
		return p
	end
	local players = {}
	local chase = { heat = {}, chased = {}, started = 0, ended = 0, d = {}, pos = {} }
	function chase:heatOf(p) return self.heat[p] or 0 end
	function chase:isChased(p) return (self.heat[p] or 0) > 0 and self.chased[p] ~= false end
	function chase:bodyOf(p) return self.pos[p] and { Position = self.pos[p] } or nil end
	function chase:startChase(p, name)
		if (self.heat[p] or 0) > 0 then return false end
		self.heat[p] = 1
		self.started += 1
		self.d[p] = self.override and self.override(p) or CC.Difficulty[name]
		return true
	end
	function chase:difficultyOf(p) return if (self.heat[p] or 0) > 0 then self.d[p] else nil end
	function chase:setMode(p, mode, fromProfile)
		if mode == "None" and (self.heat[p] or 0) > 0 then
			self.heat[p] = 0
			self.ended += 1
		end
	end
	local profiles, cash, crates, pushes = {}, {}, {}, 0
	local data = {}
	function data:get(p) return profiles[p] end
	function data:stats(p) return GameConfig.stats(profiles[p] and profiles[p].levels, profiles[p] and profiles[p].equipped, 0) end
	function data:addCash(p, n) cash[p] = (cash[p] or 0) + n end
	function data:push() pushes += 1 end
	local shop = {}
	function shop:giveCrate(p, id, n) crates[p] = (crates[p] or 0) + (n or 1) end
	local police = { stunt = false }
	function police:isStuntAt() return self.stunt end
	local fired = {}
	local net = { fire = function(p, ev, kind, data) table.insert(fired, { p = p, kind = kind, data = data }) end }
	local fakeGame = {
		GetService = function(_, n)
			if n == "Players" then
				return { GetPlayers = function() return players end }
			elseif n == "RunService" then
				return { Heartbeat = { Connect = function() return { Disconnect = noop } end } }
			elseif n == "ReplicatedStorage" then
				return RS
			end
			return game:GetService(n)
		end,
	}
	local Run = loadMod("ServerScriptService/Lib/AdminRun", "AdminRun", {
		game = fakeGame,
		require = function(m)
			if m == RS.Shared.AdminAbuse.Config then return Config end
			if m == RS.Shared.AdminAbuse:FindFirstChild("RunRules") then return RunRules end
			if m == RS.Shared.ChaseConfig then return CC end
			if m == RS.Shared.Config then return GameConfig end
			return require(m)
		end,
	})
	Run.now = function() return serverNow end
	Run.clock = function() return clock end
	Run.bind({ chase = chase, data = data, shop = shop, police = police, net = net })
	local function steps(seconds, moving, p)
		local n = math.floor(seconds / R.Tick + 0.5)
		for _ = 1, n do
			clock += R.Tick
			serverNow += R.Tick
			if moving then
				for _, pl in players do
					local v = chase.pos[pl] or Vector3.zero
					chase.pos[pl] = v + Vector3.new(moving * R.Tick, 0, 0)
				end
			end
			Run.step(R.Tick)
		end
	end

	current = "the run on this server"
	do
		local a = fakePlayer(1)
		players = { a }
		profiles[a] = { levels = {}, equipped = {}, owned = { Paint = {} } }
		chase.pos[a] = Vector3.zero
		Run.start("run1", serverNow + R.Window)
		ok(Run.active() and a:GetAttribute("AdminRun") == true, "everyone here is in it")
		steps(5, 60)
		ok(chase.started == 0, "no chase until their client is ready")
		Run.ready(a, true)
		steps(1, 60)
		ok(chase.started == 1 and chase:heatOf(a) == 1, "then a chase, whatever their police mode")
		local d = chase:difficultyOf(a)
		ok(d and d.AdminRun == 1 and d.Units[1] == CC.Difficulty.Normal.Units[1], "by the run's stage 0 table: NORMAL's own cops, stock car too", d and d.Units[1])
		steps(10, 0)
		ok((a:GetAttribute("RunTime") or 0) <= 1 + (R.SlowGrace or 0), "parked: the bar stops (after SlowGrace s of grace)", a:GetAttribute("RunTime"))
		police.stunt = true
		local beforeStunt = a:GetAttribute("RunTime") or 0
		steps(10, 60)
		ok((a:GetAttribute("RunTime") or 0) == beforeStunt, "on a stunt piece: it doesn't either", (a:GetAttribute("RunTime") or 0) - beforeStunt)
		police.stunt = false
		steps(65, 60)
		ok(a:GetAttribute("RunPaid") == 1 and cash[a] == R.Marks[1].cash, "1:00 pays the first mark", a:GetAttribute("RunPaid"))
		ok(Run.state(a).stage == 1, "and the cops go up a stage", Run.state(a).stage)
		ok(profiles[a].adminRun and profiles[a].adminRun.id == "run1" and profiles[a].adminRun.paid == 1, "saved in the profile")
		steps(R.Marks[2].at - math.floor(Run.state(a).time) + 3, 60) -- (by the marks' own times: 10 minutes since 11-06, they were 30)
		ok(a:GetAttribute("RunPaid") == 2, "the second mark the second", a:GetAttribute("RunPaid"))
		-- not cuffed while the officer has them
		a:SetAttribute("Cuffed", true)
		local t0 = Run.state(a).time
		steps(5, 60)
		ok(Run.state(a).time == t0, "cuffed: no time")
		a:SetAttribute("Cuffed", nil)
		-- leaving and coming back mid-run: the bar from 0, what was paid remembered
		Run.leave(a)
		ok(a:GetAttribute("AdminRun") == nil and chase:heatOf(a) == 0, "leaving: out of it, its chase ended")
		Run.join(a)
		ok(a:GetAttribute("RunPaid") == 2 and Run.state(a).time == 0, "back: what it was paid is remembered, the bar from 0")
		Run.ready(a, true)
		steps(1, 60)
		local cashBefore = cash[a]
		steps(R.Marks[2].at + 20, 60) -- (past the two it was paid for, short of the third)
		ok(cash[a] == cashBefore, "the marks it passes again don't pay again", cash[a] - cashBefore)
		steps(R.Marks[3].at - math.floor(Run.state(a).time) + 3, 60)
		ok(a:GetAttribute("RunPaid") == 3 and crates[a] == 1 and cash[a] == cashBefore + (R.Marks[3].cash or 0), "a new mark does (the third: its crate)", a:GetAttribute("RunPaid"))
		-- caught: one go, that's it
		chase.heat[a] = 0
		local startedBefore = chase.started
		steps(5, 60)
		ok(Run.state(a).done and a:GetAttribute("AdminRun") == nil and a:GetAttribute("RunOver") == "caught", "caught: their run is over", a:GetAttribute("RunOver"))
		ok(chase.started == startedBefore and chase:heatOf(a) == 0, "no new chase")
		ok(a:GetAttribute("RunPaid") == 3 and cash[a] == cashBefore + (R.Marks[3].cash or 0), "what it paid stays theirs")
		ok(profiles[a].adminRun and profiles[a].adminRun.done == true and profiles[a].adminRun.paid == 3, "saved as over")
		Run.leave(a)
		Run.join(a)
		ok(a:GetAttribute("AdminRun") == nil and Run.state(a).done, "rejoining doesn't start it again")
		-- another player all the way to the end
		local c = fakePlayer(3)
		players = { a, c }
		profiles[c] = { levels = {}, equipped = {}, owned = { Paint = {} } }
		chase.pos[c] = Vector3.zero
		Run.join(c)
		Run.ready(c, true)
		steps(R.Total + 5, 80)
		ok(profiles[c].owned.Paint[R.PaintId] == true and profiles[a].owned.Paint[R.PaintId] == nil, "the exclusive paint: theirs, not the one caught")
		ok(Run.state(c).paid == #R.Marks and Run.state(c).done and c:GetAttribute("RunOver") == "done", "every mark paid, that run over for them")
		ok(c:GetAttribute("AdminRun") == nil and chase:heatOf(c) == 0, "its chase ended, out of the run")
		local paints = 0
		for _, f in fired do
			if f.kind == "runPaid" and f.data.paint then
				paints += 1
			end
		end
		ok(paints == 1, "told once", paints)
		local totalCash = 0
		for _, m in R.Marks do
			totalCash += m.cash or 0
		end
		ok(cash[c] == totalCash, "every mark's cash once, no more", cash[c])
		ok(Run.difficultyFor(c) == nil, "no run table for them now")
		-- another player, the window ends
		local b = fakePlayer(2)
		players = { a, b, c }
		profiles[b] = { levels = { Speed = 5, Handling = 5, Boost = 5 }, equipped = { Engine = "Aurora" }, owned = { Paint = {} } }
		chase.pos[b] = Vector3.zero
		Run.join(b)
		Run.ready(b, true)
		steps(2, 60)
		local db = chase:difficultyOf(b)
		ok(db and db.Units[1] == CC.Difficulty.Normal.Units[1], "a full car: NORMAL's own cops", db and db.Units[1])
		serverNow += R.Window
		steps(1, 60)
		ok(not Run.active() and b:GetAttribute("AdminRun") == nil and chase:heatOf(b) == 0, "the hour's over: the run ends, its chases end, no fine")
		ok(chase.ended >= 2, "ended, not caught", chase.ended)
		-- a new run: last run's marks don't count
		Run.start("run2", serverNow + R.Window)
		ok(b:GetAttribute("AdminRun") == true and a:GetAttribute("AdminRun") == true and a:GetAttribute("RunPaid") == 0, "a new run: everyone from nothing")
		Run.stop()
		ok(a:GetAttribute("AdminRun") == nil and not Run.active(), "STOP")
		-- with a film here: nobody's in until their film's over
		Run.start("run3", serverNow + R.Window, true)
		ok(Run.active() and a:GetAttribute("AdminRun") == nil and b:GetAttribute("AdminRun") == nil, "a film playing: nobody in yet")
		Run.join(b)
		ok(b:GetAttribute("AdminRun") == true and a:GetAttribute("AdminRun") == nil, "in as their film ends")
		Run.joinAll()
		ok(a:GetAttribute("AdminRun") == true, "the rest as the film's time is over")
		Run.stop()
	end

	return { passed = oks, failed = #fails, fails = fails, notes = notes }
end
