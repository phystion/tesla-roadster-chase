-- s4_bank_check.luau (contract S4, phase 1, 2026-11-24): THE HALO CITY BANK'S COURSE held to every rule a new bank's course
-- was held to (backups/2026-11-20-garage-bank/tools/v10_offline.luau section 4, ported for the row "halo" and its own last
-- stretch), and walked by heist_check's walker (that folder's tools/walker_offline.luau: its own walker block, loaded from
-- the file itself, not copied). Files only; reads a BankHeist file (a scratch copy with the halo row: s4_bank.py writes it).
--   lune run s4_bank_check.luau <BankHeist_s4.lua> <walker_offline.luau> [json out]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local serde = require("@lune/serde")

local BH_PATH, WALKER, OUT = process.args[1], process.args[2], process.args[3]
local env = setmetatable({ Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, Enum = roblox.Enum,
	workspace = {}, warn = function(...) print("WARN", ...) end }, { __index = _G })
local function chunk(text, name, e)
	return luau.load(text, { debugName = name, environment = e })
end
local BH = chunk(fs.readFile(BH_PATH):gsub("\r", ""), BH_PATH, env)()

-- heist_check's walker: walker_offline.luau from "local R = BH.Body.radius" to "===== to here =====" (its PLANS, WALK,
-- routeOf and walkerOf), run with this BH and no store floors (banks only)
local wtext = fs.readFile(WALKER):gsub("\r", "")
local head = wtext:find("local R = BH.Body.radius", 1, true)
local tail = wtext:find("-- ===== to here =====", 1, true)
assert(head and tail, "walker_offline.luau: the walker's block was not found")
local wenv = setmetatable({ BH = BH, FLOORS = nil }, { __index = env })
local W = chunk(wtext:sub(head, tail - 1) .. "\nreturn { walkerOf = walkerOf, WALK = WALK }\n", "walker", wenv)()

