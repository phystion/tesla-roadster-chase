-- map-expansion/62_roadstunts.lua: NEW STUNT PIECES OF THE NEW LAND'S OWN, BUILT INTO ITS HIGHWAYS (contracts/
-- N_road_stunts_unique.md; the user, 2026-11-21, of the bays that 61_stuntbays.lua filled with the game's existing
-- pieces: "add things like side walls to drive off too, be more unqieu then just adding what we already have").
-- Every piece here is made from parts by code (no asset id, no copy of Map.StuntPark / Map.CityStunts) and is part of a
-- ground-level highway the way a stunt bay is: the barrier of one side (or both) is opened along it and kept for
-- "undo", and the piece begins at the deck's own edge.
--   longwall  a quarter pipe (R 20) that becomes a wall 30 high along the right edge; both ends rise and fall as one
--             slanted edge (a flat triangle per band: no square band end faces the traffic); behind and under its
--             shell stand plain blocks (its backing), so no car gets in under it
--   wave      the same pipe under a wall whose top edge is a row of three peaks 36 high
--   kickwall  a wall whose upper part bends 12 degrees toward the road at its end: a car riding high is thrown back
--             over its own lanes; its middle bands end before the lip, its lowest three run on under it
--   halftube  two facing walls at one spot, one for each direction of travel
--   ribbon    THE CORKSCREW: a strip 41 wide that leaves the right edge, climbs a half tube (R 18), crosses over all
--             six lanes 36 up and comes down to the left edge, 20 degrees to the road; the car is held on it by the
--             game's loop guide; the same strip taken from the other end serves the other direction
--   gapjump   a bay with a curved kicker (5 / 11 / 18 degrees), a gap, a solid table to land on, three lit hexagon
--             rings (tag StuntRing) on the arc of a car at 150
--   glide     nobody asked for it: a bay with a row of ground boosts, a low kicker and a 220-stud corridor of low
--             gravity (the race tracks' float zone, tag RaceFloat) with three rings, then a long flat landing
-- and the BOOST RUN: three ground boosts of their own look (one long arrow each, tag RaceBoost on the plate) in a row,
-- leading into the ribbon (on the deck, turned 20 degrees toward its mouth) and into the glide's kicker.
-- WHAT THE CAR'S CODE NEEDS (read in src/Shared/AChassis/Arcade.lua, WallRide.lua, WallFaces.lua, Ledge.lua, Server/
-- Services/StuntService.lua, RingService.lua, Lib/AnyWall.lua, Client/Controllers/RaceFeatureController.lua):
--   tag Stick on every ride panel (the tyre probes turn gravity onto its normal; WallFaces / Ledge / the police leave
--     anything tagged Stick or Ramp alone, so no invisible helper is ever laid on these pieces);
--   attribute StickGuide = "wall" on panels steeper than 60 degrees (no steering: the heading eases along the panel's
--     LookVector, 10 degrees below level); the kick wall's upper panels carry GuideAxis tilted 10 degrees up, so a
--     car going its way holds its height to the lip; the ribbon's panels carry StickGuide = true + GuideAxis (the
--     loop guide: the heading turns onto the strip's line within 25 degrees and the car slides to the panel's middle);
--   tag Ramp on kickers and the table; StuntGate zones (attributes Stunt, Order, Reward, Window, Feature, Cooldown) and
--     StuntRing models (attribute Radius, pivot = centre, LookVector through) are found by their tags wherever they
--     stand, so they live in the piece's own model; RaceBoost on a pad's plate, RaceFloat (attribute Lift) on the zone;
--   NightLight on each lit strip (attributes Night* / Day*) and on its PointLight, as city2/common.lua's lamp;
--   every piece is ONE Model (Lib/AnyWall counts a wall ride once per Model) and no name holds "Loop" (AnyWall skips those).
--   C.run("62_roadstunts.lua", mode)   "dry" (the plan, nothing written) | "apply" (undo, build, then the checks) |
--   "undo" | "check" (the checks on what stands). Region: _G.MX_REGION. Owns Map.MXLand.RoadStunts<tag> and
--   ServerStorage.MXRemoved.RoadStunts<tag>. Run it AFTER 61_stuntbays.lua and undo it BEFORE any run of 61 (a barrier
--   piece both trimmed would come back twice). _G.MX_ROADSTUNTS = { kind = count } overrides how many of each.
-- (2026-11-22, contract S: contracts/S_roadstunts_more_room.md; a dry run that day found no room in the south, the west and
-- the east, and none for the half tube, the glide and a second gap jump on the mainland) WHERE A PIECE MAY STAND NOW:
--   * a junction closes only the side of the highway it is on: a ONE-SIDED piece (long wall, wave, kick wall, gap jump,
--     glide) may stand across the road from one when its own barrier runs unbroken over its opening + MARGIN at each end,
--     no part of another road lies on its own side within 400 (slip lanes, noses, a joining deck: what stands, read at
--     run time) and its opening keeps ACROSS (150) along the road from that junction's mouth and from every slip lane's
--     nose over there. The half tube and the corkscrew keep the full rule on both sides;
--   * the cities' ring roads (a closed highway, or one with a district: CRing, WRing, ERing) carry one-sided pieces on
--     their OUTER side only (away from the city's middle); straight stretches only, raised decks and bridges still out;
--   * ground beside the deck within the stops' tolerance (14 uneven, 12 over and 9 under the deck's top: 63_stops.lua) is
--     LEVELLED over the piece's footprint to 7 under the deck's top in the material found there, the air above cleared,
--     as 63 does; unlike 63 it is recorded: each box's terrain is copied first (Terrain:CopyRegion) and kept as a
--     TerrainRegion in ServerStorage.MXRemoved.RoadStunts<tag> (attribute Corner = its first cell), and "undo" pastes
--     them back, the last copied first, before it restores anything else. "dry" says which placements level and by how
--     much;
--   * the corkscrew (ribbon) is not built unless asked for: want 0 (it sets a car down on the oncoming side);
--   * "apply" / "check" also look for terrain at or over a road surface within 40 of each piece.
local C, mode = ...
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check")
local map = C.map
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local Y = Vector3.yAxis
local CS = game:GetService("CollectionService")
-- (a part's place is read as CFrame.Position throughout: the same point, and the Luau the geometry is run in offline has no
-- Position on a part)
local ServerStorage = game:GetService("ServerStorage")
local NAME = "RoadStunts" .. tostring(W.tag)
local land = map:FindFirstChild("MXLand")
local roadsRoot = map.Roads:FindFirstChild(W.root)
assert(roadsRoot, "the region's roads do not stand")
local HALF = 33 -- a highway's half width: the deck's edge; its barrier stands on t 33 .. 35, 3.2 over the deck

----------------------------------------------------------------------------------------
-- UNDO: every barrier piece, lamp and roadside tree back where it stood, the trimmed copies and the folder gone
----------------------------------------------------------------------------------------
local function undo(): string
	local back, lost, cut, pasted = 0, 0, 0, 0
	local rem = ServerStorage:FindFirstChild("MXRemoved")
	local removed = rem and rem:FindFirstChild(NAME)
	-- (2026-11-22, contract S) FIRST the levelled ground: every copied box of terrain pasted back where it was copied
	-- from, the last copied first (a later piece's copy may hold an earlier one's levelling), then dropped
	local boxes = {}
	for _, o in (if removed then removed:GetChildren() else {}) do
		if o:IsA("TerrainRegion") then table.insert(boxes, o) end
	end
	table.sort(boxes, function(a, b) return (a:GetAttribute("MXOrder") or 0) > (b:GetAttribute("MXOrder") or 0) end)
	for _, o in boxes do
		local c = o:GetAttribute("Corner")
		assert(typeof(c) == "Vector3", o.Name .. ": no Corner attribute (where its terrain was copied from)")
		workspace.Terrain:PasteRegion(o :: any, Vector3int16.new(c.X, c.Y, c.Z), true)
		o:Destroy()
		pasted += 1
	end
	for _, o in (if removed then removed:GetChildren() else {}) do
		local from = o:GetAttribute("MXFrom")
		local parent = if from then (land and land:FindFirstChild(from)) else roadsRoot:FindFirstChild(o:GetAttribute("MXChain") or "")
		if parent then
			o:SetAttribute("MXFrom", nil)
			o:SetAttribute("MXChain", nil)
			o.Parent = parent
			back += 1
		else
			lost += 1
		end
	end
	for _, d in roadsRoot:GetDescendants() do
		if d:GetAttribute("MXRS") then
			d:Destroy()
			cut += 1
		end
	end
	local f = land and land:FindFirstChild(NAME)
	if f then f:Destroy() end
	if removed and lost == 0 then removed:Destroy() end
	return ("%d terrain boxes pasted back, %d barrier pieces, lamps and trees back, %d trimmed copies gone%s"):format(pasted, back, cut,
		if lost > 0 then (", %d KEPT in MXRemoved.%s (where they stood is gone)"):format(lost, NAME) else "")
end
if mode == "apply" or mode == "undo" then
	C.waypoint("Before MX road stunts (" .. mode .. ")")
	local r = undo()
	if mode == "undo" then
		C.waypoint("MX road stunts (undo)")
		return "undo: " .. r
	end
end

----------------------------------------------------------------------------------------
-- LOOKS: a style per place (desert round Jackpot City, coast within 900 of the shore, plain elsewhere)
----------------------------------------------------------------------------------------
local RGB = Color3.fromRGB
local MAT = Enum.Material
local STYLES = {
	plain = { shell = RGB(150, 148, 144), dark = RGB(74, 76, 82), accent = RGB(95, 227, 255), second = RGB(255, 150, 60), light = RGB(225, 232, 255) },
	desert = { shell = RGB(198, 170, 130), dark = RGB(110, 84, 62), accent = RGB(255, 84, 160), second = RGB(255, 200, 70), light = RGB(255, 214, 160) },
	coast = { shell = RGB(208, 222, 222), dark = RGB(62, 98, 112), accent = RGB(64, 216, 192), second = RGB(255, 132, 108), light = RGB(214, 240, 255) },
}
local function styleAt(x: number, z: number): string
	if W.sdf(x, z) > -900 then return "coast" end
	local ok, _, mat = pcall(function() return W.height(x, z) end)
	return if ok and mat == "Sand" then "desert" else "plain"
end
local ROADP = { Material = MAT.Concrete, MaterialVariant = "DP Road Wet", Color = RGB(82, 82, 84) }
local BARRP = { Material = MAT.Concrete, MaterialVariant = "DP Barrier", Color = RGB(181, 181, 185) }
local PLATE = { Material = MAT.SmoothPlastic, Color = RGB(24, 26, 30) }
local function shellOf(color: Color3): any
	return { Material = MAT.Concrete, MaterialVariant = "DP Tunnel", Color = color }
end
local SMOOTH = Enum.SurfaceType.Smooth
local function make(class: string, parent: Instance, name: string, size: Vector3, cf: CFrame, look: any, solid: boolean?): BasePart
	local p = Instance.new(class) :: BasePart
	p.Anchored, p.CanTouch, p.CastShadow = true, false, false
	p.TopSurface, p.BottomSurface = SMOOTH, SMOOTH
	p.Material, p.Color = look.Material, look.Color
	if look.MaterialVariant then p.MaterialVariant = look.MaterialVariant end
	if look.Transparency then p.Transparency = look.Transparency end
	if solid == false then p.CanCollide, p.CanQuery = false, false end
	p.Name, p.Size, p.CFrame = name, size, cf
	p:SetAttribute("MX", true)
	p.Parent = parent
	return p
