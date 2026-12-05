-- Cops reward timer: code check. The real ChaseConfig and ChaseService from this folder's files (loaded from disk, never Studio's cached
-- copies) on fake players, services and a fake clock, plus the real UI/EscapeBar on a fake HUD. Nothing in the place is changed. Run in edit
-- mode with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/cops-reward-timer/tools/escape_sim.lua", true))()()
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local HERE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/cops-reward-timer/"

local function fetch(rel: string): string
	return (string.gsub(HS:GetAsync(HERE .. rel, true), "\r", ""))
end

return function()
	local out, fails, passes = {}, 0, 0
	local function check(ok: any, what: string)
		if ok then
			passes += 1
		else
			fails += 1
			table.insert(out, "FAIL " .. what)
		end
	end
	local function note(s: string)
		table.insert(out, s)
	end

	-- the fake clock: os.clock() in both modules reads it
	local now = 1000
	local fakeOs = setmetatable({ clock = function()
		return now
	end }, { __index = os })

	-- ChaseConfig from the file
	local ccFn = assert(loadstring(fetch("src/ReplicatedStorage/Shared/ChaseConfig.lua")))
	setfenv(ccFn, setmetatable({ script = { Parent = RS.Shared }, os = fakeOs }, { __index = getfenv(0) }))
	local CC = ccFn()

	-- 1. the marks and rewards
	local MODES = { "Normal", "Hard", "Extreme", "Insane" }
	-- (2026-11-06, user: "normal 5m, hard 10m, 4 star 25m, 5 star 45m": the whole escape, split 10 / 15 / 20 / 25 / 30 %; then "For the 4 and
	-- 5 star chases make timer 15 minutes and 15 minutes")
	local ENDS = { Normal = 300, Hard = 600, Extreme = 900, Insane = 900 }
	local AT = {
		Normal = { 30, 75, 135, 210, 300 }, Hard = { 60, 150, 270, 420, 600 },
		Extreme = { 90, 225, 405, 630, 900 }, Insane = { 90, 225, 405, 630, 900 },
	}
	local TOTALS = { Normal = 1625, Hard = 7500, Extreme = 24250, Insane = 48000 }
	local prevMode = nil
	for _, name in MODES do
		local marks = CC.escapeMarks(name)
		check(marks and #marks == 5, name .. " has 5 marks")
		if marks then
			for k = 1, 5 do
				check(marks[k].at == AT[name][k], name .. " mark " .. k .. " at " .. AT[name][k] .. " s (got " .. marks[k].at .. ")")
			end
			check(marks[5].at == ENDS[name], name .. " escape at " .. ENDS[name] .. " (got " .. marks[5].at .. ")")
			if prevMode then
				check(ENDS[name] >= ENDS[prevMode], name .. "'s escape not shorter than " .. prevMode .. "'s")
			end
			local sum = 0
			for k, m in marks do
				sum += m.cash
				if k > 1 then
					check(m.cash > marks[k - 1].cash, name .. " level " .. k .. " pays more than " .. (k - 1))
					check(m.len >= marks[k - 1].len, name .. " level " .. k .. "'s timer not shorter")
				end
				if prevMode then
					check(m.cash > CC.escapeMarks(prevMode)[k].cash, name .. " level " .. k .. " pays more than " .. prevMode)
				end
			end
			check(sum == TOTALS[name], name .. " total " .. TOTALS[name] .. " (got " .. sum .. ")")
			local lens = {}
			for _, m in marks do
				table.insert(lens, string.format("%d:%02d", m.len // 60, m.len % 60))
			end
			note(("%s: timers %s, rewards %s, total $%d, escaped at %d:%02d"):format(name, table.concat(lens, " / "),
				table.concat((function()
					local t = {}
					for _, m in marks do
						table.insert(t, tostring(m.cash))
					end
					return t
				end)(), " / "), sum, marks[5].at // 60, marks[5].at % 60))
		end
		prevMode = name
	end
	check(CC.escapeMarks("None") == nil, "NO POLICE has no marks")

	-- 2. ChaseService on fakes
	local function newWorld()
		local W = { events = {}, cash = {}, fines = {}, records = {}, chased = {} }
		local function fakePlayer(id: number)
			local attrs = {}
			local p = { UserId = id, Name = "P" .. id, Parent = true, attrs = attrs }
			function p:GetAttribute(n)
				return attrs[n]
			end
			function p:SetAttribute(n, v)
				attrs[n] = v
			end
			return p
		end
		W.player = fakePlayer(1)
		W.pos = Vector3.new(5000, 50, 5000) -- far from the spawn lot (SafeZone)
		W.speed = 60
		W.nearest = 100
		W.stunt = false
		W.profile = { cash = 0, chases = 1, levels = { Speed = 0, Handling = 0 }, equipped = {}, owned = {}, settings = { police = "None" } }
		local body = {}
		setmetatable(body, { __index = function(_, k)
			if k == "Position" then
				return W.pos
			elseif k == "CFrame" then
				return CFrame.new(W.pos)
			end
			return nil
		end })
		local car = { Parent = true, PrimaryPart = body }
		function car:GetAttribute(n)
			return if n == "TopSpeed" then 120 else nil
		end
		W.services = {
			CharacterService = {
				bodyOf = function()
					return body
				end,
				isDriving = function()
					return true
				end,
				rideOf = function()
					return car
				end,
			},
			VehicleService = { getCar = function()
				return car
			end },
			PoliceService = {
				observe = function()
					return true, W.nearest, W.nearest
				end,
				isStuntAt = function()
					return W.stunt
				end,
				release = function() end,
			},
			ArrestService = {
				begin = function()
					W.arrestBegun = true
				end,
				airGap = function()
					return 0
				end,
				isArresting = function()
					return false
				end,
			},
			DataService = {
				get = function()
					return W.profile
				end,
				addCash = function(_, _p, amount, reason)
					table.insert(W.cash, { amount = amount, reason = reason, t = now })
					W.profile.cash += amount
				end,
				fine = function(_, _p, amount)
					table.insert(W.fines, amount)
					return amount
				end,
				recordChase = function(_, _p, earned, seconds)
					table.insert(W.records, { earned = earned, seconds = seconds })
					W.profile.chases += 1
				end,
				push = function() end,
			},
			ProgressionService = { record = function() end, onReward = function() end },
		}
		local folder = {}
		function folder:FindFirstChild(n)
			return W.services[n]
		end
		local fakeNet = { fire = function(_p, _kind, evt)
			table.insert(W.events, evt)
		end, on = function() end }
		-- Workspace: the real one, but its attributes the world's (TestEscapeSpeed)
		W.wsAttrs = {}
		local realWs = workspace
		W.ws = setmetatable({}, { __index = function(_, k)
			if k == "GetAttribute" then
				return function(_, n)
					return W.wsAttrs[n]
				end
			end
			local v = (realWs :: any)[k]
			if type(v) == "function" then
				return function(_, ...)
					return v(realWs, ...)
				end
			end
			return v
		end })
		local src = fetch("src/ServerScriptService/Services/ChaseService.lua")
		src = string.gsub(src, "\nreturn ChaseService%s*$", "\nChaseService._tick = tick\nChaseService._write = function(p) writeAttrs(p, states[p]) end\nreturn ChaseService\n")
		local fn = assert(loadstring(src))
		local realRequire = require
		setfenv(fn, setmetatable({
			script = { Parent = folder },
			os = fakeOs,
			workspace = W.ws,
			require = function(m)
				if type(m) == "table" then
					return m
				end
				if m.Name == "Net" then
					return fakeNet
				elseif m.Name == "ChaseConfig" then
					return CC
				end
				return realRequire(m)
			end,
		}, { __index = getfenv(0) }))
		W.CS = fn()
		-- runs the chase loop for `seconds` at 10 Hz, the body moving at W.speed
		function W.run(seconds: number, each: ((number) -> ())?)
			local steps = math.floor(seconds * 10 + 0.5)
			for _ = 1, steps do
				now += 0.1
				W.pos += Vector3.new(W.speed * 0.1, 0, 0)
				W.CS._tick(0.1)
				W.CS._write(W.player)
				if each then
					each(now)
				end
			end
		end
		function W.of(kind: string): { any }
			local t = {}
			for _, e in W.events do
				if e.type == kind then
					table.insert(t, e)
				end
			end
			return t
		end
		function W.cashOf(reason: string): number
			local s = 0
			for _, c in W.cash do
				if c.reason == reason then
					s += c.amount
				end
			end
			return s
		end
		return W
	end

	-- A. every mode, driven the whole time: a reward at each mark, the escape at the end, the pot paid, no fine
	for _, name in MODES do
		local W = newWorld()
		local marks = CC.escapeMarks(name)
		check(W.CS:startChase(W.player, name), name .. " chase starts")
		W.run(1.5) -- the first move window (moveSpeed needs 0.5 s)
		local paidAt = {}
		local t0 = now - 1.5
		W.run(ENDS[name] + 5, function()
			local n = #W.of("Escape")
			if n > #paidAt then
				paidAt[n] = now - t0
			end
		end)
		local esc = W.of("Escape")
		check(#esc == 5, name .. " 5 rewards (got " .. #esc .. ")")
		for k, e in esc do
			check(e.stage == k and e.cash == marks[k].cash, name .. " reward " .. k .. " = " .. marks[k].cash)
			-- paid within the first move window's lag of the mark
			check(paidAt[k] and math.abs(paidAt[k] - marks[k].at) <= 0.75, ("%s reward %d at %.1f s, mark %d"):format(name, k, paidAt[k] or -1, marks[k].at))
		end
		check(esc[5] and esc[5].last == true and (esc[4] == nil or esc[4].last == false), name .. " only the last is last")
		check(W.cashOf("Escape") == TOTALS[name], name .. " escape cash " .. W.cashOf("Escape"))
		local escaped = W.of("Escaped")
		check(#escaped == 1, name .. " escaped once")
		check(#W.fines == 0, name .. " no fine on escape")
		check(W.cashOf("Chase") > 0 and escaped[1] and escaped[1].earned == W.cashOf("Chase"), name .. " pot paid on escape ($" .. W.cashOf("Chase") .. ")")
		check(escaped[1] and escaped[1].reward == marks[5].cash, name .. " Escaped tells the last reward")
		check(W.CS:heatOf(W.player) == 0 and W.CS:modeOf(W.player) == "None", name .. " chase over, back to NO POLICE")
		check(W.player.attrs.EscapeTime == nil and W.player.attrs.EscapeStage == nil and W.player.attrs.EscapePaused == nil, name .. " escape attributes cleared")
		check(#W.records == 1 and W.profile.chases == 2, name .. " counted as a chase played to the end")
		check(#W.of("Busted") == 0, name .. " no Busted")
		note(("%s escaped: pot $%d + rewards $%d, %d:%02d of chase"):format(name, W.cashOf("Chase"), W.cashOf("Escape"), escaped[1].time // 60, escaped[1].time % 60))
	end

	-- B. the timer pauses while slow, on a stunt piece, with no cop in range, or while an officer is on the way; the cops' level clock doesn't
	do
		local W = newWorld()
		W.CS:startChase(W.player, "Normal")
		W.run(60)
		local t1 = W.player.attrs.EscapeTime
		check(t1 and t1 >= 58 and t1 <= 60, "60 s driven: timer ~60 (" .. tostring(t1) .. ")")
		W.speed = 10
		W.run(30)
		check(W.player.attrs.EscapeTime <= t1 + 1, "slow: timer held (" .. W.player.attrs.EscapeTime .. ")")
		check(W.player.attrs.EscapePaused == true, "slow: EscapePaused")
		W.speed = 60
		W.run(2)
		check(W.player.attrs.EscapePaused == nil, "moving again: not paused")
		local t2 = W.player.attrs.EscapeTime
		W.stunt = true
		W.run(20)
		check(W.player.attrs.EscapeTime <= t2 + 1, "stunt piece: timer held")
		W.stunt = false
		W.nearest = 5000
		W.run(20)
		check(W.player.attrs.EscapeTime <= t2 + 2, "no cop in range: timer held")
		W.nearest = 100
		local t3 = W.player.attrs.EscapeTime
		W.CS:hold(W.player, true)
		W.run(10)
		check(W.player.attrs.EscapeTime == t3 and W.player.attrs.EscapePaused == true, "being arrested: timer held, paused")
		W.CS:hold(W.player, false)
		-- the level clock ran all along: level 2 at 120 s of chase although the timer is far behind
		check(W.CS:heatOf(W.player) == 2, "cops' level by the chase clock (heat " .. W.CS:heatOf(W.player) .. ")")
		check(#W.of("Escape") == 1, "one reward (0:30), none more before the timer reaches 1:15 (" .. #W.of("Escape") .. ")")
		W.run(80 - W.player.attrs.EscapeTime)
		check(#W.of("Escape") == 2, "the second reward once the timer reaches 1:15")
		-- addProgress (rams) moves the level clock only
		local before = W.player.attrs.EscapeTime
		W.CS:addProgress(W.player, 100)
		W.run(0.5)
		check(W.player.attrs.EscapeTime - before <= 1, "addProgress doesn't move the timer")
	end

	-- C. caught mid-chase: rewards paid stay, the fine as before, nothing more; the next chase starts from 0
	do
		local W = newWorld()
		W.CS:startChase(W.player, "Hard")
		W.run(200)
		check(#W.of("Escape") == 2, "HARD 3:20: two levels escaped")
		local r = W.CS:caught(W.player)
		check(r and r.fined == 1000 and #W.fines == 1, "caught: HARD's fine as before")
		check(W.cashOf("Escape") == 750, "caught: the two rewards stay ($" .. W.cashOf("Escape") .. ")")
		check(W.player.attrs.EscapeTime == nil, "caught: bar attributes cleared")
		W.run(30)
		check(#W.of("Escape") == 2, "nothing paid after the catch")
		now += 20 -- (past Chase.Restart 15)
		W.CS:startChase(W.player, "Hard")
		W.run(2)
		check(W.player.attrs.EscapeTime ~= nil and W.player.attrs.EscapeTime <= 2 and W.player.attrs.EscapeStage == 0, "new chase: timer from 0")
	end

	-- D. switching to NO POLICE mid-chase: the pot dropped as before, rewards paid stay
	do
		local W = newWorld()
		W.CS:startChase(W.player, "Normal")
		W.run(40)
		W.CS:setMode(W.player, "None")
		check(W.cashOf("Escape") == 50 and W.cashOf("Chase") == 0 and #W.fines == 0, "NO POLICE mid-chase: reward stays, pot dropped, no fine")
	end

	-- E. cash passes multiply the rewards like the rest of the chase money
	do
		local W = newWorld()
		W.player.attrs.CashMulti = 2
		W.CS:startChase(W.player, "Insane")
		W.run(92)
		local e = W.of("Escape")[1]
		check(e and e.cash == 3000, "2x Cash: INSANE level 1 pays 3000 (" .. tostring(e and e.cash) .. ")")
	end

	-- F. the tutorial's chase has no timer (it ends in the arrest the tutorial waits for)
	do
		local W = newWorld()
		W.profile.chases = 0
		W.player.attrs.TutorialActive = true
		W.CS:startChase(W.player, "Normal")
		W.run(200)
		check(W.player.attrs.EscapeTime == nil and #W.of("Escape") == 0, "tutorial chase: no timer, no rewards")
	end

	-- G. the first NORMAL chase after the tutorial (never caught): NORMAL's marks, through its switch to HARD's cops at 1:30
	do
		local W = newWorld()
		W.profile.chases = 0
		W.CS:startChase(W.player, "Normal")
		check(W.CS:isFirstChase(W.player), "first chase eased")
		W.run(140)
		local e = W.of("Escape")
		check(#e == 3 and e[1].cash == 50 and e[2].cash == 125 and e[3].cash == 250, "first chase: NORMAL's rewards at 0:30, 1:15 and 2:15 (after 1:30)")
		check(W.player.attrs.ChaseDifficulty == "Normal", "first chase still shows NORMAL")
	end

	-- H. Studio only: the Workspace attribute TestEscapeSpeed runs the timer that many times faster (to see the end quickly)
	do
		local W = newWorld()
		W.wsAttrs.TestEscapeSpeed = 30
		W.CS:startChase(W.player, "Normal")
		W.run(13)
		check(#W.of("Escape") == 5 and #W.of("Escaped") == 1, "TestEscapeSpeed 30: NORMAL escaped within 13 s of driving (" .. #W.of("Escape") .. " levels)")
		local W2 = newWorld()
		W2.CS:startChase(W2.player, "Normal")
		W2.run(13)
		check(#W2.of("Escaped") == 0 and (W2.player.attrs.EscapeTime or 99) <= 13, "without it: the normal pace")
	end

	-- 3. the bar on a fake HUD (the real module from the file, the real UIKit)
	local barScript = game:GetService("StarterPlayer").StarterPlayerScripts.UI:FindFirstChild("EscapeBar")
		or game:GetService("StarterPlayer").StarterPlayerScripts.UI:FindFirstChild("Hud")
	local ebFn = assert(loadstring(fetch("src/StarterPlayer/StarterPlayerScripts/UI/EscapeBar.lua")))
	-- (its ChaseConfig is the file's: Studio's module may be older, and edit mode keeps a module's first source anyway)
	local realUIKit = require(barScript.Parent:WaitForChild("UIKit")) :: any
	local kit = setmetatable({ optional = function(n)
		if n == "ChaseConfig" then
			return CC
		end
		return realUIKit.optional(n)
	end }, { __index = realUIKit })
	setfenv(ebFn, setmetatable({ script = barScript, require = function(m)
		if typeof(m) == "Instance" and m.Name == "UIKit" then
			return kit
		end
		return require(m)
	end }, { __index = getfenv(0) }))
	local EB = ebFn()
	local TextService = game:GetService("TextService")
	for _, P in { false, true } do
		local tag = if P then "phone" else "PC"
		local root = Instance.new("Frame")
		local calls = { popup = {}, banner = {} }
		local airRoot = Instance.new("Frame")
		airRoot.Size = UDim2.fromOffset(if P then 150 else 200, if P then 40 else 52) -- (Hud:buildAirBar's size: a new Frame is 0 x 0)
		local popCol = Instance.new("Frame")
		popCol.Position = UDim2.new(0.5, 0, 0, if P then 104 else 136)
		local caught = Instance.new("Frame")
		caught.Size = UDim2.fromOffset(if P then 200 else 260, if P then 30 else 36) -- (the real caught bar's size: what moves under the bar reads it)
		local caughtY = if P then 60 else 14
		caught.Position = UDim2.new(0.5, 0, 0, caughtY)
		local airY = if P then 60 else 60
		local hud = {
			ui = { phone = P, _vignette = function() end },
			compact = P, centreTop = caughtY, top = if P then 20 else 14, root = root,
			airBar = { y = airY, root = airRoot, state = "off" }, popCol = popCol, caught = caught, hidden = false,
			popup = function(_, ...)
				table.insert(calls.popup, { ... })
			end,
			showBanner = function(_, ...)
				table.insert(calls.banner, { ... })
			end,
		}
		local bar = EB.new(hud)
		local attrs = { ChaseDifficulty = "Hard", EscapeTime = 120, EscapeStage = 1 }
		bar.player = { GetAttribute = function(_, n)
			return attrs[n]
		end }
		-- (the bar reads attributes 15 times a second by the real clock; the check steps faster, so each step reads them)
		local realStep = bar.step
		bar.step = function(b, dt)
			b.attrAt = -math.huge
			b.acc = 1
			return realStep(b, dt)
		end
		for _ = 1, 4 do
			bar:step(0.05)
		end
		local u = bar.ui
		check(u ~= nil, tag .. " bar shows in a chase")
		if u then
			check(u.clock.Text == "2:00", tag .. " HARD at 2:00 of timer: the clock counts up, 2:00 (" .. u.clock.Text .. ")")
			attrs.EscapeTime = 125
			bar:step(0.05)
			check(bar.ui.clock.Text == "2:05", tag .. " five seconds on: 2:05 (" .. bar.ui.clock.Text .. ")")
			attrs.EscapeTime = 120
			bar:step(0.05)
			check(u.slots[1].lit == "paid" and u.slots[2].lit == "next" and u.slots[3].lit == "dim", tag .. " circles: paid / next / dim")
			-- one straight row: neighbouring circles never touch, nor their amounts
			for _, name in MODES do
				attrs.ChaseDifficulty = name
				bar:step(0.05)
				local uu = bar.ui
				local W, slots, marks = uu.W, uu.slots, uu.marks
				for i = 2, #slots do
					local a, b = slots[i - 1], slots[i]
					local xa, xb = marks[i - 1].at / uu.total * W, marks[i].at / uu.total * W
					local da, db = a.disc.Size.X.Offset, b.disc.Size.X.Offset
					check(xb - xa >= (da + db) / 2 + 2, ("%s %s circles %d-%d apart %.0f >= %.0f"):format(tag, name, i - 1, i, xb - xa, (da + db) / 2 + 2))
					local wa = TextService:GetTextSize(a.amt.Text, a.amt.TextSize, a.amt.Font, Vector2.new(999, 99)).X
					local wb = TextService:GetTextSize(b.amt.Text, b.amt.TextSize, b.amt.Font, Vector2.new(999, 99)).X
					check(xb - xa >= (wa + wb) / 2 + 3, ("%s %s amounts %s / %s fit (%.0f >= %.0f)"):format(tag, name, a.amt.Text, b.amt.Text, xb - xa, (wa + wb) / 2 + 3))
				end
				local rowW = W + slots[#slots].disc.Size.X.Offset
				local first = slots[1]
				local _ = first
				note(("%s %s: bar %d wide (row %d), circles %d / last %d, amounts %s"):format(tag, name, W, rowW, slots[1].disc.Size.X.Offset,
					slots[#slots].disc.Size.X.Offset, (function()
						local t = {}
						for _, s in slots do
							table.insert(t, s.amt.Text)
						end
						return table.concat(t, " ")
					end)()))
			end
			-- what ends below the bar's top went under it by the same amount, just enough for the highest of them to clear the bar's bottom
			-- (PC: the caught bar ends above the bar, so it stays; phones: it shares the bar's band and moves too)
			local shift = bar.shift
			local ub = bar.ui
			local bottom = ub.root.Position.Y.Offset + ub.height
			check(shift > 40, tag .. " centre column moved down " .. shift)
			check(hud.airBar.y == airY + shift, tag .. " air multiplier moved")
			check(popCol.Position.Y.Offset == (if P then 104 else 136) + shift, tag .. " popups moved")
			check(caught.Position.Y.Offset == caughtY + (if P then shift else 0), tag .. " caught bar " .. (if P then "moved" else "stays"))
			local highest = math.min(hud.airBar.y, popCol.Position.Y.Offset, if P then caught.Position.Y.Offset else math.huge)
			check(highest == bottom + (if P then 6 else 8), ("%s the highest of them just clears the bar (%d, bar ends %d)"):format(tag, highest, bottom))
			-- paused: the clock goes grey
			attrs.ChaseDifficulty, attrs.EscapePaused = "Hard", true
			bar:step(0.05)
			bar:step(0.05)
			check(bar.ui.clock.TextColor3 ~= Color3.new(1, 1, 1), tag .. " paused: clock grey")
			attrs.EscapePaused = nil
			-- a cash pass: the amounts follow it
			attrs.CashMulti = 2
			bar:step(0.05)
			check(bar.ui.slots[1].amt.Text == "500", tag .. " 2x Cash: HARD level 1 shows 500 (" .. bar.ui.slots[1].amt.Text .. ")")
			attrs.CashMulti = nil
			-- events
			bar:event({ type = "Escape", stage = 2, cash = 800, last = false })
			check(#calls.popup == 1 and calls.popup[1][1] == "LEVEL 2" and calls.popup[1][2] == "+$800", tag .. " LEVEL 2 +$800 popup")
			bar:event({ type = "Escape", stage = 5, cash = 5500, last = true })
			check(#calls.popup == 1, tag .. " no popup for the last (the banner says it)")
			bar:event({ type = "Escaped", earned = 4321, reward = 5500 })
			check(#calls.banner == 1 and calls.banner[1][1] == "ESCAPED" and calls.banner[1][2] == "+$9,821", tag .. " ESCAPED +$9,821 banner")
			-- the tutorial and HIDE HUD hide it; the chase over hides it and puts the column back
			attrs.TutorialActive = true
			bar:step(0.05)
			check(bar.ui == nil and bar.shift == 0, tag .. " hidden in the tutorial, column back")
			attrs.TutorialActive = nil
			bar:step(0.05)
			hud.hidden = true
			bar:step(0.05)
			check(bar.ui == nil, tag .. " hidden with HIDE HUD")
			hud.hidden = false
			bar:step(0.05)
			check(bar.ui ~= nil, tag .. " back")
			attrs.EscapeTime, attrs.EscapeStage, attrs.ChaseDifficulty = nil, nil, nil
			bar:step(0.05)
			check(bar.ui == nil and hud.airBar.y == airY and popCol.Position.Y.Offset == (if P then 104 else 136) and caught.Position.Y.Offset == caughtY,
				tag .. " chase over: hidden, everything back")
		end
		bar:destroy()
		root:Destroy()
	end

	table.insert(out, 1, ("escape_sim: %d passed, %d failed"):format(passes, fails))
	return table.concat(out, "\n")
end
