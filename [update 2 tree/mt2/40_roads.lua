-- mt2/40_roads.lua: lays Loop 1's chains the way the old highways are laid (build/map/roads.lua's look): a 2-thick
-- DP Road Wet deck, the painted lines (L.paintLine), DP Barrier jersey barriers on both sides of the expressway,
-- the old highway lamps every 120 a side (staggered), street lamps on the Center Link. Owns Map.Roads.Loop1.<chain>
-- and Map.Roads.Loop1.Joints. Runs in the background: progress in _G.MT2_Roads. Run after 30_tunnel.lua.
local C, only = ...
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local UP = Vector3.yAxis
local TOP, THICK = W.TOP, 2
local white, yellow = L.C.LineWhite, L.C.LineYellow
local root = C.roadsRoot()
local tunnelF = root:FindFirstChild("Tunnel")
local zS, zN = tunnelF and tunnelF:GetAttribute("ZSouth") or -1e9, tunnelF and tunnelF:GetAttribute("ZNorth") or 1e9
local state = { phase = "start", chain = "", done = 0, total = 0, finished = false, err = nil, report = {} }
_G.MT2_Roads = state

local function inAny(d: number, ranges: { { number } }): boolean
	for _, r in ranges do
		if d >= r[1] and d <= r[2] then return true end
	end
	return false
end
-- [a0, a1] minus the gaps -> intervals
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
pierParams.FilterDescendantsInstances = { C.map, workspace.Terrain }

