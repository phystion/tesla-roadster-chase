-- Neon Rider: smallest gap between each wheel's drawn solid (the glow ring r 1.798 x +-0.08, the tyre's elliptic tube centre 1.5,
-- semi 0.24 radial x 0.96 axial; inner glow / inner rings inside it) and every body part (exact box / wedge), at rest, the front steered
-- +-17, and risen to the row's arch. Model = _G.BIKE_GAP.model or the template. Returns lines.
assert(game.PlaceId == 0 and game.Name == "carsmodels.rbxl", "wrong place")
local cfg = _G.BIKE_GAP or {}
local m = cfg.model or game.ReplicatedStorage.RoadsterAssets.Bodies.NeonRider
local ARCH_RISE = cfg.rise or 0.09
local H = cfg.h or 0.03
local K = cfg.k or 1 -- the wheels scaled by K about their road contact (radii x K, axle height x K)
-- the wheel's meridian shapes (r, a): disc of the ring, ellipses of the tubes
local SHAPES = {
	{ kind = "disc", R = 1.798 * K, A = 0.08 },
	{ kind = "ell", c = 1.5 * K, sr = 0.24 * K, sa = 0.96 },
	{ kind = "ell", c = 1.25 * K, sr = 0.20 * K, sa = 0.96 },
	{ kind = "ell", c = 1.125 * K, sr = 0.18 * K, sa = 0.96 },
}
local ELL = {}
for i = 0, 359 do
	local t = math.rad(i)
	ELL[#ELL + 1] = { math.cos(t), math.sin(t) }
end
local function dist2(r, a)
	local best = math.huge
	for _, s in SHAPES do
		local d
		if s.kind == "disc" then
			local dr, da = r - s.R, math.abs(a) - s.A
			if dr <= 0 and da <= 0 then d = math.max(dr, da) else d = math.sqrt(math.max(dr, 0) ^ 2 + math.max(da, 0) ^ 2) end
		else
			local u, v = (r - s.c) / s.sr, a / s.sa
			if u * u + v * v <= 1 then
				d = -math.min(s.sr * (1 - math.sqrt(u * u + v * v)), s.sa * (1 - math.sqrt(u * u + v * v)))
			else
				d = math.huge
				for _, e in ELL do
					local pr, pa = s.c + s.sr * e[1], s.sa * e[2]
					local q = (r - pr) ^ 2 + (a - pa) ^ 2
					if q < d then d = q end
				end
				d = math.sqrt(d)
			end
		end
		if d < best then best = d end
	end
	return best
end
-- the hubs and the parts welded to them are the wheels
local wheelPart, hubs = {}, {}
for _, d in m:GetDescendants() do
	if d:IsA("BasePart") and d:GetAttribute("KitWheel") then hubs[#hubs + 1] = d; wheelPart[d] = true end
end
for _, d in m:GetDescendants() do
	if d:IsA("Weld") and d.Part0 and d.Part0:GetAttribute("KitWheel") then wheelPart[d.Part1] = true end
end
local function inside(p, lp)
	local h = p.Size / 2
	if math.abs(lp.X) > h.X or math.abs(lp.Y) > h.Y or math.abs(lp.Z) > h.Z then return false end
	if p:IsA("WedgePart") then return lp.Y * h.Z <= lp.Z * h.Y end
	return true
end
local out = {}
for _, hub in hubs do
	local front = hub:GetAttribute("KitWheel") == "FL"
	local c0 = Vector3.new(hub.Position.X, hub.Position.Y * (cfg.centreK or K), hub.Position.Z)
	for _, case in (if front then { { "rest", 0, 0 }, { "steer+17", 17, 0 }, { "steer-17", -17, 0 }, { "arch", 0, ARCH_RISE } } else { { "rest", 0, 0 }, { "arch", 0, ARCH_RISE } }) do
		local wf = CFrame.new(c0 + Vector3.new(0, case[3], 0)) * CFrame.Angles(0, math.rad(case[2]), 0) -- axle = wf X axis
		local worst, wp, wpart = math.huge, nil, nil
		local per = {}
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and not wheelPart[p] and p.Name ~= "ChassisRoot" and p.Transparency < 1 then
				local h = p.Size / 2
				-- only parts whose box comes within 2.3 of the axle
				local rel = wf:PointToObjectSpace(p.Position)
				if math.sqrt(rel.Y ^ 2 + rel.Z ^ 2) - h.Magnitude < 2.1 then
					local nx, ny, nz = math.max(1, math.ceil(p.Size.X / H)), math.max(1, math.ceil(p.Size.Y / H)), math.max(1, math.ceil(p.Size.Z / H))
					local pw = math.huge
					for ix = 0, nx do for iy = 0, ny do for iz = 0, nz do
						local lp = Vector3.new(-h.X + p.Size.X * ix / nx, -h.Y + p.Size.Y * iy / ny, -h.Z + p.Size.Z * iz / nz)
						if inside(p, lp) then
							local q = wf:PointToObjectSpace(p.CFrame:PointToWorldSpace(lp))
							local r = math.sqrt(q.Y * q.Y + q.Z * q.Z)
							if r < 2.2 then
								local d = dist2(r, q.X)
								if d < pw then pw = d end
								if d < worst then worst, wp, wpart = d, p.CFrame:PointToWorldSpace(lp), p end
							end
						end
					end end end
					if pw < 0.3 then per[#per + 1] = string.format("%s@(%.2f,%.2f,%.2f) %.3f", p.Name, p.Position.X, p.Position.Y, p.Position.Z, pw) end
				end
			end
		end
		out[#out + 1] = string.format("%s %s min %.3f at (%.2f,%.2f,%.2f) | %s", hub:GetAttribute("KitWheel"), case[1], worst, wp and wp.X or 0, wp and wp.Y or 0, wp and wp.Z or 0, table.concat(per, "; "))
	end
end
return table.concat(out, "\n")
