-- world_spot_check.lua (heist copy, WORLD agent; edit mode, READ-ONLY): everything about a CANDIDATE talk spot before
-- it goes into Places: the ground, the room round the person, roads, a walk and a drive to them, and the talk camera's
-- shots there (the REAL TalkController.planShots on a clone, the same cases and lens test as TALK's
-- tools/talk_shots_check.lua, so the numbers compare 1:1; plus the shots from the side players really come from).
-- Run:  local HS = game:GetService("HttpService")
--       return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/world_spot_check.lua", true))()({
--         candidates = { { id = "rosa_out", npc = "rosa", x = -222, z = 508, tx = -170, tz = 528,
--                          walkFrom = Vector3.new(-190, 0.5, 530), driveFrom = Vector3.new(-160, 0.5, 535) } } })
-- Per candidate:
--   feet   the floor under the feet (ray down: RespectCanCollide, CanQuery), y given or found; flatness = the most any
--          of 8 points on a 3-stud ring differs from the feet (a person and a player standing there)
--   room   a 2.2 x 5 x 2.2 body box (true geometry, GetPartsInPart) clear, the talk spot 5 in front clear (4 x 5 x 4), and
--          every part (no-query visuals too) within 4 studs listed
--   road   studs from the nearest road's edge (Shared.RoadNetwork: traffic, cops and the GPS use these roads)
--   walk   PathfindingService (agent 2 x 5, no jumping) from walkFrom to the talk point (4.5 .. 12 in front: past a counter)
--   drive  PathfindingService (agent radius 4, height 5: a car) from driveFrom to a point 9..14 in front; the end must be
--          inside the car talk range (Rules.Talk.Car 24)
--   shots  planShots: you on foot 6 away at 0 / +-45 / +-90 / 180 degrees off their look, in a car 11 away at 0 / +-60,
--          and from walkFrom / driveFrom's side; per case: usable shots of 4 (2 when solo) and any lens inside a part
return function(opts)
	opts = opts or {}
	assert(game.Name == "heist.rbxl", "heist only")
	local SS = game:GetService("ServerStorage")
	local RS = game:GetService("ReplicatedStorage")
	local PFS = game:GetService("PathfindingService")
	local Y = Vector3.yAxis

	local function fresh(m: Instance): any
		local c = m:Clone()
		c.Parent = SS
		local ok, v = pcall(require, c)
		c:Destroy()
		assert(ok, "require failed: " .. tostring(v))
		return v
	end
	local TC = fresh(game.StarterPlayer.StarterPlayerScripts.Controllers.TalkController)
	local missions = RS.Shared.Missions:Clone()
	missions.Parent = SS
	local okK, Cast = pcall(require, missions.Cast)
	local okR, Rules = pcall(require, missions.Rules)
	missions:Destroy()
	local RN = fresh(RS.Shared.RoadNetwork)
	local carRange = if okR and Rules.Talk then Rules.Talk.Car else 24
	local footRange = if okR and Rules.Talk then Rules.Talk.Foot else 10

	local rayP = RaycastParams.new()
	rayP.RespectCanCollide = true
	rayP.IgnoreWater = false
	local solid = OverlapParams.new()
	solid.RespectCanCollide = true
	local probe = Instance.new("Part")
	probe.Anchored = true
	probe.CanCollide = false
	probe.CanQuery = false
	probe.CanTouch = false
	probe.Transparency = 1
	local function blockers(cf: CFrame, size: Vector3): { BasePart }
		probe.Size = size
		probe.CFrame = cf
		probe.Parent = workspace
		local hits = workspace:GetPartsInPart(probe, solid)
		probe.Parent = nil
		return hits
	end
	local function short(inst: Instance): string
		return (string.gsub(inst:GetFullName(), "^Workspace%.Map%.", ""))
	end
	-- every part near a point, CanQuery or not (a manual walk: spatial queries skip CanQuery-off parts)
	local all = {}
	for _, p in workspace:GetDescendants() do
		if p:IsA("BasePart") and not p:IsA("Terrain") and p.Transparency < 0.95 then
			table.insert(all, p)
		end
	end
	local function nearParts(pos: Vector3, r: number, y0: number, y1: number): { string }
		local out = {}
		for _, p in all do
			local cf, h = p.CFrame, p.Size / 2
			local ex = math.abs(cf.RightVector.X) * h.X + math.abs(cf.UpVector.X) * h.Y + math.abs(cf.LookVector.X) * h.Z
			local ey = math.abs(cf.RightVector.Y) * h.X + math.abs(cf.UpVector.Y) * h.Y + math.abs(cf.LookVector.Y) * h.Z
			local ez = math.abs(cf.RightVector.Z) * h.X + math.abs(cf.UpVector.Z) * h.Y + math.abs(cf.LookVector.Z) * h.Z
			local c = cf.Position
			if c.X + ex > pos.X - r and c.X - ex < pos.X + r and c.Z + ez > pos.Z - r and c.Z - ez < pos.Z + r
				and c.Y + ey > y0 and c.Y - ey < y1 then
				table.insert(out, string.format("%s%s", short(p), if p.CanCollide then "" else " (no collide)"))
			end
		end
		return out
	end
	local function floorAt(x: number, z: number, from: number): RaycastResult?
		return workspace:Raycast(Vector3.new(x, from, z), Vector3.new(0, -60, 0), rayP)
	end
	local function path(a: Vector3, b: Vector3, radius: number): (string, number, number)
		local p = PFS:CreatePath({ AgentRadius = radius, AgentHeight = 5, AgentCanJump = false, WaypointSpacing = 6 })
		local ok, err = pcall(function()
			p:ComputeAsync(a, b)
		end)
		if not ok then
			return "error " .. tostring(err), 0, 0
		end
		if p.Status ~= Enum.PathStatus.Success then
			return p.Status.Name, 0, 0
		end
		local wps = p:GetWaypoints()
		local len = 0
		for i = 2, #wps do
			len += (wps[i].Position - wps[i - 1].Position).Magnitude
		end
		-- a car crossing the tuning shop's pad opens the garage (GarageZone): note it
		local zones = workspace.Map:FindFirstChild("Upgrade") and workspace.Map.Upgrade:FindFirstChild("GarageZones")
		if zones and radius >= 4 then
			for i = 2, #wps do
				for k = 0, 4 do
					local q = wps[i - 1].Position:Lerp(wps[i].Position, k / 4)
					for _, z in zones:GetChildren() do
						if z:IsA("BasePart") then
							local rel = z.CFrame:PointToObjectSpace(q + Y * 2)
							local h = z.Size / 2
							if math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y + 2 and math.abs(rel.Z) <= h.Z then
								return "Success but CROSSES " .. short(z), #wps, len
							end
						end
					end
				end
			end
		end
		return "Success", #wps, len
	end
	local function insidePart(p: Vector3, list: { BasePart }): string?
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Include
		op.FilterDescendantsInstances = { workspace:FindFirstChild("Map") or workspace.Terrain }
		for _, part in workspace:GetPartBoundsInRadius(p, 0.25, op) do
			if part.Transparency < 0.6 then
				return short(part)
			end
		end
		for _, part in list do
			local rel = part.CFrame:PointToObjectSpace(p)
			local h = part.Size / 2
			if math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z then
				return short(part) .. " (no-query)"
			end
		end
		return nil
	end

	local out = {}
	local summary = {}
	for _, c in opts.candidates or {} do
		local y = c.y
		-- (from 6 over a given floor: under a room's ceiling; else from 12 over the ground)
		local fl = floorAt(c.x, c.z, if c.y then c.y + (c.rayFrom or 6) else (c.rayFrom or 12))
		if y == nil then
			y = if fl then fl.Position.Y else 0
		end
		local feet = Vector3.new(c.x, y, c.z)
		local cf = CFrame.lookAt(feet, Vector3.new(c.tx, y, c.tz))
		local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z).Unit
		local probs = {}
		table.insert(out, string.format("== %s (%s): feet (%.2f, %.2f, %.2f) look (%.3f, 0, %.3f)", c.id, c.npc, feet.X, feet.Y, feet.Z, look.X, look.Z))
		-- feet + flatness
		local spread = 0
		for a = 0, 315, 45 do
			local q = feet + Vector3.new(math.cos(math.rad(a)) * 3, 0, math.sin(math.rad(a)) * 3)
			-- (from 1.5 up: a ray that starts inside a counter or a kerb sees the floor under it, not the prop)
			local r = floorAt(q.X, q.Z, y + 1.5)
			spread = math.max(spread, if r then math.abs(r.Position.Y - y) else 99)
		end
		local fd = if fl then fl.Position.Y - y else -99
		table.insert(out, string.format("  feet: floor %s at %.2f (feet %.2f off it), flatness %.2f within 3 studs",
			if fl then short(fl.Instance) .. (if fl.Instance == workspace.Terrain then ":" .. fl.Material.Name else "") else "NONE",
			if fl then fl.Position.Y else 0, -fd, spread))
		if not fl or math.abs(fd) > 0.3 then
			table.insert(probs, "feet off the floor")
		end
		if spread > 0.6 then
			table.insert(probs, string.format("uneven %.2f", spread))
		end
		if fl and fl.Material == Enum.Material.Water then
			table.insert(probs, "water")
		end
		-- room
		local body = blockers(cf * CFrame.new(0, 2.7, 0), Vector3.new(2.2, 5, 2.2))
		-- where you stand to talk: the first point 4.5 .. 12 in front with a free 4 x 5 x 4 box (past a counter or a stand,
		-- like world_check's foot test), on the floor found there (a kerb or a road a little higher is fine to stand on)
		local talkP = feet + look * 5
		local talk = { true } :: { any }
		for d = 4.5, 12, 0.5 do
			local tp = feet + look * d
			local tf = floorAt(tp.X, tp.Z, y + 3)
			if tf and math.abs(tf.Position.Y - y) < 2 then
				tp = tf.Position
			end
			local hits = blockers(CFrame.new(tp + Y * 2.8), Vector3.new(4, 5, 4))
			if d == 4.5 or #hits == 0 then
				talkP, talk = tp, hits
			end
			if #hits == 0 then
				break
			end
		end
		local names = {}
		for _, h in body do
			table.insert(names, short(h))
		end
		local tnames = {}
		for _, h in talk do
			table.insert(tnames, short(h))
		end
		table.insert(out, string.format("  room: body box %s; talk point %.1f in front %s", if #body == 0 then "clear" else "HITS " .. table.concat(names, ", "),
			Vector3.new(talkP.X - feet.X, 0, talkP.Z - feet.Z).Magnitude, if #talk == 0 then "clear" else "HITS " .. table.concat(tnames, ", ")))
		if #body > 0 then
			table.insert(probs, "body box hit")
		end
		if #talk > 0 then
			table.insert(probs, "talk point blocked")
		end
		local near = nearParts(feet, 4, y + 0.15, y + 8)
		table.insert(out, "  within 4 studs (feet + 0.15 .. 8 up): " .. (if #near == 0 then "nothing" else table.concat(near, ", ")))
		-- road
		local q, _, _, e = RN.nearestOnRoad(Vector3.new(c.x, 0, c.z))
		local edge = Vector3.new(q.X - c.x, 0, q.Z - c.z).Magnitude - e.width / 2
		table.insert(out, string.format("  road: %.1f from %s's edge (its centre line at (%.0f, %.0f), %.0f wide)", edge, tostring(e.road), q.X, q.Z, e.width))
		if edge < 2 then
			table.insert(probs, "on / at a road")
		end
		-- walk
		if c.walkFrom then
			local st, n, len = path(c.walkFrom, talkP + Y * 0.1, 2)
			table.insert(out, string.format("  walk from (%.0f, %.0f, %.0f): %s, %d waypoints, %.0f studs (straight %.0f)", c.walkFrom.X, c.walkFrom.Y, c.walkFrom.Z, st, n, len, (talkP - c.walkFrom).Magnitude))
			if st ~= "Success" then
				table.insert(probs, "walk " .. st)
			end
		end
		-- drive: to the first free point 9 .. 14 in front (or the given carAt)
		if c.driveFrom then
			local goal = c.carAt
			if not goal then
				for d = 9, 14, 1 do
					local gp = feet + look * d
					local rr = floorAt(gp.X, gp.Z, y + 8)
					if rr and #blockers(CFrame.new(rr.Position + Y * 3), Vector3.new(7, 4, 7)) == 0 then
						goal = rr.Position + Y * 0.1
						break
					end
				end
			end
			if goal then
				local st, n, len = path(c.driveFrom, goal, 4)
				local dist = (goal + Y * 2.5 - feet).Magnitude
				table.insert(out, string.format("  drive from (%.0f, %.0f, %.0f) to (%.0f, %.1f, %.0f): %s, %d waypoints, %.0f studs; a car there is %.1f from the spot (talk range %d)",
					c.driveFrom.X, c.driveFrom.Y, c.driveFrom.Z, goal.X, goal.Y, goal.Z, st, n, len, dist, carRange))
				if st ~= "Success" then
					table.insert(probs, "drive " .. st)
				end
				if dist > carRange then
					table.insert(probs, "car out of talk range")
				end
			else
				table.insert(out, "  drive: no free car-sized spot 9..14 in front")
				table.insert(probs, "no car spot in front")
			end
		end
		-- shots
		local face = feet + Y * 4.6
		local list = {}
		TC.collectBlockers(face, TC.Timing.Blockers, list, nil)
		local lookPerson = okK and Cast.People and Cast.People[c.npc]
		local faceUp = if okK and Cast.Npc then 3.2 * (Cast.Npc.Scale or 1) * ((lookPerson and lookPerson.height) or 1) else 4.15
		local cases = {}
		for _, a in { 0, 45, -45, 90, -90, 180 } do
			table.insert(cases, { "foot" .. a, false, 6, a })
		end
		for _, a in { 0, 60, -60 } do
			table.insert(cases, { "car" .. a, true, 11, a })
		end
		local function angleTo(p: Vector3): number
			local d = Vector3.new(p.X - c.x, 0, p.Z - c.z).Unit
			return math.deg(math.atan2(look:Cross(d).Y, look:Dot(d)))
		end
		if c.walkFrom then
			local a = angleTo(c.walkFrom)
			table.insert(cases, { string.format("walk(%+.0f)", a), false, 6, a })
		end
		if c.driveFrom then
			local a = angleTo(c.driveFrom)
			table.insert(cases, { string.format("drive(%+.0f)", a), true, 11, a })
		end
		local tot = { usable = 0, shots = 0, inside = 0, pulled = 0, none = 0, solo = 0, na = 0 }
		table.insert(out, string.format("  shots (face %.2f up, %d no-query parts within %d):", faceUp, #list, TC.Timing.Blockers))
		-- can you stand / park where a case puts you? (planShots' own stand point; a case inside a wall or off a ledge is
		-- not a real approach: shown, but left out of the totals)
		local function standable(car: boolean, angle: number, dist: number): (boolean, string?)
			local dir = CFrame.fromAxisAngle(Y, math.rad(angle)):VectorToWorldSpace(look)
			local at = feet + dir * dist
			local f = floorAt(at.X, at.Z, y + 4)
			if not f or math.abs(f.Position.Y - y) > (if car then 3 else 2.5) then
				return false, "no floor"
			end
			if f.Material == Enum.Material.Water then
				return false, "water"
			end
			local size = if car then Vector3.new(6, 3.5, 6) else Vector3.new(2, 4.4, 2)
			local hits = blockers(CFrame.new(f.Position + Y * (0.3 + size.Y / 2)), size)
			if #hits > 0 then
				return false, "inside " .. short(hits[1])
			end
			return true, nil
		end
		for _, case in cases do
			local okStand, why = standable(case[2], case[4], case[3])
			if not okStand then
				tot.na += 1
				table.insert(out, string.format("    %-11s n/a (you can't be there: %s)", case[1], why or "?"))
				continue
			end
			local plan = TC.planShots(cf, { npc = c.npc, car = case[2], dist = case[3], off = 0, angle = case[4], blockers = list, top = opts.top or 0.72, faceUp = faceUp })
			local parts = {}
			local usable, need = 0, if plan.solo then 2 else 4
			for _, kind in (if plan.solo then { "close", "medium" } else { "close", "medium", "two", "player" }) do
				local s = plan.shots[kind]
				tot.shots += 1
				local inside = insidePart(s.eye, list)
				if s.keep > 0 then
					usable += 1
					tot.usable += 1
					if s.keep < 0.999 then
						tot.pulled += 1
					end
				end
				if inside then
					tot.inside += 1
				end
				table.insert(parts, string.format("%s %.2f%s", kind, s.keep, if inside then " IN " .. inside else ""))
			end
			if plan.solo then
				tot.solo += 1
			end
			if usable == 0 then
				tot.none += 1
			end
			table.insert(out, string.format("    %-11s %s side %+d %d/%d | %s", case[1], if plan.solo then "SOLO" else "    ", plan.side, usable, need, table.concat(parts, " | ")))
		end
		if tot.none > 0 then
			table.insert(probs, tot.none .. " cases with no usable shot")
		end
		if tot.inside > 0 then
			table.insert(probs, tot.inside .. " lenses in a part")
		end
		local line = string.format("%s: %s; shots usable %d / %d (pulled in %d), solo %d, no shot %d, lens in a part %d (%d of %d cases real); road edge %.0f",
			c.id, if #probs == 0 then "OK" else "PROBLEMS " .. table.concat(probs, "; "), tot.usable, tot.shots, tot.pulled, tot.solo, tot.none, tot.inside,
			#cases - tot.na, #cases, edge)
		table.insert(out, "  -> " .. line)
		table.insert(summary, line)
	end
	probe:Destroy()
	table.insert(out, "SUMMARY (foot talk range " .. footRange .. ", car " .. carRange .. ")")
	for _, s in summary do
		table.insert(out, "  " .. s)
	end
	return table.concat(out, "\n")
end
