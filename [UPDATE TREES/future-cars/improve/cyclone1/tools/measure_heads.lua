-- cyclone1 (CABIN 2026-11-24): the real seated R15 dummies (stand_cyclone.lua: the default R15 seated as round2's stand_cars.lua seats it,
-- scaled by DriverPose.fitScale as the game does) against the Lambro Cyclone's glass roof and its rails. READ-ONLY. LOCAL COPY cars2.
-- The car: the template's real meshes read back by asset id (AssetService:CreateEditableMeshAsync, cached in _G.R6_MESHES; rays hit both
-- faces). The dummies: Roblox does not let the default head's mesh be read ("no permission to load asset"), so the head is bracketed:
-- its BOX (an upper bound: the mesh fills less) and the ELLIPSOID inscribed in that box (a lower bound for a rounded head); the upper arms
-- and the torso are their real meshes (readable).
-- For a point p of the head, at its own (x, z): the roof's OUTSIDE = the first surface met coming down from y 8 (glass or body; the
-- Interior left out), the roof's UNDERSIDE = the first surface met going up from y 2.6 (the glass, a rail's inner skin, a closing face).
--   p over the underside = the head reaches into the roof there by p.y - underside; over the outside = it stands THROUGH by p.y - outside.
-- For a shoulder point (UpperTorso and the outer upper arm, every vertex over y 2.4) at its own (y, z): the side's INSIDE = the first
-- surface met going out from x = +-1.3 (the seat's middle line), the side's OUTSIDE = the first met coming in from x = +-6.
-- Every number in the car frame (wheels on y 0, -Z nose, +X right). Returns the text; also _G.CYC1_HEADS.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local RS = game:GetService("ReplicatedStorage")
local AS = game:GetService("AssetService")
_G.R6_MESHES = _G.R6_MESHES or {}
local C = _G.CYC1_STAND and _G.CYC1_STAND.cars.Cyclone
assert(C, "run stand_cyclone.lua first")
local B = C.built.Cyclone_Screens_Dummy
local carCF = B.cf
local tpl = RS.RoadsterAssets.Bodies.Cyclone
local function meshOf(id)
	local em = _G.R6_MESHES[id]
	if em == nil then
		local ok, r = pcall(function()
			return AS:CreateEditableMeshAsync(Content.fromUri(id), { FixedSize = true })
		end)
		em = ok and r or false
		_G.R6_MESHES[id] = em
	end
	return em or nil
end
local M = {}
for _, p in tpl:GetChildren() do
	if p:IsA("MeshPart") then
		M[p.Name] = { em = meshOf(p.MeshId), c = tpl.PrimaryPart.CFrame:ToObjectSpace(p.CFrame) }
	end
end
local BODY = { "Paint", "CabinTrim", "Trim", "Glass", "GlassRoof" }
local function first(names, o, dir)
	local best, who = math.huge, nil
	for _, n in names do
		local m = M[n]
		local _, pt = m.em:RaycastLocal(m.c:PointToObjectSpace(o), m.c:VectorToObjectSpace(dir))
		if pt then
			local d = (m.c:PointToWorldSpace(pt) - o).Magnitude
			if d < best then best, who = d, n end
		end
	end
	return if who then best else nil, who
end
local function boxAndEllipsoid(part)
	local cf = carCF:ToObjectSpace(part.CFrame)
	local h = part.Size / 2
	local box, ell = {}, {}
	for i = -4, 4 do
		for j = -4, 4 do
			for _, f in { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } } do
				local u, w = i / 4, j / 4
				local q = if f[1] ~= 0 then Vector3.new(f[1], u, w) elseif f[2] ~= 0 then Vector3.new(u, f[2], w) else Vector3.new(u, w, f[3])
				box[#box + 1] = cf * (q * h)
				ell[#ell + 1] = cf * (q.Unit * h)
			end
		end
	end
	return box, ell
end
local function meshPoints(part)
	local em = part:IsA("MeshPart") and part.MeshId ~= "" and meshOf(part.MeshId)
	if not em then return nil end
	local cf = carCF:ToObjectSpace(part.CFrame)
	local ms = part.MeshSize
	local sc = Vector3.new(part.Size.X / ms.X, part.Size.Y / ms.Y, part.Size.Z / ms.Z)
	local pts = {}
	for _, v in em:GetVertices() do pts[#pts + 1] = cf * (em:GetPosition(v) * sc) end
	return pts
end
-- the head's points against the roof: the most into the roof and through it, by what is over it
local function headVsRoof(pts)
	local r = { top = -math.huge, into = -math.huge, intoWho = "", intoAt = "", through = -math.huge, throughWho = "", throughAt = "",
		railInto = -math.huge, glassThrough = -math.huge, glassInto = -math.huge, railThrough = -math.huge }
	for _, p in pts do
		r.top = math.max(r.top, p.Y)
		local dDown, outWho = first(BODY, Vector3.new(p.X, 8, p.Z), Vector3.new(0, -8, 0))
		local dUp, underWho = first(BODY, Vector3.new(p.X, 2.6, p.Z), Vector3.new(0, 5, 0))
		if dDown and dUp then
			local outside, underside = 8 - dDown, 2.6 + dUp
			local into, through = p.Y - underside, p.Y - outside
			if into > r.into then r.into, r.intoWho, r.intoAt = into, underWho, string.format("(%.2f, %.3f, %.2f)", p.X, p.Y, p.Z) end
			if through > r.through then r.through, r.throughWho, r.throughAt = through, outWho, string.format("(%.2f, %.3f, %.2f)", p.X, p.Y, p.Z) end
			if outWho == "GlassRoof" then
				r.glassThrough = math.max(r.glassThrough, through)
				r.glassInto = math.max(r.glassInto, into)
			elseif outWho == "Paint" then
				r.railInto = math.max(r.railInto, into)
				r.railThrough = math.max(r.railThrough, through)
			end
		end
	end
	return r
end
local function f3(x)
	return if x == -math.huge then "none" else string.format("%.3f", x)
end

local out, res = {}, {}
for _, who in { { "driver", B.dummy, -1, B.dummyMeasure }, { "passenger", B.passenger, 1, B.passengerMeasure } } do
	local name, dummy, side, dm = who[1], who[2], who[3], who[4] or {}
	local head = dummy:FindFirstChild("Head")
	local hc = carCF:ToObjectSpace(head.CFrame)
	local box, ell = boxAndEllipsoid(head)
	local gd = first({ "GlassRoof" }, Vector3.new(hc.X, 8, hc.Z), Vector3.new(0, -8, 0))
	out[#out + 1] = string.format("%s: default R15 x%.3f (DriverPose.fitScale; unscaled head top %.3f); head centre (%.3f, %.3f, %.3f), box %.3f x %.3f x %.3f; the glass roof's outside straight over the head's centre at y %s",
		name, dm.scale or 1, dm.headTopUnscaled or -1, hc.X, hc.Y, hc.Z, head.Size.X, head.Size.Y, head.Size.Z, if gd then string.format("%.3f", 8 - gd) else "none")
	local R = {}
	for _, S in { { "box (upper bound)", box }, { "ellipsoid (lower bound)", ell } } do
		local r = headVsRoof(S[2])
		R[S[1]] = r
		out[#out + 1] = string.format("   head as its %s: top %.3f; the most into the roof %s at %s (under %s), the most THROUGH it %s at %s (outside = %s); under the glass roof: into %s, through %s; under the body-colour rails / strip: into %s, through %s",
			S[1], r.top, f3(r.into), r.intoAt, r.intoWho, f3(r.through), r.throughAt, r.throughWho, f3(r.glassInto), f3(r.glassThrough), f3(r.railInto), f3(r.railThrough))
	end
	-- the shoulders
	local sh = { least = math.huge, past = -math.huge, outsidePast = -math.huge, who = "", at = "", n = 0 }
	local how = {}
	for _, pn in { "UpperTorso", if side < 0 then "LeftUpperArm" else "RightUpperArm" } do
		local part = dummy:FindFirstChild(pn)
		local pts = part and meshPoints(part)
		how[#how + 1] = pn .. (if pts then " mesh " .. #pts else " NO MESH")
		for _, p in pts or {} do
			if p.Y < 2.4 then continue end
			sh.n += 1
			local dOut, inWho = first(BODY, Vector3.new(side * 1.3, p.Y, p.Z), Vector3.new(side * 5, 0, 0))
			local dIn = first(BODY, Vector3.new(side * 6, p.Y, p.Z), Vector3.new(-side * 5, 0, 0))
			if dOut then
				local inner = side * 1.3 + side * dOut
				local gap = side * (inner - p.X) -- + = clear of the side's inside
				if gap < sh.least then sh.least, sh.who, sh.at = gap, inWho, string.format("%s (%.2f, %.3f, %.2f)", pn, p.X, p.Y, p.Z) end
			end
			if dIn then
				local outer = side * 6 - side * dIn
				sh.outsidePast = math.max(sh.outsidePast, side * (p.X - outer))
			end
		end
	end
	out[#out + 1] = string.format("   shoulders (%s; %d points over y 2.4): the least gap to the side's inside %.3f (%s, at %s; negative = into the side); the most past the side's OUTSIDE %s (negative = inside the car)",
		table.concat(how, ", "), sh.n, sh.least, sh.who, sh.at, f3(sh.outsidePast))
	-- the rails over the shoulders: the roof's underside straight over the outermost shoulder point
	res[name] = { head = R, shoulders = sh, centre = hc.Position }
end
_G.CYC1_HEADS = res
return table.concat(out, "\n")
