-- world_boss_shots.lua (heist copy, WORLD agent; edit mode, READ-ONLY): what the talk camera sees BEHIND a person at
-- candidate spots. The lenses come from the REAL TalkController.planShots (a clone, like TALK's talk_shots_check.lua:
-- same side pick, shot maths, wall pull-in, no-query blockers). Then a grid of rays goes through each shot's picture
-- (between the letterbox, y 0.78, and the panel's top, y -0.44 on PC) and every ray that gets past the people is sorted
-- by what it meets first within the streaming radius (1400 studs: a client has nothing further out):
--   sky / building (a RideWall building) / city (roads, trees, lamps, other map parts) / ground (terrain) /
--   water / deck (Map.Missions parts: the Sky Deck, pads) / prop (Map.Missions Toolbox props)
-- "halo" = only the rays round the face (screen distance < 0.42 from where the face lands, not on a person): what
-- sits right behind the head and shoulders.
-- Run:  local HS = game:GetService("HttpService")
--       return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/world_boss_shots.lua", true))()({
--         candidates = { { name = "A", x = 620, y = 300, z = -215, tx = 585, tz = -215 } }, arrive = Vector3.new(578, 300, -212) })
return function(opts)
	opts = opts or {}
	assert(game.Name == "heist.rbxl", "heist only")
	local SS = game:GetService("ServerStorage")
	local CS = game:GetService("CollectionService")
	local Y = Vector3.yAxis
	local tc = game.StarterPlayer.StarterPlayerScripts.Controllers.TalkController:Clone()
	tc.Parent = SS
	local okT, TC = pcall(require, tc)
	tc:Destroy()
	assert(okT, "TalkController: " .. tostring(TC))

	local map = workspace:FindFirstChild("Map")
	local missions = map and map:FindFirstChild("Missions")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map, workspace.Terrain }
	params.IgnoreWater = false
	local RANGE = opts.range or 1400
	local COLS, ROWS = opts.cols or 40, opts.rows or 24
	local aspect = opts.aspect or 16 / 9
	local top = opts.top or 0.72
	local yTop, yBottom = 1 - 2 * TC.Timing.FrameTop, 1 - 2 * top

	local rideCache: { [Instance]: boolean } = {}
	local function isBuilding(part: Instance): boolean
		local cur: Instance? = part
		local hit = false
		local seen = {}
		while cur and cur ~= map and cur ~= workspace do
			if rideCache[cur] ~= nil then
				hit = rideCache[cur]
				break
			end
			table.insert(seen, cur)
			if CS:HasTag(cur, "RideWall") then
				hit = true
				break
			end
			cur = cur.Parent
		end
		for _, s in seen do
			rideCache[s] = hit
		end
		return hit
	end

	local function classify(res: RaycastResult?): string
		if not res then
			return "sky"
		end
		local inst = res.Instance
		if inst == workspace.Terrain then
			return if res.Material == Enum.Material.Water then "water" else "ground"
		end
		if missions and inst:IsDescendantOf(missions) then
			local m = inst:FindFirstAncestorWhichIsA("Model")
			return if m and m:GetAttribute("WorldProp") then "prop" else "deck"
		end
		if isBuilding(inst) then
			return "building"
		end
		return "city"
	end

	-- the first hit that isn't see-through (the talk camera's own rule: Transparency >= 0.6 is glass / invisible)
	local function cast(from: Vector3, dir: Vector3): RaycastResult?
		local gone = 0
		local origin = from
		for _ = 1, 8 do
			local res = workspace:Raycast(origin, dir * (RANGE - gone), params)
			if not res then
				return nil
			end
			if res.Instance == workspace.Terrain or (res.Instance :: BasePart).Transparency < 0.6 then
				return res
			end
			gone += (res.Position - origin).Magnitude + 0.05
			origin = res.Position + dir * 0.05
			if gone >= RANGE then
				return nil
			end
		end
		return nil
	end

	-- a ray passes through a standing person (a vertical capsule round `base`, radius r, up to `h`)
	local function hitsPerson(o: Vector3, d: Vector3, base: Vector3, r: number, h: number): boolean
		for i = 1, 60 do
			local p = o + d * (i * 0.25)
			if p.Y >= base.Y - 0.2 and p.Y <= base.Y + h then
				local dx, dz = p.X - base.X, p.Z - base.Z
				if dx * dx + dz * dz < r * r then
					return true
				end
			end
		end
		return false
	end

	local KINDS = { "close", "medium", "two", "player" }
	local CATS = { "sky", "building", "city", "ground", "water", "deck", "prop" }
	local out = {}
	local summary = {}
	for _, c in opts.candidates or {} do
		local cf = CFrame.lookAt(Vector3.new(c.x, c.y, c.z), Vector3.new(c.tx, c.y, c.tz))
		local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z).Unit
		local face = cf.Position + Y * 4.15
		local list = {}
		TC.collectBlockers(face, TC.Timing.Blockers, list, nil)
		local cases = {}
		for _, a in opts.angles or { 0, 30, -30, 60, -60 } do
			table.insert(cases, { name = "foot" .. a, car = false, dist = 6, angle = a })
		end
		for _, a in opts.carAngles or { 0, 40, -40 } do
			table.insert(cases, { name = "car" .. a, car = true, dist = 11, angle = a })
		end
		if opts.arrive then
			local d = Vector3.new(opts.arrive.X - c.x, 0, opts.arrive.Z - c.z).Unit
			local a = math.deg(math.atan2(look:Cross(d).Y, look:Dot(d)))
			table.insert(cases, { name = string.format("arrive(%+.0f)", a), car = false, dist = 6, angle = a })
			table.insert(cases, { name = string.format("arriveCar(%+.0f)", a), car = true, dist = 11, angle = a })
		end
		table.insert(out, string.format("== %s at (%.1f, %.1f, %.1f) look (%.0f, %.0f), %d no-query parts near", c.name, c.x, c.y, c.z, c.tx, c.tz, #list))
		local agg = { n = 0, building = 0, haloBuilding = 0, haloSky = 0, deck = 0, usable = 0, shots = 0 }
		for _, case in cases do
			local plan = TC.planShots(cf, { npc = "boss", car = case.car, dist = case.dist, angle = case.angle, blockers = list, top = top, aspect = aspect })
			local rel = CFrame.fromAxisAngle(Y, math.rad(case.angle)):VectorToWorldSpace(look)
			local stand = cf.Position + rel * case.dist
			local head = stand + Y * (if case.car then 3.2 else 4.6)
			local cells = {}
			for _, kind in KINDS do
				local s = plan.shots[kind]
				agg.shots += 1
				if s.keep <= 0 or (plan.solo and (kind == "two" or kind == "player")) then
					table.insert(cells, kind .. " --")
					continue
				end
				agg.usable += 1
				local tanV = math.tan(math.rad(s.fov) / 2)
				local counts, halo, n, hn = {}, {}, 0, 0
				for _, k in CATS do
					counts[k] = 0
					halo[k] = 0
				end
				local o = s.cf.Position
				for i = 0, COLS - 1 do
					for j = 0, ROWS - 1 do
						local sx = -1 + (i + 0.5) * 2 / COLS
						local sy = yBottom + (j + 0.5) * (yTop - yBottom) / ROWS
						local d = s.cf:VectorToWorldSpace(Vector3.new(sx * tanV * aspect, sy * tanV, -1).Unit)
						-- the people in the picture: the person (x1.3 cast, ~4.9 tall) and you (on foot, or in the car)
						if hitsPerson(o, d, cf.Position, 1.35, 4.95) then
							continue
						end
						if not case.car and hitsPerson(o, d, head - Y * 4.6, 1.2, 5.2) then
							continue
						end
						local k = classify(cast(o, d))
						counts[k] += 1
						n += 1
						local dx, dy = sx - s.faceX, sy - s.faceY
						if kind ~= "player" and dx * dx * aspect * aspect + dy * dy < 0.42 * 0.42 then
							halo[k] += 1
							hn += 1
						end
					end
				end
				local function pct(t, k, nn)
					return if nn > 0 then math.floor(100 * t[k] / nn + 0.5) else 0
				end
				local bearing = (s.aim - s.cf.Position)
				local b = math.deg(math.atan2(-bearing.Z, bearing.X))
				table.insert(cells, string.format("%s %.2f b%+.0f sky%d bld%d city%d gnd%d wat%d deck%d prop%d | halo bld%d sky%d city%d",
					kind, s.keep, b, pct(counts, "sky", n), pct(counts, "building", n), pct(counts, "city", n), pct(counts, "ground", n),
					pct(counts, "water", n), pct(counts, "deck", n), pct(counts, "prop", n), pct(halo, "building", hn), pct(halo, "sky", hn), pct(halo, "city", hn)))
				if kind ~= "player" then
					agg.n += 1
					agg.building += counts.building / math.max(n, 1)
					agg.deck += counts.deck / math.max(n, 1)
					agg.haloBuilding += halo.building / math.max(hn, 1)
					agg.haloSky += halo.sky / math.max(hn, 1)
				end
			end
			table.insert(out, string.format("  %-15s %s side %+d", case.name, if plan.solo then "SOLO" else "    ", plan.side))
			for _, cl in cells do
				table.insert(out, "      " .. cl)
			end
		end
		local n = math.max(agg.n, 1)
		table.insert(summary, string.format("%s: usable %d/%d; on the person's shots (close/medium/two) buildings %d%% of the picture, deck %d%%; round the head buildings %d%%, sky %d%%",
			c.name, agg.usable, agg.shots, math.floor(100 * agg.building / n + 0.5), math.floor(100 * agg.deck / n + 0.5),
			math.floor(100 * agg.haloBuilding / n + 0.5), math.floor(100 * agg.haloSky / n + 0.5)))
	end
	table.insert(out, "SUMMARY")
	for _, s in summary do
		table.insert(out, "  " .. s)
	end
	return table.concat(out, "\n")
end
