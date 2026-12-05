----------------------------------------------------------------------------------------------------------------------------
-- THE PLANNER (pure: no instance touched; Lune runs it offline)
----------------------------------------------------------------------------------------------------------------------------
local function pickColour(R: any, list: { any }): any
	local c = R.pick(list)
	return { mat = c[1], col = { c[2], c[3], c[4] } }
end
local function look3(t: any): any
	return { mat = t[1], col = { t[2], t[3], t[4] } }
end

-- THE LEAN LADDER: what a building gives up, in this order, until it is within its part cap (spec.maxParts, else
-- Kit.cap: 24 + 0.22 x its ground perimeter x (1 + 0.45 x its upper storeys)); each step keeps every step before it
Kit.LEAN = {
	"the upper storeys' back corners plain (a plain wall carried round them)", -- 1
	"the upper back walls plain", -- 2
	"the upper sides: one window, at the front end", -- 3
	"the ground's sides plain", -- 4
	"no flower boxes, kit planters, window units; no roof vents or skylight", -- 5
	"the upper sides plain", -- 6
	"no shutters, no fire escape", -- 7
	"the upper storeys' front corners plain", -- 8
	"the ground's front corners plain (the kit's plain corner)", -- 9
	"the upper front windows in 30s where the style has them", -- 10
	"no balcony, marquee, neon, sign, porch", -- 11
}
function Kit.cap(spec: any): number
	local s = Kit.normalise(spec)
	if tonumber(s.maxParts) then return math.floor(tonumber(s.maxParts) :: number) end
	return math.floor(24 + 0.22 * 2 * (s.w + s.d) * (1 + 0.45 * (s.storeys - 1)) + 0.5)
end

-- every random choice of a building, drawn first and in one order (the lean ladder never changes them)
local DECOR_ROLLS = { "balcony", "shutters", "flowers", "planters", "winUnits", "fire", "porch", "sign", "signAny", "neon", "marquee", "hut", "unit", "tank",
	"skylight", "vents", "roofSign" }
local function identity(spec: any, LK: any): any
	local R = stream(spec.seed)
	local EX, RF = LK.extras or {}, LK.roof
	local id = {}
	id.upStyle = spec.style or R.weighted(LK.upper.styles) or "A"
	id.roofKind = spec.roof or R.weighted(RF.kinds) or "flat"
	id.shopRoll = R.num()
	id.gWall = pickColour(R, LK.ground.walls)
	id.uWall = pickColour(R, LK.upper.walls)
	id.sameUp = R.num()
	id.sameAll = R.num()
	id.planKind = spec.plan or R.weighted(LK.plans) or "box"
	id.pitch = R.num(RF.pitch[1], RF.pitch[2])
	id.decor = {}
	for _, k in DECOR_ROLLS do id.decor[k] = R.num() end
	id.cloth = if LK.ground.awning then R.pick(LK.ground.awning) else nil
	id.shutterCol = if EX.shutterColours then R.pick(EX.shutterColours) else nil
	id.flowerCol = if EX.flowerColours then R.pick(EX.flowerColours) else nil
	id.signCol = if EX.signColours then R.pick(EX.signColours) else nil
	id.neonCol = if EX.neonColours then R.pick(EX.neonColours) else nil
	id.chimneys = if RF.chimneys then R.int(RF.chimneys[1], RF.chimneys[2]) else 0
	id.chim = {}
	for c = 1, 2 do id.chim[c] = { R.num(), R.num(), R.num() } end
	id.geoSeed = (spec.seed * 7 + 13) % 4294967296
	id.clutterSeed = (spec.seed * 31 + 7) % 4294967296
	return id
end

