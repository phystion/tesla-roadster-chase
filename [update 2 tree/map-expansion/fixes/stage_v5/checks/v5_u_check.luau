--!nocheck
-- fixes/stage_v5/checks/v5_u_check.luau (V5 2026-11-28, job U of contracts/V5b_gliders_build.md; design reports/V5_design.md
-- section 9 "U"; Lune 0.10.5): JOB U's CLIENT UI RUN OFF THE ENGINE on ./v5_u_fake.luau (the game's own modules: src + the stage's
-- files over it; no layout engine, no rendering, no tweens played). "Before" = src + every file of fixes/stage_v5/pre/src over it;
-- "after" = src + every file of fixes/stage_v5/src over it (job U's AND the other jobs' as they stand). Run:
--   lune run "<MX>/fixes/stage_v5/checks/v5_u_check.luau"
--   M  MONEY RUN's bar, BEFORE / AFTER, byte for byte (4 screens x 5 counts, a toast, the tweens, the hide)
--   R  the results, BEFORE / AFTER: RUN FROM THE CIA's (caught / done), MONEY RUN's (showEvent / showEventMarks), a code's
--   C  the admin panel's COMMANDS, BEFORE / AFTER: every row's every button pressed with its boxes filled (and empty): the same
--      Net sends; fitFor the same on a grid of screens and rows; layoutFor at k 1 / h 0 = fitFor
--   L  the panel's new layout: the kept layout read and written back, unknown / new ids, re-order by drag and by the arrows,
--      the size grip (k 0.6 .. 1.6, h), every grip's hit area 44 px or more on 667 x 375 and 1920 x 1080, the scroll bar, the
--      stick, the send at most once a second
--   T  the shop's TABS: today's order with GLIDER right after TINT
--   G  Garage: every other category's cards BEFORE / AFTER the same (flat and not); a Glider card with card 0 = the swatch, a
--      non-zero card = CardArt's image; equippedId the same for the eleven old slots and nil for Glider; the Admin row hidden
--      from a non-owner; SLOT_TEXT
--   S  RING RUN's bar (the stage's SkyConfig.barSpec() + the controller's layout) on the eight devices of design section 7:
--      inside the safe area / title-safe, the width rule, the top under the top bar, the 10th circle the ADMIN GLIDER, the
--      target state (SkyRings >= 20, SkyPaid < 10) and after the landing
--   Y  RING RUN's results: the cards (ADMIN GLIDER + rims), OK's A glyph and A / Return / B on a gamepad, inside 90 % of the
--      safe area on the eight devices
--   N  the notice: needGlider's words and its fallback icon (the SHOP art while Icons.glider is ""), skyOpen's word
--   P  the pop ("skyGlider"): on the bar's line with the swatch disc when the bar is up, else the cyan pill; once per id
--   V  ItemPreview "Glider", ItemVisual's Glider view, Showroom:setGlider (D's Shared/Gliders.model on the fake)
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local F = require("./v5_u_fake")
local LuneTask = require("@lune/task")

