-- city2/40_roads.lua: lays every chain of layout.lua the way the game's roads are laid (mt2/40_roads.lua, itself after
-- build/map/roads.lua): a 2-thick DP Road Wet deck, the painted lines (L.paintLine), and
--   kind "highway" (the Bayline): DP Barrier jersey barriers both sides, the highway lamp every 56 studs on alternating
--                  sides; a width per point (66 = the game's six lanes up to and through the tunnel, then 96 wall to
--                  wall: the same six lanes + a paved shoulder each side); nothing inside the tunnel (30_tunnel.lua's);
--   kind "road"   (City 2's streets): the game's street markings (edge lines, a double yellow centre, lane dashes on the
--                  4-lane boulevards), street lamps on alternating sides, no markings or lamps across a crossing, a
--                  white stop line before every crossing and at every end that meets another street.
-- A chain's ends are trimmed back to the edge of the street they meet (trim0 / trim1), so decks never overlap.
-- Then the terrain is capped under every level deck (no grass through the road).
-- Owns Map.Roads.<ch.root or "Bayline">.<chain>. Background job: progress in _G.C2_Roads.
--   C.run("40_roads.lua")            every chain
--   C.run("40_roads.lua", "City2")   only the chains of that root (or one chain's name)
-- (2026-11-21, for map-expansion/40_roads.lua, all off unless set: C.job / C.label name the progress table
-- (_G.<job>_Roads) and the waypoints; C.noGroundShadows: decks of chains that are not raised cast no shadow; chain
-- options pierStep (studs between piers, 72), seaPiers (a pier's ray goes through the water to the sea floor) and
-- closed (a loop whose last point is its first: that joint is mitred like the others).)
-- (2026-11-21, for map-expansion's mainland, off unless set: chain option endWall = the highway's barrier laid across
-- the deck at its last point, named EndWall with attribute MXEnd: the road ends there until its bridge goes on.)
local C, only = ...
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local TOP, THICK = W.TOP, 2
local white, yellow = L.C.LineWhite, L.C.LineYellow
local roads = C.map.Roads
local JOB, LABEL = C.job or "C2", C.label or "City 2"
local state = { phase = "start", chain = "", done = 0, total = 0, finished = false, err = nil, report = {}, sum = {}, capFolders = {} }
_G[JOB .. "_Roads"] = state

local function inAny(d: number, ranges: { { number } }): boolean
	for _, r in ranges do
		if d >= r[1] and d <= r[2] then return true end
	end
	return false
end
local function cut(a0: number, a1: number, gaps: { { number } }): { { number } }
	local list = { { a0, a1 } }
	for _, g in gaps do
		local nxt = {}
		for _, iv in list do
			if g[2] <= iv[1] or g[1] >= iv[2] then
				table.insert(nxt, iv)
			else
				if g[1] > iv[1] then table.insert(nxt, { iv[1], g[1] }) end
				if g[2] < iv[2] then table.insert(nxt, { g[2], iv[2] }) end
			end
		end
		list = nxt
	end
	return list
end
local function lerpSec(a: any, b: any, u: number): any
	return { c = a.c:Lerp(b.c, u), r = a.r:Lerp(b.r, u).Unit, m = 1, bank = 0, t = a.t:Lerp(b.t, u).Unit }
end
local pierParams = RaycastParams.new()
pierParams.FilterType = Enum.RaycastFilterType.Include
pierParams.FilterDescendantsInstances = { roads, workspace.Terrain }
local function rootOf(ch: any): Folder
	return L.folder(roads, ch.root or "Bayline") :: Folder
end

local function buildChain(ch: any)
	local folder = C.own(rootOf(ch), ch.name)
	local highway = ch.kind == "highway"
	local n = #ch.pts
	local pts = table.create(n)
	for i, p in ch.pts do
		-- (the Bayline's first point lies on the old Coast highway's deck: 0.05 under it)
		pts[i] = V3(p.X, p.Y + TOP - (if ch.lowStart and i == 1 then 0.05 else 0), p.Z)
	end
	local widths = if ch.widths then table.clone(ch.widths) else nil
	-- a trim longer than the chain's first (last) segment swallows that segment's far point too (a road leaving the
	-- 96-wide Bayline: its first node lies inside the highway's own deck)
	local dropped = 0
	while ch.trim0 and n > 2 and (pts[2] - pts[1]).Magnitude < ch.trim0 + 0.5 do
		table.remove(pts, 2)
		if widths then table.remove(widths, 2) end
		n -= 1
		dropped += 1
	end
	while ch.trim1 and n > 2 and (pts[n - 1] - pts[n]).Magnitude < ch.trim1 + 0.5 do
		table.remove(pts, n - 1)
		if widths then table.remove(widths, n - 1) end
		n -= 1
		dropped += 1
	end
	assert(dropped == 0 or not (ch.junctions or ch.tunnel), ch.name .. ": a trim swallowed a point of a chain with indexed features")
	if ch.trim0 then pts[1] += (pts[2] - pts[1]).Unit * ch.trim0 end
	if ch.trim1 then pts[n] += (pts[n - 1] - pts[n]).Unit * ch.trim1 end
	local secs = L.sections(pts, nil, false)
	if ch.closed then
		local joint = L.sections({ pts[n - 1], pts[1], pts[2] }, nil, false)[2]
		secs[1], secs[n] = joint, joint
	end
	local arc = { 0 }
	for i = 1, n - 1 do
		arc[i + 1] = arc[i] + (pts[i + 1] - pts[i]).Magnitude
	end
	local total = arc[n]
	local function width(i: number): number
		return if widths then widths[i] else ch.width
	end
	-- gaps: [1] = right of travel, [-1] = left (barriers); lamps and paint stop at crossings
	local gaps = { [1] = table.clone((ch.barrierGaps or {})[1] or {}), [-1] = table.clone((ch.barrierGaps or {})[-1] or {}) }
	local lampGaps = { [1] = table.clone(ch.lampGaps or {}), [-1] = table.clone(ch.lampGaps or {}) }
	local noPaint = table.clone(ch.noPaint or {})
	local bars = {} -- stop lines: { at = studs along, side = 1 | -1 }
	if ch.tunnel then
		local lo, hi = arc[ch.tunnel.i0], arc[ch.tunnel.i1]
		for _, s in { 1, -1 } do
			table.insert(gaps[s], { lo - 1, hi + 1 })
			table.insert(lampGaps[s], { lo - 24, hi + 24 })
		end
	end
	for _, m in ch.mouths or {} do
		-- an opening in one side's barrier: { side = 1 | -1, half =, at = studs along | x = on a due-east leg }
		local at = m.at or (m.i and arc[m.i])
		if not at then
			for i = 1, n - 1 do
				if pts[i].X <= m.x and pts[i + 1].X >= m.x and math.abs(pts[i].Z - pts[i + 1].Z) < 0.01 then
					at = arc[i] + (m.x - pts[i].X) / (pts[i + 1].X - pts[i].X) * (arc[i + 1] - arc[i])
				end
			end
		end
		assert(at, "mouth not on the chain")
		table.insert(gaps[m.side], { at - m.half, at + m.half })
		table.insert(lampGaps[m.side], { at - m.half - 12, at + m.half + 12 })
	end
	for _, j in ch.junctions or {} do
		-- a crossing the chain runs through: no paint in its box, no lamp near it, a stop line each way
		local at = arc[j.i]
		table.insert(noPaint, { at - j.half - 1.5, at + j.half + 1.5 })
		for _, s in { 1, -1 } do table.insert(lampGaps[s], { at - j.half - 16, at + j.half + 16 }) end
		table.insert(bars, { at = at - j.half - 4, side = 1 })
		table.insert(bars, { at = at + j.half + 4, side = -1 })
	end
	-- openings in a side's barrier at the chain's two ends (a junction there); no lamp in or beside one
	for _, g in { ch.gapStart, ch.gapStart2 } do
		table.insert(gaps[g.side], { -1, g.len })
		table.insert(lampGaps[g.side], { -1, g.len + 14 })
	end
	for _, g in { ch.gapEnd, ch.gapEnd2 } do
		table.insert(gaps[g.side], { total - g.len, total + 1 })
		table.insert(lampGaps[g.side], { total - g.len - 14, total + 1 })
	end
	if ch.stop0 then
		table.insert(bars, { at = 2.5, side = -1 })
		for _, s in { 1, -1 } do table.insert(lampGaps[s], { -1, 14 }) end
	end
	if ch.stop1 then
		table.insert(bars, { at = total - 2.5, side = 1 })
		for _, s in { 1, -1 } do table.insert(lampGaps[s], { total - 14, total + 1 }) end
	end
	local surf = C.with(C.ROAD, { Parent = folder, CastShadow = if C.noGroundShadows and not ch.raised then false else nil })
	local barrierP = C.with(C.BARRIER, { Name = "Barrier", Parent = folder })
	local lampStep = ch.lampStep or (if highway then 120 else 160)
	local nextLamp = { [1] = lampStep / 2, [-1] = lampStep }
	local decks, barriers, lamps, piers = 0, 0, 0, 0
	pierParams.IgnoreWater = ch.seaPiers == true
	local function name(list: { BasePart })
		for _, p in list do
			p.Name = "Deck"
			decks += 1
		end
	end
	for i = 1, n - 1 do
		local s1, s2 = secs[i], secs[i + 1]
		local A0, A1 = arc[i], arc[i + 1]
		local len = A1 - A0
		if len < 0.05 then continue end
		local w1, w2 = width(i), width(i + 1)
		if math.abs(w1 - w2) < 0.01 then
			name(L.quad(s1, s2, -w1 / 2, w1 / 2, THICK, surf))
		else
			-- a widening: the narrower width straight through, and a wedge each side
			local core = math.min(w1, w2)
			name(L.quad(s1, s2, -core / 2, core / 2, THICK, surf))
			for _, side in { 1, -1 } do
				local a, b = L.secPoint(s1, side * core / 2), L.secPoint(s1, side * w1 / 2)
				local c, d = L.secPoint(s2, side * core / 2), L.secPoint(s2, side * w2 / 2)
				if (b - a).Magnitude > 0.05 then name(L.triangle(a, b, d, THICK, surf)) end
				if (d - c).Magnitude > 0.05 then name(L.triangle(a, d, c, THICK, surf)) end
			end
		end
		local up = L.secUp(s1)
		local function strip(s: number, d0: number, d1: number, wd: number, color: Color3)
			local a1, b1 = L.secPoint(s1, s), L.secPoint(s2, s)
			local a, b = a1:Lerp(b1, (d0 - A0) / len), a1:Lerp(b1, (d1 - A0) / len)
			if (b - a).Magnitude >= 0.5 then
				L.paintLine(a, b, wd, color, { up = up })
			end
		end
		local function solid(s: number, wd: number, color: Color3)
			for _, iv in cut(A0, A1, noPaint) do strip(s, iv[1], iv[2], wd, color) end
		end
		local function dashed(s: number, dash: number, period: number, color: Color3)
			local k = math.floor(A0 / period)
			while k * period < A1 do
				local d0, d1 = math.max(A0, k * period), math.min(A1, k * period + dash)
				if d1 > d0 + 0.5 and not inAny((d0 + d1) / 2, noPaint) then strip(s, d0, d1, 0.5, color) end
				k += 1
			end
		end
		local lanesW = if highway then 66 else math.min(w1, w2)
		solid(lanesW / 2 - 1.5, 0.6, white)
		solid(-lanesW / 2 + 1.5, 0.6, white)
		solid(0.7, 0.45, yellow)
		solid(-0.7, 0.45, yellow)
		if highway then
			for _, s in { -22, -11, 11, 22 } do dashed(s, 12, 40, white) end
		elseif ch.lanes == 4 then
			for _, s in { -lanesW / 4, lanesW / 4 } do dashed(s, 10, 30, white) end
		end
		-- stop lines across the inbound lanes
		for _, bar in bars do
			if bar.at >= A0 and bar.at < A1 then
				local sec = lerpSec(s1, s2, (bar.at - A0) / len)
				L.paintLine(L.secPoint(sec, bar.side * 1.6), L.secPoint(sec, bar.side * (lanesW / 2 - 1.2)), 1.2, white, { up = up })
			end
		end
		if highway or ch.barriers then
			for _, side in { 1, -1 } do
				for _, iv in cut(A0, A1, gaps[side]) do
					local a1, b1 = L.secPoint(s1, side * (w1 / 2 + 1)), L.secPoint(s2, side * (w2 / 2 + 1))
					local a, b = a1:Lerp(b1, (iv[1] - A0) / len), a1:Lerp(b1, (iv[2] - A0) / len)
					if (b - a).Magnitude > 1 then
						L.beam(a + up * 3.2, b + up * 3.2, 2, 4.2, up, barrierP, 0.4)
						barriers += 1
					end
				end
			end
		end
		for _, side in { 1, -1 } do
			while nextLamp[side] < A1 do
				local d = nextLamp[side]
				if d >= A0 and not inAny(d, lampGaps[side]) then
					local u = (d - A0) / len
					local sec = lerpSec(s1, s2, u)
					local w = w1 + (w2 - w1) * u
					local base = L.secPoint(sec, side * (w / 2 + (if highway then 4 else 3)))
					if ch.deckLamps then
						-- a raised deck: the lamp stands on the barrier (none where the barrier is open)
						if not inAny(d, gaps[side]) then
							local on = L.secPoint(sec, side * (w / 2 + 1)) + up * 3.2
							C.lamp(folder, on, -sec.r * side, { height = 16, arm = 6, name = "DeckLamp", sink = 0 })
						else
							lamps -= 1
						end
					elseif highway then
						C.lamp(folder, V3(base.X, base.Y - TOP - 0.2, base.Z), -sec.r * side, { height = 30, arm = 12, name = "HighwayLamp" })
					else
						C.lamp(folder, V3(base.X, base.Y - TOP - 0.2, base.Z), -sec.r * side, { height = 22, arm = 7, brightness = 3.6, name = "StreetLamp" })
					end
					lamps += 1
				end
				nextLamp[side] += lampStep
			end
		end
		-- piers under a raised deck, every 72 studs (none where a road passes below)
		if ch.piers then
			local step = ch.pierStep or 72
			local k0 = math.ceil(A0 / step)
			while k0 * step < A1 do
				local sec = lerpSec(s1, s2, (k0 * step - A0) / len)
				local under = sec.c.Y - THICK
				local rr = workspace:Raycast(V3(sec.c.X, under - 1, sec.c.Z), V3(0, -(under + 80), 0), pierParams)
				if rr and rr.Instance == workspace.Terrain and under - rr.Position.Y > 4 then
					local g = rr.Position.Y
					local conc = { Material = Enum.Material.Concrete, MaterialVariant = L.MV.OldConcrete, Color = L.C.Concrete, Parent = folder }
					local yaw = CFrame.Angles(0, math.atan2(sec.t.X, sec.t.Z), 0)
					for _, sx in (if highway then { -18, 18 } else { 0 }) do
						local q = L.secPoint(sec, sx)
						L.part(C.with(conc, { Name = "Pier", Size = V3(6, under - 3 - g + 3, 6), CFrame = CFrame.new(q.X, (under - 3 + g - 3) / 2, q.Z) * yaw }))
						piers += 1
					end
					local capC = V3(sec.c.X, under - 1.5, sec.c.Z)
					L.part(C.with(conc, { Name = "PierCap", Size = V3(if highway then 56 else 30, 3, 7), CFrame = CFrame.lookAt(capC, capC + sec.t) }))
				end
				k0 += 1
			end
		end
		state.done += 1
		if state.done % 4 == 0 then task.wait() end
	end
	if ch.endPad then
		-- a round pad at the chain's end (a cylinder on its side: a flat, solid top), 0.03 under the deck
		local e = pts[n]
		L.part(C.with(C.ROAD, { Name = "EndPad", Shape = Enum.PartType.Cylinder, Size = V3(THICK, ch.endPad * 2, ch.endPad * 2),
			CFrame = CFrame.new(e.X, e.Y - THICK / 2 - 0.03, e.Z) * CFrame.Angles(0, 0, math.pi / 2), Parent = folder }))
	end
	if ch.endWall then
		-- across the whole deck and the side barriers' ends, standing on the deck's last 2 studs
		local s = secs[n]
		local up = L.secUp(s)
		local back = -s.t * 1
		local reach = width(n) / 2 + 2
		local wall = L.beam(L.secPoint(s, -reach) + up * 3.2 + back, L.secPoint(s, reach) + up * 3.2 + back, 2, 4.2, up, C.with(barrierP, { Name = "EndWall" }), 0)
		wall:SetAttribute("MXEnd", true)
		barriers += 1
	end
	local parts, lights, guis = C.count(folder)
	-- (the terrain is capped only under decks that lie on the ground: under a raised one the grass stays)
	if not ch.raised then table.insert(state.capFolders, folder) end
	local key = ch.root or "Bayline"
	local s = state.sum[key] or { chains = 0, len = 0, decks = 0, barriers = 0, lamps = 0, parts = 0, lights = 0, guis = 0 }
	s.chains += 1; s.len += total; s.decks += decks; s.barriers += barriers; s.lamps += lamps; s.parts += parts; s.lights += lights; s.guis += guis
	state.sum[key] = s
end

local function wanted(ch: any): boolean
	return not only or only == ch.name or only == (ch.root or "Bayline")
end
for _, ch in W.Chains do
	if wanted(ch) then state.total += #ch.pts - 1 end
end
C.waypoint("Before " .. LABEL .. " roads" .. (if only then " (" .. only .. ")" else ""))
task.spawn(function()
	local ok, err = pcall(function()
		local roots = {}
		for _, ch in W.Chains do
			if wanted(ch) then
				state.chain = ch.name
				buildChain(ch)
				roots[rootOf(ch)] = true
			end
		end
		-- (stage 1's turning plaza at the West Gate is gone: the boulevard runs on from there)
		local j = roads:FindFirstChild("Bayline") and roads.Bayline:FindFirstChild("Joints")
		if j then j:Destroy() end
		for key, s in state.sum do
			table.insert(state.report, ("%s: %d chains, %.0f studs, decks %d, barriers %d, lamps %d; parts %d, lights %d, paint guis %d"):format(key, s.chains, s.len, s.decks, s.barriers, s.lamps, s.parts, s.lights, s.guis))
		end
		-- a street lamp that stands under a raised deck and reaches it is taken out
		local culled = 0
		for _, ch in W.Chains do
			if not ch.raised then continue end
			for i = 1, #ch.pts - 1 do
				local a, b = ch.pts[i], ch.pts[i + 1]
				local mid = (a + b) / 2
				local dir = V3(b.X - a.X, 0, b.Z - a.Z)
				local len = dir.Magnitude
				local w = if ch.widths then math.max(ch.widths[i], ch.widths[i + 1]) else ch.width
				local cf = CFrame.lookAt(V3(mid.X, mid.Y - 20, mid.Z), V3(mid.X, mid.Y - 20, mid.Z) + dir)
				local op = OverlapParams.new()
				op.FilterType = Enum.RaycastFilterType.Include
				op.FilterDescendantsInstances = { roads }
				for _, part in workspace:GetPartBoundsInBox(cf, V3(w + 10, 38, len + 2), op) do
					local m = part.Parent
					if m and m:IsA("Model") and (m.Name == "StreetLamp" or m.Name == "HighwayLamp") and m.Parent then
						m:Destroy()
						culled += 1
					end
				end
			end
		end
		table.insert(state.report, ("street lamps under raised decks taken out: %d"):format(culled))
		state.phase = "terrain caps"
		local list = table.clone(state.capFolders)
		local tun = C.map.CityStunts:FindFirstChild("BaylineTunnel")
		if tun and roots[roads:FindFirstChild("Bayline")] then table.insert(list, tun) end
		local cols, parts = L.clearTerrainUnderSurfaces(list, 1.2)
		table.insert(state.report, ("terrain capped under %d level surfaces: %d voxel columns lowered"):format(parts, cols))
	end)
	state.err = if ok then nil else tostring(err)
	state.finished = true
	C.waypoint(LABEL .. " roads" .. (if only then " (" .. only .. ")" else ""))
end)
return "roads started: " .. state.total .. " segments; poll _G." .. JOB .. "_Roads"
