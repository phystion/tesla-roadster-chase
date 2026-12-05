-- world_check.lua (heist copy, WORLD agent): code checks of everything WORLD built (edit mode, nothing changed).
--   1 tokens / rings / spots clear of geometry (and tokens over something, rings with room to fly through)
--   2 every sky deck's top is what a downward ray (the wheels' ray: RespectCanCollide, CanQuery) finds first
--   3 every talk spot reachable on foot from outside (PathfindingService, agent 2 x 5), doors wide enough
--   4 z-fighting: no face of ours lies in a map face's plane (or another of ours) over a shared area
--   5 nothing low stands on a road / traffic lane (Shared.RoadNetwork), nothing in the air within 12 over one
-- Usage: loadstring(HS:GetAsync(".../tools/world_check.lua", true))()({ only = { "tokens", "decks", "foot", "z", "roads" } })
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local PFS = game:GetService("PathfindingService")

local function fresh(m: Instance): any
	local c = m:Clone()
	c.Parent = SS
	local ok, v = pcall(require, c)
	c:Destroy()
	assert(ok, "require failed: " .. tostring(v))
	return v
end

return function(opts: any?): string
	opts = opts or {}
	local want = function(k: string): boolean
		return opts.only == nil or table.find(opts.only, k) ~= nil
	end
	local P = fresh(RS.Shared.Missions.Places)
	local root = workspace.Map:FindFirstChild("Missions")
	assert(root, "Map.Missions not built")
	local out = {}
	local function say(s: string)
		table.insert(out, s)
	end

	-- ours: everything under Map.Missions plus what the builder put inside buildings (room walls: WorldId, no
	-- WorldWas); mods: the shops' changed bodies / windows (WorldWas)
	local ours: { BasePart } = {}
	local mods = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(ours, d)
		end
	end
	for _, d in workspace.Map:GetDescendants() do
		if d:IsA("BasePart") and not d:IsDescendantOf(root) and d:GetAttribute("WorldId") ~= nil then
			if d:GetAttribute("WorldWas") ~= nil then
				table.insert(mods, d)
			else
				table.insert(ours, d)
			end
		end
	end

	local solid = OverlapParams.new()
	solid.RespectCanCollide = true
	-- true geometry (GetPartsInPart on a temporary box), not bounding boxes: a wedge's empty half is empty
	local probe = Instance.new("Part")
	probe.Anchored = true
	probe.CanCollide = false
	probe.CanQuery = false
	probe.CanTouch = false
	probe.Transparency = 1
	probe.Name = "_WorldCheckProbe"
	local function blockers(cf: CFrame, size: Vector3, ignore: { Instance }?): { BasePart }
		solid.FilterType = Enum.RaycastFilterType.Exclude
		solid.FilterDescendantsInstances = ignore or {}
		probe.Size = size
		probe.CFrame = cf
		probe.Parent = workspace
		local hits = workspace:GetPartsInPart(probe, solid)
		probe.Parent = nil
		return hits
	end
	local propsIgnore: { Instance } = {}
	local rayP = RaycastParams.new()
	rayP.RespectCanCollide = true
	rayP.IgnoreWater = true

	------------------------------------------------------------------------------------------------------------------
	if want("tokens") then
		say("1) clear of geometry")
		-- (a person's own desk standing in a zone is fine: our props are left out of the zone / finish tests)
		propsIgnore = {}
		for _, d in root:GetDescendants() do
			if d:IsA("Model") and d:GetAttribute("WorldProp") then
				table.insert(propsIgnore, d)
			end
		end
		local bad = 0
		local n = 0
		for id, c in P.Courses do
			for i, p in c.points do
				n += 1
				if c.kind == "rings" then
					local nextP = c.points[i + 1] or (p + (p - c.points[i - 1]))
					local normal = (nextP - p).Unit
					local r = (c.ringRadius or 14) + 4 -- the inner radius plus half a car
					local frame = CFrame.lookAt(p, p + normal)
					local hits = blockers(frame, Vector3.new(2 * r, 2 * r, 12))
					local names = {}
					for _, h in hits do
						table.insert(names, h:GetFullName())
					end
					-- rays through the disc along the ring's axis
					local rayHits = 0
					for a = 0, 330, 30 do
						for _, rr in { 0, 0.5, 1 } do
							local off = frame:VectorToWorldSpace(Vector3.new(math.cos(math.rad(a)) * r * rr, math.sin(math.rad(a)) * r * rr, 0))
							if workspace:Raycast(p + off - normal * 20, normal * 40, rayP) then
								rayHits += 1
							end
						end
					end
					if #hits > 0 or rayHits > 0 then
						bad += 1
						say(string.format("  %s ring %d BLOCKED: %d parts in its box (%s), %d/36 rays through it hit", id, i, #hits, table.concat(names, ", "), rayHits))
					end
				else
					local hits = blockers(CFrame.new(p), Vector3.new(4, 4, 4))
					local down = workspace:Raycast(p, Vector3.new(0, -60, 0), rayP)
					local over = if down then p.Y - down.Position.Y else math.huge
					if #hits > 0 then
						bad += 1
						local names = {}
						for _, h in hits do
							table.insert(names, h:GetFullName())
						end
						say(string.format("  %s token %d INSIDE geometry: %s", id, i, table.concat(names, ", ")))
					end
					say(string.format("  %s token %d at (%.0f, %.1f, %.0f): %.1f over %s", id, i, p.X, p.Y, p.Z, over,
						if down then down.Instance:GetFullName() else "nothing"))
				end
			end
			if c.finish then
				local hits = blockers(c.finish.cf * CFrame.new(0, 1, 0), c.finish.size - Vector3.new(1, 4, 1), propsIgnore)
				if #hits > 0 then
					bad += 1
					say(string.format("  %s finish box has %d parts inside", id, #hits))
				end
			end
		end
		for id, s in P.Spots do
			local body = s.cf * CFrame.new(0, 2.7, 0)
			local hits = blockers(body, Vector3.new(2.2, 5, 2.2))
			local floor = workspace:Raycast(s.cf.Position + Vector3.new(0, 1, 0), Vector3.new(0, -3, 0), rayP)
			local fd = if floor then 1 - floor.Distance else -99
			local names = {}
			for _, h in hits do
				table.insert(names, h:GetFullName())
			end
			local ok = #hits == 0 and floor ~= nil and math.abs(fd) < 0.3
			if not ok then
				bad += 1
			end
			say(string.format("  %s %s: body box %s, floor %s (feet %.2f off it)", id, ok and "ok" or "PROBLEM",
				#hits == 0 and "clear" or ("hits " .. table.concat(names, ", ")), floor and floor.Instance:GetFullName() or "NONE", fd))
		end
		for id, z in P.Zones do
			-- a zone must hold a car: its bottom 6 must be free over most of it. A zone on existing ground (the Home lot)
			-- has its own furniture (lamp posts, kerbs, a sign): there the test is the share of the floor where a car
			-- fits (5 x 4 x 5 boxes every 6 studs, 1.5 .. 5.5 over its floor), at least 90 %
			local hits = blockers(z.cf * CFrame.new(0, -z.size.Y / 2 + 4, 0), Vector3.new(z.size.X - 4, 5, z.size.Z - 4), propsIgnore)
			local names = {}
			for _, h in hits do
				local nm = string.gsub(h:GetFullName(), "^Workspace%.Map%.", "")
				names[nm] = (names[nm] or 0) + 1
			end
			local list = {}
			for nm, c in names do
				table.insert(list, if c > 1 then nm .. " x" .. c else nm)
			end
			table.sort(list)
			local free, total = 0, 0
			for gx = -z.size.X / 2 + 3, z.size.X / 2 - 3, 6 do
				for gz = -z.size.Z / 2 + 3, z.size.Z / 2 - 3, 6 do
					total += 1
					if #blockers(z.cf * CFrame.new(gx, -z.size.Y / 2 + 3.5, gz), Vector3.new(5, 4, 5), propsIgnore) == 0 then
						free += 1
					end
				end
			end
			local share = free / math.max(total, 1)
			local ok = #hits == 0 or share >= 0.9
			say(string.format("  %s: %d parts in its lower 5 studs%s; a car fits on %d / %d spots (%.0f %%) %s", id, #hits,
				if #hits > 0 then " (" .. table.concat(list, ", ") .. ")" else " (clear)", free, total, share * 100, if ok then "ok" else "PROBLEM"))
			if not ok then
				bad += 1
			end
		end
		local nSpots, nZones = 0, 0
		for _ in P.Spots do
			nSpots += 1
		end
		for _ in P.Zones do
			nZones += 1
		end
		say(string.format("  -> %d points + %d spots + %d zones checked, %d problems", n, nSpots, nZones, bad))
	end

	------------------------------------------------------------------------------------------------------------------
	if want("decks") then
		say("2) deck tops seen by a downward ray")
		local decks, rays, bad = 0, 0, 0
		for _, p in ours do
			if p.CanCollide and p.CanQuery and (p.Name == "Deck" or p.Name == "Helipad" or p.Name == "PadBase" or p.Name == "LookoutDeck" or p.Name == "Ramp") then
				decks += 1
				local cf, s = p.CFrame, p.Size
				local miss = 0
				for i = 0, 6 do
					for j = 0, 6 do
						local lx = (i / 6 - 0.5) * (s.X - 1)
						local lz = (j / 6 - 0.5) * (s.Z - 1)
						local o = cf * Vector3.new(lx, s.Y / 2 + 20, lz)
						local r = workspace:Raycast(o, Vector3.new(0, -40, 0), rayP)
						rays += 1
						if not r or (r.Instance ~= p and not (p.Name == "PadBase" and r.Instance.Name == "Helipad")) then
							miss += 1
						end
					end
				end
				if miss > 0 then
					bad += 1
					say(string.format("  %s: %d / 49 rays hit something else first", p:GetAttribute("WorldId") or p:GetFullName(), miss))
				end
			end
		end
		say(string.format("  -> %d driven surfaces, %d rays, %d with misses", decks, rays, bad))
	end

	------------------------------------------------------------------------------------------------------------------
	if want("foot") then
		say("3) spots reachable on foot")
		-- from a point outside each spot (where a player gets out of the car) to the spot
		local from = {
			spot_tuning = Vector3.new(-190, 0.5, 505), -- the apron, coming from the South road (v4: ROSA outside)
			spot_piercafe = Vector3.new(596, 6.1, 2737), -- the pier head deck west of the cafe
			spot_fishmarket = Vector3.new(2940, 0.5, 2200), -- the promenade east of the market (v4: MARV outside)
			spot_lighthouse = Vector3.new(2990, 49.8, 2532), -- where a car lands on the deck
			spot_alley = Vector3.new(287, 0.5, -215),
			spot_parking = Vector3.new(230, 28.5, -260),
			spot_showroom = Vector3.new(-20, 0.5, -680), -- the Venue plaza (v4: MARGO outside on it)
			spot_cornershop = Vector3.new(-206, 0.5, 1530), -- the Maple sidewalk
			spot_park = Vector3.new(36, 0.5, -95), -- the street side of the park
			spot_yard = Vector3.new(-490, 0.5, -900),
			spot_stuntpark = Vector3.new(960, 0.5, 520),
			spot_ravine = Vector3.new(-1080, 0.5, 70), -- beside the jump road
			spot_penthouse = Vector3.new(1262, 244.4, -470),
			spot_skydeck = Vector3.new(585, 300.1, -230),
			spot_boss = Vector3.new(578, 300.1, -212), -- where a car comes down off S6
			spot_cloudring = Vector3.new(1240, 150.1, 545),
		}
		local okN = 0
		for id, s in P.Spots do
			local a = from[id]
			if not a then
				continue
			end
			local path = PFS:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = false, WaypointSpacing = 4 })
			-- the goal: where a player stands to talk, in front of the person past their counter / stand (the first
			-- point 4.5 .. 12 in front with a free 4 x 5 x 4 box)
			local goal = s.cf.Position + Vector3.new(0, 0.1, 0) + s.cf.LookVector * 4.5
			for dist = 4.5, 12, 0.5 do
				local gp = s.cf.Position + s.cf.LookVector * dist
				if #blockers(CFrame.new(gp + Vector3.new(0, 2.8, 0)), Vector3.new(4, 5, 4)) == 0 then
					goal = gp + Vector3.new(0, 0.1, 0)
					break
				end
			end
			local ok, err = pcall(function()
				path:ComputeAsync(a, goal)
			end)
			local status = if ok then path.Status.Name else ("error " .. tostring(err))
			local wps = if ok and path.Status == Enum.PathStatus.Success then #path:GetWaypoints() else 0
			if status == "Success" then
				okN += 1
			end
			say(string.format("  %s: %s (%d waypoints)", id, status, wps))
		end
		say(string.format("  -> %d reachable", okN))
	end

	------------------------------------------------------------------------------------------------------------------
	if want("z") then
		say("4) coplanar overlapping faces (z-fighting)")
		local function faces(p: BasePart): { any }
			local t = {}
			if p:IsA("Part") and (p :: Part).Shape ~= Enum.PartType.Block then
				return t
			end
			if not p:IsA("Part") then
				return t -- wedges / meshes: skipped
			end
			local cf, s = p.CFrame, p.Size / 2
			for _, ax in { { Vector3.xAxis, s.X, s.Y, s.Z, "Y", "Z" }, { Vector3.yAxis, s.Y, s.X, s.Z, "X", "Z" }, { Vector3.zAxis, s.Z, s.X, s.Y, "X", "Y" } } do
				for _, sg in { 1, -1 } do
					local nL = ax[1] * sg
					local n = cf:VectorToWorldSpace(nL)
					local c = cf * (nL * ax[2])
					table.insert(t, { n = n, c = c, cf = cf, half = Vector2.new(ax[3], ax[4]), axis = ax })
				end
			end
			return t
		end
		-- overlap area of two coplanar faces (same normal), approximated in the first face's 2D frame by sampling
		local function overlap(f1: any, f2: any): number
			local count = 0
			local u = f1.cf:VectorToWorldSpace(if f1.axis[5] == "X" then Vector3.xAxis elseif f1.axis[5] == "Y" then Vector3.yAxis else Vector3.zAxis)
			local v = f1.cf:VectorToWorldSpace(if f1.axis[6] == "X" then Vector3.xAxis elseif f1.axis[6] == "Y" then Vector3.yAxis else Vector3.zAxis)
			local hu, hv = f1.half.X, f1.half.Y
			local N = 8
			for i = 0, N do
				for j = 0, N do
					local p = f1.c + u * ((i / N - 0.5) * 2 * hu * 0.98) + v * ((j / N - 0.5) * 2 * hv * 0.98)
					-- inside f2's rectangle?
					local u2 = f2.cf:VectorToWorldSpace(if f2.axis[5] == "X" then Vector3.xAxis elseif f2.axis[5] == "Y" then Vector3.yAxis else Vector3.zAxis)
					local v2 = f2.cf:VectorToWorldSpace(if f2.axis[6] == "X" then Vector3.xAxis elseif f2.axis[6] == "Y" then Vector3.yAxis else Vector3.zAxis)
					local d = p - f2.c
					if math.abs(d:Dot(u2)) <= f2.half.X and math.abs(d:Dot(v2)) <= f2.half.Y then
						count += 1
					end
				end
			end
			return count / ((N + 1) * (N + 1)) * (4 * hu * hv)
		end
		local near = OverlapParams.new()
		near.RespectCanCollide = false
		local pairsN, found = 0, 0
		local seen = {}
		local list = table.clone(ours)
		for _, m in mods do
			table.insert(list, m)
		end
		for _, p in list do
			if p.Transparency >= 1 then
				continue
			end
			local fs = faces(p)
			if #fs == 0 then
				continue
			end
			local others = workspace:GetPartBoundsInBox(p.CFrame, p.Size + Vector3.new(0.2, 0.2, 0.2), near)
			for _, o in others do
				if o == p or o.Transparency >= 1 or not o:IsA("BasePart") then
					continue
				end
				-- two parts of one Toolbox prop: the prop author's own construction (not ours to change)
				local function propOf(x: Instance): Instance?
					local cur = x.Parent
					while cur and cur ~= workspace do
						if cur:GetAttribute("WorldProp") then
							return cur
						end
						cur = cur.Parent
					end
					return nil
				end
				local pp = propOf(p)
				if pp and pp == propOf(o) then
					continue
				end
				local key = if p:GetDebugId() < o:GetDebugId() then p:GetDebugId() .. o:GetDebugId() else o:GetDebugId() .. p:GetDebugId()
				if seen[key] then
					continue
				end
				seen[key] = true
				pairsN += 1
				for _, f1 in fs do
					for _, f2 in faces(o) do
						if f1.n:Dot(f2.n) > 0.9995 and math.abs((f2.c - f1.c):Dot(f1.n)) < 0.03 then
							local a = overlap(f1, f2)
							if a > 0.05 then
								found += 1
								say(string.format("  %s  <->  %s : %.2f sq studs in one plane", p:GetAttribute("WorldId") or p:GetFullName(), o:GetAttribute("WorldId") or o:GetFullName(), a))
							end
						end
					end
				end
			end
		end
		say(string.format("  -> %d part pairs touching, %d coplanar overlaps", pairsN, found))
	end

	------------------------------------------------------------------------------------------------------------------
	if want("roads") then
		say("5) roads and traffic lanes")
		local RN = fresh(RS.Shared.RoadNetwork)
		local bad, checked = 0, 0
		local groupsSeen = {}
		for _, p in ours do
			-- one sample per part: its footprint corners and centre
			local cf, s = p.CFrame, p.Size / 2
			local bottom = p.Position.Y - p.Size.Y / 2
			for _, o in { Vector3.zero, Vector3.new(s.X, 0, s.Z), Vector3.new(-s.X, 0, s.Z), Vector3.new(s.X, 0, -s.Z), Vector3.new(-s.X, 0, -s.Z) } do
				local w = cf * o
				local q, _, _, e = RN.nearestOnRoad(Vector3.new(w.X, 0, w.Z))
				local flat = Vector3.new(q.X - w.X, 0, q.Z - w.Z).Magnitude
				local roadTop = q.Y + RN.ROAD_TOP
				checked += 1
				if flat < e.width / 2 + 1 and bottom < roadTop + 12 then
					bad += 1
					local g = p.Parent and p.Parent.Name or "?"
					if not groupsSeen[g .. p.Name] then
						groupsSeen[g .. p.Name] = true
						say(string.format("  %s (%s) is %.1f from %s's centre line (half width %.0f), its bottom %.1f over the road",
							p:GetAttribute("WorldId") or p:GetFullName(), g, flat, e.road, e.width / 2, bottom - roadTop))
					end
				end
			end
		end
		say(string.format("  -> %d footprint samples, %d on a road below 12 studs", checked, bad))
		-- the people: how far each stands from the nearest road's edge (traffic, cops and the GPS all use these roads)
		local near = {}
		for id, sp in P.Spots do
			local p = sp.cf.Position
			local q, _, _, e = RN.nearestOnRoad(Vector3.new(p.X, 0, p.Z))
			local edge = Vector3.new(q.X - p.X, 0, q.Z - p.Z).Magnitude - e.width / 2
			table.insert(near, { id = id, edge = edge, road = e.road, up = p.Y - q.Y })
		end
		table.sort(near, function(x, y) return x.edge < y.edge end)
		local t = {}
		for _, n in near do
			table.insert(t, string.format("%s %.0f%s", n.id, n.edge, if n.up > 12 then string.format(" (+%.0f up)", n.up) else ""))
		end
		say("  people, studs from the nearest road edge: " .. table.concat(t, ", "))
	end
	probe:Destroy()
	return table.concat(out, "\n")
end
