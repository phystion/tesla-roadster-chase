-- map-expansion/74_stunt_register.lua (contract F1, contracts/F1_stunts_register.md; report reports/F1.md; 2026-11-23):
-- THE STUNT BAYS' COPIED PIECES GET WHAT THEIR ORIGINALS HAVE. 61_stuntbays.lua copied Map.StuntPark's Loop, HalfPipe
-- and WallRideTunnel beside the highways and turned each to its road (Model:PivotTo), but
--   * every LoopSegment's attribute GuideAxis (a WORLD direction: Arcade's loop guide turns the car's heading onto it
--     and holds it on the line across it) kept the ORIGINAL loop's value: on a copy turned 90 degrees the guide steers
--     the car across the loop into its side rails ("your car stops ... make you drive into it's wall");
--   * the original's stunt gates live outside the model (Map.StuntGates.Loop / HalfPipe(2) / WallRide(2)) and were not
--     copied: a bay's loop, half pipe and tunnel have no gates, so StuntService never counts them;
--   * (round 2) a loop bay's boost pad sits on the apron's middle line, which is halfway between the loop's two lanes
--     (61 centres the copy's bounding box there): a car following the pad drives into the strip between the lanes.
-- This builder, per copy: T = the rigid move from the original to the copy, PROVEN by pairing parts of the copy with
-- original parts moved by T: every part (up to 2 % unpaired), or (round 2) every RIDE SURFACE (each Stick-tagged part of
-- the copy, at least 4) when other parts were changed after the copy (build/map/overlaps.lua trims / nudges plain parts
-- such as a tunnel's portal lenses and guide lines and never Stick ones); T from the pivots, a loop's GuideAxis values, or
-- a ride surface's own frame. A tunnel's T is cross-checked against the tube measured from its own panels; if no T can
-- be proven, a tunnel's gates are placed from that tube instead. Then:
--   (1) GuideAxis = T's rotation of the original segment's axis, the old value kept in attribute F1WasGuideAxis;
--   (2) the original's gates moved by T into a Folder "F1Gates" in the bay's folder, with Feature = the bay (both
--       directions of one bay share it, every bay its own); a gate whose middle would stand inside a solid part of the
--       copy is not made (PROBLEM);
--   (3) LINE-UP, loop bays only: the bay's boost pad (and every Chevron part on it, or its own Model) moved across onto
--       the centre line of the lane the traffic meets first, the pad marked LoopEntryPad = true; each moved part keeps
--       its CFrame before in F1LineupWasCF (a Model its pivot in F1LineupWasPivot); the approach from the pad to that
--       lane's runway is sampled for paving (gaps filled by "LineupPaving" slabs 0.04 under the apron's top, attribute
--       F1Lineup); the run-out from the other lane's end back to the highway is measured and reported.
-- Nothing else is touched; the originals never.
--   C.run("74_stunt_register.lua", mode)   mode "dry" (read only: what it would do, and every fact it measured) |
--   "apply" (undo, then build; waypoints; a second apply gives the same place) | "undo" (axes back, F1Gates folders
--   gone, pads / chevrons back, LineupPaving gone) | "check" (read only).
-- ORDER: after 61_stuntbays.lua. 61 "apply" builds fresh copies WITHOUT these fixes: run 74 "apply" again after it
-- (and 74 "undo" before 61 "undo" is harmless either way: 61's undo deletes the copies with their gates).
-- Region-free: it looks at every Map.MXLand.StuntBays* folder.
local C, mode = ...
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check")
local map = C.map
local CS = game:GetService("CollectionService")
local V3 = Vector3.new
local SP = map:FindFirstChild("StuntPark")
local GATES = map:FindFirstChild("StuntGates")
local land = map:FindFirstChild("MXLand")
local WAS = "F1WasGuideAxis"
local FOLDER = "F1Gates"
local WAS_CF, WAS_PIVOT, MARK, PAVE = "F1LineupWasCF", "F1LineupWasPivot", "F1LineupMark", "F1Lineup"
-- a copy's model name -> the original's gate folders under Map.StuntGates (stunts.lua: gates("Loop"), gates("WallRide",
-- .., true) = WallRide + WallRide2, gates("HalfPipe", .., true) = HalfPipe + HalfPipe2)
local KINDS = { Loop = { "Loop" }, HalfPipe = { "HalfPipe", "HalfPipe2" }, WallRideTunnel = { "WallRide", "WallRide2" } }
-- stunts.lua's loop (x0 1080, z0 250, TOP 0.4): entry heading +Z on the lane at x0; the exit lane 80 to +X (SHIFT);
-- runways z0-140 .. z0 (entry) and z0 .. z0+170 (exit); lanes 66 wide
local LOOP_ENTRY, LOOP_IN, LOOP_OUT = V3(0, 0, 1), V3(1080, 0.4, 175), V3(1160, 0.4, 330)
local ENTRY_START, EXIT_END = V3(1080, 0.4, 110), V3(1160, 0.4, 420)
local LANE = 66
local CAR_HALF = 3.6
local DROP = 0.05 -- new paving's top under the apron's top: never level with it (no faces in one plane), no step over 0.05

local out = {}
local problems = 0
local function say(s: string)
	table.insert(out, s)
end
local function bad(s: string)
	problems += 1
	say("  PROBLEM: " .. s)
end
local function f2(x: number): string
	return string.format("%.2f", x)
end
local function deg(x: number): string
	return string.format("%.1f", math.deg(x))
end

local function parts(m: Instance): { BasePart }
	local list = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

-- every copy: { bay = Folder, model = Model, src = Model, kind = string }
local function copies(): { any }
	local list = {}
	if not land or not SP then
		return list
	end
	for _, top in land:GetChildren() do
		if string.find(top.Name, "^StuntBays") then
			for _, bay in top:GetChildren() do
				for _, m in bay:GetChildren() do
					if m:IsA("Model") and KINDS[m.Name] and m:GetAttribute("MX") == true then
						local src = SP:FindFirstChild(m.Name)
						if src and src:IsA("Model") then
							table.insert(list, { bay = bay, model = m, src = src, kind = m.Name })
						end
					end
				end
			end
		end
	end
	return list
end

-- pair the parts of the copy with original parts moved by T: same class, name and size, the same place and turn.
-- -> the pairs, how many copy parts are unpaired, the worst paired distance, the unpaired copy parts
local function pairUp(copy: Model, src: Model, T: CFrame): ({ [BasePart]: BasePart }, number, number, { BasePart })
	local byKey: { [string]: { BasePart } } = {}
	for _, p in parts(src) do
		local k = p.ClassName .. "|" .. p.Name
		byKey[k] = byKey[k] or {}
		table.insert(byKey[k], p)
	end
	local map2: { [BasePart]: BasePart } = {}
	local miss, worst, unpaired = 0, 0, {}
	for _, c in parts(copy) do
		local best, bestD = nil, math.huge
		for _, s in byKey[c.ClassName .. "|" .. c.Name] or {} do
			if (s.Size - c.Size).Magnitude < 0.01 then
				local w = T * s.CFrame
				local d = (w.Position - c.Position).Magnitude
				if d < bestD and w.LookVector:Dot(c.CFrame.LookVector) > 0.9999 and w.UpVector:Dot(c.CFrame.UpVector) > 0.9999 then
					best, bestD = s, d
				end
			end
		end
		if best and bestD < 0.05 then
			map2[c] = best
			worst = math.max(worst, bestD)
		else
			miss += 1
			table.insert(unpaired, c)
		end
	end
	return map2, miss, worst, unpaired
end

-- every part paired but a few (a later tool's change)
local function strictOk(copy: Model, miss: number): boolean
	local n = #parts(copy)
	return n > 0 and miss <= math.max(2, math.floor(n * 0.02))
end

-- every RIDE SURFACE paired (each Stick-tagged part of the copy, at least 4 of them) and 8+ parts in all
local function rideOk(copy: Model, map2: { [BasePart]: BasePart }): (boolean, number, number)
	local stick, paired, total = 0, 0, 0
	for _, c in parts(copy) do
		if CS:HasTag(c, "Stick") then
			stick += 1
			if map2[c] then
				paired += 1
			end
		end
	end
	for _ in map2 do
		total += 1
	end
	return stick >= 4 and paired == stick and total >= 8, paired, stick
end

-- what the unpaired copy parts are, against the nearest original part of their name moved by T
local function describeUnpaired(src: Model, T: CFrame, unpaired: { BasePart }): string
	if #unpaired == 0 then
		return "none"
	end
	local byName: { [string]: { BasePart } } = {}
	for _, p in parts(src) do
		byName[p.Name] = byName[p.Name] or {}
		table.insert(byName[p.Name], p)
	end
	local names: { [string]: number } = {}
	local resized, moved, none, overlapWas, stick = 0, 0, 0, 0, 0
	local worstMove, worstSize = 0, 0
	for _, c in unpaired do
		names[c.Name] = (names[c.Name] or 0) + 1
		if c:GetAttribute("OverlapWas") ~= nil then
			overlapWas += 1
		end
		if CS:HasTag(c, "Stick") then
			stick += 1
		end
		local best, bestD = nil, math.huge
		for _, s in byName[c.Name] or {} do
			local d = ((T * s.CFrame).Position - c.Position).Magnitude
			if d < bestD then
				best, bestD = s, d
			end
		end
		if not best or bestD > 5 then
			none += 1
		elseif (best.Size - c.Size).Magnitude >= 0.01 then
			resized += 1
			worstSize = math.max(worstSize, (best.Size - c.Size).Magnitude)
			worstMove = math.max(worstMove, bestD)
		else
			moved += 1
			worstMove = math.max(worstMove, bestD)
		end
	end
	local list = {}
	for k, v in names do
		table.insert(list, k .. " " .. v)
	end
	table.sort(list)
	return ("%d unpaired (%s; %d ride surfaces): %d differ in size from the nearest original of their name (by up to %s), %d the same size but moved / turned (by up to %s), %d with no original of their name within 5; %d of them carry OverlapWas"):format(
		#unpaired, table.concat(list, ", "), stick, resized, f2(worstSize), moved, f2(worstMove), none, overlapWas)
end

-- a tube measured from its own panels (stunts.lua's tunnel: TunnelPanel beams along the axis, their middles R + 1 out)
local function tubeOf(m: Model): (CFrame?, number?, number?)
	local panels = {}
	for _, p in parts(m) do
		if p.Name == "TunnelPanel" then
			table.insert(panels, p)
		end
	end
	if #panels < 6 then
		return nil
	end
	local along = panels[1].CFrame.LookVector
	local sum = Vector3.zero
	for _, p in panels do
		sum += p.Position
	end
	local centre = sum / #panels
	local r = 0
	for _, p in panels do
		local d = p.Position - centre
		r += (d - along * d:Dot(along)).Magnitude
	end
	r = r / #panels - 1
	local up = Vector3.yAxis - along * along.Y
	if up.Magnitude < 0.5 then
		return nil
	end
	up = up.Unit
	return CFrame.fromMatrix(centre, up:Cross(along).Unit, up, along), r, panels[1].Size.Z
end

-- the move from the original to the copy, proven; nil when it can't be. -> T, pairs, how, proof ("all" | "ride")
local function moveOf(e: any): (CFrame?, { [BasePart]: BasePart }?, string, string?)
	local T = e.model:GetPivot() * e.src:GetPivot():Inverse()
	local p1, miss, worst, unp = pairUp(e.model, e.src, T)
	local n = #parts(e.model)
	if strictOk(e.model, miss) then
		return T, p1, ("pivots; %d of %d parts paired, worst %s"):format(n - miss, n, f2(worst)), "all"
	end
	local why = ("by pivots %d of %d parts unpaired"):format(miss, n)
	if e.kind == "Loop" then
		-- a copy's GuideAxis values are the original's, untouched: one segment with the same value gives T
		local srcSegs = {}
		for _, p in parts(e.src) do
			if p.Name == "LoopSegment" and typeof(p:GetAttribute("GuideAxis")) == "Vector3" then
				table.insert(srcSegs, p)
			end
		end
		for _, c in parts(e.model) do
			local a = c:GetAttribute("GuideAxis")
			if c.Name == "LoopSegment" and typeof(a) == "Vector3" then
				for _, s in srcSegs do
					if ((s:GetAttribute("GuideAxis") :: Vector3) - a).Magnitude < 1e-6 then
						local T2 = c.CFrame * s.CFrame:Inverse()
						local p2, miss2, worst2 = pairUp(e.model, e.src, T2)
						if strictOk(e.model, miss2) then
							return T2, p2, why .. ("; by GuideAxis: %d of %d parts paired, worst %s"):format(n - miss2, n, f2(worst2)), "all"
						end
						why ..= ("; by GuideAxis %d unpaired"):format(miss2)
						break
					end
				end
				break
			end
		end
	end
	-- the ride surfaces: the pivots' T, then every T that puts an original ride surface on the copy's first one
	local best, bestPairs, bestCount, bestUnp, bestHow = nil, nil, -1, nil, ""
	local function try(Tc: CFrame, label: string)
		local pc, mc, wc, uc = pairUp(e.model, e.src, Tc)
		local okR, pr, st = rideOk(e.model, pc)
		if okR and n - mc > bestCount then
			best, bestPairs, bestCount, bestUnp = Tc, pc, n - mc, uc
			bestHow = ("%s: all %d ride surfaces paired, %d of %d parts in all, worst %s"):format(label, st, n - mc, n, f2(wc))
		end
		return pr, st
	end
	local prP, stP = try(T, "by the ride surfaces with the pivots")
	if not best then
		local c0
		for _, c in parts(e.model) do
			if CS:HasTag(c, "Stick") then
				c0 = c
				break
			end
		end
		if c0 then
			for _, s in parts(e.src) do
				if s.ClassName == c0.ClassName and s.Name == c0.Name and (s.Size - c0.Size).Magnitude < 0.01 then
					try(c0.CFrame * s.CFrame:Inverse(), "by the ride surfaces, frame from " .. c0.Name)
				end
			end
		end
	end
	if best and bestPairs then
		return best, bestPairs, why .. "; " .. bestHow .. "; the rest: " .. describeUnpaired(e.src, best, bestUnp or {}), "ride"
	end
	why ..= ("; with the pivots %d of %d ride surfaces paired; unpaired by pivots: %s"):format(prP, stP, describeUnpaired(e.src, T, unp))
	return nil, nil, why, nil
end

local function yawOf(T: CFrame): number
	local l = T.LookVector
	return math.atan2(-l.X, -l.Z)
end

-- the bay's line of travel: its biggest Apron (61_stuntbays.lua: LookVector = travel; reports/M.md reads it the same way)
local function apronOf(bay: Instance): BasePart?
	local best
	for _, d in bay:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Apron" and (not best or d.Size.Z > best.Size.Z) then
			best = d
		end
	end
	return best
end

-- a LoopSegment's GuideAxis against its own part: square to its face (|axis . up|) and along its length (axis . look)
local function fit(p: BasePart, a: Vector3): (number, number)
	return math.abs(a.Unit:Dot(p.CFrame.UpVector)), a.Unit:Dot(p.CFrame.LookVector)
end

local function inside(p: BasePart, pos: Vector3, margin: Vector3): boolean
	local q = p.CFrame:PointToObjectSpace(pos)
	local h = p.Size / 2 + margin
	return math.abs(q.X) <= h.X and math.abs(q.Y) <= h.Y and math.abs(q.Z) <= h.Z
end

-- a gate's middle inside a solid part of the copy = it would stand in a wall
local function inWall(copy: Model, pos: Vector3): BasePart?
	for _, p in parts(copy) do
		if p.CanCollide and inside(p, pos, V3(-0.05, -0.05, -0.05)) then
			return p
		end
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- LINE-UP (loop bays)
---------------------------------------------------------------------------------------------------------------------
-- the bay's boost pads: BoostPad parts tagged RaceBoost in the bay's folder, not in the loop or the gates
local function padsOf(e: any): { BasePart }
	local list = {}
	for _, d in e.bay:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "BoostPad" and CS:HasTag(d, "RaceBoost") and not d:IsDescendantOf(e.model) then
			local f = e.bay:FindFirstChild(FOLDER)
			if not (f and d:IsDescendantOf(f)) then
				table.insert(list, d)
			end
		end
	end
	return list
end

-- what moves with a pad: its own Model (if it has one under the bay), else the pad, its parts and the Chevron parts on it
local function groupOf(e: any, pad: BasePart): (Model?, { BasePart })
	local par = pad.Parent
	if par and par ~= e.bay and par:IsA("Model") and par:IsDescendantOf(e.bay) then
		return par :: Model, {}
	end
	local list = { pad }
	for _, d in pad:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	local holder = pad.Parent or e.bay
	for _, d in holder:GetDescendants() do
		if d:IsA("BasePart") and d ~= pad and string.find(string.lower(d.Name), "chevron", 1, true) and not table.find(list, d) then
			local q = pad.CFrame:PointToObjectSpace(d.Position)
			if math.abs(q.X) <= pad.Size.X / 2 + 3 and math.abs(q.Z) <= pad.Size.Z / 2 + 3 then
				table.insert(list, d)
			end
		end
	end
	return nil, list
end

local function lanesOf(e: any, T: CFrame, ap: BasePart): any
	local td, rt = ap.CFrame.LookVector, ap.CFrame.RightVector
	local entryDot = T:VectorToWorldSpace(LOOP_ENTRY):Dot(td)
	local lin = (T * LOOP_IN - ap.Position):Dot(rt)
	local lout = (T * LOOP_OUT - ap.Position):Dot(rt)
	local first, firstStart, other, otherEnd
	if entryDot >= 0 then
		first, firstStart, other, otherEnd = lin, T * ENTRY_START, lout, T * EXIT_END
	else
		-- the traffic meets the exit end: it drives the loop the other way, in by the exit lane
		first, firstStart, other, otherEnd = lout, T * EXIT_END, lin, T * ENTRY_START
	end
	return {
		td = td, rt = rt, top = ap.Position.Y + ap.Size.Y / 2, entryDot = entryDot, lin = lin, lout = lout,
		first = first, other = other,
		sFirst = (firstStart - ap.Position):Dot(td), sOther = (otherEnd - ap.Position):Dot(td),
	}
end

local function sOf(L: any, ap: BasePart, p: Vector3): number
	return (p - ap.Position):Dot(L.td)
end
local function latOf(L: any, ap: BasePart, p: Vector3): number
	return (p - ap.Position):Dot(L.rt)
end
local function pointAt(L: any, ap: BasePart, s: number, lat: number, y: number): Vector3
	local p = ap.Position + L.td * s + L.rt * lat
	return V3(p.X, y, p.Z)
end

-- the paving under (s, lat): the hit's top, nil = nothing under it within 20 of the apron's top
local paveParams = RaycastParams.new()
paveParams.FilterType = Enum.RaycastFilterType.Include
paveParams.RespectCanCollide = true
local function paveAt(e: any, L: any, ap: BasePart, s: number, lat: number): (number?, Instance?)
	paveParams.FilterDescendantsInstances = { e.bay }
	local hit = workspace:Raycast(pointAt(L, ap, s, lat, L.top + 20), V3(0, -40, 0), paveParams)
	if not hit then
		return nil, nil
	end
	return hit.Position.Y, hit.Instance
end

-- s intervals (along the line `lat`, lane LANE wide) with no paving level with the apron (within 0.06) under any of 5 lines
local function gapsAlong(e: any, L: any, ap: BasePart, s0: number, s1: number, lat: number): ({ { number } }, number, number)
	local gaps, samples, bare = {}, 0, 0
	local cur = nil
	local s = s0
	while s <= s1 do
		local hole = false
		for _, dl in { -LANE / 2 + CAR_HALF, -15, 0, 15, LANE / 2 - CAR_HALF } do
			samples += 1
			local y = paveAt(e, L, ap, s, lat + dl)
			if not y or math.abs(y - L.top) > 0.06 then
				hole = true
				bare += 1
			end
		end
		if hole then
			if cur then
				cur[2] = s
			else
				cur = { s, s }
				table.insert(gaps, cur)
			end
		else
			cur = nil
		end
		s += 4
	end
	return gaps, samples, bare
end

-- a taper's triangle: the right angle at the apron's end (0.5 into it) on its inner edge (the deck's side), one leg along
-- the road to where the diagonal barrier's inner face meets that edge line, one across to that face at the apron's end.
-- sign -1 = the start (s < 0), +1 = the far end. -> { v0, ds, dl, legS, legL } or nil
local function taperOf(e: any, L: any, ap: BasePart, sign: number): any
	local sEdge = sign * ap.Size.Z / 2
	local inner = -ap.Size.X / 2
	local bar
	for _, d in e.bay:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Barrier" and math.abs(d.CFrame.LookVector:Dot(L.td)) < 0.99 and sign * sOf(L, ap, d.Position) > ap.Size.Z / 2 then
			bar = d
		end
	end
	if not bar then
		return nil
	end
	local rtB = bar.CFrame.RightVector
	local off = if (bar.Position + rtB - ap.Position).Magnitude < (bar.Position - rtB - ap.Position).Magnitude then rtB else -rtB
	local p0 = bar.Position + off * (bar.Size.X / 2)
	local lk = bar.CFrame.LookVector
	local s0, l0 = sOf(L, ap, p0), latOf(L, ap, p0)
	local dsL, dlL = lk:Dot(L.td), lk:Dot(L.rt)
	if math.abs(dlL) < 1e-3 or math.abs(dsL) < 1e-3 then
		return nil
	end
	local sFar = s0 + (inner - l0) / dlL * dsL
	local latOut = l0 + (sEdge - s0) / dsL * dlL
	local legS = sign * (sFar - sEdge)
	local legL = latOut - inner - 0.5
	if legS < 2 or legL < 2 then
		return nil
	end
	local v0 = pointAt(L, ap, sEdge - sign * 0.5, inner, L.top)
	return { v0 = v0, ds = L.td * sign, dl = L.rt, legS = legS, legL = legL }
end

-- points inside a taper's triangle: how many have no paving level with the apron, and terrain at / over new paving
local function taperSample(e: any, L: any, ap: BasePart, tri: any): (number, number, number)
	local bareN, n, terr = 0, 0, 0
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	local tp = RaycastParams.new()
	tp.FilterType = Enum.RaycastFilterType.Include
	tp.FilterDescendantsInstances = if terrain then { terrain } else {}
	local N = 24 -- a 24 x 24 grid over the triangle (61's bare bits are triangles about 13 x 20 between each step and the barrier)
	for i = 1, N - 1 do
		for j = 1, N - 1 - i do
			local q = tri.v0 + tri.ds * (tri.legS * i / N) + tri.dl * (tri.legL * j / N)
			local s2, l2 = sOf(L, ap, q), latOf(L, ap, q)
			n += 1
			local y, inst = paveAt(e, L, ap, s2, l2)
			local ours = inst ~= nil and inst:GetAttribute(PAVE) == true
			if not y or math.abs(y - L.top) > 0.06 then
				bareN += 1
				if _G.F1_DEBUG then
					say(("      bare at s %s lat %s: %s %s"):format(f2(s2), f2(l2), if inst then inst.Name else "nothing", if y then f2(y - L.top) else ""))
				end
			end
			-- terrain through the new paving: only where no slab of 61's lies over it
			if terrain and (not y or ours or math.abs(y - L.top) > 0.06) then
				local h = workspace:Raycast(pointAt(L, ap, s2, l2, L.top + 20), V3(0, -40, 0), tp)
				if h and h.Position.Y > L.top - DROP - 0.01 then
					terr += 1
				end
			end
		end
	end
	return bareN, n, terr
end

local function lineup(e: any, T: CFrame, apply: boolean): (number, number)
	local ap = apronOf(e.bay)
	if not ap then
		bad(e.bay.Name .. ": no Apron, no line-up")
		return 0, 0
	end
	local L = lanesOf(e, T, ap)
	say(("    LINE-UP: traffic meets the %s (entry . travel %s); that lane %s right of the middle line, its runway from s %s; the other lane %s, its runway ends at s %s"):format(
		if L.entryDot >= 0 then "entry" else "exit end", f2(L.entryDot), f2(L.first), f2(L.sFirst), f2(L.other), f2(L.sOther)))
	local moved, paved = 0, 0
	local pads = padsOf(e)
	if #pads == 0 then
		bad(e.bay.Name .. ": no boost pad found in the bay")
	end
	local padS = L.sFirst - 60
	for _, pad in pads do
		local lat = latOf(L, ap, pad.Position)
		padS = math.min(padS, sOf(L, ap, pad.Position))
		local delta = L.first - lat
		local model, group = groupOf(e, pad)
		local what = if model then ("its Model %s"):format(model.Name) else ("%d parts (the pad + %d chevron / child parts)"):format(#group, #group - 1)
		say(("    pad %s: %s right of the middle line at s %s, %s; to move %s across"):format(pad:GetFullName(), f2(lat), f2(sOf(L, ap, pad.Position)), what, f2(delta)))
		if apply then
			local shift = L.rt * delta
			shift = V3(shift.X, 0, shift.Z)
			if model then
				model:SetAttribute(WAS_PIVOT, model:GetPivot())
				model:PivotTo(model:GetPivot() + shift)
				moved += 1
			else
				for _, p in group do
					p:SetAttribute(WAS_CF, p.CFrame)
					p.CFrame = p.CFrame + shift
					moved += 1
				end
			end
			if pad:GetAttribute("LoopEntryPad") ~= true then
				pad:SetAttribute(MARK, true)
			end
			pad:SetAttribute("LoopEntryPad", true)
		end
	end
	-- anything else in the bay that is not the apron, its barrier, the loop, the gates or a pad
	for _, d in e.bay:GetChildren() do
		local known = d == e.model or d.Name == "Apron" or d.Name == "Barrier" or d.Name == "BoostPad" or d.Name == FOLDER or d.Name == "LineupPaving"
			or (d:IsA("BasePart") and string.find(string.lower(d.Name), "chevron", 1, true) ~= nil)
		if not known then
			local p = if d:IsA("BasePart") then d.Position elseif d:IsA("Model") then d:GetPivot().Position else nil
			if p then
				say(("    also in the bay: %s %s, %s right of the middle line at s %s (left as it is)"):format(d.ClassName, d.Name, f2(latOf(L, ap, p)), f2(sOf(L, ap, p))))
			end
		end
	end
	-- the approach: from the pad to the first lane's runway, the lane's width paved?
	local s0, s1 = padS - 10, L.sFirst - 1
	local gaps, samples, bare = gapsAlong(e, L, ap, s0, s1, L.first)
	say(("    approach s %s .. %s on the lane's line, %d samples over its width: %d bare / not level with the apron's top"):format(f2(s0), f2(s1), samples, bare))
	for _, g in gaps do
		say(("    approach gap s %s .. %s"):format(f2(g[1]), f2(g[2])))
		if apply then
			local len = g[2] - g[1] + 4
			local mid = (g[1] + g[2]) / 2
			local c = ap:Clone()
			for _, ch in c:GetChildren() do
				ch:Destroy()
			end
			c.Name = "LineupPaving"
			c.Size = V3(LANE, 2, len)
			local at = pointAt(L, ap, mid, L.first, L.top - DROP - 1)
			c.CFrame = CFrame.fromMatrix(at, L.rt, Vector3.yAxis, -L.td)
			c.Anchored = true
			c:SetAttribute(PAVE, true)
			c.Parent = e.bay
			paved += 1
		end
	end
	-- the step onto the first lane's runway
	local yR, instR = paveAt(e, L, ap, L.sFirst + 2, L.first)
	if yR then
		local step = yR - L.top
		say(("    onto the runway (%s at s %s): its top %s the apron's top"):format(if instR then instR.Name else "?", f2(L.sFirst + 2),
			if step >= 0 then f2(step) .. " over" else f2(-step) .. " under"))
		if step > 0.05 then
			bad(("%s: the runway stands %s over the apron where the lane starts (a step a car meets)"):format(e.bay.Name, f2(step)))
		end
	end
	-- the two tapers (61 lays them as 5 stepped slabs inside a diagonal barrier: triangles of bare ground between the
	-- steps and the barrier): one flat triangle of paving each, DROP under the apron's top, from the apron's end to the
	-- barrier's inner face; the start one leads onto the apron from the deck, the end one back to it (the run-out)
	for _, sign in { -1, 1 } do
		local tri = taperOf(e, L, ap, sign)
		local name = if sign < 0 then "start taper" else "end taper (the run-out)"
		if not tri then
			say("    " .. name .. ": no diagonal barrier found there: not paved")
			continue
		end
		local bareN, n, terr = taperSample(e, L, ap, tri)
		say(("    %s: a triangle %s along x %s across; %d of %d points in it bare (no paving level with the apron); terrain at or over the new paving's top at %d"):format(
			name, f2(tri.legS), f2(tri.legL), bareN, n, terr))
		if terr > 0 then
			bad(("%s %s: terrain stands at or over the new paving at %d of %d points (lower it there)"):format(e.bay.Name, name, terr, n))
		end
		if apply and bareN > 0 then
			local w = Instance.new("WedgePart")
			w.Name = "LineupPaving"
			w.Material, w.Color = ap.Material, ap.Color
			pcall(function()
				(w :: any).MaterialVariant = (ap :: any).MaterialVariant
			end)
			w.Anchored, w.CanTouch, w.CastShadow = true, false, false
			w.TopSurface, w.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			-- a WedgePart's right angle is its bottom-back edge (-Y, +Z): local +Y = across (dl), local -Z = along (ds),
			-- local X (its thickness, 2) = up or down
			local yA, zA = tri.dl, -tri.ds
			local xA = yA:Cross(zA)
			local c = tri.v0 + tri.dl * (tri.legL / 2) + tri.ds * (tri.legS / 2)
			w.Size = V3(2, tri.legL, tri.legS)
			w.CFrame = CFrame.fromMatrix(V3(c.X, L.top - DROP - 1, c.Z), xA, yA, zA)
			w:SetAttribute(PAVE, true)
			w:SetAttribute("MX", true)
			w.Parent = e.bay
			paved += 1
		end
	end
	-- the run-out: from the other lane's end back to the highway (the apron's inner edge = the deck's edge)
	local sEnd = -math.huge
	for _, d in e.bay:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Apron" then
			sEnd = math.max(sEnd, sOf(L, ap, d.Position) + d.Size.Z / 2)
		end
	end
	local firstBare, barrierAt, barrierAng = nil, nil, nil
	local s = L.sOther + 2
	while s <= sEnd + 10 do
		if not firstBare then
			local y = paveAt(e, L, ap, s, L.other)
			if not y or math.abs(y - L.top) > 0.06 then
				firstBare = s
			end
		end
		if not barrierAt then
			local p = pointAt(L, ap, s, L.other, L.top + 1.1)
			for _, d in e.bay:GetChildren() do
				if d:IsA("BasePart") and d.Name == "Barrier" and inside(d, p, V3(CAR_HALF, 1, 0)) then
					barrierAt, barrierAng = s, math.acos(math.clamp(math.abs(d.CFrame.LookVector:Dot(L.td)), 0, 1))
					break
				end
			end
		end
		if firstBare and barrierAt then
			break
		end
		s += 2
	end
	local inner = -ap.Size.X / 2
	local across = L.other - inner
	if barrierAt then
		local run = barrierAt - L.sOther
		say(("    run-out: the other lane's line leaves its runway at s %s, %s from the deck's edge; the bay's outer barrier crosses that line %s further on (s %s) at %s degrees to the road: back to the deck needs %s degrees of turn over that run; paving under the line %s"):format(
			f2(L.sOther), f2(across), f2(run), f2(barrierAt), deg(barrierAng or 0), deg(math.atan2(across, math.max(run, 1))),
			if firstBare then ("ends at s " .. f2(firstBare)) else "all the way"))
		if firstBare and firstBare < barrierAt - 4 then
			if apply then
				bad(("%s: the run-out's paving ends at s %s, before the barrier (s %s)"):format(e.bay.Name, f2(firstBare), f2(barrierAt)))
			else
				say("    (dry: the end taper's new paving covers that gap)")
			end
		end
	else
		say(("    run-out: the other lane's line leaves its runway at s %s, %s from the deck's edge; no bay barrier crosses it before s %s; paving under the line %s"):format(
			f2(L.sOther), f2(across), f2(sEnd + 10), if firstBare then ("ends at s " .. f2(firstBare)) else "all the way"))
	end
	return moved, paved
end

---------------------------------------------------------------------------------------------------------------------
-- UNDO
---------------------------------------------------------------------------------------------------------------------
local function undo(): (number, number, number, number)
	local axes, folders, back, slabs = 0, 0, 0, 0
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") then
			local was = d:GetAttribute(WAS)
			if typeof(was) == "Vector3" then
				d:SetAttribute("GuideAxis", was)
				d:SetAttribute(WAS, nil)
				axes += 1
			end
		end
	end
	if land then
		for _, top in land:GetChildren() do
			if string.find(top.Name, "^StuntBays") then
				for _, bay in top:GetChildren() do
					local f = bay:FindFirstChild(FOLDER)
					if f and f:GetAttribute("F1") == true then
						f:Destroy()
						folders += 1
					end
					for _, d in bay:GetDescendants() do
						local cf = d:GetAttribute(WAS_CF)
						if typeof(cf) == "CFrame" and d:IsA("BasePart") then
							d.CFrame = cf
							d:SetAttribute(WAS_CF, nil)
							back += 1
						end
						local pv = d:GetAttribute(WAS_PIVOT)
						if typeof(pv) == "CFrame" and d:IsA("Model") then
							d:PivotTo(pv)
							d:SetAttribute(WAS_PIVOT, nil)
							back += 1
						end
						if d:GetAttribute(MARK) == true then
							d:SetAttribute("LoopEntryPad", nil)
							d:SetAttribute(MARK, nil)
						end
					end
					for _, d in bay:GetChildren() do
						if d:GetAttribute(PAVE) == true then
							d:Destroy()
							slabs += 1
						end
					end
				end
			end
		end
	end
	return axes, folders, back, slabs
end

if mode == "undo" then
	C.waypoint("Before F1 stunt register (undo)")
	local a, f, b, s = undo()
	C.waypoint("F1 stunt register (undo)")
	return ("undo: %d GuideAxis values back, %d F1Gates folders gone, %d pad parts / models back, %d LineupPaving slabs gone"):format(a, f, b, s)
end

---------------------------------------------------------------------------------------------------------------------
-- CHECK: read only
---------------------------------------------------------------------------------------------------------------------
if mode == "check" then
	say("CHECK (read only)")
	local models: { [Instance]: { BasePart } } = {}
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "LoopSegment" and d.Parent then
			models[d.Parent] = models[d.Parent] or {}
			table.insert(models[d.Parent], d)
		end
	end
	local nLoops = 0
	for m, segs in models do
		nLoops += 1
		local worstUp, worstLook, noAxis, notStick = 0, 1, 0, 0
		for _, p in segs do
			local a = p:GetAttribute("GuideAxis")
			if not CS:HasTag(p, "Stick") then
				notStick += 1
			end
			if typeof(a) ~= "Vector3" then
				noAxis += 1
			else
				local u, l = fit(p, a)
				worstUp, worstLook = math.max(worstUp, u), math.min(worstLook, l)
			end
		end
		local line = ("  %s: %d segments, |axis.up| <= %s, axis.look >= %s%s%s"):format(m:GetFullName(), #segs, f2(worstUp), f2(worstLook),
			if noAxis > 0 then (", %d without GuideAxis"):format(noAxis) else "", if notStick > 0 then (", %d not Stick"):format(notStick) else "")
		say(line)
		if worstUp > 0.02 or worstLook < 0.9 then
			bad(m:GetFullName() .. ": a GuideAxis does not fit its own segment (a stale copy's?)")
		end
	end
	say(("%d loops under Map"):format(nLoops))
	for _, e in copies() do
		local f = e.bay:FindFirstChild(FOLDER)
		local n = 0
		local cf, size = e.model:GetBoundingBox()
		for _, g in (if f then f:GetChildren() else {}) do
			if g:IsA("BasePart") and CS:HasTag(g, "StuntGate") then
				n += 1
				local q = cf:PointToObjectSpace(g.Position)
				local h = size / 2 + V3(30, 30, 30)
				if math.abs(q.X) > h.X or math.abs(q.Y) > h.Y or math.abs(q.Z) > h.Z then
					bad(g:GetFullName() .. " is not by its piece")
				end
				local w = inWall(e.model, g.Position)
				if w then
					bad(g:GetFullName() .. "'s middle stands inside " .. w:GetFullName())
				end
			end
		end
		local want = 0
		for _, gname in KINDS[e.kind] do
			local gf = GATES and GATES:FindFirstChild(gname)
			for _, g in (if gf then gf:GetChildren() else {}) do
				if g:IsA("BasePart") and CS:HasTag(g, "StuntGate") then
					want += 1
				end
			end
		end
		say(("  %s %s: %d gates (the original's folders hold %d)"):format(e.bay.Name, e.kind, n, want))
		if n ~= want then
			bad(e.bay:GetFullName() .. ": gates " .. n .. " of " .. want)
		end
		if e.kind == "Loop" then
			local T = moveOf(e)
			local ap = apronOf(e.bay)
			if T and ap then
				local L = lanesOf(e, T, ap)
				for _, pad in padsOf(e) do
					local lat = latOf(L, ap, pad.Position)
					say(("  %s pad: %s right of the middle line (its lane %s), LoopEntryPad %s"):format(e.bay.Name, f2(lat), f2(L.first), tostring(pad:GetAttribute("LoopEntryPad"))))
					if math.abs(lat - L.first) > 0.1 or pad:GetAttribute("LoopEntryPad") ~= true then
						bad(e.bay.Name .. ": the boost pad is not on the lane the traffic meets")
					end
				end
				local padS = math.huge
				for _, pad in padsOf(e) do
					padS = math.min(padS, sOf(L, ap, pad.Position))
				end
				if padS < math.huge then
					local gaps, samples, bareN = gapsAlong(e, L, ap, padS - 10, L.sFirst - 1, L.first)
					say(("  %s approach: %d samples, %d bare, %d gaps"):format(e.bay.Name, samples, bareN, #gaps))
					if #gaps > 0 then
						bad(e.bay.Name .. ": the approach to the loop's lane is not paved all over")
					end
				end
				for _, sign in { -1, 1 } do
					local tri = taperOf(e, L, ap, sign)
					if tri then
						local b, n2, t = taperSample(e, L, ap, tri)
						say(("  %s %s taper: %d of %d points bare, terrain through the paving at %d"):format(e.bay.Name, if sign < 0 then "start" else "end", b, n2, t))
						if b > 0 or t > 0 then
							bad(e.bay.Name .. ": a taper is not paved all over (or terrain stands through it)")
						end
					end
				end
			end
		end
	end
	local touched = 0
	for _, d in (if SP then SP:GetDescendants() else {}) do
		if d:GetAttribute(WAS) ~= nil or d:GetAttribute(WAS_CF) ~= nil then
			touched += 1
		end
	end
	if touched > 0 then
		bad(touched .. " parts of Map.StuntPark carry F1 records")
	end
	say(("RESULT %d problems"):format(problems))
	return table.concat(out, "\n")
end

---------------------------------------------------------------------------------------------------------------------
-- DRY / APPLY
---------------------------------------------------------------------------------------------------------------------
local apply = mode == "apply"
if apply then
	C.waypoint("Before F1 stunt register (apply)")
	local a, f, b, s = undo()
	say(("(first undone: %d axes, %d folders, %d pad parts / models, %d paving slabs)"):format(a, f, b, s))
end
local list = copies()
say(("%s: %d copies in Map.MXLand.StuntBays*"):format(string.upper(mode), #list))
local axesSet, gatesMade, padsMoved, slabsMade = 0, 0, 0, 0
for _, e in list do
	local T, pairsOf, how, proof = moveOf(e)
	say(("- %s.%s (%s): %s"):format(e.bay:GetFullName(), e.kind, e.src:GetFullName(), how))
	-- a tunnel: its own tube against the move (or, with no move, the gates' frame)
	local Tgates = T
	if e.kind == "WallRideTunnel" then
		local Fc, rc, lc = tubeOf(e.model)
		local Fs, rs, ls = tubeOf(e.src)
		if Fc and Fs and rc and rs and lc and ls then
			local Tg = Fc * Fs:Inverse()
			if T then
				local a = Tg.LookVector:Dot(T.LookVector)
				say(("    the tube from its own panels: radius %s (the original %s), length %s (%s); its middle %s from where the move puts the original's; axes %s"):format(
					f2(rc), f2(rs), f2(lc), f2(ls), f2((Fc.Position - (T * Fs).Position).Magnitude),
					if math.abs(a) > 0.9999 then "parallel" else ("off by " .. deg(math.acos(math.clamp(math.abs(a), 0, 1))) .. " degrees")))
				if (Fc.Position - (T * Fs).Position).Magnitude > 0.5 or math.abs(rc - rs) > 0.5 then
					bad(e.bay.Name .. ": the copy's tube differs from the moved original's: gates from the tube itself")
					Tgates = Tg
				end
			else
				say(("    no move proven: the gates go by the tube measured from the copy's own %s-long panels, radius %s (the original's %s)"):format(f2(lc), f2(rc), f2(rs)))
				if math.abs(rc - rs) > 0.5 or math.abs(lc - ls) > 1 then
					bad(e.bay.Name .. ": the copy's tube is not the original's shape: gates not made")
				else
					Tgates = Tg
				end
			end
		end
	end
	if not Tgates then
		bad(e.bay.Name .. ": the copy could not be matched to its original: left alone")
		continue
	end
	if T then
		local p = T.Position
		say(("    turned %s degrees (yaw) from the original, moved to (%s, %s, %s)%s"):format(deg(yawOf(T)), f2(p.X), f2(p.Y), f2(p.Z),
			if proof == "ride" then " (proven by its ride surfaces)" else ""))
	end
	-- (1) GuideAxis (only with a move proven on every part)
	if e.kind == "Loop" and T and pairsOf then
		local stale, worstA, worstUp, worstLook, fixedUp, fixedLook, odd = 0, 0, 0, 1, 0, 1, 0
		for c, s in pairsOf do
			local sa, ca = s:GetAttribute("GuideAxis"), c:GetAttribute("GuideAxis")
			if c.Name == "LoopSegment" and typeof(sa) == "Vector3" and typeof(ca) == "Vector3" then
				local want = T:VectorToWorldSpace(sa)
				local u, l = fit(c, ca)
				worstUp, worstLook = math.max(worstUp, u), math.min(worstLook, l)
				local u2, l2 = fit(c, want)
				fixedUp, fixedLook = math.max(fixedUp, u2), math.min(fixedLook, l2)
				if (ca - want).Magnitude > 1e-4 then
					if (ca - sa).Magnitude > 1e-6 then
						odd += 1 -- neither the original's value nor the right one: leave it, say so
					else
						stale += 1
						worstA = math.max(worstA, math.acos(math.clamp(ca.Unit:Dot(want.Unit), -1, 1)))
						if apply then
							c:SetAttribute(WAS, ca)
							c:SetAttribute("GuideAxis", want)
							axesSet += 1
						end
					end
				end
			end
		end
		say(("    GuideAxis: %d segments hold the original's world value (off the right one by up to %s degrees); as they stand |axis.up| <= %s, axis.look >= %s; turned: |axis.up| <= %s, axis.look >= %s"):format(
			stale, deg(worstA), f2(worstUp), f2(worstLook), f2(fixedUp), f2(fixedLook)))
		if odd > 0 then
			bad(e.bay.Name .. ": " .. odd .. " segments hold a GuideAxis that is neither the original's nor the turned one: left alone")
		end
	end
	-- (2) gates
	local folder
	local made, walled = 0, 0
	local scf, ssize = e.src:GetBoundingBox()
	for _, gname in KINDS[e.kind] do
		local gf = GATES and GATES:FindFirstChild(gname)
		if not gf then
			bad("Map.StuntGates." .. gname .. " is not there")
			continue
		end
		for _, g in gf:GetChildren() do
			if g:IsA("BasePart") and CS:HasTag(g, "StuntGate") then
				local q = scf:PointToObjectSpace(g.Position)
				local h = ssize / 2 + V3(30, 30, 30)
				if math.abs(q.X) > h.X or math.abs(q.Y) > h.Y or math.abs(q.Z) > h.Z then
					bad(g:GetFullName() .. " is not by " .. e.src:GetFullName() .. ": not copied")
					continue
				end
				local cf = Tgates * g.CFrame
				local w = inWall(e.model, cf.Position)
				if w then
					walled += 1
					bad(("%s: %s's middle would stand inside %s: not made"):format(e.bay.Name, g.Name, w.Name))
					continue
				end
				made += 1
				if apply then
					if not folder then
						folder = Instance.new("Folder")
						folder.Name = FOLDER
						folder:SetAttribute("F1", true)
						folder.Parent = e.bay
					end
					local c = g:Clone()
					c.CFrame = cf
					c:SetAttribute("Feature", "MXBAY|" .. e.bay:GetFullName())
					c:SetAttribute("F1Gate", true)
					c:SetAttribute("MX", true)
					c.Parent = folder
					gatesMade += 1
				end
			end
		end
	end
	say(("    gates: %d of the original's (%s) %s%s"):format(made, table.concat(KINDS[e.kind], " + "), if apply then "made" else "to make",
		if walled > 0 then (", %d would stand in a wall"):format(walled) else ""))
	-- (3) the line-up (loop bays, with a move proven)
	if e.kind == "Loop" and T then
		local m, s = lineup(e, T, apply)
		padsMoved += m
		slabsMade += s
	end
end
if apply then
	C.waypoint("F1 stunt register (apply)")
end
say(("%s: %d GuideAxis values %s, %d gates %s, %d pad parts / models %s, %d paving slabs %s; %d problems"):format(string.upper(mode),
	axesSet, if apply then "turned" else "(dry: none written)", gatesMade, if apply then "made" else "(dry: none made)",
	padsMoved, if apply then "moved" else "(dry: none moved)", slabsMade, if apply then "laid" else "(dry: none laid)", problems))
return table.concat(out, "\n")
