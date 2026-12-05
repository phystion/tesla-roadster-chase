-- The run's results screen and what brings it up, by code: the REAL UI/AdminRunResults (with the real UIKit, its frames under CoreGui for a moment)
-- and the REAL AdminAbuseController, both from disk, on a fake player, PlayerGui, day/night and UI modules. Real time (about 10 s). Edit mode,
-- nothing goes in the place. Checks what it shows and when, never how it looks. Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/results_sim.lua", true))()()
local HS = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local RS = game:GetService("ReplicatedStorage")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/src/"

local function source(path)
	return (string.gsub(HS:GetAsync(BASE .. path .. ".luau", true), "\r", ""))
end

local fails, notes, passed = {}, {}, 0
local function check(ok, what)
	if ok then
		passed += 1
	else
		table.insert(fails, what)
	end
end

local function env(over)
	return setmetatable(over, { __index = getfenv(0) })
end

local function signal()
	local s = { fns = {} }
	function s:Connect(fn)
		table.insert(self.fns, fn)
		return { Disconnect = function() end }
	end
	function s:fire(...)
		for _, fn in self.fns do
			fn(...)
		end
	end
	return s
end

local configCache
local function diskConfig()
	if not configCache then
		local chunk = assert(loadstring(source("ReplicatedStorage/Shared/AdminAbuse/Config"), "=Config"))
		setfenv(chunk, env({ script = RS.Shared.AdminAbuse.Config }))
		configCache = chunk()
	end
	return configCache
end

return function()
---------------------------------------------------------------------------------------------
-- A: the screen
---------------------------------------------------------------------------------------------
local UIKitM = game:GetService("StarterPlayer").StarterPlayerScripts.UI.UIKit
local realAAConfig = RS.Shared.AdminAbuse.Config
local sounds = {}
local fakeP = { WaitForChild = function() return CoreGui end }
local gameA = setmetatable({}, { __index = function(_, k)
	if k == "GetService" then
		return function(_, n)
			if n == "Players" then
				return { LocalPlayer = fakeP }
			end
			return game:GetService(n)
		end
	end
	return (game :: any)[k]
end })
local uiA = {
	WaitForChild = function(_, n)
		if n == "UIKit" then
			return UIKitM
		end
		return { __module = n }
	end,
}
local chunkA = assert(loadstring(source("StarterPlayer/StarterPlayerScripts/UI/AdminRunResults"), "=AdminRunResults"))
setfenv(chunkA, env({
	game = gameA, script = { Parent = uiA, Name = "AdminRunResults" },
	require = function(m)
		if m == UIKitM then
			return require(m)
		elseif m == realAAConfig then
			return diskConfig()
		elseif type(m) == "table" and m.__module == "UISounds" then
			return { play = function(kind, pitch) table.insert(sounds, { kind = kind, pitch = pitch, at = os.clock() }) end }
		end
		return require(m)
	end,
}))
local Results = chunkA()
local Config = diskConfig()

-- what the marks give
local function kinds(list)
	local out = {}
	for _, it in list do
		table.insert(out, it.kind .. (if it.tier then ":" .. it.tier else "") .. (if it.count then "x" .. it.count else "") .. (if it.amount then "=" .. it.amount else ""))
	end
	return table.concat(out, ",")
