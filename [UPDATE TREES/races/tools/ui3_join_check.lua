-- races-ui (races local copy, 2026-11-06, fourth pass): checks, on the REAL modules from disk with stand-ins and a fake clock
-- (nothing in the place touched, no remote called, no instance made):
--   * RaceController's opt-in scheduled races (join / joined / joinedAt / joinNoText / modeChanged, the "soon" / "joinNo" /
--     "finish" / "end" messages, the missing-remote guard);
--   * Hud's race winnings hold (Hud:cashTarget / holdCash / releaseCash / heldCash: no "+$x" pop for held winnings, the
--     balance back to where it was, a HUD rebuilt in between, the safety expiries).
-- Run with execute_luau on races.rbxl:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/ui3_join_check.lua", true))()()
-- opts.base = "pushed" checks the last pushed copies.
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
	local out: { [string]: any } = {}
	local ok = true
	local function check(name: string, cond: boolean, detail: any?)
		out[name] = (if cond then "ok" else "FAIL") .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else "")
		if not cond then
			ok = false
		end
	end
	local errors = {}

	-- the fake clock + scheduler ----------------------------------------------------------------------------
	local now = 5000
	local sleepers = {}
	local function resume(co: thread, ...)
		local okR, err = coroutine.resume(co, ...)
		if not okR then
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
			for i, sl in sleepers do
				if sl.at <= target and (not best or sl.at < best.at) then
					best, bi = sl, i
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
	local fakeOs = { clock = function() return now end, time = os.time, date = os.date }
	local function warnTo(...)
		local t = {}
		for i = 1, select("#", ...) do
			t[i] = tostring((select(i, ...)))
		end
		table.insert(errors, "warn: " .. table.concat(t, " "))
	end

	---------------------------------------------------------------------------------------------------------------
	-- RaceController
	---------------------------------------------------------------------------------------------------------------
	local attrs: { [string]: any } = { ClientMode = "Driving" }
	local fakePlayer = {
		UserId = 1, Name = "You", DisplayName = "You",
		GetAttribute = function(_, k) return attrs[k] end,
		GetAttributeChangedSignal = function() return signal() end,
		FindFirstChildOfClass = function() return nil end,
	}
	local stateAttrs: { [string]: any } = { NextAt = now + 400, NextTrack = "SkyHalo" }
	local raceStateFolder = { GetAttribute = function(_, k) return stateAttrs[k] end }
	local cfgToken, netToken, rcfgToken = { Name = "RaceUIConfig" }, { Name = "Net" }, { Name = "RaceConfig" }
	local raceFolder = {
		WaitForChild = function(_, n) return if n == "RaceUIConfig" then cfgToken elseif n == "RaceConfig" then rcfgToken else nil end,
		FindFirstChild = function(_, n) return if n == "RaceUIConfig" then cfgToken elseif n == "RaceConfig" then rcfgToken else nil end,
	}
	local Shared = {
		WaitForChild = function(_, n) return if n == "Race" then raceFolder elseif n == "Net" then netToken else nil end,
		FindFirstChild = function(_, n) return if n == "Race" then raceFolder elseif n == "Net" then netToken else nil end,
	}
	local remoteNames: { [string]: boolean } = { Race = true, RaceBoard = true, RaceJoin = true }
	local remotes = {
		FindFirstChild = function(_, n)
			return if remoteNames[n] then { Name = n, IsA = function(_, c) return c == "RemoteFunction" or c == "RemoteEvent" end } else nil
		end,
	}
	local RS = {
		WaitForChild = function(_, n) return if n == "Shared" then Shared elseif n == "Remotes" then remotes else nil end,
		FindFirstChild = function(_, n)
			return if n == "Remotes" then remotes elseif n == "Shared" then Shared elseif n == "RaceState" then raceStateFolder else nil
		end,
	}
	local services = {
		Players = { LocalPlayer = fakePlayer },
		ReplicatedStorage = RS,
		StarterPlayer = { FindFirstChild = function() return nil end },
	}
	local sends: { string } = {}
	local raceListener: any = nil
	local fakeNet = {
		listen = function(name, fn)
			if name == "Race" then
				raceListener = fn
			end
			return { Disconnect = noop }
		end,
		send = function(name, ...)
			local t = { name }
			for i = 1, select("#", ...) do
				table.insert(t, tostring((select(i, ...))))
			end
			table.insert(sends, table.concat(t, " "))
		end,
		invoke = function() return nil end,
	}
	local RaceUIConfig = assert(loadstring(get("ReplicatedStorage/Shared/Race/RaceUIConfig.lua"), "=RaceUIConfig"))()
	local RaceConfig = assert(loadstring(get("ReplicatedStorage/Shared/Race/RaceConfig.lua"), "=RaceConfig"))()
	local function fakeRequire(m: any)
		if m == cfgToken then
			return RaceUIConfig
		elseif m == rcfgToken then
			return RaceConfig
		elseif m == netToken then
			return fakeNet
		end
		error("unexpected require: " .. tostring(m and m.Name))
	end
	local env = setmetatable({
		game = { GetService = function(_, n) return services[n] end },
		workspace = { GetServerTimeNow = function() return now end },
		os = fakeOs, task = fakeTask, require = fakeRequire, warn = warnTo,
		script = { Parent = nil, Name = "RaceController" },
	}, { __index = getfenv() })
	local fn = assert(loadstring(get("StarterPlayer/StarterPlayerScripts/Controllers/RaceController.lua"), "=RaceController"))
	setfenv(fn, env)
	local RC = fn()
	local calls: { string } = {}
	local function stub(modName: string)
		return setmetatable({}, { __index = function(_, method)
			return function(...)
				local a = select(1, ...)
				table.insert(calls, modName .. "." .. method .. (if type(a) == "number" or type(a) == "string" then "(" .. tostring(a) .. ")" else ""))
			end
		end })
	end
	RC.debugUI = {
		RaceMoments = stub("RaceMoments"), RaceHud = stub("RaceHud"), RaceAlerts = stub("RaceAlerts"),
		UIController = { profile = { settings = {} } },
	}
	RC:Init()
	advance(0.05)
	local msgs: { string } = {}
	RC.on(function(kind, data)
		if kind == "join" or kind == "joinNo" or kind == "attr" then
			table.insert(msgs, kind .. "=" .. tostring(data))
		end
	end)
	local function last(list: { string }): string?
		return list[#list]
	end
	local function setAttr(k: string, v: any)
		attrs[k] = v
		RC.attrChanged(k)
	end
	local T = stateAttrs.NextAt

	-- 1. JOIN: sent, shown at once, the server agrees
	RC.join(true)
	check("1a_join_sent", last(sends) == "RaceJoin true", last(sends))
	check("1b_joined_at_once", RC.joined() == true and RC.joined(T) == true)
	setAttr("RaceJoined", T)
	check("1c_server_agrees", RC.state.joinWant == nil and RC.joined() == true and RC.joinedAt() == T)
	-- 2. LEAVE
	RC.join(false)
	check("2a_leave_sent", last(sends) == "RaceJoin false", last(sends))
	check("2b_left_at_once", RC.joined() == false)
	setAttr("RaceJoined", nil)
	check("2c_server_agrees", RC.state.joinWant == nil and RC.joined() == false)
	-- 3. no answer: back to the server's state after JOIN_PENDING, with a "join" message
	local nMsg = #msgs
	RC.join(true)
	check("3a_pending_shows_joined", RC.joined() == true)
	advance(3.2)
	check("3b_falls_back", RC.joined() == false and RC.state.joinWant == nil)
	local sawJoin = false
	for i = nMsg + 1, #msgs do
		if msgs[i] == "join=false" then
			sawJoin = true
		end
	end
	check("3c_redraw_message", sawJoin)
	-- 4. a stale answer (an earlier JOIN's) doesn't end a newer LEAVE's pending
	RC.join(true)
	RC.join(false)
	setAttr("RaceJoined", T)
	check("4a_newer_leave_still_shown", RC.joined() == false and RC.state.joinWant ~= nil)
	setAttr("RaceJoined", nil)
	check("4b_then_agrees", RC.state.joinWant == nil and RC.joined() == false)
	-- 5. refused: the reason by the button for a moment, not joined
	RC.join(true)
	raceListener("joinNo", { why = "chase" })
	check("5a_refused_not_joined", RC.joined() == false and RC.state.joinWant == nil)
	check("5b_reason", RC.joinNoText() == "END THE CHASE FIRST", RC.joinNoText())
	nMsg = #msgs
	advance(3.7)
	local cleared = false
	for i = nMsg + 1, #msgs do
		if msgs[i] == "joinNo=nil" then
			cleared = true
		end
	end
	check("5c_reason_gone", RC.joinNoText() == nil and cleared)
	raceListener("joinNo", { why = "whatever" })
	check("5d_unknown_reason", RC.joinNoText() == RaceUIConfig.JoinNo.default, RC.joinNoText())
	RC.join(true) -- (a new press clears the reason)
	check("5e_new_press_clears_reason", RC.joinNoText() == nil)
	setAttr("RaceJoined", T)
	-- 6. the count-in has begun: a JOIN is for the slot after
	setAttr("RaceJoined", nil)
	advance(3.2)
	stateAttrs.NextAt = now + 2
	local T2 = stateAttrs.NextAt
	RC.join(true)
	check("6a_not_this_slot", RC.joined() == false and RC.joined(T2) == false)
	check("6b_the_slot_after", RC.joined(T2 + RaceConfig.Schedule.Every) == true)
	setAttr("RaceJoined", T2 + RaceConfig.Schedule.Every)
	check("6c_server_slot_after", RC.state.joinWant == nil and RC.joined() == false and RC.joinedAt() == T2 + RaceConfig.Schedule.Every)
	setAttr("RaceJoined", nil)
	stateAttrs.NextAt = now + 400
	T = stateAttrs.NextAt
	advance(3.2)
	-- 7. the menu / intro / garage while joined = a leave; not while racing; not while not joined
	setAttr("RaceJoined", T)
	local nSend = #sends
	attrs.ClientMode = "Menu"
	RC.modeChanged()
	check("7a_menu_leaves", #sends == nSend + 1 and last(sends) == "RaceJoin false", last(sends))
	setAttr("RaceJoined", nil)
	nSend = #sends
	RC.modeChanged()
	check("7b_not_joined_nothing", #sends == nSend)
	attrs.ClientMode = "Driving"
	advance(3.2)
	setAttr("RaceJoined", T)
	attrs.RaceState = "Racing"
	attrs.ClientMode = "Garage"
	nSend = #sends
	RC.modeChanged()
	check("7c_racing_nothing", #sends == nSend)
	attrs.RaceState = nil
	-- 8. "soon" in the garage while joined: the card is still made (it hides out of the world HUD), and a leave
	nSend = #sends
	table.clear(calls)
	raceListener("soon", { at = T, track = "SkyHalo", joined = true })
	local cardMade = false
	for _, c in calls do
		if c == "RaceAlerts.soon" then
			cardMade = true
		end
	end
	check("8a_soon_card", cardMade)
	check("8b_soon_in_garage_leaves", last(sends) == "RaceJoin false" and #sends == nSend + 1)
	attrs.ClientMode = "Driving"
	setAttr("RaceJoined", T)
	advance(3.2)
	nSend = #sends
	raceListener("soon", { at = T, track = "SkyHalo", joined = true })
	check("8c_soon_driving_no_leave", #sends == nSend)
	-- 9. the winnings: held at "finish" (cash > 0 only), shown at "end"
	attrs.RaceTrack = "SkyHalo"
	table.clear(calls)
	raceListener("finish", { pos = 1, time = 80, cash = 1500, ms = 80000, best = false })
	raceListener("finish", { pos = 5, time = 99, cash = 0 })
	local holds = {}
	for _, c in calls do
		if string.find(c, "holdPay", 1, true) then
			table.insert(holds, c)
		end
	end
	check("9a_hold_once_with_cash", #holds == 1 and holds[1] == "RaceMoments.holdPay(1500)", table.concat(holds, ","))
	table.clear(calls)
	raceListener("end", { id = "L1" })
	local paid = false
	for _, c in calls do
		if c == "RaceMoments.payout" then
			paid = true
		end
	end
	check("9b_payout_at_end", paid)
	-- 10. no RaceJoin remote on this server: nothing sent (Net.send would wait 10 s), one warning, the press still shows
	remoteNames.RaceJoin = nil
	nSend = #sends
	local nErr = #errors
	RC.join(true)
	RC.join(false)
	check("10a_not_sent", #sends == nSend)
	local warned = 0
	for i = nErr + 1, #errors do
		if string.find(errors[i], "RaceJoin", 1, true) then
			warned += 1
		end
	end
	check("10b_one_warning", warned == 1, warned)
	for i = #errors, nErr + 1, -1 do
		if string.find(errors[i], "RaceJoin", 1, true) then
			table.remove(errors, i) -- (expected)
		end
	end
	remoteNames.RaceJoin = true
	-- 11. no RaceSkip sent, ever (the old skip() is a leave)
	RC.skip()
	local skipSent = false
	for _, s in sends do
		if string.find(s, "RaceSkip", 1, true) then
			skipSent = true
		end
	end
	check("11_no_raceskip", not skipSent and last(sends) == "RaceJoin false", last(sends))

	---------------------------------------------------------------------------------------------------------------
	-- Hud: the race winnings hold (the real module, its UI requires stubbed)
	---------------------------------------------------------------------------------------------------------------
	local stubMod = setmetatable({ C = {}, F = {}, X = 1, XY = 2 }, { __index = function() return function() return nil end end })
	local hudEnv = setmetatable({
		require = function() return stubMod end,
		script = { Parent = { WaitForChild = function(_, n) return { Name = n } end, FindFirstChild = function() return nil end } },
		warn = warnTo,
	}, { __index = getfenv() })
	local hudFn = assert(loadstring(get("StarterPlayer/StarterPlayerScripts/UI/Hud.lua"), "=Hud"))
	setfenv(hudFn, hudEnv)
	local okH, Hud = pcall(hudFn)
	check("H0_hud_loads", okH and type(Hud) == "table" and Hud.cashTarget ~= nil, if okH then nil else Hud)
	if okH and type(Hud) == "table" and Hud.cashTarget then
		local hold = Hud.cashHold
		local function reset()
			hold.expect, hold.expectUntil, hold.bank, hold.bankUntil = 0, 0, 0, 0
		end
		local function inst()
			return setmetatable({}, Hud)
		end
		local t0 = 100
		-- H1: the hold comes first (the "finish" before the profile push), then the credit: no pop, balance unchanged
		reset()
		local h = inst()
		check("H1a_init", h:cashTarget(1000, t0) == 1000)
		h:holdCash(500, t0)
		local tgt = h:cashTarget(1500, t0 + 0.02)
		check("H1b_held", tgt == 1000 and h.cashPending == nil and h:heldCash() == 500, tgt)
		-- H2: released at the trip home: the balance's target is the real amount, still no pop
		local rel = h:releaseCash()
		local tgt2 = h:cashTarget(1500, t0 + 20)
		check("H2_released", rel == 500 and tgt2 == 1500 and h.cashPending == nil and h:heldCash() == 0, tgt2)
		-- H3: the credit came first (its pop still waiting): taken back, the balance back to where it was
		reset()
		h = inst()
		h:cashTarget(1000, t0)
		h:cashTarget(1500, t0 + 0.02)
		check("H3a_pending_before", h.cashPending == 500)
		h.cashShown = 1060 -- (it had started counting up)
		h:holdCash(500, t0 + 0.05)
		local tgt3 = h:cashTarget(1500, t0 + 0.06)
		check("H3b_taken_back", h.cashPending == nil and tgt3 == 1000 and h.cashShown == 1000 and h:heldCash() == 500, tgt3)
		-- H4: another credit in the same moment still pops, the race's doesn't
		reset()
		h = inst()
		h:cashTarget(1000, t0)
		h:cashTarget(1700, t0 + 0.02) -- (+200 a quest, +500 the race)
		h:holdCash(500, t0 + 0.03)
		check("H4_other_credit_pops", h.cashPending == 200 and h:cashTarget(1700, t0 + 0.04) == 1200, h.cashPending)
		-- H5: a hold whose credit never comes is forgotten after HOLD_EXPECT: a later credit pops as usual
		reset()
		h = inst()
		h:cashTarget(1000, t0)
		h:holdCash(500, t0)
		h:cashTarget(1000, t0 + 11)
		h:cashTarget(1500, t0 + 12)
		check("H5_expect_forgotten", h.cashPending == 500 and h:heldCash() == 0)
		-- H6: never held for good: after HOLD_MAX the balance shows it anyway
		reset()
		h = inst()
		h:cashTarget(1000, t0)
		h:holdCash(500, t0)
		h:cashTarget(1500, t0 + 0.02)
		check("H6_bank_expires", h:cashTarget(1500, t0 + 76) == 1500 and h:heldCash() == 0)
		-- H7: a HUD rebuilt while it's held starts at the held balance
		reset()
		h = inst()
		h:cashTarget(1000, t0)
		h:holdCash(500, t0)
		h:cashTarget(1500, t0 + 0.02)
		local h2 = inst()
		check("H7_rebuilt_hud", h2:cashTarget(1500, t0 + 1) == 1000 and h2.cashShown == 1000 and h2.cashPending == nil)
		-- H8: a fine while it's held: the red pop, the balance real less held
		check("H8_debit_while_held", h2:cashTarget(1300, t0 + 2) == 800 and h2.cashPending == -200, h2.cashPending)
		h2:releaseCash()
		check("H9_release_shows_all", h2:cashTarget(1300, t0 + 3) == 1300)
		-- H10: nothing to hold
		reset()
		h = inst()
		h:cashTarget(1000, t0)
		h:holdCash(0, t0)
		h:cashTarget(1200, t0 + 0.1)
		check("H10_zero_hold", h.cashPending == 200 and h:heldCash() == 0)
		reset()
	end

	out.errors = if #errors == 0 then "none" else table.concat(errors, " | ")
	out.sends = table.concat(sends, ", ")
	out.base = base
	out.ALL_OK = ok and #errors == 0
	return out
end
