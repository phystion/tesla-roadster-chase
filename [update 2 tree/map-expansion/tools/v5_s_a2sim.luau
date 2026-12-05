--!nocheck
-- tools/v5_s_a2sim.luau (V5 2026-11-28, builder S): tools/a2_sky_sim.luau CARRIED TO V5 (design section 10): the V5 stage (fixes/stage_v5),
-- the staged Config handed to SkydiveService (tools/v5_s_config.luau), the autopilot tools/v5_s_pilot.luau; goal 58 -> 20, the marks at
-- 2 .. 20, mark 10 paid by the landing, lend -> give (a stand-in in the fake profile where the old scenarios lend), the event
-- cut 25.8, the files' V5 marks. Every other check as it was. Lines marked "V5" are the changed ones.
-- tools/a2_sky_sim.luau (RING RUN 2026-11-27, contract A2b, design reports/A2_design.md 6.5, builder S; Lune 0.10.5): THE RING
-- RUN'S SERVER ON A FAKE WORLD. The staged modules as they are (fixes/stage_a2/src: Shared/AdminAbuse/SkyConfig, Shared/SkydiveConfig,
-- Shared/Skydive, Services/SkydiveService, Lib/AdminSky, Services/AdminAbuseService), everything else faked (players, characters,
-- cars, the other services and Libs, the remotes, the clocks, the surfaces under a ray). The fake world is
-- tools/v4_skydive_sim.luau's; the autopilot tools/v4_pilot.luau's.
--   "C:/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe" run tools/a2_sky_sim.luau
--   (prints every failed check, the notes and the counts; exit code 1 on any failure)
--   A  SkyConfig: goal() = 58 at Need 23 (and the table at Need 21 .. 25), the marks at 6 .. 58, their rewards = MONEY RUN's
--      own ladder + the rims, no Premium crate, record() for the same / another / a newer event, cutSeconds / fromFor, barSpec's
--      shape against EventConfig's (Theme keys), the Config rims row and palette, the panel row
--   B  the car slots: slot 1 = today's spots, no two within SlotClear, no two cars' boxes overlapping, every islet car on the
--      flat top and off the target and pad 2 and the street's mouth, every runway car on the deck and off pad 1
--   C  SkydiveService (real, on fakes): lend / owns, watch, the "event" intro (cut, no skip, event / by, the take, the FILM
--      focus only on the held body, the hold's focus, the hold EventLoad s later, the dive's own focus), START's "run" cut, a
--      passenger, the quest / chase refusals, STOP mid-film puts the car back, 40 simultaneous islet cars and 19 runway cars
--      on separate slots
--   D  AdminSky + the real SkydiveService: who gets the film and when, the order saved first, refused then retried, a
--      player already diving, a whole dive through the real judge counted ring for ring, marks written before rewards and
--      each once, no client word adds a ring, only players in the event, only before its end, DIVE AGAIN, a rejoin and a
--      second server, the natural end leaves films and dives alone, STOP calls the event's intros off, "replaced", a newer
--      record left alone, nothing of the event left on anyone after every end and leave
--   E  AdminAbuseService (real, on fakes): PLAY / START / STOP, the refusals, the PLAY heard twice / from the row / after a
--      STOP / on a server opened after the press / past its time, the three-way exclusion both ways; the MONEY RUN and the CIA
--      run's commands and packets give the SAME calls as today's file (pre/src) in 14 scenarios
--   F  every staged server file compiles; the hunks are marked; pre/src = the project's src
local process = require("@lune/process")
local luau = require("@lune/luau")
local H = require("./v2_host")
local P = require("./v5_s_pilot")
local A2 = H.WORK .. "fixes/stage_v5/"
H.ST = A2 .. "src/"
H.PRE = A2 .. "pre/src/"
local K, S = H.shared(H.ST)
local CONFIG = require("./v5_s_config")(H, H.ST .. "Shared/Config.lua") -- V5 2026-11-28
local V3, CF = H.Vector3, H.CFrame

local pass, fail = 0, 0
local fails = {}
local tally: { [string]: number } = {}
local function check(name: string, ok: any, detail: any?)
	local sec = string.sub(name, 1, 1)
	tally[sec] = (tally[sec] or 0) + 1
	if ok then
		pass += 1
	else
		fail += 1
		table.insert(fails, name .. (if detail ~= nil then ": " .. tostring(detail) else ""))
	end
end
local notes = {}
local function note(s: string)
	table.insert(notes, s)
end
local function near(a, b, e)
	return math.abs(a - b) <= (e or 1e-6)
end

-- SkyConfig with a given SkydiveConfig
local function loadSky(skydiveConfig)
	local scriptObj = { Name = "SkyConfig", Parent = { Parent = { WaitForChild = function(_, n) return { __name = n } end } } }
	local env = H.env({ script = scriptObj })
	env.require = function(tok)
		assert(tok.__name == "SkydiveConfig", "SkyConfig requires only SkydiveConfig")
		return skydiveConfig
	end
	return H.run(H.ST .. "Shared/AdminAbuse/SkyConfig.lua", env)
end
local SC = loadSky(K)
local EC = H.run(H.SRC .. "Shared/AdminAbuse/EventConfig.lua", H.env({ script = { Parent = { Parent = { FindFirstChild = function() return nil end } } } }))

