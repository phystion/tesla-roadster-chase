-- map-update/build/21_tunnels.lua: the four tunnels: bores through the terrain and their concrete shells.
--   North       NorthTunnel chain, x 360, z -1640..-2260: 72 clear wide, 28 high, 620 long (two-way, 52-wide road + walkways)
--   East        EastTunnel chain through the east mountain: 72 clear wide, 28 high, 485 long (the expressway's 66)
--   Underpass   SportsUnderpass chain under the Outer Loop: 44 clear wide, 28 high, 250 long, floor 41.6 under the ground
--   Rail        the railway's Divide Tunnel (RailLine.Tunnels[1]): 22 clear wide, 22.8 over the ballast, climbing
-- Each: Terra.tunnel (a voxel bore; the old tiles it touches are copied first), walls + roof in 320-stud pieces
-- (DP Tunnel concrete, shadow casting: the inside is dark by itself), raised walkways beside the road, wall lamps
-- every 48 studs on alternating sides 20 up (a lens + one unshadowed SurfaceLight, on day and night), and a portal
-- at each end (lintel, two pilasters, two wing walls).
-- Owns Map.Roads.Expansion.Tunnels (under Map.Roads: WallFaces never climbs it). Run after 10_terrain.lua and
-- 20_roads.lua (the decks are 20_roads'); 10_terrain.lua undoes the bores, so run this again after it.
local G = ...
G.check("21_tunnels")
local L = G.lib()
local RN = G.roads()
local W = G.load("build/world.lua", G)
local K = G.load("build/kit.lua", G, L)
local Terra = G.load("build/terra.lua", G, W)
local RL = G.load("src/ReplicatedStorage/Shared/RailLine.lua")
local XP = RN.Expansion
local N = RN.Nodes
local V3 = Vector3.new
local UP = Vector3.yAxis
local MAT = Enum.Material

G.waypoint("Before map update tunnels")
local F = K.own(K.rootRoads(), "Tunnels")
local report = {}
local function say(fmt: string, ...)
	table.insert(report, string.format(fmt, ...))
end

-- A (first portal) and B at the road's SURFACE level. o: clearW, clearH, wall, roof, deckW (0: no walkways),
-- lamp = { every, height }, lintel (height of the portal's lintel, default 9), wings (default 40; 0 = none)
local function shell(name: string, A: Vector3, B: Vector3, o: { [string]: any })
	local f = L.folder(F, name, true)
	local len = (B - A).Magnitude
	local look = (B - A).Unit
	local right = look:Cross(UP).Unit
	local up = right:Cross(look).Unit
	local flat = V3(look.X, 0, look.Z).Unit
	local wallP = K.with(K.TUNNEL, { Parent = f })
	local n = math.ceil(len / 320)
	local top = o.clearH + o.roof
	for k = 0, n - 1 do
		local p0, p1 = A:Lerp(B, k / n), A:Lerp(B, (k + 1) / n)
		for _, s in { -1, 1 } do
			local off = right * (s * (o.clearW / 2 + o.wall / 2))
			L.beam(p0 + off + up * top, p1 + off + up * top, o.wall, top + 2, up, K.with(wallP, { Name = "TunnelWall" }), 0)
		end
		L.beam(p0 + up * top, p1 + up * top, o.clearW, o.roof, up, K.with(wallP, { Name = "TunnelRoof" }), 0)
		local wk = (o.clearW - (o.deckW or o.clearW)) / 2
		if wk > 0.5 then
			for _, s in { -1, 1 } do
				local off = right * (s * (o.deckW / 2 + wk / 2))
				L.beam(p0 + off + up * 0.5, p1 + off + up * 0.5, wk, 2.5, up, K.with(K.WALL, { Name = "Walkway", Parent = f }), 0)
			end
		end
	end
	-- lamps
	local lamps = 0
	if o.lamp then
		local d = o.lamp.every / 2
		local side = 1
		while d < len do
			local p = A + look * d + up * o.lamp.height + right * (side * (o.clearW / 2 - 0.3))
			local inward = -right * side
			local lens = L.lens({ Name = "TunnelLamp", Size = V3(8, 1.2, 0.5), CFrame = CFrame.lookAt(p, p + inward), Color = L.C.Lamp, Parent = f })
			local sl = Instance.new("SurfaceLight")
			sl.Face = Enum.NormalId.Front
			sl.Angle = 170
			sl.Range = 60
			sl.Brightness = o.lamp.brightness or 1.6
			sl.Color = L.C.Lamp
			sl.Shadows = false
			sl.Parent = lens
			lamps += 1
			side = -side
			d += o.lamp.every
		end
	end
	-- portals
	local lintelH = o.lintel or 9
	local wing = if o.wings == nil then 40 else o.wings
	for _, e in { { A, -flat }, { B, flat } } do
		local c, out = e[1], e[2]
		local r = out:Cross(UP).Unit
		local outerHalf = o.clearW / 2 + 8
		local pc = c + out * 2.5 + UP * (o.clearH + lintelH / 2)
		L.part(K.with(K.WALL, { Name = "PortalLintel", Size = V3(outerHalf * 2, lintelH, 5), CFrame = CFrame.lookAt(pc, pc + out), Parent = f }))
		for _, s in { -1, 1 } do
			local hc = (o.clearH + 1.5) / 2 - 1.5
			local pp = c + out * 2.5 + r * (s * (o.clearW / 2 + 4)) + UP * hc
			L.part(K.with(K.WALL, { Name = "PortalPilaster", Size = V3(8, o.clearH + 1.5, 5), CFrame = CFrame.lookAt(pp, pp + out), Parent = f }))
			if wing > 0 then
				local wh = o.clearH + lintelH
				local wp = c + out * 1.5 + r * (s * (outerHalf + wing / 2)) + UP * (wh / 2 - 1.5)
				L.part(K.with(K.WALL, { Name = "PortalWing", Size = V3(wing, wh + 3, 3), CFrame = CFrame.lookAt(wp, wp + out), Parent = f }))
			end
		end
	end
	local parts, lights = K.count(f)
	say("%s: %.0f long, clear %g x %g; %d parts, %d lamps", name, len, o.clearW, o.clearH, parts, lights)
	return f
end

local TOPV = V3(0, K.TOP, 0)
-- North Tunnel ------------------------------------------------------------------------------------
do
	local A, B = N.NT_S, N.NT_N
	local t = XP.NorthTunnel
	local bored, raised = Terra.tunnel(A, B, t.width / 2 + 4 + 2, function()
		return 0
	end, 2.2, function()
		return K.TOP + t.height + 3
	end, 6)
	say("North bore: %d columns, land raised over %d (the portals' hoods)", bored, raised)
	shell("North", A + TOPV, B + TOPV, { clearW = t.width, clearH = t.height, wall = 4, roof = 3, deckW = t.road, lamp = { every = 48, height = 20 } })
end
task.wait()
-- East Tunnel -------------------------------------------------------------------------------------
do
	local A, B = N.ET_S, N.ET_N
	local t = XP.EastTunnel
	local bored, raised = Terra.tunnel(A, B, t.width / 2 + 4 + 2, function()
		return 0
	end, 2.2, function()
		return K.TOP + t.height + 3
	end, 6)
	say("East bore: %d columns, land raised over %d", bored, raised)
	shell("East", A + TOPV, B + TOPV, { clearW = t.width, clearH = t.height, wall = 4, roof = 3, deckW = 66, lamp = { every = 48, height = 20 } })
end
task.wait()
-- the underpass under the Outer Loop ---------------------------------------------------------------
do
	local A, B = N.UP_E, N.UP_W
	local t = XP.Underpass
	local bored, raised = Terra.tunnel(A, B, t.width / 2 + 4 + 2, function()
		return t.floor
	end, 2.2, function()
		return t.floor + K.TOP + t.height + 3
	end, 6, Enum.Material.Ground)
	say("Underpass bore: %d columns, land raised over %d", bored, raised)
	-- the portals' lintels reach up to the ground (the cut's end wall)
	local lintel = -(t.floor + K.TOP + t.height) + 1
	shell("Underpass", A + TOPV, B + TOPV, { clearW = t.width, clearH = t.height, wall = 4, roof = 3, deckW = t.road, lamp = { every = 46, height = 18 }, lintel = lintel, wings = 46 })
end
task.wait()
-- the railway's Divide Tunnel ------------------------------------------------------------------------
do
	local tn = RL.Tunnels[1]
	local A, B = tn.a, tn.b
	local function level(t: number): number
		return RL.height(tn.d0 + (tn.d1 - tn.d0) * t)
	end
	local clearH = RL.Clearance.height + (RL.RailTop - 0.4) -- over the ballast's top
	local bored, raised = Terra.tunnel(A, B, RL.Clearance.width / 2 + 3 + 2, level, 2.0, function(t)
		return level(t) + 0.4 + clearH + 2
	end, 6)
	say("Rail bore: %d columns, land raised over %d", bored, raised)
	shell("Rail", A + TOPV, B + TOPV, { clearW = RL.Clearance.width, clearH = clearH, wall = 3, roof = 2, lamp = { every = 96, height = 16, brightness = 1.2 }, wings = 24 })
end

L.sanitize(F)
local parts, lights, _, inst = K.count(F)
say("Map.Roads.Expansion.Tunnels: %d instances, %d parts, %d lights; terrain copies kept %d", inst, parts, lights, #Terra.store():GetChildren())
G.waypoint("Map update tunnels")
return table.concat(report, "\n")
