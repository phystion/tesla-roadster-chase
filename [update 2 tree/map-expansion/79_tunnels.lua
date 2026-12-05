-- map-expansion/79_tunnels.lua (contract T1b, 2026-11-23: contracts/T1b_loop_pilot.md): THE TUNNELS' BUILDER. The roads are
-- chains of the layout's block "CONTRACT T1b" (layouts/main_t1.lua: copy it over layouts/main.lua first, the one it
-- replaces kept as pre/T1b/layouts/main.lua), laid by the standing 40_roads.lua; this lays everything else from the same
-- layout's W.T1b, piece by piece (opt.piece, "vault" when unset: THE LOOP's VAULT LINE, the only piece now; the table of
-- pieces is data, the later ones are rows). Region "main" only. The run order, the undo order and the checks' counts:
-- reports/T1.md section 3.
--   C.run("79_tunnels.lua", mode, { piece = "vault" })
--   "dry"     nothing written. Everything standing in the piece's footprints (the open cutting, the portal, the shaft, the
--             T's' mouths, the gate road, and the volumes the tubes and the hall clear underground) found in the place NOW
--             and sorted: what "clear" takes by name (W.T1b's `take`), the kinds it cuts or moves (`kinds`), anything else
--             = STOP (the run says so on its first line; "clear" refuses). The cover: the ground over every covered column
--             as it stands. The builder's own count (every part "apply" lays, every road piece the layer will lay) and the
--             parts and lights within 1,024 of the spots before and after.
--   "clear"   (refused while "dry" says STOP) the named things and the movable kinds to ServerStorage.MXRemoved.Tunnels
--             (attribute MXParent: where each stood), the cut kinds cut: the original kept there, the pieces of it outside
--             the footprint laid again beside it (tag T1Cut).
--   "terrain" the carve, column by column (ReadVoxelChannels / WriteVoxelChannels, tiles of 256, yielding): a column whose
--             middle lies inside a wall's outer face is cleared (Air, no water) over the piece's range there: a tube's from
--             F = 4 floor((deck top - 2.5) / 4) to C = 4 ceil((deck top + clear + 2.5) / 4), the hall's likewise, an open
--             cutting's and the shaft's from F to the sky; the cells over C stay as they stand (the city's ground: one full
--             cell or more over every roof, proven by "check"). Every tile it may touch is first kept as a TerrainRegion
--             (MXRemoved.Tunnels.Ground_<order>, attributes Corner and Order: once; a second run keeps the first copies).
--   "roads"   the piece's chains laid by 40_roads.lua "apply" one at a time (each waited for): the underground ones into
--             Map.Roads.MXTunnels, the two gates into Map.Roads.MXMain.
--   "apply"   AFTER the roads, 60_world "net" / "slip" (then the rural's "net": trap 1), the pole sync and 45_signals: the
--             walls, walkways, roofs, light bands, the portal and its name, THE VAULT (floor, island, the drum, walls with the
--             arms' openings, the closed south mouth, roof, four lights), THE SPIRAL's shaft (core, walkways, rim wall with
--             its two openings, the tube's entry under the spiral, the bridge's walkways and parapets) into
--             Map.MXLand.Tunnels (attribute RideDoors = true: no wall of it is ever climbed); the street lamps whose light
--             would reach a roof get Range 30 (attribute T1RangeWas, tag T1Lamp); RoadNetwork's TUNNELS block (the
--             `under` edges: W.T1b.underBlock) before its lookup tables. Again = the same.
--   "check"   read only, after "apply" and the session's map / ride walls / breakables / road fixes: every chain laid, the
--             shell's parts, the voxels of every claimed column read back (no solid or water cell in a cleared range; the
--             cell over every covered column full), rays from inside every tube and the hall (each must meet a part of the
--             shell or a deck: no terrain, no daylight), car boxes along every lane (nothing of the shell in a lane), the
--             joints' steps, the lamps, the block, parts and lights within 1,024.
--   "undo"    Map.MXLand.Tunnels gone, the piece's road folders gone, the T1Cut pieces gone, everything in
--             MXRemoved.Tunnels put back where it stood, the ground pasted back (last first), the lamps' Range back, the
--             TUNNELS block out. Then: pre/T1b/layouts/main.lua back over layouts/main.lua and the network (reports/T1.md).
local C, mode, opt = ...
assert(C.region == "main", "79_tunnels.lua builds the mainland's tunnels: _G.MX_REGION = \"main\" first")
local MODES = { dry = true, clear = true, terrain = true, roads = true, apply = true, check = true, undo = true }
assert(MODES[mode], "mode: dry | clear | terrain | roads | apply | check | undo")
local W = C.world()
local T = assert(W.T1b, "this main layout has no contract T1b block: copy layouts/main_t1.lua over layouts/main.lua first")
local o = opt or {}
local PIECE = o.piece or T.piece
local P = assert(T.pieces[PIECE], "no piece " .. tostring(PIECE))
local L = C.lib()
local map = C.map
local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")
local V3, CF = Vector3.new, CFrame.new
local MAT = Enum.Material
local RGB = Color3.fromRGB
local UP = Vector3.yAxis
local S = T.S
local REC = "Tunnels" -- ServerStorage.MXRemoved.Tunnels
local LAND = "Tunnels" -- Map.MXLand.Tunnels
local UNDER_ROOT = "MXTunnels" -- Map.Roads.MXTunnels (the underground chains)
local Y_LO, Y_SKY = -48, 40 -- the voxels written (cells); "the sky" for an open column
local out = {}
local function say(fmt: string, ...)
	table.insert(out, string.format(fmt, ...))
end
local function n0(v: number): string
	return string.format("%.0f", v)
end
local function n2(v: number): string
	return string.format("%.2f", v)
end
local function breathe(k: number, every: number)
	if k % every == 0 then task.wait() end
end

----------------------------------------------------------------------------------------------------------------------------
-- THE CHAINS' GEOMETRY (flat arc lengths from each chain's first point; y = the node's height, the deck's top 0.4 over it)
----------------------------------------------------------------------------------------------------------------------------
local byName = {}
for _, ch in W.Chains do byName[ch.name] = ch end
local geoms = {}
local function geom(name: string): any
	if geoms[name] then return geoms[name] end
	local ch = assert(byName[name], "no chain " .. name)
	local pts, cum, dirs = {}, { 0 }, {}
	for i, p in ch.pts do pts[i] = p end
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local f = V3(b.X - a.X, 0, b.Z - a.Z)
		cum[i] = cum[i - 1] + f.Magnitude
		dirs[i - 1] = if f.Magnitude > 1e-9 then f.Unit else V3(1, 0, 0)
	end
	local g = { ch = ch, pts = pts, cum = cum, dirs = dirs, total = cum[#pts] }
	geoms[name] = g
	return g
end
local function rightOf(d: Vector3): Vector3
	return V3(-d.Z, 0, d.X)
end
-- the point (flat), the node height and the direction at flat arc s (before the first point / past the last: the end
-- chords run on)
local function at(g: any, s: number): (Vector3, number, Vector3)
	local n = #g.pts
	local i = 1
	while i < n - 1 and g.cum[i + 1] < s do i += 1 end
	local a, b = g.pts[i], g.pts[i + 1]
	local len = g.cum[i + 1] - g.cum[i]
	local t = if len > 1e-9 then (s - g.cum[i]) / len else 0
	local p = a:Lerp(b, t)
	return V3(p.X, 0, p.Z), p.Y, g.dirs[i]
end
-- a flat point's place along the chain: arc s, lateral offset (+ = right of travel), the node height there
local function project(g: any, x: number, z: number): (number, number, number)
	local best, bs, bl, by = math.huge, 0, 0, 0
	local n = #g.pts
	for i = 1, n - 1 do
		local a, b = g.pts[i], g.pts[i + 1]
		local dx, dz = b.X - a.X, b.Z - a.Z
		local l2 = dx * dx + dz * dz
		if l2 > 1e-12 then
			local t = ((x - a.X) * dx + (z - a.Z) * dz) / l2
			local tc = t
			if i > 1 then tc = math.max(tc, 0) end
			if i < n - 1 then tc = math.min(tc, 1) end
			local px, pz = a.X + dx * tc, a.Z + dz * tc
			local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
			if d < best then
				local l = math.sqrt(l2)
				best = d
				bs = g.cum[i] + tc * l
				bl = ((x - a.X) * (-dz) + (z - a.Z) * dx) / l
				by = a.Y + (b.Y - a.Y) * tc
			end
		end
	end
	return bs, bl, by
end
local function F(deckTop: number): number
	return 4 * math.floor((deckTop - S.margin) / 4)
end
local function Ctop(deckTop: number, clear: number): number
	return 4 * math.ceil((deckTop + clear + S.margin) / 4)
end
local HALF_IN = S.road / 2 + S.walk -- 20: a wall's inner face
local HALF_OUT = HALF_IN + S.wall -- 25: its outer face
-- the spiral's deck top over a flat point of its shaft: its first (lowest) pass at that point's angle from the centre
local function helixTop(x: number, z: number): number
	local SH = T.shaft
	local a = math.deg(math.atan2(z - SH.c.Z, x - SH.c.X))
	local p = ((90 - a) % 360) / 360
	return SH.foot + (SH.top - SH.foot) * p + S.deckTop
end

----------------------------------------------------------------------------------------------------------------------------
-- THE SHELL AS SPECS (one table per part; "apply" makes them, "dry" counts them, the offline check measures them)
----------------------------------------------------------------------------------------------------------------------------
local LOOK = {
	wall = { Material = MAT.Concrete, MaterialVariant = "DP Tunnel", Color = RGB(150, 148, 144) },
	cutwall = { Material = MAT.Concrete, MaterialVariant = "DP Wall", Color = RGB(150, 148, 144) },
	walk = { Material = MAT.Concrete, MaterialVariant = L.MV.Path, Color = L.C.Sidewalk },
	floor = { Material = MAT.Concrete, MaterialVariant = L.MV.DarkConcrete, Color = RGB(88, 92, 100) },
	island = { Material = MAT.Slate, Color = RGB(70, 72, 80) },
	gold = { Material = MAT.Metal, MaterialVariant = L.MV.ShinyMetal, Color = RGB(212, 172, 62) },
	ring = { Material = MAT.Metal, MaterialVariant = L.MV.ShinyMetal, Color = RGB(236, 206, 120) },
	door = { Material = MAT.Metal, MaterialVariant = L.MV.ShinyMetal, Color = RGB(150, 118, 40) },
	parapet = { Material = MAT.Concrete, MaterialVariant = "DP Barrier", Color = RGB(181, 181, 185) },
	band = { Material = MAT.SmoothPlastic, CastShadow = false },
	fixture = { Material = MAT.SmoothPlastic, Color = RGB(255, 236, 196), CastShadow = false },
}
local specs = {}
local function spec(group: string, name: string, look: string, cf: CFrame, size: Vector3, extra: any?): any
	local s = { group = group, name = name, look = look, cf = cf, size = size }
	if extra then
		for k, v in extra do s[k] = v end
	end
	table.insert(specs, s)
	return s
end
-- a box whose top face's centre line runs from a to b (lib's L.beam, as a spec): width across, thickness down
local function beamCF(a: Vector3, b: Vector3, width: number, thickness: number, extend: number?): (CFrame, Vector3)
	local dir = b - a
	local look = dir.Unit
	local rightV = look:Cross(UP).Unit
	local upV = rightV:Cross(look).Unit
	return CFrame.fromMatrix((a + b) / 2 - upV * (thickness / 2), rightV, upV, -look), V3(width, thickness, dir.Magnitude + (extend or 0))
end
-- an upright box between two flat points (its own lateral offset), y0 .. y1, `thick` across, `ext` past each end
local function uprightCF(a: Vector3, b: Vector3, lateral: number, y0: number, y1: number, thick: number, ext: number): (CFrame, Vector3)
	local f = V3(b.X - a.X, 0, b.Z - a.Z)
	local d = f.Unit
	local r = rightOf(d)
	local mid = V3((a.X + b.X) / 2, (y0 + y1) / 2, (a.Z + b.Z) / 2) + r * lateral
	return CFrame.fromMatrix(mid, r, UP, -d), V3(thick, y1 - y0, f.Magnitude + 2 * ext)
end
local function cylCF(c: Vector3, y0: number, y1: number): CFrame
	return CF(c.X, (y0 + y1) / 2, c.Z) * CFrame.Angles(0, 0, math.pi / 2)
end
local function rgb(t: { number }): Color3
	return RGB(t[1], t[2], t[3])
end
-- the chords of a chain between flat arcs s0 and s1 (the chain's own points in between): { sa, sb }
local function chords(g: any, s0: number, s1: number): { { number } }
	local cuts = { s0 }
	for i = 2, #g.pts - 1 do
		if g.cum[i] > s0 + 0.01 and g.cum[i] < s1 - 0.01 then table.insert(cuts, g.cum[i]) end
	end
	table.insert(cuts, s1)
	local list = {}
	for i = 2, #cuts do table.insert(list, { cuts[i - 1], cuts[i] }) end
	return list
end

-- A RUN of the standard section along a chain: walkways each side, walls each side (`open`: up to S.top; else to the
-- roof's underside + 0.2), and for a covered run the roof slab and the two light bands. Every piece overlaps the next by
-- 0.2 (rule 2); where two would then share a face in a plane (a straight run), every other chord's pieces sit ALT (0.04)
-- off: the walls back and down, the walkways, the roof and the bands down / back (the parity follows the chain's own
-- segments, and an open run's is the other way round, so a cutting meeting its tube in a straight line alternates too)
local ALT = 0.04
local function run(groupName: string, name: string, s0: number, s1: number, open: boolean, parts: any?)
	local g = geom(name)
	local want = parts or { walls = true, walks = true, roof = not open, bands = not open }
	for _, c in chords(g, s0, s1) do
		local pa, ya, da = at(g, c[1])
		local pb, yb = at(g, c[2])
		local ta, tb = ya + S.deckTop, yb + S.deckTop
		local f = math.min(F(ta), F(tb))
		local hiTop = math.max(ta, tb)
		local seg = 1
		local mid = (c[1] + c[2]) / 2
		while seg < #g.pts - 1 and g.cum[seg + 1] <= mid do seg += 1 end
		local alt = ALT * ((seg + (if open then 1 else 0)) % 2)
		if want.walls then
			local top = (if open then S.top else hiTop + S.clear + 0.2) - alt
			if not open then
				assert(top <= math.min(ta, tb) + S.clear + S.roof - ALT, name .. ": a chord too steep for its wall to stay inside the roof")
			end
			for _, side in { -1, 1 } do
				local cf, size = uprightCF(pa, pb, side * (HALF_IN + S.wall / 2 + alt), f - alt, top, S.wall, 0.2)
				spec(groupName, "Wall", if open then "cutwall" else "wall", cf, size)
			end
		end
		if want.walks then
			for _, side in { -1, 1 } do
				local r = rightOf(da)
				local lat = side * (S.road / 2 + S.walk / 2 + alt)
				local a = V3(pa.X, ta + S.kerb - alt, pa.Z) + r * lat
				local b = V3(pb.X, tb + S.kerb - alt, pb.Z) + r * lat
				local cf, size = beamCF(a, b, S.walk + 0.4, hiTop + S.kerb - f, 0.2)
				spec(groupName, "Walkway", "walk", cf, size)
			end
		end
		if want.roof then
			local a = V3(pa.X, ta + S.clear + S.roof - alt, pa.Z)
			local b = V3(pb.X, tb + S.clear + S.roof - alt, pb.Z)
			local cf, size = beamCF(a, b, 2 * HALF_OUT + 0.4 + 2 * alt, S.roof, 0.2)
			spec(groupName, "Roof", "wall", cf, size)
		end
		if want.bands then
			local r = rightOf(da)
			for _, side in { -1, 1 } do
				local lat = side * (HALF_IN - 0.2 + alt)
				local a = V3(pa.X, ta + S.clear - 0.6 - alt, pa.Z) + r * lat
				local b = V3(pb.X, tb + S.clear - 0.6 - alt, pb.Z) + r * lat
				local cf, size = beamCF(a, b, 0.4, 1.2, 0.2)
				spec(groupName, "Band", "band", cf, size, { band = { face = if side > 0 then Enum.NormalId.Left else Enum.NormalId.Right,
					color = rgb(if side > 0 then P.colors.right else P.colors.left) } })
			end
		end
	end
end

local function buildSpecs()
	table.clear(specs)
	-- THE OPEN CUTTINGS
	for _, c in P.cuttings do run("Cutting", c.chain, c.from, c.to, true) end
	-- THE COVERED TUBES (the walls and the roof run 5.3 / 5 into a hall's wall where the tube starts at one; the
	-- walkways 6 into it, over its floor)
	for _, t in P.tubes do
		local intoHall = P.hall and (t.chain == P.hall.arms[1].chain or t.chain == P.hall.arms[2].chain)
		local s0 = t.from
		if intoHall then
			run("Tubes", t.chain, s0 - 5.3, s0, false, { walls = true })
			run("Tubes", t.chain, s0 - 5, s0, false, { roof = true })
			run("Tubes", t.chain, s0 - 6, s0, false, { walks = true })
		end
		run("Tubes", t.chain, s0, t.to, false)
	end
	-- THE PORTALS: the head wall over the mouth, its name on the face looking out
	for _, pt in P.portals do
		local g = geom(pt.chain)
		local pa, ya, d = at(g, pt.at)
		local pb = at(g, pt.into)
		local roofTop = ya + S.deckTop + S.clear + S.roof
		-- (its top 0.04 over the cutting walls' it stands on: no two tops in one plane)
		local cf, size = uprightCF(pb, pa, 0, roofTop - 0.2, S.top + ALT, 2 * HALF_OUT + 0.4, 0)
		-- (uprightCF(pb, pa): its LookVector runs pb -> pa, the Front face looks that way; the name faces the cutting, the
		-- way the chain runs from its portal)
		local face = if (pa - pb):Dot(d) > 0 then Enum.NormalId.Front else Enum.NormalId.Back
		spec("Portal", "HeadWall", "cutwall", cf, size, { text = { face = face, text = pt.name, color = rgb(P.colors.sign) } })
	end
	-- THE HALL
	local H = T.hall
	if P.hall then
		local c = H.c
		local top = c.Y + S.deckTop -- (the ring's deck top)
		local f = F(top)
		local ceil = top + S.hallClear
		spec("Vault", "Floor", "floor", cylCF(c, top - 0.15 - 2.4, top - 0.15), V3(2.4, 2 * 91, 2 * 91), { shape = "Cylinder" })
		spec("Vault", "Island", "island", cylCF(c, f, top + S.kerb), V3(top + S.kerb - f, 2 * (H.island + 0.2), 2 * (H.island + 0.2)), { shape = "Cylinder" })
		spec("Vault", "Drum", "gold", cylCF(c, top + S.kerb - 0.2, ceil + 0.2), V3(ceil - top - S.kerb + 0.4, 2 * H.drum, 2 * H.drum), { shape = "Cylinder" })
		for _, y in { top + 5, ceil - 6 } do
			spec("Vault", "DrumRing", "ring", cylCF(c, y - 0.6, y + 0.6), V3(1.2, 2 * H.drum + 1, 2 * H.drum + 1), { shape = "Cylinder" })
		end
		for k = 0, 3 do
			local a = math.rad(90 * k + 45)
			local rad = V3(math.cos(a), 0, math.sin(a))
			local p = V3(c.X, (top + ceil) / 2 + 1, c.Z) + rad * (H.drum + 0.3)
			spec("Vault", "VaultDoor", "door", CFrame.fromMatrix(p, rad, UP, rad:Cross(UP)), V3(0.8, 18, 18), { shape = "Cylinder" })
		end
		spec("Vault", "Roof", "wall", cylCF(c, ceil, ceil + S.roof), V3(S.roof, 2 * (H.wallIn + S.wall + 0.5), 2 * (H.wallIn + S.wall + 0.5)), { shape = "Cylinder" })
		-- the wall: 24 pieces round the hall, inner faces 90 from the centre; where an arm comes in, the piece is split
		-- along its length at the arm's inside (40 wide): the part over the opening is its lintel from the tube's ceiling
		-- (+0.04: no face in the tube roof's plane) up
		local rIn, n = H.wallIn, 24
		local half = math.pi / n
		local len = 2 * (rIn + S.wall) * math.tan(half) + 0.4
		local lintel0 = top + S.clear + 0.04
		for k = 0, n - 1 do
			local a = 2 * half * k
			local rad = V3(math.cos(a), 0, math.sin(a))
			local tan = V3(-math.sin(a), 0, math.cos(a))
			local mid = V3(c.X, 0, c.Z) + rad * (rIn + S.wall / 2)
			-- the pieces along the tangent: { t0, t1, lintelOnly }
			local cuts = { { -len / 2, len / 2, false } }
			for _, arm in P.hall.arms do
				local ad = math.rad(arm.angle)
				local axis = V3(math.cos(ad), 0, math.sin(ad))
				if rad:Dot(axis) > 0.5 then
					local nrm = V3(-axis.Z, 0, axis.X) -- (the arm's lateral)
					-- lateral(t) = (mid - c + tan t) . nrm
					local l0 = (mid - V3(c.X, 0, c.Z)):Dot(nrm)
					local k1 = tan:Dot(nrm)
					local nxt = {}
					for _, piece in cuts do
						local tA, tB = piece[1], piece[2]
						-- where |lateral| < HALF_IN: t between the two roots
						local r1, r2 = (-HALF_IN - l0) / k1, (HALF_IN - l0) / k1
						local lo, hi = math.min(r1, r2), math.max(r1, r2)
						local cLo, cHi = math.max(tA, lo), math.min(tB, hi)
						if cHi - cLo > 0.05 and not piece[3] then
							if cLo - tA > 0.05 then table.insert(nxt, { tA, cLo, false }) end
							table.insert(nxt, { cLo, cHi, true })
							if tB - cHi > 0.05 then table.insert(nxt, { cHi, tB, false }) end
						else
							table.insert(nxt, piece)
						end
					end
					cuts = nxt
				end
			end
			-- (every other piece 0.04 off in height: neighbours overlap at their corners, so their tops, feet, lintels'
			-- undersides and bands never share a plane)
			local altK = ALT * (k % 2)
			for _, piece in cuts do
				local tm = (piece[1] + piece[2]) / 2
				local y0 = if piece[3] then lintel0 + altK else f - 0.02 - altK
				local y1 = ceil + 0.2 - altK
				-- (a lintel 0.04 back from its neighbours' face: they overlap 0.1 along the wall)
				local pm = mid + tan * tm + (if piece[3] then rad * ALT else Vector3.zero)
				spec("Vault", if piece[3] then "Lintel" else "Wall", "wall", CFrame.fromMatrix(V3(pm.X, (y0 + y1) / 2, pm.Z), tan, UP, -rad),
					V3(piece[2] - piece[1] + (if #cuts > 1 then 0.1 else 0), y1 - y0, S.wall))
			end
			-- its band under the ceiling (inner face)
			local bp = V3(c.X, ceil - 1.2 - altK, c.Z) + rad * (rIn - 0.2)
			-- (fromMatrix(.., tan, UP, -rad): LookVector = rad, outward; the Back face looks at the hall)
			spec("Vault", "Band", "band", CFrame.fromMatrix(bp, tan, UP, -rad), V3(2 * rIn * math.tan(half) - 0.2, 1.2, 0.4),
				{ band = { face = Enum.NormalId.Back, color = rgb(P.colors.hall) } })
		end
		-- the closed mouths: a frame proud of the wall (two jambs, a lintel), a band across the lintel
		for _, cm in P.hall.closed do
			local a = math.rad(cm.angle)
			local rad = V3(math.cos(a), 0, math.sin(a))
			local tan = V3(-math.sin(a), 0, math.cos(a))
			local face = V3(c.X, 0, c.Z) + rad * (rIn - 0.3)
			for _, side in { -1, 1 } do
				local p = face + tan * side * (HALF_IN + 1)
				spec("Vault", "ClosedJamb", "wall", CFrame.fromMatrix(V3(p.X, top - 0.15 + 9.2, p.Z), tan, UP, -rad), V3(2, 18.4, 0.6))
			end
			-- (the lintel 0.04 proud of the jambs' faces)
			local lf = face - rad * ALT
			spec("Vault", "ClosedLintel", "wall", CFrame.fromMatrix(V3(lf.X, top + S.clear + 1, lf.Z), tan, UP, -rad), V3(2 * HALF_IN + 4.2, 2, 0.6))
			local bp = face - rad * 0.4
			spec("Vault", "ClosedBand", "band", CFrame.fromMatrix(V3(bp.X, top + S.clear + 1, bp.Z), tan, UP, -rad), V3(2 * HALF_IN, 0.8, 0.2),
				{ band = { face = Enum.NormalId.Back, color = rgb(P.colors.left) } })
		end
		-- the four lights: a fixture under the ceiling over the ring, a SurfaceLight on its underside
		for _, deg in P.hall.lights do
			local a = math.rad(deg)
			local p = V3(c.X + H.ringR * math.cos(a), ceil - 0.3, c.Z + H.ringR * math.sin(a))
			spec("Vault", "Light", "fixture", CF(p), V3(6, 0.6, 6), { light = P.light, band = { face = Enum.NormalId.Bottom, color = RGB(255, 236, 196) } })
		end
	end
	-- THE SHAFT AND THE SPIRAL
	local SH = T.shaft
	if P.shaft then
		local c = SH.c
		local cflat = V3(c.X, 0, c.Z)
		local sp = geom(P.shaft.spiral)
		local arm = geom(P.shaft.arm)
		local gate = geom(P.shaft.gate)
		local zLine = arm.pts[#arm.pts].Z -- (the line z the arm and the gate share)
		local armTop = arm.pts[#arm.pts].Y + S.deckTop
		local fArm = F(armTop)
		-- (its foot 0.02 under the arm's walls' feet: no shared plane)
		local coreFoot = F(SH.foot + S.deckTop) - 0.02
		spec("Shaft", "Core", "cutwall", cylCF(cflat, coreFoot, SH.top + S.deckTop + 4), V3(SH.top + S.deckTop + 4 - coreFoot, 2 * SH.core, 2 * SH.core),
			{ shape = "Cylinder" })
		-- the spiral's walkways (inner against the core, outer against the rim wall): 5.6 wide, overlapping both
		for i = 2, #sp.pts do
			local A, B = sp.pts[i - 1], sp.pts[i]
			local da = (V3(A.X, 0, A.Z) - cflat).Unit
			local db = (V3(B.X, 0, B.Z) - cflat).Unit
			for _, rw in { SH.rc - S.road / 2 - S.walk / 2 + 0.6 - 1.0, SH.rc + S.road / 2 + S.walk / 2 + 0.4 } do
				-- (inner: centre 53.6; outer: 90.4)
				local a = cflat + da * rw + V3(0, A.Y + S.deckTop + S.kerb, 0)
				local b = cflat + db * rw + V3(0, B.Y + S.deckTop + S.kerb, 0)
				if (b - a).Magnitude > 0.05 then
					local cf, size = beamCF(a, b, 5.6, 4, 0.8)
					spec("Shaft", "Walkway", "walk", cf, size)
				end
			end
		end
		-- the rim wall: 72 pieces (5 degrees), inner face 92, 5 thick; down to the floor under it (the spiral's first pass,
		-- or the arm's); over the arm's line (west of the foot) only its lintel, on the crescent roof; under the bridge
		-- (east of the top) only up to the bridge's underside
		local nW = 72
		local hw = math.pi / nW
		local wl = 2 * SH.wallOut * math.tan(hw) + 0.4
		local roofTop = armTop + S.clear + S.roof
		for k = 0, nW - 1 do
			local a = hw * (2 * k + 1)
			local rad = V3(math.cos(a), 0, math.sin(a))
			local tan = V3(-math.sin(a), 0, math.cos(a))
			local mid = cflat + rad * (SH.wallIn + S.wall / 2)
			local lowTop = math.huge
			for _, t in { -wl / 2, 0, wl / 2 } do
				local q = mid + tan * t
				lowTop = math.min(lowTop, helixTop(q.X, q.Z))
			end
			local onArm = math.abs(mid.Z - zLine) < HALF_OUT and mid.X <= c.X
			local onGate = math.abs(mid.Z - zLine) < HALF_IN + 2 and mid.X > c.X
			local altK = ALT * (k % 2) -- (neighbours overlap at their corners: every other one 0.04 lower)
			local y0 = (if onArm then roofTop else math.min(F(lowTop), if math.abs(mid.Z - zLine) < HALF_OUT + 6 and mid.X <= c.X + 8 then fArm else math.huge)) - altK
			local y1 = (if onGate then SH.top + S.deckTop - 2 else S.top) - altK
			spec("Shaft", if onArm then "Lintel" else "Rim", "cutwall", CFrame.fromMatrix(V3(mid.X, (y0 + y1) / 2, mid.Z), tan, UP, -rad), V3(wl, y1 - y0, S.wall))
		end
		-- THE ARM'S ENTRY (its last stretch, from armFrom to the foot): the walkways on to the foot (they meet the spiral's
		-- there); the south wall straight on under the crescent roof; the crescent roof over the arm where it lies outside
		-- the rim's inner face (4-stud steps); the north wall up to whatever of the spiral is over it (its deck, a walkway)
		local s0, s1 = P.shaft.armFrom, arm.total
		run("Shaft", P.shaft.arm, s0, s1, false, { walks = true })
		do
			local pa = at(arm, s0)
			local pb = at(arm, s1)
			-- (the tube's last wall before it sits 0.04 off the line the other way: this one is the arm's next segment)
			local seg = #arm.pts - 1
			local alt = ALT * (seg % 2)
			local cf, size = uprightCF(pa, pb, HALF_IN + S.wall / 2 + alt, fArm, armTop + S.clear + 0.2 - alt, S.wall, 0.2)
			spec("Shaft", "Wall", "wall", cf, size)
		end
		local STEP = 4
		local x = at(arm, s0).X
		local xEnd = c.X
		local step = 0
		while x < xEnd - 0.01 do
			step += 1
			local alt = ALT * (step % 2)
			local xb = math.min(x + STEP, xEnd)
			-- the crescent roof: from the rim's inner circle (at the step's west end) to the arm's south outer face
			local dx = x - c.X
			local zc = if math.abs(dx) < SH.wallIn then c.Z + math.sqrt(SH.wallIn * SH.wallIn - dx * dx) else -math.huge
			local z0 = math.max(zc, zLine - HALF_OUT - 0.2) - 0.2
			local z1 = zLine + HALF_OUT + 0.2 + alt
			if z1 - z0 > 0.5 then
				spec("Shaft", "Roof", "wall", CF((x + xb) / 2, armTop + S.clear + S.roof / 2 - alt, (z0 + z1) / 2), V3(xb - x + 0.2, S.roof, z1 - z0))
			end
			-- the north wall: what is over it at the step's middle (r from the centre)
			local xm = (x + xb) / 2
			local zn = zLine - (HALF_IN + S.wall / 2)
			local r = math.sqrt((xm - c.X) ^ 2 + (zn - c.Z) ^ 2)
			if r >= SH.core - 0.5 then
				local top
				if r >= SH.wallIn then
					top = armTop + S.clear + 0.2 - alt
				else
					local ht = math.huge
					for _, xx in { x, xm, xb } do ht = math.min(ht, helixTop(xx, zn)) end
					local onWalk = r < SH.rc - S.road / 2 + 0.4 or r > SH.rc + S.road / 2 - 0.4
					top = (if onWalk then ht + S.kerb - 4 else ht - 2) - 0.04
				end
				if top > fArm + 1 then
					spec("Shaft", "Wall", "wall", CF(xm, (fArm - alt + top) / 2, zn - alt), V3(xb - x + 0.3, top - fArm + alt, S.wall))
				end
			end
			x = xb
		end
		-- THE BRIDGE: the gate's first stretch over the shaft, walkways and parapets both sides
		run("Shaft", P.shaft.gate, 0, P.shaft.gateTo, true, { walks = true })
		do
			local pa = at(gate, 0)
			local pb = at(gate, P.shaft.gateTo)
			local top = gate.pts[1].Y + S.deckTop
			for _, side in { -1, 1 } do
				-- (their tops 0.02 under the rim's they cross, whose tops are 4.0 and 3.96: no two tops in one plane)
				local cf, size = uprightCF(pa, pb, side * (HALF_IN + 1), top - 2, S.top - ALT / 2, 2, 0)
				spec("Shaft", "Parapet", "parapet", cf, size)
			end
		end
	end
	return specs
end

----------------------------------------------------------------------------------------------------------------------------
-- THE CARVE'S CLAIMS: the ranges cleared in the column whose middle is (x, z); { { lo, hi } } in studs (cell aligned)
----------------------------------------------------------------------------------------------------------------------------
local claimers = nil
local function setupClaims()
	if claimers then return claimers end
	claimers = {}
	local function deckRange(g: any, s: number): (number, number)
		local lo, hi = math.huge, -math.huge
		for _, ds in { -2.9, 0, 2.9 } do
			local _, y = at(g, s + ds)
			lo, hi = math.min(lo, y + S.deckTop), math.max(hi, y + S.deckTop)
		end
		return lo, hi
	end
	-- the open cuttings: their walls' outer face, from 4 inside the portal's head wall (so the ground's face beside the
	-- tube's earth lands inside it) to the cutting's far end
	for _, c in P.cuttings do
		local g = geom(c.chain)
		local sFrom = c.from
		for _, pt in P.portals do
			if pt.chain == c.chain then sFrom = math.max(sFrom, pt.into + 1) end
		end
		table.insert(claimers, function(x: number, z: number, list: any)
			local s, lat = project(g, x, z)
			if s >= sFrom and s <= c.to and math.abs(lat) < HALF_OUT then
				local lo = deckRange(g, s)
				table.insert(list, { F(lo), Y_SKY })
			end
		end)
	end
	-- the tubes (from 6 before their start, into the hall's wall)
	for _, t in P.tubes do
		local g = geom(t.chain)
		local sTo = t.to
		for _, pt in P.portals do
			if geom(pt.chain).pts[1] == g.pts[#g.pts] then sTo = math.min(sTo, t.to - (-pt.into - 1)) end
		end
		table.insert(claimers, function(x: number, z: number, list: any)
			local s, lat = project(g, x, z)
			if s >= t.from - 6 and s <= sTo and math.abs(lat) < HALF_OUT then
				local lo, hi = deckRange(g, s)
				table.insert(list, { F(lo), Ctop(hi, S.clear) })
			end
		end)
	end
	local H = T.hall
	if P.hall then
		local top = H.c.Y + S.deckTop
		table.insert(claimers, function(x: number, z: number, list: any)
			if (x - H.c.X) ^ 2 + (z - H.c.Z) ^ 2 < (H.wallIn + S.wall) ^ 2 then
				table.insert(list, { F(top), Ctop(top, S.hallClear) })
			end
		end)
	end
	local SH = T.shaft
	if P.shaft then
		local arm = geom(P.shaft.arm)
		local zLine = arm.pts[#arm.pts].Z
		local fArm = F(arm.pts[#arm.pts].Y + S.deckTop)
		local keep = SH.core - 4.8
		table.insert(claimers, function(x: number, z: number, list: any)
			local r2 = (x - SH.c.X) ^ 2 + (z - SH.c.Z) ^ 2
			local inDisk = r2 < SH.wallOut * SH.wallOut
			-- the arm's entry: its band inside the rim is open to the sky from the arm's floor; outside it, a tube
			if math.abs(z - zLine) < HALF_OUT and x <= SH.c.X and x >= arm.pts[#arm.pts - 1].X then
				if inDisk then
					table.insert(list, { fArm, Y_SKY })
				else
					table.insert(list, { fArm, Ctop(arm.pts[#arm.pts].Y + S.deckTop, S.clear) })
				end
			end
			if inDisk and r2 >= keep * keep then
				local lo = math.huge
				for _, d in { { -2, -2 }, { -2, 2 }, { 2, -2 }, { 2, 2 }, { 0, 0 } } do
					lo = math.min(lo, helixTop(x + d[1], z + d[2]))
				end
				table.insert(list, { F(lo), Y_SKY })
			end
		end)
	end
	return claimers
end
local function claimsAt(x: number, z: number): { { number } }
	local list = {}
	for _, f in setupClaims() do f(x, z, list) end
	if #list <= 1 then return list end
	table.sort(list, function(a, b) return a[1] < b[1] end)
	local merged = { { list[1][1], list[1][2] } }
	for i = 2, #list do
		local last = merged[#merged]
		if list[i][1] <= last[2] then last[2] = math.max(last[2], list[i][2]) else table.insert(merged, { list[i][1], list[i][2] }) end
	end
	return merged
end
-- the box (flat) every claim and every footprint lies in
local function pieceBox(): (number, number, number, number)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, name in P.chains do
		for _, p in geom(name).pts do
			x0, x1, z0, z1 = math.min(x0, p.X), math.max(x1, p.X), math.min(z0, p.Z), math.max(z1, p.Z)
		end
	end
	if T.hall and P.hall then
		x0, x1 = math.min(x0, T.hall.c.X - 100), math.max(x1, T.hall.c.X + 100)
		z0, z1 = math.min(z0, T.hall.c.Z - 100), math.max(z1, T.hall.c.Z + 100)
	end
	if T.shaft and P.shaft then
		x0, x1 = math.min(x0, T.shaft.c.X - 100), math.max(x1, T.shaft.c.X + 100)
		z0, z1 = math.min(z0, T.shaft.c.Z - 100), math.max(z1, T.shaft.c.Z + 100)
	end
	return 4 * math.floor((x0 - 40) / 4), 4 * math.ceil((x1 + 40) / 4), 4 * math.floor((z0 - 40) / 4), 4 * math.ceil((z1 + 40) / 4)
end

----------------------------------------------------------------------------------------------------------------------------
-- WHAT STANDS: the footprints (boxes) and the sort of every part found in them
----------------------------------------------------------------------------------------------------------------------------
local function pathOf(inst: Instance): string
	local names = {}
	local cur: Instance? = inst
	while cur and cur ~= map do
		table.insert(names, 1, cur.Name)
		cur = cur.Parent
	end
	return table.concat(names, ".")
end
local function findPath(path: string): Instance?
	local cur: Instance? = map
	for _, seg in string.split(path, ".") do cur = cur and cur:FindFirstChild(seg) end
	return cur
end
local function mineRoot(): { Instance }
	local list = {}
	local land = map:FindFirstChild("MXLand")
	if land and land:FindFirstChild(LAND) then table.insert(list, land[LAND]) end
	local roads = map:FindFirstChild("Roads")
	if roads then
		if roads:FindFirstChild(UNDER_ROOT) then table.insert(list, roads[UNDER_ROOT]) end
		for _, name in P.chains do
			local f = roads:FindFirstChild("MXMain") and roads.MXMain:FindFirstChild(name)
			if f then table.insert(list, f) end
		end
	end
	return list
end
-- the footprints: { cf, size, what, open } (open = a surface footprint: things standing are looked at up to 30 over the
-- ground; underground = the cleared volume)
local function footprints(): { any }
	local list = {}
	local function chordBoxes(name: string, s0: number, s1: number, lateral: number, y0: number, y1: number?, what: string)
		local g = geom(name)
		for _, c in chords(g, s0, s1) do
			local pa, ya = at(g, c[1])
			local pb, yb = at(g, c[2])
			local top = y1 or (math.max(ya, yb) + S.deckTop + S.clear + S.margin)
			local bot = math.min(F(ya + S.deckTop), F(yb + S.deckTop), y0)
			local cf, size = uprightCF(pa, pb, 0, bot, top, 2 * lateral, 0)
			table.insert(list, { cf = cf, size = size, what = what })
		end
	end
	-- (each box stops 0.2 short of a street it meets: a street's deck or sidewalk edge it only touches is not in it)
	for _, c in P.cuttings do chordBoxes(c.chain, c.from, c.to - 0.2, HALF_OUT, -2, 30, "the open cutting " .. c.chain) end
	for _, t in P.tubes do chordBoxes(t.chain, t.from, t.to, HALF_OUT, math.huge, nil, "the tube " .. t.chain .. " (underground)") end
	if P.hall then
		local H = T.hall
		local top = H.c.Y + S.deckTop
		local r = H.wallIn + S.wall
		table.insert(list, { cf = CF(H.c.X, (F(top) + Ctop(top, S.hallClear)) / 2, H.c.Z), size = V3(2 * r, Ctop(top, S.hallClear) - F(top), 2 * r),
			what = "THE VAULT (underground)", disk = { c = H.c, r = r } })
	end
	if P.shaft then
		local SH = T.shaft
		local r = SH.wallOut + 0.5
		table.insert(list, { cf = CF(SH.c.X, (-42 + 30) / 2, SH.c.Z), size = V3(2 * r, 72, 2 * r), what = "THE SPIRAL's shaft", disk = { c = SH.c, r = r } })
		chordBoxes(P.shaft.gate, 0, geom(P.shaft.gate).total - (byName[P.shaft.gate].trim1 or 0) - 0.2, S.road / 2 + 0.2, -2, 30, "the east gate road")
	end
	for _, m in P.mouths do
		local tee
		for _, t in T.tees do
			if t.node == m.tee then tee = t end
		end
		local g = geom(m.chain)
		-- (the street's sidewalk strip across the gate's deck: from 0.2 past the street's deck edge, 12 deep)
		local _, _, d = at(g, if g.ch.nodes[1] == m.tee then 0 else g.total)
		local toward = if g.ch.nodes[1] == m.tee then d else -d -- (from the T into the gate)
		local p0 = tee.at + toward * (tee.half + 0.2)
		local p1 = tee.at + toward * (tee.half + 12.2)
		local cf, size = uprightCF(p0, p1, 0, -2, 30, S.road + 0.4, 0)
		table.insert(list, { cf = cf, size = size, what = "the mouth on " .. m.street, mouth = { a = p0, b = p1, half = S.road / 2 + 0.2 } })
	end
	return list
end
local function inDisk(part: BasePart, d: any): boolean
	local p = part.Position
	local reach = part.Size.Magnitude / 2
	return (V3(p.X, 0, p.Z) - V3(d.c.X, 0, d.c.Z)).Magnitude < d.r + reach
end
-- sort a part: "take" (by name), "cut" (a cut kind), "move" (in a movable folder: the model or the part), "mine", "ignore"
-- (the streets' own decks the mouths touch) or "stop"
local function sortPart(part: BasePart): (string, Instance, string)
	local path = pathOf(part)
	for _, t in P.take do
		if path == t.path or string.sub(path, 1, #t.path + 1) == t.path .. "." then
			return "take", findPath(t.path) :: Instance, t.why
		end
	end
	for _, k in P.kinds.cut do
		if part.Parent and pathOf(part.Parent) == k[1] and part.Name == k[2] then return "cut", part, k[1] end
	end
	for _, rule in P.kinds.move do
		if string.sub(path, 1, #rule + 1) == rule .. "." then
			-- a rule naming a model (its path, e.g. a street's StreetLamp): that model; a rule naming a folder: the thing
			-- directly in it (a model, or the part itself)
			local cur: Instance = part
			while cur.Parent and cur.Parent ~= map and pathOf(cur) ~= rule and pathOf(cur.Parent) ~= rule do cur = cur.Parent :: Instance end
			if pathOf(cur) == rule or pathOf(cur.Parent :: Instance) == rule then
				return "move", cur, rule
			end
		end
	end
	return "stop", part, path
end
local function survey(): any
	local R = { take = {}, cut = {}, move = {}, stop = {}, seen = 0, byWhat = {} }
	local seenThing = {}
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = mineRoot()
	local k = 0
	for _, fp in footprints() do
		local hits = workspace:GetPartBoundsInBox(fp.cf, fp.size, params)
		local n = 0
		for _, part in hits do
			k += 1
			breathe(k, 200)
			if part:IsA("BasePart") and part:IsDescendantOf(map) and (not fp.disk or inDisk(part, fp.disk)) then
				local path = pathOf(part)
				-- (a mouth's box touches its street's deck and paint: those stand where they stand)
				local skip = false
				if fp.mouth then
					for _, m in P.mouths do
						if string.sub(path, 1, #("Roads.MXMain." .. m.street .. ".Deck")) == "Roads.MXMain." .. m.street .. ".Deck" then skip = true end
					end
				end
				if not skip then
					local kind, thing, why = sortPart(part)
					if not seenThing[thing] then
						seenThing[thing] = true
						n += 1
						R.seen += 1
						table.insert(R[kind], { thing = thing, why = why, where = fp.what, fp = fp })
					end
				end
			end
		end
		R.byWhat[fp.what] = n
	end
	-- the named things, standing where the layout says (or already taken)
	for _, t in P.take do
		local inst = findPath(t.path)
		if inst then
			local p = if inst:IsA("Model") then inst:GetPivot().Position elseif inst:IsA("BasePart") then inst.Position else nil
			if p and (p.X < t.box[1] or p.X > t.box[2] or p.Z < t.box[3] or p.Z > t.box[4]) then
				table.insert(R.stop, { thing = inst, why = ("%s is not where the layout says (%.0f, %.0f)"):format(t.path, p.X, p.Z), where = "take" })
			elseif not seenThing[inst] then
				seenThing[inst] = true
				table.insert(R.take, { thing = inst, why = t.why, where = "by name" })
			end
		end
	end
	return R
end

----------------------------------------------------------------------------------------------------------------------------
-- CUTTING a flat part: the pieces of it outside the footprint (an axis-aligned box less a box or a disk), as copies
----------------------------------------------------------------------------------------------------------------------------
local function axisAligned(p: BasePart): boolean
	local r = p.CFrame.RightVector
	return math.abs(r.Y) < 1e-3 and (math.abs(r.X) > 0.9999 or math.abs(r.Z) > 0.9999) and math.abs(p.CFrame.UpVector.Y) > 0.9999
end
local function worldBox(p: BasePart): (number, number, number, number)
	local r = p.CFrame.RightVector
	local sx, sz = if math.abs(r.X) > 0.5 then p.Size.X else p.Size.Z, if math.abs(r.X) > 0.5 then p.Size.Z else p.Size.X
	return p.Position.X - sx / 2, p.Position.X + sx / 2, p.Position.Z - sz / 2, p.Position.Z + sz / 2
end
-- the rects { x0, x1, z0, z1 } of a box less a footprint (fp: a box footprint as a flat rect, or a disk)
local function minusFootprint(b: { number }, fp: any): { { number } }
	if fp.disk then
		local out2 = {}
		local cx, cz, r = fp.disk.c.X, fp.disk.c.Z, fp.disk.r
		local x = b[1]
		while x < b[2] - 0.01 do
			local xb = math.min(x + 4, b[2])
			local dx = math.min(math.abs(x - cx), math.abs(xb - cx))
			if x <= cx and xb >= cx then dx = 0 end
			if dx >= r then
				table.insert(out2, { x, xb, b[3], b[4] })
			else
				local h = math.sqrt(r * r - dx * dx)
				if cz - h > b[3] + 0.5 then table.insert(out2, { x, xb, b[3], math.min(b[4], cz - h) }) end
				if cz + h < b[4] - 0.5 then table.insert(out2, { x, xb, math.max(b[3], cz + h), b[4] }) end
			end
			x = xb
		end
		-- (strips side by side with the same z range merged)
		local merged = {}
		for _, q in out2 do
			local last = merged[#merged]
			if last and math.abs(last[2] - q[1]) < 1e-6 and math.abs(last[3] - q[3]) < 1e-6 and math.abs(last[4] - q[4]) < 1e-6 then
				last[2] = q[2]
			else
				table.insert(merged, { q[1], q[2], q[3], q[4] })
			end
		end
		return merged
	end
	-- the footprint's flat rect (its box's axis-aligned bounds: the pilot's cuttings and mouths lie along x)
	local cf, size = fp.cf, fp.size
	local hx = math.abs(cf.RightVector.X) * size.X / 2 + math.abs(cf.LookVector.X) * size.Z / 2
	local hz = math.abs(cf.RightVector.Z) * size.X / 2 + math.abs(cf.LookVector.Z) * size.Z / 2
	local f = { cf.X - hx, cf.X + hx, cf.Z - hz, cf.Z + hz }
	if f[2] <= b[1] or f[1] >= b[2] or f[4] <= b[3] or f[3] >= b[4] then return { b } end
	local list = {}
	if f[3] > b[3] + 0.5 then table.insert(list, { b[1], b[2], b[3], f[3] }) end
	if f[4] < b[4] - 0.5 then table.insert(list, { b[1], b[2], f[4], b[4] }) end
	local z0, z1 = math.max(b[3], f[3]), math.min(b[4], f[4])
	if f[1] > b[1] + 0.5 then table.insert(list, { b[1], f[1], z0, z1 }) end
	if f[2] < b[2] - 0.5 then table.insert(list, { f[2], b[2], z0, z1 }) end
	return list
end

----------------------------------------------------------------------------------------------------------------------------
-- "dry"
----------------------------------------------------------------------------------------------------------------------------
local function countSpecs(): (number, number, number, any)
	local parts, lights, guis, by = 0, 0, 0, {}
	for _, s in buildSpecs() do
		parts += 1
		by[s.group] = (by[s.group] or 0) + 1
		if s.light then lights += 1 end
		if s.band or s.text then guis += 1 end
	end
	return parts, lights, guis, by
end
-- the road layer's pieces for the piece's chains (a deck piece a chord: one box where the two sections are square to it,
-- else two triangles = four wedges)
local function roadPieces(): number
	local n = 0
	for _, name in P.chains do
		local g = geom(name)
		for i = 2, #g.pts do
			local d0 = if i > 2 then g.dirs[i - 2] else g.dirs[i - 1]
			local d1 = g.dirs[i - 1]
			local d2 = if i < #g.pts then g.dirs[i] else g.dirs[i - 1]
			n += if d0:Dot(d1) > 0.99999 and d2:Dot(d1) > 0.99999 then 1 else 4
		end
	end
	return n
end
local function densityAt(points: { any }): { any }
	local CELL = 64
	local bins = {}
	local k = 0
	local function addAt(p: Vector3, light: boolean)
		local gx, gz = math.floor(p.X / CELL), math.floor(p.Z / CELL)
		local key = (gx + 1000) * 4000 + (gz + 1000)
		local e = bins[key]
		if not e then
			e = { 0, 0, gx, gz }
			bins[key] = e
		end
		if light then e[2] += 1 else e[1] += 1 end
	end
	for _, d in workspace:GetDescendants() do
		k += 1
		breathe(k, 20000)
		if d:IsA("BasePart") then
			if d ~= workspace.Terrain then addAt(d.Position, false) end
		elseif d:IsA("Light") then
			local h = d.Parent
			local pos = if h and h:IsA("BasePart") then h.Position elseif h and h:IsA("Attachment") then h.WorldPosition else nil
			if pos then addAt(pos, true) end
		end
	end
	local res = {}
	for _, pt in points do
		local np, nl = 0, 0
		for _, e in bins do
			local cx, cz = (e[3] + 0.5) * CELL, (e[4] + 0.5) * CELL
			if (cx - pt[2].X) ^ 2 + (cz - pt[2].Z) ^ 2 <= 1024 * 1024 then
				np += e[1]
				nl += e[2]
			end
		end
		table.insert(res, { label = pt[1], parts = np, lights = nl })
	end
	return res
end
local function partsIn(inst: Instance?): number
	if not inst then return 0 end
	local n = if inst:IsA("BasePart") then 1 else 0
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then n += 1 end
	end
	return n
end
-- the ground over the covered columns as it stands: the cell over each column's cleared top full?
local function coverNow(): (number, number, number, any)
	local T0 = workspace.Terrain
	local x0, x1, z0, z1 = pieceBox()
	local cols, thin, least = 0, 0, math.huge
	local where = nil
	for tx = x0, x1 - 1, 256 do
		for tz = z0, z1 - 1, 256 do
			local ax1, az1 = math.min(tx + 256, x1), math.min(tz + 256, z1)
			local region = Region3.new(V3(tx, Y_LO, tz), V3(ax1, Y_SKY + 8, az1))
			local v = T0:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy" })
			local nx, nz = (ax1 - tx) / 4, (az1 - tz) / 4
			for i = 1, nx do
				for kk = 1, nz do
					local x, z = tx + 4 * i - 2, tz + 4 * kk - 2
					for _, c in claimsAt(x, z) do
						if c[2] < Y_SKY then
							cols += 1
							local j = (c[2] - Y_LO) / 4 + 1
							local occ = if v.SolidMaterial[i][j][kk] ~= MAT.Air then v.SolidOccupancy[i][j][kk] else 0
							-- the ground's surface over it: the top solid cell's bottom + (occupancy + 0.5) x 4
							local surf = c[2]
							for jj = (Y_SKY + 8 - Y_LO) / 4, j, -1 do
								if v.SolidMaterial[i][jj][kk] ~= MAT.Air and v.SolidOccupancy[i][jj][kk] > 0.01 then
									surf = Y_LO + 4 * (jj - 1) + (v.SolidOccupancy[i][jj][kk] + 0.5) * 4
									break
								end
							end
							if occ < 0.99 then
								thin += 1
								where = where or V3(x, c[2], z)
							end
							least = math.min(least, surf - c[2])
						end
					end
				end
			end
			task.wait()
		end
	end
	return cols, thin, least, where
end

if mode == "dry" then
	local R = survey()
	local parts, lights, guis, by = countSpecs()
	local road = roadPieces()
	local takeParts = 0
	for _, t in R.take do takeParts += partsIn(t.thing) end
	local moveParts = 0
	for _, t in R.move do moveParts += partsIn(t.thing) end
	if #R.stop > 0 then say("STOP: %s things stand in the footprints that no rule takes (nothing written; \"clear\" refuses):", n0(#R.stop)) end
	for i, s in R.stop do
		if i <= 40 then
			local p = if s.thing:IsA("BasePart") then s.thing.Position elseif s.thing:IsA("Model") then s.thing:GetPivot().Position else V3()
			say("  STOP %s at (%s, %s, %s) in %s%s", s.thing:GetFullName(), n0(p.X), n0(p.Y), n0(p.Z), s.where, if s.why and s.where == "take" then ": " .. s.why else "")
		end
	end
	say("DRY RUN (%s, contract T1b): nothing written", P.label)
	for what, n in R.byWhat do say("  footprint %s: %s things", what, n0(n)) end
	say("to take by name: %s (%s parts)", n0(#R.take), n0(takeParts))
	for _, t in R.take do say("  TAKE %s: %s", t.thing:GetFullName(), t.why) end
	say("to move (a movable kind where it stands): %s (%s parts)", n0(#R.move), n0(moveParts))
	for i, t in R.move do
		if i <= 30 then say("  MOVE %s (%s)", t.thing:GetFullName(), t.where) end
	end
	say("to cut (the part outside the footprint laid again): %s", n0(#R.cut))
	for i, t in R.cut do
		if i <= 30 then
			local p = t.thing :: BasePart
			say("  CUT %s at (%s, %s) %s x %s, axis-aligned %s (%s)", p:GetFullName(), n0(p.Position.X), n0(p.Position.Z), n0(p.Size.X), n0(p.Size.Z), tostring(axisAligned(p)), t.where)
		end
	end
	local cols, thin, least, where = coverNow()
	say("the ground over the covered columns as it stands: %s columns, the cell over the cleared top not full: %s%s; the least ground over the cleared top %s",
		n0(cols), n0(thin), if where then (" (first at %s, %s, %s)"):format(n0(where.X), n0(where.Y), n0(where.Z)) else "", n2(least))
	say("THE BUILDER'S OWN COUNT: %s parts (%s), %s lights, %s SurfaceGuis; the road layer will lay about %s deck pieces (and paint) on %s chains",
		n0(parts), (function()
			local t = {}
			for k, v in by do table.insert(t, k .. " " .. v) end
			table.sort(t)
			return table.concat(t, ", ")
		end)(), n0(lights), n0(guis), n0(road), n0(#P.chains))
	local pts = { { "Starburst's densest (412, -5248)", V3(412, 0, -5248) } }
	for _, s in P.spots do table.insert(pts, s) end
	for _, r in densityAt(pts) do
		say("within 1,024 of %s now: %s parts, %s lights (after: about %s parts, %s lights: + the pilot's, less what it takes)", r.label, n0(r.parts), n0(r.lights),
			n0(r.parts + parts + road - takeParts), n0(r.lights + lights))
	end
	local laid = 0
	for _, name in P.chains do
		local root = if T.UNDER[name] then UNDER_ROOT else "MXMain"
		if map.Roads:FindFirstChild(root) and map.Roads[root]:FindFirstChild(name) then laid += 1 end
	end
	say("the piece's chains laid already: %s of %s; Map.MXLand.%s stands: %s", n0(laid), n0(#P.chains), LAND, tostring(map:FindFirstChild("MXLand") ~= nil and map.MXLand:FindFirstChild(LAND) ~= nil))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "clear"
----------------------------------------------------------------------------------------------------------------------------
if mode == "clear" then
	local R = survey()
	if #R.stop > 0 then
		return ("STOP: %d things stand in the footprints that no rule takes: run \"dry\" (nothing moved)"):format(#R.stop)
	end
	C.waypoint("Before T1b clear (" .. PIECE .. ")")
	local k = 0
	for _, list in { R.take, R.move } do
		for _, t in list do
			if t.thing.Parent and not t.thing:IsDescendantOf(SS) then
				C.takeOut(t.thing, REC)
				k += 1
				breathe(k, 25)
			end
		end
	end
	local cut, pieces = 0, 0
	for _, t in R.cut do
		local p = t.thing :: BasePart
		if p.Parent and not p:IsDescendantOf(SS) then
			if not axisAligned(p) then
				C.takeOut(p, REC)
				k += 1
			else
				local parent = p.Parent
				local b = { worldBox(p) }
				local rects = minusFootprint(b, t.fp)
				for _, q in rects do
					if q[2] - q[1] > 0.5 and q[4] - q[3] > 0.5 then
						local c = p:Clone()
						local alongX = math.abs(p.CFrame.RightVector.X) > 0.5
						c.Size = if alongX then V3(q[2] - q[1], p.Size.Y, q[4] - q[3]) else V3(q[4] - q[3], p.Size.Y, q[2] - q[1])
						c.CFrame = p.CFrame.Rotation + V3((q[1] + q[2]) / 2, p.Position.Y, (q[3] + q[4]) / 2)
						c:SetAttribute("T1CutOf", p:GetFullName())
						CS:AddTag(c, "T1Cut")
						c.Parent = parent
						pieces += 1
					end
				end
				C.takeOut(p, REC)
				cut += 1
			end
			breathe(cut, 25)
		end
	end
	C.waypoint("T1b clear (" .. PIECE .. ")")
	say("moved to ServerStorage.MXRemoved.%s: %s things (by name %s, movable kinds %s); cut %s parts into %s pieces laid again (tag T1Cut)",
		REC, n0(k), n0(#R.take), n0(#R.move), n0(cut), n0(pieces))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "terrain": the carve
----------------------------------------------------------------------------------------------------------------------------
if mode == "terrain" then
	local T0 = workspace.Terrain
	local rec = C.removed(REC)
	local x0, x1, z0, z1 = pieceBox()
	local tiles, cleared, cols, kept = 0, 0, 0, 0
	local order = 0
	for _, r in rec:GetChildren() do
		if r:IsA("TerrainRegion") then order = math.max(order, r:GetAttribute("Order") or 0) end
	end
	local already = order > 0
	for tx = x0, x1 - 1, 256 do
		for tz = z0, z1 - 1, 256 do
			local ax1, az1 = math.min(tx + 256, x1), math.min(tz + 256, z1)
			if not already then
				order += 1
				local copy = T0:CopyRegion(Region3int16.new(Vector3int16.new(tx // 4, Y_LO // 4, tz // 4), Vector3int16.new(ax1 // 4 - 1, (Y_SKY + 8) // 4 - 1, az1 // 4 - 1)))
				copy.Name = ("Ground_%02d"):format(order)
				copy:SetAttribute("Corner", V3(tx // 4, Y_LO // 4, tz // 4))
				copy:SetAttribute("Order", order)
				copy.Parent = rec
				kept += 1
			end
			local region = Region3.new(V3(tx, Y_LO, tz), V3(ax1, Y_SKY, az1))
			local v = T0:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
			local mats, occs, liq = v.SolidMaterial, v.SolidOccupancy, v.LiquidOccupancy
			local nx, nz = (ax1 - tx) / 4, (az1 - tz) / 4
			local ny = (Y_SKY - Y_LO) / 4
			local any = false
			for i = 1, nx do
				for kk = 1, nz do
					local list = claimsAt(tx + 4 * i - 2, tz + 4 * kk - 2)
					if #list > 0 then
						cols += 1
						for _, c in list do
							for j = 1, ny do
								local b = Y_LO + 4 * (j - 1)
								if b >= c[1] and b + 4 <= c[2] then
									if mats[i][j][kk] ~= MAT.Air or occs[i][j][kk] > 0 or liq[i][j][kk] > 0 then cleared += 1 end
									mats[i][j][kk] = MAT.Air
									occs[i][j][kk] = 0
									liq[i][j][kk] = 0
									any = true
								end
							end
						end
					end
				end
			end
			if any then
				T0:WriteVoxelChannels(region, 4, { SolidMaterial = mats, SolidOccupancy = occs, LiquidOccupancy = liq })
				tiles += 1
			end
			task.wait()
		end
	end
	say("the carve: %s columns claimed, %s cells cleared (that held ground or water), %s tiles written; the ground before kept as %s TerrainRegions in MXRemoved.%s%s",
		n0(cols), n0(cleared), n0(tiles), n0(order), REC, if already then " (kept by an earlier run: left as they are)" else "")
	say("next: wait a few seconds before anything measures it (rays and queries do not see voxels written in the same step)")
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "roads": 40_roads.lua one chain at a time (its own background job, waited for)
----------------------------------------------------------------------------------------------------------------------------
if mode == "roads" then
	local fails = {}
	for _, name in P.chains do
		C.run("40_roads.lua", "apply", name)
		local st = _G.MX_Roads
		local t0 = os.clock()
		while st and not st.finished and os.clock() - t0 < 300 do task.wait(0.2) end
		if not st or not st.finished or st.err then table.insert(fails, name .. ": " .. tostring(st and st.err or "not finished")) end
	end
	say("laid: %s chains (40_roads.lua \"apply\" each; the underground ones into Map.Roads.%s); failed: %s", n0(#P.chains), UNDER_ROOT,
		if #fails == 0 then "none" else table.concat(fails, "; "))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "apply"
----------------------------------------------------------------------------------------------------------------------------
local function landFolder(make: boolean): Folder?
	local land = map:FindFirstChild("MXLand")
	if not land and make then land = L.folder(map, "MXLand") end
	if not land then return nil end
	local f = land:FindFirstChild(LAND)
	if not f and make then
		f = Instance.new("Folder")
		f.Name = LAND
		f:SetAttribute("RideDoors", true) -- (WallFaces.climbable: no wall of the tunnels is ever climbed)
		f:SetAttribute("MX", true)
		f:SetAttribute("T1b", PIECE)
		f.Parent = land
	end
	return f :: Folder?
end
local function litGui(part: BasePart, face: Enum.NormalId, color: Color3)
	local g = Instance.new("SurfaceGui")
	g.Name = "Lit"
	g.Face = face
	g.LightInfluence = 0
	g.Brightness = L.LIT_BRIGHTNESS or 1.15
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 4
	g.MaxDistance = 1200
	local fr = Instance.new("Frame")
	fr.BorderSizePixel = 0
	fr.Size = UDim2.fromScale(1, 1)
	fr.BackgroundColor3 = color
	fr.Parent = g
	g.Parent = part
end
local function textGui(part: BasePart, face: Enum.NormalId, text: string, color: Color3)
	local g = Instance.new("SurfaceGui")
	g.Name = "Name"
	g.Face = face
	g.LightInfluence = 0
	g.Brightness = L.LIT_BRIGHTNESS or 1.15
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 12
	g.MaxDistance = 1200
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.Text = text
	t.TextScaled = true
	t.TextColor3 = color
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.5)
	t.Size = UDim2.fromScale(0.7, 0.42)
	t.Parent = g
	g.Parent = part
end
-- the RoadNetwork block in or out (79's own: before the lookup tables; again = replaced)
local function roadBlock(put: boolean): string
	local module = game.ReplicatedStorage.Shared.RoadNetwork
	local src = string.gsub(module.Source, "\r", "")
	local before = #src
	local b0 = string.find(src, T.BLOCK_BEGIN, 1, true)
	if b0 then
		local _, e1 = string.find(src, T.BLOCK_END, b0, true)
		assert(e1, "RoadNetwork: the TUNNELS block is not closed")
		src = string.sub(src, 1, b0 - 1) .. string.sub(src, e1 + 1)
	end
	if put then
		local a = string.find(src, T.BLOCK_ANCHOR, 1, true)
		assert(a, "RoadNetwork: the lookup tables' line was not found")
		src = string.sub(src, 1, a - 1) .. T.underBlock() .. string.sub(src, a)
	end
	local fn, err = loadstring(src, "=RoadNetwork")
	assert(fn, "the new RoadNetwork does not compile: " .. tostring(err))
	local ok, why = pcall(fn)
	assert(ok, "the new RoadNetwork does not run: " .. tostring(why))
	game:GetService("ScriptEditorService"):UpdateSourceAsync(module, function() return src end)
	return ("RoadNetwork %d -> %d bytes (the TUNNELS block %s)"):format(before, #src, if put then "in" else "out")
end
-- the street lamps whose light would reach a roof (a Light under Map.Roads within reach of a covered column)
local function lampsOver(): { Light }
	local list = {}
	local x0, x1, z0, z1 = pieceBox()
	local under = map.Roads:FindFirstChild(UNDER_ROOT) or workspace.Terrain
	for k, d in map.Roads:GetDescendants() do
		breathe(k, 5000)
		if d:IsA("Light") and not d:IsDescendantOf(under) then
			local h = d.Parent
			if h and h:IsA("BasePart") then
				local p = h.Position
				if p.X > x0 and p.X < x1 and p.Z > z0 and p.Z < z1 and (d :: any).Range > P.lampRange then
					-- reach: a covered column within its range's footprint (the lamp's height over the roof)
					local hit = false
					for dx = -24, 24, 8 do
						for dz = -24, 24, 8 do
							for _, c in claimsAt(4 * math.floor((p.X + dx) / 4) + 2, 4 * math.floor((p.Z + dz) / 4) + 2) do
								if c[2] < Y_SKY and p.Y - c[2] < (d :: any).Range then hit = true end
							end
						end
					end
					if hit then table.insert(list, d) end
				end
			end
		end
	end
	return list
end

if mode == "apply" then
	C.waypoint("Before T1b apply (" .. PIECE .. ")")
	local old = landFolder(false)
	if old then old:Destroy() end
	local root = landFolder(true) :: Folder
	local groups = {}
	local made, lights, guis = 0, 0, 0
	for i, s in buildSpecs() do
		local gf = groups[s.group]
		if not gf then
			gf = Instance.new("Folder")
			gf.Name = s.group
			gf.Parent = root
			groups[s.group] = gf
		end
		local props = table.clone(LOOK[s.look])
		if s.band then props.Color = s.band.color end
		props.Name = s.name
		props.Size = s.size
		props.CFrame = s.cf
		props.Parent = gf
		if s.shape == "Cylinder" then props.Shape = Enum.PartType.Cylinder end
		if props.CastShadow == nil then props.CastShadow = math.min(s.size.X, s.size.Y, s.size.Z) >= 2 and math.max(s.size.X, s.size.Y, s.size.Z) >= 8 end
		local p = L.part(props)
		made += 1
		if s.band then
			litGui(p, s.band.face, s.band.color)
			guis += 1
		end
		if s.text then
			textGui(p, s.text.face, s.text.text, s.text.color)
			guis += 1
		end
		if s.light then
			local l = Instance.new("SurfaceLight")
			l.Face = Enum.NormalId.Bottom
			l.Range = s.light.range
			l.Brightness = s.light.brightness
			l.Angle = s.light.angle
			l.Color = rgb(s.light.color)
			l.Shadows = false
			l.Parent = p
			lights += 1
		end
		breathe(i, 50)
	end
	-- the lamps over the roofs
	local cut = 0
	for _, l in lampsOver() do
		if l:GetAttribute("T1RangeWas") == nil then l:SetAttribute("T1RangeWas", (l :: any).Range) end
		(l :: any).Range = P.lampRange
		CS:AddTag(l, "T1Lamp")
		cut += 1
	end
	local rn = roadBlock(true)
	C.waypoint("T1b apply (" .. PIECE .. ")")
	local p0, l0, g0 = C.count(root)
	say("Map.MXLand.%s: %s parts (%s made), %s lights, %s SurfaceGuis (RideDoors on: never climbed); %s street lamps' Range set to %s (T1RangeWas); %s",
		LAND, n0(p0), n0(made), n0(l0), n0(g0), n0(cut), n0(P.lampRange), rn)
	say("next: 75_map.lua for main, then the east's; 80_ridewalls.lua (no MORE row for the tunnels: never ride walls); breakables; 73_road_fixes; then this \"check\"")
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "check"
----------------------------------------------------------------------------------------------------------------------------
if mode == "check" then
	local look = 0
	local function flag(fmt: string, ...)
		look += 1
		say("LOOK: " .. fmt, ...)
	end
	-- 1. the chains
	local laid, deckParts = 0, 0
	for _, name in P.chains do
		local rootName = if T.UNDER[name] then UNDER_ROOT else "MXMain"
		local f = map.Roads:FindFirstChild(rootName) and map.Roads[rootName]:FindFirstChild(name)
		if f then
			laid += 1
			deckParts += partsIn(f)
		else
			flag("chain %s not laid (Map.Roads.%s)", name, rootName)
		end
	end
	say("chains laid: %s of %s (%s parts)", n0(laid), n0(#P.chains), n0(deckParts))
	-- 2. the shell
	local root = landFolder(false)
	local want = #buildSpecs()
	local have = partsIn(root)
	say("the shell: %s parts of %s; RideDoors %s", n0(have), n0(want), tostring(root and root:GetAttribute("RideDoors")))
	if have ~= want then flag("the shell has %s parts, the specs %s", n0(have), n0(want)) end
	-- 3. the voxels of every claimed column
	local T0 = workspace.Terrain
	local x0, x1, z0, z1 = pieceBox()
	local cols, solid, water, thin = 0, 0, 0, 0
	for tx = x0, x1 - 1, 256 do
		for tz = z0, z1 - 1, 256 do
			local ax1, az1 = math.min(tx + 256, x1), math.min(tz + 256, z1)
			local v = T0:ReadVoxelChannels(Region3.new(V3(tx, Y_LO, tz), V3(ax1, Y_SKY + 8, az1)), 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
			for i = 1, (ax1 - tx) / 4 do
				for kk = 1, (az1 - tz) / 4 do
					local x, z = tx + 4 * i - 2, tz + 4 * kk - 2
					local list = claimsAt(x, z)
					if #list > 0 then cols += 1 end
					for _, c in list do
						for j = (c[1] - Y_LO) / 4 + 1, (c[2] - Y_LO) / 4 do
							if v.SolidMaterial[i][j][kk] ~= MAT.Air and v.SolidOccupancy[i][j][kk] > 0.01 then
								solid += 1
								if solid <= 5 then flag("ground in a cleared cell at (%s, %s, %s)", n0(x), n0(Y_LO + 4 * (j - 1)), n0(z)) end
							end
							if v.LiquidOccupancy[i][j][kk] > 0.01 then water += 1 end
						end
						if c[2] < Y_SKY then
							local j = (c[2] - Y_LO) / 4 + 1
							if v.SolidMaterial[i][j][kk] == MAT.Air or v.SolidOccupancy[i][j][kk] < 0.99 then
								thin += 1
								if thin <= 5 then flag("the cell over the cleared top at (%s, %s, %s) is not full", n0(x), n0(c[2]), n0(z)) end
							end
						end
					end
				end
			end
			task.wait()
		end
	end
	say("voxels read back: %s columns; ground in a cleared cell %s, water %s; the cell over a covered column not full %s", n0(cols), n0(solid), n0(water), n0(thin))
	-- 4. rays from inside: every one meets the shell or a deck within 30 (no terrain, no open sky)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex = {}
	for _, n in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx" } do
		if workspace:FindFirstChild(n) then table.insert(ex, workspace[n]) end
	end
	rp.FilterDescendantsInstances = ex
	local rays, open, terr, other = 0, 0, 0, 0
	local mine = mineRoot()
	local function ours(inst: Instance): boolean
		for _, r in mine do
			if inst:IsDescendantOf(r) then return true end
		end
		return false
	end
	local function probe(from: Vector3, dir: Vector3, what: string)
		rays += 1
		local hit = workspace:Raycast(from, dir, rp)
		if not hit then
			open += 1
			if open <= 5 then flag("a ray from %s (%s, %s, %s) toward (%s, %s, %s) meets nothing", what, n0(from.X), n0(from.Y), n0(from.Z), n2(dir.X), n2(dir.Y), n2(dir.Z)) end
		elseif hit.Instance == T0 then
			terr += 1
			if terr <= 5 then flag("a ray from %s meets the ground at (%s, %s, %s)", what, n0(hit.Position.X), n0(hit.Position.Y), n0(hit.Position.Z)) end
		elseif not ours(hit.Instance) then
			other += 1
			if other <= 5 then flag("a ray from %s meets %s", what, hit.Instance:GetFullName()) end
		end
	end
	for _, t in P.tubes do
		local g = geom(t.chain)
		for s = t.from + 4, t.to - 4, 16 do
			local p, y, d = at(g, s)
			local r = rightOf(d)
			local c = V3(p.X, y + S.deckTop + S.clear / 2, p.Z)
			for _, v in { UP, -UP, r, -r, (UP + r).Unit, (UP - r).Unit, (-UP + r).Unit, (-UP - r).Unit } do probe(c, v * 30, t.chain) end
		end
	end
	if P.hall then
		local H = T.hall
		local cy = H.c.Y + S.deckTop + S.hallClear / 2
		for k = 0, 15 do
			local a = math.rad(22.5 * k + 11.25)
			local rad = V3(math.cos(a), 0, math.sin(a))
			local c = V3(H.c.X, cy, H.c.Z) + rad * H.ringR
			for _, v in { UP, -UP, rad, (rad + UP).Unit } do probe(c, v * 45, "THE VAULT") end
		end
	end
	say("rays from inside the tubes and the hall: %s; meeting nothing %s, the ground %s, something not the shell's or a deck %s", n0(rays), n0(open), n0(terr), n0(other))
	-- 5. nothing of the shell in a lane: car boxes along every chain's two lanes
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = if root then { root } else {}
	local boxes, blocked = 0, 0
	for _, name in P.chains do
		local g = geom(name)
		local s0 = (byName[name].trim0 or 0) + 4
		local s1 = g.total - (byName[name].trim1 or 0) - 4
		for s = s0, s1, 8 do
			local p, y, d = at(g, s)
			local r = rightOf(d)
			for _, side in { -1, 1 } do
				local c = V3(p.X, y + S.deckTop + 2.8, p.Z) + r * side * 8
				boxes += 1
				if #workspace:GetPartBoundsInBox(CFrame.fromMatrix(c, r, UP, -d), V3(7, 4, 12), op) > 0 then
					blocked += 1
					if blocked <= 5 then flag("a car box on %s at (%s, %s, %s) meets the shell", name, n0(c.X), n0(c.Y), n0(c.Z)) end
				end
			end
		end
	end
	say("car boxes along the lanes: %s, meeting the shell: %s", n0(boxes), n0(blocked))
	-- 6. the joints between the piece's chains (and at the T's): the deck's top each side, rays down
	local dp = RaycastParams.new()
	dp.FilterType = Enum.RaycastFilterType.Include
	dp.FilterDescendantsInstances = { map.Roads }
	local worstStep, worstAt = 0, ""
	local joints = {}
	for _, name in P.chains do
		local g = geom(name)
		for _, e in { 1, #g.pts } do
			local p = g.pts[e]
			table.insert(joints, { p = p, d = if e == 1 then g.dirs[1] else g.dirs[#g.dirs], name = name })
		end
	end
	for _, j in joints do
		local tops = {}
		for _, dd in { -0.3, 0.3 } do
			local q = j.p + j.d * dd
			local hit = workspace:Raycast(V3(q.X, j.p.Y + 6, q.Z), V3(0, -9, 0), dp)
			if hit then table.insert(tops, hit.Position.Y) end
		end
		if #tops == 2 then
			local st = math.abs(tops[1] - tops[2]) - 0.08 * 0.6
			if st > worstStep then worstStep, worstAt = st, ("%s's end at (%s, %s, %s)"):format(j.name, n0(j.p.X), n2(j.p.Y), n0(j.p.Z)) end
		end
	end
	say("the decks' joints: the worst step over the grade between two rays 0.6 apart: %s %s (rule: 0.05; a tuck under a crossing deck is 0.05)", n2(math.max(worstStep, 0)), worstAt)
	if worstStep > 0.05 + 1e-3 then flag("a step of %s at %s", n2(worstStep), worstAt) end
	-- 7. the lamps, the block
	local lamps = CS:GetTagged("T1Lamp")
	say("street lamps cut to Range %s: %s", n0(P.lampRange), n0(#lamps))
	local src = game.ReplicatedStorage.Shared.RoadNetwork.Source
	local inBlock = string.find(src, T.BLOCK_BEGIN, 1, true) ~= nil
	say("RoadNetwork's TUNNELS block in: %s", tostring(inBlock))
	if not inBlock then flag("the TUNNELS block is not in RoadNetwork") end
	-- 8. parts and lights within 1,024
	local pts = { { "Starburst's densest (412, -5248)", V3(412, 0, -5248) } }
	for _, s in P.spots do table.insert(pts, s) end
	for x = -400, 1400, 300 do table.insert(pts, { ("(%s, -5720)"):format(n0(x)), V3(x, 0, -5720) }) end
	local res = densityAt(pts)
	local mp, ml = res[1], res[1]
	for _, r in res do
		if r.parts > mp.parts then mp = r end
		if r.lights > ml.lights then ml = r end
		say("  within 1,024 of %s: %s parts, %s lights", r.label, n0(r.parts), n0(r.lights))
	end
	say("the most within 1,024: %s parts at %s, %s lights at %s (Downtown's: 13,146 and 171)", n0(mp.parts), mp.label, n0(ml.lights), ml.label)
	if mp.parts > 13146 then flag("parts over Downtown's within 1,024 of %s", mp.label) end
	if ml.lights > 171 then flag("lights over Downtown's within 1,024 of %s", ml.label) end
	say("RESULT: %s things to look at", n0(look))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "undo"
----------------------------------------------------------------------------------------------------------------------------
C.waypoint("Before T1b undo (" .. PIECE .. ")")
local gone = 0
local f = landFolder(false)
if f then
	f:Destroy()
	gone += 1
end
local roadsGone = 0
for _, name in P.chains do
	local rootName = if T.UNDER[name] then UNDER_ROOT else "MXMain"
	local rf = map.Roads:FindFirstChild(rootName) and map.Roads[rootName]:FindFirstChild(name)
	if rf then
		rf:Destroy()
		roadsGone += 1
	end
end
local ur = map.Roads:FindFirstChild(UNDER_ROOT)
if ur and #ur:GetChildren() == 0 then ur:Destroy() end
local pieces = 0
for _, c in CS:GetTagged("T1Cut") do
	c:Destroy()
	pieces += 1
end
local back, k = 0, 0
local rec = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(REC)
local regions = {}
for _, inst in (if rec then rec:GetChildren() else {}) do
	if inst:IsA("TerrainRegion") then
		table.insert(regions, inst)
	elseif inst:GetAttribute("MXParent") then
		C.putBack(inst)
		back += 1
		k += 1
		breathe(k, 25)
	end
end
table.sort(regions, function(a, b) return (a:GetAttribute("Order") or 0) > (b:GetAttribute("Order") or 0) end)
for _, r in regions do
	local c = r:GetAttribute("Corner")
	workspace.Terrain:PasteRegion(r, Vector3int16.new(c.X, c.Y, c.Z), true)
	r:Destroy()
	task.wait()
end
local lamps = 0
for _, l in CS:GetTagged("T1Lamp") do
	local was = l:GetAttribute("T1RangeWas")
	if was then (l :: any).Range = was end
	l:SetAttribute("T1RangeWas", nil)
	CS:RemoveTag(l, "T1Lamp")
	lamps += 1
end
local rn = roadBlock(false)
C.waypoint("T1b undo (" .. PIECE .. ")")
say("undone: %s shell folder gone, %s road folders gone, %s cut pieces gone, %s things put back where they stood, %s ground regions pasted back (last first), %s lamps' Range back; %s",
	n0(gone), n0(roadsGone), n0(pieces), n0(back), n0(#regions), n0(lamps), rn)
say("next (reports/T1.md, undo): pre/T1b/layouts/main.lua back over layouts/main.lua; 60_world \"net\" / \"slip\" for main, the rural's \"net\"; the pole sync; 45_signals for main; 75_map for main, then the east's; the traffic gate")
return table.concat(out, "\n")
