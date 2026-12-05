-- map-expansion/75_lane_paint.lua (contract F3, 2026-11-23; user, relaying testers: "make lanes overall a little bit wider
-- esepcailly on highways", then "Four wide lanes"): repaints the lane lines of EVERY highway from the road data, so the
-- paint and the AI lanes agree. Report: reports/F3.md.
--
-- How the existing lane lines are stored (read from build/map/lib.lua L.paintLine / L.paintSeg, build/map/roads.lua,
-- build/map/bridgedeck.lua, city2/40_roads.lua): there are no line parts. A line is a Frame named "Line" in a SurfaceGui
-- named "Paint" on the face of the deck part under it (PixelsPerStud 10; Position in Scale on the face's canvas, Size in
-- canvas pixels: X = the stroke's length, Y = its width; Rotation = the stroke's angle on the canvas), its colour the
-- paint colour x L.PAINT_TONE. Every highway builder paints the same set: edge lines at +-31.5 (0.6 wide), the double
-- yellow at +-0.7 (0.45), and the lane dashes at +-11 and +-22: white, 0.5 wide (5 px), 12 long every 40 (a dash that
-- crosses a joint of two deck parts is two Frames). The builders paint at lay time only; nothing redraws them later.
-- So this builder replaces JUST those dashes: every white 5-px stroke lying along a highway (RoadNetwork edge of kind
-- "highway", the nearest centre line, parallel to it) at 11 or 22 studs from its centre line. The edge lines, the
-- yellow, the slip ramps' strokes (all outside the carriageway, 31.2+ out: they stay right, the ramps are pinned to
-- where they were laid, RoadNetwork.Lanes.highway.slip) and every other road's paint are not touched.
-- The new dashes: at each place along the road where an old pair of dashes stood (the same 12-long marks, the same
-- gaps at junctions, tunnels and bridges as the builders left), one dash at each of RoadNetwork.laneLines(edge) (four
-- lanes: one line, 16 out), drawn by L.paintLine (it splits a stroke where the deck part under it changes). The new
-- RoadNetwork must be in the place first (fixes/stage_lanes pushed): this builder reads the place's own module.
--
--   C.run("75_lane_paint.lua", "dry")            what it would replace and draw (nothing written)
--   C.run("75_lane_paint.lua", "apply"[, road])  in the background (_G.MX_LanePaint): the old dashes move to
--                                                ServerStorage.MXRemoved.LanePaint (each with an ObjectValue MXLaneHome =
--                                                its SurfaceGui), the new ones are drawn, tagged MXLanePaint; `road` = one
--                                                RoadNetwork road name (a chain: "CRing", "BeltN") alone, for a first try
--   C.run("75_lane_paint.lua", "undo")           the new dashes deleted, every old one back on its own SurfaceGui
--   C.run("75_lane_paint.lua", "check")          the paint against the road data (old dashes left, new ones off their line)
-- Every mode runs in the background (the MCP waiter gives up after ~30 s): poll _G.MX_LanePaint (phase, done, total;
-- finished = true, then .result is the report). Waypoints before and after apply / undo. Yields every 300 strokes.
local C, mode, only = ...
local L = C.lib()
local CollectionService = game:GetService("CollectionService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local RS = game:GetService("ReplicatedStorage")
local V3 = Vector3.new
local TAG = "MXLanePaint"
local HOME = "MXLaneHome"
local REMOVED = "LanePaint"
local OLD = { 11, 22 } -- the builders' highway dash offsets (roads.lua, bridgedeck.lua, city2/40_roads.lua)
local DASH_W_PX = 5 -- 0.5 studs at PixelsPerStud 10
local DASH_MAX = 20 -- a dash is 12 along the centre line, up to ~16 on the outside of a tight bend at 22; longer white 5-px
-- strokes on those lines (a solid line: the old median's) are reported, not touched
local S_TOL = 0.6 -- studs: a stroke's distance from the centre line against a line's nominal offset (banks, mitres)
local PAR = 0.985 -- |cos| between a stroke and its highway edge
local YIELD = 300
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check")

local state = { phase = "start", mode = mode, done = 0, total = 0, finished = false, err = nil, result = nil }
_G.MX_LanePaint = state

-- the place's own RoadNetwork (its Source: require would hand back a cached copy in edit mode)
local function placeRN(): any
	local mod = RS:FindFirstChild("Shared") and RS.Shared:FindFirstChild("RoadNetwork")
	assert(mod and mod:IsA("ModuleScript"), "ReplicatedStorage.Shared.RoadNetwork not found")
	local src = ScriptEditorService:GetEditorSource(mod)
	local fn, err = loadstring(src, "=RoadNetwork")
	assert(fn, err)
	return fn()
end

local white = L.C.LineWhite
local WHITE = Color3.new(white.R * L.PAINT_TONE, white.G * L.PAINT_TONE, white.B * L.PAINT_TONE)
local function isWhite(c: Color3): boolean
	return math.abs(c.R - WHITE.R) < 0.012 and math.abs(c.G - WHITE.G) < 0.012 and math.abs(c.B - WHITE.B) < 0.012
end
local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end

-- a Frame's stroke in the world: centre, unit direction, length, width, the face's outward normal
local function strokeOf(fr: Frame): (Vector3?, Vector3?, number, number, Vector3?)
	local gui = fr.Parent
	if not (gui and gui:IsA("SurfaceGui")) then return nil, nil, 0, 0, nil end
	local part = gui.Parent
	if not (part and part:IsA("BasePart")) then return nil, nil, 0, 0, nil end
	local f = L.PAINT_FACE[gui.Face]
	if not f then return nil, nil, 0, 0, nil end
	local size = part.Size
	local function absDot(a: Vector3, b: Vector3): number
		return math.abs(a.X * b.X) + math.abs(a.Y * b.Y) + math.abs(a.Z * b.Z)
	end
	local W, H = absDot(size, f.ex), absDot(size, f.ey)
	local origin = f.n * (absDot(size, f.n) / 2) - f.ex * (W / 2) - f.ey * (H / 2)
	local u, v = fr.Position.X.Scale * W, fr.Position.Y.Scale * H
	local c = part.CFrame:PointToWorldSpace(origin + f.ex * u + f.ey * v)
	local r = math.rad(fr.Rotation)
	local d = part.CFrame:VectorToWorldSpace(f.ex * math.cos(r) + f.ey * math.sin(r))
	local pps = gui.PixelsPerStud
	return c, d.Unit, fr.Size.X.Offset / pps, fr.Size.Y.Offset / pps, part.CFrame:VectorToWorldSpace(f.n)
end

-- the highway edges in 64-stud cells (their flat boxes grown by 40)
local CELL = 64
local function buildIndex(RN: any): (any, number)
	local grid, n = {}, 0
	for _, e in RN.Edges do
		if e.kind == "highway" and (not only or e.road == only) then
			local a, b = RN.Nodes[e.a], RN.Nodes[e.b]
			n += 1
			for cx = math.floor((math.min(a.X, b.X) - 40) / CELL), math.floor((math.max(a.X, b.X) + 40) / CELL) do
				for cz = math.floor((math.min(a.Z, b.Z) - 40) / CELL), math.floor((math.max(a.Z, b.Z) + 40) / CELL) do
					local k = cx * 100000 + cz
					grid[k] = grid[k] or {}
					table.insert(grid[k], e)
				end
			end
		end
	end
	return grid, n
end
-- the nearest highway centre line to p: edge, signed distance (+ = right looking a -> b, flat), the foot, the edge's
-- flat direction; nil when none within 40 or none at the stroke's height. With `along` (a stroke's direction): the
-- nearest chord PARALLEL to the stroke (at a bend the nearest chord may be the next segment's, and where a highway stub
-- ends on a ring the ring's dashes lie right on the stub's last chord); the nearest of all when none is parallel. (Two
-- highways' centre lines are never closer than a deck, 66, where they run side by side.)
local function nearest(RN: any, grid: any, p: Vector3, along: Vector3?, offsets: { number }?): (any, number, Vector3?, Vector3?)
	local list = grid[math.floor(p.X / CELL) * 100000 + math.floor(p.Z / CELL)]
	if not list then return nil, 0, nil, nil end
	local cands = {}
	local bd = math.huge
	for _, e in list do
		local a, b = RN.Nodes[e.a], RN.Nodes[e.b]
		local ab = flat(b - a)
		local dd = ab:Dot(ab)
		if dd > 1e-6 then
			local t = math.clamp(flat(p - a):Dot(ab) / dd, 0, 1)
			local q = a + (b - a) * t
			local off = flat(p - q)
			local dist = off.Magnitude
			if dist < 40 and math.abs(p.Y - (q.Y + RN.ROAD_TOP)) < 4.5 then
				local dir = ab.Unit
				local s = if off:Dot(dir:Cross(Vector3.yAxis)) >= 0 then dist else -dist
				table.insert(cands, { e = e, d = dist, s = s, q = q, dir = dir })
				bd = math.min(bd, dist)
			end
		end
	end
	if #cands == 0 then return nil, 0, nil, nil end
	local pick = nil
	if along then
		local fa = flat(along)
		fa = if fa.Magnitude > 1e-6 then fa.Unit else fa
		-- (with `offsets`: first the parallel chords the stroke lies at one of those offsets from: where a stub runs on
		-- from a highway's end, the highway's own dashes lie a few studs from the stub's chord too)
		if offsets then
			for _, c in cands do
				if math.abs(fa:Dot(c.dir)) > PAR and (not pick or c.d < pick.d) then
					for _, o in offsets do
						if math.abs(c.d - o) < S_TOL then
							pick = c
							break
						end
					end
				end
			end
		end
		if not pick then
			for _, c in cands do
				if math.abs(fa:Dot(c.dir)) > PAR and (not pick or c.d < pick.d) then pick = c end
			end
		end
	end
	if not pick then
		for _, c in cands do
			if not pick or c.d < pick.d then pick = c end
		end
	end
	return pick.e, pick.s, pick.q, pick.dir
end

-- which nominal offset of `list` a distance is (within S_TOL), or nil
local function nominal(s: number, list: { number }): number?
	for _, o in list do
		if math.abs(math.abs(s) - o) < S_TOL then return o end
	end
	return nil
end

local function breathe(i: number)
	if i % YIELD == 0 then task.wait() end
end

-- every white 5-px stroke along a highway: { fr, c, d, len, up, e, s, foot, dir, o = nominal of `lines` }
local function scan(RN: any, grid: any, lines: { number }, wantTagged: boolean?): ({ any }, { [string]: number })
	state.phase = "scan"
	local guis = {}
	for _, d in workspace.Map:GetDescendants() do
		if d:IsA("SurfaceGui") and d.Name == "Paint" and d.Parent and d.Parent:IsA("BasePart") then
			table.insert(guis, d)
		end
	end
	local out, stats = {}, { guis = #guis, frames = 0, white5 = 0, nearHighway = 0, parallel = 0, other = 0 }
	state.total = #guis
	for i, g in guis do
		for _, fr in g:GetChildren() do
			if fr:IsA("Frame") and fr.Name == "Line" then
				stats.frames += 1
				if fr.Size.Y.Offset == DASH_W_PX and isWhite(fr.BackgroundColor3) then
					stats.white5 += 1
					local c, d, len, wd, up = strokeOf(fr)
					if c then
						local e, s, foot, dir = nearest(RN, grid, c, d, lines)
						if e then
							stats.nearHighway += 1
							if math.abs(flat(d).Unit:Dot(dir)) <= PAR then
								stats.skew = stats.skew or {}
								if #stats.skew < 8 then
									table.insert(stats.skew, ("(%.1f, %.1f, %.1f) s %.2f, %.1f degrees off %s"):format(c.X, c.Y, c.Z, s, math.deg(math.acos(math.clamp(math.abs(flat(d).Unit:Dot(dir)), 0, 1))), tostring(e.road)))
								end
							end
							if math.abs(flat(d).Unit:Dot(dir)) > PAR then
								stats.parallel += 1
								local o = nominal(s, lines)
								if o then
									table.insert(out, { fr = fr, c = c, d = d, len = len, up = up, e = e, s = s, foot = foot, dir = dir, o = o, tagged = CollectionService:HasTag(fr, TAG) })
								else
									stats.other += 1
									stats.others = stats.others or {}
									if #stats.others < 8 then
										table.insert(stats.others, ("(%.1f, %.1f, %.1f) s %.2f, %.1f long on %s"):format(c.X, c.Y, c.Z, s, len, tostring(e.road)))
									end
								end
							end
						end
					end
				end
			end
		end
		state.done = i
		breathe(i)
	end
	return out, stats
end

-- pieces of one dash (a dash across a deck joint is two Frames) joined: by side of the road, nominal offset and ends
-- that meet (paintLine overlaps neighbours by 0.02); a dash = { pieces, A, B (its two far ends), foot (its middle's
-- foot), e, s, o, up }
local function joinDashes(strokes: { any }): { any }
	local JOIN = 0.2
	local parent = {}
	local function find(i: number): number
		while parent[i] ~= i do
			parent[i] = parent[parent[i]]
			i = parent[i]
		end
		return i
	end
	local ends = {}
	for i, st in strokes do
		parent[i] = i
		st.a = st.c - st.d * (st.len / 2)
		st.b = st.c + st.d * (st.len / 2)
		for _, p in { st.a, st.b } do
			local k = math.floor(p.X / 1) * 1000003 + math.floor(p.Z / 1)
			ends[k] = ends[k] or {}
			table.insert(ends[k], { i = i, p = p })
		end
	end
	for i, st in strokes do
		for _, p in { st.a, st.b } do
			local kx, kz = math.floor(p.X), math.floor(p.Z)
			for dx = -1, 1 do
				for dz = -1, 1 do
					for _, o in ends[(kx + dx) * 1000003 + (kz + dz)] or {} do
						local other = strokes[o.i]
						if o.i ~= i and other.o == st.o and math.sign(other.s) == math.sign(st.s) and (o.p - p).Magnitude < JOIN then
							parent[find(o.i)] = find(i)
						end
					end
				end
			end
		end
	end
	local groups = {}
	for i in strokes do
		local r = find(i)
		groups[r] = groups[r] or {}
		table.insert(groups[r], strokes[i])
	end
	local dashes = {}
	for _, list in groups do
		-- the two farthest ends of the pieces
		local pts = {}
		for _, st in list do
			table.insert(pts, st.a)
			table.insert(pts, st.b)
		end
		local A, B, best = pts[1], pts[2], -1
		for x = 1, #pts do
			for y = x + 1, #pts do
				local d = (pts[x] - pts[y]).Magnitude
				if d > best then A, B, best = pts[x], pts[y], d end
			end
		end
		local first = list[1]
		local mid = (A + B) / 2
		table.insert(dashes, { pieces = list, A = A, B = B, len = best, mid = mid, e = first.e, s = first.s, o = first.o, up = first.up, foot = first.foot })
	end
	return dashes
end

-- the dashes at one place along the road, one side: grouped by the foot of their middle (2-stud cells); per group, per
-- new line n, the stroke to draw: the nearest old dash shifted in its deck's plane by n - its nominal offset
local function plan(RN: any, grid: any, dashes: { any }): { any }
	local cells = {}
	for _, d in dashes do
		local e, s, foot = nearest(RN, grid, d.mid, d.B - d.A, { d.o })
		d.foot2 = foot or d.foot
		d.side = if (s or d.s) >= 0 then 1 else -1
		d.edge2 = e or d.e
		local k = math.floor(d.foot2.X / 2) * 1000003 + math.floor(d.foot2.Z / 2)
		cells[k] = cells[k] or {}
		table.insert(cells[k], d)
	end
	local used, draws = {}, {}
	for _, d in dashes do
		if not used[d] then
			-- this dash's group: the dashes of its side whose middle's foot lies within 4 of its own (dashes are 40 apart
			-- along the road; at a mitred joint the feet of one mark's 11 and 22 dashes may lie a few studs apart)
			local group = {}
			local kx, kz = math.floor(d.foot2.X / 2), math.floor(d.foot2.Z / 2)
			for dx = -2, 2 do
				for dz = -2, 2 do
					for _, o in cells[(kx + dx) * 1000003 + (kz + dz)] or {} do
						if not used[o] and o.side == d.side and (o.foot2 - d.foot2).Magnitude < 4 then
							table.insert(group, o)
						end
					end
				end
			end
			for _, o in group do used[o] = true end
			local lines = RN.laneLines(d.edge2)
			for _, n in lines do
				local src, sd = nil, math.huge
				for _, o in group do
					if math.abs(o.o - n) < sd then src, sd = o, math.abs(o.o - n) end
				end
				if src then
					-- the source dash's pieces in order from A to B (a dash across a deck joint is one piece per deck
					-- segment, each straight along its own segment), each moved out by delta in its own deck's plane;
					-- where two pieces meet, the moved ends meet at the mitre (the builders' secPoint does the same)
					local axis = src.B - src.A
					local pcs = table.clone(src.pieces)
					table.sort(pcs, function(x, y) return (x.c - src.A):Dot(axis) < (y.c - src.A):Dot(axis) end)
					local delta = n - src.o
					local segs = {}
					for _, pc in pcs do
						local a, b = pc.a, pc.b
						if (b - a):Dot(axis) < 0 then a, b = b, a end
						local dir = (b - a).Unit
						local perp = dir:Cross(pc.up).Unit
						local outward = flat(src.mid - src.foot2)
						if outward.Magnitude > 0.01 and flat(perp):Dot(outward) < 0 then perp = -perp end
						table.insert(segs, { a = a, b = b, perp = perp, up = pc.up })
					end
					for k, sg in segs do
						local a2 = sg.a + sg.perp * delta
						local b2 = sg.b + sg.perp * delta
						local prev, nxt = segs[k - 1], segs[k + 1]
						if prev then
							local m = sg.perp + prev.perp
							a2 = sg.a + m * (delta / math.max(0.5, 1 + sg.perp:Dot(prev.perp)))
						end
						if nxt then
							local m = sg.perp + nxt.perp
							b2 = sg.b + m * (delta / math.max(0.5, 1 + sg.perp:Dot(nxt.perp)))
						end
						table.insert(draws, { a = a2, b = b2, up = sg.up, n = n, road = d.edge2.road, dash = src })
					end
				end
			end
		end
	end
	return draws
end

local function lanesText(RN: any): string
	local t = RN.Lanes and RN.Lanes.highway
	if not t then return "(no RoadNetwork.Lanes: the place's RoadNetwork is today's, fixes/stage_lanes not pushed)" end
	return ("RoadNetwork.Lanes.highway = { count = %d, width = %s, centre = %s, slip = %s }"):format(t.count, tostring(t.width), tostring(t.centre), tostring(t.slip))
end

local function perRoad(list: { any }, key: string): string
	local by = {}
	for _, x in list do
		local r = (x[key] and x[key].road) or x.road or "?"
		by[r] = (by[r] or 0) + 1
	end
	local names = {}
	for r in by do table.insert(names, r) end
	table.sort(names, function(a, b) return by[a] > by[b] end)
	local out = {}
	for i, r in names do
		if i > 40 then
			table.insert(out, ("... %d more roads"):format(#names - 40))
			break
		end
		table.insert(out, ("%s %d"):format(r, by[r]))
	end
	return table.concat(out, ", ")
end

local function run(): string
	local RN = placeRN()
	local out = { ("75_lane_paint %s%s: %s"):format(mode, if only then " (road " .. only .. ")" else "", lanesText(RN)) }
	if mode == "dry" and not RN.Lanes then
		-- a preview before the push: the staged RoadNetwork from disk (the same nodes as the place's while src = Studio)
		local fn, err = loadstring(C.fetch(C.BASE .. "fixes/stage_lanes/src/Shared/RoadNetwork.lua"), "=staged RoadNetwork")
		assert(fn, err)
		RN = fn()
		table.insert(out, "(dry run with the STAGED RoadNetwork from disk, fixes/stage_lanes: " .. lanesText(RN) .. ")")
	end
	local removedFolder = C.removed(REMOVED)
	if mode == "undo" then
		C.waypoint("Before MX lane paint (undo)")
		state.phase = "undo: new dashes"
		local gone, guis = 0, 0
		for i, inst in CollectionService:GetTagged(TAG) do
			if inst:IsA("Frame") and inst.Parent then
				inst:Destroy()
				gone += 1
			end
			breathe(i)
		end
		state.phase = "undo: old dashes back"
		local back, lost = 0, 0
		local kept = removedFolder:GetChildren()
		state.total = #kept
		for i, fr in kept do
			local home = fr:FindFirstChild(HOME)
			if home and home:IsA("ObjectValue") and home.Value and home.Value.Parent then
				local g = home.Value
				home:Destroy()
				fr.Parent = g
				back += 1
			else
				lost += 1
			end
			state.done = i
			breathe(i)
		end
		for _, inst in CollectionService:GetTagged(TAG) do
			if inst:IsA("SurfaceGui") and #inst:GetChildren() == 0 then
				inst:Destroy()
				guis += 1
			end
		end
		C.waypoint("MX lane paint (undo)")
		table.insert(out, ("undo: %d new dashes deleted, %d Paint guis this builder made removed, %d old dashes back on their own SurfaceGui, %d with no home left (kept in ServerStorage.MXRemoved.%s)"):format(gone, guis, back, lost, REMOVED))
		return table.concat(out, "\n")
	end
	assert(RN.Lanes and RN.laneLines, "the place's RoadNetwork has no lane table: push fixes/stage_lanes first (reports/F3.md)")
	local grid, nEdges = buildIndex(RN)
	assert(nEdges > 0, "no highway edge" .. (if only then " on road " .. only else ""))
	-- the lines to find: the old dashes (11, 22); in check also the new ones
	local newLines = {}
	for _, e in RN.Edges do
		if e.kind == "highway" then
			for _, n in RN.laneLines(e) do
				if not table.find(newLines, n) then table.insert(newLines, n) end
			end
			break
		end
	end
	local find = table.clone(OLD)
	if mode == "check" then
		for _, n in newLines do
			if not nominal(n, OLD) then table.insert(find, n) end
		end
	end
	local strokes, stats = scan(RN, grid, find)
	table.insert(out, ("scanned %d Paint guis, %d strokes: %d white 5-px (lane-dash paint), %d of them within 40 of a highway's centre line (%d highway edges), %d along it, %d at another offset (left alone)"):format(stats.guis, stats.frames, stats.white5, stats.nearHighway, nEdges, stats.parallel, stats.other))
	for _, s in stats.skew or {} do
		table.insert(out, "  not along its highway (left alone): " .. s)
	end
	for _, s in stats.others or {} do
		table.insert(out, "  along a highway at another offset (left alone): " .. s)
	end
	if mode == "check" then
		local old, new, newTagged, off = 0, 0, 0, 0
		for _, st in strokes do
			if not st.tagged and nominal(st.s, OLD) and not nominal(st.s, newLines) then
				old += 1
			else
				new += 1
				if st.tagged then newTagged += 1 end
			end
		end
		local tagged, notDeck = 0, 0
		local bad = {}
		for _, inst in CollectionService:GetTagged(TAG) do
			if inst:IsA("Frame") and inst.Parent then
				tagged += 1
				local part = inst.Parent.Parent
				if not (part and part:IsDescendantOf(C.map.Roads)) then
					notDeck += 1 -- (painted on something standing on the lane, not a road deck)
					if #bad < 10 then table.insert(bad, "not on a Map.Roads part: " .. (if part then part:GetFullName() else "?")) end
				end
				local c, dirS = strokeOf(inst)
				if c then
					local e, s = nearest(RN, grid, c, dirS, newLines)
					local okLine = e and nominal(s, newLines)
					if not okLine then
						off += 1
						if #bad < 10 then table.insert(bad, ("(%.1f, %.1f, %.1f) s %.2f"):format(c.X, c.Y, c.Z, s)) end
					end
				end
			end
		end
		table.insert(out, ("old dashes still at 11 / 22: %d%s"):format(old, if old == 0 then " (OK)" else " (not repainted: undone, or a road not applied yet)"))
		table.insert(out, ("strokes on the new line(s) %s: %d (%d drawn by this builder); this builder's strokes: %d, off their line by more than %.1f: %d, not on a road deck: %d %s"):format(
			table.concat(newLines, " / "), new, newTagged, tagged, S_TOL, off, notDeck, table.concat(bad, "; ")))
		table.insert(out, ("kept for undo: %d old strokes in ServerStorage.MXRemoved.%s"):format(#removedFolder:GetChildren(), REMOVED))
		return table.concat(out, "\n")
	end
	local long = {}
	local dashPieces = {}
	for _, st in strokes do
		if st.len > DASH_MAX then
			table.insert(long, st)
		elseif not st.tagged then
			table.insert(dashPieces, st)
		end
	end
	local dashes = joinDashes(dashPieces)
	local draws = plan(RN, grid, dashes)
	local at11, at22 = 0, 0
	for _, d in dashes do
		if d.o == 11 then at11 += 1 else at22 += 1 end
	end
	table.insert(out, ("old lane dashes: %d pieces = %d dashes (%d at 11, %d at 22); white 5-px strokes longer than %.1f on those lines (solid, not touched): %d"):format(#dashPieces, #dashes, at11, at22, DASH_MAX, #long))
	for i = 1, math.min(8, #long) do
		local st = long[i]
		table.insert(out, ("  solid: %.1f long at (%.1f, %.1f, %.1f) s %.2f on %s"):format(st.len, st.c.X, st.c.Y, st.c.Z, st.s, tostring(st.e.road)))
	end
	local nNew, seenDash = 0, {}
	for _, dr in draws do
		local k = tostring(dr.dash) .. "@" .. tostring(dr.n)
		if not seenDash[k] then
			seenDash[k] = true
			nNew += 1
		end
	end
	table.insert(out, ("new dashes to draw at %s studs out: %d (%d strokes: a dash across a deck joint is one per segment)"):format(table.concat(newLines, " / "), nNew, #draws))
	table.insert(out, "old dashes per road: " .. perRoad(dashes, "e"))
	if mode == "dry" then
		table.insert(out, 1, "DRY RUN (nothing written)")
		return table.concat(out, "\n")
	end
	-- apply
	assert(#removedFolder:GetChildren() == 0 and #CollectionService:GetTagged(TAG) == 0, "already applied (ServerStorage.MXRemoved." .. REMOVED .. " or tagged strokes exist): undo first")
	assert(#draws > 0, "nothing to draw")
	C.waypoint("Before MX lane paint (apply)")
	state.phase = "apply: old dashes out"
	state.total = #dashPieces
	for i, st in dashPieces do
		local fr = st.fr
		local home = Instance.new("ObjectValue")
		home.Name = HOME
		home.Value = fr.Parent
		home.Parent = fr
		fr.Parent = removedFolder
		state.done = i
		breathe(i)
	end
	-- the new dashes: L.paintLine with every Frame (and any Paint gui it has to make) tagged
	local paintSeg, paintGui = L.paintSeg, L.paintGui
	L.paintGui = function(part: BasePart, face: Enum.NormalId): SurfaceGui
		for _, g in part:GetChildren() do
			if g:IsA("SurfaceGui") and g.Name == "Paint" and g.Face == face then return g end
		end
		local g = paintGui(part, face)
		CollectionService:AddTag(g, TAG)
		return g
	end
	L.paintSeg = function(...): Frame?
		local fr = paintSeg(...)
		if fr then CollectionService:AddTag(fr, TAG) end
		return fr
	end
	state.phase = "apply: new dashes"
	state.total = #draws
	local drawn, missed = 0, 0
	local ok, err = pcall(function()
		for i, d in draws do
			local n = L.paintLine(d.a, d.b, 0.5, white, { up = d.up })
			if n > 0 then drawn += n else missed += 1 end
			state.done = i
			breathe(i)
		end
	end)
	L.paintSeg, L.paintGui = paintSeg, paintGui
	assert(ok, err)
	C.waypoint("MX lane paint (apply)")
	table.insert(out, ("applied: %d old dash pieces moved to ServerStorage.MXRemoved.%s, %d new dashes (%d pieces) drawn as %d strokes, %d pieces found no deck under them"):format(#dashPieces, REMOVED, nNew, #draws - missed, drawn, missed))
	return table.concat(out, "\n")
end

task.spawn(function()
	local ok, res = pcall(run)
	state.result = if ok then res else nil
	state.err = if ok then nil else tostring(res)
	state.phase = if ok then "done" else "error"
	state.finished = true
end)
return ("75_lane_paint %s started in the background: poll _G.MX_LanePaint (finished, result, err)"):format(mode)
