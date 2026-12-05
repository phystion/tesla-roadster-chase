-- map-update/build/20_roads.lua: lays every NEW RoadNetwork chain (RoadNetwork.Expansion, chains with new = true) the
-- way build/map/roads.lua's buildChain lays the old ones: the deck (2 thick, DP Road Wet), the painted lines
-- (L.paintLine: SurfaceGui strokes on the deck), DP Barrier jersey barriers, sound walls, piers under raised decks,
-- lamps, sidewalks. What differs, on purpose:
--   * joints butt (a road ending at another is trimmed to its edge exactly; nothing overlaps in one plane); at an old
--     road's node a filler 0.04 lower runs 6 studs under the old deck (the old edge may be a kink of two chords)
--   * junctions where only chain ends meet get a pad: a square one where the roads are square to each other, else a
--     round one 0.04 proud
--   * lamps: 3 parts (Pole, Head, Glow) + one unshadowed SpotLight; expressway every 60 studs on both sides
--     (staggered), streets every 80 on alternating sides; none in tunnels
--   * barriers: expressway both sides, raised decks both sides, style.barrier "drop": only where the ground falls
--     away beside the road (Summit Pass, the loop ramp)
--   * Northgate's sidewalks are cut per side and their corners filled
-- Owns Map.Roads.Expansion.Chains (a folder per chain) and Map.Roads.Expansion.Junctions. Run after 10_terrain.lua.
-- The tunnels' shells, the features (toll, parking areas, gantries ...) and the railway are other builders.
local G = ...
G.check("20_roads")
local L = G.lib()
local RN = G.roads()
local W = G.load("build/world.lua", G)
local K = G.load("build/kit.lua", G, L)
local XP = RN.Expansion
local N = RN.Nodes
local V3 = Vector3.new
local UP = Vector3.yAxis
local MAT = Enum.Material
local TOP, THICK = K.TOP, K.THICK
local C = L.C

local state = { phase = "start", done = 0, total = 0 }
_G.MU_Roads = state
G.waypoint("Before map update roads")
local root = K.rootRoads()
local chainsF = K.own(root, "Chains")
local padsF = K.own(root, "Junctions")
local corr = W.corridors()
local oldHalf = W.oldHalf
local report = {}
local function say(fmt: string, ...)
	table.insert(report, string.format(fmt, ...))
end

-- the new chains --------------------------------------------------------------------------------
local chains = {}
for i = XP.FirstChain, XP.LastChain do
	table.insert(chains, RN.Chains[i])
end
state.total = #chains
local function flatDir(a: Vector3, b: Vector3): Vector3
	return V3(b.X - a.X, 0, b.Z - a.Z).Unit
end
-- which edges of a chain carry a sidewalk (chain.sidewalk, between style.sidewalkFrom and sidewalkTo)
local swEdge = {}
for _, ch in chains do
	local t = {}
	if ch.sidewalk then
		local from, to = 1, #ch.nodes
		if ch.style.sidewalkFrom then
			from = table.find(ch.nodes, ch.style.sidewalkFrom) :: number
			to = table.find(ch.nodes, ch.style.sidewalkTo) :: number
		end
		for i = from, to - 1 do
			t[i] = true
		end
	end
	swEdge[ch] = t
end
-- arms: every chain's way out of a node: { ch, i (the node's index in it), dir, width, sw, through }
local armsAt: { [string]: { any } } = {}
for _, ch in chains do
	for i, name in ch.nodes do
		local list = armsAt[name]
		if not list then
			list = {}
			armsAt[name] = list
		end
		local interior = i > 1 and i < #ch.nodes
		if i > 1 then
			table.insert(list, { ch = ch, i = i, dir = flatDir(N[name], N[ch.nodes[i - 1]]), width = ch.width, sw = if swEdge[ch][i - 1] then ch.sidewalk else 0, through = interior, edge = RN.edgeBetween(ch.nodes[i - 1], name) })
		end
		if i < #ch.nodes then
			table.insert(list, { ch = ch, i = i, dir = flatDir(N[name], N[ch.nodes[i + 1]]), width = ch.width, sw = if swEdge[ch][i] then ch.sidewalk else 0, through = interior, edge = RN.edgeBetween(name, ch.nodes[i + 1]) })
		end
	end
