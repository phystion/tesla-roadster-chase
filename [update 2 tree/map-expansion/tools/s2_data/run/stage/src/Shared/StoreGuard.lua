--!strict
--[[
	StoreGuard: the shop guard's numbers and his pure maths (STORES 2, 2026-11-23, contract S1). User (2026-11-23, after
	playing the Downtown store): "theres a security guard walking around with a light in hand, if he sees you with a
	stolen item he chases you, picks you up like a police man and then makes you return the items".

	Data + pure functions on a SHOP (a row of Shared/StoreShops: the room, its blocks, its items, his round), all in the
	shop's own frame: u across the shop, d into it from the sidewalk's inner edge (Shared/BankHeist's frame of the store),
	angles in degrees, 0 = +u, 90 = +d. No Instance is touched here (STORES 3 2026-11-24: but for StoreGuard.newPatch, the
	lit patch's one part, which only the client and the preview tool call): the server (Services/StoreGuardService), every client
	(Controllers/StoreGuardController) and the checks ([update 2 tree/map-expansion/tools/s1_*.luau, with Lune) call the same
	functions, so what he sees, where he walks and the lit patch a player reads him by can never drift apart. The Python
	these were first written in, with the scripted thieves: [update 2 tree/map-expansion/tools/s1_data/s1_sim.py (the check
	s1_guard_check.luau holds this file to its numbers).

	HIS ROUND is a closed line of waypoints. One he passes is rounded (Rules.Fillet); one with `look` is a STOP: he turns
	on the spot to each heading in turn and holds it, then turns to the way on. StoreGuard.pose(shop, t) is a pure
	function of the clock: while he patrols nothing is sent at all (server and clients read GetServerTimeNow less the
	store's own offset). The torch swings Rules.SweepAmp either side of his way as he walks.

	WHAT HE SEES: a cone from his place (Rules.Range long, Rules.HalfAngle either side of the torch) and Rules.Near all
	round him, always with a clear line over the shop's own blocks: a block Rules.Tall or taller stops it, a lower one
	(a counter, a case) does not; the walls bound the room. A body whose feet are Rules.HighFeet over the floor (on a
	shelf, at the top of a jump) is seen over shelves. In a chase a clear line within Rules.ChaseSight is enough.

	WHOSE: every number here is the S1 agent's proposal (reports/S1_design.md, shown to the user as S1_plan.png); the
	ideas (a guard with a light, he chases a carrier, picks them up, the items go back) are the user's.
]]

local StoreGuard = {}

StoreGuard.Rules = {
	Walk = 6, -- studs/s on his round (the game's pedestrians walk 7)
	Run = 21, -- studs/s in a chase (a player runs 16; the officers 15 .. 30)
	Carry = 12, -- studs/s with a player over his shoulder
	TurnRate = 150, -- degrees/s at a stop
	Fillet = 2, -- studs: the corners of his round are rounded this much
	Range = 26, -- studs: the torch's cone
	HalfAngle = 32, -- degrees either side of where the torch points
	SweepAmp = 20, -- degrees: the torch swings this far either side of his way as he walks ...
	SweepPeriod = 3.2, -- ... there and back in this many seconds (never at a stop)
	Near = 5, -- studs: all round him, with a clear line
	Tall = 6.5, -- a block this tall or taller hides a body and stops his sight
	HighFeet = 4.5, -- feet this far over the floor are seen over shelves
	Notice = 0.6, -- s in his sight (while carrying) before the "!"
	Drain = 1.2, -- s for a full meter to empty once out of sight
	Alert = 0.5, -- s the "!" stands before he runs
	ChaseSight = 45, -- studs: in a chase a clear line is enough, whichever way he faces
	Lost = 3, -- s without a clear line before he gives up
	Reach = 3.5, -- studs (flat) to grab
	ReachUp = 9, -- a body up to this far over his feet is still caught (no shelf top is safe)
	-- studs (flat) to grab a body whose feet are HighFeet up (standing on a shelf, the ski rack, the cage's roof): he
	-- pulls them down from the aisle beside it. The widest top's middle is 7.7 from the nearest spot he can stand at.
	ReachHigh = 9,
	Grab = 0.6, -- s to lift the player onto his shoulder
	PutDown = 0.5, -- s to set them down
	PutDownD = -2, -- where: on the sidewalk, this d (the shop's box starts at d 2)
	PorchD = 1.2, -- how far out he goes himself: the apron (P: he never passes the porch)
	ServerNear = 120, -- studs from a store's frame: the server steps its guard only with a player this near
	Behind = 0.12, -- s: clients draw a guard who is not on his round this far behind the server's reports
	Body = 1.0, -- studs: a walking body's half width against walls and blocks (0.9 + 0.1 to spare)
	Tall7 = 7.06, -- his height (the game's people: Robloxian 2.0 x 1.3)
	Scale = 1.3,
	LightRange = 12, -- studs: the one real SpotLight in his hand, at most (shortened to the nearest outer wall)
	-- STORES 3 2026-11-24 BEGIN (contract S2; the user: "the light looks very strange should be one solid light part"):
	-- the lit patch on the floor is ONE flat part (StoreGuard.newPatch), its outline his sight cut by shelves and walls
	FanRays = 24, -- the patch's outline: FanRays + 1 rim points across the cone, each cut where his sight is (StoreGuard.fan)
	PatchLift = 0.08, -- studs: it lies this far over the floor
	PatchAlpha = 0.55, -- its one transparency (no gradient, no stripes)
	PatchMove = 0.05, -- studs: a rim point is moved only when it moved more than this (he stands still for long stretches)
	-- STORES 3 2026-11-24 ROUND 2: the fallback's WedgeParts are this thick (thin: where two meet, their touching side
	-- faces are 0.01 tall, under a pixel from a few studs off, so no seam line shows through the translucent top)
	PatchThick = 0.01,
	-- STORES 3 2026-11-24 END
}

-- HOW HE LOOKS (Controllers/StoreGuardController builds him as the clerks and the pedestrians are built:
-- Shared/AdminAbuse/CineRig.fromLook on IntroCast's Robloxian 2.0 body). Only items the game already loads: the "Man
-- Face" head and "Pal Hair" of the clerks' lists; `hat` = the officers' "Checkered Cop" cap (Services/ArrestService's
-- HAT_ID; nil = no cap, the dark hair shows). A short-sleeved uniform by colours on the body parts (no shirt to load):
-- torso and upper arms `suit`, lower arms and hands `skin`, legs `legs`.
StoreGuard.Look = {
	head = 10725826963, -- Man Face
	hair = 63690008, -- Pal Hair (short, black)
	hat = 22588878, -- Checkered Cop (the officers'); set to nil if it sits wrong on this head
	skin = Color3.fromRGB(208, 152, 114),
	suit = Color3.fromRGB(150, 186, 226), -- a light blue shirt (the police are navy)
	legs = Color3.fromRGB(30, 32, 40),
	torch = "Flashlight2", -- ReplicatedStorage.RoadsterAssets.StoreProps.<this> (the builder's mode "assets" puts it there)
}

local R = StoreGuard.Rules
local INF = math.huge

local function wrap(a: number): number
	return (a + 180) % 360 - 180
end
StoreGuard.wrap = wrap

---------------------------------------------------------------------------------------------------------------------
-- HIS ROUND
---------------------------------------------------------------------------------------------------------------------
-- The round compiled once per shop: a list of pieces { kind = "line" | "arc" | "turn" | "hold", dur, ... }, the times
-- they end at, the whole period and the studs walked.
function StoreGuard.patrol(shop: any): any
	if shop._patrol then
		return shop._patrol
	end
	local route = shop.route
	local n = #route
	local prims: { any } = {}
	local cut: { any } = table.create(n)
	for i = 1, n do
		local p0, p1, p2 = route[(i - 2) % n + 1], route[i], route[i % n + 1]
		local ax, ay, bx, by = p1.u - p0.u, p1.d - p0.d, p2.u - p1.u, p2.d - p1.d
		local la, lb = math.sqrt(ax * ax + ay * ay), math.sqrt(bx * bx + by * by)
		cut[i] = { 0, 0, 0 }
		if p1.look == nil then
			local turn = wrap(math.deg(math.atan2(by, bx)) - math.deg(math.atan2(ay, ax)))
			local phi = math.rad(math.abs(turn))
			if phi >= 1e-3 then
				local r = R.Fillet
				local t = r * math.tan(phi / 2)
				local lim = 0.45 * math.min(la, lb)
				if t > lim then
					t = lim
					r = t / math.tan(phi / 2)
				end
				cut[i] = { t, r, turn }
			end
		end
	end
	for i = 1, n do
		local w, nx = route[i], route[i % n + 1]
		local sx, sy = nx.u - w.u, nx.d - w.d
		local L = math.sqrt(sx * sx + sy * sy)
		local dx, dy = sx / L, sy / L
		local hd = math.deg(math.atan2(dy, dx))
		if w.look ~= nil then
			-- a stop: turn to each look, hold, then turn to the way on
			local pin = route[(i - 2) % n + 1]
			local h = math.deg(math.atan2(w.d - pin.d, w.u - pin.u))
			for _, lk in w.look do
				local dh = wrap(lk[1] - h)
				if math.abs(dh) > 1e-6 then
					prims[#prims + 1] = { kind = "turn", dur = math.abs(dh) / R.TurnRate, u = w.u, d = w.d, h = h, dh = dh }
				end
				h += dh
				if lk[2] > 0 then
					prims[#prims + 1] = { kind = "hold", dur = lk[2], u = w.u, d = w.d, h = h }
				end
			end
			local dh = wrap(hd - h)
			if math.abs(dh) > 1e-6 then
				prims[#prims + 1] = { kind = "turn", dur = math.abs(dh) / R.TurnRate, u = w.u, d = w.d, h = h, dh = dh }
			end
		end
		local t0 = cut[i][1]
		local c1 = cut[i % n + 1]
		local t1, r1, dphi = c1[1], c1[2], c1[3]
		local a0u, a0d = w.u + dx * t0, w.d + dy * t0
		local a1u, a1d = nx.u - dx * t1, nx.d - dy * t1
		local ll = math.sqrt((a1u - a0u) ^ 2 + (a1d - a0d) ^ 2)
		if ll > 1e-9 then
			prims[#prims + 1] = { kind = "line", dur = ll / R.Walk, u = a0u, d = a0d, dx = dx, dy = dy, h = hd }
		end
		if t1 > 0 then
			-- the fillet at the next waypoint: an arc from heading hd to hd + dphi
			local sgn = if dphi > 0 then 1 else -1
			prims[#prims + 1] = { kind = "arc", dur = r1 * math.rad(math.abs(dphi)) / R.Walk, cu = a1u - dy * sgn * r1, cd = a1d + dx * sgn * r1, r = r1, h = hd, dphi = dphi, sgn = sgn }
		end
	end
	local ends: { number } = table.create(#prims)
	local total, length = 0, 0
	for k, p in prims do
		total += p.dur
		ends[k] = total
		if p.kind == "line" or p.kind == "arc" then
			length += p.dur * R.Walk
		end
	end
	local out = { prims = prims, ends = ends, period = total, length = length }
	shop._patrol = out
	return out
end

-- Where he is on his round at clock t (s since the round's start; any number): u, d, the way he faces, walking?
-- (the torch's swing is not in it: StoreGuard.pose)
function StoreGuard.pose0(shop: any, t: number): (number, number, number, boolean)
	local P = StoreGuard.patrol(shop)
	t = t % P.period
	local ends = P.ends
	-- the first piece that ends after t
	local lo, hi = 1, #ends
	while lo < hi do
		local mid = (lo + hi) // 2
		if ends[mid] > t then
			hi = mid
		else
			lo = mid + 1
		end
	end
	local p = P.prims[lo]
	local lt = t - (if lo > 1 then ends[lo - 1] else 0)
	if p.kind == "line" then
		return p.u + p.dx * R.Walk * lt, p.d + p.dy * R.Walk * lt, p.h, true
	elseif p.kind == "arc" then
		local f = if p.dur > 0 then lt / p.dur else 1
		local h = p.h + p.dphi * f
		local hr = math.rad(h)
		return p.cu + math.sin(hr) * p.sgn * p.r, p.cd - math.cos(hr) * p.sgn * p.r, h, true
	elseif p.kind == "turn" then
		local f = if p.dur > 0 then lt / p.dur else 1
		return p.u, p.d, p.h + p.dh * f, false
	end
	return p.u, p.d, p.h, false
end

-- The same with the torch's swing: the heading is where the torch points (what he sees along).
function StoreGuard.pose(shop: any, t: number): (number, number, number, boolean)
	local u, d, h, walking = StoreGuard.pose0(shop, t)
	if walking and R.SweepAmp ~= 0 then
		local P = StoreGuard.patrol(shop)
		h += R.SweepAmp * math.sin(2 * math.pi * (t % P.period) / R.SweepPeriod)
	end
	return u, d, h, walking
end

-- The moment of his round nearest to (u, d) while he walks (s since the round's start), and how far that is.
function StoreGuard.nearestOnRound(shop: any, u: number, d: number): (number, number)
	local P = StoreGuard.patrol(shop)
	local best, bestT = INF, 0
	local t = 0
	while t < P.period do
		local gu, gd, _, walking = StoreGuard.pose0(shop, t)
		if walking then
			local dist = (gu - u) ^ 2 + (gd - d) ^ 2
			if dist < best then
				best, bestT = dist, t
			end
		end
		t += 0.1
	end
	return bestT, math.sqrt(best)
end

---------------------------------------------------------------------------------------------------------------------
-- WHAT HE SEES
---------------------------------------------------------------------------------------------------------------------
local function tallOf(shop: any): { any }
	local tall = shop._tall
	if not tall then
		tall = {}
		for _, b in shop.blocks do
			if b.h >= R.Tall then
				tall[#tall + 1] = b
			end
		end
		shop._tall = tall
	end
	return tall
end

-- A clear line from (au, ad) to (bu, bd): no tall block crossed.
function StoreGuard.los(shop: any, au: number, ad: number, bu: number, bd: number): boolean
	local dx, dy = bu - au, bd - ad
	for _, b in tallOf(shop) do
		local tx0, tx1, ty0, ty1
		if dx ~= 0 then
			tx0, tx1 = (b.u0 - au) / dx, (b.u1 - au) / dx
		else
			tx0, tx1 = (if au > b.u0 and au < b.u1 then -INF else INF), INF
		end
		if dy ~= 0 then
			ty0, ty1 = (b.d0 - ad) / dy, (b.d1 - ad) / dy
		else
			ty0, ty1 = (if ad > b.d0 and ad < b.d1 then -INF else INF), INF
		end
		local tmin = math.max(math.min(tx0, tx1), math.min(ty0, ty1))
		local tmax = math.min(math.max(tx0, tx1), math.max(ty0, ty1))
		if tmax > tmin + 1e-9 and tmax > 1e-9 and tmin < 1 - 1e-9 then
			return false
		end
	end
	return true
end

-- Does the guard at (gu, gd) with the torch along `heading` see a body at (pu, pd)? high = its feet are Rules.HighFeet
-- over the floor (seen over shelves); chase = he is in a chase (a clear line within ChaseSight, any way he faces).
function StoreGuard.seen(shop: any, gu: number, gd: number, heading: number, pu: number, pd: number, high: boolean?, chase: boolean?): boolean
	local dx, dy = pu - gu, pd - gd
	local dist = math.sqrt(dx * dx + dy * dy)
	local inside: boolean
	if chase then
		inside = dist <= R.ChaseSight
	else
		local off = math.abs(wrap(math.deg(math.atan2(dy, dx)) - heading))
		inside = (dist <= R.Range and off <= R.HalfAngle) or dist <= R.Near
	end
	if not inside then
		return false
	end
	return high == true or StoreGuard.los(shop, gu, gd, pu, pd)
end

-- How far a ray from (gu, gd) along `angle` (degrees) goes before the room's wall or, unless wallsOnly, the first tall
-- block: at most `range` (Rules.Range if left out).
function StoreGuard.ray(shop: any, gu: number, gd: number, angle: number, wallsOnly: boolean?, range: number?): number
	local U, d0, D = shop.U, shop.d0, shop.D
	local a = math.rad(angle)
	local dx, dy = math.cos(a), math.sin(a)
	local t = range or R.Range
	if dx > 1e-9 then
		t = math.min(t, (U - gu) / dx)
	elseif dx < -1e-9 then
		t = math.min(t, (-U - gu) / dx)
	end
	if dy > 1e-9 then
		t = math.min(t, (D - gd) / dy)
	elseif dy < -1e-9 then
		t = math.min(t, (d0 - gd) / dy)
	end
	if wallsOnly then
		return math.max(t, 0)
	end
	for _, b in tallOf(shop) do
		local tx0, tx1, ty0, ty1
		if math.abs(dx) > 1e-9 then
			tx0, tx1 = (b.u0 - gu) / dx, (b.u1 - gu) / dx
		elseif gu > b.u0 and gu < b.u1 then
			tx0, tx1 = -INF, INF
		else
			tx0, tx1 = INF, INF
		end
		if math.abs(dy) > 1e-9 then
			ty0, ty1 = (b.d0 - gd) / dy, (b.d1 - gd) / dy
		elseif gd > b.d0 and gd < b.d1 then
			ty0, ty1 = -INF, INF
		else
			ty0, ty1 = INF, INF
		end
		local tmin = math.max(math.min(tx0, tx1), math.min(ty0, ty1))
		local tmax = math.min(math.max(tx0, tx1), math.max(ty0, ty1))
		if tmax > tmin and tmax > 0 and tmin < t then
			t = math.max(tmin, 0)
		end
	end
	return math.max(t, 0)
end

-- The lit patch's outline: n + 1 rays across the cone from heading - HalfAngle to heading + HalfAngle, each cut at the
-- first tall block or wall. Fills `out` with the rays' lengths (out[1] the first) and returns it.
function StoreGuard.fan(shop: any, gu: number, gd: number, heading: number, n: number, out: { number }?): { number }
	local res: { number } = out or table.create(n + 1)
	for k = 0, n do
		res[k + 1] = StoreGuard.ray(shop, gu, gd, heading - R.HalfAngle + 2 * R.HalfAngle * k / n)
	end
	return res
end

-- STORES 3 2026-11-24 BEGIN (contract S2): THE LIT PATCH AS ONE POLYGON. Its outline in the shop's frame: a flat list
-- { u1, d1, u2, d2, ... }: point 1 = his feet (gu, gd), points 2 .. n + 2 = the n + 1 rim points of StoreGuard.fan from
-- heading - HalfAngle to heading + HalfAngle (each ray cut at the first tall block or the wall, so no point lies past a
-- wall). The triangles are StoreGuard.patchTris: (feet, rim k, rim k + 1), every one wound the same way (counter-
-- clockwise seen from above in Roblox's world, so its front faces up; tools/s2_check.luau holds this). Fills `out`.
function StoreGuard.patch(shop: any, gu: number, gd: number, heading: number, n: number, out: { number }?): { number }
	local res: { number } = out or table.create(2 * (n + 2))
	res[1], res[2] = gu, gd
	for k = 0, n do
		local a = heading - R.HalfAngle + 2 * R.HalfAngle * k / n
		local len = StoreGuard.ray(shop, gu, gd, a)
		local r = math.rad(a)
		res[2 * k + 3], res[2 * k + 4] = gu + len * math.cos(r), gd + len * math.sin(r)
	end
	return res
end

-- The patch's n triangles as point numbers of StoreGuard.patch: { { 1, 2, 3 }, { 1, 3, 4 }, ... }
function StoreGuard.patchTris(n: number): { { number } }
	local tris = table.create(n)
	for k = 1, n do
		tris[k] = { 1, k + 1, k + 2 }
	end
	return tris
end

-- STORES 3 2026-11-24 ROUND 2: a triangle (a, b, c) of the plane as right triangles, the way a WedgePart can draw it:
-- the foot F of the altitude onto the LONGEST side splits it in two, each right-angled at F (one, when F falls on a
-- corner: the triangle is right-angled already; none, when it has no area). Each { fx, fy, ux, uy, vx, vy }: F and the
-- far ends of its two legs. The two pieces share the altitude exactly; the longest side's foot always lies on it.
function StoreGuard.rightTris(ax: number, ay: number, bx: number, by: number, cx: number, cy: number): { { number } }
	local ab = (bx - ax) ^ 2 + (by - ay) ^ 2
	local bc = (cx - bx) ^ 2 + (cy - by) ^ 2
	local ca = (ax - cx) ^ 2 + (ay - cy) ^ 2
	local px, py, qx, qy, rx, ry
	if ab >= bc and ab >= ca then
		px, py, qx, qy, rx, ry = ax, ay, bx, by, cx, cy
	elseif bc >= ca then
		px, py, qx, qy, rx, ry = bx, by, cx, cy, ax, ay
	else
		px, py, qx, qy, rx, ry = cx, cy, ax, ay, bx, by
	end
	local out = {}
	local ex, ey = qx - px, qy - py
	local L2 = ex * ex + ey * ey
	if L2 < 1e-10 then
		return out
	end
	local t = math.clamp(((rx - px) * ex + (ry - py) * ey) / L2, 0, 1)
	local fx, fy = px + ex * t, py + ey * t
	local h2 = (rx - fx) ^ 2 + (ry - fy) ^ 2
	if h2 < 1e-8 then
		return out -- (no area)
	end
	if (fx - px) ^ 2 + (fy - py) ^ 2 > 1e-8 then
		out[#out + 1] = { fx, fy, px, py, rx, ry }
	end
	if (fx - qx) ^ 2 + (fy - qy) ^ 2 > 1e-8 then
		out[#out + 1] = { fx, fy, qx, qy, rx, ry }
	end
	return out
end

-- THE PATCH ITSELF (Instances: the client's Controllers/StoreGuardController and the preview tool
-- [update 2 tree/map-expansion/tools/s2_light_preview.lua call it; the server never does). ONE MeshPart whose mesh is
-- the polygon above: an EditableMesh made here (AssetService:CreateEditableMesh), the n + 2 points as vertices, the n
-- triangles, plus two tiny marks at opposite corners of a fixed box (Range + 1 each way, 0.01 up and down) so the
-- mesh's box is centred on his feet and never changes (a MeshPart is centred on its mesh's box; the box is also what
-- the camera culls by), made into one MeshPart by AssetService:CreateMeshPartAsync(Content.fromObject(mesh)). The part
-- stands at his feet turned to the torch's heading: in the open the rim does not move in its frame at all; a rim point
-- is moved (EditableMesh:SetPosition) only when it got longer by more than PatchMove or shorter at all (so none ever
-- stands past a wall); the part's CFrame only when he moved 0.005 or turned. One colour, one transparency
-- (PatchAlpha), SmoothPlastic (never Neon: the game's rule indoors), DoubleSided, anchored, touching / colliding with /
-- queried by nothing, no shadow.
-- FALLBACK (the mesh cannot be made: an API error, e.g. "Enable Mesh / Image APIs" off in a published game, or
-- CreateEditableMesh returning nil because the device's editable memory budget is full): STORES 3 2026-11-24 ROUND 2:
-- THE SAME POLYGON (his feet + the same FanRays + 1 rim points, the same change-only rule) drawn as a fan of
-- WedgeParts: each triangle (feet, rim k, rim k + 1) is StoreGuard.rightTris' one or two right triangles, one WedgePart
-- each, PatchThick thick, top face at PatchLift, so neighbours share their edges exactly and nothing overlaps. One
-- pool of 2 x FanRays WedgeParts made once (one Folder "Light"), the same colour, transparency and material as the
-- mesh; moved with workspace:BulkMoveTo only when he moved or turned; a triangle re-sized only when one of its two rim
-- points moved; a wedge with nothing to draw is parked unseen (Transparency 1) where it was, with no write per frame.
--   local p = StoreGuard.newPatch(parent, color, { sync = true?, wedge = true? })   (sync: build the mesh now, yielding;
--   else in a thread. wedge: the fallback at once, for the preview tool)
--   p:set(o, shop, gu, gd, heading)     o = the shop's frame CFrame; shapes and places it (change-only writes)
--   p:show(on)                          p:destroy()
--   p.kind = "pending" | "mesh" | "wedge", p.why = why it is "wedge", p.rim = rim points drawn (0 when off)
local meshOff: string? = nil -- (this machine refused an EditableMesh once with an error: never asked again)
local Patch = {}
Patch.__index = Patch

local function flatPart(class: string, name: string, color: Color3): BasePart
	local p = Instance.new(class) :: BasePart
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Transparency = 1
	return p
end

function StoreGuard.newPatch(parent: Instance, color: Color3, opts: any?): any
	local n = R.FanRays
	local self = setmetatable({
		kind = "pending", why = nil, n = n, parent = parent, color = color, on = false, dead = false, rim = 0,
		lens = table.create(n + 1, 0), -- (the rim's lengths as last asked for)
		drawn = table.create(n + 1, -1), -- (the lengths the mesh's vertices stand at)
		cf = nil, part = nil, mesh = nil, vids = nil, wedges = nil, fanFolder = nil, last = nil, -- (fanFolder: ROUND 2)
		at = { 0, 0, 0 }, -- (his u, d and the heading the drawn shape was made for)
	}, Patch)
	local function makeMesh()
		local ok, err = pcall(function()
			if meshOff then
				error(meshOff, 0)
			end
			if opts and opts.wedge then
				self.why = "the fallback was asked for (opts.wedge: the preview tool)"
				return
			end
			local AssetService = game:GetService("AssetService")
			local em = AssetService:CreateEditableMesh()
			if not em then
				self.why = "CreateEditableMesh returned nil (the editable memory budget)"
				return
			end
			self.mesh = em
			local up = em:AddNormal(Vector3.yAxis)
			local function tri(a: number, b: number, c: number)
				local f = em:AddTriangle(a, b, c)
				em:SetFaceNormals(f, { up, up, up })
			end
			-- the box's two marks (0.02 across: nothing to see), wound like the patch
			local B = R.Range + 1
			local m1 = em:AddVertex(Vector3.new(-B, -0.01, -B))
			local m1z = em:AddVertex(Vector3.new(-B, -0.01, -B + 0.02))
			tri(m1, m1z, em:AddVertex(Vector3.new(-B + 0.02, -0.01, -B)))
			local m2 = em:AddVertex(Vector3.new(B, 0.01, B))
			tri(m2, em:AddVertex(Vector3.new(B, 0.01, B - 0.02)), em:AddVertex(Vector3.new(B - 0.02, 0.01, B)))
			-- his feet and the rim (at full range to begin with), in the part's frame: X along the heading, a rim point at
			-- angle `al` off it = (len cos al, 0, -len sin al)
			local vids = table.create(n + 2)
			vids[1] = em:AddVertex(Vector3.zero)
			for k = 0, n do
				local al = math.rad(-R.HalfAngle + 2 * R.HalfAngle * k / n)
				vids[k + 2] = em:AddVertex(Vector3.new(R.Range * math.cos(al), 0, -R.Range * math.sin(al)))
				self.drawn[k + 1] = R.Range
			end
			for _, t in StoreGuard.patchTris(n) do
				tri(vids[t[1]], vids[t[2]], vids[t[3]])
			end
			self.vids = vids
			local mp = AssetService:CreateMeshPartAsync(Content.fromObject(em), {
				CollisionFidelity = Enum.CollisionFidelity.Box,
				RenderFidelity = Enum.RenderFidelity.Precise,
			})
			local p = mp :: BasePart
			p.Name = "Light"
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
			p.Material = Enum.Material.SmoothPlastic
			p.Color = color
			p.Transparency = 1
			pcall(function()
				(mp :: any).DoubleSided = true
			end)
			self.part = p
		end)
		if not ok then
			meshOff = meshOff or tostring(err)
			self.why = tostring(err)
		end
		if self.dead then
			self:destroy()
			return
		end
		if self.part then
			self.kind = "mesh"
			self.part.Parent = parent
		else
			if self.mesh then
				pcall(function()
					self.mesh:Destroy()
				end)
				self.mesh = nil
			end
			-- STORES 3 2026-11-24 ROUND 2: the pool, once (two wedges a triangle; drawn lengths unknown: all dirty)
			self.kind = "wedge"
			local folder = Instance.new("Folder")
			folder.Name = "Light"
			local wedges = table.create(2 * n)
			for i = 1, 2 * n do
				local w = flatPart("WedgePart", "W" .. i, color)
				w.Size = Vector3.new(R.PatchThick, 0.05, 0.05)
				w.Parent = folder
				wedges[i] = { part = w, cf = CFrame.identity, active = false, seen = false }
			end
			folder.Parent = parent
			self.fanFolder, self.wedges = folder, wedges
			self.bulkParts, self.bulkCFs = table.create(2 * n), table.create(2 * n)
			for k = 1, n + 1 do
				self.drawn[k] = -1
			end
		end
		local last = self.last
		if last then
			self.last = nil
			self:set(last[1], last[2], last[3], last[4], last[5])
		end
		self:show(self.on, true)
	end
	if opts and opts.sync then
		makeMesh()
	else
		task.spawn(makeMesh)
	end
	return self
end

-- place and shape it: the shop's frame `o`, his feet (gu, gd), the torch's heading
function Patch:set(o: CFrame, shop: any, gu: number, gd: number, heading: number)
	if self.dead then
		return
	end
	if self.kind == "pending" then
		self.last = { o, shop, gu, gd, heading }
		return
	end
	local n = self.n
	local cf = o * CFrame.new(gu, R.PatchLift, -gd) * CFrame.Angles(0, math.rad(heading), 0)
	local was = self.cf
	-- (moved 0.005 or turned 0.0001 rad: 0.003 studs at the cone's end). Not moved: nothing at all is written (the
	-- shape is a pure function of where he stands and faces, and the blocks never move)
	local moved = not was or (was.Position - cf.Position).Magnitude > 0.005 or was.XVector:Cross(cf.XVector).Magnitude > 1e-4
	if not moved then
		return
	end
	self.cf = cf
	local at = self.at
	at[1], at[2], at[3] = gu, gd, heading -- (where the shape drawn was made for: tests)
	StoreGuard.fan(shop, gu, gd, heading, n, self.lens)
	if self.kind == "mesh" then
		local em, vids, drawn = self.mesh, self.vids, self.drawn
		for k = 0, n do
			local len = self.lens[k + 1]
			-- (longer by more than PatchMove, or SHORTER by anything: so no point ever stands past a wall or a shelf)
			if len > drawn[k + 1] + R.PatchMove or len < drawn[k + 1] - 1e-4 then
				drawn[k + 1] = len
				local al = math.rad(-R.HalfAngle + 2 * R.HalfAngle * k / n)
				em:SetPosition(vids[k + 2], Vector3.new(len * math.cos(al), 0, -len * math.sin(al)))
			end
		end
		self.part.CFrame = cf
		self.rim = if self.on then n + 1 else 0
	else
		-- STORES 3 2026-11-24 ROUND 2: the fan of WedgeParts over the same polygon (in the part's frame: x along the
		-- heading, a rim point at `al` off it = (len cos al, 0, -len sin al), as the mesh's vertices)
		local drawn, wedges = self.drawn, self.wedges
		local dirty = self.dirty or {}
		self.dirty = dirty
		table.clear(dirty)
		for k = 0, n do
			local len = self.lens[k + 1]
			if len > drawn[k + 1] + R.PatchMove or len < drawn[k + 1] - 1e-4 then
				drawn[k + 1] = len
				if k >= 1 then
					dirty[k] = true -- (triangle k lies between rim k - 1 and rim k)
				end
				if k < n then
					dirty[k + 1] = true
				end
			end
		end
		local t = R.PatchThick
		local down = Vector3.new(0, -t / 2, 0)
		for j in dirty do
			local a0 = math.rad(-R.HalfAngle + 2 * R.HalfAngle * (j - 1) / n)
			local a1 = math.rad(-R.HalfAngle + 2 * R.HalfAngle * j / n)
			local l0, l1 = drawn[j], drawn[j + 1]
			-- (the plane's coordinates: x, and z as the part's own Z)
			local rt = StoreGuard.rightTris(0, 0, l0 * math.cos(a0), -l0 * math.sin(a0), l1 * math.cos(a1), -l1 * math.sin(a1))
			for s = 1, 2 do
				local w = wedges[2 * j - 2 + s]
				local r = rt[s]
				if r then
					-- a WedgePart's right angle is at its (-Y, +Z) edge, its legs along -Z (to U) and +Y (to V)
					local F = Vector3.new(r[1], 0, r[2])
					local U = Vector3.new(r[3], 0, r[4])
					local V = Vector3.new(r[5], 0, r[6])
					local zl, yl = (F - U).Magnitude, (V - F).Magnitude
					local zv, yv = (F - U) / zl, (V - F) / yl
					w.cf = CFrame.fromMatrix((U + V) / 2 + down, yv:Cross(zv), yv, zv)
					local size = Vector3.new(t, yl, zl)
					if w.part.Size ~= size then
						w.part.Size = size
					end
					w.active = true
				else
					w.active = false
				end
			end
		end
		-- every drawn wedge with him, in one call; the parked ones are left where they are
		local parts, cfs = self.bulkParts, self.bulkCFs
		table.clear(parts)
		table.clear(cfs)
		for _, w in wedges do
			if w.active then
				parts[#parts + 1] = w.part
				cfs[#cfs + 1] = cf * w.cf
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
		self:_seen()
	end
end

-- (the fallback) each wedge seen exactly when the patch is on and it has something to draw; change-only
function Patch:_seen()
	local lit = 0
	for _, w in self.wedges do
		local want = self.on and w.active
		if w.seen ~= want then
			w.seen = want
			w.part.Transparency = if want then R.PatchAlpha else 1
		end
		if want then
			lit += 1
		end
	end
	self.rim = if self.on and lit > 0 then self.n + 1 else 0
end

function Patch:show(on: boolean, force: boolean?)
	if self.on == on and not force then
		return
	end
	self.on = on
	local want = if on then R.PatchAlpha else 1
	if self.kind == "mesh" and self.part then
		if self.part.Transparency ~= want then
			self.part.Transparency = want
		end
		self.rim = if on then self.n + 1 else 0
	elseif self.kind == "wedge" and self.wedges then
		self:_seen() -- STORES 3 2026-11-24 ROUND 2
	end
end

function Patch:destroy()
	self.dead = true
	if self.part then
		self.part:Destroy()
		self.part = nil
	end
	if self.fanFolder then
		self.fanFolder:Destroy() -- STORES 3 2026-11-24 ROUND 2 (the pool, all of it)
		self.fanFolder, self.wedges = nil, nil
	end
	local em = self.mesh
	self.mesh = nil
	if em then
		pcall(function()
			em:Destroy()
		end)
	end
end
-- STORES 3 2026-11-24 END

-- How far the one real light in his hand may reach when it points along `heading`: no further than the room's wall
-- along the cone's middle and both its edges (a light without shadows shines through walls), never over LightRange.
function StoreGuard.lightRange(shop: any, gu: number, gd: number, heading: number): number
	local r = R.LightRange
	for _, off in { -R.HalfAngle, 0, R.HalfAngle } do
		r = math.min(r, StoreGuard.ray(shop, gu, gd, heading + off, true, R.LightRange))
	end
	return r
end

-- THE DOOR: the middle of the doorway (u), the first cell a body stands in inside it (the grid's door cell: d0 + 1.5),
-- how far out the guard goes (PorchD) and where he sets a player down (PutDownD)
function StoreGuard.door(shop: any): (number, number)
	return (shop.door.u0 + shop.door.u1) / 2, shop.d0 + 1.5
end

---------------------------------------------------------------------------------------------------------------------
-- THE FLOOR AS A GRID (1-stud cells): where a body can stand, the way round the blocks
---------------------------------------------------------------------------------------------------------------------
-- { W, H, u0, d0, free = { [j * W + i + 1] = boolean } }: cell (i, j) (0-based) has its centre at
-- (u0 + i + 0.5, d0 + j + 0.5); free = Rules.Body clear of every wall and every block (tall or low).
function StoreGuard.grid(shop: any): any
	if shop._grid then
		return shop._grid
	end
	local U, d0, D = shop.U, shop.d0, shop.D
	local W, H = math.floor(2 * U + 0.5), math.floor(D - d0 + 0.5)
	local body = R.Body
	local free: { boolean } = table.create(W * H, false)
	for j = 0, H - 1 do
		for i = 0, W - 1 do
			local cu, cd = -U + i + 0.5, d0 + j + 0.5
			local ok = cu >= -U + body - 1e-6 and cu <= U - body + 1e-6 and cd >= d0 + body - 1e-6 and cd <= D - body + 1e-6
			if ok then
				for _, b in shop.blocks do
					if cu > b.u0 - body + 1e-6 and cu < b.u1 + body - 1e-6 and cd > b.d0 - body + 1e-6 and cd < b.d1 + body - 1e-6 then
						ok = false
						break
					end
				end
			end
			free[j * W + i + 1] = ok
		end
	end
	local g = { W = W, H = H, u0 = -U, d0 = d0, free = free }
	shop._grid = g
	return g
end

-- the cell a point is in: (i, j), clamped to the grid
function StoreGuard.cellOf(shop: any, u: number, d: number): (number, number)
	local g = StoreGuard.grid(shop)
	return math.clamp(math.floor(u - g.u0), 0, g.W - 1), math.clamp(math.floor(d - g.d0), 0, g.H - 1)
end

-- the free cell nearest to a point (the point's own cell if it is free): (i, j)
function StoreGuard.freeCellNear(shop: any, u: number, d: number): (number, number)
	local g = StoreGuard.grid(shop)
	local ci, cj = StoreGuard.cellOf(shop, u, d)
	if g.free[cj * g.W + ci + 1] then
		return ci, cj
	end
	local best, bi, bj = INF, ci, cj
	for j = 0, g.H - 1 do
		for i = 0, g.W - 1 do
			if g.free[j * g.W + i + 1] then
				local dist = (g.u0 + i + 0.5 - u) ^ 2 + (g.d0 + j + 0.5 - d) ^ 2
				if dist < best then
					best, bi, bj = dist, i, j
				end
			end
		end
	end
	return bi, bj
end

-- The walking distance from every free cell to the cell (ti, tj): { [j * W + i + 1] = studs } (math.huge where there is
-- no way). Eight neighbours, no corner cut. `into` is reused if given.
function StoreGuard.field(shop: any, ti: number, tj: number, into: { number }?): { number }
	local g = StoreGuard.grid(shop)
	local W, H, free = g.W, g.H, g.free
	local dist: { number } = into or table.create(W * H, INF)
	for k = 1, W * H do
		dist[k] = INF
	end
	-- a binary heap of (distance, cell)
	local hd: { number }, hc: { number } = {}, {}
	local size = 0
	local function push(dv: number, c: number)
		size += 1
		local k = size
		while k > 1 do
			local p = k // 2
			if hd[p] <= dv then
				break
			end
			hd[k], hc[k] = hd[p], hc[p]
			k = p
		end
		hd[k], hc[k] = dv, c
	end
	local function pop(): (number, number)
		local dv, c = hd[1], hc[1]
		local ld, lc = hd[size], hc[size]
		hd[size], hc[size] = nil :: any, nil :: any
		size -= 1
		if size > 0 then
			local k = 1
			while true do
				local l = 2 * k
				if l > size then
					break
				end
				if l + 1 <= size and hd[l + 1] < hd[l] then
					l += 1
				end
				if hd[l] >= ld then
					break
				end
				hd[k], hc[k] = hd[l], hc[l]
				k = l
			end
			hd[k], hc[k] = ld, lc
		end
		return dv, c
	end
	local start = tj * W + ti + 1
	dist[start] = 0
	push(0, start)
	while size > 0 do
		local dv, c = pop()
		if dv <= dist[c] then
			local i, j = (c - 1) % W, (c - 1) // W
			for dj = -1, 1 do
				for di = -1, 1 do
					if di ~= 0 or dj ~= 0 then
						local i2, j2 = i + di, j + dj
						if i2 >= 0 and i2 < W and j2 >= 0 and j2 < H then
							local c2 = j2 * W + i2 + 1
							if free[c2] and not (di ~= 0 and dj ~= 0 and not (free[j * W + i2 + 1] and free[j2 * W + i + 1])) then
								local nd = dv + (if di ~= 0 and dj ~= 0 then 1.4142 else 1)
								if nd < dist[c2] then
									dist[c2] = nd
									push(nd, c2)
								end
							end
						end
					end
				end
			end
		end
	end
	return dist
end

-- From (pu, pd), `studs` further down a distance field (cell to cell, straight between centres; at the goal's cell: to
-- its centre). Returns the new point and the heading of the last step taken (nil if he did not move).
function StoreGuard.walk(shop: any, field: { number }, pu: number, pd: number, studs: number): (number, number, number?)
	local g = StoreGuard.grid(shop)
	local W, H, free = g.W, g.H, g.free
	local left = studs
	local heading: number? = nil
	for _ = 1, 50 do
		if left <= 1e-6 then
			break
		end
		local i, j = StoreGuard.cellOf(shop, pu, pd)
		local c = j * W + i + 1
		local best, bi, bj = field[c], -1, -1
		for dj = -1, 1 do
			for di = -1, 1 do
				if di ~= 0 or dj ~= 0 then
					local i2, j2 = i + di, j + dj
					if i2 >= 0 and i2 < W and j2 >= 0 and j2 < H then
						local c2 = j2 * W + i2 + 1
						if free[c2] and field[c2] < best - 1e-9 and not (di ~= 0 and dj ~= 0 and not (free[j * W + i2 + 1] and free[j2 * W + i + 1])) then
							best, bi, bj = field[c2], i2, j2
						end
					end
				end
			end
		end
		local atGoal = bi < 0
		local tu, td
		if atGoal then
			tu, td = g.u0 + i + 0.5, g.d0 + j + 0.5
		else
			tu, td = g.u0 + bi + 0.5, g.d0 + bj + 0.5
		end
		local dx, dy = tu - pu, td - pd
		local L = math.sqrt(dx * dx + dy * dy)
		if L < 1e-6 then
			break
		end
		local s = math.min(left, L)
		pu, pd = pu + dx / L * s, pd + dy / L * s
		heading = math.deg(math.atan2(dy, dx))
		left -= s
		if atGoal then
			break
		end
	end
	return pu, pd, heading
end

---------------------------------------------------------------------------------------------------------------------
-- THE ITEMS
---------------------------------------------------------------------------------------------------------------------
-- Can item i of the shop be taken by a body at (pu, py over the floor, pd) with this reach? Within reach of its spot (in
-- all three axes), on the open side of its shelf (an item on a low thing's top: any side), with a clear line from the
-- item to the body (so nobody takes through a shelf from the next aisle).
function StoreGuard.canTake(shop: any, i: number, pu: number, py: number, pd: number, reach: number): boolean
	local it = shop.items[i]
	if not it then
		return false
	end
	local dx, dy, dz = pu - it.u, py - it.y, pd - it.d
	if dx * dx + dz * dz > reach * reach or math.abs(dy) > reach + 3 then
		return false
	end
	if (it.nu ~= 0 or it.nd ~= 0) and dx * it.nu + dz * it.nd <= 0.3 then
		return false
	end
	return StoreGuard.los(shop, it.u + 0.3 * it.nu, it.d + 0.3 * it.nd, pu, pd)
end

-- inside the shop's room (the floor between its walls)?
function StoreGuard.inRoom(shop: any, u: number, d: number): boolean
	return u >= -shop.U and u <= shop.U and d >= shop.d0 and d <= shop.D
end

return StoreGuard