---------------------------------------------------------------------------------------------------------------------
-- A  SkyConfig
---------------------------------------------------------------------------------------------------------------------
do
	-- V5 2026-11-28 (design R8): Need 20, the goal a plain 20 (GoalPerNeed gone: the same at any Need), the marks at 2 .. 20
	check("A V5: SKYDIVE 4's course: 45 rings, Need 20", #S.rings() == 45 and K.Mission.Need == 20, K.Mission.Need)
	check("A V5: goal() = SkyConfig.Goal = 20 (GoalPerNeed gone)", SC.goal() == 20 and SC.Goal == 20 and SC.GoalPerNeed == nil, SC.goal())
	for need in { [21] = true, [23] = true, [25] = true } do
		local fake = { Mission = { Need = need }, Intro = K.Intro }
		check(("A V5: goal() at Need %d is still 20"):format(need), loadSky(fake).goal() == 20)
	end
	check("A Total = 360 (the contract's 2.2), After 8, Tick 0.25", SC.Total == 360 and SC.After == 8 and SC.Tick == 0.25)
	local want = { 2, 4, 6, 8, 10, 12, 14, 16, 18, 20 }
	local got = {}
	for i = 1, 10 do
		got[i] = SC.markNeed(i)
	end
	check("A V5: the ten marks at 2 4 6 .. 18 20", table.concat(got, " ") == table.concat(want, " "), table.concat(got, " "))
	check("A V5: marksPassed (the plain count): 1 -> 0, 2 -> 1, 19 -> 9, 20 -> 10, 1000 -> 10; ringMarks() 9, landMark() 10", SC.marksPassed(1) == 0 and SC.marksPassed(2) == 1
		and SC.marksPassed(19) == 9 and SC.marksPassed(20) == 10 and SC.marksPassed(1000) == 10 and SC.ringMarks() == 9 and SC.landMark() == 10)
	check("A markNeed / marksPassed with another goal (100): mark 1 at 10, 55 rings -> 5", SC.markNeed(1, 100) == 10 and SC.marksPassed(55, 100) == 5)
	local same = true
	for i = 1, 9 do
		local a, b = SC.Marks[i], EC.Own.Marks[i]
		if a.cash ~= b.cash or a.crate ~= b.crate or a.rims then
			same = false
		end
	end
	check("A marks 1 .. 9 give MONEY RUN's own ladder in order (EventConfig.Own.Marks)", same and #SC.Marks == 10)
	check("A V5: mark 10 = the TARGET LANDING (land = true: isPrize) with the ADMIN GLIDER and the rims, the only prize", SC.Marks[10].land == true
		and SC.Marks[10].glider == "Admin" and SC.Marks[10].rims == true and SC.isPrize(SC.Marks[10]) and (function()
		for i = 1, 9 do
			if SC.isPrize(SC.Marks[i]) then
				return false
			end
		end
		return true
	end)())
	local noPremium = true
	for _, m in SC.Marks do
		if m.crate and m.crate ~= "Street" and m.crate ~= "Pro" then
			noPremium = false
		end
	end
	check("A never a Premium crate", noPremium)
	local g = SC.gifts(10)
	check("A in all: $56,000, 2 Street, 2 Pro, the rims, the ADMIN GLIDER (V5)", g.cash == 56000 and g.crates.Street == 2 and g.crates.Pro == 2 and g.rims == true and g.glider == "Admin"
		and g.crates.Premium == nil and SC.gifts(9).glider == nil, g.cash)
	check("A V5: cutSeconds: event 25.8, run 9, an unknown cut = run", near(SC.cutSeconds("event"), 25.8) and SC.cutSeconds("run") == 9 and SC.cutSeconds("x") == 9 and SC.cutSeconds(nil) == 9)
	check("A V5: fromFor(press, cut) = press + cut + 8", near(SC.fromFor(1000, "event"), 1033.8) and near(SC.fromFor(1000, "run"), 1017))
	-- record
	local prof = {}
	local r = SC.record(prof, "e1", 100)
	check("A record: a fresh one { id, from, rings 0, paid 0, best 0, dives 0, film nil } in profile.adminSky", r ~= nil and prof.adminSky == r and r.id == "e1" and r.from == 100
		and r.rings == 0 and r.paid == 0 and r.best == 0 and r.dives == 0 and r.film == nil)
	r.rings, r.paid, r.best, r.dives, r.film = 30, 5, 22, 2, true
	local r2 = SC.record(prof, "e1", 100)
	check("A record: the same event again keeps everything", r2 == r and r2.rings == 30 and r2.paid == 5 and r2.film == true and r2.best == 22 and r2.dives == 2)
	local r3 = SC.record(prof, "e0", 50)
	check("A record: an OLDER event's id (this server is behind) -> nil, theirs left alone", r3 == nil and prof.adminSky.id == "e1" and prof.adminSky.rings == 30)
	local r4 = SC.record(prof, "e2", 200)
	check("A record: a newer event -> a fresh record", r4 ~= nil and r4.id == "e2" and r4.rings == 0 and r4.paid == 0 and r4.film == nil and prof.adminSky == r4)
	prof.adminSky = { id = "e2", from = 200, rings = -4, paid = 99, best = "x", dives = 1 / 0, film = "yes" }
	local r5 = SC.record(prof, "e2", 200)
	check("A record: bad values cleaned (rings 0, paid <= 10, best 0, film only true)", r5.rings == 0 and r5.paid == 10 and r5.best == 0 and r5.film == nil and r5.dives == 100000)
	check("A record: no profile -> nil", SC.record(nil, "e", 1) == nil)
	-- barSpec
	local spec = SC.barSpec()
	local shapeOk = spec.kind == "sky" and spec.title == "FLY THROUGH THE RINGS" and spec.marks == SC.Marks and spec.goal == 20 and spec.prizeGlider == "Admin" and spec.landMark == 10 and spec.ringMarks == 9 and type(spec.need) == "function"
		and type(spec.passed) == "function" and type(spec.short) == "function" and spec.isPrize == SC.isPrize and spec.prizeLabel == "EXCLUSIVE"
		and spec.rimsId == "SkyRing" and spec.rimsSlot == "Rims" and spec.prizeImage == "rbxassetid://113670776569199" and spec.countGlyph == "ring"
	check("A barSpec(): kind, title, theme, marks, goal, need, passed, short, isPrize, prizeLabel, rims", shapeOk)
	check("A V5: barSpec's need / passed = SkyConfig's", spec.need(3) == 6 and spec.passed(13) == 6 and spec.short(12.7) == "12")
	local missing = {}
	for k in EC.Theme do
		if spec.theme[k] == nil then
			table.insert(missing, k)
		end
	end
	for k in EC.Theme.Cards do
		if spec.theme.Cards[k] == nil then
			table.insert(missing, "Cards." .. k)
		end
	end
	check("A the theme has every key of EventConfig.Theme (and its Cards)", #missing == 0, table.concat(missing, ","))
	local function lum(c)
		return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
	end
	local T = spec.theme
	check("A every edge a darker shade than what it goes round (Edge < Orange, Lip < Edge, TrackEdge < Track, TextEdge < Text)",
		lum(T.Edge) < lum(T.Orange) and lum(T.Lip) < lum(T.Edge) and lum(T.TrackEdge) < lum(T.Track) and lum(T.TextEdge) < lum(T.Text))
	-- the Config row and palette, the panel row (read)
	local cfg = H.read(H.ST .. "Shared/Config.lua")
	check("A Config: the SkyRing rims row (rarity Event, event = \"Ring Run event\", glow, ring, anim skyring)", string.find(cfg,
		'{ id = "SkyRing", name = "Sky Ring", color = { 206, 222, 240 }, rarity = "Event", event = "Ring Run event", material = "Metal", reflectance = 0.35, glow = true, ring = true, spoke = { 120, 225, 255 }, hub = { 214, 172, 72 }, anim = "skyring" },', 1, true) ~= nil)
	check("A Config: the skyring palette", string.find(cfg, "skyring = { period = 3.6, colors = { { 95, 215, 255 }, { 235, 248, 255 }, { 255, 206, 90 } } },", 1, true) ~= nil)
	local aac = H.read(H.SRC .. "Shared/AdminAbuse/Config.lua") -- (V5: not in the stage: the project's)
	local iEvent = string.find(aac, 'id = "event", title = "MONEY RUN"', 1, true)
	local iSky = string.find(aac, 'id = "sky", title = "RING RUN"', 1, true)
	local iDrop = string.find(aac, "-- MONEY DROP (Shared/AdminAbuse/DropConfig)", 1, true)
	check("A the panel row RING RUN right after MONEY RUN's (PLAY live skyFilm, START, STOP)", iEvent and iSky and iDrop and iEvent < iSky and iSky < iDrop
		and string.find(aac, '{ label = "PLAY", cmd = "sky", args = { "play" }, live = "skyFilm", width = 104 },', 1, true) ~= nil
		and string.find(aac, '{ label = "STOP", cmd = "sky", args = { "stop" }, style = "danger" },', 1, true) ~= nil)
	check("A V5: SkydiveConfig: Cuts.event 25.8, full 20.2, FilmFocus (2000, 420, 4650), EventLoad 10; the other cuts unchanged", near(K.Intro.Cuts.event, 25.8)
		and K.Intro.FilmFocus == V3.new(2000, 420, 4650) and K.Intro.EventLoad == 10 and near(K.Intro.Cuts.full, 20.2) and K.Intro.Cuts.run == 9
		and K.Intro.Cuts.bounce == 7 and K.Intro.Cuts.jets == 6)
end

---------------------------------------------------------------------------------------------------------------------
-- B  THE CAR SLOTS
---------------------------------------------------------------------------------------------------------------------
local HALF_W, HALF_L = 3.5, 7.3 -- DriveConfig.ChassisSize 7 x 14.6
local function corners(at, look)
	local f = V3.new(look.X, 0, look.Z).Unit
	local r = V3.new(-f.Z, 0, f.X)
	local c = V3.new(at.X, 0, at.Z)
	return { c + f * HALF_L + r * HALF_W, c + f * HALF_L - r * HALF_W, c - f * HALF_L - r * HALF_W, c - f * HALF_L + r * HALF_W }, f, r
end
local function boxesOverlap(a, b)
	local ca, fa, ra = corners(a.p, a.look)
	local cb, fb, rb = corners(b.p, b.look)
	for _, axis in { fa, ra, fb, rb } do
		local amin, amax, bmin, bmax = math.huge, -math.huge, math.huge, -math.huge
		for _, p in ca do
			local d = p:Dot(axis)
			amin, amax = math.min(amin, d), math.max(amax, d)
		end
		for _, p in cb do
			local d = p:Dot(axis)
			bmin, bmax = math.min(bmin, d), math.max(bmax, d)
		end
		if amax < bmin or bmax < amin then
			return false
		end
	end
	return true
end
do
	local C = K.Car
	local bull = V3.new(K.Land.Islet.x, 0, K.Land.Islet.z)
	local pad1, pad2 = K.Launch.Pads[1].pos, K.Launch.Pads[2].pos
	for _, which in { "islet", "runway" } do
		local n = S.carSlots(which)
		local one = S.carGround(which)
		check(("B %s: carGround(which) = carGround(which, 1) = today's spot"):format(which), one == S.carGround(which, 1)
			and (one.Position - V3.new((if which == "islet" then C.Islet else C.Runway).x, one.Position.Y, (if which == "islet" then C.Islet else C.Runway).z)).Magnitude < 1e-6)
		check(("B %s: a slot past the list = slot 1"):format(which), S.carGround(which, n + 5) == one)
		local slots = {}
		for i = 1, n do
			local g = S.carGround(which, i)
			table.insert(slots, { p = g.Position, look = g.LookVector })
		end
		local minD, overlap = math.huge, 0
		for i = 1, n do
			for j = i + 1, n do
				local a, b = slots[i].p, slots[j].p
				minD = math.min(minD, (V3.new(a.X, 0, a.Z) - V3.new(b.X, 0, b.Z)).Magnitude)
				if boxesOverlap(slots[i], slots[j]) then
					overlap += 1
				end
			end
		end
		check(("B %s: %d slots, no two within SlotClear %d (nearest %.1f)"):format(which, n, C.SlotClear, minD), minD >= C.SlotClear)
		check(("B %s: no two cars' boxes (7 x 14.6) overlap"):format(which), overlap == 0, overlap)
		local bad = {}
		for i, s in slots do
			local cs = corners(s.p, s.look)
			if which == "islet" then
				for _, c in cs do
					local d = (c - bull).Magnitude
					if d > K.Land.Islet.r - 1 then
						table.insert(bad, i .. " off the top " .. math.floor(d))
					end
					if d < 38 + 1 then
						table.insert(bad, i .. " on the target")
					end
					if (c - V3.new(pad2.X, 0, pad2.Z)).Magnitude < K.Launch.Pads[2].r + 1 then
						table.insert(bad, i .. " on pad 2")
					end
				end
				local b = math.deg(math.atan2(s.p.X - bull.X, -(s.p.Z - bull.Z))) % 360
				if i > 1 and b >= C.IsletStreet[1] and b <= C.IsletStreet[2] then
					table.insert(bad, i .. " in the street's mouth")
				end
				if math.abs(s.p.Y - K.Land.Islet.top) > 1e-3 then
					table.insert(bad, i .. " height")
				end
			else
				for _, c in cs do
					if math.abs(c.X - K.World.Runway.x) > K.World.Runway.half - 0.5 or c.Z < K.World.Runway.z0 or c.Z > pad1.Z - K.Launch.Pads[1].r - 2 then
						table.insert(bad, i .. " off the runway / on pad 1")
					end
				end
				if math.abs(s.p.Y - K.World.Street) > 1e-3 then
					table.insert(bad, i .. " height")
				end
			end
		end
		check(("B %s: every car on its ground and off the pads / target / street"):format(which), #bad == 0, table.concat(bad, "; "))
		note(("%s: %d car slots (nearest two %.1f apart)"):format(which, n, minD))
	end
	check("B the islet holds 40+ cars, the runway head 19", S.carSlots("islet") >= 40 and S.carSlots("runway") == 19, S.carSlots("islet") .. " / " .. S.carSlots("runway"))
end

---------------------------------------------------------------------------------------------------------------------
-- THE FAKE WORLD (C, D) (tools/v4_skydive_sim.luau's, with a Cars folder, seats and a state folder)
---------------------------------------------------------------------------------------------------------------------
local T = { now = 1000 }
local SERVER0 = 1764201600.25 - 1000
local queue = {}
local fakeOs = { clock = function() return T.now end, time = function() return math.floor(SERVER0 + T.now) end }
local fakeTask = {
	delay = function(s, fn, ...)
		table.insert(queue, { at = T.now + s, fn = fn, args = table.pack(...) })
	end,
	spawn = function(fn, ...) fn(...) end,
	defer = function(fn, ...) fn(...) end,
	wait = function() end,
}
local function runDue()
	local again = true
	while again do
		again = false
		table.sort(queue, function(a, b) return a.at < b.at end)
		for i, q in queue do
			if q.at <= T.now + 1e-9 then
				table.remove(queue, i)
				q.fn(table.unpack(q.args, 1, q.args.n))
				again = true
				break
			end
		end
	end
end
local function signal()
	local s = { fns = {} }
	function s:Connect(fn)
		table.insert(self.fns, fn)
		local c = { Connected = true }
		function c:Disconnect()
			c.Connected = false
			local i = table.find(s.fns, fn)
			if i then
				table.remove(s.fns, i)
			end
		end
		return c
	end
	function s:Fire(...)
		for _, fn in table.clone(self.fns) do
			fn(...)
		end
	end
	return s
end
local registry = {}
local function inst(class: string, name: string?)
	local o = { ClassName = class, Name = name or class, attrs = {}, Parent = nil, Destroying = signal(), destroyed = false }
	table.insert(registry, o)
	function o:IsA(c)
		return c == class or (c == "BasePart" and (class == "Part" or class == "MeshPart")) or (c == "Instance")
	end
	function o:SetAttribute(k, v) self.attrs[k] = v end
	function o:GetAttribute(k) return self.attrs[k] end
	function o:GetChildren()
		local out = {}
		for _, x in registry do
			if x.Parent == self and not x.destroyed then
				table.insert(out, x)
			end
		end
		return out
	end
	function o:FindFirstChild(n)
		for _, x in registry do
			if x.Parent == self and not x.destroyed and x.Name == n then
				return x
			end
		end
		return nil
	end
	function o:FindFirstChildOfClass(c)
		for _, x in registry do
			if x.Parent == self and not x.destroyed and x.ClassName == c then
				return x
			end
		end
		return nil
	end
	function o:GetDescendants()
		local out = {}
		local function walk(p)
			for _, x in registry do
				if x.Parent == p and not x.destroyed then
					table.insert(out, x)
					walk(x)
				end
			end
		end
		walk(self)
		return out
	end
	function o:Destroy()
		self.destroyed = true
		for _, x in self:GetDescendants() do
			x.destroyed = true
		end
		self.Parent = nil
	end
	return o
end
local FakeEnum = { RaycastFilterType = { Exclude = "Exclude", Include = "Include" }, Material = { Water = "Water", Sand = "Sand", Concrete = "Concrete" } }
local FakeRaycastParams = { new = function() return { FilterDescendantsInstances = {}, FilterType = "Exclude", IgnoreWater = false, RespectCanCollide = false } end }

local W = K.World
local players = {}
local Players = { PlayerRemoving = signal(), PlayerAdded = signal() }
function Players:GetPlayers()
	local out = {}
	for _, p in players do
		if p.Parent then
			table.insert(out, p)
		end
	end
	return out
end
local ws = inst("Workspace", "Workspace")
function ws:GetServerTimeNow() return SERVER0 + T.now end
local carsFolder = inst("Folder", "Cars")
carsFolder.Parent = ws
function ws:Raycast(origin, dir, params)
	local best = nil
	local function try(y, material, name)
		if origin.Y >= y and origin.Y + dir.Y <= y and (best == nil or y > best.Position.Y) then
			best = { Position = V3.new(origin.X, y, origin.Z), Material = material, Instance = { Name = name } }
		end
	end
	if S.bullDist(origin) <= K.Land.Islet.r then
		try(K.Land.Islet.top, "Sand", "Islet")
	end
	if math.abs(origin.X - W.Runway.x) <= W.Runway.half and origin.Z >= W.Runway.z0 and origin.Z <= W.Runway.z1 then
		try(W.Street, "Concrete", "Runway")
	end
	if math.abs(origin.X - 2033) <= 60 and math.abs(origin.Z - 4690) <= 60 then
		try(W.Street, "Concrete", "Street")
	end
	if not params.IgnoreWater then
		try(W.SeaY, "Water", "Terrain")
	end
	return best
end
local RSto = inst("ReplicatedStorage", "ReplicatedStorage")
local stateFolder = inst("Folder", "AdminAbuseState")
stateFolder.Parent = RSto
local assets = inst("Folder", "RoadsterAssets")
assets.Parent = RSto
local skyProps = inst("Folder", "SkyProps")
skyProps.Parent = assets
do -- the lifejacket template
	local m = inst("Model", "LifeJacket")
	local p = inst("MeshPart", "Part1")
	p.Size, p.CFrame = V3.new(2.12, 2.10, 1.16), CF.new(0, 0, 0)
	p.Parent = m
	local function setup(model)
		function model:ScaleTo() end
		function model:PivotTo(cf)
			for _, q in model:GetDescendants() do
				if q.ClassName == "MeshPart" then
					q.CFrame = cf
				end
			end
		end
		function model:Clone()
			local c = inst("Model", model.Name)
			for _, q in model:GetDescendants() do
				local x = inst(q.ClassName, q.Name)
				x.Size, x.CFrame = q.Size, q.CFrame
				x.Parent = c
			end
			setup(c)
			return c
		end
	end
	setup(m)
	m.Parent = skyProps
end
function RSto:WaitForChild(n)
	if n == "Shared" then
		return { WaitForChild = function(_, m)
			if m == "AdminAbuse" then
				return { WaitForChild = function(_, x) return { __aa = x } end }
			end
			return { __shared = m }
		end }
	end
	return self:FindFirstChild(n)
end
local net = { log = {}, handlers = {} }
local Net = {
	on = function(name, fn) net.handlers[name] = fn end,
	fire = function(player, name, ...) table.insert(net.log, { player = player, name = name, args = { ... } }) end,
}
local function sent(player, name, kind): { any }
	local out = {}
	for _, m in net.log do
		if m.player == player and m.name == name and m.args[1] == kind then
			table.insert(out, m.args[2] or true)
		end
	end
	return out
end
local notices = {}
local Notices = { tell = function(player, key) table.insert(notices, { player = player, key = key }) end }
local function noticed(player, key)
	local n = 0
	for _, m in notices do
		if m.player == player and m.key == key then
			n += 1
		end
	end
	return n
end
local profiles, cars, rides, missions = {}, {}, {}, {}
local grants = {} -- { player, kind, value, paidThen }
local DS = {}
function DS:get(p) return profiles[p] end
function DS:spendCash(p, n)
	if profiles[p].cash < n then
		return false
	end
	profiles[p].cash -= n
	return true
end
function DS:addCash(p, n, reason)
	profiles[p].cash += n
	table.insert(grants, { player = p, kind = "cash", value = n, reason = reason, paidThen = profiles[p].adminSky and profiles[p].adminSky.paid })
end
function DS:push(p) end
function DS:addSanitizer() end
local Shop = {}
function Shop:giveCrate(p, tier, n)
	table.insert(grants, { player = p, kind = "crate", value = tier, n = n, paidThen = profiles[p].adminSky and profiles[p].adminSky.paid })
	return tier ~= "Premium"
end
local function mkCar(p, pos, look)
	local ch = { Position = pos, CFrame = CF.lookAt(pos, pos + (look or V3.new(0, 0, 1))), AssemblyLinearVelocity = V3.new(0, 0, 0) }
	local car = inst("Model", "Roadster_" .. p.UserId)
	car.Parent = carsFolder
	car.PrimaryPart = ch
	car.attrs.Owner = p.UserId
	car.attrs.Paint = "red"
	local seat = inst("Seat", "PassengerSeat")
	seat.Parent = car
	cars[p] = car
	return car
end
local CSv = {}
local VS = { spawned = {} }
function VS:getCar(p) return cars[p] end
function VS:despawn(p)
	local c = cars[p]
	if c then
		CSv:vacate(c)
		c.Parent = nil
		c.destroyed = true
		cars[p] = nil
	end
end
function VS:spawn(p, ground)
	self:despawn(p)
	local c = mkCar(p, ground.Position + V3.new(0, 2.2, 0), ground.LookVector)
	table.insert(VS.spawned, { player = p, at = ground })
	return c
end
function CSv:isDriving(p) local r = rides[p] return r ~= nil and r.name == "DriverSeat" and r.car == cars[p] and r.car.Parent ~= nil end
function CSv:rideOf(p) local r = rides[p] return if r and r.car.Parent then r.car else nil end
function CSv:unseat(p)
	local r = rides[p]
	if r and r.name == "PassengerSeat" then
		local s = r.car:FindFirstChild("PassengerSeat")
		if s then
			s.Occupant = nil
		end
	end
	rides[p] = nil
end
function CSv:vacate(car)
	CSv.vacated = (CSv.vacated or 0) + 1
	for p, r in rides do
		if r.car == car then
			CSv:unseat(p)
		end
	end
end
function CSv:seat(p, car, name)
	rides[p] = { car = car, name = name or "DriverSeat" }
	if name == "PassengerSeat" then
		car:FindFirstChild("PassengerSeat").Occupant = "hum" .. p.UserId
	end
	return true
end
function CSv:root(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
function CSv:placeBeside() end
local Chase = {}
function Chase:isChased(p) return (p.attrs.Heat or 0) > 0 end
function Chase:heatOf(p) return p.attrs.Heat or 0 end
function Chase:setMode(p) p.attrs.Heat = 0 end
local MS = { skydiveEvent = function(p, kind, data) table.insert(missions, { player = p, kind = kind, data = data }) end }
local RSv = { carry = function() return true end, uncarry = function() end, handBack = function() end }
local svcs = { DataService = DS, VehicleService = VS, CharacterService = CSv, ChaseService = Chase, MissionService = MS, RadioService = RSv, ShopService = Shop }
local hb = signal()
local function gameFake()
	return { GetService = function(_, n)
		if n == "Players" then
			return Players
		elseif n == "RunService" then
			return { Heartbeat = hb, IsStudio = function() return true end }
		elseif n == "ReplicatedStorage" then
			return RSto
		end
		return {}
	end }
end
local warns = {}
local function sdEnv()
	local scriptObj = {
		Name = "SkydiveService",
		Parent = {
			FindFirstChild = function(_, n) return if svcs[n] then { __svc = n } else nil end,
			Parent = { FindFirstChild = function(_, n) return if n == "Lib" then { FindFirstChild = function(_, m) return if m == "Notices" then { __lib = "Notices" } else nil end } else nil end },
		},
	}
	local env = H.env({
		script = scriptObj, os = fakeOs, task = fakeTask, Enum = FakeEnum, RaycastParams = FakeRaycastParams, workspace = ws,
		Instance = { new = function(class) return inst(class) end }, game = gameFake(),
	})
	env.warn = function(...) table.insert(warns, table.concat({ ... }, " ")) end
	env.require = function(tok)
		if tok.__shared == "Net" then
			return Net
		elseif tok.__shared == "SkydiveConfig" then
			return K
		elseif tok.__shared == "Skydive" then
			return S
		elseif tok.__shared == "Config" then -- V5 2026-11-28: SkydiveService reads the Glider rows
			return CONFIG
		elseif tok.__svc then
			return svcs[tok.__svc]
		elseif tok.__lib then
			return Notices
		end
		error("require of " .. tostring(tok))
	end
	return env
end
local SD = H.run(H.ST .. "Server/Services/SkydiveService.lua", sdEnv())
svcs.SkydiveService = SD
SD:Init()
SD:Start()
-- V5 2026-11-28: THE LENT PARACHUTE IS GONE (SkydiveService:lend / lentTo removed; RING RUN gives CLASSIC for good). The old
-- scenarios below still say lend(p, on): in this sim that gives / takes CLASSIC in the fake profile (a stand-in for "has a
-- glider"); lentTo(p) is always false (nothing is ever lent now, so nothing lent can be left on anyone).
assert(SD.lend == nil and SD.lentTo == nil, "V5: SkydiveService still has lend / lentTo")
SD.lend = function(_, p, on)
	local pr = profiles[p]
	pr.owned = pr.owned or {}
	pr.owned.Glider = pr.owned.Glider or {}
	pr.owned.Glider.Classic = if on then true else nil
	pr.equipped = pr.equipped or {}
	pr.equipped.Glider = if on then "Classic" else nil
end
SD.lentTo = function(_p) return false end

local function loadAdminSky()
	local env = H.env({ script = { Name = "AdminSky" }, os = fakeOs, task = fakeTask, workspace = ws, game = gameFake() })
	env.warn = function(...) table.insert(warns, table.concat({ ... }, " ")) end
	env.require = function(tok)
		if tok.__aa == "SkyConfig" then
			return SC
		elseif tok.__shared == "SkydiveConfig" then
			return K
		end
		error("AdminSky require of " .. tostring(tok and (tok.__aa or tok.__shared)))
	end
	local Sky = H.run(H.ST .. "Server/Lib/AdminSky.lua", env)
	Sky.now = function() return SERVER0 + T.now end
	Sky.clock = function() return T.now end
	return Sky
end

local uid = 100
local JETT = V3.new(2033, W.Street + 3, 4690)
local function newCharacter(p, at)
	local char = inst("Model", "Character")
	local root = inst("Part", "HumanoidRootPart")
	root.Position, root.CFrame, root.AssemblyLinearVelocity, root.Anchored = at, CF.new(at), V3.new(0, 0, 0), false
	root.Parent = char
	local torso = inst("Part", "UpperTorso")
	torso.Size, torso.CFrame = V3.new(2, 1.6, 1), CF.new(at + V3.new(0, 1, 0))
	torso.Parent = char
	local hum = inst("Humanoid", "Humanoid")
	hum.Health = 100
	hum.Parent = char
	function char:PivotTo(cf) root.Position = cf.Position; root.CFrame = cf; torso.CFrame = cf end
	char.Parent = ws
	p.Character = char
	return char
end
local function mkPlayer(opts)
	opts = opts or {}
	uid += 1
	local p = inst("Player", "P" .. uid)
	p.UserId = uid
	p.Parent = Players
	p.CharacterRemoving = signal()
	function p:RequestStreamAroundAsync() end
	if opts.noChar ~= true then
		newCharacter(p, opts.at or JETT)
	end
	-- (V5 2026-11-28: a parachute = CLASSIC owned and equipped: the migration's result)
	profiles[p] = { cash = opts.cash or 0, skydive = { chute = opts.chute == true, dives = 0, best = 0, hint = false, seen = true },
		owned = { Glider = if opts.chute == true then { Classic = true } else {} }, equipped = { Glider = if opts.chute == true then "Classic" else nil } }
	table.insert(players, p)
	Players.PlayerAdded:Fire(p)
	return p
end
local function rootOf(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
-- THE SAFETY RULE, watched at every tick of C and D: the far focus ("film" / "hold") only on a HELD (anchored) body
local farOnFree = {} -- { "name phase focus" }
local function watchFocus()
	for _, p in players do
		local f = SD.focusOf(p)
		if f ~= nil then
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if not (r and r.Anchored) or p.attrs.Skydive ~= nil then
				table.insert(farOnFree, ("%s %s %s"):format(p.Name, tostring(p.attrs.Skydive), f))
			end
		end
	end
end
local function tick(n: number?, sky: any?)
	for _ = 1, n or 1 do
		T.now += 0.1
		runDue()
		SD.tick(T.now)
		if sky then
			sky.step(0.1)
		end
		watchFocus()
	end
end
local function tickTo(t: number, sky: any?)
	while T.now < t - 1e-9 do
		tick(1, sky)
	end
end
local SKY_ATTRS = { "Skydive", "SkyPaint", "SkyIntro", "SkyCar", "SkyPad", "SkyArm", "SkyEvent", "SkyRings", "SkyPaid" }
local function leftOn(p): string
	local left = {}
	for _, a in SKY_ATTRS do
		if p.attrs[a] ~= nil then
			table.insert(left, a)
		end
	end
	local r = rootOf(p)
	if r and r.Anchored then
		table.insert(left, "anchored")
	end
	if p.ReplicationFocus ~= nil then
		table.insert(left, "focus")
	end
	if SD.lentTo(p) then
		table.insert(left, "lent")
	end
	return table.concat(left, ",")
end
-- a dive flown by the perfect pilot through the real judge, from the last "start" (rings: the judge's "ring" words)
local function dive(p, sky, stopAt)
	local root = rootOf(p)
	local st = sent(p, "Skydive", "start")
	local s0 = st[#st]
	local d = S.newDive(s0.pos, s0.vel, s0.look, true)
	local pilot = P.make(K, S, { V3 = V3, CF = CF, server0 = ws:GetServerTimeNow() - d.t, lag = 0, stick = 1, line = "easy" })
	local got = {}
	local seenMsgs = #net.log
	local steps, rings = 0, 0
	while p.attrs.Skydive == "Fall" or p.attrs.Skydive == "Canopy" do
		local inp, sw = pilot(d, got)
		if sw == "open" and S.canOpen(d) then
			S.open(d)
			net.handlers.Skydive(p, "open")
		end
		local was = d.phase
		S.step(d, inp, 1 / 60)
		if was == "fall" and d.phase == "canopy" and sw ~= "open" then
			net.handlers.Skydive(p, "open")
		end
		root.Position = d.p
		root.AssemblyLinearVelocity = d.v
		steps += 1
		if steps % 6 == 0 then
			tick(1, sky)
			for k = seenMsgs + 1, #net.log do
				local m = net.log[k]
				if m.player == p and m.name == "Skydive" and m.args[1] == "ring" then
					got[m.args[2].index] = true
					S.boost(d)
					rings += 1
				end
			end
			seenMsgs = #net.log
		end
		if stopAt and stopAt(d) then
			break
		end
		if steps > 60 * 700 then
			break
		end
	end
	return rings, d
end

---------------------------------------------------------------------------------------------------------------------
-- C  SkydiveService
---------------------------------------------------------------------------------------------------------------------
do
	-- lend / owns
	local a = mkPlayer()
	check("C owns: no parachute bought, none lent -> false", SD:owns(a) == false)
	SD:lend(a, true)
	check("C lend(true): owns -> true, nothing written to the profile", SD:owns(a) == true and profiles[a].skydive.chute == false)
	SD:lend(a, false)
	check("C lend(false): owns -> false again", SD:owns(a) == false)
	SD:lend(a, true)
	SD.onLeave(a)
	check("C V5: a leave takes no glider away (owned for good; nothing is lent)", SD.lentTo(a) == false and SD:owns(a) == true)
	SD:lend(a, false) -- (the sim's stand-in taken away again)
	local okI = SD:intro(a, "event", nil, "event")
	check("C no glider: the event intro is refused \"chute\" (the notice needGlider)", okI == false and a.attrs.SkyIntro == nil and noticed(a, "needGlider") == 1)

	-- watch
	local heard = {}
	local stop = SD.watch(function(p, kind, data) table.insert(heard, { p = p, kind = kind, data = data }) end)
	-- THE EVENT INTRO (on foot, lent)
	SD:lend(a, true)
	stateFolder.attrs.SkyBy = 79943553
	local ok, why = SD:intro(a, "event", nil, "event")
	local it = sent(a, "Skydive", "intro")
	it = it[#it]
	check("C the event intro starts: cut \"event\", skip false, event = true, by = the state's SkyBy", ok == true and it and it.cut == "event" and it.skip == false
		and it.event == true and it.by == 79943553, why)
	check("C before the take: the focus is the body's (never \"film\" before the take)", a.ReplicationFocus == nil and SD.focusOf(a) == nil and not rootOf(a).Anchored)
	local c0 = T.now
	tickTo(c0 + K.Intro.Fade + 0.05)
	check("C the take: the body held (anchored), THEN the far FILM focus at Intro.FilmFocus", rootOf(a).Anchored == true and SD.focusOf(a) == "film" and a.ReplicationFocus ~= nil
		and (a.ReplicationFocus.CFrame.Position - K.Intro.FilmFocus).Magnitude < 1e-6)
	net.handlers.Skydive(a, "skip")
	check("C the event cut cannot be skipped", SD.debug(a).skipped == false and SD.focusOf(a) == "film")
	tickTo(c0 + K.Intro.Cuts.event - K.Intro.Early - 0.15)
	net.handlers.Skydive(a, "dive")
	check("C \"dive\" before Cuts.event - Early: refused; the focus still the film's", a.attrs.Skydive == nil and SD.focusOf(a) == "film")
	tickTo(c0 + K.Intro.Cuts.event + 0.5)
	check("C at Cuts.event (no \"ready\" yet): still the film focus (the hold's comes EventLoad s later or at \"ready\")", SD.focusOf(a) == "film")
	tickTo(c0 + K.Intro.Cuts.event + K.Intro.EventLoad + 0.15)
	check("C at Cuts.event + EventLoad: the hold's focus (Stream.Focus) on the held body", SD.focusOf(a) == "hold" and rootOf(a).Anchored == true
		and (a.ReplicationFocus.CFrame.Position - K.Stream.Focus).Magnitude < 1e-6)
	tickTo(c0 + K.Intro.Cuts.event + K.Intro.EventLoad + K.Intro.HoldMax - 0.3)
	check("C no dive by itself before the hold + HoldMax (the hold began EventLoad s later)", a.attrs.Skydive == nil and SD.debug(a).intro == true)
	tickTo(c0 + K.Intro.Cuts.event + K.Intro.EventLoad + K.Intro.HoldMax + 0.15)
	check("C the dive starts by itself at the hold + HoldMax: Fall, the root free, the body's own focus", a.attrs.Skydive == "Fall" and not rootOf(a).Anchored
		and a.ReplicationFocus == nil and SD.focusOf(a) == nil)
	check("C the watcher heard the dive begin (\"bail\")", #heard >= 1 and heard[#heard].kind == "bail" and heard[#heard].p == a)
	check("C the islet car: slot 1 for a lone diver", cars[a] ~= nil and (cars[a].PrimaryPart.Position - (S.carGround("islet", 1).Position + V3.new(0, 2.2, 0))).Magnitude < 1e-6)
	local nRing = 0
	local was = #heard
	local rings = dive(a, nil)
	for k = was + 1, #heard do
		if heard[k].kind == "ring" and heard[k].p == a then
			nRing += 1
		end
	end
	check(("C a whole dive: the watcher heard every ring the judge counted (%d)"):format(rings), rings >= 35 and nRing == rings, nRing .. " / " .. rings)
	check("C the dive's end on the islet: SkyCar, the watcher heard \"land\"", a.attrs.SkyCar == true and heard[#heard].kind == "land")
	stop()
	local n0 = #heard
	SD.putBack(a, "sea")
	check("C a stopped watcher hears nothing more", #heard == n0)
	tick(20)
	-- the focus was never far on a flying body: checked by the dive loop's ticks (every sample)
	-- START's "run" cut in the event (skippable)
	local b = mkPlayer()
	SD:lend(b, true)
	SD:intro(b, "event", nil, "run")
	local itb = sent(b, "Skydive", "intro")[1]
	check("C START's event intro: cut \"run\", skip true (the run cut can be skipped, as today), event = true", itb and itb.cut == "run" and itb.skip == true and itb.event == true)
	tick(1)
	SD.endIntro(b, "stopped")
	check("C STOP mid-film on foot: nothing left (no car to put back)", leftOn(b) == "" and cars[b] == nil, leftOn(b))
	SD:lend(b, false)
	-- an unknown cut asked: the run cut
	SD:lend(b, true)
	SD:intro(b, "event", nil, "full")
	local itc = sent(b, "Skydive", "intro")
	check("C an event intro never plays \"full\" (any other cut asked = \"run\")", itc[#itc].cut == "run")
	SD.endIntro(b, "stopped")
	tick(2)

	-- a passenger: refused for a talk, not for the event; take() empties the car
	local d1, d2 = mkPlayer({ chute = true }), mkPlayer()
	local carD = mkCar(d1, JETT + V3.new(-12, -0.8, 0), V3.new(0, 0, 1))
	CSv:seat(d1, carD, "DriverSeat")
	CSv:seat(d2, carD, "PassengerSeat")
	local okT, whyT = SD:intro(d1, "talk")
	check("C a talk intro with a passenger: refused \"passenger\" (as today)", okT == false and whyT == "passenger")
	SD:lend(d1, true)
	SD:lend(d2, true)
	local okE = SD:intro(d1, "event", nil, "event")
	check("C the event intro with a passenger: not refused", okE == true)
	local okE2 = SD:intro(d2, "event", nil, "event")
	check("C the passenger's own event intro (riding someone else's car): not refused", okE2 == true)
	CSv.vacated = 0
	local cE = T.now
	tickTo(cE + K.Intro.Fade + 0.05)
	check("C the take: the car emptied by its doors (vacate), then away; both bodies held", (CSv.vacated or 0) >= 1 and carD.destroyed == true and rides[d2] == nil
		and rides[d1] == nil and rootOf(d1).Anchored and rootOf(d2).Anchored)
	-- STOP mid-film: the car put back where it stood, the driver in it
	SD.endIntro(d1, "stopped")
	SD.endIntro(d2, "stopped")
	check("C STOP mid-film: the driver's car put back where it stood, the driver in it", cars[d1] ~= nil and (cars[d1].PrimaryPart.Position - (carD.PrimaryPart.Position)).Magnitude < 3
		and rides[d1] ~= nil and rides[d1].name == "DriverSeat")
	check("C STOP mid-film: no Sky* attribute, no anchored body, no far focus (driver and passenger)", leftOn(d1) == "" and leftOn(d2) == "", leftOn(d1) .. " | " .. leftOn(d2))
	local stopped = sent(d1, "Skydive", "introEnd")
	check("C STOP mid-film: the client is told (introEnd why = \"stopped\")", stopped[#stopped] and stopped[#stopped].why == "stopped")
	SD:lend(d1, false)
	SD:lend(d2, false)

	-- the quest / chase refusals
	local q = mkPlayer()
	SD:lend(q, true)
	q.attrs.MissionId = "lose_them"
	local okQ, whyQ = SD:intro(q, "event", nil, "event")
	check("C another quest under way: the event intro refused \"quest\", nothing set", okQ == false and whyQ == "quest" and q.attrs.SkyIntro == nil and not rootOf(q).Anchored)
	q.attrs.MissionId = K.Mission.Id
	local okL = SD:intro(q, "event", nil, "event")
	check("C LEAP OF FAITH under way: the event intro goes", okL == true)
	SD.endIntro(q, "stopped")
	q.attrs.MissionId = nil
	q.attrs.Heat = 2
	local okC, whyC = SD:intro(q, "event", nil, "event")
	check("C a chase: refused \"chase\"", okC == false and whyC == "chase")
	q.attrs.Heat = nil
	SD:lend(q, false)

	-- DIVE AGAIN without the event's permission
	local g1 = mkPlayer({ chute = true })
	local okA, whyA = SD:intro(g1, "again")
	check("C DIVE AGAIN with no againCheck: refused (\"again\")", okA == false and whyA == "again")
	SD.againCheck = function() return false end
	net.handlers.Skydive(g1, "again")
	check("C DIVE AGAIN refused by againCheck: nothing starts", g1.attrs.SkyIntro == nil)
	SD.againCheck = function() return true end
	net.handlers.Skydive(g1, "again")
	local ita = sent(g1, "Skydive", "intro")
	check("C DIVE AGAIN allowed: cut \"jets\", skip true, start = where they stand", g1.attrs.SkyIntro ~= nil and ita[#ita].cut == "jets" and ita[#ita].skip == true
		and typeof(ita[#ita].start) == "CFrame" and (ita[#ita].start.Position - rootOf(g1).Position).Magnitude < 1e-6)
	SD.endIntro(g1, "stopped")
	SD.againCheck = nil
	tick(3)

	-- 40 divers at once: the islet cars on separate slots; then 19 put-backs at the runway's head
	local many = {}
	for i = 1, 40 do
		local p = mkPlayer()
		SD:lend(p, true)
		SD:intro(p, "event", nil, "run")
		table.insert(many, p)
	end
	tick(6) -- (past Intro.SkipAfter: a skip is taken)
	for _, p in many do
		net.handlers.Skydive(p, "skip")
		net.handlers.Skydive(p, "dive")
	end
	tick(1)
	local at = {}
	for _, p in many do
		if cars[p] then
			table.insert(at, cars[p].PrimaryPart.Position)
		end
	end
	local minD = math.huge
	for i = 1, #at do
		for j = i + 1, #at do
			minD = math.min(minD, (V3.new(at[i].X, 0, at[i].Z) - V3.new(at[j].X, 0, at[j].Z)).Magnitude)
		end
	end
	check("C 40 dives started in the same second: 40 islet cars, no two within 9 studs", #at == 40 and minD >= 9, ("%d cars, nearest %.1f"):format(#at, minD))
	local first = cars[many[1]] and cars[many[1]].PrimaryPart.Position
	check("C the first of them on slot 1 (today's spot)", first and (first - (S.carGround("islet", 1).Position + V3.new(0, 2.2, 0))).Magnitude < 1e-6)
	for i = 20, 40 do
		SD.drop(many[i], "gone") -- (the rest stop here: only the 19 below are put back)
	end
	for i = 1, 19 do
		SD.putBack(many[i], "sea")
	end
	tick(6)
	local rw = {}
	for i = 1, 19 do
		local c = cars[many[i]]
		if c and math.abs(c.PrimaryPart.Position.Y - (W.Street + 2.2)) < 1e-3 then
			table.insert(rw, c.PrimaryPart.Position)
		end
	end
	local minR = math.huge
	for i = 1, #rw do
		for j = i + 1, #rw do
			minR = math.min(minR, (V3.new(rw[i].X, 0, rw[i].Z) - V3.new(rw[j].X, 0, rw[j].Z)).Magnitude)
		end
	end
	check("C 19 put-backs at once: 19 cars at the runway's head, no two within 9 studs", #rw == 19 and minR >= 9, ("%d cars, nearest %.1f"):format(#rw, minR))
	for _, p in many do
		SD.drop(p, "gone")
		SD:lend(p, false)
		p.Parent = nil
		SD.onLeave(p)
	end
	tick(5)
	for _, p in { a, b, d1, d2, q, g1 } do
		SD.drop(p, "gone")
		SD:lend(p, false)
		p.Parent = nil
		SD.onLeave(p)
	end
	tick(5)
	check("C nothing of the skydive's state left after the drops and leaves", SD.debugCount() == 0, SD.debugCount())
	check("C the far focus was never on a body that was not held (every tick of C)", #farOnFree == 0, table.concat(farOnFree, "; "))
end

---------------------------------------------------------------------------------------------------------------------
-- D  AdminSky + the real SkydiveService
---------------------------------------------------------------------------------------------------------------------
do
	table.clear(grants)
	local state = {}
	local setOrder = {}
	local function setState(name, v)
		state[name] = v
		stateFolder.attrs[name] = v
		table.insert(setOrder, name)
	end
	local Sky = loadAdminSky()
	local NetA = { fire = function(p, name, kind, data) Net.fire(p, name, kind, data) end }
	Sky.bind({ skydive = SD, data = DS, shop = Shop, chase = Chase, net = NetA, set = setState })
	check("D bind: AdminSky is SkydiveService's againCheck and a watcher", SD.againCheck == Sky.againOk)

	local free1 = mkPlayer({ at = V3.new(-3000, 3, 2000) }) -- far from Cloud Nine
	local tut = mkPlayer()
	tut.attrs.TutorialActive = true
	local chased = mkPlayer({ chute = true })
	chased.attrs.Heat = 1
	local quest = mkPlayer()
	quest.attrs.MissionId = "lose_them"
	local early = mkPlayer({ chute = true }) -- already in a skydive at the press (a pad / talk intro of their own)
	SD:intro(early, "talk")
	local noChar = mkPlayer({ noChar = true }) -- a client in the world but no body: the order is refused
	local late = mkPlayer()
	local lateProfile = profiles[late]
	profiles[late] = nil -- (its profile still loading)
	local notReady = mkPlayer() -- in the garage (its client says not free)
	local press = SERVER0 + T.now
	local from = SC.fromFor(press, "event")
	local untilT = from + SC.Total
	Sky.start("skyA", from, untilT, { cut = "event", press = press, by = 79943553 })
	check("D start: the state attributes, SkyId written last", state.SkyId == "skyA" and setOrder[#setOrder] == "SkyId" and state.SkyFrom == from and state.SkyUntil == untilT
		and state.SkyCut == "event" and state.SkyGoal == 20 and state.SkyPress == press and state.SkyBy == 79943553)
	check("D active(), id()", Sky.active() == true and Sky.id() == "skyA")
	for _, p in { free1, tut, chased, quest, early, noChar, late } do
		Sky.ready(p, true)
	end
	Sky.ready(notReady, false)
	tick(1, Sky)
	local function intros(p) return #sent(p, "Skydive", "intro") end
	check("D a free player far away: their film ordered at once (cut \"event\"), the order saved first, in the event (SkyEvent), CLASSIC given (V5)",
		intros(free1) == 1 and sent(free1, "Skydive", "intro")[1].cut == "event" and profiles[free1].adminSky.film == true and free1.attrs.SkyEvent == true
		and SD:owns(free1) and profiles[free1].owned.Glider.Classic == true and #sent(free1, "AdminAbuse", "skyGlider") == 1 and Sky.isIn(free1)) -- (V5: CLASSIC given for good, not lent)
	check("D the tutorial, a chase, another quest, the garage: no film yet, not in the event, nothing lent", intros(tut) == 0 and intros(chased) == 0
		and intros(quest) == 0 and intros(notReady) == 0 and tut.attrs.SkyEvent == nil and chased.attrs.SkyEvent == nil and quest.attrs.SkyEvent == nil
		and not SD.lentTo(tut) and not SD.lentTo(quest))
	check("D a player already in a skydive: film = true, no film, in the event", intros(early) == 1 and profiles[early].adminSky.film == true and early.attrs.SkyEvent == true)
	check("D a profile still loading: not a member yet", Sky.state(late) == nil)
	check("D a refused order (no body): not seen (film nil), not in, nothing lent, nothing of the intro left",
		profiles[noChar].adminSky.film == nil and noChar.attrs.SkyEvent == nil and not SD.lentTo(noChar) and noChar.attrs.SkyIntro == nil and Sky.state(noChar).tries == 1)
	tickTo(T.now + 2, Sky)
	check("D ... not asked again before Film.Retry s", Sky.state(noChar).tries == 1)
	tickTo(T.now + SC.Film.Retry, Sky)
	check("D ... asked again after Retry, refused again: Tries 2 reached -> in the event with no film", Sky.state(noChar).tries == 2 and Sky.state(noChar).film == "done"
		and noChar.attrs.SkyEvent == true)
	profiles[late] = lateProfile
	tick(1, Sky)
	check("D a profile that loads later: a member, their film ordered", intros(late) == 1 and late.attrs.SkyEvent == true)
	tut.attrs.TutorialActive = nil
	tick(1, Sky)
	check("D the tutorial over: their film comes then", intros(tut) == 1 and tut.attrs.SkyEvent == true)
	local stale = T.now
	-- the chased player: their client's word goes stale while the chase is on (no film), then free
	tickTo(T.now + SC.ReadyStale + 1, Sky)
	chased.attrs.Heat = nil
	tick(2, Sky)
	check("D a word older than ReadyStale s: no film even when free", intros(chased) == 0)
	Sky.ready(chased, true)
	tick(1, Sky)
	check("D the chase over and a fresh word: the film", intros(chased) == 1 and chased.attrs.SkyEvent == true)

	-- THE DIVES: a new event (the film rules above were the first one's; its STOP calls free1's film off), free1 diving from
	-- its film at once, as a player does: two dives fit in the 6 minutes
	Sky.stop()
	check("D STOP of the first event: free1's event intro called off, nothing left", SD.introOf(free1) == nil and leftOn(free1) == "", leftOn(free1))
	tick(2, Sky)
	press = SERVER0 + T.now
	from = SC.fromFor(press, "event")
	untilT = from + SC.Total
	Sky.start("sky1", from, untilT, { cut = "event", press = press, by = 79943553 })
	Sky.ready(free1, true)
	tick(1, Sky)
	check("D a new event: a new record, free1's film again (a new id)", profiles[free1].adminSky.id == "sky1" and profiles[free1].adminSky.film == true and SD.introOf(free1) == "event")
	-- free1's film: the take, the film focus on a held body, the hold, the dive; rings counted ring for ring
	local itAll = sent(free1, "Skydive", "intro")
	local itF = itAll[#itAll]
	check("D the intro carries event = true and by = SkyBy", itF.event == true and itF.by == 79943553)
	tickTo(T.now + K.Intro.Cuts.event, Sky)
	net.handlers.Skydive(free1, "ready")
	net.handlers.Skydive(free1, "dive")
	check("D the dive starts from the event's hold", free1.attrs.Skydive == "Fall")
	local ringsBefore = profiles[free1].adminSky.rings
	local judged = dive(free1, Sky)
	local rec = profiles[free1].adminSky
	check(("D every ring the judge counted is the event's (%d): saved, and the attribute"):format(judged), rec.rings == ringsBefore + judged and free1.attrs.SkyRings == rec.rings)
	check("D the dive counted: dives 1, best = this dive's rings", rec.dives == 1 and rec.best == judged)
	check(("D marks paid up to marksPassed(%d) = %d"):format(rec.rings, SC.marksPassed(rec.rings)), rec.paid == SC.marksPassed(rec.rings) and free1.attrs.SkyPaid == rec.paid)
	-- V5 2026-11-28 (section 10): all nine ring marks in the first dive, the tenth at its LANDING (the islet, 20+ rings)
	local pm = sent(free1, "AdminAbuse", "skyPaid")
	check("D V5: the first dive's landing paid mark 10 (skyPaid { 10, 10 } last): the ADMIN GLIDER owned (equipped: Classic was), the rims",
		rec.paid == 10 and pm[#pm] and pm[#pm].from == 10 and pm[#pm].to == 10 and profiles[free1].owned.Glider.Admin == true and profiles[free1].owned.Rims.SkyRing == true
		and profiles[free1].equipped.Glider == "Classic", pm[#pm] and (pm[#pm].from .. ".." .. pm[#pm].to))
	local mine = {}
	for _, gr in grants do
		if gr.player == free1 then
			table.insert(mine, gr)
		end
	end
	local order, written = {}, true
	for i, gr in mine do
		table.insert(order, gr.kind .. ":" .. tostring(gr.value))
	end
	-- each grant was made with rec.paid already at (or past) its mark
	local k = 0
	for i = 1, rec.paid do
		local m = SC.Marks[i]
		if m.cash or m.crate then
			k += 1
			local gr = mine[k]
			if not gr or (gr.paidThen or 0) < i or (m.cash and gr.value ~= m.cash) or (m.crate and gr.value ~= m.crate) then
				written = false
			end
		end
	end
	check("D every mark written to the profile (rec.paid) BEFORE its reward, in order, each once", written and k == #mine, table.concat(order, " "))
	check("D the cash's reason is \"Ring run\"", mine[1] and mine[1].reason == "Ring run")
	local paidMsgs = sent(free1, "AdminAbuse", "skyPaid")
	local contiguous = #paidMsgs > 0 and paidMsgs[1].from == 1 and paidMsgs[#paidMsgs].to == rec.paid
	for i = 2, #paidMsgs do
		if paidMsgs[i].from ~= paidMsgs[i - 1].to + 1 then
			contiguous = false
		end
	end
	check("D \"skyPaid\" { from, to } for every step, back to back, none twice", contiguous)
	-- a client's words never add a ring or a mark
	local r0, p0 = rec.rings, rec.paid
	for _, w in { "ring", "land", "open", "bail", "car" } do
		net.handlers.Skydive(free1, w)
	end
	tick(3, Sky)
	check("D no client word adds a ring or a mark (\"ring\", \"land\", ... on the remote)", rec.rings == r0 and rec.paid == p0)
	-- a non-member's own dive counts nothing: a player whose saved record is a NEWER event's (never a member here) dives on
	-- their own (a talk intro with a parachute of their own); their judged rings go nowhere
	local newer = mkPlayer({ chute = true })
	profiles[newer].adminSky = { id = "skyNEW", from = untilT + 1000, rings = 7, paid = 1 }
	Sky.ready(newer, true)
	tick(1, Sky)
	check("D a profile whose record is a NEWER event's: left alone (not a member)", Sky.state(newer) == nil and profiles[newer].adminSky.id == "skyNEW")
	SD:intro(newer, "talk")
	tickTo(T.now + K.Intro.Cuts.run + 0.2, Sky)
	net.handlers.Skydive(newer, "dive")
	local jn = dive(newer, Sky, function(d) return d.p.Y < 9200 end)
	check(("D a player not in the event: their judged rings (%d) count nothing"):format(jn), jn > 0 and profiles[newer].adminSky.rings == 7 and newer.attrs.SkyRings == nil)
	SD.drop(newer, "gone")
	-- DIVE AGAIN from the islet (SkyCar)
	check("D after the islet landing: SkyCar, againOk", free1.attrs.SkyCar == true and Sky.againOk(free1) == true)
	check("D againOk: false for a player not in the event", Sky.againOk(newer) == false)
	local carBefore = cars[free1]
	net.handlers.Skydive(free1, "again")
	local itA = sent(free1, "Skydive", "intro")
	itA = itA[#itA]
	local lastCar = nil
	for i = #missions, 1, -1 do
		if missions[i].player == free1 and missions[i].kind == "car" then
			lastCar = missions[i].data
			break
		end
	end
	check("D DIVE AGAIN: the wait for the car finished first (\"car\", why \"again\"), SkyCar gone, cut \"jets\" from the car's place",
		free1.attrs.SkyCar == nil and lastCar and lastCar.why == "again" and itA.cut == "jets" and carBefore and typeof(itA.start) == "CFrame"
		and (itA.start.Position - carBefore.PrimaryPart.Position).Magnitude < 3)
	tickTo(T.now + K.Intro.Cuts.jets, Sky)
	net.handlers.Skydive(free1, "dive")
	local judged2 = dive(free1, Sky)
	check(("D the second dive (%d rings): the total is both dives', nothing paid twice (V5: mark 10 stays paid)"):format(judged2), rec.rings == judged + judged2 and rec.dives == 2
		and rec.paid == 10 and profiles[free1].owned.Glider.Admin == true and profiles[free1].owned.Rims and profiles[free1].owned.Rims.SkyRing == true)
	note(("one perfect diver: %d + %d = %d rings in two dives, %d marks"):format(judged, judged2, rec.rings, rec.paid))
	-- a rejoin mid-event: no second film, the count kept
	local nIntro = intros(free1)
	free1.Parent = nil
	Sky.leave(free1)
	SD.onLeave(free1)
	check("D a leave: nothing of the event left on them (no Sky* attribute, nothing lent)", free1.attrs.SkyEvent == nil and free1.attrs.SkyRings == nil
		and free1.attrs.SkyPaid == nil and not SD.lentTo(free1))
	free1.Parent = Players
	Sky.ready(free1, true)
	tick(2, Sky)
	check("D a rejoin: in again with no second film, rings and marks kept", intros(free1) == nIntro and free1.attrs.SkyEvent == true and free1.attrs.SkyRings == rec.rings
		and profiles[free1].adminSky.paid == rec.paid)
	-- another server: the same profile, the same event
	-- (the same profile on a second server: its own Player object there)
	local Sky2 = loadAdminSky()
	local filmsThere = 0
	Sky2.bind({ skydive = { watch = function() return function() end end, lend = function() end, isDiving = function() return false end,
		intro = function() filmsThere += 1 return true end }, data = DS, shop = Shop, chase = Chase, net = { fire = function() end }, set = function() end })
	local twin = inst("Player", "Twin")
	twin.UserId, twin.Parent = free1.UserId, Players
	profiles[twin] = profiles[free1]
	table.insert(players, twin)
	free1.Parent = nil -- (gone from this server's list while the other server has them)
	Sky2.start("sky1", from, untilT, { cut = "event", press = press, by = 79943553 })
	local grantsN = #grants
	local before, paidBefore = rec.rings, rec.paid
	Sky2.ready(twin, true)
	Sky2.step(0.25)
	Sky2.onDive(twin, "ring", { index = 1 })
	check("D another server: no film (saved), the rings go on from the saved count, no mark paid twice", filmsThere == 0 and Sky2.state(twin).film == "done"
		and profiles[twin].adminSky.rings == before + 1 and rec.paid == SC.marksPassed(before + 1) and #grants - grantsN <= SC.marksPassed(before + 1) - paidBefore,
		("%d -> %d rings, %d grants"):format(before, rec.rings, #grants - grantsN))
	Sky2.finish("stop")
	twin.Parent = nil
	free1.Parent = Players
	rec.rings = before -- (the second server's ring: kept out of the counts below)
	Sky.ready(free1, true)
	-- a newer event's record on a profile: left alone
	-- againOk with less than 30 s left
	tickTo(untilT - SERVER0 - SC.Again.MinLeft + 1, Sky)
	check("D againOk: false with less than Again.MinLeft s left", Sky.againOk(free1) == false)
	-- a ring after the end, members still there (the loop not yet run)
	local tutRec = profiles[tut].adminSky
	-- tut dives now and is in the air at the end
	tickTo(T.now + 0.1, Sky)
	local inAir = tut
	local wasRings = tutRec.rings
	-- the natural end
	local endAt = untilT - SERVER0
	-- what is under way at the end: intros and dives
	tickTo(endAt - 0.05, Sky)
	T.now = endAt + 0.01
	Sky.onDive(tut, "ring", { index = 3 })
	check("D a ring at or after `until` (before the loop's end): not counted", tutRec.rings == wasRings)
	local endsBefore, phases = 0, {}
	for _, p in players do
		endsBefore += #sent(p, "Skydive", "introEnd")
		phases[p] = { p.attrs.Skydive, SD.introOf(p) }
	end
	Sky.step(0.1)
	local endsAfter, kept = 0, true
	for _, p in players do
		endsAfter += #sent(p, "Skydive", "introEnd")
		if phases[p][1] ~= p.attrs.Skydive or phases[p][2] ~= SD.introOf(p) then
			kept = false
		end
	end
	check("D the natural end calls no intro off and leaves every dive as it was", endsAfter == endsBefore and kept)
	check("D the natural end: SkyId cleared FIRST, every state attribute cleared", state.SkyId == "" and setOrder[#setOrder - 6] == "SkyId" and state.SkyFrom == 0
		and state.SkyUntil == 0 and state.SkyGoal == 0 and state.SkyCut == "" and state.SkyBy == 0)
	local overAll = sent(free1, "AdminAbuse", "skyOver")
	local over = { overAll[#overAll] }
	check("D the natural end: \"skyOver\" { id, why time, rings, paid, best, dives, goal, glider (V5) } to who was in it", over[1] and over[1].id == "sky1" and over[1].why == "time"
		and over[1].rings == rec.rings and over[1].paid == rec.paid and over[1].dives == rec.dives and over[1].goal == 20 and over[1].best == rec.best and over[1].glider == "Admin")
	check("D no \"skyOver\" to a player never in it", #sent(newer, "AdminAbuse", "skyOver") == 0)
	local leftAll = {}
	for _, p in Players:GetPlayers() do
		if p.attrs.SkyEvent ~= nil or p.attrs.SkyRings ~= nil or p.attrs.SkyPaid ~= nil or SD.lentTo(p) then
			table.insert(leftAll, p.Name)
		end
	end
	check("D the natural end: no SkyEvent / SkyRings / SkyPaid and nothing lent on anyone", #leftAll == 0, table.concat(leftAll, ","))
	check("D active() false after the end, again refused", Sky.active() == false and Sky.againOk(free1) == false)
	Sky.onDive(free1, "ring", { index = 2 })
	check("D a ring after the end: counted nowhere", profiles[free1].adminSky.rings == rec.rings)

	-- STOP: a new event; an event intro in its film is called off and the car put back
	local driver = mkPlayer()
	local carS = mkCar(driver, JETT + V3.new(-20, -0.8, 0), V3.new(1, 0, 0))
	CSv:seat(driver, carS, "DriverSeat")
	local own = mkPlayer({ chute = true }) -- an intro of their own (a talk): STOP leaves it
	local press2 = SERVER0 + T.now
	local from2 = SC.fromFor(press2, "run")
	Sky.start("sky2", from2, from2 + SC.Total, { cut = "run", press = press2, by = 5 })
	Sky.ready(driver, true)
	tick(1, Sky)
	SD:intro(own, "talk")
	check("D START's event: the run cut ordered", sent(driver, "Skydive", "intro")[1].cut == "run" and driver.attrs.SkyEvent == true)
	tickTo(T.now + 1, Sky)
	check("D the take: the car away, the body held", cars[driver] == nil and rootOf(driver).Anchored == true)
	Sky.stop()
	check("D STOP: the event's intro called off, the car back where it stood, the driver in it", cars[driver] ~= nil and rides[driver] and rides[driver].name == "DriverSeat"
		and (cars[driver].PrimaryPart.Position - carS.PrimaryPart.Position).Magnitude < 3)
	check("D STOP: nothing of the event or the intro left on the driver", leftOn(driver) == "", leftOn(driver))
	check("D STOP: an intro of the player's own (a talk) left alone", SD.introOf(own) == "talk")
	local overS = sent(driver, "AdminAbuse", "skyOver")
	check("D STOP: \"skyOver\" why \"stop\"", overS[1] and overS[1].why == "stop" and overS[1].id == "sky2")
	-- replaced
	local press3 = SERVER0 + T.now
	Sky.start("sky3", SC.fromFor(press3, "run"), SC.fromFor(press3, "run") + 360, { cut = "run", press = press3 })
	Sky.ready(driver, true)
	tick(1, Sky)
	Sky.start("sky3", SC.fromFor(press3, "run"), SC.fromFor(press3, "run") + 360, { cut = "run", press = press3 })
	check("D the same PLAY again (a row read again): no second film", #sent(driver, "Skydive", "intro") == 2)
	local press4 = SERVER0 + T.now
	Sky.start("sky4", SC.fromFor(press4, "run"), SC.fromFor(press4, "run") + 360, { cut = "run", press = press4 })
	local overR = sent(driver, "AdminAbuse", "skyOver")
	check("D a newer PLAY replaces the one on: \"skyOver\" why \"replaced\", then the new event", overR[#overR].why == "replaced" and overR[#overR].id == "sky3" and Sky.id() == "sky4")
	Sky.start("old", 1, SERVER0 + T.now - 1, { cut = "run" })
	check("D a PLAY whose time is over: ignored", Sky.id() == "sky4")
	Sky.stop()
	-- every leave and end: nothing left on anyone
	for _, p in players do
		if p.Parent then
			SD.drop(p, "gone")
			SD:lend(p, false)
		end
	end
	tick(10)
	local still = {}
	for _, p in players do
		if p.Parent and (p.attrs.SkyEvent ~= nil or p.attrs.SkyRings ~= nil or p.attrs.SkyPaid ~= nil or SD.lentTo(p)) then
			table.insert(still, p.Name)
		end
	end
	check("D after every end: no event attribute and nothing lent on anyone", #still == 0, table.concat(still, ","))
	local adminWarns = {}
	for _, w in warns do
		if string.find(w, "AdminSky", 1, true) and not string.find(w, "film order", 1, true) then
			table.insert(adminWarns, w)
		end
	end
	check("D no AdminSky error on the way", #adminWarns == 0, table.concat(adminWarns, " | "))
	check("D the far focus was never on a body that was not held (every tick of D, two whole dives)", #farOnFree == 0, table.concat(farOnFree, "; "))
	local _ = stale
end

---------------------------------------------------------------------------------------------------------------------
-- E  AdminAbuseService (real, on fakes; the staged file against today's)
---------------------------------------------------------------------------------------------------------------------
local function loadAAS(path: string, withSky: boolean)
	local E = { log = {}, t = 5000, sent = 1764000000, idN = 0, stamp = 1764000000000 }
	local function log(...)
		local parts = {}
		for _, v in { ... } do
			table.insert(parts, tostring(v))
		end
		table.insert(E.log, table.concat(parts, " "))
	end
	E.logf = log
	local folderAttrs = {}
	local folder = { Name = "", attrs = folderAttrs }
	function folder:SetAttribute(k, v) folderAttrs[k] = v end
	function folder:GetAttribute(k) return folderAttrs[k] end
	E.folder = folder
	local fakeInstance = { new = function(class)
		if class == "Folder" then
			return folder
		end
		return { SetAttribute = function() end }
	end }
	-- the Libs
	local function evLib(name)
		local L = { cur = nil }
		function L.active() return L.cur ~= nil and E.t < L.cur.untilT end
		function L.id() return L.cur and L.cur.id end
		function L.stop() log(name .. ".stop", L.cur and L.cur.id) L.cur = nil end
		function L.join() end
		function L.leave() end
		function L.ready(p, on) log(name .. ".ready", p.Name, on) end
		function L.bind() end
		function L.joinAll() end
		function L.closing() end
		function L.filmWide(id) log(name .. ".filmWide", id) end
		function L.filmSaid() return false end
		function L.filmStop() log(name .. ".filmStop") end
		return L
	end
	local AEv = evLib("Event")
	function AEv.start(id, from, untilT, opts)
		if AEv.cur and AEv.cur.id == id then
			return
		end
		if untilT <= E.t then
			return
		end
		log("Event.start", id, from, untilT, opts and opts.film)
		AEv.cur = { id = id, untilT = untilT }
	end
	local ARun = evLib("Run")
	function ARun.start(id, untilT, hold)
		log("Run.start", id, untilT, hold)
		ARun.cur = { id = id, untilT = untilT }
	end
	local ASky = evLib("Sky")
	function ASky.start(id, from, untilT, opts)
		if ASky.cur and ASky.cur.id == id then
			return
		end
		if untilT <= E.t then
			return
		end
		log("Sky.start", id, from, untilT, opts.cut, opts.press, opts.by)
		ASky.cur = { id = id, untilT = untilT }
	end
	E.event, E.run, E.sky = AEv, ARun, ASky
	local row = {}
	E.row = row
	local fakeSync = { new = function(opts)
		local s = { dispatch = opts.dispatch, log = {} }
		E.dispatch = opts.dispatch
		function s:start() end
		function s:debugPoll()
			local list = {}
			for _, p in row do
				table.insert(list, p)
			end
			table.sort(list, function(a, b) return a.Stamp > b.Stamp end)
			for _, p in list do
				opts.dispatch(table.clone(p), true)
			end
		end
		function s:publish(action, data, rows)
			E.idN += 1
			E.stamp += 1000
			local packet = { Id = ("P%03d"):format(E.idN), Sent = E.sent, Stamp = E.stamp, Action = action, Data = data }
			log("publish", action, packet.Id)
			opts.dispatch(packet, false)
			for key in rows or {} do
				row[key] = packet
			end
			return packet
		end
		return s
	end }
	E.packet = function(action, data, stampOff)
		E.idN += 1
		E.stamp += 1000
		return { Id = ("Q%03d"):format(E.idN), Sent = E.sent, Stamp = E.stamp + (stampOff or 0), Action = action, Data = data }
	end
	local libs = {
		AdminAbuseSync = fakeSync,
		AdminFreeze = { bind = function() end, holdChase = function() end, hold = function() end, release = function() end, releaseAll = function() log("Freeze.releaseAll") end },
		AdminFilmSet = { build = function() return { Parent = nil }, 0 end },
		AdminRun = ARun, AdminDrop = { bind = function() end, claim = function() end, sync = function() end, leave = function() end, active = function() return false end, id = function() return nil end, start = function() end, stop = function() end },
		AdminEvent = AEv, AdminSky = ASky,
		Notices = { tell = function(p, key) log("notice", p.Name, key) end },
	}
	local fakeConfig = {
		Admins = { [1] = true }, openToAll = function() return false end, AdminGroup = nil, RowNews = 60, MessageMax = 200, CommandGap = 0,
		Cine = { DropAfter = 8, TwinWindow = 3, LateWindow = 30, Grace = 5 }, Run = { Window = 3600 },
		cineSeconds = function(film) return if film and film.name == "drop" then 25.3 else 40 end,
		testTools = function() return false end, MaxCashMulti = 5, MaxBoostSeconds = 3600, MaxCountdownSeconds = 3600,
	}
	local films = { default = "chase", get = function(n) return if n == "chase" or n == "drop" then { name = n } else nil end }
	local shared = {
		Net = { on = function(name, fn) E["on_" .. name] = fn end, handle = function() end, fireAll = function(...) log("fireAll", ...) end, fire = function() end },
		ProgressConfig = { EventRsvp = { id = "8590722656526008980" } },
	}
	local aa = {
		Config = fakeConfig, State = { FolderName = "AdminAbuseState" }, CineFilms = films, DropConfig = { short = function(n) return tostring(n) end },
		EventConfig = { Film = { Name = "drop" }, Total = 300 }, SkyConfig = SC,
	}
	local scriptObj = {
		Name = "AdminAbuseService",
		Parent = {
			FindFirstChild = function(_, n) return nil end,
			Parent = {
				WaitForChild = function(_, n) assert(n == "Lib") return { WaitForChild = function(_, m) return { __lib = m } end } end,
				Lib = { Notices = { __lib = "Notices" } },
			},
		},
	}
	local RS = { WaitForChild = function(_, n)
		assert(n == "Shared")
		return { WaitForChild = function(_, m)
			if m == "AdminAbuse" then
				return { WaitForChild = function(_, x) return { __aa = x } end }
			end
			return { __shared = m }
		end }
	end }
	local coros = {}
	local env = H.env({
		script = scriptObj, Instance = fakeInstance,
		workspace = { GetServerTimeNow = function() return E.t end, FindFirstChild = function() return nil end },
		os = { time = function() return E.sent end, clock = function() return E.t end },
		task = {
			spawn = function(fn, ...) local c = coroutine.create(fn) table.insert(coros, c) coroutine.resume(c, ...) end,
			wait = function() coroutine.yield() end,
			delay = function(s, fn, ...) log("delay", s) end,
			defer = function(fn, ...) fn(...) end,
		},
		game = {
			GetService = function(_, n)
				if n == "Players" then
					return { GetPlayers = function() return {} end, PlayerAdded = signal(), PlayerRemoving = signal() }
				elseif n == "ReplicatedStorage" then
					return RS
				elseif n == "RunService" then
					return { IsStudio = function() return true end, Heartbeat = signal() }
				end
				return {}
			end,
			BindToClose = function() end, PlaceId = 0, GameId = 0,
		},
		utf8 = utf8,
	})
	env.warn = function(...) log("warn", ...) end
	env.require = function(tok)
		if tok.__lib then
			local m = libs[tok.__lib]
			assert(m ~= nil, "no fake Lib " .. tok.__lib)
			if tok.__lib == "AdminSky" then
				assert(withSky, "the pre file requires AdminSky")
			end
			return m
		elseif tok.__aa then
			assert(aa[tok.__aa] ~= nil, "no fake AA " .. tok.__aa)
			return aa[tok.__aa]
		elseif tok.__shared then
			assert(shared[tok.__shared] ~= nil, "no fake Shared " .. tok.__shared)
			return shared[tok.__shared]
		end
		error("require " .. tostring(tok))
	end
	local Service = H.run(path, env)
	Service:Init()
	Service:Start()
	E.svc = Service
	E.admin = { Name = "Admin", UserId = 1, SetAttribute = function() end, GetRankInGroup = function() return 0 end, DisplayName = "Admin" }
	E.cmd = function(...) Service.debug.command(E.admin, ...) end
	return E
end

do
	local E = loadAAS(H.ST .. "Server/Services/AdminAbuseService.lua", true)
	check("E the state attributes start empty: SkyId \"\", SkyFrom / SkyUntil / SkyGoal / SkyPress / SkyBy 0, SkyCut \"\"", E.folder.attrs.SkyId == "" and E.folder.attrs.SkyFrom == 0
		and E.folder.attrs.SkyUntil == 0 and E.folder.attrs.SkyCut == "" and E.folder.attrs.SkyGoal == 0 and E.folder.attrs.SkyPress == 0 and E.folder.attrs.SkyBy == 0)
	-- EventReady to both
	E.on_EventReady({ Name = "R" }, true)
	check("E EventReady goes to both events", table.find(E.log, "Event.ready R true") ~= nil and table.find(E.log, "Sky.ready R true") ~= nil)
	-- PLAY
	local n0 = #E.log
	E.cmd("sky", "play")
	local from = E.t + 25.8 + 8 -- (V5: the event cut 25.8)
	check("E PLAY: one Sky packet (row slot Sky), the event from press + 25.8 + 8 for 360 s (V5), cut \"event\", by the presser",
		E.log[n0 + 1] == "publish Sky P001" and E.row.Sky and E.row.Sky.Data.Cut == "event" and E.sky.cur and E.sky.cur.id == "P001"
		and table.find(E.log, ("Sky.start P001 %s %s event %s 1"):format(tostring(from), tostring(from + 360), tostring(E.t))) ~= nil, E.log[n0 + 2])
	-- heard twice (the loopback / another path): nothing more
	local n1 = #E.log
	E.dispatch(table.clone(E.row.Sky), false)
	E.dispatch(table.clone(E.row.Sky), true)
	check("E the same PLAY heard again (by message and from the row): nothing more", #E.log == n1)
	-- refusals while it is on
	local n2 = #E.log
	E.cmd("sky", "play")
	E.cmd("sky", "start")
	E.cmd("event", "play")
	E.cmd("event", "start")
	E.cmd("run", "start")
	E.cmd("cine", "play")
	local tells = {}
	for k = n2 + 1, #E.log do
		table.insert(tells, E.log[k])
	end
	check("E while the RING RUN is on: its PLAY / START, MONEY RUN's PLAY / START, RUN START and the CINEMATIC say EVENT ALREADY ON, nothing sent",
		#tells == 6 and (function()
			for _, l in tells do
				if l ~= "notice Admin eventOn" then
					return false
				end
			end
			return true
		end)(), table.concat(tells, " | "))
	-- STOP
	local stopStamp = E.stamp
	E.cmd("sky", "stop")
	check("E STOP: a SkyStop packet in the slot Sky, the event stopped", E.row.Sky.Action == "SkyStop" and E.sky.cur == nil and table.find(E.log, "Sky.stop P001") ~= nil)
	-- the PLAY read again from a row after the STOP (a server that saw neither): the STOP fences it
	local late = loadAAS(H.ST .. "Server/Services/AdminAbuseService.lua", true)
	late.t = E.t
	late.row.Sky = E.row.Sky -- (the row's slot holds the STOP now)
	local playP = table.clone(E.row.Sky)
	playP.Action, playP.Id, playP.Stamp, playP.Data = "Sky", "P001", stopStamp + 1000 - 1000, { Start = E.t, By = 1, Cut = "event" }
	late.dispatch(table.clone(E.row.Sky), true)
	late.dispatch(playP, true)
	check("E a server that hears the STOP first and the older PLAY after: no event", late.sky.cur == nil)
	-- a server opened after the press: the row's PLAY
	local opened = loadAAS(H.ST .. "Server/Services/AdminAbuseService.lua", true)
	opened.t = 7000
	local pk = opened.packet("Sky", { Start = 6990, By = 3, Cut = "event" })
	opened.row.Sky = pk
	opened.svc.debug.lateServer()
	check("E a server opened after the press: the event from the row, the same from / until as everywhere", opened.sky.cur and opened.sky.cur.id == pk.Id
		and table.find(opened.log, ("Sky.start %s %s %s event 6990 3"):format(pk.Id, tostring(6990 + 25.8 + 8), tostring(6990 + 25.8 + 8 + 360))) ~= nil)
	-- a PLAY whose time is over
	local past = loadAAS(H.ST .. "Server/Services/AdminAbuseService.lua", true)
	past.t = 9000
	past.dispatch(past.packet("Sky", { Start = 9000 - 400, By = 3, Cut = "event" }), true)
	check("E a PLAY whose time is over: ignored", past.sky.cur == nil)
	-- START's cut
	local st = loadAAS(H.ST .. "Server/Services/AdminAbuseService.lua", true)
	st.cmd("sky", "start")
	check("E START: cut \"run\", from = press + 9 + 8", st.sky.cur and table.find(st.log, ("Sky.start P001 %s %s run %s 1"):format(tostring(st.t + 17), tostring(st.t + 17 + 360), tostring(st.t))) ~= nil)
	-- the panel's refusals of RING RUN
	local rf = loadAAS(H.ST .. "Server/Services/AdminAbuseService.lua", true)
	rf.run.cur = { id = "R", untilT = rf.t + 100 }
	rf.cmd("sky", "play")
	check("E RING RUN refused while the CIA run is on: RUN ALREADY ON", rf.log[#rf.log] == "notice Admin runOn" and rf.sky.cur == nil)
	rf.run.cur = nil
	rf.event.cur = { id = "M", untilT = rf.t + 100 }
	rf.cmd("sky", "start")
	check("E RING RUN refused while the MONEY RUN is on: EVENT ALREADY ON", rf.log[#rf.log] == "notice Admin eventOn" and rf.sky.cur == nil)
	rf.event.cur = nil
	rf.dispatch(rf.packet("Cine", { Start = rf.t, By = 1 }), false)
	rf.run.cur = nil -- (the CINEMATIC's PLAY starts the CIA run too: off, so the film alone is up)
	rf.cmd("sky", "play")
	check("E RING RUN refused while a CineDirector film is up: FILM ALREADY ON", rf.log[#rf.log] == "notice Admin filmOn" and rf.sky.cur == nil)
	-- three-way: a newer Sky ends an older MONEY RUN / CIA run; an older Sky changes nothing
	local x = loadAAS(H.ST .. "Server/Services/AdminAbuseService.lua", true)
	x.dispatch(x.packet("Event", { Start = x.t, By = 1 }), false)
	check("E (a MONEY RUN on)", x.event.cur ~= nil)
	local older = x.packet("Sky", { Start = x.t, By = 1, Cut = "run" }, -5000)
	x.dispatch(older, true)
	check("E an OLDER Sky packet beside a MONEY RUN: refused, the MONEY RUN goes on", x.sky.cur == nil and x.event.cur ~= nil)
	x.dispatch(x.packet("Sky", { Start = x.t, By = 1, Cut = "run" }), false)
	check("E a NEWER Sky packet: the MONEY RUN ends, the RING RUN starts", x.sky.cur ~= nil and x.event.cur == nil)
	x.dispatch(x.packet("Event", { Start = x.t, By = 1 }, -1500), true) -- (newer than the old MONEY RUN, older than the RING RUN)
	check("E an OLDER MONEY RUN packet beside the RING RUN: refused, the RING RUN goes on", x.event.cur == nil and x.sky.cur ~= nil)
	x.dispatch(x.packet("Event", { Start = x.t, By = 1 }), false)
	check("E a NEWER MONEY RUN packet: the RING RUN ends, the MONEY RUN starts", x.event.cur ~= nil and x.sky.cur == nil)
	local y = loadAAS(H.ST .. "Server/Services/AdminAbuseService.lua", true)
	y.dispatch(y.packet("Run", { Start = y.t }), false)
	check("E (a CIA run on)", y.run.cur ~= nil)
	y.dispatch(y.packet("Sky", { Start = y.t, By = 1, Cut = "run" }, -5000), true)
	check("E an OLDER Sky packet beside the CIA run: refused", y.sky.cur == nil and y.run.cur ~= nil)
	y.dispatch(y.packet("Sky", { Start = y.t, By = 1, Cut = "run" }), false)
	check("E a NEWER Sky packet: the CIA run ends, the RING RUN starts", y.sky.cur ~= nil and y.run.cur == nil)
	y.dispatch(y.packet("Run", { Start = y.t }, -1500), true) -- (newer than the old run, older than the RING RUN)
	check("E an OLDER Run packet beside the RING RUN: refused", y.run.cur == nil and y.sky.cur ~= nil)
	y.dispatch(y.packet("Run", { Start = y.t }), false)
	check("E a NEWER Run packet: the RING RUN ends, the CIA run starts", y.run.cur ~= nil and y.sky.cur == nil)
	local z = loadAAS(H.ST .. "Server/Services/AdminAbuseService.lua", true)
	z.dispatch(z.packet("Sky", { Start = z.t, By = 1, Cut = "event" }), false)
	z.dispatch(z.packet("SkyStop", {}, -5000), true)
	check("E an OLDER SkyStop: the RING RUN goes on", z.sky.cur ~= nil)
	z.dispatch(z.packet("SkyStop", {}), false)
	check("E a newer SkyStop: it ends", z.sky.cur == nil)
	z.dispatch(z.packet("Sky", { Start = z.t, By = 1, Cut = "event" }, -3000), true)
	check("E a PLAY older than the STOP, read late: no event", z.sky.cur == nil)
	z.dispatch(z.packet("Sky", { Start = z.t, By = 1, Cut = "nonsense" }), false)
	check("E an unknown Cut word: the run cut", z.sky.cur and table.find(z.log, ("Sky.start %s %s %s run %s 1"):format(z.sky.cur.id, tostring(z.t + 17), tostring(z.t + 377), tostring(z.t))) ~= nil)

	-- THE OLDER EVENTS, BY A HAIR: the same scenarios on today's file and the staged one give the same calls
	local scenarios = {
		{ "event play", function(e) e.cmd("event", "play") end },
		{ "event start", function(e) e.cmd("event", "start") end },
		{ "event start + stop", function(e) e.cmd("event", "start") e.cmd("event", "stop") end },
		{ "event twice", function(e) e.cmd("event", "start") e.cmd("event", "start") end },
		{ "run start", function(e) e.cmd("run", "start") end },
		{ "run start + stop", function(e) e.cmd("run", "start") e.cmd("run", "stop") end },
		{ "event on, run start", function(e) e.cmd("event", "start") e.cmd("run", "start") end },
		{ "event on, cine play", function(e) e.cmd("event", "start") e.cmd("cine", "play") end },
		{ "run on, event play", function(e) e.cmd("run", "start") e.cmd("event", "play") end },
		{ "cine play", function(e) e.cmd("cine", "play") end },
		{ "older event beside run", function(e) e.dispatch(e.packet("Run", { Start = e.t }), false) e.dispatch(e.packet("Event", { Start = e.t }, -5000), true) end },
		{ "newer event beside run", function(e) e.dispatch(e.packet("Run", { Start = e.t }), false) e.dispatch(e.packet("Event", { Start = e.t }), false) end },
		{ "newer run beside event", function(e) e.dispatch(e.packet("Event", { Start = e.t }), false) e.dispatch(e.packet("Run", { Start = e.t }), false) end },
		{ "late server row", function(e) e.cmd("event", "start") e.cmd("run", "start") e.svc.debug.lateServer() end },
	}
	local same = 0
	for _, sc in scenarios do
		local a = loadAAS(H.PRE .. "Server/Services/AdminAbuseService.lua", true) -- (V5: today's pre = RING RUN's, with AdminSky)
		local b = loadAAS(H.ST .. "Server/Services/AdminAbuseService.lua", true)
		sc[2](a)
		sc[2](b)
		local la, lb = table.concat(a.log, "\n"), table.concat(b.log, "\n")
		-- (the staged file's EventReady handler also tells the RING RUN: not in these scenarios)
		if la == lb then
			same += 1
		else
			check("E the older events unchanged: " .. sc[1], false, "\nTODAY:\n" .. la .. "\nSTAGED:\n" .. lb)
		end
	end
	check(("E the MONEY RUN and the CIA run: the same calls as today's file in all %d scenarios"):format(#scenarios), same == #scenarios, same)
end

---------------------------------------------------------------------------------------------------------------------
-- F  THE FILES
---------------------------------------------------------------------------------------------------------------------
do
	-- V5 2026-11-28: job S's files in the V5 stage (every one changed by hunks marked "V5 2026-11-28"; their pre = today's src)
	local files = {
		"Server/Lib/AdminSky.lua", "Shared/AdminAbuse/SkyConfig.lua", "Server/Services/AdminAbuseService.lua", "Server/Services/SkydiveService.lua",
		"Shared/SkydiveConfig.lua", "Shared/Skydive.lua", "Shared/Config.lua", "Server/Services/MissionService.lua", "Shared/NetDefs.lua",
	}
	for _, rel in files do
		local okC, err = pcall(luau.compile, H.read(H.ST .. rel))
		check("F compiles: " .. rel, okC, err)
		check("F marked V5 2026-11-28: " .. rel, string.find(H.read(H.ST .. rel), "V5 2026-11-28", 1, true) ~= nil)
		check("F pre/src = the project's src: " .. rel, H.read(H.PRE .. rel) == H.read(H.SRC .. rel))
		local strictNow = string.sub(H.read(H.ST .. rel), 1, 9) == "--!strict"
		check("F --!strict kept: " .. rel, strictNow == (string.sub(H.read(H.PRE .. rel), 1, 9) == "--!strict"))
	end
	local cs = H.read(H.SRC .. "Server/Services/ChaseService.lua")
	check("F ChaseService (the project's, untouched): startChase refuses while SkyEvent; setMode's pick refused with eventChase", string.find(cs, 'if player:GetAttribute("SkyEvent") ~= nil then -- RING RUN', 1, true) ~= nil
		and string.find(cs, 'if mode ~= "None" and player:GetAttribute("SkyEvent") ~= nil then -- RING RUN', 1, true) ~= nil)
	local nd = H.read(H.ST .. "Shared/NetDefs.lua")
	local ndPre = H.read(H.PRE .. "Shared/NetDefs.lua")
	-- no new remote: the same names and rates (only comment lines added)
	local function defs(s)
		local out = {}
		for line in string.gmatch(s, "[^\n]+") do
			local t = string.match(line, "^%s*(.-)%s*$")
			if t ~= "" and string.sub(t, 1, 2) ~= "--" then
				table.insert(out, (string.gsub(t, "%s*%-%-.*$", "")))
			end
		end
		return table.concat(out, "\n")
	end
	check("F NetDefs: comments only (no new remote, no rate changed)", defs(nd) == defs(ndPre))
end

for _, n in notes do
	print("   " .. n)
end
for _, f in fails do
	print("FAIL  " .. f)
end
local secs = {}
for _, s in { "A", "B", "C", "D", "E", "F" } do
	table.insert(secs, s .. " " .. (tally[s] or 0))
end
print(("v5_s_a2sim (a2_sky_sim carried to V5): %d passed, %d failed   (%s)"):format(pass, fail, table.concat(secs, ", ")))
process.exit(if fail > 0 then 1 else 0)
