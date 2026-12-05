-- build/map/citystunts.lua: stunt features spread through the city (2026-10-20, user: "side
-- walls are the coolest, and ramps too. incorporate them more in city map").
--   WALL RIDES (tag Stick): a curved quarter-pipe rolls up from the road edge into a tall
--     vertical concrete wall with an open top (no curling lip: a car driven straight up
--     flies up and drops back onto the wall instead of being thrown across the road),
--     tapered in and out band by band so a car can drift up onto it and back down:
--       the ring highway's four straights (inner side), the Coast highway's north side and
--       east side (outer side), the Coast tunnel (rebuilt wider as a full tube: both walls,
--       upper quarter-pipes and a Stick ceiling),
--       two skirt walls beside the Western Viaduct, and two downtown alley pipes.
--   LOOPS (Stick): downtown plaza (east of street D), the RE_E interchange (Coast north
--     side), the industrial yard, the beach west of the x = 1650 access, the Western Viaduct.
--   RAMPS (tag Ramp): highway-side jumps on the ring's south and north strips, the creek
--     jump under the Western Viaduct, the warehouse roof-to-roof gap with its up-ramp, beach
--     kicker pairs, the plaza loop's run-out kicker.
--   GATES (tag StuntGate, in Map.StuntGates.<Feature>, folder attribute CityStunt): every
--     wall ride and loop pays like the Stunt Park ones. Gate attributes: Stunt, Order,
--     Reward, Window, plus Feature (both directions and both walls of one feature share it)
--     and Cooldown (seconds): StuntService pays a feature at most once per Cooldown and
--     decays repeats of the same feature (anti-farm).
-- Traffic and police never meet any of it: everything sits beyond the lane edges (the
-- highway barrier is opened only along a feature), on plazas, yards, beach and under the
-- viaduct; RoadNetwork is untouched (verify.lua: 0 lane misses).
-- Owns Map.CityStunts and the CityStunt gate folders; replaces roads.lua's Map.Roads.Tunnel
-- contents with the wider wall-ride tunnel and opens the highway barriers beside features;
-- clears trees, palms, umbrellas and highway lamps inside build/map/stuntzones.lua (forest,
-- coast and roads skip those zones on rebuild). Carves terrain where features need room.
-- Run after roads, forest, coast, industrial, city and stunts (rerun it after any of them),
-- then finish.lua and breakables.lua as usual.

local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local ZONES = L.load("build/map/stuntzones.lua")
local C, V3, CF = L.C, L.V3, L.CF
local MAT = Enum.Material
local TOP = RN.ROAD_TOP
local UP = Vector3.yAxis
local T = workspace.Terrain

local map = L.map()
-- _G.CityStuntsOnly = "CoastTunnel" before running rebuilds just that feature (its model
-- and gate folder) and leaves every other feature as it is
local ONLY = _G.CityStuntsOnly
_G.CityStuntsOnly = nil
local root
if ONLY then
	root = map:FindFirstChild("CityStunts") or L.folder(map, "CityStunts")
	local old = root:FindFirstChild(ONLY)
	if old then
		old:Destroy()
	end
else
	root = L.folder(map, "CityStunts", true)
	for _, g in map.StuntGates:GetChildren() do
		if g:GetAttribute("CityStunt") then
			g:Destroy()
		end
	end
end
local report = {}

----------------------------------------------------------------------------------------
-- Palette (DP VEXA concrete, LED white lights and trims)
----------------------------------------------------------------------------------------
-- LED white for every light and trim (the map's light colour since the user's "not a big fan of
-- the neon for the lights", then "remove the remaining neon everywhere too"): lights are
-- SmoothPlastic lenses with a Light, trims are SmoothPlastic (L.lens) in the same colour; no Neon)
local LED = Color3.fromRGB(225, 232, 255)
local WALL = { Material = MAT.Concrete, MaterialVariant = "DP Tunnel", Color = Color3.fromRGB(150, 148, 144) }
local BACK = { Material = MAT.Concrete, MaterialVariant = "DP Wall", Color = Color3.fromRGB(118, 116, 112) }
local ASPH = { Material = MAT.Concrete, MaterialVariant = "DP Asphalt", Color = Color3.fromRGB(60, 60, 62) }
local RAMPP = { Material = MAT.Concrete, MaterialVariant = L.MV.Concrete, Color = Color3.fromRGB(146, 142, 136) }
local PAVE = { Material = MAT.Concrete, MaterialVariant = L.MV.OldConcrete, Color = Color3.fromRGB(132, 128, 122) }
local METAL = { Material = MAT.Metal, Color = C.DarkMetal }

local function props(base: { [string]: any }, extra: { [string]: any }): { [string]: any }
	local p = table.clone(base)
	for k, v in extra do
		p[k] = v
	end
	return p
end

local function addLight(part: BasePart, color: Color3, range: number, brightness: number?)
	local pl = Instance.new("PointLight")
	pl.Range, pl.Brightness, pl.Color, pl.Shadows = range, brightness or 1.6, color, false
	pl.Parent = part
end

-- a flat surface slab between two ground points (Y ignored), top at y
local function slab(parent: Instance, a: Vector3, b: Vector3, width: number, y: number, base: { [string]: any }?, name: string?): BasePart
	return L.beam(V3(a.X, y, a.Z), V3(b.X, y, b.Z), width, 1, UP, props(base or ASPH, { Name = name or "Spur", Parent = parent }), 0.4)
end
-- round joint pad where two slabs meet at an angle
local function pad(parent: Instance, p: Vector3, d: number, y: number, base: { [string]: any }?)
	L.part(props(base or ASPH, {
		Name = "Pad", Shape = Enum.PartType.Cylinder, Size = V3(1, d, d),
		CFrame = CF(p.X, y - 0.51, p.Z) * CFrame.Angles(0, 0, math.pi / 2), Parent = parent,
	}))
end

-- remove terrain inside a box (room for walls, tunnels, loops)
local function carve(cf: CFrame, size: Vector3)
	T:FillBlock(cf, size, MAT.Air)
end

----------------------------------------------------------------------------------------
-- Clear props inside the stunt zones (their builders skip the zones on rebuild)
----------------------------------------------------------------------------------------
local function inZone(p: Vector3, margin: number): boolean
	for _, z in ZONES do
		if p.X > z[1] - margin and p.X < z[2] + margin and p.Z > z[3] - margin and p.Z < z[4] + margin then
			return true
		end
	end
	return false
end
if not ONLY then
	local KILL = { Tree1 = true, Tree3 = true, Palm = true, Bush = true, Grass1 = true, Grass2 = true, Grass3 = true, Grass4 = true, FallenTree = true, PowerPole = true, Pine1 = true, Pine2 = true, HighwayLamp = true, BeachUmbrella = true }
	local LOOSE = { UmbrellaPole = true, Umbrella = true, Towel = true }
	local n = 0
	local scan = { map.Forest, map.Coast:FindFirstChild("Beach"), map.Roads:FindFirstChild("Coast") }
	for _, f in scan do
		if f then
			for _, d in f:GetDescendants() do
				if d.Parent and d:IsA("Model") and KILL[d.Name] and inZone(d:GetPivot().Position, if d.Name == "HighwayLamp" then 0 else 8) then
					d:Destroy()
					n += 1
				elseif d.Parent and d:IsA("BasePart") and LOOSE[d.Name] and inZone(d.Position, 6) then
					d:Destroy()
					n += 1
				end
			end
		end
	end
	table.insert(report, "cleared " .. n .. " props inside the stunt zones")
end

----------------------------------------------------------------------------------------
-- Highway barrier openings: cut the jersey barrier, its reflector strip and any sound wall
-- beside a stretch. cf on the road centre (LookVector along the road); lateral range
-- [l0, l1] (+ = cf's right) and along range [a0, a1] (studs ahead of cf).
----------------------------------------------------------------------------------------
local function openBarrier(folder: Instance, cf: CFrame, l0: number, l1: number, a0: number, a1: number): number
	local cut = 0
	local axis = cf.LookVector
	for _, p in folder:GetDescendants() do
		if p:IsA("BasePart") and p.Size.Z > 1 and (p.MaterialVariant == "DP Barrier" or p.Name == "SoundWall" or (math.abs(p.Size.X - 2.15) < 0.05 and math.abs(p.Size.Y - 0.35) < 0.05)) then
			local look = p.CFrame.LookVector
			if math.abs(look:Dot(axis)) > 0.985 then
				local c = cf:PointToObjectSpace(p.Position)
				if c.X >= l0 and c.X <= l1 and math.abs(c.Y) < 20 then
					local u, half = -c.Z, p.Size.Z / 2
					local u0, u1 = u - half, u + half
					if u1 > a0 and u0 < a1 then
						for _, iv in { { u0, math.min(a0, u1) }, { math.max(a1, u0), u1 } } do
							if iv[2] - iv[1] > 0.5 then
								local q = p:Clone()
								q.Size = V3(p.Size.X, p.Size.Y, iv[2] - iv[1])
								q.CFrame = p.CFrame + axis * ((iv[1] + iv[2]) / 2 - u)
								q.Parent = p.Parent
							end
						end
						p:Destroy()
						cut += 1
					end
				end
			end
		end
	end
	return cut
end

----------------------------------------------------------------------------------------
-- Gates
----------------------------------------------------------------------------------------
local gateCount = 0
local function gateFolder(feature: string): Instance
	local f = map.StuntGates:FindFirstChild(feature)
	if f then
		f:Destroy()
	end
	f = Instance.new("Folder")
	f.Name = feature
	f:SetAttribute("CityStunt", true)
	f.Parent = map.StuntGates
	return f
end
type GateOpts = { reward: number, window: number, cooldown: number }
local function gate(folder: Instance, stunt: string, order: number, cf: CFrame, size: Vector3, o: GateOpts)
	local g = L.zone({ Name = stunt .. "_" .. order, Size = size, CFrame = cf, Parent = folder, CanTouch = true, Tags = { "StuntGate" } })
	g:SetAttribute("Stunt", stunt)
	g:SetAttribute("Order", order)
	g:SetAttribute("Reward", o.reward)
	g:SetAttribute("Window", o.window)
	g:SetAttribute("Feature", folder.Name)
	g:SetAttribute("Cooldown", o.cooldown)
	gateCount += 1
end
-- one stunt through boxes in order, optionally with a reversed copy (<stunt>2)
local function gateRun(folder: Instance, stunt: string, boxes: { { any } }, o: GateOpts, twoWay: boolean)
	for i, b in boxes do
		gate(folder, stunt, i, b[1], b[2], o)
		if twoWay then
			gate(folder, stunt .. "2", #boxes - i + 1, b[1], b[2], o)
		end
	end
end

----------------------------------------------------------------------------------------
-- WALL RIDE. cf: road (or floor) centre at the start, LookVector along the wall, Y up.
-- side +1 builds on cf's right, -1 on its left. Profile in (d = outward from o0, h = up):
-- a quarter circle of radius R in nq bands, a vertical band up to H (open top: a car driven
-- straight up flies up and drops back onto the wall), or for tubes an upper quarter of
-- radius topR into a ceiling. Band i starts and ends (i-1)*step in from
-- the ends (a staircase taper so the car drifts up onto it and comes back down).
-- o = { o0, R, H, len, nq, step, topR, thick, backFull, backTop, noCap, copeSeg, lights, lightRange }
-- Returns the model and the gate boxes at the given fractions along it.
----------------------------------------------------------------------------------------
local function bank(parent: Instance, name: string, cf: CFrame, side: number, o: { [string]: any }): (Model, (fracs: { number }) -> { { any } })
	local m = L.model(parent, name)
	local R, H, len, nq, step, o0 = o.R, o.H, o.len, o.nq, o.step or 0, o.o0
	local thick = o.thick or 2
	local pts = {}
	for k = 0, nq do
		local th = (math.pi / 2) * k / nq
		table.insert(pts, { R * math.sin(th), R * (1 - math.cos(th)) })
	end
	if H > R + 0.5 then
		table.insert(pts, { R, H })
	end
	-- optional upper quarter-pipe of radius topR curving from the wall into a ceiling (tubes)
	local topR = o.topR or 0
	if topR > 0 then
		local nTop = o.nTop or 3
		for k = 1, nTop do
			local ph = (math.pi / 2) * k / nTop
			table.insert(pts, { R - topR + topR * math.cos(ph), H + topR * math.sin(ph) })
		end
	end
	local right = cf.RightVector * side
	local look = cf.LookVector
	local function P(d: number, h: number, u: number): Vector3
		return cf.Position + right * (o0 + d) + UP * h + look * u
	end
	local surf = props(o.surface or WALL, { Parent = m, Tags = { "Stick" }, Name = "WallRide" })
	local vertStart = 0
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local s = (i - 1) * step
		if len - 2 * s < 6 then
			continue
		end
		if i == nq + 1 then
			vertStart = s
		end
		local td, th = b[1] - a[1], b[2] - a[2]
		local segLen = math.sqrt(td * td + th * th)
		local n = (right * -th + UP * td).Unit
		local dm, hm = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local t = if i > nq + 1 then 1.2 else thick
		L.beam(P(dm, hm, s), P(dm, hm, len - s), segLen + 0.3, t, n, surf, 0)
	end
	-- backing behind the vertical band, a cap over the top, neon coping with lights
	local topD, topH = pts[#pts][1], pts[#pts][2]
	local backD = R + thick
	local u0, u1 = if o.backFull then 0 else vertStart, if o.backFull then len else len - vertStart
	if u1 - u0 > 6 and not o.noCap then
		local bh = (o.backTop or H) + 1
		L.part(props(BACK, { Name = "Backing", Size = V3(2, bh, u1 - u0), CFrame = CFrame.fromMatrix(P(backD + 1, bh / 2 - 1, (u0 + u1) / 2), right, UP), Parent = m }))
		local cw = backD + 2 - math.min(topD, R)
		local capY = math.max(topH, H) + 0.4
		L.part(props(BACK, { Name = "Cap", Size = V3(cw, 1.2, u1 - u0), CFrame = CFrame.fromMatrix(P(backD + 2 - cw / 2, capY, (u0 + u1) / 2), right, UP), Parent = m }))
		-- coping: a neon trim on the cap's road edge, a light fixture every third section
		local seg = o.copeSeg or 40
		local nseg = math.max(1, math.floor((u1 - u0) / seg + 0.5))
		local sl = (u1 - u0) / nseg
		for k = 0, nseg - 1 do
			local mid = u0 + (k + 0.5) * sl
			L.lens({ Name = "Coping", Size = V3(0.8, 0.5, sl - 0.6), CFrame = CFrame.fromMatrix(P(backD + 2 - cw + 0.4, capY + 0.8, mid), right, UP), Color = LED, Parent = m })
			if o.lights ~= false and k % 3 == 1 then
				-- a light fixture on the cap (lens, no Neon: user rule for lights)
				local lens = L.lens({ Name = "StripLight", Size = V3(1.6, 0.4, 5), CFrame = CFrame.fromMatrix(P(backD + 2 - cw + 2, capY + 0.8, mid), right, UP), Color = LED, Parent = m })
				addLight(lens, LED, o.lightRange or 70, 1.8)
			end
		end
		-- a thin guide line along the vertical face
		if H > R + 2 then
			L.beam(P(R - 0.06, (R + H) / 2, u0 + 4), P(R - 0.06, (R + H) / 2, u1 - 4), 0.9, 0.2, -right, { Name = "Guide", Material = MAT.SmoothPlastic, Color = LED, Parent = m, CanCollide = false, CanQuery = false, CastShadow = false }, 0)
		end
	end
	local function boxes(fracs: { number }): { { any } }
		local out = {}
		local lat0, lat1 = math.max(0.6 * R, 2.5), R + 1
		local h0, h1 = math.max(0.3 * R, 3), math.max(topH, H) + 1
		for _, f in fracs do
			local c = P((lat0 + lat1) / 2, (h0 + h1) / 2, len * f)
			table.insert(out, { CFrame.fromMatrix(c, right, UP), V3(lat1 - lat0, h1 - h0, 10) })
		end
		return out
	end
	return m, boxes
end

-- the highway wall-ride profile (66-wide roads: starts at the lane edge, 33)
local HWY = { o0 = 33.15, R = 22, H = 34, nq = 7, step = 8, thick = 3 }
local function hwyBank(parent: Instance, name: string, cf: CFrame, len: number, side: number): (Model, any)
	local o = table.clone(HWY)
	o.len = len
	-- room: no terrain (verges, hill toes) inside the wall
	local c = cf.Position + cf.RightVector * side * (33 + 16) + cf.LookVector * (len / 2) + UP * 25
	carve(CFrame.fromMatrix(c, cf.RightVector, UP), V3(32, 49, len + 4))
	return bank(parent, name, cf, side, o)
end

----------------------------------------------------------------------------------------
-- LOOP: cf at the entry point on the surface (LookVector = travel), side +1 shifts the exit
-- lane to cf's right by `shift`. W wide, radius R, seg segments, side rails, two light towers.
-- Returns the gate boxes (entry runway, top, exit runway).
----------------------------------------------------------------------------------------
local function loop(parent: Instance, name: string, cf: CFrame, side: number, R: number, W: number, shift: number, seg: number): (Model, { { any } })
	local m = L.model(parent, name)
	local right = cf.RightVector * side
	local look = cf.LookVector
	-- the sideways shift eases in and out ((phi - sin phi) / 2pi): the car enters and leaves
	-- the loop straight along its runways
	local function P(phi: number): Vector3
		return cf.Position + right * (shift * (phi - math.sin(phi)) / (2 * math.pi)) + UP * (R * (1 - math.cos(phi))) + look * (R * math.sin(phi))
	end
	local function n(phi: number): Vector3
		return (UP * math.cos(phi) - look * math.sin(phi)).Unit
	end
	local surf = props(ASPH, { Name = "LoopSegment", Parent = m, Tags = { "Stick" } })
	for k = 0, seg - 1 do
		local p0, p1 = (k / seg) * 2 * math.pi, ((k + 1) / seg) * 2 * math.pi
		local mid = (p0 + p1) / 2
		-- each road piece sits square to the loop, so its joints run straight across and every face
		-- meets the next across the whole width. Laid along the drifting line (until 2026-11-02) the
		-- joints left a step, up to 0.33 studs at the edges, and a car bottoming out at speed hit
		-- those like walls. The sides end under the rails; GuideAxis keeps the line for Arcade's guide.
		local chord = P(p1) - P(p0)
		local drift = chord:Dot(right)
		local run = chord - right * drift
		local up = n(mid)
		local across = run.Unit:Cross(up).Unit
		local piece = L.part(props(surf, {
			Size = V3(W * chord.Magnitude / run.Magnitude + math.abs(drift) + 0.06, 2, run.Magnitude + 0.6),
			CFrame = CFrame.fromMatrix((P(p0) + P(p1)) / 2 - up, across, up, -run.Unit),
		}))
		piece:SetAttribute("GuideAxis", chord.Unit)
		local r = chord.Unit:Cross(up).Unit
		for _, s in { -1, 1 } do
			L.beam(P(p0) + r * s * (W / 2 + 0.6) + up * 2.6, P(p1) + r * s * (W / 2 + 0.6) + up * 2.6, 1.2, 3.2, up, {
				Name = "LoopRail", Material = if k % 2 == 0 then MAT.SmoothPlastic else MAT.Metal,
				Color = if k % 2 == 0 then LED else C.DarkMetal, Parent = m, CastShadow = false,
			}, 0.6)
		end
		L.breathe(30)
	end
	-- two light towers beside the loop, a beam over the top
	local towerH = 2 * R + 10
	local tops = {}
	for _, lat in { -(W / 2 + 6), shift + W / 2 + 6 } do
		local b = cf.Position + right * lat
		L.part(props(METAL, { Name = "Tower", Size = V3(4, towerH, 4), CFrame = CF(b.X, cf.Position.Y + towerH / 2 - 1, b.Z), Parent = m }))
		local head = L.lens({ Name = "TowerLight", Size = V3(4.4, 1.6, 4.4), CFrame = CF(b.X, cf.Position.Y + towerH, b.Z), Color = LED, Parent = m })
		addLight(head, LED, 90, 2)
		table.insert(tops, V3(b.X, cf.Position.Y + towerH + 1.4, b.Z))
	end
	L.part(props(METAL, { Name = "TopBeam", Size = V3(3, 2, (tops[2] - tops[1]).Magnitude + 4), CFrame = CFrame.lookAt((tops[1] + tops[2]) / 2, tops[2]), Parent = m, CanCollide = false }))
	local function box(p: Vector3, size: Vector3): { any }
		return { CFrame.fromMatrix(p, right, UP), size }
	end
	local boxes = {
		box(cf.Position - look * 26 + UP * 12, V3(W + 6, 24, 10)),
		box(cf.Position + right * (shift / 2) + UP * (2 * R - 6), V3(W + 6, 22, 30)),
		box(cf.Position + right * shift + look * 26 + UP * 12, V3(W + 6, 24, 10)),
	}
	return m, boxes
end

----------------------------------------------------------------------------------------
-- KICKER / LANDING: a solid concrete wedge (tag Ramp) on the ground. low = ground point
-- at the centre of the low edge, dir = flat direction toward the high edge.
----------------------------------------------------------------------------------------
local function wedge(parent: Instance, name: string, low: Vector3, dir: Vector3, len: number, width: number, h: number, lip: boolean): BasePart
	dir = L.flat(dir).Unit
	local center = low + dir * (len / 2) + UP * (h / 2)
	local w = L.part(props(RAMPP, { Name = name, Size = V3(width, h, len), CFrame = CFrame.lookAt(center, center - dir), Parent = parent, Tags = { "Ramp" } }), "WedgePart")
	if lip then
		local a = math.atan2(h, len)
		local along = (dir * math.cos(a) + UP * math.sin(a)).Unit
		local hi = low + dir * len + UP * h
		local p = hi - along * 1.2
		local nrm = along:Cross(dir:Cross(UP)).Unit
		if nrm.Y < 0 then
			nrm = -nrm
		end
		L.lens({ Name = "Lip", Size = V3(width - 1, 0.2, 1.6), CFrame = CFrame.lookAt(p + nrm * 0.11, p + nrm * 0.11 + along, nrm), Color = C.Red, Parent = parent })
	end
	return w
end

local MASTH = 26
-- a lamp mast (the highway lamp kit, LED white) at ground point p, head toward `toward`
local function mast(parent: Instance, p: Vector3, toward: Vector3, h: number?)
	L.lamp(parent, p, L.flat(toward - p).Unit, { height = h or MASTH, arm = 6, color = LED, light = true, spot = true, range = 80, brightness = 1.5, name = "StuntLamp" })
end

local stats = { walls = 0, loops = 0, ramps = 0 }
local ringF = map.Roads:FindFirstChild("Ring")
local coastF = map.Roads:FindFirstChild("Coast")
local cutTotal = 0

----------------------------------------------------------------------------------------
-- 1. RING HIGHWAY: wall rides on the inner side of all four straights; the south and
--    north strips add a highway-side jump on a paved apron.
----------------------------------------------------------------------------------------
local WALLRIDE = { reward = 120, window = 8, cooldown = 15 }
-- An angled barrier flare where an opening ends (highway style): from the road edge at
-- uRoad out to lateral latWide at uWide, so a car still low on a wall's bank or on the
-- shoulder is turned back onto the road at a glancing angle instead of meeting a square
-- barrier end.
local BARRIERP = { Material = MAT.Concrete, MaterialVariant = "DP Barrier", Color = Color3.fromRGB(181, 181, 185) }
local function flare(parent: Instance, cf: CFrame, side: number, uRoad: number, uWide: number, latWide: number)
	local r = cf.RightVector * side
	local a = cf.Position + r * 34 + cf.LookVector * uRoad
	local b = cf.Position + r * latWide + cf.LookVector * uWide
	L.beam(a + UP * 3.2, b + UP * 3.2, 2, 4.2, UP, props(BARRIERP, { Name = "BarrierFlare", Parent = parent }), 0.8)
end

-- flares: { { uRoad, uWide }, ... } along cf0 on its right side
local function ringWall(name: string, origin: Vector3, toward: Vector3, u0: number, len: number, openA: number, openB: number, flares: { { number } })
	local f = L.model(root, name)
	local cf0 = CFrame.lookAt(origin, toward)
	local cf = cf0 + cf0.LookVector * u0
	local _, boxes = hwyBank(f, "Wall", cf, len, 1)
	cutTotal += openBarrier(ringF, cf0, 31, 40, openA, openB)
	for _, fl in flares do
		flare(f, cf0, 1, fl[1], fl[2], 56)
	end
	gateRun(gateFolder(name), "WallRide", boxes({ 0.35, 0.5, 0.65 }), WALLRIDE, true)
	stats.walls += 1
	return f, cf0
end
-- the highway-side jump on the apron: kicker, a 45-stud gap, landing
local function apronJump(f: Model, cf0: CFrame, a0: number, a1: number, kick: number)
	local r, l = cf0.RightVector, cf0.LookVector
	local function G(lat: number, u: number): Vector3
		return V3((cf0.Position + r * lat + l * u).X, 0, (cf0.Position + r * lat + l * u).Z)
	end
	slab(f, G(47, a0), G(47, a1), 28, TOP - 0.03, ASPH, "Apron")
	carve(CFrame.fromMatrix(cf0.Position + r * 47 + l * ((a0 + a1) / 2) + UP * 20, r, UP), V3(28, 39, a1 - a0))
	wedge(f, "Kicker", G(47, kick) + UP * TOP, l, 48, 26, 12, true)
	wedge(f, "Landing", G(47, kick + 48 + 45 + 60) + UP * TOP, -l, 60, 28, 11, false)
	stats.ramps += 2
	mast(f, G(64, kick + 24), G(40, kick + 24))
	mast(f, G(64, kick + 48 + 45 + 30), G(40, kick + 48 + 45 + 30))
end
if not ONLY then
	-- east straight, southbound (inner side = west)
	ringWall("RingEastWall", V3(1550, TOP, -700), V3(1550, TOP, 0), 0, 450, -30, 492, { { -30, -2 }, { 492, 452 } })
	-- south straight, westbound: wall, then the jump strip up to the RS_S junction
	local f, cf0 = ringWall("RingSouthStrip", V3(600, TOP, 1050), V3(0, TOP, 1050), 0, 440, -42, 712, { { -42, -2 } })
	apronJump(f, cf0, 380, 712, 470)
	-- north straight, eastbound: the jump strip from the RN_N junction, then the wall
	local f2, cf2 = ringWall("RingNorthStrip", V3(400, TOP, -1150), V3(2000, TOP, -1150), 200, 490, -12, 726, { { 726, 692 } })
	apronJump(f2, cf2, -12, 200, 10)
	-- west straight, northbound (inner side = east)
	ringWall("RingWestWall", V3(-1250, TOP, -250), V3(-1250, TOP, -2000), 0, 440, -42, 478, { { -42, -2 }, { 478, 442 } })
	table.insert(report, "ring walls: 4 (+2 apron jumps)")
end

----------------------------------------------------------------------------------------
-- 2. COAST HIGHWAY: the north side (outer side, with the RE_E interchange loop) and the
--    east side south of the tunnel (outer side).
----------------------------------------------------------------------------------------
local LOOPG = { reward = 150, window = 6, cooldown = 12 }
if not ONLY then
	local f = L.model(root, "CoastNorthStrip")
	local cf0 = CFrame.lookAt(V3(2750, TOP, -110), V3(0, TOP, -110)) -- westbound, right = north
	local _, boxes = hwyBank(f, "Wall", cf0, 520, 1)
	gateRun(gateFolder("CoastNorthWall"), "WallRide", boxes({ 0.35, 0.5, 0.65 }), WALLRIDE, true)
	cutTotal += openBarrier(coastF, cf0, 31, 40, -42, 614)
	flare(f, cf0, 1, -42, -2, 56)
	cutTotal += openBarrier(coastF, cf0, 31, 40, 948, 1012)
	stats.walls += 1
	-- interchange loop: slip road off the shoulder, lead-in, loop, exit lane, slip back on
	local y = TOP - 0.03
	local cfL = CFrame.lookAt(V3(1990, TOP, -185), V3(0, TOP, -185))
	carve(CF(1960, 40, -200), V3(260, 80, 100))
	slab(f, V3(2172, 0, -150), V3(2060, 0, -185), 28, y)
	pad(f, V3(2060, 0, -185), 28, y - 0.01)
	slab(f, V3(2060, 0, -185), V3(1990, 0, -185), 28, y, ASPH, "Runway")
	slab(f, V3(1990, 0, -219), V3(1890, 0, -219), 28, y, ASPH, "Runway")
	pad(f, V3(1890, 0, -219), 28, y - 0.01)
	slab(f, V3(1890, 0, -219), V3(1764, 0, -140), 28, y)
	local _, lboxes = loop(f, "Loop", cfL, 1, 36, 28, 34, 60)
	gateRun(gateFolder("InterchangeLoop"), "Loop", lboxes, LOOPG, false)
	mast(f, V3(2075, 0, -215), V3(2040, 0, -185))
	mast(f, V3(1875, 0, -250), V3(1890, 0, -219))
	stats.loops += 1
end
if not ONLY then
	local f = L.model(root, "CoastEastWall")
	local cf0 = CFrame.lookAt(V3(3300, TOP, 1760), V3(3300, TOP, 0)) -- northbound, right = east
	local _, boxes = hwyBank(f, "Wall", cf0, 460, 1)
	gateRun(gateFolder("CoastEastWall"), "WallRide", boxes({ 0.35, 0.5, 0.65 }), WALLRIDE, true)
	cutTotal += openBarrier(coastF, cf0, 31, 40, -42, 502)
	flare(f, cf0, 1, -42, -2, 56)
	flare(f, cf0, 1, 502, 462, 56)
	stats.walls += 1
end

----------------------------------------------------------------------------------------
-- 3. COAST TUNNEL (RoadNetwork.Tunnel): a wall-ride TUBE (2026-10-21, user: "add more
--    light in tunnel and also its too steep - clipping and the car cant go on ceiling").
--    Cross-section, from each lane edge (33.15 off the centre line): a radius-18 quarter-pipe
--    in 10 bands (9 degrees each), an 8-stud vertical band, a radius-18 upper quarter-pipe in
--    10 bands into a flat Stick ceiling 44 above the road: one smooth curve road -> wall ->
--    ceiling, every band full length (no staircase steps). Structural walls and roof sit
--    behind it, the bore is carved clear of terrain, portal frames close the mouths. The
--    tube starts 40 in from each mouth; barrier flares inside the mouths turn a car on the
--    shoulder back onto the road. Lights: 36 warm-white lit lens strips on the ceiling
--    (lit faces, no Neon) and 12 PointLights (one per 40 studs, Shadows off).
--    roads.lua's old 72-wide box (Map.Roads.Tunnel) is emptied.
----------------------------------------------------------------------------------------
if not ONLY or ONLY == "CoastTunnel" then
	local TN = RN.Tunnel
	local X, Z0, Z1 = TN.x, TN.z0, TN.z1
	local LEN, MID = Z1 - Z0, (Z0 + Z1) / 2
	local f = L.model(root, "CoastTunnel")
	local old = map.Roads:FindFirstChild("Tunnel")
	if old then
		old:ClearAllChildren()
	end
	local O0, R, V, TR = 33.15, 18, 8, 18
	local H = R + V -- top of the vertical band
	local THICK = 2.5
	local WX = O0 + R + THICK + 1.5 -- structural wall centre line
	local ROOF = TOP + H + TR -- the ceiling's face
	-- the bore: wider and taller than the tube, so no terrain pokes in anywhere
	carve(CF(X, (ROOF + 8) / 2 - 2, MID), V3(2 * WX + 12, ROOF + 12, LEN + 4))
	local IN = 40 -- the tube starts this far in from each mouth (flares before it)
	local cfM = CFrame.lookAt(V3(X, TOP, Z0), V3(X, TOP, Z1)) -- at the south mouth
	local cf = cfM + cfM.LookVector * IN
	local o = { o0 = O0, R = R, H = H, nq = 10, step = 0, topR = TR, nTop = 10, thick = THICK, len = LEN - 2 * IN, noCap = true }
	local gf = gateFolder("CoastTunnel")
	for _, side in { 1, -1 } do
		local _, boxes = bank(f, if side > 0 then "WestWall" else "EastWall", cf, side, o)
		gateRun(gf, if side > 0 then "WallRide" else "WallRideE", boxes({ 0.35, 0.5, 0.65 }), WALLRIDE, true)
		stats.walls += 1
	end
	local TUN = { Material = MAT.Concrete, MaterialVariant = "DP Tunnel", Color = Color3.fromRGB(150, 148, 144) }
	-- the ceiling between the two upper quarter-pipes: Stick, full tube length
	local cIn = O0 + R - TR
	L.beam(V3(X, ROOF, Z0 + IN), V3(X, ROOF, Z1 - IN), 2 * cIn + 0.6, 1.2, -UP, props(WALL, { Name = "Ceiling", Parent = f, Tags = { "Stick" } }), 0)
	-- ENTRY RAMPS (no blunt band ends to drive into): in the 40 studs from each mouth to the
	-- tube, the lower quarter-pipe is lofted from flat on the shoulder (at the mouth) up to its
	-- full curve (at the tube), as Stick triangles hanging outward; a car on the shoulder
	-- rides up onto the wall instead of hitting it. (Replaces the barrier flares, which
	-- funnelled a drifting car straight into the band ends.)
	local prof = {}
	for k = 0, 10 do
		local th = (math.pi / 2) * k / 10
		table.insert(prof, { R * math.sin(th), R * (1 - math.cos(th)) })
	end
	local function loftTri(a: Vector3, b: Vector3, c: Vector3, outward: Vector3, parent: Instance)
		local ab, ac, bc = b - a, c - a, c - b
		local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
		if abd > acd and abd > bcd then
			c, a = a, c
		elseif acd > bcd and acd > abd then
			a, b = b, a
		end
		ab, ac, bc = b - a, c - a, c - b
		local right = ac:Cross(ab)
		if right.Magnitude < 1e-6 then
			return
		end
		right = right.Unit
		local upv = bc:Cross(right).Unit
		local back = bc.Unit
		local height = math.abs(ab:Dot(upv))
		local hang = if right:Dot(outward) > 0 then right else -right
		local shift = hang * 1.0 -- 2-stud solid behind the face
		for _, w in { { Vector3.new(2, height, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2, right, upv, back) }, { Vector3.new(2, height, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2, -right, upv, -back) } } do
			if w[1].Y > 0.05 and w[1].Z > 0.05 then
				L.part(props(WALL, { Name = "EntryRamp", Size = w[1], CFrame = w[2] + shift, Parent = parent, Tags = { "Stick" } }), "WedgePart")
			end
		end
	end
	for _, side in { 1, -1 } do
		local r = cfM.RightVector * side
		for _, e in { { 2, IN }, { LEN - 2, LEN - IN } } do
			local zM, zT = cfM.Position + cfM.LookVector * e[1], cfM.Position + cfM.LookVector * e[2]
			local function at(base: Vector3, d: number, h: number): Vector3
				return base + r * (O0 + d) + UP * h
			end
			for i = 1, #prof - 1 do
				local a0, a1 = prof[i], prof[i + 1]
				local m0, m1 = at(zM, a0[1], 0.02), at(zM, a1[1], 0.02)
				local t0, t1 = at(zT, a0[1], a0[2]), at(zT, a1[1], a1[2])
				-- outward: away from the tube's axis, through the wall
				local out = (r * a0[2] / R - UP * (1 - a0[2] / R) - r * 0.3).Unit
				loftTri(m0, m1, t1, out, f)
				loftTri(m0, t1, t0, out, f)
			end
		end
	end
	for _, s in { -1, 1 } do
		L.part(props(TUN, { Name = "TunnelWall", Size = V3(3, ROOF + 4, LEN), CFrame = CF(X + s * (WX + 1.5), (ROOF + 4) / 2 - 1, MID), Parent = f }))
		L.part(props(TUN, { Name = "Shoulder", Size = V3(WX - 33, 1, LEN), CFrame = CF(X + s * (33 + (WX - 33) / 2), TOP - 0.56, MID), Parent = f }))
		-- portal cheeks between the cutting and the tube
		for _, z in { Z0, Z1 } do
			L.part(props(TUN, { Name = "Portal", MaterialVariant = "DP Wall", Size = V3(10, ROOF + 6, 4), CFrame = CF(X + s * (WX - 3), (ROOF + 6) / 2 - 1, z + (if z == Z0 then -2 else 2)), Parent = f }))
		end
	end
	L.part(props(TUN, { Name = "TunnelRoof", Size = V3(2 * WX + 6, 3, LEN), CFrame = CF(X, ROOF + 3, MID), Parent = f }))
	for _, z in { Z0, Z1 } do
		L.part(props(TUN, { Name = "Portal", MaterialVariant = "DP Wall", Size = V3(2 * WX + 16, 9, 4), CFrame = CF(X, ROOF + 6, z + (if z == Z0 then -2 else 2)), Parent = f }))
	end
	-- lights: three lit lens strips per row on the ceiling, a PointLight in the middle one
	local warm = Color3.fromRGB(255, 236, 212)
	local lights = 0
	for z = Z0 + 26, Z1 - 20, 40 do
		for _, lx in { -18, 0, 18 } do
			local lp = L.litFinish(L.lens({ Name = "TunnelLight", Size = V3(1.6, 0.3, 16), CFrame = CF(X + lx, ROOF - 0.1, z), Color = warm, Parent = f }), false)
			if lx == 0 then
				addLight(lp, warm, 60, 3)
				lights += 1
			end
		end
	end
	cutTotal += openBarrier(coastF, cfM, -40, 40, -2, LEN + 2)
	table.insert(report, string.format("CoastTunnel: %d parts, tube walls at +-%.1f, ceiling %.1f, %d lights", L.count(f), O0 + R, ROOF, lights))
end

----------------------------------------------------------------------------------------
-- 4. WESTERN VIADUCT RUN (west side of the Coast highway's west straight): a slip road off
--    at z 200, a loop, a skirt wall ride along the viaduct's west edge, a causeway under the
--    deck between the pier rows with the creek jump, a second skirt wall, a slip road back
--    on at z 1790.
----------------------------------------------------------------------------------------
if not ONLY then
	local f = L.model(root, "ViaductRun")
	local y = TOP - 0.03
	local hwy = CFrame.lookAt(V3(-2000, TOP, 0), V3(-2000, TOP, 3000)) -- southbound, right = west
	cutTotal += openBarrier(coastF, hwy, 31, 40, 195, 272)
	cutTotal += openBarrier(coastF, hwy, 31, 40, 1733, 1825)
	carve(CF(-2105, 40, 380), V3(110, 80, 400))
	-- slip road and the loop
	slab(f, V3(-2040, 0, 205), V3(-2100, 0, 300), 28, y)
	pad(f, V3(-2100, 0, 300), 28, y - 0.01)
	slab(f, V3(-2100, 0, 300), V3(-2100, 0, 360), 28, y, ASPH, "Runway")
	local _, lboxes = loop(f, "Loop", CFrame.lookAt(V3(-2100, TOP, 360), V3(-2100, TOP, 3000)), 1, 36, 28, 34, 60)
	gateRun(gateFolder("ViaductLoop"), "Loop", lboxes, LOOPG, false)
	stats.loops += 1
	slab(f, V3(-2134, 0, 360), V3(-2134, 0, 430), 28, y, ASPH, "Runway")
	pad(f, V3(-2134, 0, 430), 28, y - 0.01)
	slab(f, V3(-2134, 0, 430), V3(-2075, 0, 530), 32, y)
	pad(f, V3(-2075, 0, 530), 32, y - 0.01)
	-- skirt walls: track centre x -2075, the bank on its east side (vertical face at -2039)
	local SK = { o0 = 14, R = 22, H = 30, nq = 7, step = 8, thick = 3, backTop = 27 } -- cap ends at x -2034, clear of the deck edge (-2033)
	local VWALL = { reward = 100, window = 8, cooldown = 15 }
	for i, z0 in { 530, 1325 } do
		local cf = CFrame.lookAt(V3(-2075, TOP, z0), V3(-2075, TOP, 3000))
		local o = table.clone(SK)
		o.len = 250
		carve(CF(-2060, 40, z0 + 125), V3(50, 80, 254))
		local _, boxes = bank(f, "SkirtWall" .. i, cf, -1, o)
		slab(f, V3(-2075, 0, z0), V3(-2075, 0, z0 + 250), 32, y, ASPH, "Track")
		gateRun(gateFolder(if i == 1 then "ViaductSkirtN" else "ViaductSkirtS"), "WallRide", boxes({ 0.3, 0.5, 0.7 }), VWALL, true)
		stats.walls += 1
	end
	-- under the deck: diagonal in between the piers, the causeway, the creek jump, out again
	local CW = 30
	pad(f, V3(-2075, 0, 780), 32, y - 0.01)
	slab(f, V3(-2075, 0, 780), V3(-2000, 0, 880), CW, y, PAVE, "Causeway")
	pad(f, V3(-2000, 0, 880), CW, y - 0.01, PAVE)
	slab(f, V3(-2000, 0, 880), V3(-2000, 0, 936), CW, y, PAVE, "Causeway")
	slab(f, V3(-2000, 0, 976), V3(-2000, 0, 1225), CW, y, PAVE, "Causeway")
	pad(f, V3(-2000, 0, 1225), CW, y - 0.01, PAVE)
	slab(f, V3(-2000, 0, 1225), V3(-2075, 0, 1325), CW, y, PAVE, "Causeway")
	pad(f, V3(-2075, 0, 1325), 32, y - 0.01)
	wedge(f, "CreekKicker", V3(-2000, y, 905), V3(0, 0, 1), 31, 26, 8.4, true)
	wedge(f, "CreekLanding", V3(-2000, y, 1056), V3(0, 0, -1), 80, 26, 8.2, false)
	stats.ramps += 2
	-- piers under the causeway (the valley floor drops to -19 at the creek)
	for z = 900, 1200, 50 do
		if z < 936 or z > 976 then
			L.part(props(PAVE, { Name = "Pier", Size = V3(22, 22, 4), CFrame = CF(-2000, y - 1 - 11, z), Parent = f }))
		end
	end
	-- low kerbs along the causeway edges with marker strips
	for _, seg in { { 880, 936 }, { 976, 1225 } } do
		for _, s in { -1, 1 } do
			local x = -2000 + s * (CW / 2 - 0.5)
			L.part(props(BACK, { Name = "Kerb", Size = V3(1, 1.4, seg[2] - seg[1]), CFrame = CF(x, y + 0.7, (seg[1] + seg[2]) / 2), Parent = f }))
			L.lens({ Name = "KerbStripe", Size = V3(1.1, 0.3, seg[2] - seg[1] - 2), CFrame = CF(x, y + 1.5, (seg[1] + seg[2]) / 2), Color = LED, Parent = f })
		end
	end
	-- light fixtures under the deck, on the pier-row side of the causeway
	for z = 900, 1200, 75 do
		local lens = L.lens({ Name = "StripLight", Size = V3(1.6, 0.4, 5), CFrame = CF(-2000 - CW / 2 + 0.5, y + 1.85, z), Color = LED, Parent = f })
		addLight(lens, LED, 50, 1.4)
	end
	local jg = gateFolder("CreekJump")
	gateRun(jg, "CreekJump", {
		{ CF(-2000, y + 12, 940), V3(CW, 12, 8) },
		{ CF(-2000, y + 6, 1030), V3(CW, 12, 60) },
	}, { reward = 100, window = 4, cooldown = 12 }, false)
	-- out: slip road back onto the highway
	slab(f, V3(-2075, 0, 1575), V3(-2040, 0, 1795), 28, y)
	pad(f, V3(-2075, 0, 1575), 32, y - 0.01)
	mast(f, V3(-2110, 0, 250), V3(-2070, 0, 250))
	mast(f, V3(-2110, 0, 1690), V3(-2065, 0, 1690))
	table.insert(report, "ViaductRun: " .. L.count(f) .. " parts")
end

----------------------------------------------------------------------------------------
-- 5. INDUSTRIAL YARD: a loop from the z -900 gate, an up-ramp onto the south warehouse
--    roof and kickers over the 48-stud gap between the south and centre warehouse roofs.
----------------------------------------------------------------------------------------
if not ONLY then
	local f = L.model(root, "IndustrialStunts")
	local yard = 0.38
	local _, lboxes = loop(f, "Loop", CFrame.lookAt(V3(-380, yard, -900), V3(2000, yard, -900)), 1, 36, 26, 32, 60)
	gateRun(gateFolder("IndustrialLoop"), "Loop", lboxes, LOOPG, false)
	stats.loops += 1
	-- roofs: top 23.2, south warehouse z -606..-514, centre -746..-654, x -391..-309
	local ROOF = 23.2
	carve(CF(-350, 30, -400), V3(50, 60, 200))
	-- a paved run-up on the grass south of the yard, then the up-ramp onto the south roof
	slab(f, V3(-350, 0, -300), V3(-350, 0, -419), 40, TOP - 0.03, PAVE, "RunUp")
	wedge(f, "RoofRamp", V3(-350, TOP - 0.03, -418), V3(0, 0, -1), 96, 40, ROOF - TOP + 0.03, false)
	wedge(f, "RoofKicker", V3(-350, ROOF, -578), V3(0, 0, -1), 28, 36, 9.1, true)
	wedge(f, "RoofKicker", V3(-350, ROOF, -682), V3(0, 0, 1), 28, 36, 9.1, true)
	stats.ramps += 3
	local rg = gateFolder("RoofGap")
	gateRun(rg, "RoofGap", {
		{ CF(-350, ROOF + 14, -612), V3(36, 14, 8) },
		{ CF(-350, ROOF + 8, -690), V3(36, 14, 50) },
	}, { reward = 80, window = 3, cooldown = 12 }, false)
	gateRun(rg, "RoofGap2", {
		{ CF(-350, ROOF + 14, -648), V3(36, 14, 8) },
		{ CF(-350, ROOF + 8, -570), V3(36, 14, 50) },
	}, { reward = 80, window = 3, cooldown = 12 }, false)
	mast(f, V3(-376, 0, -440), V3(-350, 0, -440), 30)
	table.insert(report, "Industrial: " .. L.count(f) .. " parts")
end

----------------------------------------------------------------------------------------
-- 6. DOWNTOWN: a paved plaza east of street D with a loop (southbound) and a run-out kicker,
--    and two alley pipes through the blocks (both walls ride-able).
----------------------------------------------------------------------------------------
if not ONLY then
	local f = L.model(root, "PlazaLoop")
	local Y = 0.8 -- sidewalk height
	carve(CF(505, 30, 275), V3(236, 60, 238))
	L.part(props(PAVE, { Name = "Plaza", Size = V3(234, 1, 238), CFrame = CF(505, Y - 0.5, 275), Parent = f }))
	local _, lboxes = loop(f, "Loop", CFrame.lookAt(V3(520, Y, 250), V3(520, Y, 3000)), 1, 36, 28, 34, 60)
	gateRun(gateFolder("PlazaLoop"), "Loop", lboxes, LOOPG, false)
	stats.loops += 1
	wedge(f, "RunoutKicker", V3(486, Y, 352), V3(0, 0, 1), 40, 32, 10, true)
	stats.ramps += 1
	for _, p in { V3(395, 0, 165), V3(615, 0, 165), V3(395, 0, 385), V3(615, 0, 385) } do
		mast(f, p + V3(0, Y, 0), V3(505, 0, 275))
	end
end
if not ONLY then
	local f = L.model(root, "DowntownAlleys")
	local Y = 0.8
	local AL = { o0 = 3, R = 7, H = 22, nq = 4, step = 5, thick = 1.6, backFull = true, copeSeg = 34, lightRange = 40 }
	local ALLEYG = { reward = 70, window = 5, cooldown = 12 }
	for _, a in { { "AlleyWest", -392, -188, 20 }, { "AlleyEast", 128, 332, 17 } } do
		local len = a[3] - a[2]
		local cf = CFrame.lookAt(V3(a[2], Y, a[4]), V3(a[3], Y, a[4]))
		L.part(props(PAVE, { Name = "AlleyFloor", Size = V3(len, 1, 20), CFrame = CF((a[2] + a[3]) / 2, Y - 0.5, a[4]), Parent = f }))
		local o = table.clone(AL)
		o.len = len
		local gf = gateFolder(a[1])
		for _, side in { 1, -1 } do
			local _, boxes = bank(f, a[1] .. (if side > 0 then "S" else "N"), cf, side, o)
			gateRun(gf, if side > 0 then "WallRide" else "WallRideN", boxes({ 0.3, 0.7 }), ALLEYG, true)
			stats.walls += 1
		end
	end
	table.insert(report, "DowntownAlleys: " .. L.count(f) .. " parts")
end

----------------------------------------------------------------------------------------
-- 7. BEACH (west of the x = 1650 access): a loop on a concrete pad and two kicker pairs.
----------------------------------------------------------------------------------------
if not ONLY then
	local f = L.model(root, "BeachStunts")
	local COAST = RN.CoastBounds
	local function cz(x: number): number
		return RN.coastZ(math.clamp(x, COAST.X0, COAST.X1))
	end
	local function frame(x: number): CFrame
		local a, b = V3(x - 2, 0, cz(x - 2)), V3(x + 2, 0, cz(x + 2))
		return CFrame.lookAt(V3(x, 0, cz(x)), V3(x, 0, cz(x)) + (b - a).Unit)
	end
	local tp = RaycastParams.new()
	tp.FilterType = Enum.RaycastFilterType.Include
	tp.FilterDescendantsInstances = { T }
	local function sandY(p: Vector3): number
		local h = workspace:Raycast(V3(p.X, 100, p.Z), V3(0, -200, 0), tp)
		return if h then h.Position.Y else 0
	end
	-- the loop pad: offsets 82..152 from the highway centre, x 1520..1652
	local fr = frame(1590)
	local sea = fr.RightVector
	local padC = fr.Position + sea * 117
	local hi = -math.huge
	for dx = -66, 66, 11 do
		for off = 82, 152, 10 do
			hi = math.max(hi, sandY(fr.Position + fr.LookVector * dx + sea * off))
		end
	end
	local Y = math.max(hi, 0) + 0.3
	carve(CFrame.fromMatrix(padC + UP * (Y + 30), sea, UP), V3(72, 60, 136))
	L.part(props(PAVE, { Name = "Pad", Size = V3(70, 3, 134), CFrame = CFrame.fromMatrix(padC + UP * (Y - 1.5), sea, UP), Parent = f }))
	local entry = fr.Position + sea * 100 + UP * Y
	local _, lboxes = loop(f, "Loop", CFrame.lookAt(entry, entry - fr.LookVector), -1, 36, 28, 34, 60)
	gateRun(gateFolder("BeachLoop"), "Loop", lboxes, LOOPG, false)
	stats.loops += 1
	-- kicker pairs westward along offset 145
	for _, x in { 1480, 1300 } do
		local fk = frame(x)
		local g = fk.Position + fk.RightVector * 145
		local base = V3(g.X, sandY(g) - 0.2, g.Z)
		wedge(f, "BeachKicker", base, -fk.LookVector, 36, 22, 9, true)
		local fl = frame(x - 36 - 50 - 54)
		local gl = fl.Position + fl.RightVector * 145
		wedge(f, "BeachLanding", V3(gl.X, sandY(gl) - 0.2, gl.Z), fk.LookVector, 54, 22, 9, false)
		stats.ramps += 2
	end
	mast(f, fr.Position + sea * 70 + fr.LookVector * 70 + UP * Y, padC)
	mast(f, fr.Position + sea * 70 - fr.LookVector * 70 + UP * Y, padC)
	table.insert(report, string.format("BeachStunts: %d parts, pad top %.1f", L.count(f), Y))
end

-- NightLight tags for the lights and lenses come from finish.lua (run it after this).
local lights = 0
for _, d in root:GetDescendants() do
	if d:IsA("Light") then
		lights += 1
	end
end

L.sanitize(root)
table.insert(report, string.format("walls %d, loops %d, ramps %d, gates %d, barrier pieces cut %d, lights %d", stats.walls, stats.loops, stats.ramps, gateCount, cutTotal, lights))
table.insert(report, "CityStunts total parts: " .. L.count(root))
return table.concat(report, "\n")
