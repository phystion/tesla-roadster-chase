-- tracks2 (2026-11-06): main's tools/offroute_check.lua with ReplicatedStorage.Shared CLONED before the requires (as
-- tools/skip_check.lua does), so it reads the modules just pushed. Generated from offroute_check.lua; run the same way.
-- Off-route rule check (races local copy, main session, 2026-11-06). Edit mode, reads only: loads RaceConfig, RoutePaths and
-- RaceReferee from DISK (src\, so it works before a push) with a stub require, the real TrackKit and the 15 tracks from
-- Studio. For every track: (1) points that must count as ON the route (grid slots, checkpoint gates and respawns, and the
-- route itself: every sky spine station / every 10 studs of a ground line, at chassis height); (2) points that must count
-- as OFF (pushed sideways past the corridor, dropped below the road); (3) the grace on a "wide" racer.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/offroute_check.lua", true))()()
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/src/"

local function fromDisk(path: string, env: { [string]: any }): any
	local src = HS:GetAsync(BASE .. path, true)
	local fn = assert(loadstring(src, "=" .. path))
	setfenv(fn, setmetatable(env, { __index = getfenv(0) }))
	return fn()
end

return function()
	local out = {}
	local RaceConfig = fromDisk("ReplicatedStorage/Shared/Race/RaceConfig.lua", {})
	local RoutePaths = fromDisk("ReplicatedStorage/Shared/Race/RoutePaths.lua", {})
	-- RaceReferee asks game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Race"):WaitForChild(x)
	local stubMods = { RaceConfig = RaceConfig, RoutePaths = RoutePaths }
	local function stub(name: string): any
		return { Name = name, WaitForChild = function(_, child: string)
			return stub(child)
		end }
	end
	local fakeGame = { GetService = function(_, _name: string)
		return stub("ReplicatedStorage")
	end }
	local Referee = fromDisk("ServerScriptService/Lib/RaceReferee.lua", {
		game = fakeGame,
		require = function(m: any)
			return stubMods[m.Name] or error("unexpected require " .. tostring(m.Name))
		end,
	})
	local SharedClone = RS.Shared:Clone() -- (tracks2 copy: fresh modules, an edit-mode require of the place's own module is stale after a push)
	local Race = SharedClone.Race
	local TrackKit = require(Race.TrackKit)
	local O = RaceConfig.OffRoute
	local CH = 2.3 -- chassis centre over the road surface
	local totals = { onPts = 0, onFail = 0, offPts = 0, offMiss = 0 }
	local rows = {}
	for _, m in Race.Tracks:GetChildren() do
		if not m:IsA("ModuleScript") then
			continue
		end
		local track = require(m)
		local route = Referee.route(track, TrackKit)
		local res = TrackKit.resolve(track)
		if not route then
			table.insert(rows, track.id .. ": NO ROUTE")
			continue
		end
		local onFail, onN, worst = {}, 0, ""
		local function on(pos: Vector3, label: string)
			onN += 1
			local r = {}
			local why = Referee.routeCheck(route, r, pos)
			if why then
				table.insert(onFail, string.format("%s %s (%.0f, %.0f, %.0f)", label, why, pos.X, pos.Y, pos.Z))
			end
		end
		for i, cf in res.grid do
			on(cf.Position + cf.UpVector * CH, "grid" .. i)
		end
		for i, cp in res.cps do
			if cp.style ~= "Hoop" then -- loop-top gates hang inside a loop: a car there rides the loop
				on(cp.cf.Position + cp.cf.UpVector * CH, "cp" .. i)
			end
			if cp.respawn then
				on(cp.respawn.Position + cp.respawn.UpVector * CH, "respawn" .. i)
			end
		end
		-- along the route itself
		local offN, offMiss = 0, {}
		local function off(pos: Vector3, want: string, label: string)
			offN += 1
			local r = {}
			local why = Referee.routeCheck(route, r, pos)
			if why ~= want then
				table.insert(offMiss, string.format("%s wanted %s got %s", label, want, tostring(why)))
			end
		end
		if route.kind == "Sky" then
			for i, st in route.pts do
				local up = st.u
				on(st.p + up * CH, "st" .. i)
				local nxt = route.pts[i + 1]
				if nxt and st.q == "road" and nxt.q == "road" and i % 5 == 0 then
					-- off checks at a plain road station: past the side, and under the road
					off(st.p + st.r * (st.w / 2 + O.SkySide + 8) + up * CH, "wide", "side" .. i)
					off(st.p + up * (-(O.SkyBelow + 4)), "fall", "below" .. i)
				end
			end
		else
			local pts = route.pts
			local n = #pts
			local last = if route.closed then n else n - 1
			for i = 1, last do
				local a, b = pts[i], pts[if i < n then i + 1 else 1]
				local L = (Vector3.new(b.X, 0, b.Z) - Vector3.new(a.X, 0, a.Z)).Magnitude
				local steps = math.max(1, math.floor(L / 10))
				for j = 0, steps - 1 do
					local k = j / steps
					local p = a:Lerp(b, k)
					-- the ground under the line is at least the lower end (a loop-top point lifts the line in the air)
					on(Vector3.new(p.X, math.min(a.Y, b.Y) + CH, p.Z), "line" .. i)
				end
				if L > 30 then
					local mid = a:Lerp(b, 0.5)
					local flatDir = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Unit
					local side = Vector3.new(-flatDir.Z, 0, flatDir.X)
					-- far to either side: count it only when no other part of the line is within the corridor there
					for _, sgn in { 1, -1 } do
						local q = Vector3.new(mid.X, math.min(a.Y, b.Y) + CH, mid.Z) + side * sgn * (O.GroundSide + 12)
						local near = math.huge
						for i2 = 1, last do
							local c, d = pts[i2], pts[if i2 < n then i2 + 1 else 1]
							local cx, cz, dx, dz = c.X, c.Z, d.X - c.X, d.Z - c.Z
							local l2 = dx * dx + dz * dz
							local kk = if l2 > 1e-6 then math.clamp(((q.X - cx) * dx + (q.Z - cz) * dz) / l2, 0, 1) else 0
							near = math.min(near, math.sqrt((q.X - cx - dx * kk) ^ 2 + (q.Z - cz - dz * kk) ^ 2))
						end
						if near > O.GroundSide then
							off(q, "wide", "side" .. i)
						end
					end
					off(Vector3.new(mid.X, math.min(a.Y, b.Y) - O.GroundBelow - 4, mid.Z), "fall", "below" .. i)
				end
			end
		end
		totals.onPts += onN
		totals.onFail += #onFail
		totals.offPts += offN
		totals.offMiss += #offMiss
		table.insert(rows, string.format("%s (%s): on %d, false-off %d%s | off %d, missed %d%s", track.id, route.kind, onN, #onFail,
			if #onFail > 0 then " [" .. table.concat(onFail, "; ", 1, math.min(#onFail, 5)) .. "]" else "",
			offN, #offMiss, if #offMiss > 0 then " [" .. table.concat(offMiss, "; ", 1, math.min(#offMiss, 4)) .. "]" else ""))
	end
	table.sort(rows)
	-- grace: a racer outside the corridor goes back only after Grace s
	local r = { joined = true }
	local fakeRoute = { kind = "Ground", closed = false, pts = { Vector3.new(0, 0, 0), Vector3.new(100, 0, 0) } }
	local far = Vector3.new(50, 2, O.GroundSide + 20)
	local a1 = Referee.offPath(fakeRoute, r, far, 10)
	local a2 = Referee.offPath(fakeRoute, r, far, 10 + O.Grace * 0.5)
	local a3 = Referee.offPath(fakeRoute, r, far, 10 + O.Grace + 0.01)
	local back = Referee.offPath(fakeRoute, r, Vector3.new(50, 2, 0), 11)
	table.insert(rows, string.format("grace (joined racer): t0 %s, t0+%.2f %s, t0+%.2f %s, back on the line %s", tostring(a1), O.Grace * 0.5, tostring(a2), O.Grace + 0.01, tostring(a3), tostring(back)))
	-- a racer starting on a verge grid: nothing until they reach the route, then the rule runs
	local g = {}
	local s1 = Referee.offPath(fakeRoute, g, far, 20)
	local s2 = Referee.offPath(fakeRoute, g, far, 25)
	local s3 = Referee.offPath(fakeRoute, g, Vector3.new(50, 2, 0), 26)
	local s4 = Referee.offPath(fakeRoute, g, far, 27)
	local s5 = Referee.offPath(fakeRoute, g, far, 27 + O.Grace + 0.01)
	table.insert(rows, string.format("verge grid: off the line 5 s %s / %s, joins %s (joined %s), then wide %s, after grace %s", tostring(s1), tostring(s2), tostring(s3), tostring(g.joined), tostring(s4), tostring(s5)))
	table.insert(out, string.format("TOTAL on-route points %d, false off %d | off points %d, missed %d", totals.onPts, totals.onFail, totals.offPts, totals.offMiss))
	for _, row in rows do
		table.insert(out, row)
	end
	return table.concat(out, "\n")
end