local function buildChain(ch: any)
	local folder = C.own(root, ch.name)
	local w = ch.width
	local highway = ch.kind == "highway"
	local n = #ch.pts
	local pts = table.create(n)
	for i, p in ch.pts do
		-- at the old Coast corners the new deck lies 0.05 under the old curve's deck where they overlap
		local low = ch.oldEnds and p.Z > -60
		pts[i] = V3(p.X, p.Y + TOP - (if low then 0.05 else 0), p.Z)
	end
	if ch.trim0 then pts[1] += (pts[2] - pts[1]).Unit * ch.trim0 end
	if ch.trim1 then pts[n] += (pts[n - 1] - pts[n]).Unit * ch.trim1 end
	local secs = L.sections(pts, nil, false)
	local arc = { 0 }
	for i = 1, n - 1 do
		arc[i + 1] = arc[i] + (pts[i + 1] - pts[i]).Magnitude
	end
	-- gaps: [1] = right of travel, [-1] = left; both = lines / lamps / barriers stop
	local gaps = { [1] = {}, [-1] = {} }
	local lampGaps = { [1] = {}, [-1] = {} }
	local noPaint = {}
	for _, m in ch.mouths or {} do
		table.insert(gaps[1], { arc[m.i] - m.half, arc[m.i] + m.half })
		table.insert(lampGaps[1], { arc[m.i] - m.half - 30, arc[m.i] + m.half + 30 })
	end
	if ch.oldEnds then
		-- the first / last 250 studs join the old Coast corners: no inner barrier, no paint, no lamps there
		local d0, d1 = 0, arc[n]
		for i = 1, n do
			if ch.pts[i].Z <= -60 then d0 = arc[i] break end
		end
		for i = n, 1, -1 do
			if ch.pts[i].Z <= -60 then d1 = arc[i] break end
		end
		table.insert(gaps[1], { -1, d0 })
		table.insert(gaps[1], { d1, arc[n] + 1 })
		for _, s in { 1, -1 } do
			table.insert(lampGaps[s], { -1, d0 + 20 })
			table.insert(lampGaps[s], { d1 - 20, arc[n] + 1 })
		end
		table.insert(noPaint, { -1, d0 })
		table.insert(noPaint, { d1, arc[n] + 1 })
	end
	-- the tunnel: no barrier, no lamps inside (its walls and lights are 30_tunnel.lua's)
	local tA, tB
	for i = 1, n do
		if W.inTunnelSpan and W.inTunnelSpan(ch.pts[i], zS + 4, zN - 4) then
			tA = tA or arc[math.max(1, i - 1)]
			tB = arc[math.min(n, i + 1)]
		end
	end
	if tA then
		-- exact mouths along the chain (the leg is straight there: z falls or rises linearly with the arc)
		local i0 = 1
		for i = 1, n - 1 do
			if (ch.pts[i].Z - zS) * (ch.pts[i + 1].Z - zS) <= 0 and math.abs(ch.pts[i].X - W.Tunnel.x) < 1 then i0 = i end
		end
		local dS = arc[i0] + math.abs(ch.pts[i0].Z - zS)
		local dN = dS + (if ch.pts[i0 + 1].Z < ch.pts[i0].Z then 1 else -1) * (zS - zN)
		local lo, hi = math.min(dS, dN), math.max(dS, dN)
		for _, s in { 1, -1 } do
			table.insert(gaps[s], { lo, hi })
			table.insert(lampGaps[s], { lo - 20, hi + 20 })
		end
	end
	local surf = C.with(C.ROAD, { Parent = folder })
	local barrierP = C.with(C.BARRIER, { Name = "Barrier", Parent = folder })
	local lampStep = if highway then 120 else 160
	local nextLamp = { [1] = 60, [-1] = if highway then 120 else 140 }
	local decks, barriers, lamps = 0, 0, 0
	for i = 1, n - 1 do
		local s1, s2 = secs[i], secs[i + 1]
		local A0, A1 = arc[i], arc[i + 1]
		local len = A1 - A0
		if len < 0.05 then continue end
		for _, p in L.quad(s1, s2, -w / 2, w / 2, THICK, surf) do
			p.Name = "Deck"
			decks += 1
		end
		local up = L.secUp(s1)
		local function strip(s: number, d0: number, d1: number, width: number, color: Color3)
			local a1, b1 = L.secPoint(s1, s), L.secPoint(s2, s)
			local a, b = a1:Lerp(b1, (d0 - A0) / len), a1:Lerp(b1, (d1 - A0) / len)
			if (b - a).Magnitude >= 0.5 then
				L.paintLine(a, b, width, color, { up = up })
			end
		end
		local function solid(s: number, width: number, color: Color3, side: number?)
			local list = cut(A0, A1, noPaint)
			if side then
				local l2 = {}
				for _, iv in list do
					for _, x in cut(iv[1], iv[2], gaps[side]) do table.insert(l2, x) end
				end
				list = l2
			end
			for _, iv in list do strip(s, iv[1], iv[2], width, color) end
		end
		local function dashed(s: number, dash: number, period: number, color: Color3)
			local k = math.floor(A0 / period)
			while k * period < A1 do
				local d0, d1 = math.max(A0, k * period), math.min(A1, k * period + dash)
				if d1 > d0 + 0.5 and not inAny((d0 + d1) / 2, noPaint) then strip(s, d0, d1, 0.5, color) end
				k += 1
			end
		end
		if highway then
			solid(w / 2 - 1.5, 0.6, white, 1)
			solid(-w / 2 + 1.5, 0.6, white, -1)
			solid(0.7, 0.45, yellow)
			solid(-0.7, 0.45, yellow)
			for _, s in { -22, -11, 11, 22 } do dashed(s, 12, 40, white) end
		else
			solid(w / 2 - 1.5, 0.6, white)
			solid(-w / 2 + 1.5, 0.6, white)
			solid(0.7, 0.45, yellow)
			solid(-0.7, 0.45, yellow)
			for _, s in { -w / 4, w / 4 } do dashed(s, 10, 30, white) end
		end
		if highway then
			for _, side in { 1, -1 } do
				for _, iv in cut(A0, A1, gaps[side]) do
					local s = side * (w / 2 + 1)
					local a1, b1 = L.secPoint(s1, s), L.secPoint(s2, s)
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
					local sec = lerpSec(s1, s2, (d - A0) / len)
					local base = L.secPoint(sec, side * (w / 2 + (if highway then 4 else 3)))
					if highway and sec.c.Y > 8 then
						-- a raised deck: the lamp stands on the barrier
						local on = L.secPoint(sec, side * (w / 2 + 1)) + up * 3.2
						C.lamp(folder, on, -sec.r * side, { height = 16, arm = 6, name = "DeckLamp", sink = 0 })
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
		-- piers under a raised deck, every 72 studs (none where another road passes below)
		local midY = (s1.c.Y + s2.c.Y) / 2
		if midY > 9 then
			local k0 = math.ceil(A0 / 72)
			while k0 * 72 < A1 do
				local sec = lerpSec(s1, s2, (k0 * 72 - A0) / len)
				local under = sec.c.Y - THICK
				local rr = workspace:Raycast(V3(sec.c.X, under - 1, sec.c.Z), V3(0, -(under + 40), 0), pierParams)
				local onRoad = rr and rr.Instance:IsDescendantOf(C.map.Roads) and not rr.Instance:IsDescendantOf(root)
				if rr and not onRoad and under - rr.Position.Y > 4 then
					local g = rr.Position.Y
					local conc = { Material = Enum.Material.Concrete, MaterialVariant = L.MV.OldConcrete, Color = L.C.Concrete, Parent = folder }
					for _, sx in { -18, 18 } do
						local q = L.secPoint(sec, sx)
						L.part(C.with(conc, { Name = "Pier", Size = V3(6, under - 3 - g + 1, 6), CFrame = CFrame.new(q.X, (under - 3 + g - 1) / 2, q.Z) * CFrame.Angles(0, math.atan2(sec.t.X, sec.t.Z), 0) }))
					end
					local capC = V3(sec.c.X, under - 1.5, sec.c.Z)
					L.part(C.with(conc, { Name = "PierCap", Size = V3(56, 3, 7), CFrame = CFrame.lookAt(capC, capC + sec.t) }))
				end
				k0 += 1
			end
		end
		state.done += 1
		if state.done % 6 == 0 then task.wait() end
	end
	local parts, lights, guis = C.count(folder)
	table.insert(state.report, ("%s: %.0f studs, decks %d, barriers %d, lamps %d; parts %d, lights %d, paint guis %d"):format(ch.name, arc[n], decks, barriers, lamps, parts, lights, guis))
end

local function joints()
	local f = C.own(root, "Joints")
	local bp = C.with(C.BARRIER, { Name = "Barrier", Parent = f })
	local function barrier(ax, az, bx, bz, y)
		L.beam(V3(ax, (y or TOP) + 3.2, az), V3(bx, (y or TOP) + 3.2, bz), 2, 4.2, UP, bp, 0.4)
	end
	-- the Coast corners: the new inner barrier (from z -60) joins what is left of the old outer barrier
	barrier(-1966, -60, -1936, -46.6, TOP - 0.05)
	barrier(3266, -60, 3236, -46.6, TOP - 0.05)
	-- the Ring's north side at RN_N: its barrier and sound wall again, up to the Center Link's mouth (52 wide)
	for _, x in { { 206.7, 331 }, { 387, 514 } } do
		barrier(x[1], -1184, x[2], -1184)
		L.beam(V3(x[1], TOP + 8.6, -1184), V3(x[2], TOP + 8.6, -1184), 0.4, 5.4, UP, {
			Name = "SoundWall", Material = Enum.Material.Metal, MaterialVariant = L.MV.MetalSheet, Color = Color3.fromRGB(150, 138, 118),
			Parent = f, CanQuery = false, CastShadow = true }, 0.3)
	end
	return C.count(f)
end

for _, ch in W.Chains do
	if not only or only == ch.name then state.total += #ch.pts - 1 end
end
C.waypoint("Before Loop 1 roads")
task.spawn(function()
	local ok, err = pcall(function()
		for _, ch in W.Chains do
			if not only or only == ch.name then
				state.chain = ch.name
				buildChain(ch)
			end
		end
		if not only and W.Stubs then
			-- barrier stubs beside a new mouth on an old road: { ax, az, bx, bz, y }
			local f = C.own(root, "Joints")
			for _, s in W.Stubs do
				L.beam(V3(s[1], s[5] + TOP + 3.2, s[2]), V3(s[3], s[5] + TOP + 3.2, s[4]), 2, 4.2, UP, C.with(C.BARRIER, { Name = "Barrier", Parent = f }), 0.4)
			end
			table.insert(state.report, "stubs: " .. #W.Stubs)
		elseif not only then
			table.insert(state.report, "joints: " .. joints() .. " parts")
		end
	end)
	state.err = if ok then nil else tostring(err)
	state.finished = true
	C.waypoint("Loop 1 roads")
end)
return "roads started: " .. state.total .. " segments; poll _G.MT2_Roads"