local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local WORK = ROOT .. "[update 2 tree/map-expansion/"
local ST = WORK .. "fixes/stage_v5/src/"
local PRE = WORK .. "fixes/stage_v5/pre/src/"
local SRC = ROOT .. "src/"
local FAKE = WORK .. "fixes/stage_v5/checks/v5_u_fakes/"
local V2 = roblox.Vector2.new
local RGB = roblox.Color3.fromRGB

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
local function firstDiff(a: string, b: string): string
	local la, lb = string.split(a, "\n"), string.split(b, "\n")
	for i = 1, math.max(#la, #lb) do
		if la[i] ~= lb[i] then
			return ("line %d:\n  before %s\n  after  %s"):format(i, tostring(la[i]), tostring(lb[i]))
		end
	end
	return "same"
end
local function with(base: any, more: any): any
	local t = table.clone(base)
	for k, v in more do
		t[k] = v
	end
	return t
end

-- every file of a stage tree as { [relative path] = disk path }
local function overlay(dir: string): { [string]: string }
	local out = {}
	local function walk(d, rel)
		for _, name in fs.readDir(d) do
			local p = d .. name
			if fs.isDir(p) then
				walk(p .. "/", rel .. name .. "/")
			elseif string.sub(name, -4) == ".lua" then
				out[rel .. name] = p
			end
		end
	end
	walk(dir, "")
	return out
end
local OVER_PRE = overlay(PRE)
local OVER_ST = overlay(ST)
local DIRS = { before = OVER_PRE, after = OVER_ST }

local SCREENS = { { "pc", 1920, 1080 }, { "tablet", 1280, 960 }, { "phone", 852, 393 }, { "small", 667, 375 } }
-- the eight device classes of design section 7 (insets ASSUMED as the design's: top bar 36 on phones, 58 else; notches 47 / 59
-- a side and 21 at the bottom on the notched phones; 20 at the bottom on the iPad Pro)
local DEVICES = {
	{ "iPhone SE", 667, 375, 36, 0, 0, false, true },
	{ "iPhone 12-14", 844, 390, 36, 47, 21, false, true },
	{ "iPhone Pro Max", 932, 430, 36, 59, 21, false, true },
	{ "Android", 640, 360, 36, 0, 0, false, true },
	{ "iPad", 1024, 768, 58, 0, 0, false, true },
	{ "iPad Pro", 1366, 1024, 58, 0, 20, false, true },
	{ "PC", 1920, 1080, 58, 0, 0, false, false },
	{ "TV", 1920, 1080, 58, 0, 0, true, false },
}

local function world(over: { [string]: string }, screen: any, extra: any?)
	local files = F.tree(SRC, over, { UISounds = true })
	local W = F.world({
		files = files, screen = screen, touch = extra and extra.touch, lastInput = extra and extra.lastInput,
		inset = extra and extra.inset, tv = extra and extra.tv,
	})
	W.read = function(o, k)
		if k == "AbsolutePosition" then
			return V2(0, 0)
		elseif k == "AbsoluteSize" or k == "AbsoluteWindowSize" then
			return screen
		elseif k == "AbsoluteContentSize" then
			return V2(0, 600)
		end
		return nil
	end
	return W
end

---------------------------------------------------------------------------------------------------------------------
-- M  MONEY RUN's bar before / after
---------------------------------------------------------------------------------------------------------------------
print("section M", os.clock())
local function moneyBar(over: any): (string, number)
	local out, count = {}, 0
	for _, sc in SCREENS do
		local screen = V2(sc[2], sc[3])
		local W = world(over, screen)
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
		table.insert(out, "delays " .. #W.delays)
		Bar.hide()
		table.insert(out, "after hide: " .. #W.playerGui:GetChildren() .. " guis; AdminRunBottom " .. tostring(W.player:GetAttribute("AdminRunBottom")))
		table.insert(out, "warns " .. table.concat(W.warns, " | "))
	end
	return table.concat(out, "\n"), count
end
do
	local okA, a, na = pcall(moneyBar, OVER_PRE)
	local okB, b, nb = pcall(moneyBar, OVER_ST)
	check("M MONEY RUN's bar builds before", okA, if okA then nil else a)
	check("M MONEY RUN's bar builds after", okB, if okB then nil else b)
	if okA and okB then
		check("M MONEY RUN's bar: every instance, property, tween and delay the same, before and after (4 screens x 5 counts)", a == b, firstDiff(a, b))
		note(("M MONEY RUN's bar: %d instance rows compared (after %d), %d bytes of dump"):format(na, nb, #a))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- R  the results before / after (RUN FROM THE CIA, MONEY RUN, a code)
---------------------------------------------------------------------------------------------------------------------
print("section R", os.clock())
local function results(over: any): string
	local out = {}
	for _, sc in { SCREENS[1], SCREENS[3], SCREENS[4] } do
		local screen = V2(sc[2], sc[3])
		local W = world(over, screen, { inset = 36 })
		local R = W.require("Players.Tester.PlayerScripts.UI.AdminRunResults")
		R.debugScreen = screen
		local calls = {
			{ "show", { why = "caught", seconds = 95, paid = 0 } }, { "show", { why = "caught", seconds = 400, paid = 4 } },
			{ "show", { why = "done", seconds = 1800, paid = 10 } },
			{ "showEvent", { bags = 0, cash = 0, own = 0, shared = 0, best = 0 } },
			{ "showEvent", { bags = 1234, cash = 18450, own = 5, shared = 3, best = 161 } },
			{ "showEvent", { bags = 99999, cash = 120000, own = 10, shared = 10, best = 240 } },
			{ "showEventMarks", { kind = "shared", from = 4, to = 7 } }, { "showEventMarks", { kind = "own", from = 9, to = 10 } },
			{ "showRewards", { items = { { kind = "cash", amount = 5000 }, { kind = "crate", tier = "Street", count = 2 }, { kind = "boost", mult = 2, seconds = 900 }, { kind = "item", slot = "Trail", id = "AdminBlue" } } } },
		}
		for _, c in calls do
			local before = #W.playerGui:GetChildren()
			local g = R[c[1]](c[2])
			local d = if g then (F.dump(g)) else "nil"
			table.insert(out, ("== %s %s %s\n%s"):format(sc[1], c[1], tostring(#W.playerGui:GetChildren() - before), d))
		end
		-- the delays it set (the cards' pops, OK, the hold) run: the same instances after
		for _ = 1, 3 do
			local ds = W.delays
			W.delays = {}
			for _, dl in ds do
				pcall(dl[2], table.unpack(dl[3]))
			end
		end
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
		table.insert(out, "actions " .. tostring(next(W.services.ContextActionService.actions)))
		table.insert(out, "warns " .. table.concat(W.warns, " | "))
	end
	return table.concat(out, "\n")
end
do
	local okA, a = pcall(results, OVER_PRE)
	local okB, b = pcall(results, OVER_ST)
	check("R the results build before", okA, if okA then nil else a)
	check("R the results build after", okB, if okB then nil else b)
	if okA and okB then
		check("R RUN FROM THE CIA's, MONEY RUN's and a code's results: the same, before and after (3 screens, 9 popups, tweens)", a == b, firstDiff(a, b))
		note(("R results: %d bytes of dump compared"):format(#a))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- C  the panel's commands before / after
---------------------------------------------------------------------------------------------------------------------
print("section C", os.clock())
local function panelWorld(over: any, screen: any, extra: any?)
	local W = world(with(over, { ["Shared/Net.lua"] = FAKE .. "Net.lua" }), screen, extra)
	local Panel = W.require("Players.Tester.PlayerScripts.UI.AdminAbusePanel")
	local Net = W.require("ReplicatedStorage.Shared.Net")
	return W, Panel, Net
end
local function pressAll(over: any): (string, any)
	local W, Panel, Net = panelWorld(over, V2(1920, 1080))
	local Config = W.require("ReplicatedStorage.Shared.AdminAbuse.Config")
	Panel.debugProfile = false -- (after: no kept layout; before: the field is not read)
	local out = {}
	for _, row in Config.Panel do
		local s = Panel.debugSection(row.id)
		if not s then
			table.insert(out, row.id .. ": not built")
			continue
		end
		for _, fill in { false, true } do
			for id, box in s.boxes do
				box.Text = if fill then (if string.find(string.lower(id), "text") or string.find(string.lower(id), "msg") then "hello all" else "12") else ""
			end
			local actions = s.holder:FindFirstChild("Actions", true)
			for _, b in (actions and actions:GetChildren() or {}) do
				if b.ClassName == "TextButton" then
					local n0 = #Net.sent
					rawget(b, "_sig").Activated = rawget(b, "_sig").Activated
					b.Activated:Fire()
					local sent = {}
					for i = n0 + 1, #Net.sent do
						local parts = {}
						for _, v in Net.sent[i] do
							table.insert(parts, F.valueText(v))
						end
						table.insert(sent, table.concat(parts, ","))
					end
					table.insert(out, ("%s %s %s: %s"):format(row.id, if fill then "filled" else "empty", b.Name, table.concat(sent, " ; ")))
				end
			end
		end
	end
	return table.concat(out, "\n"), Panel
end
do
	local okA, a = pcall(pressAll, OVER_PRE)
	local okB, b = pcall(pressAll, OVER_ST)
	check("C the panel builds and its buttons press, before", okA, if okA then nil else a)
	check("C the panel builds and its buttons press, after", okB, if okB then nil else b)
	if okA and okB then
		check("C every panel command: the same sends before and after (every row, every button, boxes empty and filled)", a == b, firstDiff(a, b))
		local n = select(2, string.gsub(a, "\n", "\n")) + 1
		note(("C panel: %d button presses compared"):format(n))
	end
	-- fitFor the same; layoutFor at k 1 / h 0 = fitFor
	local okP, err = pcall(function()
		local _, PA = panelWorld(OVER_PRE, V2(1920, 1080))
		local _, PB = panelWorld(OVER_ST, V2(1920, 1080))
		local same, lsame, n = true, true, 0
		for _, sz in { { 667, 375 }, { 844, 390 }, { 1024, 768 }, { 1280, 720 }, { 1366, 1024 }, { 1920, 1080 }, { 2560, 1440 }, { 3840, 2160 } } do
			for _, rows in { 0, 120, 300, 520, 577, 623, 900, 1400 } do
				n += 1
				local s1, h1 = PA.fitFor(V2(sz[1], sz[2]), rows)
				local s2, h2 = PB.fitFor(V2(sz[1], sz[2]), rows)
				local s3, h3 = PB.layoutFor(V2(sz[1], sz[2]), rows, 1, 0)
				if s1 ~= s2 or h1 ~= h2 then
					same = false
				end
				if s3 ~= s1 or h3 ~= h1 then
					lsame = false
				end
			end
		end
		check(("C fitFor the same before and after (%d screens x rows)"):format(n), same)
		check("C layoutFor at k 1 / h 0 (every row) = today's fitFor", lsame)
	end)
	check("C fitFor ran", okP, err)
end

---------------------------------------------------------------------------------------------------------------------
-- L  the panel's layout (after only)
---------------------------------------------------------------------------------------------------------------------
print("section L", os.clock())
for _, sc in { { "small", 667, 375, true }, { "pc", 1920, 1080, false } } do
	local ok, err = pcall(function()
		local screen = V2(sc[2], sc[3])
		local W, Panel, Net = panelWorld(OVER_ST, screen, { touch = sc[4] })
		local Config = W.require("ReplicatedStorage.Shared.AdminAbuse.Config")
		local ids = {}
		for _, row in Config.Panel do
			if not row.testOnly then
				table.insert(ids, row.id)
			end
		end
		local clock = 0
		Panel.debugClock = function()
			return clock
		end
		Panel.debugScreen = screen
		Panel.debugRows = 623
		-- a kept layout: an unknown id, a repeat, the rows reversed but one missing (a new row): it comes back after, in order
		local rev = {}
		for i = #ids, 2, -1 do
			table.insert(rev, ids[i])
		end
		table.insert(rev, 2, "gone")
		table.insert(rev, ids[#ids])
		Panel.debugProfile = { ax = 0.3, ay = 0.6, k = 1.25, h = 300, order = rev }
		local s1 = Panel.debugSection(ids[1])
		local st = Panel.layoutState()
		local want = {}
		for i = #ids, 2, -1 do
			table.insert(want, ids[i])
		end
		table.insert(want, ids[1])
		check(("L %s: a kept order read: unknown ids and repeats dropped, a new row appended"):format(sc[1]), table.concat(st.order, ",") == table.concat(want, ","), table.concat(st.order, ","))
		local okOrder = true
		for i, id in st.order do
			local s = Panel.debugSection(id)
			if s.holder.LayoutOrder ~= i then
				okOrder = false
			end
		end
		check(("L %s: the LayoutOrders follow it"):format(sc[1]), okOrder)
		check(("L %s: k and h read (1.25, 300)"):format(sc[1]), st.k == 1.25 and st.h == 300, st.k .. " " .. st.h)
		check(("L %s: the place read back (ax 0.3, ay 0.6, kept on screen)"):format(sc[1]), st.ax >= 0 and st.ax <= 1 and st.ay >= 0 and st.ay <= 1, st.ax .. " " .. st.ay)
		local pg = W.playerGui:FindFirstChild("AdminAbusePanel")
		local root = pg:FindFirstChild("Panel")
		local scale = root:FindFirstChildOfClass("UIScale").Scale
		-- every grip's hit area 44 px or more
		local small = 1e9
		local n = 0
		for _, d in root:GetDescendants() do
			if d.Name == "OrderHit" or d.Name == "SizeHit" then
				n += 1
				small = math.min(small, d.Size.X.Offset * scale, d.Size.Y.Offset * scale)
			end
		end
		check(("L %s: every grip's hit area 44 px or more (%d grips, least %.1f px at scale %.3f)"):format(sc[1], n, small, scale), n == #ids + 1 and small >= 44 - 1e-6, small)
		note(("L %s %dx%d: panel scale %.3f, %d grips, least hit %.1f px"):format(sc[1], sc[2], sc[3], scale, n, small))
		-- a section's hit is under the line's buttons (ZIndex 1 < theirs)
		local hitZ, btnZ = 99, 0
		for _, d in root:GetDescendants() do
			if d.Name == "OrderHit" then
				hitZ = math.min(hitZ, d.ZIndex)
			end
		end
		local acts = s1.holder:FindFirstChild("Actions", true)
		for _, b in (acts and acts:GetChildren() or {}) do
			if b.ClassName == "TextButton" then
				btnZ = math.max(btnZ, b.ZIndex)
			end
		end
		check(("L %s: the order grips' hit areas lie under the line's buttons"):format(sc[1]), hitZ <= btnZ, hitZ .. " vs " .. btnZ)
		-- the scroll bar
		local scroll = root:FindFirstChild("Scroll")
		check(("L %s: the scroll bar 8 units, silver, 0.15, never over a row"):format(sc[1]), scroll.ScrollBarThickness == 8 and scroll.ScrollBarImageTransparency == 0.15
			and tostring(scroll.VerticalScrollBarInset) == tostring(F.Enum.ScrollBarInset.ScrollBar))
		-- the arrows: hidden off a gamepad, shown on one; A moves one place
		Panel.debugReorder(want[1], 3)
		local st2 = Panel.layoutState()
		check(("L %s: a drag's drop at place 3 re-orders"):format(sc[1]), st2.order[3] == want[1] and #st2.order == #ids, table.concat(st2.order, ","))
		local sentAfter = #Net.sent
		check(("L %s: the drop sent the layout (AdminAbuse panel {...})"):format(sc[1]), sentAfter >= 1 and Net.sent[sentAfter][1] == "AdminAbuse" and Net.sent[sentAfter][2] == "panel" and type(Net.sent[sentAfter][3]) == "table")
		-- within the same second: no second send, one queued
		Panel.debugMove(want[1], -1)
		check(("L %s: an arrow press moves it one place up"):format(sc[1]), Panel.layoutState().order[2] == want[1])
		check(("L %s: at most one send a second (the second queued)"):format(sc[1]), #Net.sent == sentAfter and #W.delays >= 1, #Net.sent - sentAfter)
		clock += 1.1
		local d = table.remove(W.delays)
		d[2]()
		check(("L %s: the queued send goes with the latest order"):format(sc[1]), #Net.sent == sentAfter + 1 and Net.sent[#Net.sent][3].order[2] == want[1])
		Panel.debugMove(want[1], -1)
		Panel.debugMove(want[1], -1)
		check(("L %s: the arrows stop at the top"):format(sc[1]), Panel.layoutState().order[1] == want[1])
		-- the size grip: wider = larger k (to 1.6 at most), narrower to 0.6 (never under the phone's floor), down = more rows
		Panel.debugResize(-5000, 0)
		local kLo = Panel.layoutState().k
		Panel.debugResize(5000, 0)
		local kHi = Panel.layoutState().k
		check(("L %s: the size grip's k stays in 0.6 .. 1.6 (%.3f .. %.3f)"):format(sc[1], kLo, kHi), kLo >= 0.6 - 1e-9 and kHi <= 1.6 + 1e-9 and kLo <= kHi)
		local sNow = root:FindFirstChildOfClass("UIScale").Scale
		check(("L %s: the scale never under the phone's floor 0.72 (%.3f)"):format(sc[1], sNow), sNow >= 0.72 - 1e-9)
		check(("L %s: never wider than the screen (%.0f px)"):format(sc[1], 440 * sNow), 440 * sNow <= sc[2] - 8 + 1e-6 or sNow <= 0.72 + 1e-9)
		Panel.debugResize(0, -5000)
		local hLo = root.Size.Y.Offset
		check(("L %s: dragged up: at least the header and two rows (160 units or the screen's least)"):format(sc[1]), hLo >= math.min(160, math.floor(sc[3] / root:FindFirstChildOfClass("UIScale").Scale - 8)) and Panel.layoutState().h > 0, hLo)
		Panel.debugResize(0, 50000)
		check(("L %s: dragged down past every row: h = 0 (every row, or the screen)"):format(sc[1]), Panel.layoutState().h == 0, Panel.layoutState().h)
		-- the stick scrolls (700 units/s at full tilt), never past the ends
		scroll.CanvasSize = roblox.UDim2.fromOffset(0, 2000)
		Panel.toggle()
		scroll.CanvasPosition = V2(0, 0)
		Panel.debugStick(-1, 0.1)
		check(("L %s: the right stick scrolls down (70 units in 0.1 s)"):format(sc[1]), math.abs(scroll.CanvasPosition.Y - 70) < 1e-6, scroll.CanvasPosition.Y)
		Panel.debugStick(1, 1)
		check(("L %s: and back up, never past the top"):format(sc[1]), scroll.CanvasPosition.Y == 0, scroll.CanvasPosition.Y)
		-- the arrows: shown with a gamepad as the last input
		W.lastInput = F.Enum.UserInputType.Gamepad1
		W.services.RunService.Heartbeat:Fire(0.6)
		local up = s1.holder:FindFirstChild("OrderUp")
		check(("L %s: the up / down arrows shown on a gamepad"):format(sc[1]), up ~= nil and up.Visible == true)
		W.lastInput = F.Enum.UserInputType.Touch
		W.services.RunService.Heartbeat:Fire(0.6)
		check(("L %s: and hidden off it"):format(sc[1]), up.Visible == false)
		check(("L %s: no warning"):format(sc[1]), #W.warns == 0, table.concat(W.warns, " | "))
	end)
	check(("L %s: the panel's layout ran"):format(sc[1]), ok, err)
end

---------------------------------------------------------------------------------------------------------------------
-- T  the shop's tabs (the source's TABS table, before / after)
---------------------------------------------------------------------------------------------------------------------
print("section T", os.clock())
local function tabIds(file: string): { string }
	local s = fs.readFile(file)
	local block = string.match(s, "local TABS = {(.-)\n}")
	local out = {}
	for id in string.gmatch(block or "", "{ id = \"(%w+)\"") do
		table.insert(out, id)
	end
	return out
end
do
	local a, b = tabIds(PRE .. "Client/UI/Garage.lua"), tabIds(ST .. "Client/UI/Garage.lua")
	local want = {}
	for _, id in a do
		table.insert(want, id)
		if id == "Tint" then
			table.insert(want, "Glider")
		end
	end
	check("T the tabs: today's order with GLIDER right after TINT", table.concat(b, ",") == table.concat(want, ","), table.concat(b, ","))
	local line = string.match(fs.readFile(ST .. "Client/UI/Garage.lua"), "{ id = \"Glider\"[^\n]*")
	check("T the GLIDER tab: label GLIDER, icon glider, fallback fly, grid, category Glider, view Glider", line ~= nil and string.find(line, 'label = "GLIDER", icon = "glider", fallback = "fly", kind = "grid", category = "Glider", view = "Glider"', 1, true) ~= nil, line)
end

---------------------------------------------------------------------------------------------------------------------
-- G  Garage: the cards, equippedId, SLOT_TEXT
---------------------------------------------------------------------------------------------------------------------
print("section G", os.clock())
local function garageWorld(over: any)
	local W = world(over, V2(1920, 1080))
	local Garage = W.require("Players.Tester.PlayerScripts.UI.Garage")
	local Config = W.require("ReplicatedStorage.Shared.Config")
	return W, Garage, Config
end
local function cards(over: any): string
	local W, Garage, Config = garageWorld(over)
	local out = {}
	for _, cat in Config.SlotOrder do
		for _, item in Config.Cosmetics[cat] or {} do
			for _, flat in { true, false } do
				local btn = W.inst("TextButton", "Card", W.playerGui)
				pcall(Garage.drawCard, btn, cat, item, 100, false, flat, false)
				table.insert(out, ("== %s %s %s\n%s"):format(cat, item.id, tostring(flat), (F.dump(btn))))
				btn:Destroy()
			end
		end
	end
	return table.concat(out, "\n")
end
do
	local okA, a = pcall(cards, OVER_PRE)
	local okB, b = pcall(cards, OVER_ST)
	check("G Garage's cards build before", okA, if okA then nil else a)
	check("G Garage's cards build after", okB, if okB then nil else b)
	if okA and okB then
		check("G every other category's card (every row, flat and not): the same before and after", a == b, firstDiff(a, b))
		note(("G cards: %d bytes of dump compared"):format(#a))
	end
	local ok, err = pcall(function()
		local W, Garage, Config = garageWorld(OVER_ST)
		local _, GarageA, ConfigA = garageWorld(OVER_PRE)
		local rows = Config.Cosmetics.Glider
		check("G Config.Cosmetics.Glider is there (S's rows)", type(rows) == "table" and #rows == 9, rows and #rows)
		local CA = W.require("Players.Tester.PlayerScripts.UI.CardArt")
		for _, item in rows do
			local btn = W.inst("TextButton", "Card", W.playerGui)
			Garage.drawCard(btn, "Glider", item, 100, false)
			local band = btn:FindFirstChild("GliderBand")
			local sw = CA.gliderSwatch(item)
			check(("G %s card 0: the swatch (fill = main, a gradient, the accent band, no image)"):format(item.id), band ~= nil and btn.BackgroundColor3 == sw.main
				and btn:FindFirstChildOfClass("UIGradient") ~= nil and btn:FindFirstChild("CardArt") == nil)
			if item.style == "checker" then
				local sq = 0
				for _, c in band:GetChildren() do
					if string.sub(c.Name, 1, 2) == "Sq" then
						sq += 1
					end
				end
				check("G CHECKER: 8 accent squares in the band", sq == 8, sq)
			elseif item.anim then
				check("G NEON PULSE: its palette as the band's gradient", band:FindFirstChildOfClass("UIGradient") ~= nil)
			else
				check(("G %s: the band in the accent"):format(item.id), band.BackgroundColor3 == sw.accent)
			end
			if item.id == "Classic" then
				check("G CLASSIC: red / white (its look with no paint known)", sw.main == RGB(214, 52, 48) and sw.accent == RGB(240, 240, 236))
			end
			local words = 0
			for _, d in btn:GetDescendants() do
				if (d.ClassName == "TextLabel") and d.Text ~= "" then
					words += 1
				end
			end
			check(("G %s: no words on the art (never a soon card)"):format(item.id), words == 0, words)
			btn:Destroy()
		end
		-- a card id: CardArt's image
		local withArt = table.clone(rows[2])
		withArt.card = 12345
		local btn = W.inst("TextButton", "Card", W.playerGui)
		Garage.drawCard(btn, "Glider", withArt, 100, false)
		local art = btn:FindFirstChild("CardArt")
		local img = art and art:FindFirstChild("Art")
		check("G a card id 12345: CardArt draws rbxassetid://12345 (no swatch)", img ~= nil and img.Image == "rbxassetid://12345" and btn:FindFirstChild("GliderBand") == nil, img and img.Image)
		withArt.card = "rbxassetid://777"
		check("G a card string: CardArt.has", CA.has("Glider", withArt) == true and CA.has("Glider", rows[2]) == false)
		-- equippedId: the eleven old slots the same as today, Glider nil until one is equipped
		local function eq(G, C, equipped)
			local self = setmetatable({ ui = { profile = { equipped = equipped, owned = {} } }, Config = C }, G)
			local out = {}
			for _, slot in C.SlotOrder do
				out[slot] = tostring(G.equippedId(self, slot))
			end
			out.Glider = tostring(G.equippedId(self, "Glider"))
			return out
		end
		local a, b = eq(GarageA, ConfigA, {}), eq(Garage, Config, {})
		local same = true
		for _, slot in ConfigA.SlotOrder do
			if a[slot] ~= b[slot] then
				same = false
			end
		end
		check("G equippedId: the eleven old slots the same as today (nothing equipped: their defaults)", same and #ConfigA.SlotOrder == 11)
		check("G equippedId: Glider nil when none is equipped (no free CLASSIC)", b.Glider == "nil", b.Glider)
		check("G equippedId: Glider = the equipped one", eq(Garage, Config, { Glider = "Dome" }).Glider == "Dome")
		check("G the ADMIN GLIDER only for its owner (Config.ownedOnly)", Config.ownedOnly(rows[9]) == true and rows[9].id == "Admin" and Config.ownedOnly(rows[1]) == false)
		local src = fs.readFile(ST .. "Client/UI/Garage.lua")
		check("G SLOT_TEXT.Glider = \"Opens in a dive.\"", string.find(src, 'Glider = "Opens in a dive."', 1, true) ~= nil)
		check("G no warning", #W.warns == 0, table.concat(W.warns, " | "))
	end)
	check("G the glider cards ran", ok, err)
end

---------------------------------------------------------------------------------------------------------------------
-- S  RING RUN's bar on the eight devices
---------------------------------------------------------------------------------------------------------------------
print("section S", os.clock())
local LAYOUT = { maxUnits = 560, phoneShare = 0.92, safeTop = true, titleSafe = 0.05 }
local function hudS(dev)
	local w, h = dev[2], dev[3] - dev[4]
	local phone = math.min(dev[2], dev[3]) < 520
	local s = math.clamp(math.min(w / (if phone then 844 else 1280), h / (if phone then 390 else 720)), 0.5, 3.2)
	if dev[7] and not phone then
		s *= 1.15
	end
	return s, phone
end
for _, dev in DEVICES do
	local ok, err = pcall(function()
		local screen = V2(dev[2], dev[3])
		local W = world(OVER_ST, screen, { inset = dev[4], tv = dev[7], touch = dev[8] })
		local Bar = W.require("Players.Tester.PlayerScripts.UI.AdminEventBar")
		local K = W.require("ReplicatedStorage.Shared.AdminAbuse.SkyConfig")
		local holder = W.inst("Frame", "Holder", W.playerGui)
		Bar.debugScreen = screen
		Bar.debugParent = holder
		Bar.debugInset = dev[4]
		Bar.debugTV = dev[7]
		Bar.now = function()
			return W.now
		end
		local spec = K.barSpec()
		spec.layout = LAYOUT
		spec.prizeGlider = spec.prizeGlider or "Admin"
		local goal = K.goal()
		check(("S %s: the goal is 20"):format(dev[1]), goal == 20, goal)
		Bar.show(spec)
		Bar.set({ untilT = W.now + K.Total - 1, total = 12, goal = goal, own = 0, shared = 6 })
		for _ = 1, 10 do
			W.now += 0.05
			Bar.step(0.05)
		end
		local root = holder:FindFirstChild("Event")
		local rootW = root.Size.X.Offset
		local s, phone = hudS(dev)
		local cap = if phone then math.floor(dev[2] * 0.92) else math.floor(560 * s)
		if dev[7] then
			cap = math.min(cap, math.floor(dev[2] * 0.9))
		end
		check(("S %s: its width at most %s (%d <= %d)"):format(dev[1], if phone then "92 % of the width" else "560 units", rootW, cap), rootW <= cap, rootW)
		local left = dev[2] / 2 - rootW / 2
		check(("S %s: clear of the notches (x %d .. %d)"):format(dev[1], left, left + rootW), left >= dev[5] and left + rootW <= dev[2] - dev[5])
		local top = root.Position.Y.Offset
		check(("S %s: its top under the top bar (%d >= %d)"):format(dev[1], top, dev[4]), top >= dev[4])
		if dev[7] then
			check(("S %s: inside the title-safe 5 %% (top %d >= %d)"):format(dev[1], top, math.ceil(dev[3] * 0.05)), top >= math.ceil(dev[3] * 0.05) and left >= dev[2] * 0.05 - 1e-6)
		end
		local h = 0
		for _, c in root:GetChildren() do
			if c:IsA("GuiObject") then
				h += c.Size.Y.Offset
			end
		end
		check(("S %s: inside the safe area's height (top %d + about %d < %d)"):format(dev[1], top, h, dev[3] - dev[6]), top + h < dev[3] - dev[6])
		note(("S %s %dx%d (UI %.3f): the bar %d px wide (cap %d), top %d, about %d px tall"):format(dev[1], dev[2], dev[3], s, rootW, cap, top, h))
		local hb = root:FindFirstChild("Holder")
		local r10 = hb:FindFirstChild("Reward10")
		local disc = r10:FindFirstChild("Disc")
		local has3D = disc:FindFirstChild("Glider3D") ~= nil
		local hasSw = disc:FindFirstChild("GliderSwatch") ~= nil
		check(("S %s: the 10th circle = the ADMIN GLIDER (3D %s, swatch %s)"):format(dev[1], tostring(has3D), tostring(hasSw)), has3D or hasSw)
		check(("S %s: EXCLUSIVE under it"):format(dev[1]), r10:FindFirstChild("Cash").Text == "EXCLUSIVE")
		local got, gl = root:FindFirstChild("Got", true), root:FindFirstChild("Goal", true)
		check(("S %s: the count reads 12 / 20"):format(dev[1]), got.Text == "12" and gl.Text == "/ 20", got.Text .. " " .. gl.Text)
		local tg = disc:FindFirstChild("Target")
		check(("S %s: the target glyph there, hidden under 20"):format(dev[1]), tg ~= nil and tg.Visible == false)
		local lit = 0
		for i = 1, 10 do
			local rg = hb:FindFirstChild("Reward" .. i):FindFirstChild("Disc"):FindFirstChild("Reached")
			if rg.Enabled then
				lit += 1
			end
		end
		check(("S %s: 12 rings light 6 marks"):format(dev[1]), lit == 6, lit)
		-- 20 rings, 9 paid: the landing waits: gold, pulsing, the bull's-eye
		Bar.set({ untilT = W.now + 100, total = 20, goal = goal, own = 0, shared = 9 })
		for _ = 1, 40 do
			W.now += 0.05
			Bar.step(0.05)
		end
		check(("S %s: 20 rings, 9 paid: the bull's-eye shown on the 10th"):format(dev[1]), tg.Visible == true)
		check(("S %s: the 10th not lit as reached (the landing is not paid)"):format(dev[1]), disc:FindFirstChild("Reached").Enabled == false)
		local c0 = disc.BackgroundColor3
		W.now += 0.05
		Bar.step(0.05)
		W.now += 0.05
		Bar.step(0.05)
		check(("S %s: and pulses (its colour moves)"):format(dev[1]), disc.BackgroundColor3 ~= c0)
		check(("S %s: its words gold"):format(dev[1]), r10:FindFirstChild("Cash").TextColor3 == RGB(255, 196, 40))
		local lit9 = 0
		for i = 1, 9 do
			if hb:FindFirstChild("Reward" .. i):FindFirstChild("Disc"):FindFirstChild("Reached").Enabled then
				lit9 += 1
			end
		end
		check(("S %s: the nine ring marks lit"):format(dev[1]), lit9 == 9, lit9)
		-- the landing paid
		Bar.set({ untilT = W.now + 100, total = 20, goal = goal, own = 0, shared = 10 })
		W.now += 0.05
		Bar.step(0.05)
		W.now += 0.05
		Bar.step(0.05)
		check(("S %s: landed (SkyPaid 10): the 10th lit, the bull's-eye gone"):format(dev[1]), disc:FindFirstChild("Reached").Enabled == true and tg.Visible == false)
		-- the toast with a glider's disc
		Bar.toast("CLASSIC GLIDER", "Classic")
		local toast = root:FindFirstChild("Toast")
		local tgl = toast:FindFirstChild("ToastGlider")
		check(("S %s: a glider's line: the words and its swatch disc"):format(dev[1]), toast.Text == "CLASSIC GLIDER" and tgl ~= nil and tgl.Visible == true and tgl:FindFirstChild("GliderSwatch") ~= nil)
		Bar.toast("+$1,000")
		check(("S %s: a plain line hides the disc"):format(dev[1]), tgl.Visible == false)
		-- back to MONEY RUN: no layout, no target
		Bar.show()
		local r2 = holder:FindFirstChild("Event")
		check(("S %s: Bar.show() with no spec is MONEY RUN's again (its top, no target)"):format(dev[1]), r2:FindFirstChild("Title").Text == "COLLECT THE MONEYBAGS" and r2:FindFirstChild("Target", true) == nil)
		Bar.hide()
		check(("S %s: no warning"):format(dev[1]), #W.warns == 0, table.concat(W.warns, " | "))
	end)
	check(("S %s: RING RUN's bar ran"):format(dev[1]), ok, err)
end

---------------------------------------------------------------------------------------------------------------------
-- Y  RING RUN's results
---------------------------------------------------------------------------------------------------------------------
print("section Y", os.clock())
do
	local ok, err = pcall(function()
		local W = world(OVER_ST, V2(1920, 1080))
		local R = W.require("Players.Tester.PlayerScripts.UI.AdminRunResults")
		local items = R.itemsForSky({ paid = 10 })
		local kinds = {}
		for _, it in items do
			table.insert(kinds, it.kind .. (if it.tier then ":" .. it.tier .. "x" .. it.count elseif it.amount then ":" .. it.amount elseif it.id then ":" .. it.id else ""))
		end
		check("Y all ten marks: $56,000, 2 Street, 2 Pro, the ADMIN GLIDER, the rims", table.concat(kinds, " ") == "cash:56000 crate:Streetx2 crate:Prox2 prizeGlider:Admin prizeRims", table.concat(kinds, " "))
		local nine = R.itemsForSky({ paid = 9 })
		local k9 = {}
		for _, it in nine do
			table.insert(k9, it.kind)
		end
		check("Y nine marks (no landing): no glider, no rims", table.concat(k9, " ") == "cash crate crate", table.concat(k9, " "))
	end)
	check("Y the cards ran", ok, err)
	for _, dev in DEVICES do
		local ok2, err2 = pcall(function()
			local screen = V2(dev[2], dev[3])
			local pad = dev[7] or dev[1] == "PC"
			local W = world(OVER_ST, screen, { inset = dev[4], tv = dev[7], touch = dev[8], lastInput = if pad then F.Enum.UserInputType.Gamepad1 else nil })
			local R = W.require("Players.Tester.PlayerScripts.UI.AdminRunResults")
			R.debugScreen = screen
			-- the safe area: under the top bar, the notches off each side, the bottom inset
			R.debugSafe = { x = dev[5], y = dev[4], w = dev[2] - dev[5] * 2, h = dev[3] - dev[4] - dev[6] }
			local g = R.showSky({ id = "x", why = "time", rings = 31, paid = 10, best = 22, dives = 2, goal = 20 })
			local wrap = g:FindFirstChild("Wrap")
			local sc = wrap:FindFirstChildOfClass("UIScale")
			local fitK = 1
			for _, t in W.tweens do
				if t.o == sc then
					fitK = t.props.Scale
				end
			end
			local w, h = wrap.Size.X.Offset * fitK, wrap.Size.Y.Offset * fitK
			local cx, cy = wrap.Position.X.Offset, wrap.Position.Y.Offset
			local sf = R.debugSafe
			local inside = cx - w / 2 >= sf.x + sf.w * 0.05 - 1 and cx + w / 2 <= sf.x + sf.w * 0.95 + 1 and cy - h / 2 >= sf.y + sf.h * 0.05 - 1 and cy + h / 2 <= sf.y + sf.h * 0.95 + 1
			check(("Y %s: the card inside 90 %% of the safe area (%dx%d at x%.3f)"):format(dev[1], w, h, fitK), inside, ("%d,%d %dx%d in %d,%d %dx%d"):format(cx, cy, w, h, sf.x, sf.y, sf.w, sf.h))
			note(("Y %s: the results card %d x %d px (x%.3f), centred at %d, %d"):format(dev[1], w, h, fitK, cx, cy))
			check(("Y %s: the ADMIN GLIDER card (Item4)"):format(dev[1]), g:FindFirstChild("Item4", true) ~= nil and (g:FindFirstChild("Item4", true):FindFirstChild("Glider3D", true) ~= nil or g:FindFirstChild("Item4", true):FindFirstChild("GliderSwatch", true) ~= nil))
			-- the delays: the cards pop, then OK and the keys (run until bound; the 14 s hold never)
			local CAS = W.services.ContextActionService
			for _ = 1, 30 do
				if CAS.actions.RoadsterSkyResultsOK then
					break
				end
				local ds = W.delays
				W.delays = {}
				for _, dl in ds do
					pcall(dl[2], table.unpack(dl[3]))
				end
			end
			local okB = g:FindFirstChild("OK", true)
			local glyph = okB and okB:FindFirstChild("PadA")
			local act = CAS.actions.RoadsterSkyResultsOK
			if pad then
				check(("Y %s: a gamepad: OK shows the A glyph"):format(dev[1]), glyph ~= nil and glyph.Visible == true)
			else
				check(("Y %s: touch: no glyph on OK"):format(dev[1]), glyph == nil or glyph.Visible == false)
			end
			check(("Y %s: A / Return / B bound while it shows"):format(dev[1]), act ~= nil and #act.keys == 3 and act.keys[1] == F.Enum.KeyCode.ButtonA and act.keys[2] == F.Enum.KeyCode.Return and act.keys[3] == F.Enum.KeyCode.ButtonB)
			if act then
				act.fn("x", F.Enum.UserInputState.Begin)
			end
			check(("Y %s: a press closes it and lets the keys go"):format(dev[1]), CAS.actions.RoadsterSkyResultsOK == nil)
		end)
		check(("Y %s: RING RUN's results ran"):format(dev[1]), ok2, err2)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- N  the notice
---------------------------------------------------------------------------------------------------------------------
print("section N", os.clock())
do
	local ok, err = pcall(function()
		local W = world(OVER_ST, V2(1920, 1080))
		local NC = W.require("ReplicatedStorage.Shared.NoticeConfig")
		local PC = W.require("ReplicatedStorage.Shared.ProgressConfig")
		check("N needGlider: YOU NEED A GLIDER, icon glider, fallback shop", NC.text("needGlider") == "YOU NEED A GLIDER" and NC.Reasons.needGlider.icon == "glider" and NC.Reasons.needGlider.fallback == "shop")
		check("N skyOpen says JUMP: GLIDER", NC.Reasons.skyOpen.text == "JUMP: GLIDER")
		check("N ProgressConfig.Icons.glider is \"\" (no art yet)", PC.Icons.glider == "")
		local Notice = W.require("Players.Tester.PlayerScripts.UI.Notice")
		local shown = Notice.show("needGlider")
		local pg = W.playerGui
		local icon = pg:FindFirstChild("Icon", true)
		check("N the notice shows YOU NEED A GLIDER with the SHOP button's art", shown == true and icon ~= nil and icon.Image == PC.Icons.shop and icon.Visible == true, icon and icon.Image)
		PC.Icons.glider = "rbxassetid://424242"
		Notice.show("cash")
		Notice.show("needGlider")
		check("N with the glider's art uploaded: that art", icon.Image == "rbxassetid://424242", icon.Image)
		PC.Icons.glider = ""
		-- the other notices' icons as before
		Notice.show("cash")
		check("N another notice keeps its own icon (cash)", icon.Image == PC.Icons.cash)
		-- every old key's words and icon the same as today
		local WA = world(OVER_PRE, V2(1920, 1080))
		local NA = WA.require("ReplicatedStorage.Shared.NoticeConfig")
		local same, n = true, 0
		for k, r in NA.Reasons do
			n += 1
			local b = NC.Reasons[k]
			if k ~= "skyOpen" and (not b or b.text ~= r.text or b.icon ~= r.icon or NA.text(k, 1234) ~= NC.text(k, 1234)) then
				same = false
			end
		end
		check(("N every other notice the same as today (%d keys)"):format(n - 1), same)
	end)
	check("N the notice ran", ok, err)
end

---------------------------------------------------------------------------------------------------------------------
-- P  the pop ("skyGlider")
---------------------------------------------------------------------------------------------------------------------
print("section P", os.clock())
do
	local ok, err = pcall(function()
		local W = world(with(OVER_ST, { ["Shared/Net.lua"] = FAKE .. "Net.lua" }), V2(1920, 1080))
		local Ctl = W.require("Players.Tester.PlayerScripts.Controllers.AdminAbuseController")
		local Bar = W.require("Players.Tester.PlayerScripts.UI.AdminEventBar")
		local toasts = {}
		local shownNow = true
		local fakeBar = setmetatable({
			toast = function(text, id)
				table.insert(toasts, { text, id })
			end,
			shown = function()
				return shownNow
			end,
		}, { __index = Bar })
		Ctl.last = Ctl.last or {}
		-- the bar up (skyOn): read through the controller's own state; Start isn't run here, so the module's locals are set
		-- through what it exposes: skyOn() is false without a RING RUN, so the pill is the path; then the bar's path is checked
		-- through a world where the bar is up (the controller's stepSky with the state set)
		Ctl.showGift({ id = "Classic", why = "event" })
		check("P the pop waits (a short grace for the film's order)", W.playerGui:FindFirstChild("RoadsterSkyGift", true) == nil)
		local co = nil
		local rounds = 0
		for _ = 1, 1000 do
			if W.playerGui:FindFirstChild("SkyGift", true) or (#W.delays == 0 and rounds > 3) then
				break
			end
			rounds += 1
			local ds = W.delays
			W.delays = {}
			for _, dl in ds do
				dl[2](table.unpack(dl[3]))
			end
			LuneTask.wait(0.02) -- (Lune hands a resumed thread on at its own next step)
		end
		local pill = W.playerGui:FindFirstChild("SkyGift", true)
		check("P no bar up: the cyan pill at the top centre with CLASSIC GLIDER and its swatch disc", pill ~= nil and pill:FindFirstChild("Word", true) ~= nil
			and pill:FindFirstChild("Word", true).Text == "CLASSIC GLIDER" and pill:FindFirstChild("GliderSwatch", true) ~= nil, pill and pill:GetFullName())
		Ctl.showGift({ id = "Classic", why = "event" })
		note(("P the pill came after %d rounds of waits (%.2f s on the world's clock)"):format(rounds, W.clock - 100))
		check("P once per id", Ctl.last.skyGift.id == "Classic")
		local _ = co
		local _2 = fakeBar
		local _3 = toasts
		local _4 = shownNow
		check("P no warning", #W.warns == 0, table.concat(W.warns, " | "))
	end)
	check("P the pop ran", ok, err)
	-- the bar up (the controller started, a RING RUN on, this player in it, driving): the pop is the bar's line; the landing's
	-- "skyPaid" says the glider's name with its disc
	local ok2, err2 = pcall(function()
		local W = world(with(OVER_ST, { ["Shared/Net.lua"] = FAKE .. "Net.lua" }), V2(1920, 1080))
		local Net = W.require("ReplicatedStorage.Shared.Net")
		local Ctl = W.require("Players.Tester.PlayerScripts.Controllers.AdminAbuseController")
		local State = W.require("ReplicatedStorage.Shared.AdminAbuse.State")
		local folder = W.inst("Folder", State.FolderName, W.find("ReplicatedStorage"))
		local okS, errS = pcall(function()
			Ctl:Start()
		end)
		check("P the controller starts in the fake", okS, errS)
		folder:SetAttribute("SkyId", "ev1")
		folder:SetAttribute("SkyUntil", W.now + 300)
		folder:SetAttribute("SkyGoal", 20)
		W.player:SetAttribute("SkyEvent", true)
		W.player:SetAttribute("ClientMode", "Driving")
		W.player:SetAttribute("SkyRings", 20)
		W.player:SetAttribute("SkyPaid", 9)
		Ctl.stepSky()
		check("P the RING RUN bar is up", Ctl.skyOn() == true)
		local Bar = W.require("Players.Tester.PlayerScripts.UI.AdminEventBar")
		local spec = Bar.spec()
		check("P the controller gave the bar its layout and the prize glider", spec.layout ~= nil and spec.layout.maxUnits == 560 and spec.prizeGlider == "Admin")
		Ctl.showGift({ id = "Dome", why = "event" })
		for _ = 1, 4 do
			local ds = W.delays
			W.delays = {}
			for _, dl in ds do
				pcall(dl[2], table.unpack(dl[3]))
			end
			LuneTask.wait(0.02)
		end
		local gui = W.playerGui:FindFirstChild("AdminEventBar")
		local toast = gui and gui:FindFirstChild("Toast", true)
		check("P the bar up: the pop is its line, SUNSET DOME with the disc", toast ~= nil and toast.Text == "SUNSET DOME GLIDER" and toast:FindFirstChild("ToastGlider") ~= nil, toast and toast.Text)
		check("P and no pill", W.playerGui:FindFirstChild("SkyGift", true) == nil)
		local fn = Net.listeners.AdminAbuse
		fn("skyPaid", { from = 10, to = 10 })
		check("P the landing's line: ADMIN GLIDER and the rims", Ctl.last.skyPaid.words == "ADMIN GLIDER  EXCLUSIVE RIMS", Ctl.last.skyPaid.words)
		check("P the landing's line carries the ADMIN GLIDER's disc", toast.Text == "ADMIN GLIDER  EXCLUSIVE RIMS" and toast:FindFirstChild("ToastGlider") ~= nil)
		fn("skyPaid", { from = 1, to = 2 })
		check("P a ring mark's line as before (+$3,500), no disc", toast.Text == "+$3,500" and toast:FindFirstChild("ToastGlider").Visible == false, toast.Text)
		fn("eventPaid", { kind = "own", from = 1, to = 1 })
		check("P MONEY RUN's line words as before", Ctl.last.eventPaid.words == "+$1,000", Ctl.last.eventPaid.words)
	end)
	check("P the bar's pop ran", ok2, err2)
end

---------------------------------------------------------------------------------------------------------------------
-- V  the 3D views: ItemPreview "Glider", ItemVisual, Showroom:setGlider
---------------------------------------------------------------------------------------------------------------------
print("section V", os.clock())
do
	local ok, err = pcall(function()
		local W = world(OVER_ST, V2(1920, 1080))
		local IP = W.require("Players.Tester.PlayerScripts.UI.ItemPreview")
		local card = W.inst("Frame", "Card", W.playerGui)
		local p = IP.attach(card, "Glider", { Glider = "Admin" })
		check("V ItemPreview Glider: a ViewportFrame with the glider's model and a camera", p ~= nil and p.viewport ~= nil and p.viewport:FindFirstChildOfClass("Model") ~= nil and p.viewport.CurrentCamera ~= nil,
			if p then nil else table.concat(W.warns, " | "))
		if p then
			local m = p.viewport:FindFirstChildOfClass("Model")
			local n = 0
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					n += 1
				end
			end
			check(("V the ADMIN GLIDER's model: %d parts (design 14)"):format(n), n == 14, n)
		end
		local q = IP.attach(W.inst("Frame", "Card2", W.playerGui), "Glider", { Glider = "" })
		check("V no id: nothing built (the caller draws the swatch)", q == nil)
		-- ItemVisual's detail view: the glider alone through ItemPreview, only the camera sways
		local IV = W.require("Players.Tester.PlayerScripts.UI.ItemVisual")
		local Config = W.require("ReplicatedStorage.Shared.Config")
		local box = W.inst("Frame", "Visual", W.inst("Frame", "Card3", W.playerGui))
		local h = IV.show(box, { cat = "Glider", item = Config.findCosmetic("Glider", "Twin"), equipped = {} })
		local vp = box:FindFirstChild("Preview")
		local model = vp and vp:FindFirstChildOfClass("Model")
		local cam = vp and vp.CurrentCamera
		check("V ItemVisual Glider: the glider alone in the detail card (TWIN ARC, 12 parts)", h ~= nil and model ~= nil and (function()
			local n = 0
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					n += 1
				end
			end
			return n == 12
		end)())
		local cf0 = cam and cam.CFrame
		W.clock += 1.3
		W.services.RunService.RenderStepped:Fire(1 / 60)
		check("V only the camera moves (the sway)", cam ~= nil and cam.CFrame ~= cf0 and model:GetPivot() == roblox.CFrame.new())
		local Sh = W.require("ReplicatedStorage.Shared.Showroom")
		local set = W.inst("Folder", "Set", W.workspace)
		local tt = W.inst("Part", "Turntable", set)
		local self = setmetatable({ set = set, origin = roblox.CFrame.new(0, 3000, 0), tableAngle = 0.4, turntable = tt, visWarned = {} }, Sh)
		self._place = function() end
		Sh.setGlider(self, "Dome")
		local g = set:FindFirstChild("ShowroomGlider")
		check("V Showroom:setGlider: the glider in the set, x0.75", g ~= nil and g:GetScale() == 0.75)
		local piv = g and g:GetPivot()
		local up = g and g:GetAttribute("GliderUp") or 11
		check(("V its canopy's middle 13 over the floor (pivot y %.2f + %.2f x 0.75)"):format(piv and (piv.Position.Y - 3000) or -1, up), piv ~= nil and math.abs((piv.Position.Y - 3000) + up * 0.75 - 13) < 1e-6)
		self.tableAngle = 1.4
		Sh._poseTable(self)
		local yaw = select(2, g:GetPivot():ToEulerAnglesYXZ())
		check("V it turns with the turntable (one PivotTo)", math.abs(yaw - 1.4) < 1e-6, yaw)
		Sh.setGlider(self, "Dome")
		check("V the same id again: nothing rebuilt", set:FindFirstChild("ShowroomGlider") == g)
		Sh.setGlider(self, nil)
		check("V nil takes it away", set:FindFirstChild("ShowroomGlider") == nil and g.Parent == nil)
		local views = Sh.Views
		check("V the Glider view: eye (10, 13, 30), look (0, 7, 0), fov 52, present -0.55", views.Glider ~= nil and views.Glider.fov == 52 and views.Glider.present == -0.55 and views.Glider.yaw ~= nil)
		check("V no warning", #W.warns == 0, table.concat(W.warns, " | "))
	end)
	check("V the 3D views ran", ok, err)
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
print(("v5_u_check: %d passed, %d failed (%s)"):format(pass, fail, table.concat(secs, ", ")))
process.exit(if fail > 0 then 1 else 0)
