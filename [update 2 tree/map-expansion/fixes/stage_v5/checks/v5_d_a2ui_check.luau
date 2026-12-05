--!nocheck
-- fixes/stage_v5/checks/v5_d_a2ui_check.luau (V5 2026-11-28, job D): fixes/stage_a2/checks/a2_ui_check.luau carried onto the V5
-- stage (its fake: ../../stage_a2/checks/a2_fake.luau). Job D's changes (design section 10): H no longer holds before = after
-- (the HUD changes by design): it now proves both build, nothing warns, and out of a dive nothing of the new HUD shows; A's
-- DIVE AGAIN sits under the HUD's root (in units x the HUD's scale): its place is read through that scale, the phone's gap
-- over the speed pill in units. The pill-under-the-bar checks go (the readout is at the bottom centre now). M / R (MONEY
-- RUN) unchanged and MUST hold; S / Y (RING RUN's bar and results: job U's files) are as a2_ui_check had them: their numbers
-- (goal 58, 23 rings) are U's to carry. What follows is a2_ui_check's header.
-- fixes/stage_a2/checks/a2_ui_check.luau (RING RUN 2026-11-27, contract A2b "C", design A2 6.4.3 / 6.5; Lune 0.10.5): THE CLIENT
-- UI, RUN off the engine on ./a2_fake.luau (the game's own modules from src + the stage's files; no layout engine, no
-- rendering, no tweens played). Run:
--   lune run "<MX>/fixes/stage_a2/checks/a2_ui_check.luau"
--   M  MONEY RUN's bar, BEFORE / AFTER: UI/AdminEventBar of pre/src and of the stage, each built by Bar.show() on four
--      screens and stepped through five counts, a toast: every instance and every property it set dumped and compared.
--      Byte-for-byte the same = MONEY RUN draws exactly as today.
--   R  The results, BEFORE / AFTER: UI/AdminRunResults' show (RUN FROM THE CIA, caught and done, paid 0 .. 10), showEvent and
--      showEventMarks (MONEY RUN), showRewards (a code): dumped and compared.
--   H  UI/SkydiveHud, BEFORE / AFTER, out of the event: on foot, on a pad, a dive (PC and phone): the same instances and
--      properties apart from the new DIVE AGAIN button's own subtree (hidden), the pill where it was.
--   S  RING RUN's bar (SkyConfig.barSpec()): PC / tablet / phone / a small phone: inside the screen with its 16 px gutters,
--      the title whole, ten rewards at markNeed(i) / goal, the last the prize (the rims' stand-in where no 3D wheel), the count
--      "23" / "/ 58", ENDS IN in the event's minutes, the sky theme's colours on its fill and edges.
--   Y  RING RUN's results (showSky): RING RUN, "58 RINGS   BEST 31", the cards, the prize card; nothing earned: one dim 0 card.
--   A  DIVE AGAIN and the pill in the event (the stage's SkydiveHud): shown when free with time left, hidden in a dive / film /
--      chase / quest / the last 30 s; its key bound (U, L3) only while shown; a press sends "again" once a rest; on a phone
--      bottom centre over the speed pill, clear of the cash bar and the jump button; the pill under the bar's bottom.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local F = require("../../stage_a2/checks/a2_fake")

local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local WORK = ROOT .. "[update 2 tree/map-expansion/"
local ST = WORK .. "fixes/stage_v5/src/"
local PRE = WORK .. "fixes/stage_v5/pre/src/"
local SRC = ROOT .. "src/"
local FAKE = WORK .. "fixes/stage_a2/checks/fake/"
local V2 = roblox.Vector2.new
local UDim2 = roblox.UDim2

local pass, fail = 0, 0
local fails, notes = {}, {}
local tally = {}
local function check(name: string, ok: any, detail: any?)
	local sec = string.sub(name, 1, 1)
	tally[sec] = (tally[sec] or 0) + 1
	if ok then
		pass += 1
	else
		fail += 1
		table.insert(fails, name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local function note(s)
	table.insert(notes, s)
end
-- where two dumps first differ
local function firstDiff(a: string, b: string): string
	local la, lb = string.split(a, "\n"), string.split(b, "\n")
	for i = 1, math.max(#la, #lb) do
		if la[i] ~= lb[i] then
			return ("line %d:\n  before %s\n  after  %s"):format(i, tostring(la[i]), tostring(lb[i]))
		end
	end
	return "same"
end
local SCREENS = { { "pc", 1920, 1080 }, { "tablet", 1280, 960 }, { "phone", 852, 393 }, { "small", 667, 375 } }

-- a world on src with these stage files over it (rel -> disk), UISounds left out (its sounds are no-ops then)
local function world(over: { [string]: string }, screen: any, extra: any?)
	local files = F.tree(SRC, over, { UISounds = true, ItemPreview = true })
	local W = F.world({ files = files, screen = screen, touch = extra and extra.touch, lastInput = extra and extra.lastInput })
	W.read = function(o, k)
		if k == "AbsolutePosition" then
			return V2(0, 0)
		elseif k == "AbsoluteSize" then
			return screen
		end
		return nil
	end
	return W
end
local SKY_FILES = {
	["Shared/AdminAbuse/SkyConfig.lua"] = ST .. "Shared/AdminAbuse/SkyConfig.lua",
	["Shared/SkydiveConfig.lua"] = ST .. "Shared/SkydiveConfig.lua",
	["Shared/Skydive.lua"] = ST .. "Shared/Skydive.lua",
	["Shared/AdminAbuse/State.lua"] = ST .. "Shared/AdminAbuse/State.lua",
	["Shared/Config.lua"] = ST .. "Shared/Config.lua",
}
local function with(base: any, more: any): any
	local t = table.clone(base)
	for k, v in more do
		t[k] = v
	end
	return t
end

---------------------------------------------------------------------------------------------------------------------
-- M  MONEY RUN's bar before / after
---------------------------------------------------------------------------------------------------------------------
local function moneyBar(dir: string): (string, number)
	local out, count = {}, 0
	for _, sc in SCREENS do
		local screen = V2(sc[2], sc[3])
		local W = world({ ["Client/UI/AdminEventBar.lua"] = dir .. "Client/UI/AdminEventBar.lua" }, screen)
		local Bar = W.require("Players.Tester.PlayerScripts.UI.AdminEventBar")
		local E = W.require("ReplicatedStorage.Shared.AdminAbuse.EventConfig")
		local holder = W.inst("Frame", "Holder", W.playerGui)
		Bar.debugScreen = screen
		Bar.debugParent = holder
		Bar.now = function()
			return W.now
		end
		Bar.show()
		for _, share in { 0, 0.15, 0.3124, 0.55, 1 } do
			Bar.set({ untilT = W.now + E.Total - 1, total = math.floor(E.goal() * share), goal = E.goal(), go = W.now - 161, own = 2, shared = 3 })
			for _ = 1, 8 do
				W.now += 0.05
				Bar.step(0.05)
			end
			Bar.toast("+$2,500")
			local d, n = F.dump(holder)
			table.insert(out, ("== %s %.4f\n%s"):format(sc[1], share, d))
			count += n
		end
		-- the tweens it asked for (the pops, the toast's fade): their targets and properties
		local tw = {}
		for _, t in W.tweens do
			local props = {}
			for k, v in t.props do
				table.insert(props, k .. "=" .. F.valueText(v))
			end
			table.sort(props)
			table.insert(tw, t.o.Name .. ":" .. table.concat(props, ","))
		end
		table.insert(out, "tweens " .. table.concat(tw, " | "))
		Bar.hide()
		table.insert(out, "after hide: " .. #W.playerGui:GetChildren() .. " guis; AdminRunBottom " .. tostring(W.player:GetAttribute("AdminRunBottom")))
	end
	return table.concat(out, "\n"), count
end
do
	local okA, a, na = pcall(moneyBar, PRE)
	local okB, b, nb = pcall(moneyBar, ST)
	check("M MONEY RUN's bar builds before", okA, if okA then nil else a)
	check("M MONEY RUN's bar builds after", okB, if okB then nil else b)
	if okA and okB then
		check("M MONEY RUN's bar: every instance and property the same, before and after (4 screens x 5 counts)", a == b, firstDiff(a, b))
		note(("M MONEY RUN's bar: %d instance rows compared (before %d, after %d), %d bytes of dump"):format(na, na, nb, #a))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- R  the results before / after
---------------------------------------------------------------------------------------------------------------------
local function results(dir: string, sky: boolean?): string
	local out = {}
	for _, sc in { SCREENS[1], SCREENS[3] } do
		local screen = V2(sc[2], sc[3])
		local over = { ["Client/UI/AdminRunResults.lua"] = dir .. "Client/UI/AdminRunResults.lua" }
		if sky then
			over = with(over, SKY_FILES)
		end
		local W = world(over, screen)
		local R = W.require("Players.Tester.PlayerScripts.UI.AdminRunResults")
		R.debugScreen = screen
		local calls = {
			{ "show", { why = "caught", seconds = 95, paid = 0 } }, { "show", { why = "caught", seconds = 400, paid = 4 } },
			{ "show", { why = "done", seconds = 1800, paid = 10 } },
			{ "showEvent", { bags = 0, cash = 0, own = 0, shared = 0, best = 0 } },
			{ "showEvent", { bags = 1234, cash = 18450, own = 5, shared = 3, best = 161 } },
			{ "showEvent", { bags = 99999, cash = 120000, own = 10, shared = 10, best = 240 } },
			{ "showEventMarks", { kind = "shared", from = 4, to = 7 } }, { "showEventMarks", { kind = "own", from = 9, to = 10 } },
			{ "showRewards", { items = { { kind = "cash", amount = 5000 }, { kind = "crate", tier = "Street", count = 2 }, { kind = "boost", mult = 2, seconds = 900 } } } },
		}
		for _, c in calls do
			local before = #W.playerGui:GetChildren()
			local g = R[c[1]](c[2])
			local d = if g then (F.dump(g)) else "nil"
			table.insert(out, ("== %s %s %s\n%s"):format(sc[1], c[1], tostring(#W.playerGui:GetChildren() - before), d))
		end
	end
	return table.concat(out, "\n")
end
do
	local okA, a = pcall(results, PRE)
	local okB, b = pcall(results, ST)
	check("R the results build before", okA, if okA then nil else a)
	check("R the results build after", okB, if okB then nil else b)
	if okA and okB then
		check("R RUN FROM THE CIA's, MONEY RUN's and a code's results: the same, before and after", a == b, firstDiff(a, b))
		note(("R results: %d bytes of dump compared (9 popups x 2 screens)"):format(#a))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- H  SkydiveHud out of the event, before / after (the DIVE AGAIN subtree left out of the after's dump)
---------------------------------------------------------------------------------------------------------------------
local HUD_FILES = with(SKY_FILES, {
	["Client/Controllers/SkydiveController.lua"] = FAKE .. "SkydiveController.lua",
	["Shared/Net.lua"] = FAKE .. "Net.lua",
})
local function hudWorld(dir: string, sc: any, touch: boolean)
	local screen = V2(sc[2], sc[3])
	local W = world(with(HUD_FILES, { ["Client/UI/SkydiveHud.lua"] = dir .. "Client/UI/SkydiveHud.lua" }), screen, { touch = touch })
	local cam = W.workspace.CurrentCamera
	rawget(cam, "_p").CFrame = roblox.CFrame.new(2600, 9000, 3900)
	rawget(cam, "_p").WorldToViewportPoint = function(_, _p)
		return roblox.Vector3.new(screen.X * 0.5, screen.Y * 0.4, 50), true
	end
	local SC = W.require("Players.Tester.PlayerScripts.Controllers.SkydiveController")
	local Hud = W.require("Players.Tester.PlayerScripts.UI.SkydiveHud")
	Hud:Start()
	local function frame(state)
		SC.current = state
		W.services.RunService.RenderStepped:Fire(1 / 60)
	end
	return W, Hud, SC, frame
end
local STATES = {
	{ "foot", { diving = false } },
	{ "pad", { diving = false, offer = nil } },
	{ "dive", { diving = true, phase = "fall", height = 3400, rings = 7, need = 23, pos = roblox.Vector3.new(2600, 9000, 3900), passed = {}, canSwitch = true, locked = true, first = true } },
	{ "canopy", { diving = true, phase = "canopy", height = 120, rings = 21, need = 23, pos = roblox.Vector3.new(2200, 300, 3300), passed = {}, canSwitch = true, locked = false } },
}
local function hudDump(dir: string, sc: any, touch: boolean): string
	local W, _, _, frame = hudWorld(dir, sc, touch)
	W.player:SetAttribute("ClientMode", "OnFoot")
	local out = {}
	for _, s in STATES do
		if s[1] == "pad" then
			W.player:SetAttribute("SkyArm", W.now - 0.4)
		else
			W.player:SetAttribute("SkyArm", nil)
		end
		frame(s[2])
		frame(s[2])
		local g = W.playerGui:FindFirstChild("SkydiveHud")
		local d = if g then (F.dump(g, function(o)
			return o.Name == "DiveAgain"
		end)) else "none"
		table.insert(out, "== " .. s[1] .. "\n" .. d)
	end
	table.insert(out, "warns " .. table.concat(W.warns, " | "))
	return table.concat(out, "\n")
end
for _, dev in { { SCREENS[1], false }, { SCREENS[4], true } } do
	local okA, a = pcall(hudDump, PRE, dev[1], dev[2])
	local okB, b = pcall(hudDump, ST, dev[1], dev[2])
	check("H SkydiveHud builds before (" .. dev[1][1] .. ")", okA, if okA then nil else a)
	check("H SkydiveHud builds after (" .. dev[1][1] .. ")", okB, if okB then nil else b)
	if okA and okB then
		-- V5: the HUD changes by design (section 10): before / after are no longer the same; out of a dive nothing shows
		check(("H (V5) SkydiveHud (%s): the HUD changed as designed (a root in units)"):format(dev[1][1]), a ~= b and string.find(b, "Frame Root", 1, true) ~= nil)
		check(("H (V5) SkydiveHud (%s): on foot nothing of it shows"):format(dev[1][1]), (function()
			local foot = string.match(b, "== foot\n(.-)\n== pad")
			return foot ~= nil and not string.find(foot, "Name=Pill[^\n]*Visible=true") and not string.find(foot, "Name=Switch[^\n]*Visible=true")
		end)())
		check(("H SkydiveHud (%s): no warning from its frame"):format(dev[1][1]), not string.find(b, "warns [^\n]*%S", 1) or string.match(b, "warns (.*)$") == "", string.match(b, "warns (.*)$"))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- S  RING RUN's bar
---------------------------------------------------------------------------------------------------------------------
do
	for _, sc in SCREENS do
		local screen = V2(sc[2], sc[3])
		local W = world(with(SKY_FILES, { ["Client/UI/AdminEventBar.lua"] = ST .. "Client/UI/AdminEventBar.lua" }), screen)
		local ok, err = pcall(function()
			local Bar = W.require("Players.Tester.PlayerScripts.UI.AdminEventBar")
			local K = W.require("ReplicatedStorage.Shared.AdminAbuse.SkyConfig")
			local holder = W.inst("Frame", "Holder", W.playerGui)
			Bar.debugScreen = screen
			Bar.debugParent = holder
			Bar.now = function()
				return W.now
			end
			local spec = K.barSpec()
			local goal = K.goal()
			Bar.show(spec)
			Bar.set({ untilT = W.now + K.Total - 1, total = 23, goal = goal, own = 0, shared = 3 })
			for _ = 1, 40 do
				W.now += 0.05
				Bar.step(0.05)
			end
			local root = holder:FindFirstChild("Event")
			check(("S %s: the bar is built"):format(sc[1]), root ~= nil)
			local rootW = root.Size.X.Offset
			check(("S %s: inside the screen with 16 px gutters (%d of %d)"):format(sc[1], rootW, sc[2]), rootW <= sc[2] - 32, rootW)
			local title = root:FindFirstChild("Title")
			check(("S %s: the title is FLY THROUGH THE RINGS"):format(sc[1]), title and title.Text == "FLY THROUGH THE RINGS", title and title.Text)
			local tw = math.floor(#title.Text * title.TextSize * 0.62 + 0.5)
			check(("S %s: the title fits the bar"):format(sc[1]), tw + title.TextSize * 0.4 <= rootW, ("%d + %d vs %d"):format(tw, title.TextSize, rootW))
			local got, gl = root:FindFirstChild("Got", true), root:FindFirstChild("Goal", true)
			check(("S %s: the count reads 23 / %d"):format(sc[1], goal), got and got.Text == "23" and gl and gl.Text == "/ " .. goal, (got and got.Text or "?") .. " " .. (gl and gl.Text or "?"))
			check(("S %s: a ring glyph from frames by the count, no image"):format(sc[1]), root:FindFirstChild("Ring", true) ~= nil and root:FindFirstChild("RingEdge", true) ~= nil)
			local holderBar = root:FindFirstChild("Holder")
			local marksOk, n = true, 0
			for i = 1, 10 do
				local slot = holderBar:FindFirstChild("Reward" .. i)
				if slot then
					n += 1
					local want = K.markNeed(i, goal) / goal
					if math.abs(slot.Position.X.Scale - want) > 1e-6 then
						marksOk = false
					end
				end
			end
			check(("S %s: ten rewards, each at markNeed(i) / goal"):format(sc[1]), n == 10 and marksOk)
			local last = holderBar:FindFirstChild("Reward10")
			local lastText = last and last:FindFirstChild("Cash")
			check(("S %s: the last reward says EXCLUSIVE"):format(sc[1]), lastText and lastText.Text == "EXCLUSIVE", lastText and lastText.Text)
			local img = last and last:FindFirstChildWhichIsA("Frame") and last:FindFirstChild("Disc")
			local stand = false
			for _, d in last:GetDescendants() do
				if d.ClassName == "ImageLabel" and d.Image == K.Icons.rims then
					stand = true
				end
			end
			check(("S %s: the prize without a 3D wheel here: the garage's RIMS icon"):format(sc[1]), stand)
			local r2 = holderBar:FindFirstChild("Reward2"):FindFirstChild("Cash")
			local r3 = holderBar:FindFirstChild("Reward3"):FindFirstChild("Cash")
			check(("S %s: $2.5K and 1 Crate under their circles"):format(sc[1]), r2.Text == "2.5K" and r3.Text == "1 Crate", r2.Text .. " / " .. r3.Text)
			local time = root:FindFirstChild("Time", true)
			check(("S %s: ENDS IN the event's 6:00 (5:57 two seconds in)"):format(sc[1]), time and time.Text == "5:57", time and time.Text)
			-- the theme: the fill's gradient runs sky blue to ice white; the reached marks' gradient; the title's edge navy
			local fill = root:FindFirstChild("Fill", true)
			local fg = fill and fill:FindFirstChildOfClass("UIGradient")
			local okC = fg ~= nil and string.find(tostring(fg.Color), "0.25", 1, true) ~= nil
			check(("S %s: the fill in the sky theme's blues (its gradient set)"):format(sc[1]), fg ~= nil)
			local ts = title:FindFirstChildOfClass("UIStroke")
			check(("S %s: the title's edge is the theme's navy"):format(sc[1]), ts and ts.Color == K.Theme.Edge)
			-- the reached marks (23 rings: 1, 2, 3 at 6, 12, 18) lit, the 4th next
			local lit = 0
			for i = 1, 10 do
				local disc = holderBar:FindFirstChild("Reward" .. i):FindFirstChild("Disc")
				local rg = disc and disc:FindFirstChild("Reached")
				if rg and rg.Enabled then
					lit += 1
				end
			end
			check(("S %s: 23 rings light the first %d marks"):format(sc[1], K.marksPassed(23, goal)), lit == K.marksPassed(23, goal), lit)
			-- its height: title, count, bar + rewards, clock, toast
			local h = 0
			for _, c in root:GetChildren() do
				if c:IsA("GuiObject") then
					h += c.Size.Y.Offset
				end
			end
			note(("S %s %dx%d: the bar %d px wide (%.0f %%), about %d px tall (%.0f %% of the height)"):format(sc[1], sc[2], sc[3], rootW, 100 * rootW / sc[2], h, 100 * h / sc[3]))
			check(("S %s: the bar stays in the top third"):format(sc[1]), h < sc[3] * 0.34, h)
			-- a new goal (the server's SkyGoal) re-lays the marks
			Bar.set({ untilT = W.now + 100, total = 23, goal = 69, own = 0, shared = 3 })
			W.now += 0.05
			Bar.step(0.05)
			local root2 = holder:FindFirstChild("Event")
			local s5 = root2:FindFirstChild("Holder"):FindFirstChild("Reward5")
			check(("S %s: a new goal re-lays the marks (69: mark 5 at 35 / 69)"):format(sc[1]), math.abs(s5.Position.X.Scale - 35 / 69) < 1e-6, s5.Position.X.Scale)
			-- back to the MONEY RUN: the bar shows MONEY RUN's title again
			Bar.show()
			local t3 = holder:FindFirstChild("Event"):FindFirstChild("Title")
			check(("S %s: Bar.show() with no spec is the MONEY RUN's again"):format(sc[1]), t3 and t3.Text == "COLLECT THE MONEYBAGS", t3 and t3.Text)
			Bar.hide()
			local _ = okC
		end)
		check(("S %s: RING RUN's bar ran"):format(sc[1]), ok, err)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Y  RING RUN's results
---------------------------------------------------------------------------------------------------------------------
do
	local screen = V2(1920, 1080)
	local W = world(with(SKY_FILES, { ["Client/UI/AdminRunResults.lua"] = ST .. "Client/UI/AdminRunResults.lua" }), screen)
	local ok, err = pcall(function()
		local R = W.require("Players.Tester.PlayerScripts.UI.AdminRunResults")
		local K = W.require("ReplicatedStorage.Shared.AdminAbuse.SkyConfig")
		R.debugScreen = screen
		local g = R.showSky({ id = "x", why = "time", rings = 58, paid = 10, best = 31, dives = 3, goal = 58 })
		check("Y showSky builds", g ~= nil)
		local title = g:FindFirstChild("Title", true)
		check("Y the title RING RUN", title and title.Text == "RING RUN", title and title.Text)
		local line = g:FindFirstChild("Time", true)
		check("Y the line 58 RINGS   BEST 31", line and line.Text == "58 RINGS   BEST 31", line and line.Text)
		local items = R.itemsForSky({ paid = 10 })
		local kinds = {}
		for _, it in items do
			table.insert(kinds, it.kind .. (if it.tier then ":" .. it.tier .. "x" .. it.count elseif it.amount then ":" .. it.amount else ""))
		end
		check("Y all ten marks: $56,000, 2 Street, 2 Pro, the rims", table.concat(kinds, " ") == "cash:56000 crate:Streetx2 crate:Prox2 prizeRims", table.concat(kinds, " "))
		local rimsCard = g:FindFirstChild("Item4", true)
		local amt = rimsCard and rimsCard:FindFirstChild("Amount", true)
		check("Y the prize card says EXCLUSIVE", amt and amt.Text == "EXCLUSIVE", amt and amt.Text)
		local art = rimsCard and rimsCard:FindFirstChild("Art", true)
		check("Y no 3D wheel here: the RIMS icon stands in", art and art.Image == K.Icons.rims, art and art.Image)
		local panel = g:FindFirstChild("Panel", true)
		check("Y the panel in the sky theme", panel and panel.BackgroundColor3 == K.Theme.Panel)
		local four = R.itemsForSky({ paid = 4 })
		check("Y four marks: $11,000 and a Street crate", #four == 2 and four[1].amount == 11000 and four[2].tier == "Street" and four[2].count == 1)
		local none = R.itemsForSky({ paid = 0 })
		check("Y nothing earned: one dim 0 card", #none == 1 and none[1].kind == "none")
		local g0 = R.showSky({ rings = 3, paid = 0, best = 3 })
		local a0 = g0:FindFirstChild("Item1", true):FindFirstChild("Amount", true)
		check("Y the 0 card reads 0", a0 and a0.Text == "0", a0 and a0.Text)
	end)
	check("Y RING RUN's results ran", ok, err)
end

---------------------------------------------------------------------------------------------------------------------
-- A  DIVE AGAIN and the pill in the event (the stage's SkydiveHud)
---------------------------------------------------------------------------------------------------------------------
for _, dev in { { SCREENS[1], false }, { SCREENS[4], true }, { SCREENS[2], true } } do
	local sc, touch = dev[1], dev[2]
	local ok, err = pcall(function()
		local W, Hud, _, frame = hudWorld(ST, sc, touch)
		local Net = W.require("ReplicatedStorage.Shared.Net")
		local K = W.require("ReplicatedStorage.Shared.AdminAbuse.SkyConfig")
		local SDK = W.require("ReplicatedStorage.Shared.SkydiveConfig")
		local state = W.inst("Folder", "AdminAbuseState", W.find("ReplicatedStorage"))
		local p = W.player
		p:SetAttribute("ClientMode", "OnFoot")
		local g = W.playerGui:FindFirstChild("SkydiveHud")
		local again = g:FindFirstChild("DiveAgain", true) -- (V5: under the HUD's root)
		local rootS = g:FindFirstChild("Root"):FindFirstChildOfClass("UIScale")
		local CAS = W.services.ContextActionService
		local foot = { diving = false }
		frame(foot)
		check(("A %s: no event: DIVE AGAIN hidden, no key bound"):format(sc[1]), again.Visible == false and CAS.actions.RoadsterSkyAgain == nil)
		state:SetAttribute("SkyId", "ev1")
		state:SetAttribute("SkyUntil", W.now + 200)
		p:SetAttribute("SkyEvent", true)
		frame(foot)
		check(("A %s: in the event, free: DIVE AGAIN shown"):format(sc[1]), again.Visible == true)
		check(("A %s: its key bound only off touch (U, L3)"):format(sc[1]), (CAS.actions.RoadsterSkyAgain ~= nil) == (not touch))
		if not touch then
			local keys = CAS.actions.RoadsterSkyAgain.keys
			check(("A %s: the keys are U and L3"):format(sc[1]), keys[1] == F.Enum.KeyCode.U and keys[2] == F.Enum.KeyCode.ButtonL3)
		end
		-- its look: the face's gradient, lip, shadow, well, ink chevrons, no word
		local face = again:FindFirstChild("Face")
		local words = 0
		for _, d in again:GetDescendants() do
			local glyph = face:FindFirstChild("Glyph", true)
			if (d.ClassName == "TextLabel" or d.ClassName == "TextButton") and d.Text ~= "" and not (glyph and d:IsDescendantOf(glyph)) then
				words += 1
			end
		end
		check(("A %s: SKY DIVE's look: a lip, a shadow, a lit face, a well"):format(sc[1]), again:FindFirstChild("Lip") ~= nil and again:FindFirstChild("Shadow") ~= nil
			and face:FindFirstChildOfClass("UIGradient") ~= nil and face:FindFirstChild("Well", true) ~= nil)
		local st = face:FindFirstChildOfClass("UIStroke")
		check(("A %s: the face's stroke a darker shade of it, on its edge"):format(sc[1]), st and st.Color == roblox.Color3.fromRGB(14, 88, 120) and tostring(st.BorderStrokePosition) ~= "nil")
		check(("A %s: no word on it (the key cap aside)"):format(sc[1]), words == 0, words)
		local cap = face:FindFirstChild("Glyph", true)
		check(("A %s: the device's key on it (keyboard: a cap; touch: none)"):format(sc[1]), (function()
			local n = 0
			for _, d in cap:GetDescendants() do
				if d:IsA("GuiObject") then
					n += 1
				end
			end
			return n > 0
		end)() == (not touch) and cap.Visible == (not touch))
		-- where it is: bottom centre; on a phone over the speed pill (6 + 34 px), clear of the cash bar and the jump button
		-- V5: in the HUD's units under its root (px = units x the root's scale)
		local s = rootS.Scale
		local pos, size = again.Position, again.Size
		local w, h = size.X.Offset * s, size.Y.Offset * s
		local cx = pos.X.Offset * s
		local left, right = cx - w / 2, cx + w / 2
		local bottomGap = sc[3] - pos.Y.Offset * s
		check(("A %s: bottom centre"):format(sc[1]), math.abs(cx - sc[2] / 2) <= s + 0.5 and again.AnchorPoint == V2(0.5, 1), cx)
		if sc[1] == "small" then
			check("A small phone: over the HUD's speed pill (its top 40 units up, + 6)", bottomGap >= 46 * s, bottomGap)
			check("A small phone: clear of the cash bar (its right edge (12 + 127.5) units)", left > (12 + 127.5) * s, left)
			check("A small phone: clear of the jump button (x >= width - 120)", right < sc[2] - 120, right)
		end
		note(("A %s %dx%d: DIVE AGAIN %d x %d at the bottom centre, %d px up (x %d .. %d)"):format(sc[1], sc[2], sc[3], w, h, bottomGap, left, right))
		-- a press: "again" once, then a rest
		Hud.again()
		Hud.again()
		local n = 0
		for _, s in Net.sent do
			if s[1] == "Skydive" and s[2] == "again" then
				n += 1
			end
		end
		check(("A %s: a press sends Skydive again, once a rest"):format(sc[1]), n == 1, n)
		local function sends()
			local k = 0
			for _, s in Net.sent do
				if s[1] == "Skydive" and s[2] == "again" then
					k += 1
				end
			end
			return k
		end
		-- (S: a refused "again" is silent) 5 s on, nothing changed: still resting, dimmed, not sent again
		W.clock += 5
		frame(foot)
		Hud.again()
		check(("A %s: a refused press is not asked again into the same state (dimmed)"):format(sc[1]), sends() == 1 and face.BackgroundTransparency > 0.3, sends())
		-- the state changes (the islet's car comes): pressable again
		p:SetAttribute("SkyCar", W.now)
		frame(foot)
		Hud.again()
		check(("A %s: after a change it may be pressed again"):format(sc[1]), sends() == 2, sends())
		p:SetAttribute("SkyCar", nil)
		-- and never held longer than AGAIN_HOLD
		W.clock += 25
		frame(foot)
		check(("A %s: at most 20 s dimmed with nothing changed"):format(sc[1]), face.BackgroundTransparency == 0, face.BackgroundTransparency)
		-- hidden whenever something else holds them
		local holds = {
			{ "SkyIntro", 1 }, { "Skydive", "Fall" }, { "Heat", 2 }, { "Arrest", 0.4 }, { "RaceState", "Lobby" }, { "TutorialActive", true },
			{ "TalkActive", true }, { "MissionId", "bank1" },
		}
		for _, hold in holds do
			p:SetAttribute(hold[1], hold[2])
			frame(foot)
			check(("A %s: hidden while %s"):format(sc[1], hold[1]), again.Visible == false and CAS.actions.RoadsterSkyAgain == nil)
			p:SetAttribute(hold[1], nil)
		end
		p:SetAttribute("MissionId", SDK.Mission.Id)
		frame(foot)
		check(("A %s: shown during LEAP OF FAITH (the skydive's own quest)"):format(sc[1]), again.Visible == true)
		p:SetAttribute("MissionId", nil)
		p:SetAttribute("SkyCar", W.now)
		frame(foot)
		check(("A %s: shown while the islet's car waits (the server finishes the wait)"):format(sc[1]), again.Visible == true)
		p:SetAttribute("SkyCar", nil)
		state:SetAttribute("SkyUntil", W.now + K.Again.MinLeft - 1)
		frame(foot)
		check(("A %s: hidden in the event's last %d s"):format(sc[1], K.Again.MinLeft), again.Visible == false)
		state:SetAttribute("SkyUntil", W.now + 200)
		p:SetAttribute("ClientMode", "Garage")
		frame(foot)
		check(("A %s: hidden in the garage"):format(sc[1]), again.Visible == false)
		p:SetAttribute("ClientMode", "Driving")
		frame(foot)
		check(("A %s: shown driving"):format(sc[1]), again.Visible == true)
		-- (V5: the pill-under-the-bar checks go: the readout is at the bottom centre; in a dive DIVE AGAIN hides)
		local dive = STATES[3][2]
		p:SetAttribute("Skydive", "Fall")
		frame(dive)
		local pill = g:FindFirstChild("Pill", true)
		check(("A %s: in a dive DIVE AGAIN hidden, the readout shown"):format(sc[1]), again.Visible == false and pill.Visible == true)
	end)
	check(("A %s: DIVE AGAIN ran"):format(sc[1]), ok, err)
end

for _, n in notes do
	print("NOTE " .. n)
end
for _, f in fails do
	print("FAIL " .. f)
end
local secs = {}
for k, v in tally do
	table.insert(secs, k .. " " .. v)
end
table.sort(secs)
print(("v5_d_a2ui_check (a2_ui_check carried): %d passed, %d failed (%s)"):format(pass, fail, table.concat(secs, ", ")))
process.exit(if fail > 0 then 1 else 0)