end
local function throughChain(name: string, except: any): any
	for _, a in armsAt[name] or {} do
		if a.through and a.ch ~= except then
			return a.ch
		end
	end
	return nil
end

-- junctions of chain ends only ---------------------------------------------------------------------
-- kind: "join" (two chains in line, same width: nothing to build), "square" (roads square to each other:
-- a box, every arm trimmed to it), "round" (a disc 0.04 proud, nothing trimmed)
local junction: { [string]: any } = {}
for name, arms in armsAt do
	local anyThrough = false
	local chainSet = {}
	local nChains = 0
	for _, a in arms do
		if a.through then
			anyThrough = true
		end
		if not chainSet[a.ch] then
			chainSet[a.ch] = true
			nChains += 1
		end
	end
	if not anyThrough and nChains >= 2 and not oldHalf[name] then
		local j: any = { name = name, arms = arms }
		if #arms == 2 and arms[1].dir:Dot(arms[2].dir) < -0.998 and arms[1].width == arms[2].width then
			j.kind = "join"
		else
			local u = arms[1].dir
			local square = true
			for _, a in arms do
				local d = math.abs(a.dir:Dot(u))
				if d > 0.02 and d < 0.9998 then
					square = false
				end
			end
			if square then
				j.kind = "square"
				j.u, j.v = u, u:Cross(UP)
				local hu, hv = 0, 0 -- half extent along u (set by the arms along v) and along v
				for _, a in arms do
					if math.abs(a.dir:Dot(u)) > 0.9 then
						hv = math.max(hv, a.width / 2)
					else
						hu = math.max(hu, a.width / 2)
					end
				end
				-- a lone axis (an L's arm has no partner across): the box is as long as the other road is wide
				if hu == 0 then
					hu = hv
				end
				if hv == 0 then
					hv = hu
				end
				j.hu, j.hv = hu, hv
			else
				j.kind = "round"
				local w = 0
				for _, a in arms do
					w = math.max(w, a.width)
				end
				j.r = w * 0.72
			end
		end
		junction[name] = j
	end
end

-- how far a chain's end is trimmed back from its end node
local function trimAt(ch: any, name: string, toward: Vector3): number
	if oldHalf[name] then
		return oldHalf[name]
	end
	local th = throughChain(name, ch)
	if th then
		return th.width / 2
	end
	local j = junction[name]
	if j and j.kind == "square" then
		return if math.abs(toward:Dot(j.u)) > 0.9 then j.hu else j.hv
	end
	return 0
end

-- helpers -----------------------------------------------------------------------------------------
local function cut(a0: number, a1: number, gaps: { { number } }): { { number } }
	local parts = { { a0, a1 } }
	for _, g in gaps do
		local nextParts = {}
		for _, p in parts do
			if g[2] <= p[1] or g[1] >= p[2] then
				table.insert(nextParts, p)
			else
				if g[1] > p[1] then
					table.insert(nextParts, { p[1], g[1] })
				end
				if g[2] < p[2] then
					table.insert(nextParts, { g[2], p[2] })
				end
			end
		end
		parts = nextParts
	end
	return parts
end
local function inAny(d: number, ranges: { { number } }, pad: number?): boolean
	for _, r in ranges do
		if d > r[1] - (pad or 0) and d < r[2] + (pad or 0) then
			return true
		end
	end
	return false
end
local function lerpSec(a: any, b: any, u: number): any
	return { c = a.c:Lerp(b.c, u), r = a.r:Lerp(b.r, u).Unit, m = 1 + (a.m - 1) * (1 - u) + (b.m - 1) * u, bank = 0, t = a.t:Lerp(b.t, u).Unit }
end
local white, yellow = C.LineWhite, C.LineYellow
local function strip(s1: any, s2: any, s: number, u0: number, u1: number, width: number, color: Color3)
	local a1, b1 = L.secPoint(s1, s), L.secPoint(s2, s)
	local a, b = a1:Lerp(b1, u0), a1:Lerp(b1, u1)
	if (b - a).Magnitude < 0.5 then
		return
	end
	L.paintLine(a, b, width, color, { up = L.secUp(s1) })
end

-- features that open the loop's barrier: parking area mouths and the toll plaza's aprons { node, side unit, d0, d1 }
local featureGaps = {}
for _, key in { "PA1", "PA2" } do
	local f = W.feature[key]
	table.insert(featureGaps, { node = f.node, out = f.out, a = -f.length / 2, b = -f.length / 2 + f.open })
	table.insert(featureGaps, { node = f.node, out = f.out, a = f.length / 2 - f.open, b = f.length / 2 })
	table.insert(featureGaps, { node = f.node, out = f.out, a = -f.length / 2, b = f.length / 2, lampsOnly = true })
end
do
	local f = W.feature.Toll
	table.insert(featureGaps, { node = f.node, out = f.out, a = -f.length / 2, b = f.length / 2 })
	table.insert(featureGaps, { node = f.node, out = -f.out, a = -f.length / 2, b = f.length / 2 })
end

local totals = { decks = 0, barriers = 0, lamps = 0, piers = 0, walks = 0, walls = 0 }
local lampCount = 0

local function buildChain(ch: any)
	local kind, w = ch.kind, ch.width
	local st = ch.style or {}
	local folder = L.folder(chainsF, ch.name, true)
	local n = #ch.nodes
	local pts = {}
	for i, nm in ch.nodes do
		pts[i] = N[nm] + V3(0, TOP, 0)
	end
	local raw1, rawN = pts[1], pts[n]
	local t0 = trimAt(ch, ch.nodes[1], (pts[2] - pts[1]).Unit)
	local t1 = trimAt(ch, ch.nodes[n], (pts[n - 1] - pts[n]).Unit)
	if t0 > 0 then
		pts[1] = pts[1] + (pts[2] - pts[1]).Unit * t0
	end
	if t1 > 0 then
		pts[n] = pts[n] + (pts[n - 1] - pts[n]).Unit * t1
	end
	local secs = L.sections(pts, nil, false)
	local arc = { 0 }
	for i = 1, n - 1 do
		arc[i + 1] = arc[i] + L.flat(pts[i + 1] - pts[i]).Magnitude
	end
	-- a node's own place along the chain (a trimmed end's node lies behind arc 0 / past the last arc)
	local function centre(k: number): number
		return if k == 1 then arc[1] - t0 elseif k == n then arc[n] + t1 else arc[k]
	end
	local edges = {}
	for i = 1, n - 1 do
		edges[i] = RN.edgeBetween(ch.nodes[i], ch.nodes[i + 1])
	end

	-- gaps per side: barriers (and edge lines, lamps) stop where another chain arrives; sidewalks at junction boxes
	local gaps = { [1] = {}, [-1] = {} }
	local lampGaps = { [1] = {}, [-1] = {} }
	local walkCuts = { [1] = {}, [-1] = {} }
	for k, name in ch.nodes do
		local sec = secs[k]
		local j = junction[name]
		for _, a in armsAt[name] or {} do
			if a.ch ~= ch then
				local side = a.dir:Dot(sec.r)
				if math.abs(side) > 0.5 then
					local s = if side > 0 then 1 else -1
					local half = a.width / 2 + 10
					table.insert(gaps[s], { centre(k) - half, centre(k) + half })
					table.insert(lampGaps[s], { centre(k) - half - 8, centre(k) + half + 8 })
					table.insert(walkCuts[s], { centre(k) - a.width / 2 - a.sw, centre(k) + a.width / 2 + a.sw })
				end
			end
		end
		-- this chain ends here: its sidewalks stop at the junction box (+ the corner the other road's sidewalk takes)
		if (k == 1 or k == n) and (j or throughChain(name, ch)) then
			local depth = 0
			local box = if k == 1 then t0 else t1
			for _, a in armsAt[name] do
				if a.ch ~= ch and math.abs(a.dir:Dot(sec.t)) < 0.5 then
					depth = math.max(depth, a.sw)
				end
			end
			if j and j.kind == "square" and depth == 0 then
				depth = ch.sidewalk or 0
			end
			for _, s in { 1, -1 } do
				table.insert(walkCuts[s], { centre(k) - box - depth, centre(k) + box + depth })
			end
		end
	end
	for _, fg in featureGaps do
		local k = table.find(ch.nodes, fg.node)
		if k then
			local sec = secs[k]
			local s = if fg.out:Dot(sec.r) > 0 then 1 else -1
			local along = if W.feature.PA1.node == fg.node then W.feature.PA1.along elseif W.feature.PA2.node == fg.node then W.feature.PA2.along else W.feature.Toll.along
			local sign = if along:Dot(sec.t) > 0 then 1 else -1
			local g0, g1 = centre(k) + sign * fg.a, centre(k) + sign * fg.b
			local iv = { math.min(g0, g1), math.max(g0, g1) }
			if not fg.lampsOnly then
				table.insert(gaps[s], iv)
			end
			table.insert(lampGaps[s], { iv[1] - 6, iv[2] + 6 })
		end
	end

	local surf = K.with(if kind == "dirt" then K.DIRT else K.ROAD, { Parent = folder })
	local highway = kind == "highway"
	local isTunnelChain = st.tunnel ~= nil
	local nextLamp = { [1] = 30, [-1] = 30 }
	if st.lamps then
		nextLamp[1] = st.lamps / 2
		nextLamp[-1] = if highway then st.lamps else st.lamps * 1.5
	end
	local lampStep = if st.lamps then (if highway then st.lamps else st.lamps * 2) else nil
	local walkP = K.with(K.SIDEWALK, { Name = "Sidewalk", Parent = folder })
	local barrierP = K.with(K.BARRIER, { Name = "Barrier", Parent = folder })

	for i = 1, n - 1 do
		local s1, s2 = secs[i], secs[i + 1]
		local e = edges[i]
		local deck = e.deck
		local A0, A1 = arc[i], arc[i + 1]
		local len = A1 - A0
		if len < 0.05 then
			continue
		end
		local made = L.quad(s1, s2, -w / 2, w / 2, THICK, surf)
		for _, p in made do
			p.Name = "Deck"
		end
		totals.decks += #made
		local up = L.secUp(s1)
		local function solid(s: number, width: number, color: Color3, side: number?)
			local list = if side then cut(A0, A1, gaps[side]) else { { A0, A1 } }
			for _, iv in list do
				strip(s1, s2, s, (iv[1] - A0) / len, (iv[2] - A0) / len, width, color)
			end
		end
		local function dashed(s: number, dash: number, period: number, color: Color3)
			local k = math.floor(A0 / period)
			while k * period < A1 do
				local d0, d1 = math.max(A0, k * period), math.min(A1, k * period + dash)
				if d1 > d0 + 0.5 then
					strip(s1, s2, s, (d0 - A0) / len, (d1 - A0) / len, 0.5, color)
				end
				k += 1
			end
		end
		local function barrier(side: number, name: string?)
			for _, iv in cut(A0, A1, gaps[side]) do
				local s = side * (w / 2 + 1)
				local a1, b1 = L.secPoint(s1, s), L.secPoint(s2, s)
				local a, b = a1:Lerp(b1, (iv[1] - A0) / len), a1:Lerp(b1, (iv[2] - A0) / len)
				if (b - a).Magnitude > 1 then
					local p = table.clone(barrierP)
					p.Name = name or "Barrier"
					L.beam(a + up * 3.2, b + up * 3.2, 2, 4.2, up, p, 0.4)
					totals.barriers += 1
				end
			end
		end
		-- paint (style.plainCurves: none on a tight curve's wedges, a paint canvas each)
		if st.plainCurves and not L.isBox(s1, s2) then
			-- nothing
		elseif highway then
			solid(w / 2 - 1.5, 0.6, white, 1)
			solid(-w / 2 + 1.5, 0.6, white, -1)
			solid(0.7, 0.45, yellow)
			solid(-0.7, 0.45, yellow)
			for _, s in { -22, -11, 11, 22 } do
				dashed(s, 12, 40, white)
			end
		elseif kind == "road" then
			solid(w / 2 - 1.5, 0.6, white)
			solid(-w / 2 + 1.5, 0.6, white)
			if (ch.lanes or 2) >= 4 then
				solid(0.7, 0.45, yellow)
				solid(-0.7, 0.45, yellow)
				for _, s in { -w / 4, w / 4 } do
					dashed(s, 10, 30, white)
				end
			else
				dashed(0, 10, 26, yellow)
			end
		end
		-- barriers
		if deck ~= "tunnel" and not isTunnelChain then
			if highway or deck == "air" then
				barrier(1)
				barrier(-1)
			elseif st.barrier == "drop" then
				-- a barrier where the ground falls away beside the road
				local mid = lerpSec(s1, s2, 0.5)
				for _, side in { 1, -1 } do
					local q = L.secPoint(mid, side * (w / 2 + 7))
					local g = K.groundY(q.X, q.Z)
					-- (the viewpoint's lay-by opens off the top south row: 22_features puts the barrier on its outer edge)
					local vp = W.feature.Viewpoint
					local atView = st.pass and math.abs(mid.c.Z - vp.rowZ) < 1 and mid.c.X > vp.x0 and mid.c.X < vp.x1 and q.Z > mid.c.Z
					if (g == nil or q.Y - g > 3) and not atView then
						barrier(side)
					end
				end
			end
			-- the sound wall on the barrier (the Ring's)
			for _, sw in st.soundWall or {} do
				local dm = (A0 + A1) / 2
				if dm > sw[1] and dm < sw[2] then
					local s = sw[3] * (w / 2 + 1)
					local a, b = L.secPoint(s1, s), L.secPoint(s2, s)
					L.beam(a + up * 8.6, b + up * 8.6, 0.4, 5.4, up, {
						Name = "SoundWall", Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = K.PANEL, Parent = folder, CanQuery = false, CastShadow = true,
					}, 0.3)
					totals.walls += 1
				end
			end
		end
		-- lamps
		if lampStep and deck ~= "tunnel" and not isTunnelChain then
			for _, side in { 1, -1 } do
				while nextLamp[side] < A1 do
					local d = nextLamp[side]
					if d >= A0 and not inAny(d, lampGaps[side]) then
						local sec = lerpSec(s1, s2, (d - A0) / len)
						local inward = -sec.r * side
						if highway and deck == "air" then
							-- on the barrier
							local base = L.secPoint(sec, side * (w / 2 + 1)) + up * 3.2
							K.lamp(folder, base, inward, { height = 16, arm = 6, name = "DeckLamp", sink = 0 })
							lampCount += 1
						elseif highway then
							local base = L.secPoint(sec, side * (w / 2 + 4))
							local dd = corr(base.X, base.Z)
							if dd == nil or dd > 1 then -- never on another road's bed
								K.lamp(folder, V3(base.X, base.Y - TOP - 0.2, base.Z), inward, { height = 30, arm = 12, name = "HighwayLamp" })
								lampCount += 1
							end
						elseif deck ~= "air" then
							local onWalk = swEdge[ch][i] == true
							local off = if onWalk then w / 2 + 2.2 else w / 2 + 3
							local base = L.secPoint(sec, side * off)
							local dd = corr(base.X, base.Z)
							if onWalk or dd == nil or dd > 1 then
								K.lamp(folder, V3(base.X, base.Y - TOP + (if onWalk then 0.9 else -0.2), base.Z), inward, { height = 22, arm = 7, brightness = 3.6, name = "StreetLamp" })
								lampCount += 1
							end
						end
					end
					nextLamp[side] += lampStep
				end
			end
		end
		-- sidewalks
		if swEdge[ch][i] then
			local sw = ch.sidewalk
			for _, side in { 1, -1 } do
				for _, iv in cut(A0, A1, walkCuts[side]) do
					if iv[2] - iv[1] > 0.5 then
						local sa, sb = lerpSec(s1, s2, (iv[1] - A0) / len), lerpSec(s1, s2, (iv[2] - A0) / len)
						sa.c += UP * 0.5
						sb.c += UP * 0.5
						if side == 1 then
							L.quad(sa, sb, w / 2, w / 2 + sw, THICK, walkP)
						else
							L.quad(sa, sb, -w / 2 - sw, -w / 2, THICK, walkP)
						end
						totals.walks += 1
					end
				end
			end
		end
		L.breathe(30)
	end

	-- crosswalks at the mouth of every sidewalk street (painted zebra, 6 long)
	if ch.sidewalk and ch.district == "Northgate" then
		for _, e2 in { { 1, 2, 1 }, { n, n - 1, -1 } } do
			local k = e2[1]
			if swEdge[ch][math.min(k, e2[2])] and (junction[ch.nodes[k]] or throughChain(ch.nodes[k], ch)) then
				local sA, sB = secs[k], secs[e2[2]]
				local segLen = L.flat(pts[e2[2]] - pts[k]).Magnitude
				local d0, d1 = 3, 9
				if segLen > 14 then
					local up = L.secUp(sA)
					for sx = -w / 2 + 2.5, w / 2 - 2.5, 2.6 do
						local pa = L.secPoint(lerpSec(sA, sB, d0 / segLen), sx)
						local pb = L.secPoint(lerpSec(sA, sB, d1 / segLen), sx)
						L.paintLine(pa, pb, 1.3, white, { up = up })
					end
				end
			end
		end
	end

	-- a filler under an old road's edge (the old deck's edge there can be a kink of two chords)
	for _, e2 in { { 1, 2, raw1 }, { n, n - 1, rawN } } do
		local name = ch.nodes[e2[1]]
		if oldHalf[name] then
			local dir = L.flat(pts[e2[2]] - pts[e2[1]]).Unit
			local edgePt = e2[3] + dir * oldHalf[name]
			local a, b = edgePt - dir * 6 - UP * 0.04, edgePt + dir * 0.5 - UP * 0.04
			L.beam(V3(a.X, e2[3].Y - 0.04, a.Z), V3(b.X, e2[3].Y - 0.04, b.Z), w, THICK, UP, K.with(surf, { Name = "Filler" }), 0)
			totals.decks += 1
		end
	end

	-- piers under raised stretches: every 72 studs where the deck is 7+ over the ground, never on a road or the railway
	do
		local d = 36
		local i = 1
		while d < arc[n] do
			while i < n - 1 and arc[i + 1] < d do
				i += 1
			end
			if edges[i].deck == "air" then
				local sec = lerpSec(secs[i], secs[i + 1], (d - arc[i]) / (arc[i + 1] - arc[i]))
				local under = sec.c.Y - THICK
				local offs = if highway then { -20, 20 } else { 0 }
				local feet = {}
				local ok = true
				for _, off in offs do
					local p = L.secPoint(sec, off)
					local g = K.groundY(p.X, p.Z, under - 0.5)
					local dd = corr(p.X, p.Z)
					local onRail = math.abs(p.X + 560) < 14 and p.Z < -1490 and p.Z > -1800
					if g == nil or under - g < 7 or (dd and dd < 5) or onRail then
						ok = false
					else
						table.insert(feet, { p, g })
					end
				end
				if ok then
					for _, f in feet do
						-- from 1.5 under the ground up to the cap's underside (the cap is 3 thick under the deck)
						local h = (under - 3) - (f[2] - 1.5)
						local pc = V3(f[1].X, f[2] - 1.5 + h / 2, f[1].Z)
						L.part(K.with(K.CONCRETE, { Name = "Pier", Size = V3(if highway then 6 else 5, h, if highway then 6 else 5),
							CFrame = CFrame.lookAt(pc, pc + sec.t), Parent = folder }))
						totals.piers += 1
					end
					local capC = sec.c - UP * (THICK + 1.5)
					L.part(K.with(K.CONCRETE, { Name = "PierCap", Size = V3(if highway then 56 else w - 6, 3, 7), CFrame = CFrame.lookAt(capC, capC + sec.t), Parent = folder }))
					totals.piers += 1
				end
			end
			d += 72
		end
	end
	local parts, lights, guis = K.count(folder)
	say("%-16s %6.0f studs: %4d parts, %3d lights, %3d paint guis", ch.name, arc[n] + t0 + t1, parts, lights, guis)
end

state.phase = "chains"
for _, ch in chains do
	buildChain(ch)
	state.done += 1
	task.wait()
end

-- junction pads and Northgate's sidewalk corners -----------------------------------------------------
state.phase = "junctions"
local pads, corners = 0, 0
local walkP = K.with(K.SIDEWALK, { Name = "Corner", Parent = padsF })
for name, j in junction do
	local c = N[name] + V3(0, TOP, 0)
	local paved = false
	for _, a in j.arms do
		if a.ch.kind ~= "dirt" then
			paved = true
		end
	end
	local surf = K.with(if paved then K.ROAD else K.DIRT, { Name = "Pad_" .. name, Parent = padsF })
	if j.kind == "square" then
		local cf = CFrame.fromMatrix(c - UP * (THICK / 2), j.v, UP, -j.u) -- look along u
		surf.Size = V3(j.hv * 2, THICK, j.hu * 2)
		surf.CFrame = cf
		L.part(surf)
		pads += 1
	elseif j.kind == "round" then
		surf.Shape = Enum.PartType.Cylinder
		surf.Size = V3(THICK, j.r * 2, j.r * 2)
		surf.CFrame = CFrame.new(c + UP * (0.04 - THICK / 2)) * CFrame.Angles(0, 0, math.pi / 2)
		L.part(surf)
		pads += 1
	end
end
-- corners: at every square crossing of sidewalk streets (a through road and the streets ending on it, or a pad)
for name, arms in armsAt do
	local anySw = false
	for _, a in arms do
		if a.sw > 0 then
			anySw = true
		end
	end
	if anySw and not oldHalf[name] and #arms >= 2 then
		local u = arms[1].dir
		local v = u:Cross(UP)
		local square = true
		for _, a in arms do
			local d = math.abs(a.dir:Dot(u))
			if d > 0.02 and d < 0.9998 then
				square = false
			end
		end
		if square then
			local arm = {} -- "u+", "u-", "v+", "v-"
			local hu, hv, swU, swV = 0, 0, 0, 0
			local thruU, thruV = false, false
			for _, a in arms do
				local du, dv = a.dir:Dot(u), a.dir:Dot(v)
				if math.abs(du) > 0.9 then
					arm[if du > 0 then "u+" else "u-"] = a
					hv = math.max(hv, a.width / 2)
					swU = math.max(swU, a.sw)
					thruU = thruU or a.through
				else
					arm[if dv > 0 then "v+" else "v-"] = a
					hu = math.max(hu, a.width / 2)
					swV = math.max(swV, a.sw)
					thruV = thruV or a.through
				end
			end
			local j = junction[name]
			if j and j.kind == "square" then
				hu, hv = j.hu, j.hv
				-- an L: the sidewalk goes round the outside
				if swU == 0 then
					swU = swV
				end
				if swV == 0 then
					swV = swU
				end
			end
			if hu == 0 then
				hu = hv
			end
			if hv == 0 then
				hv = hu
			end
			local c = N[name] + V3(0, TOP + 0.5, 0)
			local function slab(u0: number, u1: number, v0: number, v1: number)
				local centre = c + u * ((u0 + u1) / 2) + v * ((v0 + v1) / 2) - UP * (THICK / 2)
				local p = table.clone(walkP)
				p.Size = V3(math.abs(v1 - v0), THICK, math.abs(u1 - u0))
				p.CFrame = CFrame.fromMatrix(centre, v, UP, -u)
				L.part(p)
				corners += 1
			end
			local pad = j ~= nil and j.kind == "square"
			if swU > 0 and swV > 0 then
				for _, su in { 1, -1 } do
					for _, sv in { 1, -1 } do
						local aU, aV = arm[if su > 0 then "u+" else "u-"], arm[if sv > 0 then "v+" else "v-"]
						local build = false
						if aU and aV then
							build = aU.sw > 0 and aV.sw > 0
						elseif aU then
							build = pad and aU.sw > 0
						elseif aV then
							build = pad and aV.sw > 0
						else
							build = pad
						end
						if build then
							slab(su * hu, su * (hu + swV), sv * hv, sv * (hv + swU))
						end
					end
				end
				-- a pad's closed sides: the sidewalk runs along them
				if pad then
					for _, sv in { 1, -1 } do
						if not arm[if sv > 0 then "v+" else "v-"] then
							slab(-hu, hu, sv * hv, sv * (hv + swU))
						end
					end
					for _, su in { 1, -1 } do
						if not arm[if su > 0 then "u+" else "u-"] then
							slab(su * hu, su * (hu + swV), -hv, hv)
						end
					end
				end
			end
		end
	end
end
say("junction pads %d, sidewalk corners %d", pads, corners)

L.sanitize(root)
local parts, lights, guis, inst = K.count(root)
say("Map.Roads.Expansion now: %d instances, %d parts, %d lights, %d SurfaceGuis (decks %d, barriers %d, lamps %d, piers %d, sidewalk pieces %d, sound wall %d); paint misses %d",
	inst, parts, lights, guis, totals.decks, totals.barriers, lampCount, totals.piers, totals.walks, totals.walls, L.paintStats.misses)
G.waypoint("Map update roads")
state.phase = "done"
return table.concat(report, "\n")