end
-- a lit strip the game's way (no Neon: DayNightController swaps colour by the NightLight tag); `range` adds a PointLight
local GREY = RGB(120, 122, 126)
local function lit(p: BasePart, color: Color3, range: number?)
	local night = color:Lerp(Color3.new(1, 1, 1), 0.3)
	p.Material, p.Color = MAT.SmoothPlastic, night
	p:SetAttribute("NightMaterial", "SmoothPlastic")
	p:SetAttribute("NightColor", night)
	p:SetAttribute("NightTransparency", 0)
	p:SetAttribute("DayMaterial", "SmoothPlastic")
	p:SetAttribute("DayColor", color:Lerp(GREY, 0.45))
	CS:AddTag(p, "NightLight")
	if range then
		local pl = Instance.new("PointLight")
		pl.Range, pl.Brightness, pl.Color, pl.Shadows = range, 1.3, color, false
		pl.Parent = p
		CS:AddTag(pl, "NightLight")
	end
end
-- a thin strip between two points (not solid), its up along `up`
local function strip(parent: Instance, a: Vector3, b: Vector3, wide: number, tall: number, up: Vector3, look: any, name: string): BasePart
	return make("Part", parent, name, V3(wide, tall, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b, up), look, false)
end

----------------------------------------------------------------------------------------
-- A FRAME: the piece's own coordinates on its stretch of road. s along travel, d = studs outside the deck's right
-- edge (so t = 33 + d from the centre line), h over the deck's top. fr.flip(S) = the same road seen the other way from
-- s = S: its right is this one's left.
----------------------------------------------------------------------------------------
local function frameOf(q0: Vector3, td: Vector3, right: Vector3, top: number): any
	local fr = { q0 = q0, td = td, right = right, top = top }
	function fr.at(s: number, d: number, h: number): Vector3
		return V3(q0.X, top + h, q0.Z) + td * s + right * (HALF + d)
	end
	function fr.flip(S: number): any
		return frameOf(q0 + td * S, -td, -right, top)
	end
	-- where a world point is in it: s, t (from the centre line), h
	function fr.local3(p: Vector3): (number, number, number)
		local rel = p - V3(q0.X, top, q0.Z)
		return rel:Dot(td), rel:Dot(right), rel.Y
	end
	return fr
end