local function compose(spec: any, id: any, lean: number): any
	local LK = LOOKS[spec.look]
	local EX, RF = LK.extras or {}, LK.roof
	local CELL, ST = Kit.CELL, Kit.STOREY
	local W, D, S = spec.w, spec.d, spec.storeys
	local nx, nz = math.floor(W / CELL + 0.5), math.floor(D / CELL + 0.5)
	local P = { spec = spec, mods = {}, pieces = {}, cores = {}, notes = {}, lean = lean }

	-- the building's choices
	local upStyle = id.upStyle
	local capStyle = LK.caps.style or upStyle
	local capH = MODULES[FAM.cap.s30[capStyle]].h
	local capOut = MODULES[FAM.cap.s30[capStyle]].box[4] -- (how far the cap stands proud of the face)
	local roofKind = id.roofKind
	local shop = if spec.shop ~= nil then spec.shop == true else id.shopRoll < (LK.ground.shop or 0)
	local gStyle = if shop then LK.ground.shopStyle else LK.ground.style
	local gWall, uWall = id.gWall, id.uWall
	if id.sameUp < 0.3 then uWall = gWall end -- (some buildings one colour all the way up)
	if LK.ground.texture == "keep" and LK.upper.texture == "keep" and id.sameAll < 0.5 then gWall = uWall end
	local accent = look3(LK.accent)
	P.style, P.capStyle, P.shop, P.gStyle, P.gWall, P.uWall, P.accent = upStyle, capStyle, shop, gStyle, gWall, uWall, accent
	local pitched = roofKind == "gable" or roofKind == "hip" or roofKind == "shed"
	local planKind = id.planKind
	if pitched and planKind == "notch" then planKind = "box" end
	local boxes, used = makeBoxes(planKind, nx, nz, S, pitched, stream(id.geoSeed))
	P.boxes, P.planKind = boxes, used
	local function decor(k: string, p: number?): boolean
		return id.decor[k] < (p or 0)
	end

	-- the cells: bot / top storey of each
	local bot, top = {}, {}
	for i = 1, nx do
		bot[i], top[i] = {}, {}
		for k = 1, nz do
			bot[i][k], top[i][k] = math.huge, 0
		end
	end
	for _, b in boxes do
		for i = b.i0, b.i1 do
			for k = b.k0, b.k1 do
				bot[i][k] = math.min(bot[i][k], b.b)
				top[i][k] = math.max(top[i][k], b.t)
			end
		end
	end
	local function occ(i: number, k: number, l: number): boolean
		if i < 1 or i > nx or k < 1 or k > nz then return false end
		return bot[i][k] <= l and l < top[i][k]
	end
	P.cells = { nx = nx, nz = nz, bot = bot, top = top }

	-- the roof's rectangle: the cells at the top storey, if they make one
	local rr = nil
	do
		local i0, i1, k0, k1 = math.huge, -math.huge, math.huge, -math.huge
		for i = 1, nx do
			for k = 1, nz do
				if top[i][k] == S then
					i0, i1, k0, k1 = math.min(i0, i), math.max(i1, i), math.min(k0, k), math.max(k1, k)
				end
			end
		end
		local ok = i0 <= i1
		for i = i0, i1 do
			for k = k0, k1 do
				if ok and top[i][k] ~= S then ok = false end
			end
		end
		if ok then rr = { i0 = i0, i1 = i1, k0 = k0, k1 = k1 } end
	end
	if pitched and not rr then
		roofKind = "flat"
		pitched = false
	end
	P.roofKind = roofKind

	local function X(a: number): number return -W / 2 + a * CELL end
	local function Z(b: number): number return -D / 2 + b * CELL end
	-- the faces of a level with their geometry in studs, each knowing the face before and after it
	local function facesOf(l: number): { any }
		local fs = boundary(function(i, k) return occ(i, k, l) end, nx, nz)
		local byStart = {}
		for _, f in fs do
			f.px, f.pz = X(f.a0), Z(f.b0)
			f.rx, f.rz = f.nz, -f.nx
			f.L = f.units * CELL
			f.yaw = yawOf(f.nx, f.nz)
			f.role = if f.nz < -0.5 then "front" elseif f.nz > 0.5 then "back" else "side"
			f.s0 = if f.cs then CELL else 0
			f.s1 = f.L - (if f.ce then CELL else 0)
			f.level = l
			f.key = hash(("%d:%d,%d"):format(spec.seed, f.a0, f.b0))
			byStart[f.a0 * 1000 + f.b0] = f
		end
		for _, f in fs do
			f.nxt = byStart[f.a1 * 1000 + f.b1]
			f.nxt.prv = f
		end
		return fs
	end
	local function at(f: any, s: number): (number, number)
		return f.px + f.rx * s, f.pz + f.rz * s
	end
	local function put(m: string, x: number, y: number, z: number, yaw: number, extra: any?): any
		assert(MODULES[m], "no module " .. tostring(m))
		local e = { m = m, x = x, y = y, z = z, yaw = yaw }
		if extra then
			for k, v in extra do e[k] = v end
		end
		table.insert(P.mods, e)
		return e
	end
	local function piece(cls: string, name: string, size: { number }, pos: { number }, basis: any, look: any, o: any?): any
		local e = { cls = cls, name = name, size = size, pos = pos, basis = basis, mat = look.mat, col = look.col }
		if o then
			for k, v in o do e[k] = v end
		end
		table.insert(P.pieces, e)
		return e
	end
	-- a box on a face: its depth along the normal, its height, its length along the run; centre at run s, out d, height y
	local function faceBox(f: any, name: string, depth: number, h: number, len: number, s: number, out: number, y: number, look: any, o: any?): any
		local x, z = at(f, s)
		return piece("Part", name, { depth, h, len }, { x + f.nx * out, y, z + f.nz * out }, yawBasis(f.yaw), look, o)
	end
	-- consecutive plain stretches as one
	local function merged(seq: { any }): { any }
		local out = {}
		for _, st in seq do
			local last = out[#out]
			if st[1] == "plain" and last and last[1] == "plain" then
				last[2] += st[2]
			elseif st[2] > 1e-6 then
				table.insert(out, { st[1], st[2] })
			end
		end
		return out
	end

	------------------------------------------------------------------------------------------------------------------------
	-- THE GROUND STOREY (level 0): kit corners at every convex corner (with windows at the front, the kit's plain corner
	-- behind); between them doors, shop windows, windows and plain walls (the kit's plain ground wall, resized: one
	-- stretch one module); the door on the widest front run on the front line, else another front run, else a side
	-- run, else a 7.5 run (a part-built frame round the kit's door leaf)
	------------------------------------------------------------------------------------------------------------------------
	local g = facesOf(0)
	P.faces = { [0] = g }
	local function runOf(f: any): number return f.s1 - f.s0 end
	local function frontness(f: any): number return if f.role == "front" then 2 elseif f.role == "side" then 1 else 0 end
	local doorFace, doorFace7 = nil, nil
	for _, f in g do
		local r = runOf(f)
		if r >= 15 then
			if not doorFace or frontness(f) > frontness(doorFace) or (frontness(f) == frontness(doorFace) and (f.pz < doorFace.pz - 0.1 or (math.abs(f.pz - doorFace.pz) < 0.1 and r > runOf(doorFace)))) then
				doorFace = f
			end
		elseif r >= 7.5 then
			if not doorFace7 or frontness(f) > frontness(doorFace7) then doorFace7 = f end
		end
	end
	local wantDoors = spec.doors
	local garageLeft = spec.garage
	local doorSlots, shopFront, seqOf = {}, {}, {}
	for _, f in g do
		local run = runOf(f)
		local n15 = math.floor(run / 15 + 1e-6)
		local rhythm = if f.role == "front" then "full" elseif f.role == "side" then LK.ground.sides else LK.ground.back
		if f.role == "side" and lean >= 4 then rhythm = "plain" end
		local mid = {}
		if f == doorFace and wantDoors > 0 then
			local nd = math.min(wantDoors, n15)
			for _ = 1, nd do table.insert(mid, "door") end
			wantDoors -= nd
		end
		if garageLeft and #mid < n15 then
			if f.key % 2 == 0 then table.insert(mid, 1, "garage") else table.insert(mid, "garage") end
			garageLeft = false
		end
		local free = n15 - #mid
		if rhythm == "full" then
			for _ = 1, free do table.insert(mid, "win") end
		elseif rhythm == "front1" and free > 0 then
			if f.nx < -0.5 then table.insert(mid, 1, "win") else table.insert(mid, "win") end
		end
		-- doors in the middle of the run's 15s
		local ordered = {}
		do
			local doors, others = {}, {}
			for _, kind in mid do
				if kind == "door" then table.insert(doors, kind) else table.insert(others, kind) end
			end
			local half = math.floor(#others / 2)
			if rhythm == "front1" and #others == 1 and others[1] == "win" and f.nx < -0.5 then half = 0 end
			for i = 1, half do table.insert(ordered, others[i]) end
			for _, d in doors do table.insert(ordered, d) end
			for i = half + 1, #others do table.insert(ordered, others[i]) end
		end
		local restU = math.floor((run - 15 * #ordered) / 7.5 + 0.5)
		local leftU = math.floor(restU / 2)
		if rhythm == "front1" and #ordered == 1 and ordered[1] == "win" then
			leftU = if f.nx < -0.5 then restU else 0
			-- (the window at the run's front end: the left side runs front to back, the right side back to front)
			if f.nx < -0.5 then leftU = 0 else leftU = restU end
		elseif restU % 2 == 1 and f.key % 3 == 0 then
			leftU = restU - leftU
		end
		local seq = {}
		table.insert(seq, { "plain", leftU * 7.5 })
		for _, kind in ordered do table.insert(seq, { kind, 15 }) end
		table.insert(seq, { "plain", (restU - leftU) * 7.5 })
		seqOf[f] = merged(seq)
	end
	-- a door nobody could take: a part-built frame on 7.5 of a plain stretch
	if wantDoors > 0 and doorFace7 then
		local seq = seqOf[doorFace7]
		for i, st in seq do
			if st[1] == "plain" and st[2] >= 7.5 - 1e-6 then
				local rest = st[2] - 7.5
				table.remove(seq, i)
				table.insert(seq, i, { "door7", 7.5 })
				if rest > 1e-6 then table.insert(seq, i + 1, { "plain", rest }) end
				wantDoors -= 1
				break
			end
		end
	end
	local doorLeaf = if shop then FAM.doorA else FAM.doorB
	for _, f in g do
		local s = f.s0
		for _, st in seqOf[f] do
			local kind, w = st[1], st[2]
			local x, z = at(f, s)
			if kind == "plain" then
				put(FAM.bot.wall7, x, 0, z, f.yaw, { band = "g", face = f.role, len = w })
			elseif kind == "door7" then
				put(FAM.bot.wall7, x, 0, z, f.yaw, { band = "g", face = f.role })
				table.insert(doorSlots, { face = f, s = s, kind = "door7" })
				faceBox(f, "DoorFrame", 0.3, 8.3, 5, s + 3.75, 0.15, 4.15, look3(LK.accent), { role = "decor" })
				local dx, dz = at(f, s + 1.75)
				put(FAM.doorB, dx + f.nx * 0.31, 0, dz + f.nz * 0.31, f.yaw - 180, { band = "door" })
			else
				local m
				if kind == "door" then
					m = FAM.bot.door[gStyle]
				elseif kind == "garage" then
					m = FAM.bot.garage
				else
					m = if shop and f.role == "front" then FAM.bot.win[LK.ground.shopStyle] else FAM.bot.win[LK.ground.style]
				end
				put(m, x, 0, z, f.yaw, { band = "g", face = f.role })
				if kind == "door" then
					table.insert(doorSlots, { face = f, s = s, kind = "door" })
					local dx, dz = at(f, s + 5.5)
					if doorLeaf == FAM.doorA then
						put(FAM.doorA, dx - f.nx * 0.6, 0, dz - f.nz * 0.6, f.yaw - 90, { band = "door" })
					else
						put(FAM.doorB, dx - f.nx * 0.67, 0, dz - f.nz * 0.67, f.yaw - 180, { band = "door" })
					end
				end
				if f.role == "front" and shop and (kind == "door" or kind == "win") then table.insert(shopFront, { face = f, s = s, kind = kind }) end
			end
			s += w
		end
		assert(math.abs(s - f.s1) < 1e-6, "a ground run does not close")
		if f.ce then
			local front = f.role == "front" or f.nxt.role == "front"
			local m
			if front and lean < 9 then
				m = if shop then FAM.bot.corner[LK.ground.shopStyle] else FAM.bot.corner[LK.ground.style]
			elseif front or LK.ground.backCorner ~= "plain" then
				m = if lean >= 9 or LK.ground.backCorner == "plain" then FAM.bot.cornerPlain else FAM.bot.corner[LK.ground.style]
			else
				m = FAM.bot.cornerPlain
			end
			local x, z = at(f, f.L - CELL)
			put(m, x, 0, z, f.yaw, { band = "g", face = "corner" })
		end
	end

	------------------------------------------------------------------------------------------------------------------------
	-- THE UPPER STOREYS: levels with the same cells make a band; in a band three storeys at once (45) where the style has
	-- them, else one (15). A corner touching the front is the kit's corner module; the others a plain wall carried round
	-- (the outgoing face's plain wall takes the corner's column, the incoming one stops 1 short of it). A plain stretch is
	-- ONE resized plain wall for the whole band.
	------------------------------------------------------------------------------------------------------------------------
	local hasX3 = FAM.top.win7x3[upStyle] ~= nil
	local function sameLevel(a: number, b: number): boolean
		for i = 1, nx do
			for k = 1, nz do
				if occ(i, k, a) ~= occ(i, k, b) then return false end
			end
		end
		return true
	end
	local bands = {}
	do
		local l = 1
		while l <= S - 1 do
			local l1 = l
			while l1 + 1 <= S - 1 and sameLevel(l, l1 + 1) do l1 += 1 end
			table.insert(bands, { l0 = l, l1 = l1 })
			l = l1 + 1
		end
	end
	P.bands = bands
	local function cornerKind(f: any): string -- the convex corner at f's end
		local front = f.role == "front" or f.nxt.role == "front"
		if front then return if lean >= 8 then "plain" else "kit" end
		if LK.upper.corners == "all" and lean < 1 then return "kit" end
		return "plain"
	end
	local sideRhythm = LK.upper.sides
	if lean >= 3 and sideRhythm ~= "plain" then sideRhythm = "front1" end
	if lean >= 6 then sideRhythm = "plain" end
	local backRhythm = if lean >= 2 then "plain" else LK.upper.back
	local upperWindows = {}
	for _, bd in bands do
		local fs = facesOf(bd.l0)
		P.faces[bd.l0] = fs
		local m = bd.l1 - bd.l0 + 1
		local chunks = {}
		do
			local l, left = bd.l0, m
			while left > 0 do
				local n = if hasX3 and left >= 3 then 3 else 1
				table.insert(chunks, { l = l, n = n })
				l += n
				left -= n
			end
		end
		for _, f in fs do
			local startK = if f.cs then cornerKind(f.prv) else "concave"
			local endK = if f.ce then cornerKind(f) else "concave"
			local a = if startK == "kit" then CELL else 0
			local b = if endK == "kit" then f.L - CELL elseif endK == "plain" then f.L - 1 else f.L
			local rhythm = if f.role == "front" then "full" elseif f.role == "side" then sideRhythm else backRhythm
			local units = math.floor((f.s1 - f.s0) / 7.5 + 0.5)
			local seq = {}
			table.insert(seq, { "plain", f.s0 - a })
			if units > 0 then
				if rhythm == "full" then
					local n30 = if LK.upper.prefer7 and lean < 10 then 0 else math.floor(units / 4)
					local n7 = units - 4 * n30
					local l7 = math.floor(n7 / 2)
					for _ = 1, l7 do table.insert(seq, { "w7", 7.5 }) end
					for _ = 1, n30 do table.insert(seq, { "w30", 30 }) end
					for _ = 1, n7 - l7 do table.insert(seq, { "w7", 7.5 }) end
				elseif rhythm == "ends" then
					if units <= 2 then
						for _ = 1, units do table.insert(seq, { "w7", 7.5 }) end
					else
						table.insert(seq, { "w7", 7.5 })
						table.insert(seq, { "plain", (units - 2) * 7.5 })
						table.insert(seq, { "w7", 7.5 })
					end
				elseif rhythm == "centre" then
					if units <= 2 then
						for _ = 1, units do table.insert(seq, { "w7", 7.5 }) end
					else
						local nw = if units % 2 == 1 then 1 else 2
						local side = (units - nw) / 2
						table.insert(seq, { "plain", side * 7.5 })
						for _ = 1, nw do table.insert(seq, { "w7", 7.5 }) end
						table.insert(seq, { "plain", side * 7.5 })
					end
				elseif rhythm == "front1" then
					if f.nx < -0.5 then
						table.insert(seq, { "w7", 7.5 })
						table.insert(seq, { "plain", (units - 1) * 7.5 })
					else
						table.insert(seq, { "plain", (units - 1) * 7.5 })
						table.insert(seq, { "w7", 7.5 })
					end
				else
					table.insert(seq, { "plain", units * 7.5 })
				end
			end
			table.insert(seq, { "plain", b - f.s1 })
			seq = merged(seq)
			local s = a
			for _, st in seq do
				local kind, len = st[1], st[2]
				local x, z = at(f, s)
				if kind == "plain" then
					put(FAM.top.plain, x, bd.l0 * ST, z, f.yaw, { band = "u", len = len, hgt = m * ST, face = f.role })
				else
					for _, ch in chunks do
						local fam = if ch.n == 3 then (if kind == "w7" then FAM.top.win7x3 else FAM.top.win30x3) else (if kind == "w7" then FAM.top.win7 else FAM.top.win30)
						put(fam[upStyle] or fam.A, x, ch.l * ST, z, f.yaw, { band = "u", face = f.role })
						for j = 0, ch.n - 1 do
							table.insert(upperWindows, { face = f, s = s + len / 2, y = (ch.l + j) * ST, w = len, style = upStyle })
						end
					end
				end
				s += len
			end
			assert(math.abs(s - b) < 1e-6, "an upper run does not close")
			if endK == "kit" then
				local x, z = at(f, f.L - CELL)
				for _, ch in chunks do
					local fam = if ch.n == 3 then FAM.top.cornerx3 else FAM.top.corner
					put(fam[upStyle] or fam.A, x, ch.l * ST, z, f.yaw, { band = "u", face = "corner" })
				end
			end
		end
	end

	------------------------------------------------------------------------------------------------------------------------
	-- CAPS: on the top of every wall that ends (the cell inside it has no storey over this one), a corner cap at each
	-- convex corner, the straight ones resized to their stretch; at a concave corner where both walls end, the incoming
	-- cap stops short by its own reach (the outgoing one covers the corner); none under a pitched roof if the look says so
	------------------------------------------------------------------------------------------------------------------------
	local function underPitch(i: number, k: number): boolean
		return pitched and rr ~= nil and i >= rr.i0 and i <= rr.i1 and k >= rr.k0 and k <= rr.k1 and top[i][k] == S
	end
	local capCount = 0
	for l = 0, S - 1 do
		local fs = P.faces[l] or facesOf(l)
		P.faces[l] = fs
		local cappedOf = {}
		for _, f in fs do
			local capped = {}
			for u = 0, f.units - 1 do
				local ca = f.a0 + f.rx * (u + 0.5) - f.nx * 0.5
				local cb = f.b0 + f.rz * (u + 0.5) - f.nz * 0.5
				local i, k = math.floor(ca) + 1, math.floor(cb) + 1
				local ends = not occ(i, k, l + 1)
				if ends and l == S - 1 and underPitch(i, k) and not LK.caps.top then ends = false end
				if ends and l < S - 1 and not LK.caps.lower then ends = false end
				capped[u] = ends
			end
			cappedOf[f] = capped
		end
		for _, f in fs do
			local capped = cappedOf[f]
			local y = (l + 1) * ST
			local u = 0
			while u < f.units do
				if capped[u] then
					local u1 = u
					while u1 + 1 < f.units and capped[u1 + 1] do u1 += 1 end
					local a, b = u * CELL, (u1 + 1) * CELL
					if u == 0 and f.cs then a += CELL end
					if u1 == f.units - 1 and f.ce then b -= CELL end
					if u1 == f.units - 1 and not f.ce and cappedOf[f.nxt][0] then b -= capOut end
					if b - a > 0.01 then
						local x, z = at(f, a)
						local len = b - a
						local m = if len > 15 + 1e-6 then FAM.cap.s30[capStyle] else FAM.cap.s7[capStyle]
						put(m, x, y, z, f.yaw, { band = "cap", len = len })
						capCount += 1
					end
					if u1 == f.units - 1 and f.ce then
						local x, z = at(f, f.L - CELL)
						put(FAM.cap.corner[capStyle], x, y, z, f.yaw, { band = "cap" })
						capCount += 1
					end
					u = u1 + 1
				else
					u += 1
				end
			end
		end
	end

	------------------------------------------------------------------------------------------------------------------------
	-- THE CORES: one solid box per box of the plan; each side 0.96 behind the facade where that side is outside at any
	-- of its storeys, else 0.96 past it (into its neighbour: no slot between two cores); the top: the flat roof (the cap's
	-- top less 1) or the pitched roof's base
	------------------------------------------------------------------------------------------------------------------------
	local roofBase = S * ST + (if LK.caps.top then capH else 0)
	local function exterior(b: any, side: string): boolean
		for l = b.b, b.t - 1 do
			if side == "front" then
				for i = b.i0, b.i1 do if not occ(i, b.k0 - 1, l) then return true end end
			elseif side == "back" then
				for i = b.i0, b.i1 do if not occ(i, b.k1 + 1, l) then return true end end
			elseif side == "left" then
				for k = b.k0, b.k1 do if not occ(b.i0 - 1, k, l) then return true end end
			else
				for k = b.k0, b.k1 do if not occ(b.i1 + 1, k, l) then return true end end
			end
		end
		return false
	end
	local function flatTop(t: number): number return t * ST + capH - 1 end
	for _, b in boxes do
		local ci = Kit.CORE_IN
		local x0 = X(b.i0 - 1) + (if exterior(b, "left") then ci else -ci)
		local x1 = X(b.i1) - (if exterior(b, "right") then ci else -ci)
		local z0 = Z(b.k0 - 1) + (if exterior(b, "front") then ci else -ci)
		local z1 = Z(b.k1) - (if exterior(b, "back") then ci else -ci)
		local y0 = if b.b == 0 then -Kit.FOOT else b.b * ST
		local isTop = b.t == S
		local y1 = if isTop and pitched then roofBase else flatTop(b.t)
		local look = if isTop and roofKind == "terrace" and RF.terrace then look3(RF.terrace)
			elseif (not isTop) and RF.terrace then look3(RF.terrace) else look3(RF.flat)
		table.insert(P.cores, piece("Part", "Core", { x1 - x0, y1 - y0, z1 - z0 }, { (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2 }, yawBasis(0), look,
			{ role = "core", collide = true, shadow = true }))
	end

	------------------------------------------------------------------------------------------------------------------------
	-- THE ROOF
	------------------------------------------------------------------------------------------------------------------------
	local roofTopY = flatTop(S)
	local extentTop = S * ST + capH
	if pitched and rr then
		local x0, x1, z0, z1 = X(rr.i0 - 1), X(rr.i1), Z(rr.k0 - 1), Z(rr.k1)
		local lx, lz = x1 - x0, z1 - z0
		local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
		local p = math.rad(id.pitch)
		local tp = math.tan(p)
		local y0 = roofBase
		local solidLook = if RF.solid == "upper" then uWall else look3(RF.solid)
		local cover = look3(RF.cover)
		local t = RF.thick or 1
		local alongZ
		if RF.ridge == "depth" then alongZ = true elseif RF.ridge == "width" then alongZ = false else alongZ = lz >= lx end
		local u, v, span, len
		if alongZ then
			u, v, span, len = { 1, 0, 0 }, { 0, 0, 1 }, lx, lz
		else
			u, v, span, len = { 0, 0, 1 }, { 1, 0, 0 }, lz, lx
		end
		local a = span / 2
		local rise = a * tp
		local function P3(across: number, up: number, along: number): { number }
			return { cx + u[1] * across + v[1] * along, up, cz + u[3] * across + v[3] * along }
		end
		local verge = RF.verge or 1
		if roofKind == "gable" then
			-- two solid wedges (the attic: their ends are the gables, in the walls' plane), the cover slabs with the eaves
			-- and verges, a ridge cap, fascia boards where the look has them
			for _, sd in { 1, -1 } do
				local toR = { -u[1] * sd, 0, -u[3] * sd }
				local Xb = cross({ 0, 1, 0 }, toR)
				piece("WedgePart", "RoofSolid", { len, rise, a }, P3(sd * a / 2, y0 + rise / 2, 0), { Xb, { 0, 1, 0 }, toR }, solidLook,
					{ role = "roofsolid", collide = true, shadow = true })
				local e = RF.eave or 2
				local Ls = (a + e) / math.cos(p)
				local Xs = { u[1] * sd * math.cos(p), -math.sin(p), u[3] * sd * math.cos(p) }
				local Ys = { u[1] * sd * math.sin(p), math.cos(p), u[3] * sd * math.sin(p) }
				local Zs = cross(Xs, Ys)
				local smid = (a + e) / 2
				local base = P3(sd * smid, y0 + rise - smid * tp, 0)
				piece("Part", "RoofCover", { Ls, t, len + 2 * verge }, { base[1] + Ys[1] * t / 2, base[2] + Ys[2] * t / 2, base[3] + Ys[3] * t / 2 },
					{ Xs, Ys, Zs }, cover, { role = "roof", shadow = true })
				if RF.fascia then
					local ex = a + e
					local outv = { u[1] * sd, 0, u[3] * sd }
					piece("Part", "Fascia", { 0.35, 1.5, len + 2 * verge + 0.4 }, P3(sd * (ex + 0.1), y0 + rise - ex * tp - 0.2, 0), { outv, { 0, 1, 0 }, cross(outv, { 0, 1, 0 }) },
						look3(RF.fascia), { role = "decor" })
				end
			end
			if RF.ridgeCap then
				local ct = t * math.cos(p)
				piece("Part", "RidgeCap", { 2 * t * math.sin(p) + 0.9, ct + 0.7, len + 2 * verge + 0.3 }, P3(0, y0 + rise + ct / 2 + 0.05, 0),
					{ { u[1], 0, u[3] }, { 0, 1, 0 }, cross({ u[1], 0, u[3] }, { 0, 1, 0 }) }, look3(RF.ridgeCap), { role = "roof" })
			end
			extentTop = y0 + rise + t / math.cos(p) + 0.4
		elseif roofKind == "hip" then
			-- four corner wedges round the ridge's ends and two wedges along the ridge (a pyramid on a square): solid, on
			-- the cornice (or the wall's top), no overhang
			local look = if RF.solid ~= "upper" then look3(RF.solid) else cover
			local ridgeLen = len - span
			local function corner(sa: number, sv: number)
				local pos = P3(sa * a / 2, y0 + rise / 2, sv * (ridgeLen / 2 + a / 2))
				-- the tall edge points from the square's middle toward the ridge's end: (-sa across, -sv along) in x / z
				local dx = -sa * u[1] - sv * v[1]
				local dz = -sa * u[3] - sv * v[3]
				local th
				if dx > 0 and dz < 0 then th = 0 elseif dx > 0 and dz > 0 then th = -90 elseif dx < 0 and dz > 0 then th = 180 else th = 90 end
				piece("CornerWedgePart", "RoofSolid", { a, rise, a }, pos, yawBasis(th), look, { role = "roofsolid", collide = true, shadow = true })
			end
			corner(1, 1)
			corner(-1, 1)
			corner(1, -1)
			corner(-1, -1)
			if ridgeLen > 0.01 then
				for _, sd in { 1, -1 } do
					local toR = { -u[1] * sd, 0, -u[3] * sd }
					piece("WedgePart", "RoofSolid", { ridgeLen, rise, a }, P3(sd * a / 2, y0 + rise / 2, 0), { cross({ 0, 1, 0 }, toR), { 0, 1, 0 }, toR }, look,
						{ role = "roofsolid", collide = true, shadow = true })
				end
			end
			extentTop = y0 + rise
		else -- shed: one solid wedge rising toward the back (or a side), its cover slab with the eaves
			local hi = if alongZ then { 0, 0, 1 } else { 1, 0, 0 }
			local runL = if alongZ then lz else lx
			local wide = if alongZ then lx else lz
			local rise2 = runL * tp
			piece("WedgePart", "RoofSolid", { wide, rise2, runL }, { cx, y0 + rise2 / 2, cz }, { cross({ 0, 1, 0 }, hi), { 0, 1, 0 }, hi }, solidLook,
				{ role = "roofsolid", collide = true, shadow = true })
			local e = RF.eave or 2
			local Ls = (runL + 2 * e) / math.cos(p)
			local Xs = { -hi[1] * math.cos(p), -math.sin(p), -hi[3] * math.cos(p) }
			local Ys = { -hi[1] * math.sin(p), math.cos(p), -hi[3] * math.sin(p) }
			piece("Part", "RoofCover", { Ls, t, wide + 2 * verge }, { cx + Ys[1] * t / 2, y0 + rise2 / 2 + Ys[2] * t / 2, cz + Ys[3] * t / 2 },
				{ Xs, Ys, cross(Xs, Ys) }, cover, { role = "roof", shadow = true })
			extentTop = y0 + rise2 + t + 0.2
		end
		-- chimneys through the slopes
		local nch = id.chimneys
		if roofKind == "shed" then nch = math.min(nch, 1) end
		for c = 1, nch do
			local rc = id.chim[c]
			local sa = if c == 1 then (if rc[1] < 0.5 then 1 else -1) else -1
			local acr = sa * a * (0.35 + 0.25 * rc[2])
			local alg = (if c == 1 then 1 else -1) * len * (0.12 + 0.18 * rc[3])
			local surf = if roofKind == "shed" then y0 + (len / 2) * tp else y0 + rise - math.abs(acr) * tp
			local yb = y0 + 1
			local yt = surf + 3.2
			piece("Part", "Chimney", { 2.6, yt - yb, 2.6 }, P3(acr, (yb + yt) / 2, alg), yawBasis(0), look3(RF.chimney or { "Slate", 118, 114, 110 }), { role = "decor" })
			piece("Part", "ChimneyCap", { 3.3, 0.5, 3.3 }, P3(acr, yt + 0.25, alg), yawBasis(0), { mat = "Slate", col = { 60, 58, 56 } }, { role = "decor" })
		end
	elseif rr then
		-- a flat roof's clutter on the top rectangle (kept 4 back from its edges): planters on a terrace, a stair hut
		-- (solid), the kit's rooftop unit, a water tank on its stand, a skylight, vents, a sign frame
		local x0, x1, z0, z1 = X(rr.i0 - 1) + 4, X(rr.i1) - 4, Z(rr.k0 - 1) + 4, Z(rr.k1) - 4
		local CL = RF.clutter or {}
		local y = roofTopY
		local RC = stream(id.clutterSeed)
		local taken = {}
		local function spot(hx: number, hz: number): (number?, number?)
			for _ = 1, 14 do
				local cx = RC.num(x0 + hx, math.max(x0 + hx, x1 - hx))
				local cz = RC.num(z0 + hz, math.max(z0 + hz, z1 - hz))
				local ok = cx - hx >= x0 - 1e-6 and cx + hx <= x1 + 1e-6 and cz - hz >= z0 - 1e-6 and cz + hz <= z1 + 1e-6
				for _, q in taken do
					if ok and math.abs(cx - q[1]) < hx + q[3] + 1.5 and math.abs(cz - q[2]) < hz + q[4] + 1.5 then ok = false end
				end
				if ok then
					table.insert(taken, { cx, cz, hx, hz })
					return cx, cz
				end
			end
			return nil, nil
		end
		if roofKind == "terrace" then
			for _ = 1, 3 do
				local cx, cz = spot(3, 1.2)
				if cx then piece("Part", "Planter", { 6, 1.6, 2.4 }, { cx, y + 0.8, cz }, yawBasis(0), { mat = "LeafyGrass", col = { 70, 130, 60 } }, { role = "decor" }) end
			end
		end
		if decor("hut", CL.hut) then
			local cx, cz = spot(4.5, 4.5)
			if cx then
				piece("Part", "StairHut", { 9, 9, 9 }, { cx, y + 4.5, cz }, yawBasis(0), { mat = uWall.mat, col = uWall.col }, { role = "hut", collide = true, shadow = true })
				piece("Part", "HutDoor", { 0.3, 7, 4 }, { cx - 4.6, y + 3.5, cz }, yawBasis(0), { mat = "Metal", col = { 70, 72, 76 } }, { role = "decor" })
			end
		end
		if decor("unit", CL.unit) then
			local cx, cz = spot(7, 7)
			if cx then put(FAM.roofUnit, cx, y + MODULES[FAM.roofUnit].h / 2 - 0.1, cz, if RC.num() < 0.5 then 0 else 90, { band = "roof" }) end
		end
		if decor("tank", CL.tank) then
			local cx, cz = spot(4.5, 4.5)
			if cx then
				piece("Part", "TankStand", { 7, 4, 7 }, { cx, y + 2, cz }, yawBasis(0), { mat = "Metal", col = { 60, 58, 56 } }, { role = "decor" })
				piece("Part", "WaterTank", { 7.5, 8, 7.5 }, { cx, y + 4 + 3.75, cz }, { { 0, 1, 0 }, { -1, 0, 0 }, { 0, 0, 1 } }, { mat = "WoodPlanks", col = { 120, 92, 66 } },
					{ role = "decor", shape = "Cylinder" })
			end
		end
		if lean < 5 and decor("skylight", CL.skylight) then
			local cx, cz = spot(3, 4)
			if cx then piece("Part", "Skylight", { 6, 1.2, 8 }, { cx, y + 0.6, cz }, yawBasis(0), { mat = "Glass", col = { 150, 196, 220 } }, { role = "decor", tr = 0.35 }) end
		end
		if lean < 5 and decor("vents", CL.vents) then
			for _ = 1, 2 do
				local cx, cz = spot(1, 1)
				if cx then piece("Part", "Vent", { 2, 2.2, 2 }, { cx, y + 1.1, cz }, yawBasis(0), { mat = "Metal", col = { 150, 152, 156 } }, { role = "decor" }) end
			end
		end
		if lean < 11 and decor("roofSign", CL.sign) then
			local w = math.min(24, (x1 - x0) * 0.7)
			piece("Part", "RoofSign", { w, 7, 0.5 }, { (x0 + x1) / 2, y + 5.5, Z(rr.k0 - 1) + 3 }, yawBasis(0), { mat = "SmoothPlastic", col = { 250, 244, 230 } }, { role = "decor" })
			piece("Part", "RoofSignPosts", { w * 0.8, 2, 0.4 }, { (x0 + x1) / 2, y + 1, Z(rr.k0 - 1) + 3.4 }, yawBasis(0), { mat = "Metal", col = { 60, 60, 64 } }, { role = "decor" })
		end
	end
	-- the terraces of lower boxes (setbacks, wings) under looks with terraces: a planter
	for _, b in boxes do
		if b.t < S and RF.terrace then
			local xs = {}
			for i = b.i0, b.i1 do
				if top[i][b.k0] == b.t then table.insert(xs, i) end
			end
			if #xs >= 2 then
				local i = xs[(id.geoSeed % #xs) + 1]
				piece("Part", "Planter", { 5, 1.5, 2 }, { (X(i - 1) + X(i)) / 2, flatTop(b.t) + 0.75, Z(b.k0 - 1) + 2.5 }, yawBasis(0), { mat = "LeafyGrass", col = { 70, 130, 60 } }, { role = "decor" })
			end
		end
	end

	------------------------------------------------------------------------------------------------------------------------
	-- THE ADD-ONS (the kit's and part-built ones), by the look's chances and the lean ladder
	------------------------------------------------------------------------------------------------------------------------
	local mainFront = nil
	for _, f in g do
		if f.role == "front" and (not mainFront or f.L > mainFront.L or (f.L == mainFront.L and f.pz < mainFront.pz)) then mainFront = f end
	end
	local marquee = lean < 11 and EX.marquee ~= nil and decor("marquee", EX.marquee)
	-- shop fronts: the kit's cloth awning over each shop window, its glass canopy over the shop door (or a marquee)
	if shop then
		for _, sl in shopFront do
			if sl.kind == "door" and not marquee then
				local x, z = at(sl.face, sl.s - 2.5)
				put(FAM.canopy, x, 0, z, sl.face.yaw, { band = "addon" })
			elseif sl.kind == "win" then
				local x, z = at(sl.face, sl.s)
				put(FAM.awning, x, 0, z, sl.face.yaw, { band = "addon", len = 15, fabric = id.cloth })
			end
		end
	end
	if marquee then
		local neon = id.neonCol or { 255, 64, 160 }
		for _, ds in doorSlots do
			if ds.kind == "door" then
				local f = ds.face
				faceBox(f, "Marquee", 5, 1.4, 17, ds.s + 7.5, 2.5, 11.6, { mat = "SmoothPlastic", col = { 30, 30, 34 } }, { role = "decor" })
				faceBox(f, "MarqueeNeon", 0.3, 0.4, 17.2, ds.s + 7.5, 5.1, 11.2, { mat = "Neon", col = neon }, { role = "decor" })
			end
		end
	end
	if lean < 11 and EX.sign and mainFront and decor("sign", EX.sign) and (shop or decor("signAny", 0.4)) then
		local w = math.max(6, math.min(18, mainFront.L - 10))
		local y = if S >= 2 then ST + 2.4 else ST + capH + 1.4
		faceBox(mainFront, "SignBoard", 0.4, 2.6, w, mainFront.L / 2, if S >= 2 then 0.6 else 1.6, y, { mat = "SmoothPlastic", col = id.signCol or { 30, 30, 36 } }, { role = "decor" })
	end
	if lean < 11 and EX.neon and decor("neon", EX.neon) and mainFront then
		local neon = id.neonCol or { 255, 64, 160 }
		local Htop = 0
		for i = 1, nx do Htop = math.max(Htop, top[i][1]) end
		local fH = Htop * ST
		faceBox(mainFront, "NeonLine", 0.3, 0.35, mainFront.L - 1, mainFront.L / 2, 1.0, fH - 0.6, { mat = "Neon", col = neon }, { role = "decor" })
		if mainFront.cs and mainFront.ce and fH > 15 then
			faceBox(mainFront, "NeonEdge", 0.3, fH - 2, 0.35, 0.6, 1.0, fH / 2, { mat = "Neon", col = neon }, { role = "decor" })
			faceBox(mainFront, "NeonEdge", 0.3, fH - 2, 0.35, mainFront.L - 0.6, 1.0, fH / 2, { mat = "Neon", col = neon }, { role = "decor" })
		end
	end
	-- balconies across the upper front: timber (a deck and its rail) or the kit's (on a 30 window module)
	if lean < 11 and EX.balcony and S >= 2 and decor("balcony", EX.balconyP or 0.5) then
		if EX.balcony == "timber" then
			local wood = { mat = "WoodPlanks", col = EX.wood or { 70, 50, 38 } }
			for _, bd in bands do
				for l = bd.l0, bd.l1 do
					for _, f in P.faces[bd.l0] do
						if f.role == "front" and f.L >= 15 then
							local len = f.L - 1.5
							faceBox(f, "Balcony", 3.6, 0.6, len, f.L / 2, 1.8, l * ST - 0.3, wood, { role = "decor" })
							faceBox(f, "BalconyRail", 0.4, 2.6, len, f.L / 2, 3.4, l * ST + 1.3, wood, { role = "decor" })
						end
					end
				end
			end
		else
			for _, wnd in upperWindows do
				if wnd.face.role == "front" and wnd.w == 30 then
					local f = wnd.face
					local x, z = at(f, wnd.s - 15)
					put(FAM.balcony, x - f.nx * 2.02, wnd.y + 0.12, z - f.nz * 2.02, f.yaw, { band = "accent" })
				end
			end
		end
	end
	-- shutters beside the narrow windows (style B's 7.5 modules: the window 2.66 wide), flower boxes under the front ones
	local doShutters = lean < 7 and id.shutterCol ~= nil and decor("shutters", EX.shutters)
	local doFlowers = lean < 5 and id.flowerCol ~= nil and decor("flowers", EX.flowers)
	for _, wnd in upperWindows do
		if wnd.face.role == "front" and wnd.w == 7.5 then
			local f = wnd.face
			if doShutters and wnd.style == "B" then
				for _, sd in { -1, 1 } do
					faceBox(f, "Shutter", 0.25, 7.4, 1.3, wnd.s + sd * 2.08, 0.15, wnd.y + 9, { mat = "WoodPlanks", col = id.shutterCol }, { role = "decor" })
				end
			end
			if doFlowers then
				local wdt = if wnd.style == "B" then 3.4 else 5.2
				local sill = if wnd.style == "B" then 5.4 else 4.4
				faceBox(f, "FlowerBox", 1.1, 1.0, wdt, wnd.s, if wnd.style == "A" then 1.35 else 0.55, wnd.y + sill - 0.5, { mat = "LeafyGrass", col = id.flowerCol }, { role = "decor" })
			end
		end
	end
	if lean < 5 and EX.planters and decor("planters", EX.planters) then
		local n = 0
		for _, wnd in upperWindows do
			if n < 2 and wnd.face.role == "front" and wnd.w == 7.5 and (wnd.face.key + n) % 2 == 0 then
				local f = wnd.face
				local x, z = at(f, wnd.s - 0.24)
				put(FAM.planter, x + f.nx * 0.5, wnd.y + 4.6, z + f.nz * 0.5, f.yaw + 180, { band = "dress" })
				n += 1
			end
		end
	end
	if lean < 5 and EX.winUnits and decor("winUnits", EX.winUnits) then
		local n = 0
		for j, wnd in upperWindows do
			if n < 2 and wnd.face.role == "side" and wnd.w == 7.5 and (wnd.face.key + j) % 3 == 0 then
				local f = wnd.face
				local x, z = at(f, wnd.s)
				put(FAM.winUnit, x - f.nx * 0.45, wnd.y + 5.9, z - f.nz * 0.45, f.yaw + 180, { band = "dress" })
				n += 1
			end
		end
	end
	-- a fire escape on the widest side with a run of 15 (three storeys and up): its lower flight, an upper one a storey
	if lean < 7 and EX.fireEscape and S >= 3 and decor("fire", EX.fireEscape) and P.faces[1] then
		local best = nil
		for _, f in P.faces[1] do
			if f.role == "side" and f.s1 - f.s0 >= 15 and (not best or f.s1 - f.s0 > best.s1 - best.s0) then best = f end
		end
		if best then
			local f = best
			local x, z = at(f, f.s0 + 7.5)
			local yU = 2 * ST + 1.36
			put(FAM.escLow, x + f.nx * 3.43, yU - 5.65, z + f.nz * 3.43, f.yaw, { band = "addon" })
			for l = 2, S - 1 do
				local onIt = false
				for _, ff in P.faces[l] or {} do
					if ff.a0 == f.a0 and ff.b0 == f.b0 and ff.nx == f.nx and ff.nz == f.nz then onIt = true end
				end
				if onIt or l == 2 then put(FAM.escUp, x + f.nx * 2.78, l * ST + 1.36, z + f.nz * 2.78, f.yaw, { band = "addon" }) end
			end
		end
	end
	-- a porch at the front door (the towns): a deck, a step, two posts, its roof
	if lean < 11 and EX.porch and decor("porch", EX.porch) then
		local wood = { mat = "WoodPlanks", col = EX.wood or { 244, 244, 240 } }
		for _, ds in doorSlots do
			if ds.kind == "door" and ds.face.role == "front" then
				local f = ds.face
				local c = ds.s + 7.5
				faceBox(f, "PorchDeck", 6, 0.8, 13, c, 3, 0.4, { mat = "WoodPlanks", col = { 150, 120, 90 } }, { role = "decor" })
				faceBox(f, "PorchStep", 2, 0.4, 7, c, 7, 0.2, { mat = "WoodPlanks", col = { 150, 120, 90 } }, { role = "decor" })
				for _, sd in { -1, 1 } do
					faceBox(f, "PorchPost", 0.7, 10, 0.7, c + sd * 5.8, 5.6, 5.8, wood, { role = "decor" })
				end
				faceBox(f, "PorchRoof", 6.8, 0.6, 14, c, 3.2, 11.1, look3(RF.cover), { role = "decor" })
			end
		end
	end
	-- the corner column of a notch's arcade
	for _, b in boxes do
		if b.role == "over" then
			local xc = if b.i0 == 1 then X(0) + 0.9 else X(nx) - 0.9
			piece("Part", "Column", { 1.8, ST, 1.8 }, { xc, ST / 2, Z(0) + 0.9 }, yawBasis(0), { mat = gWall.mat, col = gWall.col }, { role = "column", collide = true, shadow = true })
		end
	end
	-- features: a clock in the front gable (or high on the front), a hanging sign (Highstep's town hall and inn)
	for _, ft in spec.features or {} do
		if ft == "clock" and mainFront then
			local y = if pitched then roofBase + 4.5 else S * ST - 6
			local x, z = at(mainFront, mainFront.L / 2)
			piece("Part", "Clock", { 0.4, 7, 7 }, { x + mainFront.nx * 0.9, y, z + mainFront.nz * 0.9 }, yawBasis(mainFront.yaw), { mat = "SmoothPlastic", col = { 238, 230, 210 } },
				{ role = "decor", shape = "Cylinder" })
		elseif ft == "sign" and mainFront then
			faceBox(mainFront, "SignArm", 4, 0.3, 0.3, 4, 2, ST + 1.6, { mat = "Metal", col = { 50, 50, 54 } }, { role = "decor" })
			faceBox(mainFront, "SignHang", 3.4, 3.6, 0.3, 4, 3.2, ST - 0.6, { mat = "WoodPlanks", col = { 150, 40, 36 } }, { role = "decor" })
		end
	end

	------------------------------------------------------------------------------------------------------------------------
	-- the plan's numbers
	------------------------------------------------------------------------------------------------------------------------
	local n = 0
	for _, e in P.mods do n += MODULES[e.m].parts end
	n += #P.pieces
	P.parts = n
	P.capCount = capCount
	P.height = extentTop
	P.door = if #doorSlots > 0 then Kit.DOOR else 0
	local over = 2.2
	if pitched then over = math.max(over, (RF.eave or 0) + 0.5, (RF.verge or 0) + 0.5) end
	P.size = { W + 2 * over, extentTop + Kit.FOOT, D + 2 * over }
	return P
end

function Kit.plan(spec0: any): any
	local spec = Kit.normalise(spec0)
	local LK = LOOKS[spec.look]
	local id = identity(spec, LK)
	local cap = Kit.cap(spec)
	local P
	for lean = 0, #Kit.LEAN do
		P = compose(spec, id, lean)
		if P.parts <= cap then break end
	end
	P.cap = cap
	P.overCap = P.parts > cap
	return P
end

function Kit.estimate(spec: any): number
	if game and Kit.ready == nil then pcall(Kit.prepare) end
	return Kit.plan(spec).parts
end
