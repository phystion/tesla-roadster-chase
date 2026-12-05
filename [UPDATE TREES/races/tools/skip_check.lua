-- Missed-checkpoint check (races local copy, server agent, 2026-11-06). Edit mode, READS ONLY (nothing in the place changes).
-- RaceConfig / RoutePaths / RaceReferee come from DISK (src\, so it works before a push); TrackKit and the 15 tracks from a
-- CLONE of Studio's ReplicatedStorage.Shared (a fresh require every run: an edit-mode require of the place's own
-- module can be stale), so after the tracks helper pushes moved gates a re-run sees them.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/skip_check.lua?x=" .. os.clock(), true))()()
-- Options: ({ names = { "SkyLoop", "CityRing" } }) only those tracks; ({ step = 10 }) studs between referee samples (default
-- 2; the live referee samples ~10 studs apart at 150 studs/s); ({ skips = 6 }) skip tests per track (default every gate).
--
-- Per track:
--   1. DRIVE: the route from the grid through the real Referee.advance. Sky = the road spine's stations
--      (TrackKit.internal(track).sp.stations, position p + u * 2.3), lap after lap; ground = Race/RoutePaths resampled every
--      `step` studs at the segment's LOWER END height + 2.3 ("low"), and again at the line's own height + 2.3 ("line", for
--      loop tops: the low drive passes under a loop-top gate). Expect every checkpoint in order, every lap, the finish,
--      zero skips.
--   2. SKIP: for checkpoint N, a racer with N due starts on the route just past gate N (the drive's own trace); the next
--      gate the route goes through must be reported as a skip of N (hit = N + 1, the next lap's first gate after a lap line).
-- Prints one summary line per track, then the details of anything that failed (track, checkpoint index, why).
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/src/"

local function fromDisk(path: string, env: { [string]: any }): any
	local src = HS:GetAsync(BASE .. path .. "?x=" .. os.clock(), true)
	local fn = assert(loadstring(src, "=" .. path))
	setfenv(fn, setmetatable(env, { __index = getfenv(0) }))
	return fn()
end

return function(opts: any?)
	opts = opts or {}
	local STEP = opts.step or 2
	local CH = 2.3
	local RaceConfig = fromDisk("ReplicatedStorage/Shared/Race/RaceConfig.lua", {})
	local RoutePaths = fromDisk("ReplicatedStorage/Shared/Race/RoutePaths.lua", {})
	local stubMods = { RaceConfig = RaceConfig, RoutePaths = RoutePaths }
	local function stub(name: string): any
		return { Name = name, WaitForChild = function(_, child: string)
			return stub(child)
		end }
	end
	local Referee = fromDisk("ServerScriptService/Lib/RaceReferee.lua", {
		game = { GetService = function()
			return stub("ReplicatedStorage")
		end },
		require = function(m: any)
			return stubMods[m.Name] or error("unexpected require " .. tostring(m.Name))
		end,
	})
	local SharedClone = RS.Shared:Clone() -- fresh modules (not parented: nothing appears in the place); FeatureConfig reads Shared
	local Race = SharedClone.Race
	local TrackKit = require(Race.TrackKit)
	local want: { [string]: boolean }? = nil
	if opts.names then
		want = {}
		for _, n in opts.names do
			(want :: any)[n] = true
		end
	end
	local tracks = {}
	for _, m in Race.Tracks:GetChildren() do
		if m:IsA("ModuleScript") then
			local ok, t = pcall(require, m)
			if ok and type(t) == "table" and (not want or want[t.id]) then
				table.insert(tracks, t)
			end
		end
	end
	table.sort(tracks, function(a, b)
		return (a.order or 99) < (b.order or 99)
	end)

	local rows, details = {}, {}
	local tot = { tracks = 0, okDrive = 0, skipTests = 0, skipOk = 0 }

	-- the positions a car goes through, from the grid to past the finish (a list of Vector3)
	local function trace(track: any, res: any, mode: string): ({ Vector3 }?, string?)
		local laps = res.laps or 1
		local out = {}
		local g = res.grid[1]
		table.insert(out, g.Position + g.UpVector * CH)
		if track.road then
			local I = TrackKit.internal(track)
			local sp = I and I.sp
			if not sp or type(sp.stations) ~= "table" or #sp.stations < 2 then
				return nil, "no spine"
			end
			local st = sp.stations
			local n = #st
			-- start at the station nearest the grid slot, then forward; closed spines go round laps + a bit
			local best, bi = math.huge, 1
			for i, s in st do
				local d = (s.p - g.Position).Magnitude
				if d < best then
					best, bi = d, i
				end
			end
			local count = if sp.closed then n * laps + math.ceil(n * 0.15) else n - bi + 1
			for j = 0, count - 1 do
				local i = if sp.closed then ((bi - 1 + j) % n) + 1 else bi + j
				if i > n then
					break
				end
				local s = st[i]
				-- fill long spans so no sample segment is longer than STEP * 4
				local prev = out[#out]
				local pos = s.p + s.u * CH
				local d = (pos - prev).Magnitude
				local k = math.max(1, math.ceil(d / math.max(STEP, 4)))
				for q = 1, k do
					table.insert(out, prev:Lerp(pos, q / k))
				end
			end
			-- run on past an open spine's end (a sprint's finish sits at its end)
			if not sp.closed then
				local a, b = st[n - 1], st[n]
				local dir = (b.p - a.p).Unit
				for q = 1, 20 do
					table.insert(out, b.p + b.u * CH + dir * (q * 2))
				end
			end
			return out
		end
		local rp = RoutePaths[track.id]
		if type(rp) ~= "table" or type(rp.pts) ~= "table" or #rp.pts < 2 then
			return nil, "no RoutePaths line"
		end
		local pts = rp.pts
		local n = #pts
		local segs = if rp.closed then n else n - 1
		-- start on the segment nearest the grid slot
		local best, bi = math.huge, 1
		for i = 1, segs do
			local a, b = pts[i], pts[if i < n then i + 1 else 1]
			local ab = b - a
			local k = math.clamp((g.Position - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
			local d = (g.Position - (a + ab * k)).Magnitude
			if d < best then
				best, bi = d, i
			end
		end
		local total = if rp.closed then segs * laps + math.ceil(segs * 0.15) + 1 else segs - bi + 1
		for j = 0, total - 1 do
			local i = if rp.closed then ((bi - 1 + j) % segs) + 1 else bi + j
			if i > segs then
				break
			end
			local a, b = pts[i], pts[if i < n then i + 1 else 1]
			local L = (b - a).Magnitude
			local steps = math.max(1, math.ceil(L / STEP))
			local low = math.min(a.Y, b.Y)
			for q = 0, steps do
				local p = a:Lerp(b, q / steps)
				local y = if mode == "low" then low else p.Y
				table.insert(out, Vector3.new(p.X, y + CH, p.Z))
			end
		end
		if not rp.closed then
			local a, b = pts[n - 1], pts[n]
			local dir = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Unit
			for q = 1, 20 do
				local p = b + dir * (q * 2)
				local y = if mode == "low" then math.min(a.Y, b.Y) else b.Y
				table.insert(out, Vector3.new(p.X, y + CH, p.Z))
			end
		end
		return out
	end

	-- drive a trace through the real referee from r; returns events with the trace index
	-- carryOn = after a skip, count the missed gate as passed and go on (so one gate the route line misses doesn't hide the
	-- rest of the track); else stop at the skip (the real flow sends the racer back there)
	local function drive(res: any, pts: { Vector3 }, r: any, from: number, carryOn: boolean?): { any }
		local evs = {}
		local n = #res.cps
		local i = from + 1
		local guard = 0
		while i <= #pts do
			local again = false
			for _, e in Referee.advance(res, r, pts[i - 1], pts[i], TrackKit) do
				e.at = i
				table.insert(evs, e)
				if e.kind == "skip" then
					if not carryOn then
						return evs
					end
					r.lastCp = r.next
					if r.next >= n then
						r.next, r.lap = 1, r.lap + 1
					else
						r.next += 1
					end
					again = true
					guard += 1
				end
			end
			if r.done or guard > 200 then
				break
			end
			if not again then
				i += 1
			end
		end
		return evs
	end

	-- why a route line misses a gate: where it crosses the gate's plane against the box (local X within +-size.X/2,
	-- local Y within -4 .. size.Y), the gate's style, whether it hangs upside down (loop top) or tilted (wall ride)
	local function whyMissed(cp: any, pts: { Vector3 }): string
		local best, txt = math.huge, "the line never crosses the gate's plane"
		for i = 2, #pts do
			local a, b = cp.cf:PointToObjectSpace(pts[i - 1]), cp.cf:PointToObjectSpace(pts[i])
			if a.Z > 0 and b.Z <= 0 then
				local p = a:Lerp(b, a.Z / (a.Z - b.Z))
				local dx = math.max(0, math.abs(p.X) - cp.size.X / 2)
				local dy = if p.Y < -4 then -4 - p.Y elseif p.Y > cp.size.Y then p.Y - cp.size.Y else 0
				local d = dx + dy
				if d < best then
					best = d
					txt = ("crosses its plane at local X %.1f (box +-%.0f), Y %.1f (box -4..%.0f)"):format(p.X, cp.size.X / 2, p.Y, cp.size.Y)
				end
			end
		end
		local up = cp.cf.UpVector.Y
		local kind = if up < -0.5 then "upside down: loop top" elseif up < 0.7 then "tilted: wall / bank" else "upright"
		local w = cp.cf.Position
		return ("%s gate at (%.0f, %.1f, %.0f), %s, %s"):format(tostring(cp.style), w.X, w.Y, w.Z, kind, txt)
	end

	for _, track in tracks do
		tot.tracks += 1
		local missedSet: { [number]: boolean } = {}
		local res = TrackKit.resolve(track)
		local n, laps = #res.cps, res.laps or 1
		local modes = if track.road then { "spine" } else { "low", "line" }
		local summary = {}
		local driveOk: { [string]: any } = {}
		for _, mode in modes do
			local pts, why = trace(track, res, mode)
			if not pts then
				table.insert(summary, mode .. ": " .. tostring(why))
				table.insert(details, track.id .. " " .. mode .. ": " .. tostring(why))
				continue
			end
			local r = { lap = 1, next = 1, lastCp = 0, slot = 1 }
			local evs = drive(res, pts, r, 1, true)
			local cps, skips, finish, order = 0, 0, false, true
			local expectI, expectL = 1, 1
			local cpAt: { [string]: number } = {}
			local problems = {}
			for _, e in evs do
				if e.kind == "cp" then
					cps += 1
					if e.index ~= expectI or e.lap ~= expectL then
						order = false
						table.insert(problems, ("cp %d lap %d counted, %d lap %d expected"):format(e.index, e.lap, expectI, expectL))
					end
					cpAt[e.lap .. ":" .. e.index] = e.at
					expectI = e.index + 1
					expectL = e.lap
					if expectI > n then
						expectI, expectL = 1, expectL + 1
					end
				elseif e.kind == "skip" then
					skips += 1
					missedSet[e.missed] = true
					if e.lap == 1 or (e.lap == 2 and e.hit == 1) then -- lap 2+ repeats lap 1: report once
						table.insert(problems, ("gate %d MISSED by the route line (%s); %s"):format(e.missed, whyMissed(res.cps[e.missed], pts), if e.how == "miss" then "the instant miss rule (Referee.missed) sent it back" else "next went through gate " .. tostring(e.hit)))
					end
					expectI = e.missed + 1
					if expectI > n then
						expectI, expectL = 1, expectL + 1
					end
				elseif e.kind == "finish" then
					finish = true
				end
			end
			local good = finish and order and skips == 0 and cps == n * laps
			if not good and #problems == 0 then
				table.insert(problems, ("stopped with gate %d of lap %d due (route line misses it?)"):format(r.next, r.lap))
			end
			table.insert(summary, ("%s %s: %d/%d gates, finish %s, skips %d"):format(mode, if good then "OK" else "FAIL", cps, n * laps, tostring(finish), skips))
			for _, pr in problems do
				table.insert(details, track.id .. " " .. mode .. ": " .. pr)
			end
			driveOk[mode] = { good = good, pts = pts, cpAt = cpAt, reached = cps }
		end
		-- skip tests on the first mode whose drive reached each gate
		local nTests, nOk, nNa = 0, 0, 0
		local fails = {}
		local useMode = nil
		local most = -1
		for _, mode in modes do
			local d = driveOk[mode]
			if d and d.reached > most then
				useMode, most = mode, d.reached
			end
		end
		local D = useMode and driveOk[useMode]
		if D then
			local list = {}
			local total = n * math.min(laps, 2)
			for k = 1, total do
				local lap = math.floor((k - 1) / n) + 1
				local idx = (k - 1) % n + 1
				-- the very last gate of the race has nothing after it; skip it
				if not (lap == laps and idx == n) then
					table.insert(list, { idx = idx, lap = lap })
				end
			end
			if opts.skips and #list > opts.skips then
				local pick = {}
				for j = 1, opts.skips do
					table.insert(pick, list[math.max(1, math.floor(j * #list / opts.skips))])
				end
				list = pick
			end
			for _, t in list do
				local at = D.cpAt[t.lap .. ":" .. t.idx]
				if not at then
					continue -- the drive never reached it (reported above)
				end
				nTests += 1
				local r = { lap = t.lap, next = t.idx, lastCp = if t.idx > 1 then t.idx - 1 elseif t.lap > 1 then n else 0, slot = 1 }
				-- from just past gate N: the first trace point out of its box (a sample ending inside the box counts it)
				local cpN = res.cps[t.idx]
				while at < #D.pts and TrackKit.inGate(cpN, D.pts[at]) do
					at += 1
				end
				local evs = drive(res, D.pts, r, at)
				local wantI, wantL = t.idx + 1, t.lap
				if wantI > n then
					wantI, wantL = 1, t.lap + 1
				end
				local got = evs[1]
				if got and got.kind == "skip" and got.missed == t.idx and got.hit == wantI then
					nOk += 1
				elseif missedSet[wantI] then
					nTests -= 1 -- the route line misses gate N + 1 itself (reported above): no test
					nNa += 1
				else
					table.insert(fails, ("N=%d lap %d: wanted skip at gate %d, got %s"):format(t.idx, t.lap, wantI,
						if got then (got.kind .. " " .. tostring(got.hit or got.index)) else "nothing"))
				end
			end
		end
		tot.skipTests += nTests
		tot.skipOk += nOk
		local allGood = true
		for _, mode in modes do
			if not (driveOk[mode] and driveOk[mode].good) then
				allGood = false
			end
		end
		if allGood then
			tot.okDrive += 1
		end
		table.insert(summary, ("skip tests (%s) %d/%d%s"):format(tostring(useMode), nOk, nTests, if nNa > 0 then (" (+%d not testable: gate N+1 missed by the line)"):format(nNa) else ""))
		table.insert(rows, ("%-14s %s %d gates x %d laps | %s"):format(track.id, if track.road then "SKY" else "GND", n, laps, table.concat(summary, " | ")))
		for _, f in fails do
			table.insert(details, track.id .. " skip: " .. f)
		end
	end
	SharedClone:Destroy()
	local out = { ("TOTAL %d tracks, %d with every drive clean, skip tests %d/%d ok (step %g studs)"):format(tot.tracks, tot.okDrive, tot.skipOk, tot.skipTests, STEP) }
	for _, r in rows do
		table.insert(out, r)
	end
	if #details > 0 then
		table.insert(out, "DETAILS:")
		for i, d in details do
			if i > 80 then
				table.insert(out, ("... %d more"):format(#details - 80))
				break
			end
			table.insert(out, "  " .. d)
		end
	end
	return table.concat(out, "\n")
end
