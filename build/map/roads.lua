-- build/map/roads.lua: lays every RoadNetwork chain except the city grid (the rethemed town
-- already has those streets), including the coast (2026-10-20): the Coast highway loop with
-- three openings in its beach-side barrier, the Beach and Marina connectors and the suburb
-- streets (round junction pads at their T's and corners): the 6-lane ring highway with banked corners, barriers,
-- lane markings, street lamps (every 120 studs, every other one lit) and the north overpass; the connectors, venue drive and park
-- boulevard; the desert dirt roads; the open drawbridge over the canyon; the railway.
-- Owns Map.Roads.{Ring, Connectors, Dirt, Bridge, Rail} and Map.StuntGates.BridgeJump*.
-- Run: loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/roads.lua", true))()

local HttpService = game:GetService("HttpService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local STUNT_ZONES = L.load("build/map/stuntzones.lua") -- citystunts.lua's features: no highway lamps inside
local function stuntZone(p: Vector3): boolean
	for _, z in STUNT_ZONES do
		if p.X > z[1] and p.X < z[2] and p.Z > z[3] and p.Z < z[4] then
			return true
		end
	end
	return false
end
local C, V3 = L.C, L.V3
local MAT = Enum.Material

local map = L.map()
local roads = map.Roads
local F = {}
for _, n in { "Ring", "Coast", "Connectors", "Uptown", "Flyovers", "Dirt", "Bridge", "Rail", "Junctions", "Tunnel" } do
	F[n] = L.folder(roads, n, true)
end
for _, n in { "BridgeJump", "BridgeJump2" } do
	local old = map.StuntGates:FindFirstChild(n)
	if old then
		old:Destroy()
	end
end

local TOP = RN.ROAD_TOP
local THICK = 2
local UP = Vector3.yAxis
local N = RN.Nodes

local CITY = {}
for _, c in { "A", "B", "C", "D" } do
	for r = 1, 4 do
		CITY[c .. r] = true
	end
end
CITY.V1, CITY.VG = true, true

local ringChain
for _, ch in RN.Chains do
	if ch.name == "Ring" then
		ringChain = ch
	end
end
local ringSet = {}
for _, n in ringChain.nodes do
	ringSet[n] = true
end

-- Which chain passes through a node in its interior (for T-junction trims and gaps).
local function interiorOf(name: string, except: any): any
	for _, ch in RN.Chains do
		if ch ~= except then
			for i = 2, #ch.nodes - 1 do
				if ch.nodes[i] == name then
					return ch
				end
			end
		end
	end
	return nil
end

local function trimFor(name: string, ch: any): number
	if CITY[name] then
		return 18 -- city intersections are 36 x 36 asphalt
	elseif ringSet[name] and ch ~= ringChain then
		return 32 -- overlap the ring's surface by a stud: no terrain gap at the junction
	end
	local other = interiorOf(name, ch)
	return if other then other.width / 2 - 1 else 0 -- overlap a stud, never leave a gap
end

-- DP VEXA's road treatment (2026-10-20): PBR grit asphalt on the highways and the paved
-- roads, lines painted on the deck (SurfaceGui, L.paintLine), concrete jersey barriers with a corrugated sound wall on the
-- ring's outer side, and orange sodium lamps throwing down a wide SpotLight.
local STYLE = {
	highway = { Material = MAT.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(82, 82, 84) },
	road = { Material = MAT.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(82, 82, 84) },
	dirt = { Material = MAT.Ground, Color = C.Dirt },
}
local BARRIER = Color3.fromRGB(181, 181, 185)

-- A marking painted on the deck between two lateral points of consecutive sections
-- (L.paintLine: a SurfaceGui stroke on the road part itself, no line parts; user,
-- 2026-10-20: "make street lines painted not parts on top of road").
local function strip(s1: any, s2: any, s: number, u0: number, u1: number, width: number, color: Color3, _parent: Instance?)
	local a1, b1 = L.secPoint(s1, s), L.secPoint(s2, s)
	local a, b = a1:Lerp(b1, u0), a1:Lerp(b1, u1)
	if (b - a).Magnitude < 0.5 then
		return
	end
	local up = L.secUp(s1):Lerp(L.secUp(s2), (u0 + u1) / 2).Unit
	L.paintLine(a, b, width, color, { up = up })
end

-- Subtract gap intervals from [a0, a1]; returns remaining intervals.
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

local report = {}

----------------------------------------------------------------------------------------
-- Chains
----------------------------------------------------------------------------------------
-- flyover deck points above 8 studs: no highway lamp (30 tall) may stand under one
local FLY_HIGH = {}
for _, ch in RN.Chains do
	if ch.flyover then
		for _, nm in ch.nodes do
			if N[nm].Y > 8 then
				table.insert(FLY_HIGH, N[nm])
			end
		end
	end
end
local function underFlyover(p: Vector3): boolean
	for _, q in FLY_HIGH do
		if (Vector3.new(p.X - q.X, 0, p.Z - q.Z)).Magnitude < 48 then
			return true
		end
	end
	return false
end

-- widest other chain meeting chain `ch` at node `name` (0 when none)
local function otherWidthAt(name: string, ch: any): number
	local w = 0
	for _, other in RN.Chains do
		if other ~= ch and table.find(other.nodes, name) then
			w = math.max(w, other.width)
		end
	end
	return w
end

-- a section part-way between two sections (for sidewalk cuts and crosswalks)
local function lerpSec(a: any, b: any, u: number): any
	return { c = a.c:Lerp(b.c, u), r = a.r:Lerp(b.r, u).Unit, m = 1 + (a.m - 1) * (1 - u) + (b.m - 1) * u, bank = a.bank + (b.bank - a.bank) * u, t = a.t:Lerp(b.t, u).Unit }
end

local function buildChain(ch: any)
	local closed = ch.closed == true
	local kind = ch.kind
	local w = ch.width
	local parent = if ch.name == "Ring" then F.Ring elseif ch.name == "Coast" then F.Coast elseif ch.flyover then F.Flyovers
		elseif ch.district == "Uptown" then F.Uptown elseif kind == "dirt" then F.Dirt else F.Connectors
	local folder = L.folder(parent, ch.name, true)
	local pts, banks = {}, {}
	for i, n in ch.nodes do
		pts[i] = N[n] + V3(0, TOP, 0)
		banks[i] = ch.banks and ch.banks[n] or 0
	end
	local t0, t1 = 0, 0
	if not closed then
		t0, t1 = trimFor(ch.nodes[1], ch), trimFor(ch.nodes[#pts], ch)
		if t0 > 0 then
			pts[1] = pts[1] + (pts[2] - pts[1]).Unit * t0
		end
		if t1 > 0 then
			pts[#pts] = pts[#pts] + (pts[#pts - 1] - pts[#pts]).Unit * t1
		end
	end
	local secs = L.sections(pts, banks, closed)
	local n = #pts
	-- a boulevard (wider than the city's 36 x 36 intersections) ending on a city node: fill
	-- the trimmed stretch at full width just under the intersection, so its outer lanes
	-- reach the junction (the intersection and its sidewalks sit on top)
	if not closed and w > 36 then
		for _, e in { { 1, 2 }, { #ch.nodes, #ch.nodes - 1 } } do
			local nm = ch.nodes[e[1]]
			if CITY[nm] then
				local c = N[nm] + V3(0, TOP - 0.03, 0)
				local toward = L.flat(N[ch.nodes[e[2]]] - N[nm]).Unit
				L.beam(c, c + toward * 19, w, THICK, UP, { Name = "Flare", Material = MAT.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(82, 82, 84), Parent = folder }, 0)
			end
		end
	end
	local edgeCount = if closed then n else n - 1

	-- arc length at each section (flat)
	local arc = { 0 }
	for i = 1, edgeCount do
		local j = i % n + 1
		arc[i + 1] = arc[i] + L.flat(pts[j] - pts[i]).Magnitude
	end

	-- junction gaps per side (highways): other chains ending on one of its nodes
	local gaps = { [1] = {}, [-1] = {} }
	if kind == "highway" then
		for i, name in ch.nodes do
			for _, other in RN.Chains do
				if other ~= ch then
					local k = nil
					if other.nodes[1] == name then
						k = 2
					elseif other.nodes[#other.nodes] == name then
						k = #other.nodes - 1
					end
					if k then
						local dir = N[other.nodes[k]] - N[name]
						local side = if dir:Dot(secs[i].r) > 0 then 1 else -1
						local half = other.width / 2 + 10
						table.insert(gaps[side], { arc[i] - half, arc[i] + half })
					end
				end
			end
		end
	end

	-- beach access: openings in the Coast highway's south (right-hand) barrier
	if ch.name == "Coast" then
		for _, bx in { -1200, 300, 1650 } do
			for i, name in ch.nodes do
				if math.abs(N[name].X - bx) < 31 and N[name].Z > 1500 then
					table.insert(gaps[1], { arc[i] - 24, arc[i] + 24 })
					break
				end
			end
		end
	end

	local surf = table.clone(STYLE[kind])
	surf.Parent = folder
	local white, yellow = C.LineWhite, C.LineYellow
	local lamps = 0
	local nextLamp = 60

	for i = 1, edgeCount do
		local j = i % n + 1
		local name = ch.nodes[i]
		if not (ch.gapAfter and name == ch.gapAfter) then
			local s1, s2 = secs[i], secs[j]
			L.quad(s1, s2, -w / 2, w / 2, THICK, surf)
			local A0, A1 = arc[i], arc[i + 1]
			local len = A1 - A0

			local function solid(s: number, width: number, color: Color3, side: number?)
				local list = if side then cut(A0, A1, gaps[side]) else { { A0, A1 } }
				for _, iv in list do
					strip(s1, s2, s, (iv[1] - A0) / len, (iv[2] - A0) / len, width, color, folder)
				end
			end
			local function dashed(s: number, dash: number, period: number, color: Color3)
				local k = math.floor(A0 / period)
				while k * period < A1 do
					local d0, d1 = math.max(A0, k * period), math.min(A1, k * period + dash)
					if d1 > d0 + 0.5 then
						strip(s1, s2, s, (d0 - A0) / len, (d1 - A0) / len, 0.5, color, folder)
					end
					k += 1
				end
			end

			if kind == "highway" then
				solid(w / 2 - 1.5, 0.6, white, 1)
				solid(-w / 2 + 1.5, 0.6, white, -1)
				solid(0.7, 0.45, yellow)
				solid(-0.7, 0.45, yellow)
				for _, s in { -22, -11, 11, 22 } do
					dashed(s, 12, 40, white)
				end
				-- barriers
				for _, side in { 1, -1 } do
					for _, iv in cut(A0, A1, gaps[side]) do
						local s = side * (w / 2 + 1)
						local a1, b1 = L.secPoint(s1, s), L.secPoint(s2, s)
						local a, b = a1:Lerp(b1, (iv[1] - A0) / len), a1:Lerp(b1, (iv[2] - A0) / len)
						if (b - a).Magnitude > 1 then
							local up = L.secUp(s1)
							L.beam(a + up * 3.2, b + up * 3.2, 2, 4.2, up, { Material = MAT.Concrete, MaterialVariant = "DP Barrier", Color = BARRIER, Parent = folder }, 0.8)
							-- the ring's outer side carries a corrugated sound wall on posts (DP VEXA)
							if ch.name == "Ring" and side == -1 and pts[i].Y - TOP < 1 then
								L.beam(a + up * 8.6, b + up * 8.6, 0.4, 5.4, up, {
									Name = "SoundWall", Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = Color3.fromRGB(150, 138, 118),
									Parent = folder, CanQuery = false, CastShadow = true,
								}, 0.3)
							end
							-- (no reflector strip: it was a Neon line; the user dislikes Neon lights)
						end
					end
				end
				-- overpass: piers and neon underglow
				local y = (pts[i].Y + pts[j].Y) / 2 - TOP
				if y > 3 then
					for _, side in { 1, -1 } do
						local a, b = L.secPoint(s1, side * (w / 2 + 0.5)), L.secPoint(s2, side * (w / 2 + 0.5))
						L.beam(a - UP * (THICK + 0.1), b - UP * (THICK + 0.1), 0.8, 0.5, UP, {
							Name = "Underside", Material = MAT.Concrete, Color = Color3.fromRGB(70, 70, 72), Parent = folder, CanCollide = false, CanQuery = false, CastShadow = false,
						}, 0.5)
					end
				end
				if pts[i].Y - TOP > 3 then
					local x = pts[i].X
					if math.abs(x - (-560)) > 15 and math.abs(x - (-520)) > 22 then
						local base = pts[i] - UP * (THICK + TOP)
						local h = base.Y
						for _, side in { 1, -1 } do
							local p = L.secPoint(s1, side * 20)
							L.part({ Size = V3(6, h, 6), CFrame = CFrame.new(p.X, h / 2, p.Z), Material = MAT.Concrete, MaterialVariant = L.MV.OldConcrete, Color = C.Concrete, Parent = folder })
						end
						local beamC = base - UP * 1.5
						L.part({
							Size = V3(7, 3, 56), CFrame = CFrame.lookAt(beamC, beamC + s1.r),
							Material = MAT.Concrete, Color = C.Concrete, Parent = folder,
						})
					end
				end
				-- lamp posts on the outside (left), at ground level only
				while nextLamp < A1 do
					local inGap = false
					for _, g in gaps[-1] do
						if nextLamp > g[1] - 6 and nextLamp < g[2] + 6 then
							inGap = true
						end
					end
					if nextLamp >= A0 and not inGap and pts[i].Y - TOP < 1 and pts[j].Y - TOP < 1 then
						local u = (nextLamp - A0) / len
						local base = L.secPoint(s1, -(w / 2 + 4)):Lerp(L.secPoint(s2, -(w / 2 + 4)), u)
						local inward = (s1.r):Lerp(s2.r, u).Unit
						local gnd = V3(base.X, 0, base.Z)
						if not stuntZone(gnd) and not underFlyover(gnd) then -- citystunts.lua's features (the Coast tunnel walls); flyovers overhead
							-- every lamp lit, brighter (coordinator 2026-10-20: LED night pools were too faint
							-- to read the road at speed); Range is capped at 60 by the engine
							L.lamp(folder, gnd, inward, { height = 30, arm = 12, color = C.Sodium, light = true, spot = true, range = 60, brightness = 4.2, name = "HighwayLamp" })
							lamps += 1
						end
					end
					nextLamp += 120
				end
			elseif kind == "road" then
				solid(w / 2 - 1.5, 0.6, white)
				solid(-w / 2 + 1.5, 0.6, white)
				if (ch.lanes or 2) >= 4 then
					-- boulevard: double yellow centre, dashed lane lines
					solid(0.7, 0.45, yellow)
					solid(-0.7, 0.45, yellow)
					for _, s in { -w / 4, w / 4 } do
						dashed(s, 10, 30, white)
					end
				else
					dashed(0, 10, 26, yellow)
				end
				if ch.flyover then
					-- DP VEXA flyover: jersey barriers both sides, piers and a cap beam where
					-- the deck is up, lamps on the barrier every 120 studs (alternating sides)
					local up = L.secUp(s1)
					-- only once the deck has left the ground: at the junctions the barriers
					-- would stand in the wider street's outer lanes
					if math.min(pts[i].Y, pts[j].Y) - TOP > 1.2 then
						for _, side in { 1, -1 } do
							local a, b = L.secPoint(s1, side * (w / 2 + 1)), L.secPoint(s2, side * (w / 2 + 1))
							L.beam(a + up * 3.2, b + up * 3.2, 2, 4.2, up, { Name = "FlyBarrier", Material = MAT.Concrete, MaterialVariant = "DP Barrier", Color = BARRIER, Parent = folder }, 0.8)
						end
					end
					local y = (pts[i].Y + pts[j].Y) / 2 - TOP
					if y > 3 then
						for _, side in { 1, -1 } do
							local a, b = L.secPoint(s1, side * (w / 2 + 0.5)), L.secPoint(s2, side * (w / 2 + 0.5))
							L.beam(a - UP * (THICK + 0.1), b - UP * (THICK + 0.1), 0.8, 0.5, UP, {
								Name = "Underside", Material = MAT.Concrete, Color = Color3.fromRGB(70, 70, 72), Parent = folder, CanCollide = false, CanQuery = false, CastShadow = false,
							}, 0.5)
						end
						if i % 2 == 0 and pts[i].Y - TOP > 4 then
							local top = pts[i] - UP * (THICK + TOP)
							local gy, under = L.groundAt(top, top.Y - 0.5)
							gy = gy or 0
							local h = top.Y - gy
							-- never stand a pier on another road (the skyway crosses the ring)
							if h > 2 and not (under and under:IsDescendantOf(map.Roads)) then
								for _, side in { 1, -1 } do
									local p = L.secPoint(s1, side * (w / 2 - 5))
									L.part({ Name = "Pier", Size = V3(4.5, h + 1, 4.5), CFrame = CFrame.new(p.X, gy + (h + 1) / 2 - 1, p.Z), Material = MAT.Concrete, MaterialVariant = L.MV.OldConcrete, Color = C.Concrete, Parent = folder })
								end
								local beamC = top - UP * 1.5
								L.part({ Name = "PierCap", Size = V3(5, 3, w - 4), CFrame = CFrame.lookAt(beamC, beamC + s1.r) * CFrame.Angles(0, math.pi / 2, 0),
									Material = MAT.Concrete, Color = C.Concrete, Parent = folder })
							end
						end
					end
					while nextLamp < A1 do
						if nextLamp >= A0 then
							local u = (nextLamp - A0) / len
							local side = if lamps % 2 == 0 then -1 else 1
							local sec = lerpSec(s1, s2, u)
							local base = L.secPoint(sec, side * (w / 2 + 1)) + L.secUp(sec) * 4.2
							L.lamp(folder, base, -sec.r * side, { height = 16, arm = 6, color = C.Lamp, light = true, spot = true, range = 60, brightness = 3, name = "FlyoverLamp" })
							lamps += 1
						end
						nextLamp += 120
					end
				end
			end
			-- sidewalks (Uptown streets): a 0.5 curb and paving `ch.sidewalk` wide each side,
			-- cut at junctions so the crossing street and its own sidewalks stay clear
			if ch.sidewalk then
				local sw = ch.sidewalk
				local cuts = {}
				for k, nm in ch.nodes do
					local ow = otherWidthAt(nm, ch)
					if ow > 0 then
						local half = ow / 2 + sw + 1
						-- a trimmed end's arc 0 is the crossing road's edge: the junction centre is behind it
						local centre = if k == 1 then arc[1] - t0 elseif k == #ch.nodes then arc[#ch.nodes] + t1 else arc[k]
						table.insert(cuts, { centre - half, centre + half })
					end
				end
				local swProps = { Name = "Sidewalk", Material = MAT.Cobblestone, MaterialVariant = L.MV.Path, Color = C.Sidewalk, Parent = folder }
				for _, iv in cut(A0, A1, cuts) do
					local u0, u1 = (iv[1] - A0) / len, (iv[2] - A0) / len
					if (iv[2] - iv[1]) > 1 then
						local sa, sb = lerpSec(s1, s2, u0), lerpSec(s1, s2, u1)
						sa.c += UP * 0.5
						sb.c += UP * 0.5
						L.quad(sa, sb, w / 2, w / 2 + sw, THICK, swProps)
						L.quad(sa, sb, -w / 2 - sw, -w / 2, THICK, swProps)
					end
				end
				-- crosswalks on the approach to every junction (painted zebra, 6 long)
				for _, c in cuts do
					for _, d0 in { c[1] + sw + 1 - 9, c[2] - sw - 1 + 3 } do
						local d1 = d0 + 6
						if d0 >= A0 and d1 <= A1 then
							local up = L.secUp(s1)
							for sx = -w / 2 + 2.5, w / 2 - 2.5, 2.6 do
								local pa = L.secPoint(lerpSec(s1, s2, (d0 - A0) / len), sx)
								local pb = L.secPoint(lerpSec(s1, s2, (d1 - A0) / len), sx)
								L.paintLine(pa, pb, 1.3, white, { up = up })
							end
						end
					end
				end
			end
			L.breathe(40)
		end
	end
	table.insert(report, string.format("%s: %d parts, %.0f studs%s", ch.name, L.count(folder), arc[edgeCount + 1], if lamps > 0 then ", " .. lamps .. " lamps" else ""))
end

for _, ch in RN.Chains do
	buildChain(ch)
	task.wait()
end

-- Round asphalt pads where 2-lane chains meet outside downtown (T's and corners), so a
-- driver cutting the corner stays on asphalt.
do
	local members = {}
	for _, ch in RN.Chains do
		for _, name in ch.nodes do
			members[name] = members[name] or {}
			table.insert(members[name], ch)
		end
	end
	local pads = 0
	for name, list in members do
		if #list >= 2 and not CITY[name] and not ringSet[name] then
			local onHighway = false
			local w = 0
			for _, ch in list do
				if ch.kind == "highway" then
					onHighway = true
				end
				w = math.max(w, ch.width)
			end
			if not onHighway then
				local p = N[name] + V3(0, TOP - 1, 0)
				L.part({ Name = "Pad_" .. name, Shape = Enum.PartType.Cylinder, Size = V3(2, w + 6, w + 6), CFrame = CFrame.new(p) * CFrame.Angles(0, 0, math.pi / 2),
					Material = MAT.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(82, 82, 84), Parent = F.Junctions })
				pads += 1
			end
		end
	end
	table.insert(report, "junction pads " .. pads)
end

----------------------------------------------------------------------------------------
-- The Coast highway's east tunnel through Lighthouse Hill (RoadNetwork.Tunnel; terrain.lua
-- builds the hill and bores it): DP VEXA-style concrete box with ceiling light strips that
-- stay on day and night, and portal frames.
----------------------------------------------------------------------------------------
do
	local TN = RN.Tunnel
	local f = L.folder(roads, "Tunnel", true)
	local X, Z0, Z1 = TN.x, TN.z0, TN.z1
	local W, H = 66 + 6, 26
	local len = Z1 - Z0
	local wallP = { Material = MAT.Concrete, MaterialVariant = "DP Tunnel", Color = Color3.fromRGB(150, 148, 144), Parent = f }
	for _, s in { -1, 1 } do
		local p = table.clone(wallP)
		p.Name = "TunnelWall"
		p.Size = V3(3, H, len)
		p.CFrame = CFrame.new(X + s * (W / 2 + 1.5), H / 2, (Z0 + Z1) / 2)
		L.part(p)
	end
	local roof = table.clone(wallP)
	roof.Name = "TunnelRoof"
	roof.Size = V3(W + 6, 3, len)
	roof.CFrame = CFrame.new(X, H + 1.5, (Z0 + Z1) / 2)
	L.part(roof)
	for _, z in { Z0, Z1 } do
		local frame = table.clone(wallP)
		frame.Name = "Portal"
		frame.Size = V3(W + 14, 8, 4)
		frame.CFrame = CFrame.new(X, H + 4, z)
		frame.MaterialVariant = "DP Wall"
		L.part(frame)
	end
	local lights = 0
	for z = Z0 + 15, Z1 - 15, 30 do
		for _, s in { -1, 1 } do
			local lp = L.lens({ Name = "TunnelLight", Size = V3(1.2, 0.4, 10), CFrame = CFrame.new(X + s * 18, H - 0.2, z), Color = C.Lamp, Parent = f })
			if (z - Z0) % 120 < 30 and s == 1 then
				local pl = Instance.new("PointLight")
				pl.Range, pl.Brightness, pl.Color, pl.Shadows = 50, 1.4, C.Lamp, false
				pl.Parent = lp
				lights += 1
			end
		end
	end
	table.insert(report, string.format("Tunnel: %d parts, %d lights", L.count(f), lights))
end

----------------------------------------------------------------------------------------
-- Open drawbridge over the canyon on the west ring (gap between RW_BS and RW_BN)
----------------------------------------------------------------------------------------
do
	local folder = F.Bridge
	local x = RN.RingBounds.W
	local w = 66
	local RIM_N, RIM_S = 60, 240 -- canyon rims at the ring (canyon centre z = 150, half-width 90)
	local LEAF, ANGLE = 55, math.rad(18)
	local surf = { Material = MAT.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(82, 82, 84), Parent = folder }
	-- approach decks from the network nodes to the hinges
	local zBN, zBS = N.RW_BN.Z, N.RW_BS.Z
	L.beam(V3(x, TOP, zBN), V3(x, TOP, RIM_N), w, THICK, UP, surf, 0.05)
	L.beam(V3(x, TOP, zBS), V3(x, TOP, RIM_S), w, THICK, UP, surf, 0.05)
	for _, side in { 1, -1 } do
		for _, seg in { { zBN, RIM_N }, { zBS, RIM_S } } do
			L.beam(V3(x + side * 34, TOP + 3.2, seg[1]), V3(x + side * 34, TOP + 3.2, seg[2]), 2, 4.2, UP, { Material = MAT.Concrete, Color = C.Barrier, Parent = folder }, 0)
		end
	end
	-- the two raised leaves (jump ramps)
	local function leaf(hingeZ: number, dirZ: number, name: string)
		local a = V3(x, TOP, hingeZ)
		local b = a + V3(0, math.sin(ANGLE) * LEAF, dirZ * math.cos(ANGLE) * LEAF)
		local look = (b - a).Unit
		local right = look:Cross(UP).Unit
		local up = right:Cross(look).Unit
		local deck = L.beam(a, b, w, THICK, up, { Material = MAT.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(82, 82, 84), Parent = folder, Tags = { "Ramp" } }, 0)
		deck.Name = name
		-- leaf girders, side rails and red tip lights
		for _, side in { 1, -1 } do
			L.beam(a + right * side * 34 + up * 3.2, b + right * side * 34 + up * 3.2, 2, 4.2, up, { Material = MAT.Metal, Color = C.Metal, Parent = folder }, 0)
			L.beam(a + right * side * 26 - up * THICK, b + right * side * 26 - up * THICK, 3, 5, up, { Material = MAT.Metal, Color = C.DarkMetal, Parent = folder, CanCollide = false, CanQuery = false }, 0)
		end
		L.litFinish(L.beam(b - look * 0.6 + up * 0.15, b + up * 0.15, w, 0.3, up, { Material = MAT.SmoothPlastic, Color = C.Red, Parent = folder, CanCollide = false, CanQuery = false, CastShadow = false }, 0)) -- lit, no Neon
		-- chevrons on the leaf (alternating red / white bands)
		for k = 1, 3 do
			local p0 = a:Lerp(b, 0.2 + k * 0.18)
			L.paintLine(p0, p0 + look * 3, w - 8, if k % 2 == 1 then C.Red else C.LineWhite, { up = up })
		end
		-- towers and counterweight houses at the hinge
		for _, side in { 1, -1 } do
			local tx = x + side * 42
			L.part({ Size = V3(10, 48, 12), CFrame = CFrame.new(tx, 24, hingeZ - dirZ * 4), Material = MAT.Brick, MaterialVariant = L.MV.Stone, Color = C.Concrete, Parent = folder })
			L.snowTop(L.part({ Size = V3(12, 6, 14), CFrame = CFrame.new(tx, 51, hingeZ - dirZ * 4), Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = C.DarkMetal, Parent = folder }), folder)
			L.sign({ Size = V3(10.4, 1, 12.4), CFrame = CFrame.new(tx, 47.5, hingeZ - dirZ * 4), Color = C.Red, Parent = folder })
			local tube = L.lens({ Name = "TowerLight", Size = V3(1, 40, 1), CFrame = CFrame.new(tx - side * 5.3, 24, hingeZ - dirZ * 4), Color = C.Lamp, Parent = folder })
			local pl = Instance.new("PointLight")
			pl.Range, pl.Brightness, pl.Color, pl.Shadows = 40, 1.5, C.Lamp, false
			pl.Parent = tube
		end
		L.part({ Size = V3(w, 14, 10), CFrame = CFrame.new(x, TOP - THICK - 7, hingeZ - dirZ * 6), Material = MAT.Concrete, MaterialVariant = L.MV.OldConcrete, Color = C.Concrete, Parent = folder })
		return a, b
	end
	local na, nb = leaf(RIM_N, 1, "LeafNorth")
	local sa, sb = leaf(RIM_S, -1, "LeafSouth")
	-- stunt gates: north-bound (ring direction) and south-bound
	local function gate(folderName: string, order: number, za: number, zb: number)
		local f = map.StuntGates:FindFirstChild(folderName) or L.folder(map.StuntGates, folderName)
		local z0, z1 = math.min(za, zb), math.max(za, zb)
		local g = L.zone({
			Name = "Gate" .. order, Size = V3(w + 4, 40, z1 - z0), CFrame = CFrame.new(x, 20, (z0 + z1) / 2),
			Parent = f, CanTouch = true, Tags = { "StuntGate" },
		})
		g:SetAttribute("Stunt", folderName)
		g:SetAttribute("Order", order)
		g:SetAttribute("Reward", 100)
		g:SetAttribute("Window", 4)
	end
	gate("BridgeJump", 1, sa.Z, sb.Z)
	gate("BridgeJump", 2, na.Z, nb.Z)
	gate("BridgeJump2", 1, na.Z, nb.Z)
	gate("BridgeJump2", 2, sa.Z, sb.Z)
	table.insert(report, "Bridge: " .. L.count(folder) .. " parts, leaf gap " .. string.format("%.0f", sb.Z - nb.Z))
end

----------------------------------------------------------------------------------------
-- Railway (x = -560) from the north desert, under the overpass, past the city to a buffer
----------------------------------------------------------------------------------------
do
	local folder = F.Rail
	local RX, Z0, Z1 = -560, -1500, 950
	local crossings = { { -130, -90 }, { 120, 160 }, { 784, 816 } } -- West, West 3, desert road
	for _, iv in cut(Z0, Z1, crossings) do
		local len = iv[2] - iv[1]
		L.part({
			Size = V3(14, 1.2, len), CFrame = CFrame.new(RX, TOP - 0.6, (iv[1] + iv[2]) / 2),
			Material = MAT.Pebble, Color = Color3.fromRGB(122, 106, 94), Parent = folder,
		})
		local z = iv[1] + 6
		while z < iv[2] - 3 do
			L.deco({ Size = V3(9, 0.35, 1.6), CFrame = CFrame.new(RX, TOP + 0.17, z), Material = MAT.Wood, Color = Color3.fromRGB(70, 54, 44), Parent = folder })
			z += 12
			L.breathe(60)
		end
	end
	-- The steel rails. One part can be at most 2,048 studs long, so a single 2,450 rail came out 2,048 (z -1299..749) and both
	-- ends of the bed had sleepers with no rails. Three pieces now (2026-11-21, with the train: the middle one is the old part).
	for _, side in { -1, 1 } do
		for _, seg in { { Z0, -1299 }, { -1299, 749 }, { 749, Z1 } } do
			L.deco({ Size = V3(0.5, 0.6, seg[2] - seg[1]), CFrame = CFrame.new(RX + side * 2.6, TOP + 0.5, (seg[1] + seg[2]) / 2), Material = MAT.Metal, Color = Color3.fromRGB(150, 150, 156), Parent = folder })
		end
	end
	L.part({ Size = V3(10, 5, 4), CFrame = CFrame.new(RX, 2.5, Z1 + 2), Material = MAT.Concrete, Color = C.Concrete, Parent = folder })
	L.sign({ Size = V3(10.2, 0.8, 0.4), CFrame = CFrame.new(RX, 4, Z1), Color = C.Red, Parent = folder })
	table.insert(report, "Rail: " .. L.count(folder) .. " parts")
end

L.sanitize(roads)
table.insert(report, "Roads total parts: " .. L.count(roads))
-- terrain off the decks now they exist (terrain.lua cut to the RoadNetwork plane; the
-- banked wedge decks sit a little lower in places)
task.wait()
table.insert(report, "terrain columns lowered under roads: " .. L.cutTerrainForRoads(RN, 3))
return table.concat(report, "\n")