local fails, nChecks = {}, 0
local function ok(c, msg)
	nChecks += 1
	if not c then fails[#fails + 1] = msg end
end

-- the standing banks' span (the walker on each)
local ref = {}
for _, id in { "downtown", "jackpot", "coral", "neon", "summit" } do
	ref[id] = W.walkerOf(BH.place(id))
end
local function span(key)
	local lo, hi = math.huge, -math.huge
	for _, id in { "downtown", "jackpot", "coral" } do
		lo, hi = math.min(lo, ref[id][key]), math.max(hi, ref[id][key])
	end
	return lo, hi
end
local bankLo, bankHi = span("mean")
local gapLo, gapHi = span("offered")
local takenLo, takenHi = span("taken")

-- v10_offline.luau section 4, for "halo"
local REST = { { -13.5, 36.2 }, { -13, 57.5 }, { -6.5, 59 }, { 0, 58.5 }, { 0, 38 }, { 6.5, 38 }, { 13, 38.5 }, { 13, 39.4 }, { 13, 62.0 }, { 8.5, 61.0 }, { 18, 61.0 } }
local HALLPLAN = { { u0 = -7, u1 = -6, d0 = 35, d1 = 56 }, { u0 = 6, u1 = 7, d0 = 41, d1 = 62 } }
local LAST = { halo = { "post", "blink", "rise", "sweep" } } -- (mine: a last stretch no standing bank has)
local R = BH.Body.radius + BH.Beam.radius
local function loOf(l) return if l.d then l.d else math.min(l.d0, l.d1) end
local function hiOf(l) return if l.d then l.d else math.max(l.d0, l.d1) end
local function longest(test)
	local best, runL = 0, 0
	for i = 0, 600 do if test(i * 0.05) then runL += 0.05 best = math.max(best, runL) else runL = 0 end end
	return best
end
local id = "halo"
local P = BH.place(id)
local result = { lasers = {} }
ok(P ~= nil and P.kind == "bank" and P.clerk == true, id .. ": no bank row with a clerk")
if P then
	local notShared = {}
	for _, key in { "Lanes", "Hall", "Bounds", "Start", "Diamond", "PostTop" } do if P[key] ~= BH[key] then notShared[#notShared + 1] = key end end
	ok(P.Lasers ~= BH.Lasers and #P.Lasers >= 10 and #P.Lasers <= 12 and #notShared == 0 and P.MinRun == 4 and P.Lamp == nil, id .. ": 10 to 12 own lasers on the shared hall (not shared: " .. table.concat(notShared, ", ") .. ")")
	local function everHit(u, d, feet) for i = 0, 600 do if BH.touched(P, i * 0.05, u, feet or 0, d) then return true end end return false end
	for i, l in P.Lasers do
		local lane = P.Lanes[l.lane]
		local mid, d = (lane.u0 + lane.u1) / 2, l.d or (l.d0 + l.d1) / 2
		local w
		if l.kind == "post" then
			w = math.max(longest(function(t) return not BH.touched(P, t, lane.u0 + 1.2, 0, d) end), longest(function(t) return not BH.touched(P, t, lane.u1 - 1.2, 0, d) end))
		elseif l.kind == "blink" or l.kind == "rise" then
			w = longest(function(t) return not BH.touched(P, t, mid, 0, d) end)
		else
			w = longest(function(t) return not BH.touched(P, t, mid, 1.6, d) end)
		end
		ok(w >= 0.45, string.format("%s: laser %d way through %.2f", id, i, w))
		result.lasers[i] = { kind = l.kind, lane = l.lane, way = w }
	end
	ok(not BH.touched(P, 0, P.Start.u, 0, P.Start.d - 10) and not BH.touched(P, 0, P.Diamond.u, 0, P.Diamond.d), id .. ": lobby or vault touched")
	for _, s in REST do ok(not everHit(s[1], s[2]), string.format("%s: rest spot %g %g hit", id, s[1], s[2])) end
	local half = BH.Emitter.across / 2
	local function wallAt(u)
		for _, w in HALLPLAN do if math.abs(w.u0 - u) < 0.01 or math.abs(w.u1 - u) < 0.01 then return w.d0, w.d1 end end
		if math.abs(u - P.Hall.u0) < 0.01 or math.abs(u - P.Hall.u1) < 0.01 then return P.Hall.d0, P.Hall.d1 end
		return nil
	end
	local bad = {}
	for i, l in P.Lasers do
		local lane = P.Lanes[l.lane]
		local lo, hi = loOf(l), hiOf(l)
		local room
		if l.kind == "post" then
			room = math.min(lo - half - P.Hall.d0, P.Hall.d1 - (hi + half), BH.PostInset - half)
		else
			local y0, y1
			if l.kind == "rise" then y0, y1 = math.min(l.y0, l.y1), math.max(l.y0, l.y1) elseif l.kind == "blink" then y0, y1 = math.min(table.unpack(l.ys)), math.max(table.unpack(l.ys)) else y0, y1 = l.y, l.y end
			room = math.min(y0 - half, P.PostTop - (y1 + half))
			for _, u in { lane.u0, lane.u1 } do
				local d0, d1 = wallAt(u)
				room = if d0 then math.min(room, lo - half - d0, d1 - (hi + half)) else -math.huge
			end
		end
		if room < -1e-6 then bad[#bad + 1] = tostring(i) end
	end
	ok(#bad == 0, id .. ": housings with no wall behind: " .. table.concat(bad, ", "))
	-- (new for a pair: two housings that pass each other on one wall, as the strands' and the overpass's do, must not
	-- share a volume: their boxes 0.8 across along d, so two beams on one wall at least 0.8 apart along d whenever they
	-- are at one height; and the overpass's two sweeps never closer than that along d at any moment)
	local pairBad = {}
	for i = 1, #P.Lasers do
		for j = i + 1, #P.Lasers do
			local a, b = P.Lasers[i], P.Lasers[j]
			if a.lane == b.lane and a.kind ~= "post" and b.kind ~= "post" and a.kind ~= "blink" and b.kind ~= "blink" then
				for s = 0, 1200 do
					local t = s * 0.01
					local ba, bb = BH.beams(P, a, t)[1], BH.beams(P, b, t)[1]
					if ba and bb and math.abs(ba.a.Z - bb.a.Z) < BH.Emitter.across - 1e-6 and math.abs(ba.a.Y - bb.a.Y) < BH.Emitter.across - 1e-6 then
						pairBad[#pairBad + 1] = string.format("%d/%d at t %.2f", i, j, t)
						break
					end
				end
			end
		end
	end
	ok(#pairBad == 0, id .. ": two housings share a volume: " .. table.concat(pairBad, ", "))
	local near1, near3, leaf = math.huge, math.huge, math.huge
	for _, l in P.Lasers do
		if l.lane == 1 then near1 = math.min(near1, loOf(l) - R - 35 - BH.Body.radius) end
		if l.lane == 3 then near3 = math.min(near3, 62 - BH.Body.radius - (hiOf(l) + R)) end
		if l.lane == 3 and l.kind ~= "post" then leaf = math.min(leaf, (62.5 - 4.8) - hiOf(l) - BH.Beam.radius) end
		if l.lane == 3 and l.kind == "post" then leaf = math.min(leaf, math.sqrt((62.5 - l.d) ^ 2) - 4.8 - BH.Beam.radius) end
	end
	ok(near1 >= 3.0 and near3 >= 3.0, string.format("%s: room beside the hall doors %.2f / %.2f (3.0)", id, near1, near3))
	ok(leaf >= 0.5, string.format("%s: the vault room door's leaf %.2f from a beam (0.5)", id, leaf))
	local l3 = {}
	for _, l in P.Lasers do if l.lane == 3 then l3[#l3 + 1] = l end end
	table.sort(l3, function(a, b) return loOf(a) < loOf(b) end)
	ok(#l3 == 4, id .. ": lane 3 has " .. #l3 .. " lasers (the last stretch: 4)")
	for k, l in l3 do
		ok(l.kind == LAST[id][k], string.format("%s: last stretch %d is %s, mine says %s", id, k, l.kind, LAST[id][k]))
		local lane = P.Lanes[3]
		local w
		if l.kind == "post" then
			w = math.max(longest(function(t) return not BH.touched(P, t, lane.u0 + 1.2, 0, l.d) end), longest(function(t) return not BH.touched(P, t, lane.u1 - 1.2, 0, l.d) end))
			local fastest, prev = 0, nil
			for s = 0, 3000 do
				local u = BH.beams(P, l, s * 0.01)[1].a.X
				if prev then fastest = math.max(fastest, math.abs(u - prev) / 0.01) end
				prev = u
			end
			ok(fastest <= 7 + 1e-6, string.format("%s: post crosses at %.2f studs/s", id, fastest))
		elseif l.kind == "bar" or l.kind == "sweep" then
			w = longest(function(t) return not BH.touched(P, t, (lane.u0 + lane.u1) / 2, 1.6, l.d or (l.d0 + l.d1) / 2) end)
		else
			w = longest(function(t) return not BH.touched(P, t, (lane.u0 + lane.u1) / 2, 0, l.d) end)
		end
		ok(w >= 1.2, string.format("%s: last stretch %d way through %.2f (1.2)", id, k, w))
		local nextD = if l3[k + 1] then loOf(l3[k + 1]) - R else 63
		ok(nextD - hiOf(l) - R >= 1.4, string.format("%s: last stretch spot %d %.2f (1.4)", id, k, nextD - hiOf(l) - R))
	end
	local w = W.walkerOf(P)
	ok(#w.problems == 0 and w.mean ~= nil and w.stuck == 0 and w.replayHits == 0, id .. ": walker: " .. table.concat(w.problems, "; ") .. " stuck " .. tostring(w.stuck) .. " hits " .. tostring(w.replayHits))
	ok(w.mean and w.mean >= bankLo - 1e-9 and w.mean <= bankHi + 1e-9, string.format("%s: walker %.3f s, the banks span %.3f .. %.3f", id, w.mean or 0 / 0, bankLo, bankHi))
	ok(w.mean and w.offered >= gapLo - 1e-6 and w.offered <= gapHi + 1e-6 and w.taken >= takenLo - 1e-6 and w.taken <= takenHi + 1e-6,
		string.format("%s: tightest way-through %s / %s, the banks span %.3f .. %.3f / %.3f .. %.3f", id, tostring(w.offered), tostring(w.taken), gapLo, gapHi, takenLo, takenHi))
	result.walker = { mean = w.mean, min = w.min, max = w.max, walking = w.walking, waitMean = w.waitMean, waitMax = w.waitMax, offered = w.offered, taken = w.taken,
		offeredWhat = w.offeredWhat, stuck = w.stuck, replays = w.replays, replayHits = w.replayHits, firstHit = w.firstHit, problems = w.problems }
	result.crossings = {}
	for _, c in w.crossings or {} do
		local names = {}
		for k, l in c.lasers do names[k] = c.ids[k] .. " " .. l.kind end
		result.crossings[#result.crossings + 1] = { lane = c.lane, a = c.a, b = c.b, lasers = table.concat(names, " + "), longest = c.longest, open = c.open, cycle = c.cycle, low = c.low }
		print(string.format("  lane %d  %-28s d %.2f .. %.2f  way-through %s  open %.0f %% of %.1f s%s", c.lane, table.concat(names, " + "), c.a, c.b,
			if c.longest == math.huge then "always" else string.format("%.3f", c.longest), (c.open or 0) * 100, c.cycle or 0, if c.low then ", jumped" else ""))
	end
end
result.span = { mean = { bankLo, bankHi }, offered = { gapLo, gapHi }, taken = { takenLo, takenHi } }
result.ref = {}
for k, v in ref do result.ref[k] = { mean = v.mean, offered = v.offered, taken = v.taken, min = v.min, max = v.max, waitMean = v.waitMean } end
result.checks, result.fails = nChecks, fails
print(string.format("THE HALO CITY BANK: %d checks, %d failed; the banks span %.2f .. %.2f s, tightest %.3f .. %.3f / %.3f .. %.3f", nChecks, #fails, bankLo, bankHi, gapLo, gapHi, takenLo, takenHi))
if result.walker then
	local w = result.walker
	print(string.format("  walker: mean %.2f (%.2f .. %.2f), walking %.2f, waiting %.2f (%.2f), tightest offered %s / taken %s (%s), stuck %d, replay hits %d",
		w.mean or 0 / 0, w.min or 0 / 0, w.max or 0 / 0, w.walking or 0 / 0, w.waitMean or 0 / 0, w.waitMax or 0 / 0, tostring(w.offered), tostring(w.taken), tostring(w.offeredWhat), w.stuck or -1, w.replayHits or -1))
end
for _, f in fails do print("  FAIL " .. f) end
for k, v in result.ref do print(string.format("  standing %-9s mean %.2f, tightest %.3f / %.3f", k, v.mean, v.offered, v.taken)) end
if OUT then
	local function finite(x)
		if type(x) == "number" and (x ~= x or x == math.huge or x == -math.huge) then return tostring(x) end
		if type(x) == "table" then
			local t = {}
			for k, v in x do t[k] = finite(v) end
			return t
		end
		return x
	end
	fs.writeFile(OUT, serde.encode("json", finite(result)))
end