----------------------------------------------------------------------------------------
-- A SHEET: a profile { { d, h } } swept along an axis. Band i lies between profile points i and i + 1; its box's top face
-- IS the ride surface (the body hangs under it), its LookVector runs along the axis (Arcade's wall guide reads that).
-- A band of a curve is `ov` wider than its chord: at a hollow joint each neighbour's edge then hides in the other's
-- body. T = the body's thickness (1.6 for a shell; "ground" = enough for a low panel's body to reach the ground: the
-- kickers' first two). What closes the space under a pipe's shell is its BACKING (below).
----------------------------------------------------------------------------------------
local function sheet(origin: Vector3, ax: Vector3, out: Vector3, P: { { number } }): any
	local S = { P = P, ax = ax, out = out }
	function S.pt(d: number, h: number, s: number): Vector3
		return origin + out * d + Y * h + ax * s
	end
	function S.band(i: number): (Vector3, Vector3, number, { number }, { number })
		local a, b = P[i], P[i + 1]
		local dd, dh = b[1] - a[1], b[2] - a[2]
		local w = math.sqrt(dd * dd + dh * dh)
		return (out * dd + Y * dh) / w, (out * -dh + Y * dd) / w, w, a, b
	end
	function S.thick(i: number, T: number | string): number
		if T ~= "ground" then return T :: number end
		local _, n, _, a, b = S.band(i)
		return math.max(1.6, math.max(a[2], b[2]) * math.max(n.Y, 0) + 0.6)
	end
	return S
end
local function slab(S: any, parent: Instance, i: number, s0: number, s1: number, T: number | string, look: any, name: string, ov: number?): BasePart
	local ux, n, w, a, b = S.band(i)
	local t = S.thick(i, T)
	local c = S.pt((a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (s0 + s1) / 2)
	return make("Part", parent, name, V3(w + (ov or 0), t, s1 - s0), CFrame.fromMatrix(c - n * (t / 2), ux, n), look)
end
-- a flat triangle of band i (one WedgePart lying in the band's plane): its right angle at (edge, sB), one corner along
-- the same edge at sA, one across the band at sB. edge "lo" = the band's first profile point, "hi" = its second.
-- (A WedgePart's right angle is its bottom-back edge: -Y, +Z; its slope runs from the bottom-front to the top-back.)
local function tri(S: any, parent: Instance, i: number, edge: string, sB: number, sA: number, T: number | string, look: any, name: string): BasePart
	local ux, n, w, a, b = S.band(i)
	local t = S.thick(i, T)
	local e = if edge == "hi" then b else a
	local legY = if edge == "hi" then ux * -w else ux * w
	local legZ = S.ax * (sA - sB)
	local yv, zv = legY.Unit, -legZ.Unit
	local pos = S.pt(e[1], e[2], sB) + legZ / 2 + legY / 2 - n * (t / 2)
	return make("WedgePart", parent, name, V3(t, w, math.abs(sA - sB)), CFrame.fromMatrix(pos, yv:Cross(zv), yv, zv), look)
end
-- THE BACKING of a pipe: plain blocks standing on each other behind and under its shell, from the ground to the foot
-- of its wall, their back one flat upright face `back` studs out. layers = { { k, sA, sB } }: a block from sA to sB whose
-- top lies 0.2 under band k's low edge and whose front stands 0.3 behind it (so it hides in that band's body), on top of
-- the block before. Nothing is hollow where a car could get to: no car drives or wedges in under a shell. Named Backing
-- and NOT tagged, as the game's own stunt walls' backs: a car that drives into one from the open ground is taken up
-- it by the car's own wall ride (WallFaces' "any wall") and dropped over the top onto the pipe.
local function backing(S: any, parent: Instance, layers: { { number } }, back: number, look: any)
	local floor = -0.6
	for _, l in layers do
		local e = S.P[l[1]]
		local top, front = e[2] - 0.2, e[1] + 0.3
		if l[3] - l[2] > 1 and top - floor > 0.3 then
			-- (0.06 short at each end: its end faces never share a plane with a band's)
			local p = make("Part", parent, "Backing", V3(back - front, top - floor, l[3] - l[2] - 0.12),
				CFrame.fromMatrix(S.pt((front + back) / 2, (floor + top) / 2, (l[2] + l[3]) / 2), S.out, Y), look)
			p.CastShadow = true
		end
		floor = top
	end
end
-- a quarter (or half) circle of radius R in bands of 90 / nq degrees from the deck's edge up, then straight up to each
-- height in `tops`
local function pipe(R: number, nq: number, quarters: number, tops: { number }?): { { number } }
	local P = { { 0, 0 } }
	for k = 1, nq * quarters do
		local th = (math.pi / 2) * k / nq
		table.insert(P, { R * math.sin(th), R * (1 - math.cos(th)) })
	end
	for _, h in tops or {} do table.insert(P, { R, h }) end
	return P
end
-- a ride panel's tags: Stick; steeper than 60 degrees also the wall guide (axis: tilted up for the kick wall)
local function ride(p: BasePart, guideUp: Vector3?)
	CS:AddTag(p, "Stick")
	local n = if p:IsA("WedgePart") then p.CFrame.RightVector else p.CFrame.UpVector
	if math.abs(n.Y) < 0.5 then
		p:SetAttribute("StickGuide", "wall")
		if guideUp then p:SetAttribute("GuideAxis", guideUp) end
	end
end

----------------------------------------------------------------------------------------
-- FLAT THINGS: paving level with the deck (0.03 under it, as a bay's apron), barrier pieces like the highway's own
----------------------------------------------------------------------------------------
local APRON_Y = -0.03
local function paving(fr: any, parent: Instance, s0: number, s1: number, d0: number, d1: number, y: number?): BasePart
	local top = y or APRON_Y
	return make("Part", parent, "Apron", V3(d1 - d0, 2, s1 - s0), CFrame.fromMatrix(fr.at((s0 + s1) / 2, (d0 + d1) / 2, top - 1), fr.right, Y), ROADP)
end
-- a flat triangle of paving: its right angle at (sB, dB), one corner at (sA, dB), one at (sB, dC)
local function pavingTri(fr: any, parent: Instance, sB: number, dB: number, sA: number, dC: number): BasePart
	local legZ, legY = fr.td * (sA - sB), fr.right * (dC - dB)
	local yv, zv = legY.Unit, -legZ.Unit
	local pos = fr.at(sB, dB, APRON_Y - 1) + legZ / 2 + legY / 2
	return make("WedgePart", parent, "Apron", V3(2, math.abs(dC - dB), math.abs(sA - sB)), CFrame.fromMatrix(pos, yv:Cross(zv), yv, zv), ROADP)
end
-- (`low`: 0.04 lower: a slanted piece that meets the highway's barrier or a bay's own end to end, their tops overlapping)
local function barrier(fr: any, parent: Instance, s0: number, d0: number, s1: number, d1: number, low: boolean?): BasePart
	local y = if low then 1.06 else 1.1
	local a, b = fr.at(s0, d0, y), fr.at(s1, d1, y)
	return make("Part", parent, "Barrier", V3(2, 4.2, (b - a).Magnitude + 0.4), CFrame.lookAt((a + b) / 2, b), BARRP)
end
-- the two ends of a wall on the right edge of `fr`. BEFORE it the highway's barrier comes to within 2 studs of its
-- first band and bends 5 out, so a car reaches only the lowest band's tip. AFTER it a barrier runs from behind the
-- wall's end back to the highway's over 110 studs (11 degrees), with paving inside: whoever drops off the end is led
-- back onto the lanes. Returns the opening in the highway's barrier.
local function wallEnds(fr: any, parent: Instance, s0: number, s1: number, tail: number, reach: number): (number, number)
	paving(fr, parent, s0 - 34, s0, 0, 7.6)
	barrier(fr, parent, s0 - 34, 1, s0 - 2, 6, true)
	paving(fr, parent, s1 - tail, s1 + 4, 0, reach + 3.2, APRON_Y - 0.04)
	pavingTri(fr, parent, s1 + 4, 0, s1 + 114, reach + 3.2)
	barrier(fr, parent, s1 + 4, reach + 2, s1 + 114, 1, true)
	return s0 - 34, s1 + 114
end

----------------------------------------------------------------------------------------
-- THE THINGS THE GAME'S SERVICES FIND BY TAG
----------------------------------------------------------------------------------------
local function zone(parent: Instance, name: string, cf: CFrame, size: Vector3): BasePart
	return make("Part", parent, name, size, cf, { Material = MAT.SmoothPlastic, Color = RGB(255, 255, 255), Transparency = 1 }, false)
end
local function gate(parent: Instance, feature: string, stunt: string, order: number, cf: CFrame, size: Vector3, reward: number, window: number)
	local g = zone(parent, stunt .. "_" .. order, cf, size)
	g:SetAttribute("Stunt", stunt)
	g:SetAttribute("Order", order)
	g:SetAttribute("Reward", reward)
	g:SetAttribute("Window", window)
	g:SetAttribute("Feature", feature)
	g:SetAttribute("Cooldown", 15)
	CS:AddTag(g, "StuntGate")
end
-- a hexagon of six lit bars (the game's rings are round tubes): a Model tagged StuntRing, its pivot the centre
local function ring(parent: Instance, name: string, centre: Vector3, through: Vector3, radius: number, st: any, light: boolean)
	local m = Instance.new("Model")
	m.Name = name
	local cf = CFrame.lookAt(centre, centre + through)
	local rc = radius + 0.8
	for k = 0, 5 do
		local a = (k + 0.5) / 6 * 2 * math.pi
		local bar = make("Part", m, "Ring", V3(2 * rc * math.tan(math.pi / 6) + (if k % 2 == 1 then 0.9 else 0.1), 1.4, 1.4 + (if k % 2 == 1 then 0.08 else 0)),
			cf * CFrame.new(math.cos(a) * rc, math.sin(a) * rc, 0) * CFrame.Angles(0, 0, a + math.pi / 2), PLATE, false)
		lit(bar, if k % 2 == 0 then st.accent else st.second, if light and k == 4 then 46 else nil)
	end
	m.WorldPivot = cf
	m:SetAttribute("Radius", radius)
	m:SetAttribute("MX", true)
	CS:AddTag(m, "StuntRing")
	m.Parent = parent
end
-- a ground boost of this land's own look: a dark plate (the trigger: tag RaceBoost, named BoostPad) with ONE long
-- arrow on it (the game's pad wears three small chevrons). cf on the surface, LookVector = the push.
local function boost(parent: Instance, cf: CFrame, wide: number, long: number, st: any)
	local m = Instance.new("Model")
	m.Name = "Boost"
	m:SetAttribute("MX", true)
	local plate = make("Part", m, "BoostPad", V3(wide, 0.12, long), cf * CFrame.new(0, 0.07, 0), PLATE, false)
	plate:SetAttribute("MaxAngle", 60)
	CS:AddTag(plate, "RaceBoost")
	local arrow = { Material = MAT.SmoothPlastic, Color = st.second:Lerp(Color3.new(1, 1, 1), 0.25) }
	local up = cf.UpVector
	local tip = cf * V3(0, 0.21, -long / 2 + 2)
	for _, sx in { -1, 1 } do
		local lift = up * (if sx > 0 then 0.04 else 0) -- (the two bars cross at the tip: 0.04 apart)
		strip(m, cf * V3(sx * wide * 0.4, 0.21, -long / 2 + 2 + wide * 0.42) + lift, tip + lift, 1.5, 0.1, up, arrow, "Chevron")
	end
	strip(m, cf * V3(0, 0.21, long / 2 - 2), cf * V3(0, 0.21, -long / 2 + 5), 1.5, 0.1, up, arrow, "Chevron")
	m.Parent = parent
end

----------------------------------------------------------------------------------------
-- THE PIECES. A builder gets B = { fr, model, st (style), open(frame, sA, sB), foot(part, a, b, toward) } and lays its
-- parts; `open` asks for the highway's barrier, lamps and trees to make way on that frame's right side.
----------------------------------------------------------------------------------------
local F = 12 -- a band's slanted end: this long per band
local WALL = { R = 20, nq = 8, H = 30 }
-- bands 1 .. n of a sheet, band i from spec[i] = { s0, s1 } with slanted ends F0 / F1 long (0 = a square end)
local function bands(S: any, m: Instance, spec: { [number]: any }, lookOf: (number) -> any, guideUp: ((number) -> Vector3?)?)
	for i, w in spec do
		local T = w.T or 1.6
		local look = lookOf(i)
		local up = if guideUp then guideUp(i) else nil
		local a, b = w[1], w[2]
		if (w.F0 or F) > 0 then
			ride(tri(S, m, i, "lo", a + (w.F0 or F), a, T, look, "Shell"), up)
			a += w.F0 or F
		end
		if (w.F1 or F) > 0 then
			ride(tri(S, m, i, "lo", b - (w.F1 or F), b, T, look, "Shell"), up)
			b -= w.F1 or F
		end
		if b - a > 0.5 then ride(slab(S, m, i, a - (w.e0 or 0), b + (w.e1 or 0), T, look, "Shell", w.ov or 0.12), up) end
	end
end
local function wallLook(st: any): (number) -> any
	local dark, shell = shellOf(st.dark), shellOf(st.shell)
	return function(i: number): any
		return if i <= 3 then dark else shell
	end
end
-- the plain wall on the right edge of `fr` from s = 0 to len; `crests` = peaks on its top (the wave)
local function sideWall(B: any, fr: any, len: number, crests: number?)
	local m, st = B.model, B.st
	local n = WALL.nq + 1
	local top = if crests then WALL.R + 4 else WALL.H
	local P = pipe(WALL.R, WALL.nq, 1, if crests then { top, top + 12 } else { top })
	local S = sheet(fr.at(0, 0, 0), fr.td, fr.right, P)
	local spec = {}
	for i = 1, n do spec[i] = { (i - 1) * F, len - (i - 1) * F, ov = if i == n then 0 else nil } end
	bands(S, m, spec, wallLook(st))
	local back = {}
	for _, k in { 3, 5, 7, 9 } do table.insert(back, { k, (k - 1) * F, len - (k - 1) * F }) end
	backing(S, m, back, WALL.R + 1.6, shellOf(st.dark))
	local a, b = n * F, len - n * F -- where the wall stands at its full height
	if crests then
		local half = (b - a - 8) / (2 * crests)
		for k = 1, crests do
			local c = a + 4 + (2 * k - 1) * half
			for _, e in { -1, 1 } do
				ride(tri(S, m, n + 1, "lo", c, c + e * half, 1.6, shellOf(st.shell), "Crest"))
				lit(strip(m, S.pt(WALL.R - 0.35, top + 0.3, c + e * half), S.pt(WALL.R - 0.35, top + 12.2, c), 0.5, 0.5, -fr.right, PLATE, "Rail"), st.accent, if e == 1 then 44 else nil)
			end
		end
	else
		local cut = { a, (a + b) / 2, b }
		for k = 1, 2 do
			lit(strip(m, S.pt(WALL.R - 0.35, top + 0.3, cut[k] + 0.2), S.pt(WALL.R - 0.35, top + 0.3, cut[k + 1] - 0.2), 0.5, 0.5, Y, PLATE, "Rail"), if k == 1 then st.accent else st.second, 44)
		end
	end
	local oA, oB = wallEnds(fr, m, 0, len, n * F, WALL.R)
	B.open(fr, oA, oB)
	B.foot(m, fr.at(F, 0, 0), fr.at(len - F, 0, 0), -fr.right)
end

-- THE KICK WALL: straight to Ls; there bands 4 .. 6 have ended, 1 .. 3 run on under the lip to E, and 7, 8 and the wall
-- bend toward the road in three steps of 4 degrees (each panel reaches past the joint by its own depth x tan 2 degrees, so
-- the faces meet along the joint's bisecting plane and the surplus hides in the next panel's body)
local KICK = { Ls = 250, seg = { 18, 18, 48 }, step = math.rad(4), tail = 18 }
local function kickWall(B: any, fr: any)
	local m, st = B.model, B.st
	local R, n = WALL.R, WALL.nq + 1
	local Ls = KICK.Ls
	local E = Ls + KICK.seg[1] + KICK.seg[2] + KICK.seg[3]
	local P = pipe(R, WALL.nq, 1, { WALL.H })
	local S = sheet(fr.at(0, 0, 0), fr.td, fr.right, P)
	local look = wallLook(st)
	local tan2 = math.tan(KICK.step / 2)
	-- (riding its way a car is aimed level, not 10 degrees down: the guide's own 10 degrees are cancelled)
	local function guide(Sx: any): (number) -> Vector3?
		return function(i: number): Vector3?
			local ux = Sx.band(i)
			return if i >= 7 then (Sx.ax * math.cos(math.rad(10)) + ux * math.sin(math.rad(10))).Unit else nil
		end
	end
	local spec = {}
	for i = 1, 3 do spec[i] = { (i - 1) * F, E - (i - 1) * F } end
	for i = 4, 6 do spec[i] = { (i - 1) * F, Ls - (i - 4) * F } end
	for i = 7, n do spec[i] = { (i - 1) * F, Ls, F1 = 0, e1 = P[i + 1][1] * tan2, ov = if i == n then 0 else nil } end
	bands(S, m, spec, look, guide(S))
	-- (its backing ends flush where the lip begins: under the lip there is only the paving and the three low bands)
	backing(S, m, { { 3, 2 * F, E - 2 * F }, { 5, 4 * F, Ls }, { 7, 6 * F, Ls }, { 9, 8 * F, Ls } }, R + 1.6, shellOf(st.dark))
	lit(strip(m, S.pt(R - 0.35, WALL.H + 0.3, n * F), S.pt(R - 0.35, WALL.H + 0.3, Ls - 0.2), 0.5, 0.5, Y, PLATE, "Rail"), st.accent, 44)
	local origin, ang = fr.at(Ls, 0, 0), 0
	for j, len in KICK.seg do
		ang += KICK.step
		local ax = fr.td * math.cos(ang) - fr.right * math.sin(ang)
		local out = fr.right * math.cos(ang) + fr.td * math.sin(ang)
		local Pj = table.clone(P)
		Pj[n + 1] = { R, WALL.H - 0.04 * (j % 2) } -- (tops of neighbours 0.04 apart: they overlap at the joint)
		local Sj = sheet(origin, ax, out, Pj)
		local last = j == #KICK.seg
		local sp = {}
		for i = 7, n do
			local e = P[i + 1][1] * tan2
			-- at the lip's end the wall ends first, then band 8, then 7: one falling edge, 10 studs a band
			local endAt = if last then KICK.tail + (n - i + 1) * 10 else len
			sp[i] = { 0, endAt, F0 = 0, F1 = if last then 10 else 0, e0 = e, e1 = if last then 0 else e, ov = if i == n then 0 else nil }
		end
		bands(Sj, m, sp, look, guide(Sj))
		lit(strip(m, Sj.pt(R - 0.35, WALL.H + 0.3, 0.2), Sj.pt(R - 0.35, WALL.H + 0.3, (if last then KICK.tail else len) - 0.2), 0.5, 0.5, Y, PLATE, "Rail"), st.second, if last then 44 else nil)
		origin += ax * len
	end
	local oA, oB = wallEnds(fr, m, 0, E, E - Ls + 3 * F, R)
	B.open(fr, oA, oB)
	B.foot(m, fr.at(F, 0, 0), fr.at(E - F, 0, 0), -fr.right)
end

-- THE CORKSCREW. One half: from the deck's right edge up a half circle of radius R (2 x nq bands) and across the
-- ceiling to the centre line (3 strips of 11). On the unrolled sheet the strip is a parallelogram: at u studs round the
-- section it lies between s = u / tan(pitch) and that + WIDE; each band is a box and a flat triangle at each end, so the
-- strip's two edges are straight lines. The other half is the same thing built in the flipped frame; the two meet on
-- the centre line.
local RIB = { R = 18, nq = 6, pitch = math.rad(20), wide = 120 }
RIB.tan = math.tan(RIB.pitch)
do
	local P = pipe(RIB.R, RIB.nq, 2)
	for j = 1, 3 do table.insert(P, { -11 * j, 2 * RIB.R }) end
	local U = { 0 }
	for i = 1, #P - 1 do U[i + 1] = U[i] + math.sqrt((P[i + 1][1] - P[i][1]) ^ 2 + (P[i + 1][2] - P[i][2]) ^ 2) end
	RIB.P, RIB.U = P, U
	RIB.total = 2 * U[#U] / RIB.tan + RIB.wide -- the road's length from one mouth's start to the other's
	RIB.foot = U[RIB.nq + 1] / RIB.tan + RIB.wide -- how far along the road a half's ground-level bands reach
end
local function ribbonHalf(B: any, fr: any, tag2: string)
	local m, st = B.model, B.st
	local P, U = RIB.P, RIB.U
	local S = sheet(fr.at(0, 0, 0), fr.td, fr.right, P)
	local tones = { shellOf(st.shell), shellOf(st.shell:Lerp(st.dark, 0.3)) }
	for i = 1, #P - 1 do
		local a, a2 = U[i] / RIB.tan, U[i + 1] / RIB.tan
		local T = 1.6
		local flat = i > 2 * RIB.nq
		local look = if i <= 2 then shellOf(st.dark) else tones[i % 2 + 1]
		local ux = S.band(i)
		local axis = (fr.td + ux * RIB.tan).Unit
		local box = slab(S, m, i, a2, a + RIB.wide, T, look, "Ribbon", if flat then 0 else 0.12)
		CS:AddTag(box, "Stick")
		box:SetAttribute("StickGuide", true)
		box:SetAttribute("GuideAxis", axis)
		for _, w in { tri(S, m, i, "lo", a2, a, T, look, "Ribbon"), tri(S, m, i, "hi", a + RIB.wide, a2 + RIB.wide, T, look, "Ribbon") } do
			CS:AddTag(w, "Stick")
			w:SetAttribute("GuideAxis", axis)
		end
		if flat then
			-- a lit line down the strip's middle, under the ceiling
			local mid = (P[i][1] + P[i + 1][1]) / 2
			local c = (a + a2) / 2 + RIB.wide / 2
			local half = 5.5 / RIB.tan
			lit(strip(m, S.pt(mid + 5.4, 2 * RIB.R - 0.2, c - half + 0.3), S.pt(mid - 5.4, 2 * RIB.R - 0.2, c + half - 0.3), 1.2, 0.3, -Y, PLATE, "Rail"), if i % 2 == 0 then st.accent else st.second,
				if i == 2 * RIB.nq + 2 then 50 else nil)
		end
	end
	local back = {}
	for _, k in { 3, 5, 7 } do table.insert(back, { k, U[k + 1] / RIB.tan, U[k] / RIB.tan + RIB.wide }) end
	backing(S, m, back, RIB.R + 1.6, shellOf(st.dark))
	-- its mouth: the same two ends as a wall's (the ground-level bands reach RIB.foot along the road)
	local oA, oB = wallEnds(fr, m, 0, RIB.foot, RIB.foot, RIB.R)
	B.open(fr, oA, oB)
	B.foot(m, fr.at(U[2] / RIB.tan, 0, 0), fr.at(RIB.wide, 0, 0), -fr.right)
	-- the boost run into the mouth: three arrows on the deck along the strip's own line, carried back from the edge
	local c0 = RIB.wide / 2
	for _, x in { 9.5, 15.5, 21.5 } do
		local p = fr.at(c0 - x / RIB.tan, -x, 0)
		boost(m, CFrame.lookAt(p, p + fr.td + fr.right * RIB.tan), 12, 16, st)
	end
	-- its gates (StuntService: in order within 8 s): up this half's wall, then the ceiling's middle, then the other's
	local up = U[RIB.nq + 1]
	local g1 = fr.at(up / RIB.tan + RIB.wide / 2, RIB.R - 4, RIB.R)
	gate(m, m.Name, "Corkscrew" .. tag2, 1, CFrame.lookAt(g1, g1 + fr.td), V3(12, 18, 50), 240, 8)
	local g2 = fr.at(RIB.total / 2, -HALF, 2 * RIB.R - 5)
	gate(m, m.Name, "Corkscrew" .. tag2, 2, CFrame.lookAt(g2, g2 + fr.td), V3(34, 10, 60), 240, 8)
	local fb = fr.flip(RIB.total)
	local g3 = fb.at(up / RIB.tan + RIB.wide / 2, RIB.R - 4, RIB.R)
	gate(m, m.Name, "Corkscrew" .. tag2, 3, CFrame.lookAt(g3, g3 + fr.td), V3(12, 18, 50), 240, 8)
end

-- A BAY (gapjump, glide): paving `wide` beside the deck from 0 to len, a flat triangle at each end, its own barrier
local TAPER, TAPER_OUT = 100, 200 -- (the far one at 12 degrees: a car still in the bay's lane there is turned, not wrecked)
local function bay(B: any, fr: any, len: number, wide: number)
	local m = B.model
	paving(fr, m, 0, len, 0, wide)
	pavingTri(fr, m, 0, 0, -TAPER, wide)
	pavingTri(fr, m, len, 0, len + TAPER_OUT, wide)
	barrier(fr, m, 0, wide + 1, len, wide + 1)
	barrier(fr, m, -TAPER, 1, 0, wide + 1, true)
	barrier(fr, m, len, wide + 1, len + TAPER_OUT, 1, true)
	B.open(fr, -TAPER, len + TAPER_OUT)
end
local SINK = 0.6
-- a curved kicker across `wide` at lane centre dc, its foot at s0: two short panels 10 long (5 degrees, then half way
-- to `deg`) and a solid wedge of `deg` degrees to height `h`, so the car meets three small kinks (for 18 degrees: 5,
-- 6.5 and 6.5; the game's own kickers are one slab: one kink of 17 .. 20). Nothing is hollow under it.
-- kickerHeights: the two panels' ends; kickerLen: from its foot to its lip. kicker() returns where the lip is.
local function kickerHeights(deg: number): (number, number)
	local h1 = 10 * math.tan(math.rad(5))
	return h1, h1 + 10 * math.tan(math.rad((5 + deg) / 2))
end
local function kickerLen(deg: number, h: number): number
	local _, h2 = kickerHeights(deg)
	return 20 + (h - h2) / math.tan(math.rad(deg))
end
local function kicker(B: any, fr: any, s0: number, dc: number, wide: number, deg: number, h: number): number
	local m, st = B.model, B.st
	local look = shellOf(st.shell)
	local run = h / math.tan(math.rad(deg))
	local h1, h2 = kickerHeights(deg)
	-- (the wedge's plane, carried down under the two panels, passes through the second one's end)
	local lip = s0 + kickerLen(deg, h)
	local S = sheet(fr.at(s0, dc + wide / 2, 0), fr.right * -1, fr.td, { { 0, 0 }, { 10, h1 }, { 20, h2 } })
	for i = 1, 2 do
		local p = slab(S, m, i, 0.05 * i, wide - 0.05 * i, "ground", look, "Kicker", 0.1) -- (each narrower by 0.1: no two side faces in one plane)
		CS:AddTag(p, "Ramp")
	end
	local sunk = (h + SINK) / h -- (the wedge carried SINK under the deck's level: no slit between it and the paving)
	local c = fr.at(lip - run * sunk / 2, dc, (h - SINK) / 2)
	local w = make("WedgePart", m, "Kicker", V3(wide - 0.3, h + SINK, run * sunk), CFrame.fromMatrix(c, Y:Cross(fr.td), Y, fr.td), look)
	w.CastShadow = true
	CS:AddTag(w, "Ramp")
	local e = fr.at(lip - 0.9, dc, h - 0.9 * math.tan(math.rad(deg)) + 0.12)
	lit(strip(m, e - fr.right * (wide / 2 - 0.5), e + fr.right * (wide / 2 - 0.5), 1.4, 0.16, Y, PLATE, "Lip"), st.second, nil)
	B.foot(m, fr.at(s0, dc - wide / 2 + 1, 0), fr.at(s0, dc + wide / 2 - 1, 0), -fr.td)
	return lip
end
-- where a car that leaves a lip at (0, h0) going `deg` up at speed v is after x studs along (gravity g; in a float zone
-- from x0 to x1 only `share` of it)
local GRAV = 90
local function arc(v: number, deg: number, h0: number, x: number): number
	local vy, vx = v * math.sin(math.rad(deg)), v * math.cos(math.rad(deg))
	local t = x / vx
	return h0 + vy * t - GRAV / 2 * t * t
end
local JUMP = { wide = 44, lead = 60, deg = 18, h = 8.7, gap = 50, up = 30, top = 90, down = 80, table = 7, out = 100, tableWide = 30 }
local function gapJump(B: any, fr: any)
	local m, st = B.model, B.st
	local dc = JUMP.wide / 2
	-- (F5 2026-11-24, 82_jump_fixes.lua) a LAUNCH plate where the curved kicker stood (its arc through the rings onto the
	-- table at any speed); the kicker is no longer built
	local lip = JUMP.lead + kickerLen(JUMP.deg, JUMP.h)
	local JF = C.run("82_jump_fixes.lua", "lib")
	local runK = JUMP.h / math.tan(math.rad(JUMP.deg)) * (JUMP.h + SINK) / JUMP.h
	local plan = JF.planGap({ CFrame = CFrame.new(fr.at(lip - runK / 2, dc, 0)) }, fr.td, fr.top + APRON_Y, m.Name)
	local jf = Instance.new("Folder")
	jf.Name = "JumpFix"
	jf:SetAttribute("JumpFix", m.Name)
	jf:SetAttribute("JumpFixBy", "62")
	jf.Parent = m
	JF.lay(jf, plan.specs, m.Name)
	JF.layArc(jf, plan.arc, m.Name)
	local t0 = lip + JUMP.gap
	local t1, t2, t3 = t0 + JUMP.up, t0 + JUMP.up + JUMP.top, t0 + JUMP.up + JUMP.top + JUMP.down
	local len = t3 + JUMP.out
	bay(B, fr, len, JUMP.wide)
	-- the table: a solid block with a solid wedge up to it (whoever lands short drives up) and a long one down
	local look = shellOf(st.dark)
	local H = JUMP.table
	local sunk = (H + SINK) / H -- (all three stand SINK into the paving)
	local upW = make("WedgePart", m, "Table", V3(JUMP.tableWide, H + SINK, JUMP.up * sunk), CFrame.fromMatrix(fr.at(t1 - JUMP.up * sunk / 2, dc, (H - SINK) / 2), Y:Cross(fr.td), Y, fr.td), look)
	local block = make("Part", m, "Table", V3(JUMP.tableWide, H + SINK, JUMP.top), CFrame.fromMatrix(fr.at((t1 + t2) / 2, dc, (H - SINK) / 2), fr.right, Y), look)
	local downW = make("WedgePart", m, "Table", V3(JUMP.tableWide, H + SINK, JUMP.down * sunk), CFrame.fromMatrix(fr.at(t2 + JUMP.down * sunk / 2, dc, (H - SINK) / 2), Y:Cross(-fr.td), Y, -fr.td), look)
	for _, p in { upW, block, downW } do
		p.CastShadow = true
		CS:AddTag(p, "Ramp")
	end
	B.foot(m, fr.at(t0, dc - 10, 0), fr.at(t0, dc + 10, 0), -fr.td)
	B.foot(m, fr.at(t3, dc - 10, 0), fr.at(t3, dc + 10, 0), fr.td)
	for _, e in { -1, 1 } do
		lit(strip(m, fr.at(t1 + 1, dc + e * (JUMP.tableWide / 2 - 0.6), H + 0.1), fr.at(t2 - 1, dc + e * (JUMP.tableWide / 2 - 0.6), H + 0.1), 0.8, 0.16, Y, PLATE, "Rail"), st.accent, if e == 1 then 44 else nil)
	end
	-- three rings on the arc of a car that leaves the lip at 150 studs/s
	for k, x in { 40, 80, 120 } do
		ring(m, "Ring" .. k, fr.at(lip + x, dc, arc(150, JUMP.deg, JUMP.h, x) + 1.9), fr.td, 12, st, k == 2)
	end
	local g1 = fr.at(lip - 6, dc, JF.DESIGN.gap.gate1Rise + APRON_Y) -- (F5: at the plate's flight; was JUMP.h + 6)
	gate(m, m.Name, "GapJump", 1, CFrame.lookAt(g1, g1 + fr.td), V3(30, 16, 10), 150, 5)
	local g2 = fr.at((t1 + t3) / 2, dc, H + 8)
	gate(m, m.Name, "GapJump", 2, CFrame.lookAt(g2, g2 + fr.td), V3(JUMP.tableWide + 8, 16, t3 - t1), 150, 5)
end
JUMP.len = JUMP.lead + kickerLen(JUMP.deg, JUMP.h) + JUMP.gap + JUMP.up + JUMP.top + JUMP.down + JUMP.out
-- THE GLIDE: three boosts, a low kicker, then a box of low gravity (RaceFeatureController's FLOAT: 0.3 of the car's
-- gravity inside it, for the driver's own car) 220 long with three rings, and flat paving to come down on
local GLIDE = { wide = 44, lead = 150, deg = 14, h = 6.5, float = 220, land = 520 }
GLIDE.len = GLIDE.lead + kickerLen(GLIDE.deg, GLIDE.h) + GLIDE.land
local function glide(B: any, fr: any)
	local m, st = B.model, B.st
	local dc = GLIDE.wide / 2
	bay(B, fr, GLIDE.len, GLIDE.wide)
	-- (F5 2026-11-24, 82_jump_fixes.lua) no boost pads (they pushed every car past what the glide could land), a LAUNCH
	-- plate where the kicker stood, and the low-gravity box long enough that the car comes down inside it
	local lip = GLIDE.lead + kickerLen(GLIDE.deg, GLIDE.h)
	local JF = C.run("82_jump_fixes.lua", "lib")
	local runK = GLIDE.h / math.tan(math.rad(GLIDE.deg)) * (GLIDE.h + SINK) / GLIDE.h
	local plan = JF.planGlide({ CFrame = CFrame.new(fr.at(lip - runK / 2, dc, 0)) }, fr.td, fr.top + APRON_Y, m.Name)
	local jf = Instance.new("Folder")
	jf.Name = "JumpFix"
	jf:SetAttribute("JumpFix", m.Name)
	jf:SetAttribute("JumpFixBy", "62")
	jf.Parent = m
	JF.lay(jf, plan.specs, m.Name)
	JF.layArc(jf, plan.arc, m.Name)
	local floatLen = JF.DESIGN.glide.zoneLen
	local z = zone(m, "FloatZone", CFrame.lookAt(fr.at(lip + floatLen / 2, dc, 33), fr.at(lip + floatLen, dc, 33)), V3(GLIDE.wide - 8, 54, floatLen))
	z:SetAttribute("Lift", 0)
	CS:AddTag(z, "RaceFloat")
	-- its two ends shown as open frames of lit bars (not solid)
	for _, x in { 0, floatLen } do
		for _, e in { -1, 1 } do
			lit(strip(m, fr.at(lip + x, dc + e * 17.6, 6), fr.at(lip + x, dc + e * 17.6, 58), 0.9, 0.9, fr.td, PLATE, "Frame"), st.accent, nil)
		end
		lit(strip(m, fr.at(lip + x, dc - 18, 58.4), fr.at(lip + x, dc + 18, 58.4), 0.9, 0.9, Y, PLATE, "Frame"), st.second, 50)
	end
	-- three rings on the path of a car that leaves the lip at 190 (the boosts bring a stock car to about that)
	local v, vy = 190 * math.cos(math.rad(GLIDE.deg)), 190 * math.sin(math.rad(GLIDE.deg))
	for k, x in { 55, 110, 165 } do
		local t = x / v
		ring(m, "Ring" .. k, fr.at(lip + x, dc, GLIDE.h + vy * t - 0.3 * GRAV / 2 * t * t + 1.9), fr.td, 13, st, false)
	end
	local g1 = fr.at(lip - 6, dc, GLIDE.h + 6)
	gate(m, m.Name, "Glide", 1, CFrame.lookAt(g1, g1 + fr.td), V3(30, 16, 10), 180, 8)
	local g2 = fr.at(lip + GLIDE.float, dc, 33)
	gate(m, m.Name, "Glide", 2, CFrame.lookAt(g2, g2 + fr.td), V3(GLIDE.wide - 8, 54, 12), 180, 8)
end

-- each kind: lo .. hi = the stretch of road it needs (its openings and tapers), right / left = how far it reaches
-- outside each edge of the deck, over = it crosses the lanes (both sides' lamps go), want = how many
local KICK_E = KICK.Ls + KICK.seg[1] + KICK.seg[2] + KICK.seg[3]
local KINDS = {
	longwall = { want = 2, lo = -34, hi = 360 + 114, right = 30, left = 0, build = function(B) sideWall(B, B.fr, 360) end },
	wave = { want = 2, lo = -34, hi = 440 + 114, right = 30, left = 0, build = function(B) sideWall(B, B.fr, 440, 3) end },
	-- (2026-11-22, the coordinator, on the user's words of kickwall_2: "why is this ramp cut off fix that", then of an infill under
	-- the lip: "why did you fill it like that we already had a side wall bujilt just use that": a kick wall is built as the plain
	-- side wall of the same length now. kickWall above is no longer called. The two that stand were changed in place by
	-- tools\kickwall_plain.lua; they keep their names and Kind = "kickwall".)
	kickwall = { want = 2, lo = -34, hi = KICK_E + 114, right = 30, left = 0, build = function(B) sideWall(B, B.fr, KICK_E) end },
	halftube = { want = 2, lo = -114, hi = 280 + 114, right = 30, left = 30, build = function(B)
		sideWall(B, B.fr, 280)
		sideWall(B, B.fr.flip(280), 280)
	end },
	-- (2026-11-22, contract S: not wanted until the user says so: it sets a car down on the oncoming side. Still built by
	-- _G.MX_ROADSTUNTS = { ribbon = n })
	ribbon = { want = 0, lo = -110, hi = RIB.total + 110, right = 28, left = 28, over = true, build = function(B)
		ribbonHalf(B, B.fr, "")
		ribbonHalf(B, B.fr.flip(RIB.total), "2")
	end },
	gapjump = { want = 2, lo = -TAPER, hi = JUMP.len + TAPER_OUT, right = JUMP.wide + 6, left = 0, build = function(B) gapJump(B, B.fr) end },
	glide = { want = 2, lo = -TAPER, hi = GLIDE.len + TAPER_OUT, right = GLIDE.wide + 6, left = 0, build = function(B) glide(B, B.fr) end },
}
local ORDER = { "longwall", "wave", "kickwall", "ribbon", "gapjump", "halftube", "glide" }
for kind, n in (if type(_G.MX_ROADSTUNTS) == "table" then _G.MX_ROADSTUNTS else {}) do
	if KINDS[kind] then KINDS[kind].want = n end
end

----------------------------------------------------------------------------------------
-- THE CHECKS ("apply" ends with them; "check" runs them on what stands)
----------------------------------------------------------------------------------------
local LANE, CLEAR = HALF - 0.1, 9
local function boxAxes(p: BasePart): { Vector3 }
	local cf = p.CFrame
	return { cf.RightVector, cf.UpVector, -cf.LookVector }
end
-- the real faces of a part: { axis index, sign }; a WedgePart has no top and no front face
local function facesOf(p: BasePart): { { number } }
	if p:IsA("WedgePart") then return { { 1, 1 }, { 1, -1 }, { 2, -1 }, { 3, 1 } } end
	return { { 1, 1 }, { 1, -1 }, { 2, 1 }, { 2, -1 }, { 3, 1 }, { 3, -1 } }
end
local function inWedge(p: BasePart, l: Vector3, slack: number): boolean
	return not p:IsA("WedgePart") or l.Y / p.Size.Y - l.Z / p.Size.Z <= slack
end
local function runChecks(folder: Instance): string
	local out = {}
	local allParts, allLights, bad = 0, 0, 0
	local centres = {}
	local rayP = RaycastParams.new()
	rayP.FilterType = Enum.RaycastFilterType.Exclude
	-- (2026-11-22, contract S) the rays of the terrain-over-a-road check
	local roadRays = RaycastParams.new()
	roadRays.FilterType = Enum.RaycastFilterType.Include
	roadRays.FilterDescendantsInstances = { map.Roads }
	local terrRays = RaycastParams.new()
	terrRays.FilterType = Enum.RaycastFilterType.Include
	terrRays.FilterDescendantsInstances = { workspace.Terrain }
	terrRays.IgnoreWater = true
	for _, m in folder:GetChildren() do
		local q0, td, right = m:GetAttribute("Origin"), m:GetAttribute("Travel"), m:GetAttribute("Right")
		if not (q0 and td and right) then continue end
		local fr = frameOf(q0, td, right, q0.Y)
		table.insert(centres, m:GetAttribute("Centre"))
		local parts, lights, loose, touch, inLane, paint, tags = {}, 0, 0, 0, 0, 0, {}
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
				if not d.Anchored then loose += 1 end
				if d.CanTouch then touch += 1 end
				for _, t in CS:GetTags(d) do tags[t] = (tags[t] or 0) + 1 end
				-- THE CLEAR BOX: nothing within the lanes under 9 studs (a 5 x 5 x 9 lattice of the part's box). The boost
				-- plates and arrows on a deck are counted apart: they are not solid and stand under 0.3
				local hit = false
				local h = d.Size / 2
				for i = -2, 2 do
					for j = -2, 2 do
						for k = -4, 4 do
							local l = V3(h.X * i / 2, h.Y * j / 2, h.Z * k / 4)
							if inWedge(d, l, 0.02) then
								local _, t, y = fr.local3(d.CFrame:PointToWorldSpace(l))
								if math.abs(t) < LANE and y < CLEAR and y > -3 then hit = true end
							end
						end
					end
				end
				if hit then
					local _, _, y = fr.local3(d.CFrame.Position)
					if not d.CanCollide and y < 0.3 then paint += 1 else
						inLane += 1
						table.insert(out, ("    IN THE LANES: %s at (%.1f, %.1f, %.1f)"):format(d.Name, d.CFrame.Position.X, d.CFrame.Position.Y, d.CFrame.Position.Z))
					end
				end
			elseif d:IsA("Light") then
				lights += 1
			elseif d:IsA("Model") then
				for _, t in CS:GetTags(d) do tags[t] = (tags[t] or 0) + 1 end
			end
		end
		-- FEET: each foot line (attributes Foot<n>A / B / To on the model) against what lies beside it
		local feet, worst, noSurface = 0, 0, 0
		rayP.FilterDescendantsInstances = {}
		local k = 1
		while m:GetAttribute("Foot" .. k .. "A") do
			local a, b, to = m:GetAttribute("Foot" .. k .. "A"), m:GetAttribute("Foot" .. k .. "B"), m:GetAttribute("Foot" .. k .. "To")
			for _, u in { 0.1, 0.5, 0.9 } do
				local p = a:Lerp(b, u)
				local hitR = workspace:Raycast(p + to * 0.4 + Y * 3, Y * -8, rayP)
				if hitR then worst = math.max(worst, math.abs(hitR.Position.Y - p.Y)) else noSurface += 1 end
			end
			feet += 1
			k += 1
		end
		-- FACES ON FACES: two solid or visible parts of the piece whose faces lie in one plane, look the same way and
		-- cover each other (z-fighting); faces back to back are joints
		local fights = 0
		for i, A in parts do
			if A.Transparency >= 1 then continue end
			local axA, hA = boxAxes(A), A.Size / 2
			local rA = hA.Magnitude
			for j, Bp in parts do
				if i == j or Bp.Transparency >= 1 or (A.CFrame.Position - Bp.CFrame.Position).Magnitude > rA + Bp.Size.Magnitude / 2 then continue end
				local axB, hB = boxAxes(Bp), Bp.Size / 2
				local hb = { hB.X, hB.Y, hB.Z }
				local n = 0
				for _, fa in facesOf(A) do
					local nA = axA[fa[1]] * fa[2]
					for _, fb in facesOf(Bp) do
						if nA:Dot(axB[fb[1]] * fb[2]) < 0.9995 then continue end
						for u = -1, 1 do
							for v = -1, 1 do
								local la = { 0, 0, 0 }
								local ha = { hA.X, hA.Y, hA.Z }
								la[fa[1]] = ha[fa[1]] * fa[2]
								local o1, o2 = fa[1] % 3 + 1, (fa[1] + 1) % 3 + 1
								la[o1], la[o2] = (ha[o1] - 0.08) * u, (ha[o2] - 0.08) * v
								local lA = V3(la[1], la[2], la[3])
								if inWedge(A, lA, -0.02) then
									local q = Bp.CFrame:PointToObjectSpace(A.CFrame:PointToWorldSpace(lA))
									local lb = { q.X, q.Y, q.Z }
									local p1, p2 = fb[1] % 3 + 1, (fb[1] + 1) % 3 + 1
									if math.abs(lb[fb[1]] - hb[fb[1]] * fb[2]) < 0.02 and math.abs(lb[p1]) < hb[p1] - 0.05 and math.abs(lb[p2]) < hb[p2] - 0.05 and inWedge(Bp, q, -0.02) then n += 1 end
								end
							end
						end
					end
				end
				if n >= 2 then
					fights += 1
					if fights <= 4 then
						local pa, pb = A.CFrame.Position, Bp.CFrame.Position
						table.insert(out, ("    FACES IN ONE PLANE: %s at (%.1f, %.2f, %.1f) and %s at (%.1f, %.2f, %.1f)"):format(A.Name, pa.X, pa.Y, pa.Z, Bp.Name, pb.X, pb.Y, pb.Z))
					end
				end
			end
		end
		-- (2026-11-22, contract S) TERRAIN OVER A ROAD within 40 of the piece (the levelling must not leave any): a ray grid
		-- every 6 studs over the piece's stretch of road and 40 round it; where a ray meets a part under Map.Roads, the same
		-- ray at the terrain: a point counts when the terrain's top is within 0.25 under that surface or over it
		-- (tools/terrain_over_roads.lua's test)
		local overRoad, overWorst, overAt = 0, -math.huge, nil
		local K = KINDS[m:GetAttribute("Kind")]
		if K then
			local t0 = if K.left > 0 then -(HALF + K.left + 40) else HALF - 40
			for s = K.lo - 40, K.hi + 40, 6 do
				for t = t0, HALF + K.right + 40, 6 do
					local from = q0 + td * s + right * t + Y * 30
					local hitR = workspace:Raycast(from, Y * -45, roadRays)
					if hitR then
						local hitT = workspace:Raycast(from, Y * -45, terrRays)
						if hitT and hitT.Position.Y > hitR.Position.Y - 0.25 then
							overRoad += 1
							if hitT.Position.Y - hitR.Position.Y > overWorst then overWorst, overAt = hitT.Position.Y - hitR.Position.Y, hitR.Position end
						end
					end
				end
			end
		end
		local tagList = {}
		for t, c in tags do table.insert(tagList, t .. " " .. c) end
		table.sort(tagList)
		local ok = loose == 0 and touch == 0 and inLane == 0 and worst <= 0.05 and noSurface == 0 and fights == 0 and overRoad == 0
		if not ok then bad += 1 end
		table.insert(out, 1, ("  %s [%s, %s]: %d parts, %d lights; unanchored %d, CanTouch %d, in the lanes under %d studs %d (+ %d flat boost parts, not solid); %d foot lines, worst step %.3f%s; faces in one plane %d; terrain at or over a road within 40: %d%s; tags: %s%s"):format(
			m.Name, tostring(m:GetAttribute("Kind")), tostring(m:GetAttribute("Style")), #parts, lights, loose, touch, CLEAR, inLane, paint, feet, worst,
			if noSurface > 0 then (" (%d rays met no surface)"):format(noSurface) else "", math.ceil(fights / 2), overRoad,
			if overAt then (" (the worst %+.2f at %.0f, %.1f, %.0f)"):format(overWorst, overAt.X, overAt.Y, overAt.Z) else "",
			table.concat(tagList, ", "), if ok then "" else "   <-- LOOK"))
		allParts += #parts
		allLights += lights
	end
	-- the densest spot: every part and light of the place within 1,024 studs of a piece's middle
	local near, nearL = table.create(#centres, 0), table.create(#centres, 0)
	for _, d in workspace:GetDescendants() do
		local part = d:IsA("BasePart")
		if part or d:IsA("Light") then
			local p = if part then d.CFrame.Position else (if d.Parent and d.Parent:IsA("BasePart") then d.Parent.CFrame.Position else nil)
			if p then
				for i, c in centres do
					if (p - c).Magnitude <= 1024 then
						if part then near[i] += 1 else nearL[i] += 1 end
					end
				end
			end
		end
	end
	local top, topL, at = 0, 0, nil
	for i, c in centres do
		if near[i] > top then top, topL, at = near[i], nearL[i], c end
	end
	table.insert(out, 1, ("CHECKS: %d pieces, %d parts, %d lights in all; pieces to look at: %d; the densest spot (%s): %d parts and %d lights of the whole place within 1,024 studs"):format(
		#centres, allParts, allLights, bad, if at then ("%.0f, %.0f"):format(at.X, at.Z) else "none", top, topL))
	return table.concat(out, "\n")
end
if mode == "check" then
	local f = land and land:FindFirstChild(NAME)
	return if f then runChecks(f) else NAME .. " does not stand"
end

----------------------------------------------------------------------------------------
-- THE PLAN: straight level stretches of the region's ground-level highways (as 61_stuntbays.lua finds them), and on
-- them, kind by kind, the first spot that is 400+ from every junction and every other road, off the road blocks, on
-- level ground, free of everything, 900+ from every other piece and from every stunt bay
-- (2026-11-22, contract S: for a one-sided piece a junction or another road counts on the piece's own side only, under
-- the conditions in try(); the ring roads count, outer side only; ground within the stops' tolerance is levelled)
----------------------------------------------------------------------------------------
local JUNCTION, APART, STEP = 400, 600, 60 -- (APART was 900: with 8 bays standing only one piece found room; the planning session, 2026-11-22)
-- (2026-11-22, contract S) MARGIN = how far past each end of its opening a one-sided piece's own barrier must run
-- unbroken; ACROSS = the least distance along the road from its opening to a junction's mouth or a slip lane's nose on
-- the road's other side; LEVEL = the stops' tolerance and fill (tools/make_stops.py -> 63_stops.lua): ground within
-- `spread` of level, at most `over` over the deck's top and `under` under it is levelled over the piece's footprint (from
-- the deck's edge to the reach + `pad`, along the opening + `pad`) to `to` under the deck's top, `fill` deep, the
-- terrain cleared from `clear` under the deck's top to `air` over it
local MARGIN, ACROSS = 60, 150
-- (the planning session, 2026-11-22: levelled to 2.4 under the deck's top, not 7 (the pieces stand at the deck's level: 7 left 5 studs of
-- air under a wall's backing, a car is 4.4 tall; ground as it lies is taken between 0.02 and 3.2 under), and smaller earthworks than a
-- stop's: 10 uneven, 6 over, 6 under)
local LEVEL = { spread = 10, over = 6, under = 6, to = 2.4, fill = 16, clear = 1.6, air = 40, pad = 8 }
-- (2026-11-22, contract S) a piece on one edge of the road only (the half tube and the corkscrew take both)
local function oneSided(K: any): boolean
	return K.left == 0 and not K.over
end
local terr = RaycastParams.new()
terr.FilterType = Enum.RaycastFilterType.Include
terr.FilterDescendantsInstances = { workspace.Terrain }
terr.IgnoreWater = true
-- (2026-11-22, contract S: also the terrain's material there, for the levelling)
local function ground(x: number, z: number): (number, EnumItem?)
	local hit = workspace:Raycast(V3(x, 700, z), V3(0, -1400, 0), terr)
	if hit then return hit.Position.Y, hit.Material end
	return -99, nil
end
local function flat(p: Vector3): Vector3
	return V3(p.X, 0, p.Z)
end
local function family(name: string): string
	return (string.gsub(name, "Stub[01]$", ""))
end
-- the junctions: each highway's two ends and every mouth in its barrier; the other roads: every chain's segments.
-- (2026-11-22, contract S) each junction is { p, away, half, fam, isEnd }: `away` = the flat direction the meeting road
-- leaves the highway in (a mouth's side; a zero vector = both sides), `half` = its mouth's half length along the road.
-- A highway's own end is a junction on both sides of that highway (isEnd); a closed chain (a ring road) has no end.
local junctions, segs, firstOf, lastOf = {}, {}, {}, {}
for _, ch in W.Chains do
	local fam = family(ch.name)
	for i = 2, #ch.pts do table.insert(segs, { a = flat(ch.pts[i - 1]), b = flat(ch.pts[i]), fam = fam }) end
	if ch.kind == "highway" then
		if not ch.closed then
			local n, half = #ch.pts, (ch.width or 2 * HALF) / 2 + 10
			firstOf[fam] = firstOf[fam] or { p = flat(ch.pts[1]), away = (flat(ch.pts[2]) - flat(ch.pts[1])).Unit, half = half, fam = fam, isEnd = true }
			lastOf[fam] = { p = flat(ch.pts[n]), away = (flat(ch.pts[n - 1]) - flat(ch.pts[n])).Unit, half = half, fam = fam, isEnd = true }
		end
		for _, mo in ch.mouths or {} do
			if mo.i then
				local i = mo.i
				local d = (flat(ch.pts[math.min(i + 1, #ch.pts)]) - flat(ch.pts[math.max(i - 1, 1)])).Unit
				table.insert(junctions, { p = flat(ch.pts[i]), away = V3(-d.Z, 0, d.X) * (mo.side or 0), half = mo.half or HALF, fam = fam })
			end
		end
	end
end
for _, j in firstOf do table.insert(junctions, j) end
for _, j in lastOf do table.insert(junctions, j) end
-- (2026-11-22, contract S) which side of a stretch a junction lies on: 1 = the right of the stretch's own direction,
-- -1 = its left, 0 = both (a mouth of no side, the stretch's own highway's end, a road meeting it end on)
local function sideOf(j: any, st: any): number
	if j.isEnd and j.fam == family(st.ch.name) then return 0 end
	local d = j.away:Dot(V3(-st.dir.Z, 0, st.dir.X))
	return if d > 0.5 then 1 elseif d < -0.5 then -1 else 0
end
-- (2026-11-22, contract S) THE RING ROADS: a closed highway, or one with a district (the cities' ring roads), and the
-- middle of the city it rings: its outline's centroid (a closed chain), else the middle of its district's grid box
local function ringMiddle(ch: any): Vector3?
	if ch.closed then
		local pts, A2, cx, cz = ch.pts, 0, 0, 0
		for i = 1, #pts do
			local a, b = pts[i], pts[i % #pts + 1]
			local cr = a.X * b.Z - b.X * a.Z
			A2 += cr
			cx += (a.X + b.X) * cr
			cz += (a.Z + b.Z) * cr
		end
		return if math.abs(A2) > 1 then V3(cx / (3 * A2), 0, cz / (3 * A2)) else nil
	end
	for _, g in W.Grids or {} do
		if g.district == ch.district and g.box then return V3((g.box[1] + g.box[3]) / 2, 0, (g.box[2] + g.box[4]) / 2) end
	end
	return nil
end
local function segDist(a: Vector3, b: Vector3, p: Vector3): number
	local ab = b - a
	local u = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	return (a + ab * u - p).Magnitude
end
-- the least distance between two flat segments (their ends against each other: they never cross here by more than
-- the margin asked)
local function segSeg(a: Vector3, b: Vector3, c: Vector3, d: Vector3): number
	return math.min(segDist(a, b, c), segDist(a, b, d), segDist(c, d, a), segDist(c, d, b))
end
local blocks = {}
local rb = land and land:FindFirstChild("RoadBlocks")
for _, b in (if rb then rb:GetChildren() else {}) do
	if b:IsA("BasePart") then table.insert(blocks, b.CFrame.Position) end
end
-- (61_stuntbays.lua's rule: a block west of the old map closes everything west of it, one east of it everything east)
local function closed(x: number, z: number): boolean
	for _, b in blocks do
		if b.X < 0 and x < b.X + 200 then return true end
		if b.X > 0 and x > b.X - 200 and math.abs(z - b.Z) < 900 then return true end
	end
	return false
end
-- the stunt bays that stand: each one's middle, from its Apron parts
local bays = {}
-- (and the roadside stops of 63_stops.lua: the same road work, so the same distance; added by the planning session)
local bayKids = {}
for _, n in { "StuntBays", "Stops" } do
	local r = land and land:FindFirstChild(n .. tostring(W.tag))
	for _, f in (if r then r:GetChildren() else {}) do table.insert(bayKids, f) end
end
for _, f in bayKids do
	local sum, n = Vector3.zero, 0
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Apron" then
			sum += d.CFrame.Position
			n += 1
		end
	end
	if n > 0 then table.insert(bays, flat(sum / n)) end
end
-- the boost pads other builders laid on the decks (59_fun.lua): a ribbon's own row keeps 150 from them
local pads = {}
for _, f in (if land then land:GetChildren() else {}) do
	if string.find(f.Name, "^Fun") then
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "BoostPad" then table.insert(pads, flat(d.CFrame.Position)) end
		end
	end
end
-- (2026-11-22, contract S) WHAT STANDS of the roads, read once: each highway family's barrier pieces (its own folders
-- under the region's roads; the trimmed copies 61, 63 and the slip roads' builder laid are among them) and the slip
-- roads' noses (Map.Roads.SlipRoads: the barrier across a meeting road's old mouth)
local barriersOf = {}
for _, f in roadsRoot:GetChildren() do
	local fam = family(f.Name)
	for _, d in f:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Barrier" then
			barriersOf[fam] = barriersOf[fam] or {}
			table.insert(barriersOf[fam], d)
		end
	end
end
local noses = {}
local slipF = map.Roads:FindFirstChild("SlipRoads")
for _, d in (if slipF then slipF:GetDescendants() else {}) do
	if d:IsA("BasePart") and d.Name == "SlipNose" then table.insert(noses, d) end
end
-- (2026-11-22, contract S) does the barrier on `right`'s side of a stretch run unbroken from s0 to s1 (studs along the
-- stretch from its start)? (a gap of more than a stud between two pieces is an opening; pieces askew to the road are
-- not counted.) Returns, when not, where the first opening begins.
local function unbroken(st: any, right: Vector3, s0: number, s1: number): (boolean, number)
	local A = flat(st.a)
	local runs = {}
	for _, p in barriersOf[family(st.ch.name)] or {} do
		local rel = flat(p.CFrame.Position) - A
		local t = rel:Dot(right)
		local along = math.abs(flat(p.CFrame.LookVector):Dot(st.dir))
		if t > HALF - 2 and t < HALF + 4 and along > 0.98 then
			local s, h = rel:Dot(st.dir), p.Size.Z / 2 * along
			if s + h > s0 and s - h < s1 then table.insert(runs, { s - h, s + h }) end
		end
	end
	table.sort(runs, function(a, b) return a[1] < b[1] end)
	local at = s0
	for _, r in runs do
		if r[1] > at + 1 then return false, at end
		at = math.max(at, r[2])
	end
	return at >= s1 - 1, at
end
local stretches = {}
for _, ch in W.Chains do
	local folder = roadsRoot:FindFirstChild(ch.name)
	-- (2026-11-22, contract S) a ring road (closed, or with a district) counts now: st.ring = the middle of its city, and
	-- only one-sided pieces on its outer side stand on it (try)
	local ring = if ch.kind == "highway" and (ch.closed or ch.district) then ringMiddle(ch) else nil
	if ch.kind == "highway" and not ch.raised and (ring or not ch.district) and folder and not string.find(ch.name, "Stub") then
		local i = 1
		while i < #ch.pts do
			local a = ch.pts[i]
			local d0 = (flat(ch.pts[i + 1]) - flat(a)).Unit
			local j = i + 1
			while j < #ch.pts do
				local d1 = (flat(ch.pts[j + 1]) - flat(ch.pts[j])).Unit
				if d1:Dot(d0) < 0.99999 or math.abs(ch.pts[j + 1].Y - ch.pts[j].Y) > 0.01 then break end
				j += 1
			end
			local b = ch.pts[j]
			local len = (flat(b) - flat(a)).Magnitude
			if len >= 500 and math.abs(b.Y - a.Y) < 0.01 then table.insert(stretches, { ch = ch, folder = folder, a = a, dir = d0, len = len, ring = ring }) end
			i = j
		end
	end
end
local plan, notes, why = {}, {}, {}
local function refuse(kind: string, reason: string)
	why[kind] = why[kind] or {}
	why[kind][reason] = (why[kind][reason] or 0) + 1
end
local function try(kind: string, st: any, x0: number, sgn: number): any?
	local K = KINDS[kind]
	local len = K.hi - K.lo
	local one = oneSided(K) -- (2026-11-22, contract S)
	local td, right = st.dir * sgn, V3(-st.dir.Z, 0, st.dir.X) * sgn
	local A = V3(st.a.X, 0, st.a.Z)
	local q0 = A + st.dir * (if sgn > 0 then x0 - K.lo else x0 + len + K.lo)
	local e0, e1 = A + st.dir * x0, A + st.dir * (x0 + len)
	local mid = (e0 + e1) / 2
	-- (2026-11-22, contract S) a ring road: one-sided pieces only, on its outer side
	if st.ring then
		if not one then return refuse(kind, "a ring road (one-sided pieces only)") end
		if (mid - st.ring):Dot(right) <= 0 then return refuse(kind, "the city's side of a ring road") end
	end
	for _, e in { e0, mid, e1 } do
		if closed(e.X, e.Z) then return refuse(kind, "behind a road block") end
		if W.sdf(e.X, e.Z) > -(math.max(K.right, K.left) + 200) then return refuse(kind, "too near the shore") end
	end
	-- (2026-11-22, contract S) a junction within 400 on the piece's own side (or on both sides) refuses it, as before; one
	-- across the road from a ONE-SIDED piece only keeps ACROSS between the piece's opening (s x0 .. x0 + len) and that
	-- junction's mouth. The rest of standing across from one is decided from what stands, below.
	local across = 0
	for _, j in junctions do
		if segDist(e0, e1, j.p) < JUNCTION then
			local side = sideOf(j, st)
			if not one or side == 0 or side == sgn then return refuse(kind, if one then "within 400 of a junction on its side" else "within 400 of a junction") end
			local s = (j.p - A):Dot(st.dir)
			if math.max(s - j.half - (x0 + len), x0 - (s + j.half), 0) < ACROSS then return refuse(kind, "within 150 of a junction's mouth across the road") end
			across += 1
		end
	end
	local fam = family(st.ch.name)
	for _, s in segs do
		if s.fam ~= fam then
			local a, b = s.a, s.b
			if one then
				-- (2026-11-22, contract S) for a one-sided piece only the part of another road on its own side counts (1 or
				-- more off the centre line: a road that meets the highway from the other side ends on that line)
				local ta, tb = (a - A):Dot(right), (b - A):Dot(right)
				if ta < 1 and tb < 1 then continue end
				if ta < 1 then
					a = a + (b - a) * ((1 - ta) / (tb - ta))
				elseif tb < 1 then
					b = b + (a - b) * ((1 - tb) / (ta - tb))
				end
			end
			if segSeg(e0, e1, a, b) < JUNCTION + HALF then return refuse(kind, "within 400 of another road") end
		end
	end
	for _, p in plan do
		if (p.mid - mid).Magnitude < APART then return refuse(kind, "within 900 of another piece") end
	end
	for _, b in bays do
		if (b - mid).Magnitude < APART then return refuse(kind, "within 900 of a stunt bay") end
	end
	if K.over then
		for _, p in pads do
			if segDist(e0, e1, p) < 150 then return refuse(kind, "a boost pad lies on the deck there") end
		end
	end
	local deckTop = st.a.Y + W.TOP
	local fr = frameOf(V3(q0.X, deckTop, q0.Z), td, right, deckTop)
	-- level ground under it, never over the deck's level
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { workspace.Terrain, st.folder }
	for _, f in (if land then land:GetChildren() else {}) do
		if string.find(f.Name, "^Roadside") or f.Name == NAME then table.insert(skip, f) end
	end
	op.FilterDescendantsInstances = skip
	local levels = {} -- (2026-11-22, contract S) the sides to level: { side, reach, lo, hi (against the deck's top), material }
	for _, side in { { 1, K.right }, { -1, K.left } } do
		if side[2] > 0 then
			local lo, hi = math.huge, -math.huge
			for i = 0, 8 do
				for j = 0, 2 do
					local p = e0 + st.dir * (len * i / 8) + right * (side[1] * (HALF + 3 + j * (side[2] - 3) / 2))
					local g = ground(p.X, p.Z)
					lo, hi = math.min(lo, g), math.max(hi, g)
				end
			end
			-- (the box below, from the deck's edge out over the piece's reach)
			local c = mid + right * (side[1] * (HALF + 2 + side[2] / 2)) + Y * (deckTop + 60)
			local wide = side[2] + 8
			if hi - lo > 2.2 or hi > deckTop - 0.02 or lo < deckTop - 3.2 then
				-- (2026-11-22, contract S) NOT LEVEL AS IT LIES: sampled again over the whole footprint (every 40 or less along
				-- the opening + LEVEL.pad, at four places across the reach + LEVEL.pad); within the stops' tolerance it is
				-- levelled when the piece is built, in the material most often met there (water aside), and the box below
				-- reaches over the whole footprint
				local count, best, mat = {}, 0, Enum.Material.Ground
				local foot = side[2] + LEVEL.pad
				local n = math.max(8, math.ceil((len + LEVEL.pad) / 40))
				for i = 0, n do
					for _, d in { 1, foot / 3, 2 * foot / 3, foot } do
						local p = e0 + st.dir * (-LEVEL.pad / 2 + (len + LEVEL.pad) * i / n) + right * (side[1] * (HALF + d))
						local g, m = ground(p.X, p.Z)
						lo, hi = math.min(lo, g), math.max(hi, g)
						if m and m ~= Enum.Material.Water then
							count[m] = (count[m] or 0) + 1
							if count[m] > best then best, mat = count[m], m end
						end
					end
				end
				if hi - lo > LEVEL.spread or hi > deckTop + LEVEL.over or lo < deckTop - LEVEL.under then
					return refuse(kind, "the ground beside the deck is too uneven, high or low to level")
				end
				table.insert(levels, { side = side[1], reach = side[2], lo = lo - deckTop, hi = hi - deckTop, material = mat })
				c = mid + right * (side[1] * (HALF + 4 + side[2] / 2)) + Y * (deckTop + 60)
				wide = side[2] + 12
			end
			if #workspace:GetPartBoundsInBox(CFrame.lookAt(c, c + td), V3(wide, 240, len + 40), op) > 0 then return refuse(kind, "something stands there") end
		end
	end
	if K.over then
		local c = mid + Y * (deckTop + 40)
		if #workspace:GetPartBoundsInBox(CFrame.lookAt(c, c + td), V3(2 * HALF, 60, len), op) > 0 then return refuse(kind, "something stands over the deck") end
	end
	-- no road part but this highway's own within 400 (the old roads the layout does not hold, slip lanes). (2026-11-22,
	-- contract S) For a one-sided piece: on its own side only (from 1 off the centre line out to 400 past the deck's
	-- edge, 400 past each end of its opening: so nothing of another road, slip lanes, noses, a joining deck, lies on its
	-- side within its span and 60 beyond its reach); and to stand there at all its own barrier runs unbroken over its
	-- opening + MARGIN at each end, and every slip lane's nose across the road keeps ACROSS from its opening.
	local inc = OverlapParams.new()
	inc.FilterType = Enum.RaycastFilterType.Include
	inc.FilterDescendantsInstances = { map.Roads }
	local boxCF, boxSize = CFrame.lookAt(mid + Y * deckTop, mid + Y * deckTop + td), V3(2 * (JUNCTION + HALF), 80, len + 2 * JUNCTION)
	if one then
		local c = mid + right * (1 + (HALF + JUNCTION - 1) / 2) + Y * deckTop
		boxCF, boxSize = CFrame.lookAt(c, c + td), V3(HALF + JUNCTION - 1, 80, len + 2 * JUNCTION)
	end
	for _, d in workspace:GetPartBoundsInBox(boxCF, boxSize, inc) do
		local own = d:FindFirstAncestorWhichIsA("Folder")
		while own and own.Parent ~= roadsRoot and own ~= roadsRoot do own = own.Parent end
		if not (own and own.Parent == roadsRoot and family(own.Name) == fam) then return refuse(kind, if one then "a road part of another road on its side within 400" else "a road part of another road within 400") end
	end
	if one then
		if not unbroken(st, right, x0 - MARGIN, x0 + len + MARGIN) then return refuse(kind, "its own barrier is not whole over the opening + 60") end
		for _, p in noses do
			local rel = flat(p.CFrame.Position) - A
			local t = rel:Dot(right)
			local along = math.abs(flat(p.CFrame.LookVector):Dot(st.dir))
			if t < -1 and t > -(HALF + 10) and along > 0.98 then
				local s, h = rel:Dot(st.dir), p.Size.Z / 2 * along
				if math.max(s - h - (x0 + len), x0 - (s + h), 0) < ACROSS then return refuse(kind, "within 150 of a slip lane's nose across the road") end
			end
		end
	end
	return { kind = kind, K = K, st = st, fr = fr, mid = mid, sgn = sgn, x0 = x0, style = styleAt(mid.X + right.X * (HALF + 60), mid.Z + right.Z * (HALF + 60)),
		-- (2026-11-22, contract S) for the levelling and the notes
		len = len, A = A, right = right, levels = levels, across = across }
end
for pass = 1, 2 do
	for ki, kind in ORDER do
		local K = KINDS[kind]
		if K.want >= pass and #stretches > 0 then
			local found = nil
			local len = K.hi - K.lo
			for n = 0, #stretches - 1 do
				local st = stretches[(n + ki * 3 + pass * 2) % #stretches + 1]
				local x0 = 20
				while not found and x0 + len <= st.len - 20 do
					for _, sgn in (if (ki + pass) % 2 == 0 then { 1, -1 } else { -1, 1 }) do
						found = found or try(kind, st, x0, sgn)
					end
					x0 += STEP
				end
				if found then break end
			end
			if found then
				found.name = ("%s_%d"):format(kind, pass)
				table.insert(plan, found)
				-- (2026-11-22, contract S) and whether it stands across the road from a junction, and what it levels
				local extra = {}
				if found.across > 0 then table.insert(extra, ("across the road from %d junction%s"):format(found.across, if found.across == 1 then "" else "s")) end
				if found.st.ring then table.insert(extra, "on the ring road's outer side") end
				for _, lv in found.levels do
					table.insert(extra, ("LEVELS its %s side: ground %+.1f .. %+.1f of the deck's top, to %.0f under it in %s: cuts up to %.1f, fills up to %.1f"):format(
						if lv.side == 1 then "right" else "left", lv.lo, lv.hi, LEVEL.to, lv.material.Name, math.max(0, lv.hi + LEVEL.to), math.max(0, -LEVEL.to - lv.lo)))
				end
				table.insert(notes, ("%s (%s) on the %s at (%.0f, %.0f), heading (%.2f, %.2f), %.0f studs of road from %.0f along its stretch%s"):format(found.name, found.style, found.st.ch.name,
					found.mid.X, found.mid.Z, found.fr.td.X, found.fr.td.Z, len, found.x0, if #extra > 0 then "; " .. table.concat(extra, "; ") else ""))
			else
				local list = {}
				for r, c in why[kind] or {} do table.insert(list, ("%s x%d"):format(r, c)) end
				table.sort(list)
				table.insert(notes, ("NO ROOM for %s number %d (needs %.0f studs of straight road; refused: %s)"):format(kind, pass, len, if #list > 0 then table.concat(list, "; ") else "no stretch long enough"))
			end
			why[kind] = nil
		end
	end
end
-- (2026-11-22, contract S: and how many level ground, the ring roads' stretches, the slip noses known)
local levelled, ringSt = 0, 0
for _, pc in plan do
	if #pc.levels > 0 then levelled += 1 end
end
for _, st in stretches do
	if st.ring then ringSt += 1 end
end
local head = ("%s: %d pieces (%d of them level ground) on %d straight stretches (%d of ring roads; %d junctions, %d stunt bays, %d road blocks, %d slip noses known)\n  %s"):format(
	NAME, #plan, levelled, #stretches, ringSt, #junctions, #bays, #blocks, #noses, table.concat(notes, "\n  "))
if mode == "dry" then return "DRY RUN (nothing built)\n" .. head end

----------------------------------------------------------------------------------------
-- BUILDING
----------------------------------------------------------------------------------------
land = L.folder(map, "MXLand")
local folder = L.folder(land, NAME)
local removedRoot = C.removed(NAME)
local stats = { barriers = 0, lamps = 0, trees = 0, copies = 0 }
-- (2026-11-22, contract S) THE GROUND LEVELLED under a piece, as 63_stops.lua levels a stop's: per side the plan names,
-- a box from the deck's edge out to the reach + LEVEL.pad and along the opening + LEVEL.pad, filled with the material
-- found there from LEVEL.to + LEVEL.fill to LEVEL.to under the deck's top, the terrain cleared from LEVEL.clear under it
-- to LEVEL.air over it. FIRST all of the piece's ground is copied: in lengths of 40 along the road (one box round a
-- diagonal road's whole footprint would copy a square of ground many times its size), each length's cells widened by a
-- cell all round (a fill touches the cells its box only partly covers), each kept as a TerrainRegion in
-- MXRemoved.RoadStunts<tag> with attributes Corner (its first cell) and MXOrder (the order of copying: "undo" pastes
-- the last first).
local Tn = workspace.Terrain
local function levelGround(pc: any)
	local top = pc.fr.top
	local boxes = {}
	for _, lv in pc.levels do
		local L = pc.right * lv.side
		local w = lv.reach + LEVEL.pad
		local sA, sB = pc.x0 - LEVEL.pad / 2, pc.x0 + pc.len + LEVEL.pad / 2
		local s = sA
		while s < sB - 0.01 do
			local s1 = math.min(s + 40, sB)
			local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
			for _, ss in { s, s1 } do
				for _, tt in { HALF, HALF + w } do
					local p = pc.A + pc.st.dir * ss + L * tt
					minX, maxX, minZ, maxZ = math.min(minX, p.X), math.max(maxX, p.X), math.min(minZ, p.Z), math.max(maxZ, p.Z)
				end
			end
			local c0 = Vector3int16.new(math.floor(minX / 4) - 1, math.floor((top - LEVEL.to - LEVEL.fill) / 4) - 1, math.floor(minZ / 4) - 1)
			local c1 = Vector3int16.new(math.floor(maxX / 4) + 1, math.floor((top + LEVEL.air) / 4) + 1, math.floor(maxZ / 4) + 1)
			local tr = Tn:CopyRegion(Region3int16.new(c0, c1))
			stats.copies += 1
			tr.Name = ("Terrain_%s_%02d"):format(pc.name, stats.copies)
			tr:SetAttribute("Corner", V3(c0.X, c0.Y, c0.Z))
			tr:SetAttribute("MXOrder", stats.copies)
			tr.Parent = removedRoot
			s = s1
		end
		table.insert(boxes, { L = L, w = w, sA = sA, sB = sB, material = lv.material })
	end
	for _, b in boxes do
		local c = pc.A + pc.st.dir * ((b.sA + b.sB) / 2) + b.L * (HALF + b.w / 2)
		local function at(y: number): CFrame
			return CFrame.lookAt(V3(c.X, y, c.Z), V3(c.X, y, c.Z) + pc.st.dir)
		end
		Tn:FillBlock(at(top - LEVEL.to - LEVEL.fill / 2), V3(b.w, LEVEL.fill, b.sB - b.sA), b.material)
		Tn:FillBlock(at(top + (LEVEL.air - LEVEL.clear) / 2), V3(b.w, LEVEL.air + LEVEL.clear, b.sB - b.sA), Enum.Material.Air)
	end
end
for _, pc in plan do
	local K, st = pc.K, pc.st
	local m = Instance.new("Model")
	m.Name = pc.name
	m:SetAttribute("MX", true)
	m:SetAttribute("Kind", pc.kind)
	m:SetAttribute("Style", pc.style)
	m:SetAttribute("Origin", pc.fr.q0)
	m:SetAttribute("Travel", pc.fr.td)
	m:SetAttribute("Right", pc.fr.right)
	m:SetAttribute("Centre", V3(pc.mid.X, pc.fr.top, pc.mid.Z))
	local feet = 0
	local B = { fr = pc.fr, model = m, st = STYLES[pc.style] }
	function B.foot(_: Instance, a: Vector3, b: Vector3, toward: Vector3)
		feet += 1
		m:SetAttribute("Foot" .. feet .. "A", a)
		m:SetAttribute("Foot" .. feet .. "B", b)
		m:SetAttribute("Foot" .. feet .. "To", toward)
	end
	-- the highway's barrier on fr's right side opened from sA to sB (the piece kept, trimmed copies laid); its lamps
	-- there and the roadside trees in the piece's reach make way
	function B.open(fr: any, sA: number, sB: number)
		for _, d in st.folder:GetChildren() do
			local pos = if d:IsA("BasePart") then d.CFrame.Position elseif d:IsA("Model") then d:GetPivot().Position else nil
			if pos then
				local s, t = fr.local3(pos)
				if d:IsA("BasePart") and d.Name == "Barrier" and t > HALF - 2 and t < HALF + 4 then
					local half = d.Size.Z / 2
					local a, b = s - half, s + half
					if b > sA and a < sB then
						for _, keep in { { a, math.min(b, sA) }, { math.max(a, sB), b } } do
							if keep[2] - keep[1] > 1 then
								local c = d:Clone()
								c.Size = V3(d.Size.X, d.Size.Y, keep[2] - keep[1])
								c.CFrame = d.CFrame + fr.td * ((keep[1] + keep[2]) / 2 - s)
								c:SetAttribute("MXBay", nil)
								c:SetAttribute("MXRS", true)
								c.Parent = d.Parent
							end
						end
						if d:GetAttribute("MXRS") then d:Destroy() else
							d:SetAttribute("MXChain", st.ch.name)
							d.Parent = removedRoot
							stats.barriers += 1
						end
					end
				elseif d:IsA("Model") and s > sA - 10 and s < sB + 10 and ((t > HALF - 2 and t < HALF + K.right + 10) or (K.over and math.abs(t) < HALF + 12)) then
					d:SetAttribute("MXChain", st.ch.name)
					d.Parent = removedRoot
					stats.lamps += 1
				end
			end
		end
		for _, rf in land:GetChildren() do
			if string.find(rf.Name, "^Roadside") then
				for _, tr in rf:GetChildren() do
					if not tr:IsA("PVInstance") then continue end
					local s, t = fr.local3(tr:GetPivot().Position)
					if s > sA - 12 and s < sB + 12 and t > 0 and t < HALF + K.right + 16 then
						tr:SetAttribute("MXFrom", rf.Name)
						tr.Parent = removedRoot
						stats.trees += 1
					end
				end
			end
		end
	end
	-- (2026-11-22, contract S) the ground first, where the plan levels it
	if #pc.levels > 0 then
		levelGround(pc)
		m:SetAttribute("Levelled", #pc.levels)
	end
	K.build(B)
	m.Parent = folder
end
C.waypoint("MX road stunts " .. NAME)
return ("%s\nbuilt; %d barrier pieces opened, %d lamps and %d roadside trees made way, %d boxes of terrain copied before levelling (kept in ServerStorage.MXRemoved.%s)\n%s"):format(
	head, stats.barriers, stats.lamps, stats.trees, stats.copies, NAME, runChecks(folder))
