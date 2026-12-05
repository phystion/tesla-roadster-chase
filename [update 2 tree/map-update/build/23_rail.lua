-- map-update/build/23_rail.lua: the railway, laid from RailLine (the copy's shared module, read from disk).
--   * the OLD spur's steel made whole: each rail was one 2,048-stud part that stopped short at both ends (roads.lua
--     asked for 2,450); four end pieces (additive, butting) carry the rails to z -1500 and z 950
--   * the NEW line from the old spur's north end: ballast (Pebble, 14 wide, as the old), sleepers every 12, two rails
--     5.2 apart; on the ground up the embankment to the Divide Tunnel, through it (21_tunnels builds the shell),
--     then on a VIADUCT 28 up: a concrete deck on single piers every 64 studs (never on a road), the ballast bed on
--     it, round the curve (radius 520) and east over Northgate to a buffer
--   * two station platforms (a site for the train's stops): Sports Park and Northgate, each a paved slab level with
--     the train's floor (RailLine.PlatformTop over the line), a name board
-- Owns Map.Roads.Expansion.Rail. The trees and the bush that stood on the old track are taken out by 00_clear.lua.
local G = ...
G.check("23_rail")
local L = G.lib()
local RN = G.roads()
local W = G.load("build/world.lua", G)
local K = G.load("build/kit.lua", G, L)
local RL = G.load("src/ReplicatedStorage/Shared/RailLine.lua")
local V3 = Vector3.new
local UP = Vector3.yAxis
local MAT = Enum.Material
local TOP = K.TOP
local map = L.map()

G.waypoint("Before map update rail")
local F = K.own(K.rootRoads(), "Rail")
local report = {}
local function say(fmt: string, ...)
	table.insert(report, string.format(fmt, ...))
end
local BALLAST = { Material = MAT.Pebble, Color = Color3.fromRGB(122, 106, 94) }
local SLEEPER = { Material = MAT.Wood, Color = Color3.fromRGB(70, 54, 44) }
local STEEL = { Material = MAT.Metal, Color = Color3.fromRGB(150, 150, 156) }
local HALF_GAUGE = RL.Gauge / 2
local corr = W.corridors()

-- 1. the old spur's rails -----------------------------------------------------------------------------
do
	local old = map.Roads:FindFirstChild("Rail")
	local f = L.folder(F, "OldSpurEnds", true)
	local made = 0
	if old then
		for _, p in old:GetChildren() do
			if p:IsA("BasePart") and p.Size.Z > 1000 and p.Size.X < 1 then
				local z0, z1 = p.Position.Z - p.Size.Z / 2, p.Position.Z + p.Size.Z / 2
				for _, e in { { RL.OldSpur.z0, z0 }, { z1, RL.OldSpur.z1 } } do
					if e[2] - e[1] > 0.5 then
						L.deco(K.with(STEEL, { Name = "Rail", Size = V3(p.Size.X, p.Size.Y, e[2] - e[1]), CFrame = CFrame.new(p.Position.X, p.Position.Y, (e[1] + e[2]) / 2), Parent = f }))
						made += 1
					end
				end
				say("old rail at x %.1f: steel z %.0f..%.0f, now z %.0f..%.0f", p.Position.X, z0, z1, RL.OldSpur.z0, RL.OldSpur.z1)
			end
		end
	end
	say("old spur: %d end pieces added", made)
end

-- 2. the new line ---------------------------------------------------------------------------------------
local D0, D1 = RL.OldSpur.d1, RL.Length
local tunnel = RL.Tunnels[1]
local via = RL.Viaduct
local curve0, curve1 = 3950, 3950 + 520 * math.pi / 2
local function lineAt(d: number): CFrame
	-- on the centre line at the line's ground level, facing the way d grows
	return RL.at(d) * CFrame.new(0, -RL.RailTop, 0)
end
-- stops: where pieces must end
local function pieces(a: number, b: number, step: number): { { number } }
	local out = {}
	local n = math.max(1, math.ceil((b - a) / step - 1e-6))
	for k = 0, n - 1 do
		table.insert(out, { a + (b - a) * k / n, a + (b - a) * (k + 1) / n })
	end
	return out
end
-- the climb's blends bend the line: short pieces there; the level viaduct: long ones; the curve: chords
local climb0, climb1 = D0, 950 + 2300
local spans = {
	{ climb0, climb0 + 120, 30, "ground" }, { climb0 + 120, tunnel.d0, 80, "ground" },
	{ tunnel.d0, climb1 - 120, 110, "tunnel" }, { climb1 - 120, via.d0, 30, "tunnel" },
	{ via.d0, climb1, 30, "viaduct" }, { climb1, curve0, 175, "viaduct" }, { curve0, curve1, 51.05, "curve" }, { curve1, D1, 204, "viaduct" },
}
local fNew = L.folder(F, "Line", true)
local nBallast, nDeck, nRail = 0, 0, 0
local alt = 0
for _, sp in spans do
	for _, pc in pieces(sp[1], sp[2], sp[3]) do
		local a, b = RL.point(pc[1]), RL.point(pc[2])
		local onCurve = sp[4] == "curve"
		-- a chord round the curve: the pieces overlap a little at the inside and stand 0.04 apart in height by turns
		local extend = if onCurve then 0.75 else 0
		alt = if onCurve then 1 - alt else 0
		local lift = V3(0, -0.04 * alt, 0)
		if sp[4] == "viaduct" or onCurve then
			L.beam(a + V3(0, -0.8, 0) + lift, b + V3(0, -0.8, 0) + lift, 16, 2.2, UP, K.with(K.CONCRETE, { Name = "ViaductDeck", Parent = fNew }), extend)
			nDeck += 1
		end
		L.beam(a + V3(0, TOP, 0) + lift, b + V3(0, TOP, 0) + lift, if sp[4] == "ground" or sp[4] == "tunnel" then 14 else 13, 1.2, UP, K.with(BALLAST, { Name = "Ballast", Parent = fNew }), extend)
		nBallast += 1
		-- rails: two to a chord on the curve (they follow the arc twice as closely)
		for _, rp in pieces(pc[1], pc[2], if onCurve then 26 else 1e9) do
			local ra, rb = RL.point(rp[1]), RL.point(rp[2])
			local dir = (rb - ra).Unit
			local right = dir:Cross(UP).Unit
			for _, s in { -1, 1 } do
				local off = right * (s * HALF_GAUGE) + V3(0, RL.RailTop, 0)
				L.beam(ra + off, rb + off, 0.5, 0.6, UP, K.with(STEEL, { Name = "Rail", Parent = fNew, CanCollide = false, CanQuery = false, CastShadow = false }), 0.04)
				nRail += 1
			end
		end
	end
	task.wait()
end
-- sleepers every 12
local fS = L.folder(F, "Sleepers", true)
local nSleeper = 0
do
	local d = D0 + RL.SleeperSpacing / 2
	while d < D1 - 2 do
		L.deco(K.with(SLEEPER, { Name = "Sleeper", Size = V3(9, 0.35, 1.6), CFrame = lineAt(d) * CFrame.new(0, 0.57, 0), Parent = fS }))
		nSleeper += 1
		d += RL.SleeperSpacing
		L.breathe(80)
	end
end
-- piers under the viaduct: every 64 studs, moved along the line off any road's bed
local fP = L.folder(F, "Piers", true)
local nPier = 0
do
	local d = via.d0 + 20
	while d < D1 - 6 do
		local use = nil
		for _, shift in { 0, 14, -14, 26, -26 } do
			local p = RL.point(d + shift)
			local dd = corr(p.X, p.Z)
			if dd == nil or dd > 8 then
				use = d + shift
				break
			end
		end
		if use then
			local cf = lineAt(use)
			local p = cf.Position
			local under = p.Y - 0.8 - 2.2
			local g = K.groundY(p.X, p.Z, under - 0.5)
			if g and under - g > 6 then
				local h = (under - 2.5) - (g - 1.5)
				local pc = V3(p.X, g - 1.5 + h / 2, p.Z)
				L.part(K.with(K.CONCRETE, { Name = "Pier", Size = V3(5, h, 5), CFrame = CFrame.lookAt(pc, pc + cf.LookVector * V3(1, 0, 1)), Parent = fP }))
				local cc = V3(p.X, under - 1.25, p.Z)
				L.part(K.with(K.CONCRETE, { Name = "PierCap", Size = V3(15, 2.5, 5), CFrame = CFrame.lookAt(cc, cc + cf.LookVector * V3(1, 0, 1)), Parent = fP }))
				nPier += 1
			end
		end
		d += 64
	end
end
-- the east buffer
do
	local cf = lineAt(D1)
	local p = cf.Position
	L.part(K.with(K.CONCRETE, { Name = "Buffer", Size = V3(10, 5, 4), CFrame = cf * CFrame.new(0, 2.5 + TOP, -2), Parent = fNew }))
	L.neon({ Name = "BufferStripe", Size = V3(10.2, 0.8, 0.4), CFrame = cf * CFrame.new(0, 4 + TOP, 0.2), Color = L.C.Red, Parent = fNew })
	local _ = p
end

-- 3. stations ---------------------------------------------------------------------------------------------
local fSt = L.folder(F, "Stations", true)
for _, st in RL.Stations do
	local f = L.folder(fSt, (string.gsub(st.name, " ", "")), true)
	local cf = lineAt(st.d)
	local side = if st.side == "left" then -1 else 1
	local inner = RL.Clearance.width / 2 + 0.2 -- the platform's edge: just outside the train's clear box
	local mid = inner + st.width / 2
	local top = RL.PlatformTop
	-- a bracket slab level with the viaduct's deck carries the platform
	for _, pc in pieces(-st.length / 2, st.length / 2, 130) do
		local a, b = cf * CFrame.new(side * (8 + (inner + st.width - 8) / 2), -0.8, -pc[1]), cf * CFrame.new(side * (8 + (inner + st.width - 8) / 2), -0.8, -pc[2])
		L.beam(a.Position, b.Position, inner + st.width - 8, 2.2, UP, K.with(K.CONCRETE, { Name = "PlatformBase", Parent = f }), 0)
		local pa, pb = cf * CFrame.new(side * mid, top, -pc[1]), cf * CFrame.new(side * mid, top, -pc[2])
		L.beam(pa.Position, pb.Position, st.width, top + 0.8, UP, K.with(K.SIDEWALK, { Name = "Platform", Parent = f }), 0)
	end
	-- legs under the outer edge, off the roads
	for _, u in { -0.42, -0.14, 0.14, 0.42 } do
		local q = (cf * CFrame.new(side * (inner + st.width - 2.5), -3, -u * st.length)).Position
		local dd = corr(q.X, q.Z)
		local g = K.groundY(q.X, q.Z, q.Y - 0.5)
		if g and q.Y - g > 6 and (dd == nil or dd > 6) then
			local h = q.Y - (g - 1.5)
			L.part(K.with(K.CONCRETE, { Name = "PlatformLeg", Size = V3(3, h, 3), CFrame = CFrame.new(q.X, g - 1.5 + h / 2, q.Z), Parent = f }))
		end
	end
	-- a low wall along the back edge and the name board on it
	local wa, wb = cf * CFrame.new(side * (inner + st.width - 0.5), top + 3.4, st.length / 2), cf * CFrame.new(side * (inner + st.width - 0.5), top + 3.4, -st.length / 2)
	L.beam(wa.Position, wb.Position, 1, 3.4, UP, K.with(K.WALL, { Name = "PlatformWall", Parent = f }), 0)
	local nc = (cf * CFrame.new(side * (inner + st.width - 1.2), top + 6.4, 0)).Position
	K.signPanel(f, nc, -cf.RightVector * side, 34, 4.6, { { string.upper(st.name) } }, K.SIGN_BLUE)
	local parts = K.count(f)
	say("station %s: platform %d x %d, %s side, top %.1f over the line (y %.1f); %d parts", st.name, st.length, st.width, st.side, top, cf.Position.Y + top, parts)
end

L.sanitize(F)
local parts, lights, guis, inst = K.count(F)
say("new line d %.0f..%.0f (%.0f studs): ballast %d, viaduct deck %d, rails %d, sleepers %d, piers %d", D0, D1, D1 - D0, nBallast, nDeck, nRail, nSleeper, nPier)
say("Map.Roads.Expansion.Rail: %d instances, %d parts, %d lights, %d SurfaceGuis", inst, parts, lights, guis)
G.waypoint("Map update rail")
return table.concat(report, "\n")
