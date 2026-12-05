-- TALK check (edit mode, read-only): the talk camera's shots at every spot in Missions.Places, against the real map.
-- Uses the REAL TalkController (a clone, so a stale require cache never hides a push): planShots() = the same side
-- pick, shot maths, wall pull-in (rays against workspace.Map + Terrain, see-through parts skipped) and the map's
-- no-query parts near the person (collectBlockers, synchronous here) that the game uses.
-- For each spot: you on foot 5 studs in front (and 2 studs to either side), and in the car 9 studs in front.
-- Reports per shot: keep (1 = untouched, <1 pulled in by a wall, 0 = not usable), whether the lens sits inside any part,
-- the face's screen position (x, y in -1..1; the picture between the letterbox and the panel is y ~ -0.44 .. 0.78 on PC)
-- and its distance from the lens.
-- Run:  local HS = game:GetService("HttpService")
--       return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/talk_shots_check.lua", true))()()
return function(opts)
	opts = opts or {}
	assert(game.Name == "heist.rbxl", "heist only")
	local SS = game:GetService("ServerStorage")
	local tc = game.StarterPlayer.StarterPlayerScripts.Controllers.TalkController:Clone()
	tc.Parent = SS
	local missions = game.ReplicatedStorage.Shared.Missions:Clone()
	missions.Parent = SS
	local okT, TC = pcall(require, tc)
	local okP, Places = pcall(require, missions.Places)
	local okC, Config = pcall(require, missions.Config)
	local okK, Cast = pcall(require, missions.Cast)
	tc:Destroy()
	missions:Destroy()
	assert(okT, "TalkController: " .. tostring(TC))
	assert(okP, "Places: " .. tostring(Places))
	assert(okC, "Config: " .. tostring(Config))
	local spotOf = {}
	for id, p in Config.People do
		spotOf[p.spot] = id
	end
	local function insidePart(p: Vector3, list: { BasePart }): string?
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Include
		op.FilterDescendantsInstances = { workspace:FindFirstChild("Map") or workspace.Terrain }
		for _, part in workspace:GetPartBoundsInRadius(p, 0.25, op) do
			if part.Transparency < 0.6 then
				return part:GetFullName()
			end
		end
		for _, part in list do
			local rel = part.CFrame:PointToObjectSpace(p)
			local h = part.Size / 2
			if math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z then
				return part:GetFullName() .. " (no-query)"
			end
		end
		return nil
	end
	local out = {}
	local totals = { usable = 0, shots = 0, inside = 0, pulled = 0, solo = 0, none = 0 }
	local ids = {}
	for id in Places.Spots do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, spotId in ids do
		if opts.only and opts.only ~= spotId then
			continue
		end
		local spot = Places.Spots[spotId]
		local npc = spotOf[spotId] or spotId
		local face = spot.cf.Position + Vector3.new(0, 4.6, 0)
		local list = {}
		local t0 = os.clock()
		TC.collectBlockers(face, TC.Timing.Blockers, list, nil)
		local scanMs = (os.clock() - t0) * 1000
		table.insert(out, string.format("== %s (%s) %s, %d no-query parts near (scan %.0f ms)", spotId, npc, if spot.inside then "inside" else "outside", #list, scanMs))
		-- you: on foot 6 studs away from in front of them round to behind (angle off their look), in the car 11 away
		local cases = {}
		for _, a in { 0, 45, -45, 90, -90, 180 } do
			table.insert(cases, { "foot" .. a, false, 6, 0, a })
		end
		for _, a in { 0, 60, -60 } do
			table.insert(cases, { "car" .. a, true, 11, 0, a })
		end
		for _, case in cases do
			-- (the face where that person's head is: Cast height x Cast.Npc.Scale, as NpcController.facePos estimates it)
		local look = okK and Cast.People and Cast.People[npc]
		local faceUp = if okK and Cast.Npc then 3.2 * (Cast.Npc.Scale or 1) * ((look and look.height) or 1) else 4.15
		local plan = TC.planShots(spot.cf, { npc = npc, car = case[2], dist = case[3], off = case[4], angle = case[5], blockers = list, top = opts.top or 0.72, faceUp = faceUp })
			local parts = {}
			local usable, need = 0, if plan.solo then 2 else 4
			for _, kind in (if plan.solo then { "close", "medium" } else { "close", "medium", "two", "player" }) do
				local s = plan.shots[kind]
				totals.shots += 1
				local inside = insidePart(s.eye, list)
				if s.keep > 0 then
					usable += 1
					totals.usable += 1
					if s.keep < 0.999 then
						totals.pulled += 1
					end
				end
				if inside then
					totals.inside += 1
				end
				table.insert(parts, string.format("%s %.2f%s", kind, s.keep, if inside then " IN " .. string.gsub(inside, "^Workspace%.Map%.", "") else ""))
			end
			if plan.solo then
				totals.solo += 1
			end
			if usable == 0 then
				totals.none += 1
			end
			table.insert(out, string.format("  %-8s %s side %+d %d/%d | %s", case[1], if plan.solo then "SOLO" else "    ", plan.side, usable, need, table.concat(parts, " | ")))
		end
	end
	table.insert(out, string.format("TOTAL usable %d / %d shots (pulled in by a wall %d), solo cases %d, cases with no usable shot %d, lens in a part's box %d", totals.usable, totals.shots, totals.pulled, totals.solo, totals.none, totals.inside))
	return table.concat(out, "\n")
end