end
check(kinds(Results.itemsFor(0)) == "none", "0 marks: " .. kinds(Results.itemsFor(0)))
check(kinds(Results.itemsFor(1)) == "cash=1000", "1 mark: " .. kinds(Results.itemsFor(1)))
check(kinds(Results.itemsFor(3)) == "cash=3500,crate:Streetx1", "3 marks: " .. kinds(Results.itemsFor(3))) -- (a crate mark gives its crate alone since 11-06)
check(kinds(Results.itemsFor(10)) == "cash=56000,crate:Streetx2,crate:Prox2,paint", "10 marks: " .. kinds(Results.itemsFor(10))) -- (the paint's mark pays no cash since 11-06)
check(kinds(Results.itemsFor(99)) == kinds(Results.itemsFor(10)), "99 marks = 10")
check(type(Config.Run.PaintImage) == "number" and Config.Run.PaintImage > 0, "PaintImage set")

-- the layout on several screens (the whole run: the most cards)
local screens = { { "PC 1280x720", 1280, 720 }, { "PC 1920x1080", 1920, 1080 }, { "phone 844x390", 844, 390 }, { "small phone 667x375", 667, 375 }, { "tablet 1024x768", 1024, 768 } }
for _, sc in screens do
	local name, X, Y = sc[1], sc[2], sc[3]
	Results.debugScreen = Vector2.new(X, Y)
	Results.Hold = 60
	local g = Results.show({ why = "done", seconds = 1800, paid = 10 })
	local wrap = g:FindFirstChild("Wrap")
	local panel = wrap and wrap:FindFirstChild("Panel")
	local row = panel and panel:FindFirstChild("Items")
	local W, H = wrap.Size.X.Offset, wrap.Size.Y.Offset
	check(W <= X * 0.94 + 1 and H <= Y * 0.9, name .. ": panel " .. W .. "x" .. H .. " fits")
	local rowW = row.Size.X.Offset
	check(rowW <= W - 16, name .. ": cards " .. rowW .. " inside the panel " .. W)
	local slots = {}
	for _, c in row:GetChildren() do
		if c:IsA("Frame") then
			table.insert(slots, c)
		end
	end
	table.sort(slots, function(a, b) return a.Position.X.Offset < b.Position.X.Offset end)
	check(#slots == 4, name .. ": 4 cards (" .. #slots .. ")")
	local lastEnd, widest, ok = -1, nil, true
	for _, s in slots do
		local x, w = s.Position.X.Offset, s.Size.X.Offset
		if x <= lastEnd or x + w > rowW then
			ok = false
		end
		lastEnd = x + w
		if not widest or w > widest.Size.X.Offset then
			widest = s
		end
	end
	check(ok, name .. ": cards apart and inside their row")
	local paintCard = nil
	for _, sl in slots do
		if sl:FindFirstChild("Paint", true) then
			paintCard = sl
		end
	end
	-- (11-06: the paint's picture is its bucket, square, on an ordinary card; a wide picture would get a wide one)
	check(paintCard ~= nil and (Results.PaintWide > 1) == (paintCard == widest and paintCard.Size.X.Offset > paintCard.Size.Y.Offset), name .. ": the paint's card has its picture, as wide as the picture is")
	local least = 999
	for _, d in g:GetDescendants() do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			least = math.min(least, d.TextSize)
		end
	end
	check(least >= 11, name .. ": smallest text " .. least)
	table.insert(notes, string.format("%s: panel %dx%d, card %d, smallest text %d", name, W, H, slots[1].Size.Y.Offset, least))
	Results.hide()
end

-- the cards pop in one by one, then OK, then it goes by itself
Results.debugScreen = Vector2.new(1280, 720)
Results.Hold = 0.8
Results.Every = 0.15
table.clear(sounds)
local t0 = os.clock()
local g = Results.show({ why = "caught", seconds = 487, paid = 4 })
local panel = g.Wrap.Panel
check(panel.Title.Text == "RUN OVER" and panel.Time.Text == "8:07", "caught: RUN OVER 8:07 (" .. panel.Title.Text .. " " .. panel.Time.Text .. ")")
local function popOf(i)
	local slot = panel.Items:FindFirstChild("Item" .. i)
	return slot and slot.Card.UIScale.Scale
end
-- (a UIScale never reads exactly 0: Roblox keeps it at 1e-7, nothing drawn)
check((popOf(1) or 1) < 0.001 and (popOf(2) or 1) < 0.001 and panel.OK.Visible == false, "nothing shown before the first pop")
task.wait(1.2)
check(#sounds == 2 and sounds[1].kind == "reward" and sounds[2].kind == "reward", "two cards, two reward sounds (" .. #sounds .. ")")
check(sounds[2] and sounds[2].at - sounds[1].at >= 0.13, "one after the other")
check(panel.OK.Visible == true, "OK after the cards")
local popped = popOf(1)
table.insert(notes, string.format("card 1's pop after 1.2 s: %.3f (edit mode runs no tweens: started, not played)", popped or -1))
task.wait(1.0)
check(g.Parent == nil, "gone by itself after Hold")
-- nothing earned
table.clear(sounds)
local g0 = Results.show({ why = "caught", seconds = 41, paid = 0 })
task.wait(0.6)
check(#g0.Wrap.Panel.Items:GetChildren() == 1 and sounds[1] and sounds[1].kind == "back", "caught at 0:41: one dim card, a soft sound")
Results.hide()
task.wait(0.35)
check(g0.Parent == nil, "OK / hide takes it away")
-- the 30 minutes
local gd = Results.show({ why = "done", seconds = Config.Run.Total, paid = 10 })
check(gd.Wrap.Panel.Title.Text == "ESCAPED" and gd.Wrap.Panel.Time.Text == string.format("%d:%02d", Config.Run.Total // 60, Config.Run.Total % 60), "done: ESCAPED and the whole run's time", gd.Wrap.Panel.Time.Text)
Results.hide()
Results.debugScreen = nil

---------------------------------------------------------------------------------------------
-- B: the controller: when it's shown, and the night
---------------------------------------------------------------------------------------------
local function newClient()
	local C: any = { attrs = { ClientMode = "Driving" }, sigs = {}, sent = {}, shown = {}, dnc = {}, override = nil, listeners = {}, bar = {} }
	local P: any = {}
	C.player = P
	P.UserId = 1
	function P:GetAttribute(k)
		return C.attrs[k]
	end
	function P:GetAttributeChangedSignal(k)
		C.sigs[k] = C.sigs[k] or signal()
		return C.sigs[k]
	end
	function P:SetAttribute(k, v)
		C.attrs[k] = v
		if C.sigs[k] then
			C.sigs[k]:fire()
		end
	end
	local pgKids = {}
	C.pgKids = pgKids
	local PG = { FindFirstChild = function(_, n) return pgKids[n] end }
	local UIf = {
		WaitForChild = function(_, n) return { __module = n } end,
		FindFirstChild = function(_, n) return if n == "AdminRunResults" then { __module = n } else nil end,
	}
	local PS = {
		WaitForChild = function(_, n)
			if n == "UI" then
				return UIf
			end
			return { WaitForChild = function(_, m) return { __module = m } end }
		end,
		FindFirstChild = function(_, n) return if n == "UI" then UIf else nil end,
	}
	PS.UI = UIf
	P.PlayerScripts = PS
	function P:FindFirstChild(n)
		return if n == "PlayerScripts" then PS else nil
	end
	function P:FindFirstChildOfClass(c)
		return if c == "PlayerGui" then PG else nil
	end
	local folder = { GetAttributeChangedSignal = function() return signal() end, GetAttribute = function() return nil end }
	local AAf = { WaitForChild = function(_, n) return { __module = n } end }
	local Sharedf = { WaitForChild = function(_, n) return if n == "AdminAbuse" then AAf else { __module = n } end }
	local RSf = { WaitForChild = function(_, n) return if n == "Shared" then Sharedf else folder end }
	local beatFn = nil
	local services = {
		Players = { LocalPlayer = P }, ReplicatedStorage = RSf, RunService = { Heartbeat = { Connect = function(_, fn) beatFn = fn end } },
		SocialService = {},
	}
	local fakeGame = { GetService = function(_, n) return services[n] or error("sim: no service " .. tostring(n)) end }
	local mods = {
		Net = { send = function(...) table.insert(C.sent, { ... }) end, listen = function(n, fn) C.listeners[n] = fn end },
		State = { FolderName = "AdminAbuseState", get = function() return nil end },
		RunMusic = { start = function() end, stop = function() end, step = function() end },
		AdminBanner = { announce = function() end, step = function() end },
		AdminAbusePanel = { mount = function() end },
		AdminRunBar = {
			show = function() C.bar.shown = true end, hide = function() C.bar.shown = false end, set = function() end, step = function() end,
			toast = function(t) C.bar.toast = t end,
		},
		AdminRunResults = { show = function(d) table.insert(C.shown, { d = d, at = os.clock() }) end },
		DayNightController = {
			override = function() return C.override end,
			setOverride = function(n) C.override = n table.insert(C.dnc, n or "clock") end,
		},
		DayNightConfig = { NightClock = 23.5, Overrides = {} },
	}
	local chunk = assert(loadstring(source("StarterPlayer/StarterPlayerScripts/Controllers/AdminAbuseController"), "=AdminAbuseController"))
	setfenv(chunk, env({
		game = fakeGame, workspace = { FindFirstChild = function() return nil end }, script = { Name = "AdminAbuseController" },
		require = function(m)
			local n = m.__module
			if n == "Config" then
				return diskConfig()
			end
			return mods[n] or error("sim: no module " .. tostring(n))
		end,
	}))
	C.ctl = chunk()
	C.ctl:Init()
	C.ctl:Start()
	function C.beat()
		beatFn(0.3)
	end
	return C
end

-- caught at 8:00 with 4 marks, under the busted screen
local A = newClient()
A.player:SetAttribute("AdminRun", true)
A.beat()
check(A.override == "AdminRun" and A.bar.shown == true, "run on: night and the bar (" .. tostring(A.override) .. ")")
A.pgKids.RoadsterBusted = true
A.player:SetAttribute("RunTime", 480)
A.player:SetAttribute("RunPaid", 4)
A.player:SetAttribute("RunOver", "caught")
A.player:SetAttribute("AdminRun", nil)
local caughtAt = os.clock()
A.beat()
check(A.override == nil and A.dnc[#A.dnc] == "clock", "caught: the run's night dropped, back to the clock (day, or the night setting): " .. table.concat(A.dnc, " > "))
task.wait(1.2)
check(#A.shown == 0, "not over the busted screen")
A.pgKids.RoadsterBusted = nil
local goneAt = os.clock()
task.wait(0.5)
check(#A.shown == 1, "shown once the busted screen is gone (" .. #A.shown .. ")")
local s1 = A.shown[1]
check(s1 and s1.d.why == "caught" and s1.d.seconds == 480 and s1.d.paid == 4, "caught: 8:00, 4 marks")
if s1 then
	table.insert(notes, string.format("caught: shown %.2f s after the busted screen went (%.2f s after caught)", s1.at - goneAt, s1.at - caughtAt))
end
-- a run that ended on an earlier visit: never in it here
local B = newClient()
B.player:SetAttribute("RunPaid", 3)
B.player:SetAttribute("RunOver", "caught")
task.wait(0.9)
check(#B.shown == 0, "no results for a run that ended before this visit")
-- the 30 minutes: the full bar's hold first, then the results with the whole time
local D = newClient()
D.player:SetAttribute("AdminRun", true)
D.beat()
D.listeners.AdminAbuse("runPaid", { i = 10, paint = "Blaze" })
D.player:SetAttribute("RunTime", Config.Run.Total - 1)
D.player:SetAttribute("RunPaid", 10)
D.player:SetAttribute("RunOver", "done")
D.player:SetAttribute("AdminRun", nil)
local doneAt = os.clock()
D.beat()
check(D.override == "AdminRun", "done: night kept through the full bar's hold")
task.wait(5.0)
D.beat()
check(#D.shown == 0, "done: not before the hold is over")
task.wait(0.8)
D.beat()
check(D.override == nil, "done: back to the clock after the hold")
check(#D.shown == 1 and D.shown[1].d.why == "done" and D.shown[1].d.seconds == Config.Run.Total and D.shown[1].d.paid == 10, "done: the whole run's time, 10 marks")
if D.shown[1] then
	table.insert(notes, string.format("done: shown %.2f s after the last mark", D.shown[1].at - doneAt))
end

return { passed = passed, failed = #fails, fails = fails, notes = notes }
end
