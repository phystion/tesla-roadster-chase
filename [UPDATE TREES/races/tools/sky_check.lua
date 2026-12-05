-- tools/sky_check.lua (sky agent): code checks of the sky tracks (src, through the harness), no play test.
--   loadstring(HS:GetAsync(BASE .. "tools/sky_check.lua", true))()(id, { "resolve", "jumps", "pads" })
-- resolve: the data contract (8 grid slots on the road, checkpoints on the road and in order, respawns on the road,
--          the line last, close error, killY under every pad, bounds round everything)
-- jumps:   every gap flown with the car's gravity (90) from the kicker's lip at 70..243 studs/s: where it lands,
--          the speed into the landing surface, and the slowest speed that clears
-- pads:    TrackKit/Catch.verify against finer falls than the pads were made from, plus faster / wider ones
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"
local Y = Vector3.yAxis

return function(id: string, what: { string })
	local H = loadstring(HS:GetAsync(BASE .. "tools/sky_harness.lua", true))()
	local TK = H.load("ReplicatedStorage/Shared/Race/TrackKit")
	local Spine = H.load("ReplicatedStorage/Shared/Race/TrackKit/Spine")
	local Catch = H.load("ReplicatedStorage/Shared/Race/TrackKit/Catch")
	local FC = H.load("ReplicatedStorage/Shared/Race/FeatureConfig")
	local track = H.load("ReplicatedStorage/Shared/Race/Tracks/" .. id)
	TK.clearCache(id)
	local R = TK.resolve(track)
	local I = TK.internal(track)
	local sp = I.sp
	local out = { "== " .. id .. " (" .. tostring(R.name) .. ")" }
	local function add(s)
		table.insert(out, s)
	end
	local want = {}
	for _, w in what do
		want[w] = true
	end

	if want.resolve then
		local problems = {}
		local function bad(s)
			table.insert(problems, s)
		end
		if #R.grid ~= 8 then
			bad("grid has " .. #R.grid)
		end
		if type(R.order) ~= "number" or R.order % 2 ~= 1 or R.order < 1 or R.order > 15 then
			bad("order " .. tostring(R.order))
		end
		if string.sub(R.id, 1, 3) ~= "Sky" or R.kind ~= "Sky" or R.allowFly ~= true then
			bad("id / kind / allowFly")
		end
		if #R.cps < 4 then
			bad("only " .. #R.cps .. " checkpoints")
		end
		local params = RaycastParams.new()
		-- every grid slot / gate / respawn on the road surface (the spine says road there, and the point is on it)
		-- on the road surface: matched by distance along the route when known (s), else to the nearest station
		local function onRoad(cf: CFrame, what2: string, sAlong: number?)
			local bi
			if sAlong then
				bi = Spine.indexAt(sp, sAlong)
			else
				local best = math.huge
				for k, a in sp.stations do
					local d = (a.p - cf.Position).Magnitude
					if d < best then
						best, bi = d, k
					end
				end
			end
			local a = sp.stations[bi]
			local b = sp.stations[math.min(bi + 1, #sp.stations)]
			local seg = b.p - a.p
			local k = if seg.Magnitude > 1e-6 then math.clamp((cf.Position - a.p):Dot(seg) / seg:Dot(seg), 0, 1) else 0
			local c = a.p:Lerp(b.p, k)
			local off = cf.Position - c
			local lateral = math.abs(off:Dot(a.r))
			local vertical = math.abs(off:Dot(a.u))
			local w = a.w + (b.w - a.w) * k
			if lateral > w / 2 - 3 or vertical > 0.3 or b.q ~= "road" then
				bad(string.format("%s off the road (lateral %.1f, vertical %.2f, %s)", what2, lateral, vertical, b.q))
			end
		end
		for k, g in R.grid do
			onRoad(g, "grid " .. k)
		end
		local lastS = -math.huge
		for k, c in R.cps do
			onRoad(c.cf, "cp " .. k, c.s)
			onRoad(c.respawn, "respawn " .. k, if c.s then c.s + (c.respawn.Position - c.cf.Position).Magnitude else nil)
			if c.s and c.s <= lastS then
				bad("cp " .. k .. " out of order")
			end
			lastS = c.s or lastS
			if c.size.Y < 40 or c.size.X < 28 + 6 then
				bad("cp " .. k .. " box " .. tostring(c.size))
			end
		end
		local lineS = R.cps[#R.cps].s
		local expectLine = if sp.closed then sp.length else sp.length - sp.runout
		if math.abs(lineS - expectLine) > 0.5 then
			bad("last cp is not the line")
		end
		local minTop = math.huge
		for _, pd in I.pads do
			minTop = math.min(minTop, pd[5])
		end
		if not R.killY or R.killY >= minTop then
			bad("killY " .. tostring(R.killY) .. " vs lowest pad " .. minTop)
		end
		-- no catch box may reach the road (a racer on the road must never count as fallen)
		for _, a in sp.stations do
			if a.q ~= "air" then
				for _, lat in { -0.5, 0, 0.5 } do
					local p = a.p + a.r * (lat * a.w) + a.u * 2
					if TK.inCatch(R, p) then
						bad(string.format("road at s %.0f inside a catch box", a.s))
						break
					end
				end
			end
		end
		if track.road.pads then
			local fresh = Catch.compute(sp)
			local same = #fresh == #track.road.pads
			for k2 = 1, math.min(#fresh, #track.road.pads) do
				for c2 = 1, 5 do
					if math.abs(fresh[k2][c2] - track.road.pads[k2][c2]) > 0.01 then
						same = false
					end
				end
			end
			if not same then
				bad("baked pads are stale (re-run tools/sky_bake.lua)")
			end
		end
		local bmin, bmax = R.bounds.min, R.bounds.max
		for _, a in sp.stations do
			local p = a.p
			if p.X < bmin.X or p.Y < bmin.Y or p.Z < bmin.Z or p.X > bmax.X or p.Y > bmax.Y or p.Z > bmax.Z then
				bad("bounds miss a station")
				break
			end
		end
		local gaps = {}
		for k = 2, #R.cps do
			table.insert(gaps, math.floor((R.cps[k].s or 0) - (R.cps[k - 1].s or 0)))
		end
		add(string.format("resolve: laps %d, length %.0f, %d cps (spacing %s), %d catch boxes, killY %.0f, close %s, y %.0f..%.0f -> %s",
			R.laps, R.length, #R.cps, table.concat(gaps, "/"), #R.catch, R.killY or -1,
			if sp.closed then string.format("%.4f studs %.4f deg", sp.closeError or -1, sp.headingError or -1) else "sprint",
			bmin.Y, bmax.Y, if #problems == 0 then "OK" else ("PROBLEMS: " .. table.concat(problems, "; "))))
	end

	if want.jumps then
		local g = FC.Gravity
		local F = FC.Float
		local floats = {}
		for _, f in R.features do
			if f.kind == "Float" then
				table.insert(floats, f)
			end
		end
		for _, w in sp.warnings or {} do
			add("WARNING " .. w)
		end
		for gi, gp in sp.gaps do
			-- the landing surface (relative to the road before the gap) a distance x past the lip: the road, plus the
			-- landing wedge on it if there is one
			local function landY(x: number): (number, number)
				local s = gp.s0 + x
				local y0 = Spine.cframeAt(sp, s).Position.Y - gp.p0.Y
				local y1 = Spine.cframeAt(sp, s + 1).Position.Y - gp.p0.Y
				local y, slope = y0, y1 - y0
				if gp.land and x - gp.G <= gp.land[1] then
					y += gp.land[2] * (1 - (x - gp.G) / gp.land[1])
					slope -= gp.land[2] / gp.land[1]
				end
				return y, slope
			end
			local hk = if gp.kick then gp.kick[2] else 0
			local th = if gp.kick then math.atan2(gp.kick[2], gp.kick[1]) else 0
			local rows = {}
			local clear = nil
			local floated = false
			for _, v0 in { 60, 70, 80, 90, 100, 120, 140, 162, 180, 210, 243 } do
				local v = math.sqrt(math.max(v0 * v0 - 2 * g * hk, 1)) -- up the kicker it loses a little to gravity
				local vx, vy = v * math.cos(th), v * math.sin(th)
				local x, y, t = 0, hk, 0
				local dt = 1 / 240
				local result, fell = nil, false
				local k = 0 -- the float zone's ease (FeatureConfig.Float.Ease)
				while t < 8 do
					t += dt
					-- inside a float zone: Float.Gravity of the car's gravity, minus the zone's lift
					local world = gp.p0 + gp.f * x + Y * y
					local inside, lift = false, 0
					for _, f in floats do
						local lp = f.cf:PointToObjectSpace(world)
						local h = f.size / 2
						if math.abs(lp.X) <= h.X and math.abs(lp.Y) <= h.Y and math.abs(lp.Z) <= h.Z then
							inside, lift = true, math.max(lift, f.lift or 0)
						end
					end
					k = math.clamp(k + (if inside then dt else -dt) / F.Ease, 0, 1)
					local up = (g * (1 - F.Gravity) + lift) * k
					if vy > F.MaxRise then
						up = math.min(up, g * (1 - F.Gravity) * k)
					end
					if inside then
						floated = true
					end
					local px, py = x, y
					x += vx * dt
					vy += (up - g) * dt
					y += vy * dt
					if x >= gp.G then
						local ly, slope = landY(x)
						if y <= ly then
							if px < gp.G then
								local ey = landY(gp.G)
								if py < ey - 0.01 then
									fell = true -- hit the landing's face
									break
								end
							end
							local n = Vector3.new(-slope, 1, 0).Unit
							result = { x = x, vn = math.abs(Vector3.new(vx, vy, 0):Dot(n)) }
							break
						end
					elseif y < -gp.drop - 60 then
						fell = true
						break
					end
				end
				if result then
					clear = clear or v0
					table.insert(rows, string.format("%d:%.0f@%.0f", v0, result.vn, result.x - gp.G))
				else
					table.insert(rows, v0 .. ":FALL")
				end
				local _ = fell
			end
			add(string.format("jump %d: gap %d drop %d kicker %s%s -> clears from %s studs/s; speed into the road @ studs past the edge: %s",
				gi, gp.G, gp.drop, if gp.kick then (gp.kick[1] .. "x" .. gp.kick[2]) else "none", if floated then " (float zone)" else "", tostring(clear), table.concat(rows, " ")))
		end
		if #sp.gaps == 0 then
			add("jumps: none")
		end
	end

	if want.pads then
		local t0 = os.clock()
		local m1, n1 = Catch.verify(sp, I.pads, { speeds = { 25, 50, 75, 100, 125, 150, 175, 190 }, angles = { 0, 5, 10, 15, 20 }, step = 7 })
		local m2, n2 = Catch.verify(sp, I.pads, { speeds = { 210, 230, 245 }, angles = { 0, 10, 20, 30, 40 }, step = 10 })
		local area = 0
		for _, pd in I.pads do
			area += (pd[3] - pd[1]) * (pd[4] - pd[2])
		end
		add(string.format("pads: %d (%.2fM sq studs); falls in the pads' range (<=190 studs/s, <=20 deg off the road, every 7 studs): %d of %d caught (%.2f%%); faster / wider (210-245, up to 40 deg): %.1f%% caught, the rest fall to killY (%.0f ms)",
			#I.pads, area / 1e6, n1 - m1, n1, 100 * (n1 - m1) / math.max(n1, 1), 100 * (n2 - m2) / math.max(n2, 1), (os.clock() - t0) * 1000))
	end
	return table.concat(out, "\n")
end
