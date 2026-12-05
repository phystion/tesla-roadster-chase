-- city2/90_check.lua: read-only checks of what the builders laid (creates nothing in the place).
--   "road":    every chain sampled every 10 studs on its centre line and both lane edges: a hard surface within 0.25 of
--              the designed level, nothing in a car's way (a box 8 wide, 5 tall, from 1.2 above the road), walls beside it.
--   "net":     the copy's RoadNetwork loads; nodes / edges; a path from Downtown (D1) to the Bayline's last node; the
--              world bounds.
--   "traffic": Traffic.build on the copy's own ChaseConfig / RoadNetwork / Traffic sources: cars, tours, dropped tours.
--   "count":   parts / instances: Workspace, and each of this plan's folders.
-- (2026-11-21, for map-expansion/90_check.lua: C.roadTol / C.carBox set the level tolerance and the car's box (0.25,
-- 8 x 5 x 9); "net" prints the Bayline's own lines only for a layout that has its West Gate, W.EndX.)
local C, mode, only = ...
local W = C.world()
local V3 = Vector3.new
local map = C.map
local out = {}
local function say(fmt, ...) table.insert(out, string.format(fmt, ...)) end

if mode == "road" then
	local down = RaycastParams.new()
	down.FilterType = Enum.RaycastFilterType.Include
	down.FilterDescendantsInstances = { map }
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { map, workspace.Terrain }
	local sumLen, sumSamples, sumBad, sumBlocked, worstAll = 0, 0, 0, 0, 0
	for _, ch in W.Chains do
		if only and only ~= ch.name and only ~= (ch.root or "Bayline") then continue end
		local samples, bad, blocked, worst = 0, 0, 0, 0
		local notes = {}
		local dist = 0
		local rootF = map.Roads:FindFirstChild(ch.root or "Bayline")
		local ownFolder = rootF and rootF:FindFirstChild(ch.name)
		local total = 0
		for i = 1, #ch.pts - 1 do total += (ch.pts[i + 1] - ch.pts[i]).Magnitude end
		for i = 1, #ch.pts - 1 do
			local a, b = ch.pts[i], ch.pts[i + 1]
			local len = (b - a).Magnitude
			local dir = (b - a).Unit
			local right = V3(dir.X, 0, dir.Z).Unit:Cross(Vector3.yAxis)
			local d = math.ceil(dist / 10) * 10 - dist
			while d < len do
				local at = dist + d
				local wHere = if ch.widths then math.min(ch.widths[i], ch.widths[i + 1]) else ch.width
				local side = math.min(30, wHere / 2 - 4)
				if at >= (ch.trim0 or 0) + 4 and at <= total - (ch.trim1 or 0) - 4 then
					local c = a + dir * d
					local want = c.Y + W.TOP
					for _, s in { -side, 0, side } do
						samples += 1
						local p = c + right * s
						local r = workspace:Raycast(V3(p.X, want + 6, p.Z), V3(0, -14, 0), down)
						local err = if r then math.abs(r.Position.Y - want) else 99
						if err > worst and err < 99 then worst = err end
						-- (a climbing hairpin's deck twists: its surface 14 studs across is up to ~0.7 off the centre line's level)
						if err > (if ch.bench then 0.8 else C.roadTol or 0.25) then
							bad += 1
							if #notes < 8 then table.insert(notes, ("surface at %.0f studs, %+d across: %s"):format(at, s, if r then ("%.2f off (%s)"):format(r.Position.Y - want, r.Instance:GetFullName()) else "none")) end
						end
					end
					-- a car's box over the centre line and over each carriageway
					for _, s in { -side / 2, side / 2 } do
						local p = c + right * s + V3(0, W.TOP + 1.2 + 2.5, 0)
						local cf = CFrame.lookAt(p, p + dir)
						local hits = workspace:GetPartBoundsInBox(cf, C.carBox or V3(8, 5, 9), op)
						for _, h in hits do
							if h.CanCollide and h ~= workspace.Terrain and not (ownFolder and h.Parent == ownFolder and (h.Name == "Deck" or h.Name == "EndPad")) then
								blocked += 1
								if #notes < 8 then table.insert(notes, ("in the way at %.0f studs, %+d across: %s"):format(at, s, h:GetFullName())) end
								break
							end
						end
					end
				end
				d += 10
			end
			dist += len
		end
		sumLen += dist; sumSamples += samples; sumBad += bad; sumBlocked += blocked
		if bad > 0 or blocked > 0 then
			say("%s: %.0f studs, %d surface samples: %d off level, %d car boxes blocked", ch.name, dist, samples, bad, blocked)
			for _, n in notes do say("  %s", n) end
		end
		worstAll = math.max(worstAll, worst)
	end
	say("%d chains, %.0f studs, %d surface samples: %d off level (worst within tolerance %.2f), %d car boxes blocked", #W.Chains, sumLen, sumSamples, sumBad, worstAll, sumBlocked)
	-- terrain through the deck: a ray from above that meets terrain higher than the road's top
	local tp = RaycastParams.new()
	tp.FilterType = Enum.RaycastFilterType.Include
	tp.FilterDescendantsInstances = { workspace.Terrain }
	local poke, n = 0, 0
	for _, ch in W.Chains do
		for i = 1, #ch.pts - 1 do
			if ch.tunnel and i >= ch.tunnel.i0 and i < ch.tunnel.i1 then continue end
			local a, b = ch.pts[i], ch.pts[i + 1]
			for u = 0.1, 0.9, 0.2 do
				local c = a:Lerp(b, u)
				local right = V3(b.X - a.X, 0, b.Z - a.Z).Unit:Cross(Vector3.yAxis)
				local wq = (if ch.widths then math.min(ch.widths[i], ch.widths[i + 1]) else ch.width) / 2 - 5
				for _, s in { -wq, -wq / 3, wq / 3, wq } do
					n += 1
					local p = c + right * s
					local r = workspace:Raycast(V3(p.X, c.Y + 30, p.Z), V3(0, -40, 0), tp)
					if r and r.Position.Y > c.Y + W.TOP - 0.05 then poke += 1 end
				end
			end
		end
	end
	say("terrain above the road's surface at %d of %d points outside the tunnel", poke, n)
elseif mode == "net" then
	local RN = require(game.ReplicatedStorage.Shared.RoadNetwork:Clone())
	local nodes = 0
	for _ in RN.Nodes do nodes += 1 end
	say("RoadNetwork loads: %d nodes, %d edges; WorldBounds max %s", nodes, #RN.Edges, tostring(RN.WorldBounds.max))
	local reach, noPath, farthest, farLen = 0, {}, nil, 0
	local seen = {}
	for _, ch in W.Chains do
		for _, nm in { ch.nodes[1], ch.nodes[#ch.nodes] } do
			if seen[nm] then continue end
			seen[nm] = true
			local path, back = RN.path("D1", nm), RN.path(nm, "D1")
			if path and back then
				reach += 1
				local len = 0
				for i = 2, #path do len += (RN.Nodes[path[i]] - RN.Nodes[path[i - 1]]).Magnitude end
				if len > farLen then farthest, farLen = nm, len end
			else
				table.insert(noPath, nm)
			end
		end
	end
	say("paths from Downtown (D1) and back: %d chain ends reached, %d not (%s); the farthest is %s: %.0f studs (%.0f s at 190 studs/s, %.0f s at 120)", reach, #noPath, table.concat(noPath, " "), tostring(farthest), farLen, farLen / 190, farLen / 120)
	if W.EndX then
		local e = RN.edgeBetween(W.Chains[1].nodes[1], W.Chains[1].nodes[2])
		say("the Bayline's first edge: kind %s, lanes %s, width %s, traffic %s; CO_HS is a %s junction", e.kind, tostring(e.lanes), tostring(e.width), tostring(e.traffic), tostring(RN.highwayJunction("CO_HS")))
	end
	local sig, stop, none = 0, 0, 0
	for jn in seen do
		for _, a in RN.Adjacency[jn] or {} do
			local c = RN.approachControl(jn, a.node)
			if c == "signal" then sig += 1 elseif c == "stop" then stop += 1 else none += 1 end
		end
	end
	say("approaches into this plan's junctions: %d under lights, %d under a stop rule, %d free", sig, stop, none)
	if W.EndX then
		local route = RN.route(V3(100, 0, 140), V3(W.EndX - 20, 0, W.AxisZ))
		say("route from Downtown (100, 140) to the West Gate: %d points, ends %.0f studs from it", #route, (route[#route] - V3(W.EndX - 20, route[#route].Y, W.AxisZ)).Magnitude)
	end
elseif mode == "traffic" then
	local Shared = game.ReplicatedStorage.Shared
	local function load(name: string, deps: { [string]: any })
		local fn, err = loadstring(Shared[name].Source, "=" .. name)
		assert(fn, err)
		local fakeScript = { Parent = { WaitForChild = function(_, n) return { __fake = n } end } }
		setfenv(fn, setmetatable({
			script = fakeScript,
			require = function(m)
				if type(m) == "table" and m.__fake then
					-- (anything not passed in is the copy's own module, as it is)
					return deps[m.__fake] or require(Shared[m.__fake])
				end
				return require(m)
			end,
		}, { __index = getfenv(0) }))
		return fn()
	end
	local ChaseConfig = load("ChaseConfig", {})
	local RN = load("RoadNetwork", {})
	local Traffic = load("Traffic", { ChaseConfig = ChaseConfig, RoadNetwork = RN })
	local _, info = Traffic.build(RN)
	say("Traffic.build on the copy's network: %d cars (%s express), %d tours, %d dropped (empty) tours, %.2f s", info.cars, tostring(info.expressCars), info.tours, info.dropped or -1, info.seconds or 0)
	local dbg = Traffic.lastDebug
	if dbg then
		for ti, d in dbg.drops do
			local reasons = {}
			for r, n in d.why do table.insert(reasons, r .. " x" .. n) end
			say("  EMPTY tour %d: %.0f lane studs: %s", ti, d.len, table.concat(reasons, "; "))
		end
	end
elseif mode == "count" then
	local function count(inst: Instance): (number, number)
		local p, n = 0, 0
		for _, d in inst:GetDescendants() do
			n += 1
			if d:IsA("BasePart") then p += 1 end
		end
		return p, n
	end
	local wp, wn = count(workspace)
	say("Workspace: %d parts, %d instances (this copy before City 2: 35,916 / 72,941)", wp, wn)
	for _, path in { "Roads/Bayline", "Roads/City2", "CityStunts/BaylineTunnel", "City2Land" } do
		local inst: Instance? = map
		for _, seg in string.split(path, "/") do inst = inst and inst:FindFirstChild(seg) end
		if inst then
			local p, n = count(inst)
			local parts, lights, guis = C.count(inst)
			say("  Map.%s: %d parts, %d instances, %d lights, %d SurfaceGuis", string.gsub(path, "/", "."), p, n + 1, lights, guis)
		end
	end
	local r = game:GetService("ServerStorage"):FindFirstChild("City2Removed")
	if r then
		local p, n = count(r)
		say("  ServerStorage.City2Removed: %d parts, %d instances (taken out of the bed)", p, n)
	end
else
	error("mode?")
end
return table.concat(out, "\n")
