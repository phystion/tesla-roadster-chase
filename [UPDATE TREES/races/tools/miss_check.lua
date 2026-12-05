-- Instant missed-checkpoint check (races local copy, main session, 2026-11-06; user: "if lets say you miss a checkpoint
-- instantly teleport back too"). Edit mode, READS ONLY (nothing in the place changes; a sky track is built into an
-- unparented folder and destroyed). RaceConfig / RoutePaths / RaceReferee come from DISK (src\), TrackKit and the 15 tracks
-- from a CLONE of Studio's ReplicatedStorage.Shared (fresh modules every run).
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/miss_check.lua?x=" .. os.clock(), true))()()
-- Options: ({ names = { "SkyForge" } }) only those tracks; ({ step = 10 }) studs between samples (default 4).
--
-- Per track:
--   1. GATES: for every checkpoint N, with N due, straight runs along the gate's travel direction: THROUGH (local X 0,
--      ride height) = counted, no skip; BESIDE (X = +-(half width + 4)) and OVER (Y = box top + 8) = a skip with how = "miss"
--      as the plane is crossed; FAR (X = half width + Miss.Side + 8) = nothing.
--   2. OFFSET DRIVES: the route driven through the real Referee.advance off its centre line: sky = the spine's stations
--      moved +-(width / 2 - 3) sideways on road spans (loops / air spans on the centre); ground = Race/RoutePaths moved +-8
--      flat studs. Expect no "miss" (a gate the line misses entirely is skip_check's business: reported, not failed).
--   3. STUNT SURFACES: every Stick part a racer rides (sky: the built track's WallRide / LoopSegment parts; ground: the
--      map's Stick parts within 150 studs of the route), sampled every 4 studs along it at ride height over its top face,
--      moving both ways along it: through any gate due there (the first gates ahead of that spot along the route, within
--      150 studs) outside its box = a risk (the instant rule would send a car riding it back).
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/src/"

local function fromDisk(path: string, env: { [string]: any }): any
	local src = HS:GetAsync(BASE .. path .. "?x=" .. os.clock(), true)
	local fn = assert(loadstring(src, "=" .. path))
	setfenv(fn, setmetatable(env, { __index = getfenv(0) }))
	return fn()
end

return function(opts: any?)
	opts = opts or {}
	local STEP = opts.step or 4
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
	assert(type(Referee.missed) == "function", "this RaceReferee has no missed()")
	local M = RaceConfig.Referee.Miss
	local SharedClone = RS.Shared:Clone()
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

	local lines, details = {}, {}
	local tot = { gateTests = 0, gateOk = 0, offsetMiss = 0, stuntRisk = 0, stuntPts = 0 }

	local function runPath(res: any, r: any, pts: { Vector3 }, stopAtEvent: boolean): { any }
		local evs = {}
		for i = 2, #pts do
			for _, e in Referee.advance(res, r, pts[i - 1], pts[i], TrackKit) do
				e.at = i
				table.insert(evs, e)
			end
			if stopAtEvent and #evs > 0 then
				break
			end
		end
		return evs
	end

	-- 1. one straight run past gate N at local (lx, ly), z from +20 (behind) to -26 (past)
	local function gateRun(res: any, N: number, lx: number, ly: number): { any }
		local cp = res.cps[N]
		local r = { lap = res.laps or 1, next = N, lastCp = N - 1, slot = 1 }
		local pts = {}
		local z = 20
		while z >= -26 do
			table.insert(pts, cp.cf:PointToWorldSpace(Vector3.new(lx, ly, z)))
			z -= STEP
		end
		return runPath(res, r, pts, true)
	end

	-- the route as points in race order with their arc length (sky: spine stations; ground: the RoutePaths line)
	local function routeLine(track: any): ({ any }?, boolean)
		if track.road then
			local I = TrackKit.internal(track)
			local sp = I and I.sp
			if not sp or type(sp.stations) ~= "table" then
				return nil, false
			end
			local out, s = {}, 0
			for i, st in sp.stations do
				if i > 1 then
					s += (st.p - sp.stations[i - 1].p).Magnitude
				end
				table.insert(out, { p = st.p, r = st.r, u = st.u, w = st.w or sp.width or 40, q = st.q or "road", s = s })
			end
			return out, sp.closed == true
		end
		local rp = RoutePaths[track.id]
		if type(rp) ~= "table" or type(rp.pts) ~= "table" then
			return nil, false
		end
		local out, s = {}, 0
		for i, p in rp.pts do
			if i > 1 then
				s += (p - rp.pts[i - 1]).Magnitude
			end
			table.insert(out, { p = p, s = s })
		end
		return out, rp.closed == true
	end

	-- arc length of the route point nearest pos (flat for ground lines)
	local function arcAt(line: { any }, closed: boolean, pos: Vector3, flat: boolean): number
		local best, bs = math.huge, 0
		local n = #line
		local last = if closed then n else n - 1
		for i = 1, last do
			local a, b = line[i], line[if i < n then i + 1 else 1]
			local A, B, P = a.p, b.p, pos
			if flat then
				A, B, P = Vector3.new(A.X, 0, A.Z), Vector3.new(B.X, 0, B.Z), Vector3.new(P.X, 0, P.Z)
			end
			local ab = B - A
			local l2 = ab:Dot(ab)
			local k = if l2 > 1e-6 then math.clamp((P - A):Dot(ab) / l2, 0, 1) else 0
			local d = (P - (A + ab * k)).Magnitude
			if d < best then
				local segLen = if i < n then b.s - a.s else (b.p - a.p).Magnitude
				best, bs = d, a.s + segLen * k
			end
		end
		return bs
	end

	for _, track in tracks do
		local res = TrackKit.resolve(track)
		local n = #res.cps
		local sky = track.road ~= nil
		local line, closed = routeLine(track)
		local gateBad, offsetMiss, risks = 0, 0, 0

		-- 1. GATES
		for N = 1, n do
			local cp = res.cps[N]
			local hx = cp.size.X / 2
			local cases = {
				{ "through", 0, CH, "cp" },
				{ "beside+", hx + 4, CH, "miss" },
				{ "beside-", -(hx + 4), CH, "miss" },
				{ "over", 0, cp.size.Y + 8, "miss" },
				{ "far", hx + M.Side + 8, CH, "none" },
			}
			for _, c in cases do
				tot.gateTests += 1
				local evs = gateRun(res, N, c[2], c[3])
				local first = evs[1]
				local got = if not first then "none" elseif first.kind == "cp" then "cp" elseif first.kind == "skip" and first.how == "miss" then "miss" elseif first.kind == "skip" then "skip" else first.kind
				if got == c[4] then
					tot.gateOk += 1
				else
					gateBad += 1
					table.insert(details, ("%s gate %d %s: expected %s, got %s"):format(track.id, N, c[1], c[4], got))
				end
			end
		end

		-- 2. OFFSET DRIVES
		if line then
			local offsets = if sky then { -1, 1 } else { -8, 8 }
			for _, o in offsets do
				local pts = {}
				local g = res.grid[1]
				table.insert(pts, g.Position + g.UpVector * CH)
				-- start at the line point nearest the grid, go round once (+15 % on a circuit)
				local best, bi = math.huge, 1
				for i, L in line do
					local d = (L.p - g.Position).Magnitude
					if d < best then
						best, bi = d, i
					end
				end
				local cnt = if closed then #line + math.ceil(#line * 0.15) else #line - bi + 1
				for j = 0, cnt - 1 do
					local i = if closed then ((bi - 1 + j) % #line) + 1 else bi + j
					if i > #line then
						break
					end
					local L = line[i]
					local pos: Vector3
					if sky then
						local off = if L.q == "road" then o * (L.w / 2 - 3) else 0
						pos = L.p + L.r * off + L.u * CH
					else
						local nx = line[if i < #line then i + 1 else (if closed then 1 else i)]
						local pv = line[if i > 1 then i - 1 else (if closed then #line else i)]
						local d = Vector3.new(nx.p.X - pv.p.X, 0, nx.p.Z - pv.p.Z)
						local side = if d.Magnitude > 1e-3 then d.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
						pos = L.p + side * o + Vector3.yAxis * CH
					end
					local prev = pts[#pts]
					local dd = (pos - prev).Magnitude
					local k = math.max(1, math.ceil(dd / STEP))
					for q = 1, k do
						table.insert(pts, prev:Lerp(pos, q / k))
					end
				end
				local r = { lap = 1, next = 1, lastCp = 0, slot = 1 }
				-- drive it; after any skip carry on as if the gate counted (one gate the offset line misses mustn't hide the rest)
				local i = 2
				local guard = 0
				while i <= #pts and not r.done do
					local again = false
					for _, e in Referee.advance(res, r, pts[i - 1], pts[i], TrackKit) do
						if e.kind == "skip" then
							if e.how == "miss" then
								offsetMiss += 1
								local cp = res.cps[r.next]
								local lp = cp.cf:PointToObjectSpace(pts[i])
								table.insert(details, ("%s offset %+.0f: MISS at gate %d (local X %.1f of +-%.0f, Y %.1f of 0..%.0f)"):format(track.id, o, r.next, lp.X, cp.size.X / 2, lp.Y, cp.size.Y))
							end
							r.lastCp = r.next
							if r.next >= n then
								r.next, r.lap = 1, r.lap + 1
								if r.lap > (res.laps or 1) then
									r.done = true
								end
							else
								r.next += 1
							end
							again = true
							guard += 1
						end
					end
					if guard > 200 then
						break
					end
					if not again then
						i += 1
					end
				end
			end
		end

		-- 3. STUNT SURFACES
		if line then
			local parts = {}
			local holder: Instance? = nil
			if sky then
				holder = Instance.new("Folder")
				local ok, model = pcall(TrackKit.build, track, holder)
				if ok and model then
					for _, d in model:GetDescendants() do
						if d:IsA("BasePart") and (d.Name == "WallRide" or d.Name == "LoopSegment" or CS:HasTag(d, "Stick")) then
							table.insert(parts, d)
						end
					end
				else
					table.insert(details, track.id .. ": build failed " .. tostring(model))
				end
			else
				local mn, mx = res.bounds.min - Vector3.one * 150, res.bounds.max + Vector3.one * 150
				for _, d in CS:GetTagged("Stick") do
					if d:IsA("BasePart") and d:IsDescendantOf(workspace) then
						local p = d.Position
						if p.X >= mn.X and p.X <= mx.X and p.Z >= mn.Z and p.Z <= mx.Z and p.Y >= mn.Y - 50 and p.Y <= mx.Y + 150 then
							-- near the route line only
							local best = math.huge
							for _, L in line do
								local dx, dz = L.p.X - p.X, L.p.Z - p.Z
								local d2 = dx * dx + dz * dz
								if d2 < best then
									best = d2
								end
							end
							if best <= 150 * 150 then
								table.insert(parts, d)
							end
						end
					end
				end
			end
			-- the gates' arc lengths
			local gateS = {}
			for N, cp in res.cps do
				gateS[N] = arcAt(line, closed, cp.cf.Position, not sky)
			end
			local total = line[#line].s + (if closed then (line[1].p - line[#line].p).Magnitude else 0)
			local seen: { [string]: boolean } = {}
			for _, part in parts do
				local cf, sz = part.CFrame, part.Size
				local L = sz.Z
				local steps = math.max(1, math.floor(L / 4))
				for q = 0, steps do
					local z = -L / 2 + L * q / steps
					local top = cf:PointToWorldSpace(Vector3.new(0, sz.Y / 2, z)) + cf.UpVector * CH
					tot.stuntPts += 1
					local s0 = arcAt(line, closed, top, not sky)
					-- a loop is driven one way: along its GuideAxis (Pieces.loop's chord, the city's old LookVector; a loop-top gate
					-- counts that way); a wall either way
					local g = part:GetAttribute("GuideAxis")
					local dirs = if part.Name == "LoopSegment" and typeof(g) == "Vector3" then { g.Unit } else { cf.LookVector, -cf.LookVector }
					for _, dir in dirs do
						local a, b = top - dir * 3, top + dir * 3
						for N, cp in res.cps do
							local ds = gateS[N] - s0
							if closed and ds < -total / 2 then
								ds += total
							end
							if ds >= -10 and ds <= 150 and Referee.missed(cp, a, b) then
								local key = track.id .. ":" .. N .. ":" .. part:GetFullName()
								if not seen[key] then
									seen[key] = true
									risks += 1
									local lp = cp.cf:PointToObjectSpace(top)
									table.insert(details, ("%s RISK gate %d: %s %s at (%.0f, %.0f, %.0f), local X %.1f of +-%.0f, Y %.1f of 0..%.0f, %.0f studs before the gate along the route"):format(
										track.id, N, part.Name, part.Parent and part.Parent.Name or "?", top.X, top.Y, top.Z, lp.X, cp.size.X / 2, lp.Y, cp.size.Y, ds))
								end
							end
						end
					end
				end
			end
			if holder then
				holder:Destroy()
			end
			tot.stuntRisk += risks
			table.insert(lines, ("%-14s gates %d (%d bad)  offset misses %d  stunt parts %d, risks %d"):format(track.id, n, gateBad, offsetMiss, #parts, risks))
		else
			table.insert(lines, ("%-14s gates %d (%d bad)  no route line"):format(track.id, n, gateBad))
		end
		tot.offsetMiss += offsetMiss
	end
	SharedClone:Destroy()
	table.insert(lines, ("TOTAL gate tests %d/%d ok, offset misses %d, stunt points %d, stunt risks %d"):format(tot.gateOk, tot.gateTests, tot.offsetMiss, tot.stuntPts, tot.stuntRisk))
	if #details > 0 then
		table.insert(lines, "--- details (" .. #details .. ")")
		for i = 1, math.min(#details, 80) do
			table.insert(lines, details[i])
		end
	end
	return table.concat(lines, "\n")
end
