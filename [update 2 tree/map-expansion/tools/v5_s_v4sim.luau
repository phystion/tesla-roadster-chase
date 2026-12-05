--!nocheck
-- tools/v5_s_v4sim.luau (V5 2026-11-28, builder S): tools/v4_skydive_sim.luau CARRIED TO V5 (design section 10): the V5 stage, the
-- staged Config handed to SkydiveService, the autopilot tools/v5_s_pilot.luau; Need 20, the glider at any height (open at
-- 10,000 / 2,000 taken, Cooldown 0.35), MaxTime 1500 with the new slowest glide from the apex, no pad card (needGlider),
-- "buy" ignored, start.glider. Lines marked "V5" are the changed ones.
-- tools/v4_skydive_sim.luau (contract V4 section 6 S4 / S5, 2026-11-27; Lune 0.10.5): SKYDIVE 4 ON A FAKE WORLD, THE PROOF.
-- The staged modules as they are (fixes/stage_skydive4/src: Shared/SkydiveConfig, Shared/Skydive, Services/SkydiveService,
-- the skydive part of Services/MissionService), everything else faked: the players, their characters and cars, the other
-- services, the remotes, the clocks, the surfaces under a ray. From tools/v3_skydive_sim.luau (host: tools/v2_host.luau; the
-- autopilots: tools/v4_pilot.luau).
--   "C:/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe" run tools/v4_skydive_sim.luau [quick]
--   (prints every failed check, the notes and the counts; exit code 1 on any failure; "quick" = the four main flights only)
-- What it checks:
--   A  THE DATA: 45 rings in nine sections A .. I, each its own kind and colour; the need a majority; the sections' own
--      numbers (sizes, spacings, tilts 45 .. 80, movers 60 .. 100 studs / 4 .. 6 s, sky above the deck, ground under it);
--      no two rings' reach overlap (a mover along its whole path); every ground-stage ring over open sea and clear of the
--      road, the rock, the bend, the pier, the spur; every ring and every flight inside the dive area; the fall's numbers
--      (contract V4 2.3, within 15 %), the apex at 10,000, OpenMaxY, the Sky block; ringCF / crossed / boost by kind
--   B  the flight is frame-rate independent (30 / 60 / 120 steps a second)
--   C  THE RINGS: three autopilots through the real Skydive.step, judged 10 times a second by the server's own pure tests
--      (perfect; average = 0.35 s late at 70 % stick; sloppy = 0.6 s late at 50 % stick, misses its first ring), each on the
--      EASY line and the perfect one also on the HARD line: average >= need + 6, sloppy >= need, perfect hard >= n - 6; each
--      lands on the islet with the canopy opened under OpenMaxY; never one bad sample; every ring passed by some autopilot;
--      THE CHARACTER OF EACH SECTION in numbers (the slalom needs more than 60 % stick, the chain is passed hands-off from
--      its first ring, the gap is missed by a full dive and by a plain track and made with flare + track, the gates are
--      flown through sideways, a line of the fork cannot be left for the other, the movers are judged where they were, the
--      breakout curves round); the judge late by up to Rings.MoveLag still counts a mover; the nudged pilots; the extremes
--      held all the way down never struck; cheats caught
--   D  the service (SKYDIVE 3's checks carried over + SKYDIVE 4's): the intro, the timings, the dive's start (need in "start"),
--      the ground asked once under Sky.Band.top and not before, an "open" above OpenMaxY refused, a whole dive through the
--      real judge with the movers judged at the sample's server time, the islet landing, the car, every refusal and clean-up
--      path, the old way in
--   E  the skydive part of MissionService (skyReset + skydiveEvent; the client's own ring guess off: radius 0)
--   F  the radio (the project's RadioService, read-only, on fakes)
--   G  the marked lines in the services that change by hunks (read, not run); every staged file compiles
local process = require("@lune/process")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local H = require("./v2_host")
local P = require("./v5_s_pilot")
H.ST = H.WORK .. "fixes/stage_v5/src/"
H.PRE = H.WORK .. "fixes/stage_v5/pre/src/"
local K, S = H.shared(H.ST)
local CONFIG = require("./v5_s_config")(H, H.ST .. "Shared/Config.lua") -- V5 2026-11-28
local V3, CF = H.Vector3, H.CFrame
local QUICK = table.find(process.args, "quick") ~= nil

local pass, fail = 0, 0
local fails = {}
local tally: { [string]: number } = {}
local dives = 0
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
local function flat(v)
	return V3.new(v.X, 0, v.Z)
end
local rings = S.rings()
local N = #rings
local BULL = V3.new(K.Land.Islet.x, K.Land.Islet.top, K.Land.Islet.z)
local SERVER0 = 1764201600.25 -- a server clock of today's size (s): the movers' maths must hold at it
local SECTIONS = { "A", "B", "C", "D", "E", "F", "G", "H", "I" }
local function sectionOf(i)
	return rings[i].section
end
local function bySection(list)
	local c = {}
	for _, s in SECTIONS do
		c[s] = 0
	end
	for _, i in list do
		c[sectionOf(i)] += 1
	end
	return c
end
local function sectionText(c)
	local t = {}
	for _, s in SECTIONS do
		table.insert(t, s .. " " .. c[s])
	end
	return table.concat(t, " ")
end
local idx = {} -- section -> { ring indices }
for i, r in rings do
	idx[r.section] = idx[r.section] or {}
	table.insert(idx[r.section], i)
end

---------------------------------------------------------------------------------------------------------------------
-- A  THE DATA
---------------------------------------------------------------------------------------------------------------------
do
	local W = K.World
	check("A the skydive is on", K.Enabled == true)
	check("A 45 rings in nine sections A .. I", N == 45 and #SECTIONS == 9 and (function()
		for _, s in SECTIONS do
			if not idx[s] then
				return false
			end
		end
		return true
	end)(), N)
	-- V5 2026-11-28 (design R7): a plain 20 (was "a majority": 23), at most the course's 45
	check("A V5: the quest needs 20 (a plain number), at most the course's count", K.Mission.Need == 20 and K.Mission.Need <= N, K.Mission.Need)
	-- every section its own kind (the fork: easy + hard), every kind its own colour, clearly apart, none Neon-only
	local kindsOf = {}
	for i, r in rings do
		kindsOf[r.section] = kindsOf[r.section] or {}
		kindsOf[r.section][r.kind] = true
		check(("A ring %d: its kind has a colour"):format(i), K.Rings.Kinds[r.kind] ~= nil and typeof(K.Rings.Kinds[r.kind].color) == "Color3", r.kind)
	end
	local sole = { A = "big", B = "slalom", C = "chain", D = "gap", E = "gate", G = "mover", H = "breakout", I = "canopy" }
	for s, k in sole do
		local only = true
		for kk in kindsOf[s] do
			if kk ~= k then
				only = false
			end
		end
		check(("A section %s is all \"%s\""):format(s, k), only and kindsOf[s][k] == true)
	end
	check("A the fork holds the easy and the hard kinds only", kindsOf.F.easy == true and kindsOf.F.hard == true and (function()
		local n = 0
		for _ in kindsOf.F do
			n += 1
		end
		return n == 2
	end)())
	local names, nearest = {}, math.huge
	for a, ka in K.Rings.Kinds do
		table.insert(names, a)
		for b, kb in K.Rings.Kinds do
			if a < b then
				local ca, cb = ka.color, kb.color
				local dist = math.sqrt(((ca.R - cb.R) * 255) ^ 2 + ((ca.G - cb.G) * 255) ^ 2 + ((ca.B - cb.B) * 255) ^ 2)
				nearest = math.min(nearest, dist)
			end
		end
	end
	check("A ten kinds, their colours at least 60 apart (RGB)", #names == 10 and nearest >= 60, ("%d kinds, nearest %.0f"):format(#names, nearest))
	-- the play order is by height, both lines of the fork interleaved
	local ordered = true
	for i = 2, N do
		if rings[i].cf.Position.Y > rings[i - 1].cf.Position.Y + 1e-6 then
			ordered = false
		end
	end
	check("A Skydive.rings() is in play order (by height, the fork's two lines interleaved)", ordered)
	-- the interface's shape
	local shapeOk = true
	for i, r in rings do
		if r.index ~= i or typeof(r.cf) ~= "CFrame" or type(r.r) ~= "number" or type(r.kind) ~= "string" or (r.stage ~= "sky" and r.stage ~= "ground")
			or type(r.section) ~= "string" or (r.branch ~= nil and r.branch ~= "easy" and r.branch ~= "hard") or r.pos ~= r.cf.Position or r.radius ~= r.r then
			shapeOk = false
		end
		if r.move and (typeof(r.move.axis) ~= "Vector3" or math.abs(r.move.axis.Magnitude - 1) > 1e-6 or type(r.move.amp) ~= "number" or type(r.move.period) ~= "number"
			or type(r.move.phase) ~= "number") then
			shapeOk = false
		end
	end
	check("A every ring has the contract's shape { index, cf, r, kind, stage, section, branch?, move? } (+ pos / radius kept)", shapeOk)
	-- the stages: the sky stage's rings over the deck's band, the ground stage's under it; only H and I on the ground
	local stageOk = true
	for _, r in rings do
		local y = r.cf.Position.Y
		local sky = r.section ~= "H" and r.section ~= "I"
		if sky and (r.stage ~= "sky" or y - r.r <= K.Sky.Band.top + 60) then
			stageOk = false
		end
		if not sky and (r.stage ~= "ground" or y + r.r >= K.Sky.Band.bottom - 60) then
			stageOk = false
		end
	end
	check("A sections A .. G are the sky stage (over the band + 60), H and I the ground stage (under it - 60)", stageOk)
	local skyN = 0
	for _, r in rings do
		if r.stage == "sky" then
			skyN += 1
		end
	end
	check("A 36 sky-stage rings (drawn by the diver's client), 9 ground-stage rings (the map's)", skyN == 36 and N - skyN == 9, skyN)
	-- the sections' own numbers
	local function all(list, f)
		for _, i in list do
			if not f(rings[i], i) then
				return false
			end
		end
		return true
	end
	local function flatRing(r)
		return r.cf.LookVector.Y < -0.999
	end
	check("A A WARM-UP: 4 big flat rings (radius 45+), from 9,700 .. 9,800 down to 9,100", #idx.A == 4 and all(idx.A, function(r) return r.r >= 45 and flatRing(r) end)
		and rings[idx.A[1]].cf.Position.Y >= 9700 and rings[idx.A[1]].cf.Position.Y <= 9800 and math.abs(rings[idx.A[4]].cf.Position.Y - 9100) < 1)
	local swings = {}
	for k = 2, #idx.B do
		local a, b = rings[idx.B[k - 1]], rings[idx.B[k]]
		local fa = (a.cf.Position - K.Launch.Apex):Dot(V3.new(-S.courseDir().Z, 0, S.courseDir().X))
		local fb = (b.cf.Position - K.Launch.Apex):Dot(V3.new(-S.courseDir().Z, 0, S.courseDir().X))
		table.insert(swings, fb - fa)
	end
	local alt, wide = true, true
	for k, s in swings do
		if k > 1 and (s > 0) == (swings[k - 1] > 0) then
			alt = false
		end
		if math.abs(s) < 250 or math.abs(s) > 450 then
			wide = false
		end
	end
	local sw = {}
	for _, s in swings do
		table.insert(sw, ("%+.0f"):format(s))
	end
	check("A B SLALOM: 6 flat rings, radius 25 .. 35, swinging left and right in turn, 250 .. 450 across each time", #idx.B == 6 and alt and wide
		and all(idx.B, function(r) return r.r >= 25 and r.r <= 35 and flatRing(r) end), table.concat(sw, " "))
	note("slalom swings (across, + = right): " .. table.concat(sw, " "))
	local col, gaps = true, {}
	for k = 2, #idx.C do
		local a, b = rings[idx.C[k - 1]], rings[idx.C[k]]
		local dv = a.cf.Position.Y - b.cf.Position.Y
		table.insert(gaps, dv)
		if dv < 70 or dv > 90 or flat(b.cf.Position - a.cf.Position).Magnitude > 1e-3 then
			col = false
		end
	end
	check("A C CHAIN: 6 small flat rings (radius 18 .. 22) in one column, 70 .. 90 apart", #idx.C == 6 and col and all(idx.C, function(r) return r.r >= 18 and r.r <= 22 and flatRing(r) end))
	local d1, d2 = rings[idx.D[1]], rings[idx.D[2]]
	local gapAcross = flat(d2.cf.Position - d1.cf.Position).Magnitude
	check("A D THE LONG GAP: 2 rings, 600+ across, about 800 down", #idx.D == 2 and gapAcross >= 600 and math.abs((d1.cf.Position.Y - d2.cf.Position.Y) - 800) <= 100,
		("%.0f across, %.0f down"):format(gapAcross, d1.cf.Position.Y - d2.cf.Position.Y))
	local tiltOk, stair = true, true
	local tilts = {}
	for k, i in idx.E do
		local r = rings[i]
		local tilt = math.deg(math.acos(math.clamp(-r.cf.LookVector.Y, -1, 1)))
		table.insert(tilts, ("%.0f"):format(tilt))
		if tilt < 45 - 1e-6 or tilt > 80 + 1e-6 then
			tiltOk = false
		end
		if k > 1 then
			local a = rings[idx.E[k - 1]]
			local step = flat(r.cf.Position - a.cf.Position)
			-- each lower, each further the way its gate leans (sideways)
			if r.cf.Position.Y >= a.cf.Position.Y or step:Dot(flat(r.cf.LookVector).Unit) < 0.8 * step.Magnitude then
				stair = false
			end
		end
	end
	check("A E GATES: 5 rings leaning 45 .. 80 degrees off straight down, on a staircase that steps the way they lean", #idx.E == 5 and tiltOk and stair, table.concat(tilts, " "))
	note("gate tilts (degrees off straight down): " .. table.concat(tilts, " "))
	local easy, hard, shared = {}, {}, {}
	for _, i in idx.F do
		if rings[i].branch == "easy" then
			table.insert(easy, i)
		elseif rings[i].branch == "hard" then
			table.insert(hard, i)
		else
			table.insert(shared, i)
		end
	end
	check("A F THE FORK: one shared ring, then two lines of four (easy / hard)", #shared == 1 and #easy == 4 and #hard == 4 and shared[1] < easy[1] and shared[1] < hard[1])
	local minEasy, maxHard = math.huge, 0
	for _, i in easy do
		minEasy = math.min(minEasy, rings[i].r)
	end
	for _, i in hard do
		maxHard = math.max(maxHard, rings[i].r)
	end
	local function swingsOf(list, from)
		local out, prev = {}, rings[from].cf.Position
		for _, i in list do
			table.insert(out, flat(rings[i].cf.Position - prev).Magnitude)
			prev = rings[i].cf.Position
		end
		return out
	end
	local se, sh = swingsOf(easy, shared[1]), swingsOf(hard, shared[1])
	local function mean(t)
		local s = 0
		for _, x in t do
			s += x
		end
		return s / #t
	end
	check("A F: the easy line's rings are big and its steps gentle, the hard line's small and its swings wide", minEasy >= 2 * maxHard and mean(sh) > 1.5 * mean(se),
		("easy r >= %d, steps %.0f; hard r <= %d, swings %.0f"):format(minEasy, mean(se), maxHard, mean(sh)))
	note(("fork: easy steps %s; hard swings %s"):format(table.concat((function()
		local t = {}
		for _, x in se do
			table.insert(t, ("%.0f"):format(x))
		end
		return t
	end)(), " "), table.concat((function()
		local t = {}
		for _, x in sh do
			table.insert(t, ("%.0f"):format(x))
		end
		return t
	end)(), " ")))
	local moverOk, circles = true, 0
	for _, i in idx.G do
		local m = rings[i].move
		if not m or m.amp < 60 or m.amp > 100 or m.period < 4 or m.period > 6 or not flatRing(rings[i]) or math.abs(m.axis.Y) > 1e-6 then
			moverOk = false
		end
		if m and m.circle then
			circles += 1
		end
	end
	check("A G MOVERS: 4 flat rings that slide or circle level, 60 .. 100 studs, 4 .. 6 s (both kinds of move)", #idx.G == 4 and moverOk and circles >= 1 and circles <= 3)
	local onlyG = true
	for i, r in rings do
		if r.move and r.section ~= "G" then
			onlyG = false
		end
	end
	check("A no ring but the movers moves (never a ground-stage ring)", onlyG)
	local sizes = {}
	for _, i in idx.H do
		sizes[rings[i].r] = true
	end
	local nSizes = 0
	for _ in sizes do
		nSizes += 1
	end
	local h1, h6 = rings[idx.H[1]], rings[idx.H[#idx.H]]
	check("A H BREAKOUT: 6 rings of mixed sizes (4+ sizes) from 3,000 down to 700 .. 800", #idx.H == 6 and nSizes >= 4 and math.abs(h1.cf.Position.Y - 3000) < 1
		and h6.cf.Position.Y >= 700 and h6.cf.Position.Y <= 800)
	-- it curves toward the islet: the way between rings turns one way through 90+ degrees, and ends nearer the islet
	local turned = 0
	for k = 3, #idx.H do
		local a = flat(rings[idx.H[k - 1]].cf.Position - rings[idx.H[k - 2]].cf.Position).Unit
		local b = flat(rings[idx.H[k]].cf.Position - rings[idx.H[k - 1]].cf.Position).Unit
		turned += math.deg(S.signedAngle(a, b))
	end
	check("A H: it curves round (90+ degrees, one way) and ends nearer the islet than it starts", math.abs(turned) >= 90
		and S.bullDist(h6.cf.Position) < S.bullDist(h1.cf.Position), ("%.0f degrees, %.0f -> %.0f from the islet"):format(turned, S.bullDist(h1.cf.Position), S.bullDist(h6.cf.Position)))
	check("A I CANOPY: SKYDIVE 3's three upright rings round the islet (bearings 110 / 40 / 340, radius 260, heights 160 / 118 / 82)", #idx.I == 3 and (function()
		for k, i in idx.I do
			local row = K.Course.Sections[9].canopy[k]
			local r = rings[i]
			local b = math.rad(row.bearing)
			local at = K.Course.Islet + V3.new(row.r * math.sin(b), row.y, -row.r * math.cos(b))
			if (r.cf.Position - at).Magnitude > 1e-3 or math.abs(r.cf.LookVector.Y) > 1e-6 or r.kind ~= "canopy" then
				return false
			end
		end
		return true
	end)())
	-- no two rings' reach overlap (a mover along its whole path)
	local overlaps = {}
	local function centres(r)
		if not r.move then
			return { r.cf.Position }
		end
		local out = {}
		for k = 0, 47 do
			table.insert(out, S.ringCF(r, SERVER0 + r.move.period * k / 48).Position)
		end
		return out
	end
	local closest = math.huge
	for i = 1, N do
		local ci = centres(rings[i])
		for j = i + 1, N do
			local cj = centres(rings[j])
			local gap = math.huge
			for _, a in ci do
				for _, b in cj do
					gap = math.min(gap, (a - b).Magnitude)
				end
			end
			local need = S.ringReach(rings[i]) + S.ringReach(rings[j]) + (if rings[i].move then K.Rings.MoveSlack else 0) + (if rings[j].move then K.Rings.MoveSlack else 0)
			closest = math.min(closest, gap - need)
			if gap <= need then
				table.insert(overlaps, ("%d / %d (%.0f apart, reaches %.0f)"):format(i, j, gap, need))
			end
		end
	end
	check("A no two rings' reach overlap (a mover anywhere on its path)", #overlaps == 0, table.concat(overlaps, "; "))
	note(("the nearest two rings' reaches are %.0f studs apart"):format(closest))
	-- the ground stage over open sea, clear of the road, the rock, the bend, the pier, the spur; every ring in the area
	local bad = {}
	local rock = W.Rock
	for i, r in rings do
		local p = r.cf.Position
		local A = K.Area
		local inner = math.min(p.X - A.min.X, A.max.X - p.X, p.Z - A.min.Z, A.max.Z - p.Z, A.max.Y - p.Y)
		if inner < 600 then
			table.insert(bad, ("%d %.0f inside the area's wall"):format(i, inner))
		end
		if r.stage == "ground" then
			local dx, dz = p.X - W.Centre.X, p.Z - W.Centre.Z
			local _, dist = S.polar(p)
			if (dx / (rock.a + 120)) ^ 2 + (dz / (rock.b + 120)) ^ 2 < 1 then
				table.insert(bad, i .. " over the rock")
			end
			if dist < W.Turn.R + W.Turn.half + 120 and p.Y < 420 + 120 then
				table.insert(bad, i .. " near the road up")
			end
			local function box(b, name)
				if p.X > b.x0 - 120 and p.X < b.x1 + 120 and p.Z > b.z0 - 120 and p.Z < b.z1 + 120 and p.Y < b.y1 + 120 then
					table.insert(bad, i .. " near " .. name)
				end
			end
			box(W.Bend, "the bend")
			box(W.Pier, "the pier")
			box(W.Spur, "the spur")
			if S.bullDist(p) < K.Land.Islet.r + 40 and p.Y < 60 then
				table.insert(bad, i .. " low over the islet")
			end
			if p.Z < 2600 then
				table.insert(bad, i .. " over the coast")
			end
		end
	end
	check("A every ring 600+ inside the dive area; every ground-stage ring over open sea, 120+ clear of the road, the rock, the bend, the pier, the spur", #bad == 0, table.concat(bad, "; "))
	-- the numbers fixed by the contract
	local F = K.Fall
	local function near(v, want)
		return math.abs(v - want) <= 0.15 * want + 1e-9
	end
	check("A the fall (contract V4 2.3, each within 15 %, Track and Forward 140+): Down 110, DiveMul 1.6, FlareMul 0.5, Track 150, Forward 150, Back 60",
		near(F.Down, 110) and near(F.DiveMul, 1.6) and near(F.FlareMul, 0.5) and near(F.Track, 150) and near(F.Forward, 150) and near(F.Back, 60) and F.Track >= 140 and F.Forward >= 140)
	check("A the dive starts at y 10,000 over (2650, 3900)", K.Launch.Apex == V3.new(2650, 10000, 3900))
	-- V5 2026-11-28 (design D10): the glider at any height: no OpenMaxY / CutMinY, Cooldown 0.35, AutoOpenY 220, AutoOpenH 60
	check("A V5: the glider opens at any height (no OpenMaxY / CutMinY / OpenSlack), Cooldown 0.35, still by itself at 220, AutoOpenH 60",
		K.Canopy.OpenMaxY == nil and K.Canopy.CutMinY == nil and K.Judge.OpenSlack == nil and K.Canopy.Cooldown == 0.35 and K.Canopy.AutoOpenY == 220 and K.Canopy.AutoOpenH == 60)
	check("A the Sky block (contract V4 3)", K.Sky.DeckY == 3400 and K.Sky.Band.top == 3620 and K.Sky.Band.bottom == 3220 and K.Sky.Top == 10400 and K.Sky.DeckSize == 16000
		and K.Sky.DeckTile == 2000 and K.Sky.Clouds == 36 and K.Sky.CloudReach == 900)
	check("A Rings.DrawAhead 2,200, DrawMax 10, Slack / Boost / MoveSlack / MoveLag set", K.Rings.DrawAhead == 2200 and K.Rings.DrawMax == 10 and type(K.Rings.Slack) == "number"
		and type(K.Rings.Boost) == "table" and type(K.Rings.MoveSlack) == "number" and type(K.Rings.MoveLag) == "number")
	check("A the dive area reaches up to Sky.Top", K.Area.max.Y == K.Sky.Top and K.Area.min.Y < K.World.SeaY)
	-- the rules of a ring
	local g = rings[idx.G[1]]
	local cont = true
	for k = 0, 400 do
		local t1 = SERVER0 + k * 0.01
		local a, b = S.ringCF(g, t1).Position, S.ringCF(g, t1 + 0.01).Position
		if (a - b).Magnitude > 2 * math.pi * g.move.amp / g.move.period * 0.01 + 1e-3 then
			cont = false
		end
	end
	check("A Skydive.ringCF: a mover moves smoothly at its speed (at today's server clock), a still ring is its frame", cont and S.ringCF(rings[1], SERVER0) == rings[1].cf
		and S.ringCF(g, nil) == g.cf)
	local per = (S.ringCF(g, SERVER0 + 0.3).Position - S.ringCF(g, SERVER0 + 0.3 + g.move.period).Position).Magnitude
	check("A Skydive.ringCF repeats every period", per < 1e-3, per)
	check("A Skydive.ringReach: a ring's radius + Slack; with none, the template's", S.ringReach(rings[idx.C[1]]) == 20 + K.Rings.Slack and S.ringReach() == K.Rings.Radius + K.Rings.Slack)
	-- crossed with time: a mover counted where it was, not at rest
	local t0 = SERVER0 + 3.7
	local at = S.ringCF(g, t0).Position
	local hitAt = S.crossed(at + V3.new(0, 6, 0), at - V3.new(0, 6, 0), {}, t0 + 0.05, t0 - 0.05)
	local rest = g.cf.Position
	local hitRest = S.crossed(rest + V3.new(0, 6, 0), rest - V3.new(0, 6, 0), {}, t0 + 0.05, t0 - 0.05)
	local away = (at - rest).Magnitude
	check("A crossed with time: a mover is passed where it was at that moment, not at its rest place (it was " .. math.floor(away) .. " away)",
		table.find(hitAt, g.index) ~= nil and (away < S.ringReach(g) or table.find(hitRest, g.index) == nil))
	local was = S.ringCF(g, t0 - 0.25).Position
	local late = S.crossed(was + V3.new(0, 6, 0), was - V3.new(0, 6, 0), {}, t0 + 0.05, t0 - 0.05)
	check("A crossed with time: where the mover was 0.25 s before the sample (the client's moment) still counts (MoveLag)", table.find(late, g.index) ~= nil)
	local tooLate = S.ringCF(g, t0 - 1.2).Position
	local far = (tooLate - at).Magnitude
	check("A crossed with time: where it was 1.2 s before does not (when that is out of its reach)", far < S.ringReach(g) + 30
		or table.find(S.crossed(tooLate + V3.new(0, 6, 0), tooLate - V3.new(0, 6, 0), {}, t0 + 0.05, t0 - 0.05), g.index) == nil)
	-- the boost by kind, named or found by where the body is
	local d = S.newDive(rings[idx.C[2]].cf.Position - V3.new(0, 25, 0), V3.new(30, -110, 0), V3.new(1, 0, 0), false)
	check("A Skydive.passedRing finds the ring just crossed (the chain's: 25 under ring C2)", S.passedRing(d.p) == idx.C[2], S.passedRing(d.p))
	S.boost(d)
	check("A the chain's boost: no push across, a pull down", d.boost.Magnitude < 1e-6 and d.lift < 0, ("%.1f / %.1f"):format(d.boost.Magnitude, d.lift))
	local d2 = S.newDive(rings[idx.A[2]].cf.Position - V3.new(0, 30, 0), V3.new(30, -110, 0), V3.new(1, 0, 0), false)
	S.boost(d2)
	check("A a big ring's boost: the full push along the heading and the lift", math.abs(d2.boost.Magnitude - K.Rings.Boost.FallSpeed) < 1e-6 and d2.lift == K.Rings.Boost.FallLift)
	local d3 = S.newDive(V3.new(0, 5000, 0), V3.new(30, -110, 0), V3.new(1, 0, 0), false)
	S.boost(d3, rings[idx.B[1]])
	check("A a named ring's kind (the slalom's small push)", math.abs(d3.boost.Magnitude - K.Rings.Boost.FallSpeed * K.Rings.Kinds.slalom.boost) < 1e-6)
	local d4 = S.newDive(V3.new(2650, 5000, 3900), V3.new(0, -110, 0), V3.new(1, 0, 0), false)
	d4.p = V3.new(2650, 9000, 3900)
	-- V5 2026-11-28: canOpen at 9,000 and at 10,000 (was refused over 1,400); canCut at 100 (was refused under 400)
	check("A V5: canOpen at 9,000 and at 10,000 (any height)", S.canOpen(d4) == true and (function()
		d4.p = V3.new(2650, 10000, 3900)
		return S.canOpen(d4)
	end)())
	S.open(d4)
	d4.t += 0.4
	d4.p = V3.new(2650, 100, 3900)
	check("A V5: canCut at 100 studs (any height), 0.35 s after the open", S.canCut(d4) == true)
end

---------------------------------------------------------------------------------------------------------------------
-- B  FRAME-RATE INDEPENDENCE (SKYDIVE 2's step with SKYDIVE 4's numbers)
---------------------------------------------------------------------------------------------------------------------
do
	local function run(hz: number, T: number)
		local pos, vel, look = S.diveStart()
		local d = S.newDive(pos - V3.new(0, 8700, 0), vel, look, true)
		local Nn, E = V3.new(0, 0, -1), V3.new(1, 0, 0)
		local n = math.floor(T * hz + 0.5)
		for k = 0, n - 1 do
			local t = k / hz
			if math.abs(t - 6) < 1e-6 or math.abs(t - 15) < 1e-6 then
				S.boost(d, rings[1])
			end
			if math.abs(t - 12) < 1e-6 and S.canOpen(d) then
				S.open(d)
			elseif math.abs(t - 18) < 1e-6 and S.canCut(d) then
				S.cut(d)
			end
			local inp
			if t < 3 then
				inp = { move = Nn, look = Nn }
			elseif t < 6 then
				inp = { move = E, look = Nn }
			elseif t < 9 then
				inp = { move = -Nn, look = Nn }
			elseif t < 12 then
				inp = { move = (Nn + E).Unit, look = Nn }
			elseif t < 18 then
				inp = { turn = 0.7, drive = if t < 15 then 1 else -1 }
			else
				inp = { move = E, look = E }
			end
			S.step(d, inp, 1 / hz)
		end
		return d
	end
	local a, b, c = run(30, 24), run(60, 24), run(120, 24)
	local worst = math.max((a.p - b.p).Magnitude, (b.p - c.p).Magnitude, (a.p - c.p).Magnitude)
	check("B 30 / 60 / 120 Hz: the same path within a stud (dive, track, flare, boosts, open, turns, cut away)", worst < 1, worst)
end

---------------------------------------------------------------------------------------------------------------------
-- C  THE RINGS: THE AUTOPILOTS AND EACH SECTION'S CHARACTER
---------------------------------------------------------------------------------------------------------------------
-- one dive judged 10 times a second by the server's own pure tests: plausibleStep, crossed with the sample's server time,
-- the sink test; the boost on the judge's word (Skydive.boost with no ring: the client's call); opts.latency = the server's
-- sample is the client's body that many s ago and the word reaches the client that much later
local function fly(pilot, opts)
	opts = opts or {}
	local pos, vel, look = S.diveStart()
	local d = opts.d or S.newDive(pos, vel, look, true)
	local dt = 1 / (opts.hz or 60)
	local got, list = {}, {}
	local L = opts.latency or 0
	local trail = { { t = d.t, p = d.p } } -- (the client's body over time: the server sees it L s late)
	local function seenAt(t)
		for k = #trail, 1, -1 do
			if trail[k].t <= t + 1e-9 then
				return trail[k].p
			end
		end
		return trail[1].p
	end
	local prevJ, prevJT, nextJ = d.p, d.t, d.t + 0.1
	local samples = { { t = d.t, y = d.p.Y } }
	local run, worst, bad = 0, 0, {}
	local carry, carryAt, launch = flat(d.v).Magnitude, d.t, d.v.Magnitude
	local lastRing
	local res = { opens = 0, cuts = 0, path = { { d.p.X, d.p.Y, d.p.Z } }, crossing = {}, t0 = d.t, planeMiss = {} }
	local due = {} -- boosts on their way to the client
	local nextPath = d.t + 0.25
	local lastP = d.p
	while d.t - res.t0 < K.Judge.MaxTime do
		local inp, sw = pilot(d, got)
		if sw == "open" and S.canOpen(d) then
			S.open(d)
			res.opens += 1
			res.openY = res.openY or d.p.Y
		elseif sw == "cut" and S.canCut(d) then
			S.cut(d)
			res.cuts += 1
			carry, carryAt = S.cutCarry(), d.t
		end
		local was = d.phase
		S.step(d, inp, dt)
		if was == "fall" and d.phase == "canopy" then
			res.openY = res.openY or d.p.Y
			res.auto = true
		end
		table.insert(trail, { t = d.t, p = d.p })
		if #trail > 200 then
			table.remove(trail, 1)
		end
		-- (diagnostics) how near each ring's middle the body crossed its plane (the nearest crossing)
		for i, r in rings do
			local n = r.cf.LookVector
			local da, db = (lastP - r.cf.Position):Dot(n), (d.p - r.cf.Position):Dot(n)
			if (da <= 0 and db > 0) or (da >= 0 and db < 0) then
				local s = if da == db then 0 else da / (da - db)
				local hit = lastP + (d.p - lastP) * s
				local off = (hit - S.ringCF(r, SERVER0 + d.t - dt * (1 - s)).Position).Magnitude
				res.planeMiss[i] = math.min(res.planeMiss[i] or math.huge, off)
			end
		end
		lastP = d.p
		for k = #due, 1, -1 do
			if due[k] <= d.t + 1e-9 then
				table.remove(due, k)
				S.boost(d)
			end
		end
		if d.t >= nextPath then
			nextPath += 0.25
			table.insert(res.path, { d.p.X, d.p.Y, d.p.Z })
		end
		if d.t >= nextJ then
			nextJ += 0.1
			local jp = seenAt(d.t - L)
			local ok, why = S.plausibleStep(prevJ, jp, d.t - prevJT, d.t - res.t0, carry, launch, if lastRing then d.t - lastRing else nil, d.t - carryAt)
			if ok then
				for _, i in S.crossed(prevJ, jp, got, SERVER0 + d.t, SERVER0 + prevJT) do
					got[i] = true
					table.insert(list, i)
					lastRing = d.t
					res.crossing[i] = { t = d.t, p = jp, v = d.v }
					table.insert(due, d.t + L)
				end
			end
			table.insert(samples, { t = d.t, y = jp.Y })
			while #samples > 2 and d.t - samples[1].t > K.Judge.Window + 0.5 do
				table.remove(samples, 1)
			end
			if not ok or not S.sinking(samples, d.t, res.t0) then
				run += 1
				table.insert(bad, ("%s at t %.1f"):format(why or "hover", d.t))
			else
				run = 0
			end
			worst = math.max(worst, run)
			prevJ, prevJT = jp, d.t
			if not S.inArea(jp) then
				res.landed = "area"
				break
			end
		end
		if opts.stopAt and opts.stopAt(d, got) then
			res.landed = "stopped"
			break
		end
		local where = S.classify(d.p, nil)
		if where then
			res.landed = where
			break
		end
	end
	dives += 1
	table.sort(list)
	res.got, res.list, res.count, res.strikes, res.bad, res.t, res.pos, res.d = got, list, #list, worst, bad, d.t - res.t0, d.p, d
	table.insert(res.path, { d.p.X, d.p.Y, d.p.Z })
	return res
end

local function pilotOf(o)
	local p, skipped = P.make(K, S, { V3 = V3, CF = CF, server0 = SERVER0, lag = o.lag, stick = o.stick, line = o.line, missFirst = o.missFirst, force = o.force,
		only = o.only, margin = o.margin })
	return p, skipped
end
local NEED = K.Mission.Need
local PILOTS = {
	{ name = "perfect", key = "perfect_easy", lag = 0, stick = 1, line = "easy", want = nil },
	{ name = "perfect", key = "perfect_hard", lag = 0, stick = 1, line = "hard", want = N - 6 },
	{ name = "average", key = "average_easy", lag = 0.35, stick = 0.7, line = "easy", want = NEED + 6 },
	{ name = "sloppy", key = "sloppy_easy", lag = 0.6, stick = 0.5, line = "easy", missFirst = true, want = NEED },
}
local results = {}
local paths = {}
local everyPassed = {}
for _, o in PILOTS do
	local r = fly((pilotOf(o)))
	results[o.key] = r
	paths[o.key] = r.path
	for i in r.got do
		everyPassed[i] = true
	end
	local c = bySection(r.list)
	local want = o.want or NEED + 6
	check(("C the %s pilot (%s line): %d+ of %d"):format(o.name, o.line, want, N), r.count >= want, r.count)
	check(("C the %s pilot (%s line): lands on the islet"):format(o.name, o.line), r.landed == "islet", tostring(r.landed) .. (" %.0f from the bull's-eye"):format(S.bullDist(r.pos)))
	check(("C the %s pilot (%s line): the canopy opened under 1,400 (the autopilot's own rule; V5: any height is allowed)"):format(o.name, o.line), r.openY ~= nil and r.openY <= 1400, r.openY)
	check(("C the %s pilot (%s line): never one bad sample in the judge's eyes"):format(o.name, o.line), r.strikes == 0, table.concat(r.bad, "; "))
	local other = 0
	for _, i in r.list do
		if rings[i].branch and rings[i].branch ~= o.line then
			other += 1
		end
	end
	check(("C the %s pilot (%s line): no ring of the other line"):format(o.name, o.line), other == 0, other)
	if o.missFirst then
		check("C the sloppy pilot really missed its first ring", not r.got[1])
	end
	note(("%-8s %s line (%.2f s late, %d %% stick%s): %2d of %d  [%s]  %s %.0f from the bull's-eye, the canopy at %.0f, %.0f s"):format(o.name, o.line, o.lag, o.stick * 100,
		if o.missFirst then ", misses ring 1" else "", r.count, N, sectionText(c), tostring(r.landed), S.bullDist(r.pos), r.openY or -1, r.t))
	if QUICK then
		local m = {}
		for i, ring in rings do
			if not r.got[i] and (ring.branch == nil or ring.branch == o.line) then
				table.insert(m, ("%s%d:%s"):format(ring.section, i, if r.planeMiss[i] then ("%.0f"):format(r.planeMiss[i]) else "-"))
			end
		end
		note("           missed (ring: studs off its middle at its plane): " .. table.concat(m, " "))
	end
end
if QUICK then
	for _, n in notes do
		print("   " .. n)
	end
	for _, f in fails do
		print("FAIL  " .. f)
	end
	print(("v4_skydive_sim (quick): %d passed, %d failed"):format(pass, fail))
	process.exit(0)
end

-- every ring is passed by some autopilot (the hard line by the perfect one on it)
do
	local missing = {}
	for i = 1, N do
		if not everyPassed[i] then
			table.insert(missing, rings[i].section .. i)
		end
	end
	check("C every one of the 45 rings is passed by some autopilot", #missing == 0, table.concat(missing, " "))
	local need = NEED
	local best = results.perfect_easy.count
	check("C V5: the need is fair: 20 (no longer a majority), the sloppy pilot passes it, an ordinary player on the easy line with room (average >= need + 6)", need == 20
		and results.sloppy_easy.count >= need and results.average_easy.count >= need + 6 and best <= N - 4, ("need %d, average %d, the most one dive can pass %d"):format(need, results.average_easy.count, N - 4))
end

-- the slalom needs more than 60 % stick: the same pilot, never late, capped at 60 % (and at 70 / 80 / 90 / 100 for the record)
local slalomBy = {}
do
	for _, sk in { 0.6, 0.7, 0.8, 0.9, 1.0 } do
		local only = {}
		for _, i in idx.A do
			only[i] = true
		end
		for _, i in idx.B do
			only[i] = true
		end
		local r = fly((pilotOf({ lag = 0, stick = sk, only = only })), { stopAt = function(d) return d.p.Y < rings[idx.B[#idx.B]].cf.Position.Y - 60 end })
		local c = bySection(r.list)
		slalomBy[sk] = c.B
	end
	check("C B SLALOM needs more than 60 % stick: a pilot never late but held to 60 % misses some of its six", slalomBy[0.6] < 6, slalomBy[0.6])
	check("C B SLALOM: the full stick passes all six", slalomBy[1.0] == 6, slalomBy[1.0])
	note(("slalom rings passed by stick (never late): 60 %% %d, 70 %% %d, 80 %% %d, 90 %% %d, 100 %% %d of 6"):format(slalomBy[0.6], slalomBy[0.7], slalomBy[0.8],
		slalomBy[0.9], slalomBy[1.0]))
end

-- the chain is passed hands-off from its first ring: through ring C1's middle (a still body, or the perfect pilot's own state there)
do
	local c1 = rings[idx.C[1]]
	local last = rings[idx.C[#idx.C]]
	local hands = function() return nil, nil end
	local stopUnder = function(d) return d.p.Y < last.cf.Position.Y - 40 end
	local still = S.newDive(c1.cf.Position + V3.new(0, 40, 0), V3.new(0, -K.Fall.Down, 0), S.courseDir(), false)
	local r1 = fly(hands, { d = still, stopAt = stopUnder })
	local c = bySection(r1.list)
	check("C C CHAIN: hands off from its first ring, a still body falls through all six", c.C == 6, c.C)
	-- the perfect pilot's own state 40 over C1 (its speed across and its boost as it came), then hands off
	local at = fly((pilotOf({ lag = 0, stick = 1 })), { stopAt = function(d) return d.p.Y < c1.cf.Position.Y + 40 end })
	local r2 = fly(hands, { d = at.d, stopAt = stopUnder })
	local c2 = bySection(r2.list)
	check("C C CHAIN: hands off from where the perfect pilot came into it, all six", c2.C == 6, c2.C)
	-- and with a drift across of 20 studs/s of its own carried in (its steer, which dies over TauSteer: no car's coast mid-dive)
	local drift = S.newDive(c1.cf.Position + V3.new(0, 40, 0), V3.new(0, -K.Fall.Down, 0), S.courseDir(), false)
	drift.steer = V3.new(20, 0, 0)
	drift.v = V3.new(20, -K.Fall.Down, 0)
	local r3 = fly(hands, { d = drift, stopAt = stopUnder })
	note(("chain hands off: from still %d of 6, from the perfect pilot's own way in %d of 6, with 20 studs/s across carried in %d of 6"):format(c.C, c2.C,
		bySection(r3.list).C))
end

-- the gap: missed by a full dive and by a plain track, made by flare + track (from the perfect pilot's own state at D1)
do
	local d1, d2 = idx.D[1], idx.D[2]
	local at = fly((pilotOf({ lag = 0, stick = 1 })), { stopAt = function(d, got) return got[d1] == true end })
	check("C D: (the perfect pilot passed D1)", at.got[d1] == true)
	local function try(way)
		local only = { [d2] = true }
		local r = fly((pilotOf({ lag = 0, stick = 1, only = only, force = if way then { [d2] = way } else nil })), { d = table.clone(at.d),
			stopAt = function(d) return d.p.Y < rings[d2].cf.Position.Y - 60 end })
		return r.got[d2] == true, r.planeMiss[d2]
	end
	local okDive, offDive = try("dive")
	local okTrack, offTrack = try("track")
	local okFlare, offFlare = try("flare-track")
	check("C D THE LONG GAP: a full dive at it misses it", not okDive, offDive)
	check("C D THE LONG GAP: a plain track (no flare) falls short", not okTrack, offTrack)
	check("C D THE LONG GAP: flare and track together make it", okFlare, offFlare)
	note(("the gap from D1 (%.0f across, %.0f down): a full dive %s (%.0f off), a plain track %s (%.0f off), flare + track %s"):format(
		flat(rings[d2].cf.Position - rings[d1].cf.Position).Magnitude, rings[d1].cf.Position.Y - rings[d2].cf.Position.Y, if okDive then "MAKES IT" else "misses",
		offDive or -1, if okTrack then "MAKES IT" else "falls short", offTrack or -1, if okFlare then "makes it" else "MISSES"))
end

-- the gates are flown through sideways: at each pass the perfect pilot moves across, along the gate's lean, 30+ studs/s
do
	local r = results.perfect_easy
	local side, each = true, {}
	for _, i in idx.E do
		local cr = r.crossing[i]
		if cr then
			local n = flat(rings[i].cf.LookVector).Unit
			local across = flat(cr.v):Dot(n)
			table.insert(each, ("%.0f"):format(across))
			if across < 30 then
				side = false
			end
		else
			table.insert(each, "-")
			side = false
		end
	end
	check("C E GATES: every gate passed moving across along its lean (30+ studs/s sideways through it)", side, table.concat(each, " "))
	note("the gates: the perfect pilot's speed across along each gate's lean as it passes (studs/s): " .. table.concat(each, " "))
end

-- the fork: one ring of each pair (the same height, further apart than their reaches); no crossing between the lines before
-- their last pair (the perfect pilot told to go for the other line's next ring from each ring of a line)
do
	local easy, hard = {}, {}
	for _, i in idx.F do
		if rings[i].branch == "easy" then
			table.insert(easy, i)
		elseif rings[i].branch == "hard" then
			table.insert(hard, i)
		end
	end
	local pairs_ = true
	for k = 1, #easy do
		local a, b = rings[easy[k]], rings[hard[k]]
		if math.abs(a.cf.Position.Y - b.cf.Position.Y) > 1e-3 or flat(a.cf.Position - b.cf.Position).Magnitude <= S.ringReach(a) + S.ringReach(b) then
			pairs_ = false
		end
	end
	check("C F THE FORK: its lines are pairs at one height, apart more than their reaches: a dive passes one ring of each pair (n - 4 at most)", pairs_)
	local switched = {}
	for _, from in { { line = "easy", list = easy, other = hard }, { line = "hard", list = hard, other = easy } } do
		for k = 1, #from.list - 2 do
			local mine, theirs = from.list[k], from.other[k + 1]
			local at = fly((pilotOf({ lag = 0, stick = 1, line = from.line })), { stopAt = function(d, got) return got[mine] == true end })
			if at.got[mine] then
				local r = fly((pilotOf({ lag = 0, stick = 1, only = { [theirs] = true } })), { d = table.clone(at.d),
					stopAt = function(d) return d.p.Y < rings[theirs].cf.Position.Y - 60 end })
				if r.got[theirs] then
					table.insert(switched, ("%d -> %d"):format(mine, theirs))
				end
			end
		end
	end
	check("C F THE FORK: from a line's first and second rings the other line's next ring cannot be reached (perfect pilot, told to try)", #switched == 0, table.concat(switched, "; "))
	for key, r in results do
		local per = {}
		for _, i in r.list do
			if rings[i].branch then
				local y = math.floor(rings[i].cf.Position.Y + 0.5)
				per[y] = (per[y] or 0) + 1
			end
		end
		local ok = true
		for _, n in per do
			if n > 1 then
				ok = false
			end
		end
		check(("C F: the %s flight passed at most one ring of each pair"):format(key), ok)
	end
end

-- the movers judged where they were: the perfect pilot with the server's samples late by 0.15 and 0.25 s (and the word to
-- its client as late): still every mover
do
	for _, L in { 0.15, 0.25 } do
		local r = fly((pilotOf({ lag = 0, stick = 1 })), { latency = L })
		local c = bySection(r.list)
		check(("C G MOVERS: the judge %.2f s behind the client (latency) still counts all four movers"):format(L), c.G == 4, c.G)
		check(("C the perfect pilot with %.2f s of latency: never struck, %d+ of %d"):format(L, NEED + 6, N), r.strikes == 0 and r.count >= NEED + 6, r.count)
		note(("perfect pilot, the server %.2f s behind: %d of %d [%s], %s"):format(L, r.count, N, sectionText(c), tostring(r.landed)))
	end
end

-- the two human pilots again with their lag and stick nudged (9 runs each): never under their bar
do
	for _, o in { PILOTS[3], PILOTS[4] } do
		local worstN, landed, n, counts = 99, 0, 0, {}
		for _, lf in { 0.85, 1, 1.15 } do
			for _, sf in { 0.93, 1, 1.07 } do
				local r = fly((pilotOf({ lag = o.lag * lf, stick = o.stick * sf, missFirst = o.missFirst, line = "easy" })))
				n += 1
				worstN = math.min(worstN, r.count)
				table.insert(counts, r.count)
				if r.landed == "islet" then
					landed += 1
				end
			end
		end
		check(("C the %s pilot with its lag and stick nudged (9 runs): never under %d of %d"):format(o.name, o.want, N), worstN >= o.want, ("worst %d"):format(worstN))
		note(("%-8s pilot nudged (lag x0.85 .. 1.15, stick x0.93 .. 1.07): %s; worst %d of %d, %d / %d on the islet"):format(o.name, table.concat(counts, " "), worstN, N, landed, n))
	end
end

-- every extreme held all the way down: never struck
do
	local Nn, E = V3.new(0, 0, -1), V3.new(1, 0, 0)
	local dirs = { N = Nn, NE = (Nn + E).Unit, E = E, SE = (E - Nn).Unit, S = -Nn, SW = (-Nn - E).Unit, W = -E, NW = (Nn - E).Unit }
	local struck = {}
	for name, dir in dirs do
		for kind, pilot in {
			dive = function() return { move = dir, look = dir } end,
			track = function() return { move = dir, look = V3.new(-dir.Z, 0, dir.X) } end,
			flare = function() return { move = -dir, look = dir } end,
		} do
			local r = fly(pilot)
			if r.strikes > 0 then
				table.insert(struck, kind .. " " .. name .. ": " .. r.bad[1])
			end
		end
	end
	for name, pilot in {
		hands = function() return nil end,
		brakeCircle = function(d) return { turn = 1, drive = -1 }, if d.phase == "fall" then "open" else nil end,
		fastCircle = function(d) return { turn = -1, drive = 1 }, if d.phase == "fall" then "open" else nil end,
		switcher = function(d)
			local inp = if d.phase == "fall" then { move = S.rotate(Nn, d.t * 0.7), look = Nn } else { turn = 1, drive = 1 }
			return inp, if d.phase == "fall" then (if S.canOpen(d) and d.t > 1 then "open" else nil) else (if S.canCut(d) then "cut" else nil)
		end,
	} do
		local r = fly(pilot)
		if r.strikes > 0 then
			table.insert(struck, name .. ": " .. r.bad[1])
		end
		if name == "brakeCircle" then
			note(("hands off to the switch's ceiling, then the canopy opened at %.0f and circled on the brake: %.0f s (%s)"):format(r.openY or -1, r.t, tostring(r.landed)))
		end
	end
	check("C every extreme held all the way down (dive / track / flare 8 ways, hands off, circling, a switch whenever allowed): never struck", #struck == 0,
		table.concat(struck, "; "))
	-- the slowest honest dive: a full flare all the way to OpenMaxY (the view turned slowly round, so the flare's drift back
	-- goes round a circle and the body stays over the course), then the canopy on the brake, circling
	-- (V5 2026-11-28: SKYDIVE 4's slowest dive, the canopy opened at the old 1,400 ceiling, kept; then V5's own slowest: the
	-- glider opened at the apex and braked, circling, all the way down)
	local slow = fly(function(d)
		if d.phase == "fall" then
			local lk = S.rotate(Nn, d.t * 0.5)
			return { move = -lk, look = lk }, if S.canOpen(d) and d.p.Y <= 1400 then "open" else nil
		end
		return { turn = 0.3, drive = -1 }, nil
	end)
	check("C the slowest SKYDIVE 4 dive (a full flare, the canopy at 1,400 on the brake) fits Judge.MaxTime", slow.t < K.Judge.MaxTime - 20 and slow.landed ~= "time" and slow.strikes == 0,
		("%.0f s, %s"):format(slow.t, tostring(slow.landed)))
	note(("the slowest SKYDIVE 4 dive: %.0f s (Judge.MaxTime %d)"):format(slow.t, K.Judge.MaxTime))
	local glide = fly(function(d)
		if d.phase == "fall" then
			return { move = V3.zero, look = Nn }, if S.canOpen(d) then "open" else nil
		end
		return { turn = 0.3, drive = -1 }, nil
	end)
	check("C V5: the slowest honest glide (the glider open from the apex, braked and circling all the way) fits Judge.MaxTime 1500 (design: 1,434 s)",
		K.Judge.MaxTime == 1500 and glide.t < K.Judge.MaxTime and glide.t > 1300 and glide.landed ~= "time" and glide.landed ~= "area" and glide.strikes == 0 and (glide.openY or 0) > 9900,
		("%.0f s, %s, opened at %.0f, %d strikes"):format(glide.t, tostring(glide.landed), glide.openY or -1, glide.strikes))
	note(("V5: the slowest honest glide: %.0f s from the glider at %.0f (Judge.MaxTime %d)"):format(glide.t, glide.openY or -1, K.Judge.MaxTime))
	-- cheats, by the judge's own tests
	local p = V3.new(2650, 6000, 3900)
	local function step(to, dt, t, boostAge)
		return S.plausibleStep(p, to, dt, t, 30, 30, boostAge, t)
	end
	check("C a 600-stud jump in a tenth of a second is a teleport (inside the grace too)", select(2, step(p + V3.new(450, -400, 0), 0.1, 0.5)) == "teleport")
	check("C more than twice the track speed across is too fast", select(2, step(p + V3.new(40, -11, 0), 0.1, 20)) == "fast")
	check("C climbing is refused", select(2, step(p + V3.new(0, 3, 0), 0.1, 20)) == "rise")
	local hover = {}
	for k = 0, 20 do
		table.insert(hover, { t = 10 + k / 10, y = 2000 })
	end
	check("C hovering is caught by the sink test", S.sinking(hover, 12, 0) == false)
end

-- the flights for the picture (tools/v4_course_picture.py)
do
	local OUT = H.WORK .. "tools/v4_data/"
	if not fs.isDir(OUT) then
		fs.writeDir(OUT)
	end
	fs.writeFile(OUT .. "paths.json", serde.encode("json", paths, false))
end

---------------------------------------------------------------------------------------------------------------------
-- THE FAKE WORLD (D, F)  (tools/v3_skydive_sim.luau's)
---------------------------------------------------------------------------------------------------------------------
local T = { now = 1000 }
local queue = {}
local fakeOs = { clock = function() return T.now end, time = function() return math.floor(T.now) end }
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
	local o = { ClassName = class, Name = name or class, attrs = {}, Parent = nil, Destroying = signal(), Ended = signal(), destroyed = false }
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
	function o:FindFirstChildWhichIsA() return nil end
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
		self.Destroying:Fire()
		for _, x in self:GetDescendants() do
			x.destroyed = true
		end
		self.Parent = nil
	end
	function o:Stop() self.IsPlaying = false end
	function o:Play() self.IsPlaying = true end
	return o
end
local FakeEnum = {
	RaycastFilterType = { Exclude = "Exclude", Include = "Include" },
	Material = { Water = "Water", Sand = "Sand", Concrete = "Concrete" },
	RollOffMode = { InverseTapered = "InverseTapered" },
}
local FakeRaycastParams = { new = function() return { FilterDescendantsInstances = {}, FilterType = "Exclude", IgnoreWater = false, RespectCanCollide = false } end }
local function vestTemplate()
	local m = inst("Model", "LifeJacket")
	local parts = {}
	for i, sz in { V3.new(2.12, 2.10, 1.16), V3.new(2.16, 1.39, 1.24), V3.new(1.46, 1.31, 0.54) } do
		local p = inst("MeshPart", "Part" .. i)
		p.Size, p.CFrame, p.Anchored = sz, CF.new(0, 0, 0), true
		p.Parent = m
		table.insert(parts, p)
	end
	m.PrimaryPart = parts[1]
	local function setup(model)
		function model:ScaleTo(s) model.scaled = s end
		function model:PivotTo(cf)
			for _, p in model:GetDescendants() do
				if p.ClassName == "MeshPart" then
					p.CFrame = cf
				end
			end
		end
		function model:Clone()
			local c = inst("Model", model.Name)
			for _, p in model:GetDescendants() do
				local q = inst(p.ClassName, p.Name)
				q.Size, q.CFrame, q.Anchored = p.Size, p.CFrame, p.Anchored
				q.Parent = c
			end
			setup(c)
			return c
		end
	end
	setup(m)
	return m
end

---------------------------------------------------------------------------------------------------------------------
-- D  THE SERVICE (the staged SkydiveService on fakes: SKYDIVE 3's checks + SKYDIVE 4's)
---------------------------------------------------------------------------------------------------------------------
do
	local players = {}
	local Players = { PlayerRemoving = signal(), PlayerAdded = signal() }
	function Players:GetPlayers() return players end
	function Players:GetPlayerByUserId(id)
		for _, p in players do
			if p.UserId == id then
				return p
			end
		end
		return nil
	end
	local W = K.World
	local ws = inst("Workspace", "Workspace")
	ws.serverT = SERVER0 - 1000
	function ws:GetServerTimeNow() return self.serverT + T.now end
	function ws:FindFirstChild() return nil end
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
		if math.abs(origin.X - 2033) <= 30 and math.abs(origin.Z - 4690) <= 60 then
			try(W.Street, "Concrete", "Sidewalk")
		end
		if origin.X >= W.Pier.x0 and origin.X <= W.Pier.x1 and origin.Z >= W.Pier.z0 and origin.Z <= W.Pier.z1 then
			try(4, "Concrete", "Pier")
		end
		if not params.IgnoreWater then
			try(W.SeaY, "Water", "Terrain")
		end
		return best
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
	local function noticed(player, key): number
		local n = 0
		for _, m in notices do
			if m.player == player and m.key == key then
				n += 1
			end
		end
		return n
	end
	local profiles, cars, driving, missions, radio = {}, {}, {}, {}, {}
	local streamAsks = {} -- [player] = { { at, y } }: RequestStreamAroundAsync calls and the body's height then
	local DS = {}
	function DS:get(p) return profiles[p] end
	function DS:spendCash(p, n)
		if profiles[p].cash < n then
			return false
		end
		profiles[p].cash -= n
		return true
	end
	function DS:addSanitizer() end
	local function mkCar(p, pos, look)
		local ch = { Position = pos, CFrame = CF.lookAt(pos, pos + (look or V3.new(0, 0, 1))), AssemblyLinearVelocity = V3.new(0, 0, 0) }
		local car = inst("Model", "Roadster_" .. p.UserId)
		car.Parent = ws
		car.PrimaryPart = ch
		car.attrs.Owner = p.UserId
		car.attrs.Paint = "red"
		cars[p] = car
		return car
	end
	local VS = { spawned = {} }
	function VS:getCar(p) return cars[p] end
	function VS:despawn(p)
		local c = cars[p]
		if c then
			c.Parent = nil
			c.destroyed = true
			cars[p] = nil
		end
		driving[p] = nil
	end
	function VS:spawn(p, ground)
		self:despawn(p)
		local c = mkCar(p, ground.Position + V3.new(0, 2.2, 0), ground.LookVector)
		table.insert(VS.spawned, { player = p, at = ground, skydive = p.attrs.Skydive })
		return c
	end
	local CSv = {}
	function CSv:isDriving(p) return driving[p] == true and cars[p] ~= nil end
	function CSv:rideOf(p) return if driving[p] then cars[p] else nil end
	function CSv:unseat(p) driving[p] = nil end
	function CSv:seat(p, car) driving[p] = true; return true end
	function CSv:root(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
	function CSv:placeBeside() end
	local Chase = {}
	function Chase:isChased(p) return (p.attrs.Heat or 0) > 0 end
	function Chase:heatOf(p) return p.attrs.Heat or 0 end
	function Chase:setMode(p) p.attrs.Heat = 0 end
	local MS = { skydiveEvent = function(p, kind, data) table.insert(missions, { player = p, kind = kind, data = data }) end }
	local RSv = {}
	function RSv:carry(p) table.insert(radio, { "carry", p }) return true end
	function RSv:uncarry(p) table.insert(radio, { "uncarry", p }) end
	function RSv:handBack(p, car) table.insert(radio, { "handBack", p, car }) end
	local svcs = { DataService = DS, VehicleService = VS, CharacterService = CSv, ChaseService = Chase, MissionService = MS, RadioService = RSv }
	local scriptObj = {
		Name = "SkydiveService",
		Parent = {
			FindFirstChild = function(_, n) return if svcs[n] then { __svc = n } else nil end,
			Parent = { FindFirstChild = function(_, n) return if n == "Lib" then { FindFirstChild = function(_, m) return if m == "Notices" then { __lib = "Notices" } else nil end } else nil end },
		},
	}
	local RSto = inst("ReplicatedStorage", "ReplicatedStorage")
	local assets = inst("Folder", "RoadsterAssets")
	assets.Parent = RSto
	local skyProps = inst("Folder", "SkyProps")
	skyProps.Parent = assets
	local template = vestTemplate()
	template.Parent = skyProps
	function RSto:WaitForChild(n)
		if n == "Shared" then
			return { WaitForChild = function(_, m) return { __shared = m } end }
		end
		return self:FindFirstChild(n)
	end
	local hb = signal()
	local env = H.env({
		script = scriptObj, os = fakeOs, task = fakeTask, Enum = FakeEnum, RaycastParams = FakeRaycastParams, workspace = ws,
		Instance = { new = function(class) return inst(class) end },
		game = { GetService = function(_, n)
			if n == "Players" then
				return Players
			elseif n == "RunService" then
				return { Heartbeat = hb }
			elseif n == "ReplicatedStorage" then
				return RSto
			end
			return {}
		end },
	})
	local warns = {}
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
	local SD = H.run(H.ST .. "Server/Services/SkydiveService.lua", env)
	svcs.SkydiveService = SD
	SD:Init()
	SD:Start()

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
	local function mkPlayer(cash: number, chute: boolean, seen: boolean?)
		uid += 1
		local p = inst("Player", "P" .. uid)
		p.UserId = uid
		p.Parent = Players
		p.CharacterRemoving = signal()
		streamAsks[p] = {}
		function p:RequestStreamAroundAsync(at)
			local r = self.Character and self.Character:FindFirstChild("HumanoidRootPart")
			table.insert(streamAsks[self], { at = at, y = r and r.Position.Y or 0 })
		end
		newCharacter(p, JETT)
		-- (V5 2026-11-28: a parachute owned = CLASSIC owned and equipped: the migration's result on load)
		profiles[p] = { cash = cash, skydive = { chute = chute, dives = 0, best = 0, hint = false, seen = seen == true },
			owned = { Glider = if chute then { Classic = true } else {} }, equipped = { Glider = if chute then "Classic" else nil } }
		table.insert(players, p)
		Players.PlayerAdded:Fire(p)
		return p
	end
	local function rootOf(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
	local function tick(n: number?)
		for _ = 1, n or 1 do
			T.now += 0.1
			runDue()
			SD.tick(T.now)
		end
	end
	local function tickTo(t: number)
		while T.now < t - 1e-9 do
			tick(1)
		end
	end
	local function hasVest(p) return p.Character ~= nil and p.Character:FindFirstChild(K.Intro.Vest.Name) ~= nil end
	local ATTRS = { "Skydive", "SkyPaint", "SkyIntro", "SkyCar", "SkyRide", "SkyPad", "SkyArm", "SkyT0", "SkyOff" }
	local function nothingLeft(p, name: string)
		local left = {}
		for _, a in ATTRS do
			if p.attrs[a] ~= nil then
				table.insert(left, a)
			end
		end
		local r = rootOf(p)
		if r and r.Anchored then
			table.insert(left, "root anchored")
		end
		if p.ReplicationFocus ~= nil then
			table.insert(left, "focus")
		end
		if hasVest(p) then
			table.insert(left, "SkyVest")
		end
		if SD.debug(p) ~= nil then
			table.insert(left, "service state")
		end
		check(("D %s: nothing of the skydive is left"):format(name), #left == 0, table.concat(left, ", "))
	end
	local function kinds(p)
		local k = {}
		for _, m in missions do
			if m.player == p then
				k[m.kind] = (k[m.kind] or 0) + 1
			end
		end
		return k
	end
	local function lastMission(p, kind)
		for i = #missions, 1, -1 do
			if missions[i].player == p and missions[i].kind == kind then
				return missions[i].data
			end
		end
		return nil
	end

	-- a dive flown through the real judge: the root follows the rules (60 steps a second, the service 10 times a second on
	-- its own clock, whose server time is the pilot's); the server's "ring" is the boost (Skydive.boost with no ring: the
	-- client's call). pilotOpts = the v4 pilot's options, or a function (inp, sw)
	local function dive(p, pilotOpts, opts)
		opts = opts or {}
		local root = rootOf(p)
		local st = sent(p, "Skydive", "start")
		local s0 = st[#st]
		local d = opts.d or S.newDive(s0.pos, s0.vel, s0.look, true)
		local pilot = pilotOpts
		if type(pilotOpts) == "table" then
			pilot = P.make(K, S, { V3 = V3, CF = CF, server0 = ws:GetServerTimeNow() - d.t, lag = pilotOpts.lag, stick = pilotOpts.stick, line = pilotOpts.line,
				missFirst = pilotOpts.missFirst })
		end
		local got = {}
		local seenMsgs = #net.log
		local steps = 0
		local out = { rings = 0, opens = {} }
		while p.attrs.Skydive == "Fall" or p.attrs.Skydive == "Canopy" do
			local inp, sw = pilot(d, got)
			if sw == "open" and S.canOpen(d) then
				S.open(d)
				net.handlers.Skydive(p, "open")
				table.insert(out.opens, d.p.Y)
			end
			local was = d.phase
			S.step(d, inp, 1 / 60)
			if was == "fall" and d.phase == "canopy" and sw ~= "open" then
				net.handlers.Skydive(p, "open")
			end
			if opts.cheat then
				opts.cheat(d)
			end
			if opts.lateUntil and d.t < opts.lateUntil then
				root.Position = opts.lateAt
			else
				root.Position = d.p
			end
			root.AssemblyLinearVelocity = d.v
			steps += 1
			if steps % 6 == 0 then
				tick(1)
				for k = seenMsgs + 1, #net.log do
					local m = net.log[k]
					if m.player == p and m.name == "Skydive" and m.args[1] == "ring" then
						got[m.args[2].index] = true
						S.boost(d)
						out.rings += 1
					end
				end
				seenMsgs = #net.log
				if opts.each then
					opts.each(d)
				end
			end
			if opts.stopAt and opts.stopAt(d) then
				break
			end
			if steps > 60 * 700 then
				break
			end
		end
		out.d = d
		return out
	end

	---------------------------------------------------------------- the intro from JETT: the long cut, the take, the hold, the dive
	local a = mkPlayer(0, true)
	local carA = mkCar(a, JETT + V3.new(-12, -0.8, 0), V3.new(0, 0, 1))
	local ok, why = SD:intro(a, "talk")
	local it = sent(a, "Skydive", "intro")[1]
	check("D from a talk, on foot, the first time: the intro starts, cut \"full\", no skip", ok == true and it ~= nil and it.cut == "full" and it.skip == false and it.pad == nil, why)
	check("D the intro's payload: t0 = SkyIntro = the server time, the apex (now at y 10,000)", it ~= nil and it.t0 == a.attrs.SkyIntro and it.t0 == ws:GetServerTimeNow()
		and (it.apex - K.Launch.Apex).Magnitude < 1e-6 and it.apex.Y == 10000)
	check("D the long cut is shown once: profile.skydive.seen set", profiles[a].skydive.seen == true)
	check("D before the fade nothing is taken (the screen is not black yet)", cars[a] == carA and not rootOf(a).Anchored)
	local c0 = T.now
	tickTo(c0 + K.Intro.Fade + 0.05)
	check("D Intro.Fade s in: the car away, the body held where it stands (anchored), the focus still the body's", cars[a] == nil and rootOf(a).Anchored == true
		and (rootOf(a).Position - JETT).Magnitude < 1e-6 and a.ReplicationFocus == nil)
	check("D on foot: the radio is not carried (it was not playing to anyone in the seat)", #radio == 0)
	net.handlers.Skydive(a, "dive")
	net.handlers.Skydive(a, "skip")
	check("D a \"dive\" during the film and a \"skip\" of the long cut: both refused", SD.debug(a) and SD.debug(a).intro == true and a.attrs.Skydive == nil)
	net.handlers.Skydive(a, "open")
	net.handlers.Skydive(a, "cut")
	net.handlers.Skydive(a, "land")
	check("D the dive's own messages do nothing in an intro", SD.debug(a).intro == true)
	tickTo(c0 + K.Intro.Cuts.full - K.Intro.Early - 0.15)
	net.handlers.Skydive(a, "dive")
	check("D a \"dive\" just before Cuts - Early: still refused", a.attrs.Skydive == nil and a.attrs.SkyIntro ~= nil)
	tickTo(c0 + K.Intro.Cuts.full - K.Intro.Early + 0.05)
	net.handlers.Skydive(a, "ready")
	check("D \"ready\" at the hold: the focus moves to the ground far below (the film's hold only)", a.ReplicationFocus ~= nil and (a.ReplicationFocus.CFrame.Position - K.Stream.Focus).Magnitude < 1e-6)
	local spawnsBefore = #VS.spawned
	local asksBefore = #streamAsks[a]
	net.handlers.Skydive(a, "dive")
	local st = sent(a, "Skydive", "start")[1]
	local pos, vel, look = S.diveStart()
	check("D \"dive\" from Cuts - Early on: the dive starts (Skydive = Fall, SkyIntro gone, SkyPaint the car's)", a.attrs.Skydive == "Fall" and a.attrs.SkyIntro == nil
		and a.attrs.SkyPaint == "red")
	check("D the body at the apex + 3 (y 10,003), facing the course, EndSpeed flat; the root free; the focus the body's", (rootOf(a).Position - pos).Magnitude < 1e-6 and not rootOf(a).Anchored
		and (rootOf(a).AssemblyLinearVelocity - vel).Magnitude < 1e-6 and rootOf(a).CFrame.LookVector:Dot(look) > 0.999 and pos.Y == 10003 and a.ReplicationFocus == nil)
	check("D the \"start\" payload: intro = true, auto = true, the start's numbers, total 45 and need 20 (V5), the first dive's hint, glider Classic (V5)", st ~= nil and st.intro == true and st.auto == true
		and (st.pos - pos).Magnitude < 1e-6 and st.total == N and st.need == NEED and NEED == 20 and st.hint == true and st.glider == "Classic" and a.attrs.SkyGlider == "Classic")
	check("D the ground is NOT asked for at the start (the dive starts in the sky stage)", #streamAsks[a] == asksBefore and SD.debug(a).asked == false)
	check("D the lifejacket is on the real body (a SkyVest Model: massless, welded, no collisions)", hasVest(a) and (function()
		local v = a.Character:FindFirstChild("SkyVest")
		local okv = true
		for _, x in v:GetDescendants() do
			if x.ClassName == "MeshPart" and (x.Anchored ~= false or x.Massless ~= true or x.CanCollide ~= false or x.CanQuery ~= false or x.CanTouch ~= false) then
				okv = false
			end
		end
		local welds = 0
		for _, x in registry do
			if x.ClassName == "Weld" and not x.destroyed and x.Part0 == a.Character:FindFirstChild("UpperTorso") and x.Parent and x.Parent.Parent == v then
				welds += 1
			end
		end
		return okv and welds == 3
	end)())
	check("D the player's car is put on the islet NOW (while Skydive is set: the radio stays with the diver)", #VS.spawned == spawnsBefore + 1
		and (VS.spawned[#VS.spawned].at.Position - S.carGround("islet").Position).Magnitude < 1e-6 and VS.spawned[#VS.spawned].skydive == "Fall" and cars[a] ~= nil)
	check("D the quest heard the dive begin (bail)", kinds(a).bail == 1)
	check("D the profile counts the dive", profiles[a].skydive.dives == 1 and profiles[a].skydive.hint == true)
	-- V5 2026-11-28: an "open" up in the sky stage is TAKEN (any height), and a "cut" 0.35 s later too
	tick(1)
	net.handlers.Skydive(a, "open")
	check("D V5: an \"open\" from y 10,000: taken (Skydive = Canopy)", a.attrs.Skydive == "Canopy" and SD.debug(a).phase == "canopy")
	net.handlers.Skydive(a, "cut")
	check("D V5: a \"cut\" at once after it: refused (the 0.35 s debounce)", a.attrs.Skydive == "Canopy")
	tick(4)
	net.handlers.Skydive(a, "cut")
	check("D V5: a \"cut\" 0.4 s after the open: taken (back to Fall), noAuto not set up there", a.attrs.Skydive == "Fall" and SD.debug(a).phase == "fall" and SD.debug(a).noAuto == false)
	-- the whole dive: the perfect pilot through the real judge; the ground asked for once, as it comes under Sky.Band.top
	local askedAt = nil
	local res = dive(a, { lag = 0, stick = 1 }, { each = function(d)
		if askedAt == nil and #streamAsks[a] > asksBefore then
			askedAt = d.p.Y
		end
	end })
	local e = sent(a, "Skydive", "end")[1]
	check("D a whole dive through the real judge: never judged out, lands on the islet", e ~= nil and e.result == "islet", e and e.result)
	check("D the islet car was not taken for \"another system took the player\"", kinds(a).putback == nil)
	check(("D \"end\" adds need = %d and enough"):format(NEED), e ~= nil and e.need == NEED and e.enough == (e.rings >= NEED) and e.rings == res.rings, e and e.rings)
	check(("D the real judge counted the perfect pilot's rings (%d+, the movers at the samples' server times)"):format(N - 6), e ~= nil and e.rings >= N - 6, e and e.rings)
	local asks = streamAsks[a]
	local spots = {}
	for k = asksBefore + 1, #asks do
		spots[tostring(asks[k].at)] = (spots[tostring(asks[k].at)] or 0) + 1
	end
	local nSpots, once = 0, true
	for _, n in spots do
		nSpots += 1
		if n ~= 1 then
			once = false
		end
	end
	check("D the ground is asked for ONCE in the dive (both spots, one call each), as the diver first comes under Sky.Band.top", askedAt ~= nil and nSpots == 2 and once
		and askedAt <= K.Sky.Band.top and askedAt > K.Sky.Band.top - 60, ("at y %s, %d calls"):format(tostring(askedAt and math.floor(askedAt)), #asks - asksBefore))
	check("D the canopy opened under 1,400 (the autopilot's own rule; V5: any height allowed)", #res.opens >= 1 and res.opens[1] <= 1400)
	check("D after the landing: SkyCar = true, Skydive / SkyPaint gone, the focus the body's, the vest still on", a.attrs.SkyCar == true and a.attrs.Skydive == nil
		and a.attrs.SkyPaint == nil and a.ReplicationFocus == nil and hasVest(a))
	local land = lastMission(a, "land")
	check("D the quest heard the landing with enough and the car's place (its ping)", land ~= nil and land.enough == true and land.car ~= nil
		and (land.car - (S.carGround("islet").Position + V3.new(0, 2.2, 0))).Magnitude < 1e-6)
	check("D the car still waits on the islet (not placed again)", #VS.spawned == spawnsBefore + 1 and cars[a] ~= nil)
	tick(30)
	check("D on foot by the car: the wait goes on (SkyCar stays, nothing told yet)", a.attrs.SkyCar == true and kinds(a).car == nil)
	driving[a] = true
	tick(1)
	local carEv = lastMission(a, "car")
	check("D driving their own car: SkyCar cleared, the quest told (car, enough)", a.attrs.SkyCar == nil and carEv ~= nil and carEv.enough == true and carEv.why == "car")
	check("D ... the radio handed back by name into that car", radio[#radio][1] == "handBack" and radio[#radio][3] == cars[a])
	nothingLeft(a, "after an islet landing and getting into the car")
	check("D no warning from the service in all that", #warns == 0, warns[1])

	---------------------------------------------------------------- JETT again: the short cut, the skip, then a death mid-dive
	driving[a] = nil
	rootOf(a).Position = JETT
	ok = SD:intro(a, "talk")
	it = sent(a, "Skydive", "intro")[2]
	check("D from a talk, later: cut \"run\", skip allowed", ok == true and it.cut == "run" and it.skip == true)
	c0 = T.now
	net.handlers.Skydive(a, "skip")
	check("D a skip before SkipAfter: refused", SD.debug(a).skipped == false)
	tickTo(c0 + K.Intro.SkipAfter + 0.05)
	net.handlers.Skydive(a, "skip")
	check("D a skip after SkipAfter: accepted, the car taken at once, the hold's focus", SD.debug(a).skipped == true and cars[a] == nil and rootOf(a).Anchored
		and a.ReplicationFocus ~= nil)
	net.handlers.Skydive(a, "dive")
	check("D after an accepted skip the dive starts at once", a.attrs.Skydive == "Fall" and #sent(a, "Skydive", "start") == 2)
	dive(a, { lag = 0, stick = 1 }, { stopAt = function(d) return d.t >= 6 end })
	rootOf(a).Parent.FindFirstChildOfClass(rootOf(a).Parent, "Humanoid").Health = 0
	tick(1)
	check("D a death mid-dive: dropped by the next pass (the quest told putback)", kinds(a).putback == 1)
	a.CharacterRemoving:Fire()
	newCharacter(a, V3.new(0, 10, 0))
	nothingLeft(a, "a death mid-dive")

	---------------------------------------------------------------- pad 1: bounce, the radio carried, the hold running out by itself
	local b = mkPlayer(0, true, true)
	local pad1, pad2 = K.Launch.Pads[1], K.Launch.Pads[2]
	local function onPad(p, pad)
		local car = mkCar(p, pad.pos + V3.new(2, 2.2, -1), V3.new(0, 0, 1))
		driving[p] = true
		rootOf(p).Position = car.PrimaryPart.Position + V3.new(-1.3, 0.5, 0)
		return car
	end
	onPad(b, pad1)
	tick(12)
	it = sent(b, "Skydive", "intro")[1]
	check("D a car stopped a second on pad 1: the intro, cut \"bounce\", pad 1, skip allowed", it ~= nil and it.cut == "bounce" and it.pad == 1 and it.skip == true)
	check("D ... the pad's arming ring is gone (SkyPad / SkyArm)", b.attrs.SkyPad == nil and b.attrs.SkyArm == nil)
	local nRadio = #radio
	tick(4)
	check("D the take on the pad: the radio carried (seated), out of the seat, the car away, held", #radio == nRadio + 1 and radio[#radio][1] == "carry" and driving[b] == nil
		and cars[b] == nil and rootOf(b).Anchored)
	local cb = SD.debug(b)
	tickTo(T.now + K.Intro.Cuts.bounce + K.Intro.HoldMax + 0.5)
	check("D nobody pressed SKY DIVE: the dive starts by itself HoldMax s after the hold", b.attrs.Skydive == "Fall" and #sent(b, "Skydive", "start") == 1 and cb.intro == true)
	-- hands off from 10,000: the canopy opens itself at AutoOpenY, the dive ends off the islet: the put-back
	dive(b, function() return nil end)
	local eb = sent(b, "Skydive", "end")[1]
	check("D hands off from 10,000: put back (the sea, the area or the pier road), never judged out", eb ~= nil and (eb.result == "sea" or eb.result == "area" or eb.result == "ground"),
		eb and eb.result)
	check("D the put-back's fade first, the vest still on under it", #sent(b, "Mission", "fall") == 1 and b.attrs.Skydive == "Back")
	tick(5)
	check("D the put-back: the car at the runway's head, the player in it, the radio handed back", driving[b] == true
		and (cars[b].PrimaryPart.Position - (S.carGround("runway").Position + V3.new(0, 2.2, 0))).Magnitude < 1e-6 and radio[#radio][1] == "handBack")
	nothingLeft(b, "a put-back")
	-- the client late with the server's move: its body still at JETT's for 0.6 s after the start, then at the apex
	local late = mkPlayer(0, true, true)
	SD:intro(late, "talk")
	tick(6)
	net.handlers.Skydive(late, "skip")
	net.handlers.Skydive(late, "dive")
	local apexAt = rootOf(late).Position
	rootOf(late).Position = JETT
	tick(6)
	check("D the body still at JETT's 0.6 s after the start (the client catching up): not judged, no strike", late.attrs.Skydive == "Fall" and SD.debug(late).strikes == 0)
	rootOf(late).Position = apexAt
	dive(late, { lag = 0, stick = 1 })
	check("D ... then the dive is judged as any: on the islet", sent(late, "Skydive", "end")[1] ~= nil and sent(late, "Skydive", "end")[1].result == "islet",
		sent(late, "Skydive", "end")[1] and sent(late, "Skydive", "end")[1].result)
	local stuck = mkPlayer(0, true, true)
	SD:intro(stuck, "talk")
	tick(6)
	net.handlers.Skydive(stuck, "skip")
	net.handlers.Skydive(stuck, "dive")
	rootOf(stuck).Position = JETT
	tick(40)
	check("D a client that never gets there (still at JETT's 4 s on): judged from SETTLE_T on: put back", stuck.attrs.Skydive == "Back" or stuck.attrs.Skydive == nil,
		stuck.attrs.Skydive)
	tick(6)
	nothingLeft(stuck, "a client that never reached the apex")
	---------------------------------------------------------------- pad 2: jets
	local c = mkPlayer(0, true, true)
	onPad(c, pad2)
	tick(12)
	it = sent(c, "Skydive", "intro")[1]
	check("D a car stopped on pad 2 (the islet): cut \"jets\", pad 2", it ~= nil and it.cut == "jets" and it.pad == 2)
	tick(1)
	net.handlers.Skydive(c, "dive")
	check("D the jets cut: no dive before its Cuts - Early either", c.attrs.Skydive == nil)

	---------------------------------------------------------------- calling the intro off: race, a death before / after the take, a leave
	tick(3)
	check("D (the take happened on pad 2)", SD.debug(c).taken == true and cars[c] == nil)
	c.attrs.RaceState = "Lobby"
	tick(1)
	check("D a race taking the player mid-intro: \"introEnd\" (taken); no car put down by the skydive (the race places the player)", #sent(c, "Skydive", "introEnd") == 1
		and sent(c, "Skydive", "introEnd")[1].why == "taken" and cars[c] == nil)
	c.attrs.RaceState = nil
	nothingLeft(c, "an intro called off by a race")
	local dd = mkPlayer(0, true, true)
	SD:intro(dd, "talk")
	dd.CharacterRemoving:Fire()
	check("D a reset during the fade (before the take): introEnd (gone), no car put back", sent(dd, "Skydive", "introEnd")[1] ~= nil and sent(dd, "Skydive", "introEnd")[1].why == "gone")
	newCharacter(dd, JETT)
	tick(5)
	nothingLeft(dd, "a reset before the take")
	SD:intro(dd, "talk")
	tick(6)
	check("D (the take happened)", SD.debug(dd).taken == true and rootOf(dd).Anchored)
	local heldRoot = rootOf(dd)
	dd.Character:FindFirstChildOfClass("Humanoid").Health = 0
	tick(1)
	check("D a death after the take: introEnd, the old root unanchored", #sent(dd, "Skydive", "introEnd") == 2 and heldRoot.Anchored == false)
	dd.CharacterRemoving:Fire()
	newCharacter(dd, JETT)
	nothingLeft(dd, "a death after the take")
	local lv = mkPlayer(0, true, true)
	SD:intro(lv, "talk")
	tick(5)
	local lvRoot = rootOf(lv)
	Players.PlayerRemoving:Fire(lv)
	table.remove(players, table.find(players, lv))
	lv.Parent = nil
	tick(3)
	check("D leaving mid-intro: no state left, the root not held", SD.debug(lv) == nil and lvRoot.Anchored == false)

	---------------------------------------------------------------- the refusals (from a talk), each with its notice; nothing set
	local baseline = SD.debugCount()
	local function refuse(name: string, key: string, set: (any) -> (), already: number?)
		local p = mkPlayer(0, true, true)
		set(p)
		local before = p.attrs.SkyIntro
		local okR, whyR = SD:intro(p, "talk")
		check(("D an intro %s: refused (%s), the notice \"%s\", nothing set"):format(name, tostring(whyR), key), okR == false and noticed(p, key) == 1
			and p.attrs.SkyIntro == before and #sent(p, "Skydive", "intro") == (already or 0))
		p.attrs.Heat, p.attrs.RaceState, p.attrs.TutorialActive, p.attrs.Cuffed = nil, nil, nil, nil
	end
	refuse("in a chase", "chase", function(p) p.attrs.Heat = 2 end)
	refuse("in a race", "racing", function(p) p.attrs.RaceState = "Lobby" end)
	refuse("in the tutorial", "tutorial", function(p) p.attrs.TutorialActive = true end)
	refuse("cuffed", "arrest", function(p) p.attrs.Cuffed = true end)
	refuse("with a passenger in the car", "busy", function(p)
		local car = mkCar(p, JETT + V3.new(-8, 0, 0))
		local seat = inst("Seat", "PassengerSeat")
		seat.Occupant = {}
		seat.Parent = car
	end)
	refuse("in a second intro", "busy", function(p) SD:intro(p, "talk") end, 1)
	local np = mkPlayer(90000, false)
	local okN, whyN = SD:intro(np, "talk")
	check("D an intro without a glider: refused (chute), the notice needGlider (V5), nothing set", okN == false and whyN == "chute" and np.attrs.SkyIntro == nil
		and noticed(np, "needGlider") == 1)
	local qp = mkPlayer(0, true, true)
	qp.attrs.MissionId = "chiprun"
	onPad(qp, pad1)
	tick(12)
	check("D on a pad in another quest: no intro, the notice \"quest\" once", #sent(qp, "Skydive", "intro") == 0 and noticed(qp, "quest") == 1)
	-- V5 2026-11-28 (design G5): no card on the pad: the notice "needGlider" once per stop, no "offer", and "buy" does nothing
	local fp = mkPlayer(10000, false)
	onPad(fp, pad1)
	tick(12)
	check("D V5: on a pad without a glider: the notice needGlider once, no \"offer\", no intro", noticed(fp, "needGlider") == 1 and #sent(fp, "Skydive", "offer") == 0
		and #sent(fp, "Skydive", "intro") == 0)
	tick(12)
	check("D V5: ... still standing there: no second notice (once per stop)", noticed(fp, "needGlider") == 1)
	profiles[fp].cash = 30000
	net.handlers.Skydive(fp, "buy")
	check("D V5: \"buy\" is ignored (no cash taken, no glider, no intro)", profiles[fp].cash == 30000 and next(profiles[fp].owned.Glider) == nil
		and #sent(fp, "Skydive", "intro") == 0)
	note(("refusals: the service's state count %d before, %d after"):format(baseline, SD.debugCount()))

	---------------------------------------------------------------- the switch under the ceiling; a short landing, the wait running out
	local w = mkPlayer(0, true, true)
	SD:intro(w, "talk")
	tick(6)
	net.handlers.Skydive(w, "skip")
	net.handlers.Skydive(w, "dive")
	-- straight down for the islet, no ring sought; "open" tried at 2,000 (refused) and at 1,300 (taken)
	local tried = {}
	local toIslet = function(d)
		if d.phase == "fall" then
			if d.p.Y < 2000 and not tried[2000] then
				tried[2000] = true
				net.handlers.Skydive(w, "open")
				tried.at2000 = w.attrs.Skydive
			end
			local to = flat(BULL - d.p)
			local m = if to.Magnitude > 1 then to.Unit * math.clamp(to.Magnitude / 300, 0, 1) else V3.new(0, 0, 0)
			if d.p.Y < 1300 and S.canOpen(d) then
				return { move = m, look = V3.new(-m.Z, 0, m.X) }, "open"
			end
			return { move = m, look = if m.Magnitude > 0 then V3.new(-m.Z, 0, m.X) else d.heading }, nil
		end
		local to = flat(BULL - d.p)
		local h = S.heightOver(d.p)
		if h > to.Magnitude * 0.13 + 6 then
			return { turn = 1, drive = -1 }, nil
		end
		return { turn = math.clamp(S.signedAngle(d.heading, to.Unit) * 2.5, -1, 1), drive = if h < 7 then -1 else 0 }, nil
	end
	dive(w, toIslet)
	check("D V5: an \"open\" at y 2,000 (the old OpenMaxY is gone): taken", tried.at2000 == "Canopy")
	local ew = sent(w, "Skydive", "end")[1]
	check("D a dive that skips the rings and lands on the islet: enough = false", ew ~= nil and ew.result == "islet" and ew.enough == false and ew.rings < NEED,
		ew and (ew.result .. " " .. tostring(ew.rings)))
	check("D ... SkyCar is set all the same (back in the car to drive on)", w.attrs.SkyCar == true)
	local okBusy = SD:intro(w, "talk")
	check("D a new intro while the car is owed: refused (busy)", okBusy == false)
	tickTo(T.now + K.Intro.CarWait + 0.2)
	local cw = lastMission(w, "car")
	check("D not in the car after Intro.CarWait s: SkyCar cleared, the vest off, the quest told (wait, not enough)", w.attrs.SkyCar == nil and cw ~= nil and cw.why == "wait"
		and cw.enough == false)
	nothingLeft(w, "the wait running out")
	local lw = mkPlayer(0, true, true)
	SD:intro(lw, "talk")
	tick(6)
	net.handlers.Skydive(lw, "skip")
	net.handlers.Skydive(lw, "dive")
	dive(lw, { lag = 0.35, stick = 0.7 })
	local ea = sent(lw, "Skydive", "end")[1]
	check(("D the average pilot through the real judge: the islet, %d+ rings"):format(NEED + 6), lw.attrs.SkyCar == true and ea ~= nil and ea.rings >= NEED + 6, ea and (ea.result .. " " .. tostring(ea.rings)))
	note(("the average pilot through the real service: %s with %s rings"):format(ea and ea.result or "?", ea and tostring(ea.rings) or "?"))
	lw.CharacterRemoving:Fire()
	local cl = lastMission(lw, "car")
	check("D a reset while the car is owed: SkyCar cleared, the quest told (gone, with its enough)", lw.attrs.SkyCar == nil and cl ~= nil and cl.why == "gone"
		and cl.enough == (ea.rings >= NEED))
	newCharacter(lw, V3.new(0, 10, 0))
	nothingLeft(lw, "a reset while the car is owed")
	local pb = mkPlayer(0, true, true)
	SD:intro(pb, "talk")
	tick(6)
	net.handlers.Skydive(pb, "skip")
	net.handlers.Skydive(pb, "dive")
	dive(pb, function(d) return { move = V3.new(0, 0, -1), look = V3.new(0, 0, -1) } end)
	check("D (dived north into the sea or out of the area: the put-back's fade under way)", pb.attrs.Skydive == "Back")
	local okPb = SD:intro(pb, "talk")
	check("D a new intro during the put-back: refused (busy)", okPb == false)
	tick(5)
	nothingLeft(pb, "a put-back from an intro dive")

	---------------------------------------------------------------- another system takes the player mid-dive: a race
	local rc = mkPlayer(0, true, true)
	SD:intro(rc, "talk")
	tick(6)
	net.handlers.Skydive(rc, "skip")
	net.handlers.Skydive(rc, "dive")
	dive(rc, { lag = 0, stick = 1 }, { stopAt = function(d) return d.t >= 4 end })
	rc.attrs.RaceState = "Lobby"
	tick(1)
	rc.attrs.RaceState = nil
	nothingLeft(rc, "a race taking the player mid-dive")

	---------------------------------------------------------------- the old way in, kept (low: the ground asked at once)
	local o = mkPlayer(0, true, true)
	local oc = mkCar(o, V3.new(2000, 430, 5300), V3.new(0, 0, 1))
	driving[o] = true
	check("D the old bail-out: refused on the runway (not in the zone)", select(2, SD:canBail(o, oc)) == "zone")
	oc.PrimaryPart.Position = V3.new(2000, 440, 5450)
	oc.PrimaryPart.AssemblyLinearVelocity = V3.new(0, 5, 120)
	local oAsks = #streamAsks[o]
	check("D the old bail-out: taken in the air in the jump zone, the vest on", SD:canBail(o, oc) == true and SD:bail(o, oc) == true and o.attrs.Skydive == "Fall"
		and cars[o] == nil and hasVest(o))
	check("D ... its start is not an automatic one, nor an intro's; it carries need too", sent(o, "Skydive", "start")[1].auto == false and sent(o, "Skydive", "start")[1].intro == nil
		and sent(o, "Skydive", "start")[1].need == NEED)
	check("D ... it is low: the ground asked for at once (both spots), and never again", #streamAsks[o] == oAsks + 2 and SD.debug(o).asked == true and (function()
		tick(3)
		return #streamAsks[o] == oAsks + 2
	end)())
	local okO = SD:intro(o, "talk")
	check("D an intro mid-dive: refused (busy)", okO == false)
	local edge = mkPlayer(0, true, true)
	local ec = mkCar(edge, V3.new(2000, 400, 5500), V3.new(0, 0, 1))
	driving[edge] = true
	ec.PrimaryPart.AssemblyLinearVelocity = V3.new(0, -40, 100)
	tick(1)
	check("D the edge (SKYDIVE 2b): a car falling in the jump zone bails by itself", edge.attrs.Skydive == "Fall")
	note(("the service: %d remote messages, %d notices, %d cars placed in section D, %d mission events"):format(#net.log, #notices, #VS.spawned, #missions))
end

---------------------------------------------------------------------------------------------------------------------
-- E  THE SKYDIVE PART OF MissionService (skyReset + skydiveEvent, cut out of the staged file, run on fakes)
---------------------------------------------------------------------------------------------------------------------
do
	local src = H.read(H.ST .. "Server/Services/MissionService.lua")
	local a0 = string.find(src, "local function skyReset", 1, true)
	local b0 = string.find(src, "\n---------------------------------------------------------------------------------------------------------------------\n-- Climbs armed", a0, true)
	check("E the skydive block cut out of MissionService", a0 ~= nil and b0 ~= nil)
	if a0 and b0 then
		local chunk = "local states, Config, Net, complete, startPayload, MissionService = ...\n" .. string.sub(src, a0, b0) .. "\nreturn MissionService\n"
		chunk = string.gsub(chunk, "player: Player", "player")
		chunk = string.gsub(chunk, "a: Active", "a")
		chunk = string.gsub(chunk, "kind: string, data: any%?", "kind, data")
		chunk = string.gsub(chunk, "resend: boolean", "resend")
		local luau = require("@lune/luau")
		local states = {}
		local fired = {}
		local completed = 0
		local Config = { Missions = { leapoffaith = { kind = "skydive", need = NEED } } }
		local Net = { fire = function(_, name, kind, data) table.insert(fired, { name, kind, data }) end }
		local function startPayload(a, _m) return { id = a.id, pingAt = a.approach } end
		local function complete(_, st)
			completed += 1
			st.active = nil
		end
		local env = H.env({})
		local fn = luau.load(chunk, { debugName = "MissionService(skydive)", environment = env })
		local MS = fn(states, Config, Net, complete, startPayload, {})
		local p = { attrs = {} }
		function p:SetAttribute(k, v) self.attrs[k] = v end
		local PAD1 = K.Launch.Pads[1].pos
		local function fresh()
			local a = { id = "leapoffaith", kind = "skydive", points = {}, got = {}, count = 0, goal = NEED, ring = 1, approach = PAD1 }
			for i = 1, N do
				a.points[i] = rings[i].pos
			end
			states[p] = { active = a }
			return a
		end
		local a = fresh()
		MS.skydiveEvent(p, "bail")
		for i = 1, NEED - 1 do
			MS.skydiveEvent(p, "ring", { index = i })
		end
		MS.skydiveEvent(p, "ring", { index = 3 })
		check(("E %d rings counted once each (a ring twice counts once)"):format(NEED - 1), a.count == NEED - 1 and p.attrs.MissionGot == NEED - 1)
		local n0 = #fired
		MS.skydiveEvent(p, "land", { rings = NEED - 1, enough = false, car = V3.new(2200, 3, 3252) })
		check("E a landing one short: no clear, the rings start again (the start message resent, its ping pad 1)", completed == 0 and a.count == 0 and #fired == n0 + 1
			and fired[#fired][2] == "start" and (fired[#fired][3].pingAt - PAD1).Magnitude < 1e-6)
		for i = 1, NEED + 4 do
			MS.skydiveEvent(p, "ring", { index = i })
		end
		local carAt = V3.new(2200, 2.6, 3252)
		MS.skydiveEvent(p, "land", { rings = NEED + 4, enough = true, car = carAt })
		check("E a landing with enough: NOT cleared yet (the car first)", completed == 0 and a.carWait == true and states[p].active == a)
		check("E ... the quest's ping moves to the car, the next try's ping is pad 1 again", fired[#fired][2] == "start" and (fired[#fired][3].pingAt - carAt).Magnitude < 1e-6
			and (a.approach - PAD1).Magnitude < 1e-6)
		MS.skydiveEvent(p, "car", { enough = true, why = "car" })
		check("E in the car: the clear (its pay and thanks are complete()'s, as every quest)", completed == 1 and states[p].active == nil)
		a = fresh()
		for i = 1, NEED do
			MS.skydiveEvent(p, "ring", { index = i })
		end
		MS.skydiveEvent(p, "land", { rings = NEED, enough = true, car = carAt })
		MS.skydiveEvent(p, "car", { enough = true, why = "wait" })
		check("E the wait running out after an enough landing: cleared anyway", completed == 2)
		a = fresh()
		MS.skydiveEvent(p, "car", { enough = true, why = "car" })
		check("E a \"car\" with no enough landing before it: nothing", completed == 2 and states[p].active == a)
		for i = 1, NEED do
			MS.skydiveEvent(p, "ring", { index = i })
		end
		MS.skydiveEvent(p, "land", { rings = NEED, enough = true, car = carAt })
		MS.skydiveEvent(p, "putback", { why = "sea" })
		MS.skydiveEvent(p, "car", { enough = true, why = "car" })
		check("E a put-back between the landing and the car: the wait is off, no clear", completed == 2 and a.carWait == nil and a.count == 0)
		MS.skydiveEvent(p, "ring", { index = N })
		check(("E the last ring's index (%d) counts like any"):format(N), a.count == 1)
		states[p] = { active = { id = "chiprun", kind = "deliver", points = {}, got = {}, count = 0, goal = 1 } }
		MS.skydiveEvent(p, "car", { enough = true })
		check("E another quest is never touched", completed == 2)
	end
	-- the makeActive branch (read): the rings' rest frames and the client's own pass guess off (radius 0)
	check("E MissionService: the skydive's rings from Skydive.rings() (pos / cf), the client's own pass guess off (a.radius = 0, SKYDIVE 4)",
		string.find(src, "a.points[i] = r.pos", 1, true) ~= nil and string.find(src, "frames[i] = r.cf", 1, true) ~= nil and string.find(src, "a.radius = 0", 1, true) ~= nil)
end

---------------------------------------------------------------------------------------------------------------------
-- F  THE RADIO (the project's RadioService, read only, on fakes: unchanged by SKYDIVE 4; SKYDIVE 3's checks)
---------------------------------------------------------------------------------------------------------------------
do
	local players = {}
	local Players = { PlayerRemoving = signal() }
	function Players:GetPlayerByUserId(id)
		for _, p in players do
			if p.UserId == id then
				return p
			end
		end
		return nil
	end
	local Config = { RadioVolume = 0.55, Radio = {
		{ name = "A", songs = { { id = 11, name = "a1" }, { id = 12, name = "a2" } } },
		{ name = "Late Night", keepFirst = true, songs = { { id = 21, name = "n1" }, { id = 22, name = "n2" }, { id = 23, name = "n3" } } },
	} }
	local handlers = {}
	local Net = { on = function(name, fn) handlers[name] = fn end }
	local DS = { get = function() return { settings = {} } end }
	local carSpawned = signal()
	local VS = { CarSpawned = carSpawned }
	local made = {}
	local env = H.env({
		os = fakeOs, task = fakeTask, Enum = FakeEnum, Random = { new = function() return { NextInteger = function(_, a) return a end } end },
		workspace = { WaitForChild = function() return nil end },
		Instance = { new = function(class)
			local o = inst(class)
			o.TimePosition, o.IsPlaying, o.IsLoaded, o.SoundId = 0, false, true, ""
			table.insert(made, o)
			return o
		end },
		script = { Parent = { DataService = { __svc = "DataService" }, FindFirstChild = function(_, n) return { __svc = n } end } },
		game = { GetService = function(_, n)
			if n == "Players" then
				return Players
			elseif n == "ReplicatedStorage" then
				return { WaitForChild = function() return { Config = { __shared = "Config" }, Net = { __shared = "Net" } } end }
			end
			return {}
		end },
	})
	env.require = function(tok)
		if tok.__shared == "Config" then
			return Config
		elseif tok.__shared == "Net" then
			return Net
		elseif tok.__svc == "DataService" then
			return DS
		elseif tok.__svc == "VehicleService" then
			return VS
		end
		error("require")
	end
	local realSpawn = fakeTask.spawn
	fakeTask.spawn = function() end
	local RS = H.run(H.SRC .. "Server/Services/RadioService.lua", env)
	RS:Init()
	RS:Start()
	fakeTask.spawn = realSpawn
	local p = inst("Player", "R")
	p.UserId = 7
	table.insert(players, p)
	local char = inst("Model", "Character")
	local root = inst("Part", "HumanoidRootPart")
	root.Parent = char
	p.Character = char
	local current = nil
	local function newCar()
		if current and not current.destroyed then
			current:Destroy()
		end
		local car = inst("Model", "Roadster_7")
		car.Parent = true
		car.PrimaryPart = inst("Part", "Chassis")
		car.attrs.Owner = 7
		current = car
		carSpawned:Fire(p, car)
		return car
	end
	local function soundOf(holder)
		for _, s in made do
			if s.ClassName == "Sound" and s.Parent == holder and not s.destroyed then
				return s
			end
		end
		return nil
	end
	local car1 = newCar()
	handlers.RadioPower(p, true)
	local snd = soundOf(car1.PrimaryPart)
	snd.TimePosition = 42.5
	check("F the take carries the playing radio into the body", RS:carry(p) == true and snd.Parent == root and snd.IsPlaying)
	car1:Destroy()
	p.attrs.SkyIntro = 5000
	p.attrs.Skydive = "Fall"
	local isletCar = newCar()
	check("F the islet car spawning mid-dive does NOT take the carried radio: the song plays on in the body", snd.Parent == root and snd.IsPlaying and not snd.destroyed
		and soundOf(isletCar.PrimaryPart) ~= nil and soundOf(isletCar.PrimaryPart).IsPlaying ~= true)
	p.attrs.SkyIntro, p.attrs.Skydive, p.attrs.SkyCar = nil, nil, true
	snd.TimePosition = 61
	local again = newCar()
	check("F while SkyCar is set a new car does not take it either", snd.Parent == root and not snd.destroyed)
	p.attrs.SkyCar = nil
	RS:handBack(p, again)
	local snd2 = soundOf(again.PrimaryPart)
	check("F handBack: the same song at the same second in the car, the carried Sound gone", snd2 ~= nil and snd2.IsPlaying and snd2.SoundId == snd.SoundId
		and snd2.TimePosition == 61 and again.attrs.RadioOn == true and snd.destroyed)
	RS:handBack(p, again)
	check("F handBack with nothing carried: nothing happens", soundOf(again.PrimaryPart) == snd2 and snd2.IsPlaying)
end

---------------------------------------------------------------------------------------------------------------------
-- G  THE MARKED LINES (read, not run); every staged file compiles; the pre copies are today's src
---------------------------------------------------------------------------------------------------------------------
do
	local function has(path: string, label: string, ...: string)
		local src = H.read(path)
		for _, needle in { ... } do
			check(("G %s holds: %s"):format(label, string.sub(needle, 1, 80)), string.find(src, needle, 1, true) ~= nil)
		end
	end
	-- the guards SKYDIVE 3 put beside every system (unchanged by SKYDIVE 4: the project's src, read only)
	has(H.SRC .. "Server/Services/ChaseService.lua", "src ChaseService",
		'if player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyRide") ~= nil or player:GetAttribute("SkyIntro") ~= nil then')
	has(H.SRC .. "Server/Services/CharacterService.lua", "src CharacterService",
		'return player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyRide") ~= nil or player:GetAttribute("SkyIntro") ~= nil')
	has(H.SRC .. "Server/Services/ActivityService.lua", "src ActivityService", 'or p:GetAttribute("SkyRide") or p:GetAttribute("SkyIntro") then')
	has(H.SRC .. "Server/Services/VehicleService.lua", "src VehicleService", "local function skyBusy(player: Player): boolean")
	has(H.SRC .. "Server/Services/RadioService.lua", "src RadioService", "function RadioService:handBack(player: Player, car: Model?)")
	-- SKYDIVE 4's own lines
	has(H.ST .. "Server/Services/SkydiveService.lua", "SkydiveService", "Skydive.crossed(prev, pos, st.got, nowS, st.prevS)", "if not st.asked and pos.Y <= groundBelow() then",
		"local SLACK = tonumber((K.Judge :: any).SwitchSlack) or 0.1", "need = K.Mission.Need, auto = true, intro = true, glider = SkydiveService.gliderOf(player)")
	has(H.ST .. "Server/Services/MissionService.lua", "MissionService", "skyIntro(player) -- SKYDIVE 3 2026-11-26: LEAP OF FAITH's own card", 'elseif kind == "car" then',
		"-- SKYDIVE 4 2026-11-27: rings of many sizes")
	has(H.ST .. "Shared/NetDefs.lua", "NetDefs", 'Skydive = { rate = 6, args = { "string" } },', "SKYDIVE 4 2026-11-27 (contract V4 3): \"start\" adds need")
	-- the pre copies equal the project's src (nothing moved under the stage since it was cut)
	for _, rel in { "Shared/SkydiveConfig.lua", "Shared/Skydive.lua", "Shared/NetDefs.lua", "Server/Services/SkydiveService.lua", "Server/Services/MissionService.lua" } do
		check("G pre/src equals the project's src: " .. rel, H.read(H.PRE .. rel) == H.read(H.SRC .. rel))
	end
	-- the staged pure modules' required SKYDIVE 3 calls still exist (C's client and the film call them)
	for _, name in { "step", "newDive", "open", "cut", "canOpen", "canCut", "boost", "orient", "diveStart", "courseDir", "flat", "heightMetres", "rings", "ringCF", "ringReach",
		"crossed", "plausibleStep", "sinking", "classify", "score", "carGround", "passedRing", "segCrossesRing", "bullDist", "heightOver", "signedAngle", "rotate", "inArea", "markSwitch", "floorOf" } do
		check("G Skydive." .. name .. " exists", type(S[name]) == "function")
	end
	local luau = require("@lune/luau")
	for _, rel in { "Shared/SkydiveConfig.lua", "Shared/Skydive.lua", "Shared/NetDefs.lua", "Server/Services/SkydiveService.lua", "Server/Services/MissionService.lua" } do
		local okC, err = pcall(luau.compile, H.read(H.ST .. rel))
		check("G compiles: " .. rel, okC, err)
	end
	for _, rel in { "build/66b_quests_skydive.lua", "build/81_skydive_launch.lua" } do
		local okC, err = pcall(luau.compile, H.read(H.WORK .. "fixes/stage_v5/" .. rel))
		check("G compiles: " .. rel, okC, err)
	end
end

---------------------------------------------------------------------------------------------------------------------
for _, n in notes do
	print("   " .. n)
end
for _, f in fails do
	print("FAIL  " .. f)
end
local parts = {}
for _, sec in { "A", "B", "C", "D", "E", "F", "G" } do
	table.insert(parts, ("%s %d"):format(sec, tally[sec] or 0))
end
print(("checks by section: %s; whole and partial dives flown and judged in C: %d"):format(table.concat(parts, ", "), dives))
print(("v4_skydive_sim: %d passed, %d failed"):format(pass, fail))
if fail > 0 then
	process.exit(1)
end
