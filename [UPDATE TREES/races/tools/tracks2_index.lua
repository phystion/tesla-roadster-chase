-- races-tracks (tracks2): a box index of every BasePart under workspace.Map (CanQuery false ones too: lamp arms and
-- heads, signal heads, sign blades, foliage... spatial queries never see those), for overlap tests by maths (oriented
-- boxes, separating axes). MeshParts / wedges / cylinders count as their bounding box (conservative). Edit mode, reads only.
--   local I = loadstring(HS:GetAsync(BASE .. "tools/tracks2_index.lua", true))()
--   local idx = I.build()                     -- ~33k parts, 32-stud cells
--   idx:hits(cf, size, opts?) -> { BasePart } -- parts whose box overlaps the box (cf, size)
--     opts.minTop  = number: ignore parts whose top is under this world Y (the ground a pylon stands on)
--     opts.skipTransparent = true: ignore invisible parts (Transparency >= 0.95)
local I = {}

local CELL = 32

local function corners(cf: CFrame, h: Vector3): (Vector3, Vector3)
	-- world AABB of an oriented box
	local r = cf.RightVector * h.X
	local u = cf.UpVector * h.Y
	local l = cf.LookVector * h.Z
	local e = Vector3.new(math.abs(r.X) + math.abs(u.X) + math.abs(l.X), math.abs(r.Y) + math.abs(u.Y) + math.abs(l.Y), math.abs(r.Z) + math.abs(u.Z) + math.abs(l.Z))
	return cf.Position - e, cf.Position + e
end

-- separating axis test for two oriented boxes (half sizes ha, hb)
local function overlap(ca: CFrame, ha: Vector3, cb: CFrame, hb: Vector3): boolean
	local A = { ca.RightVector, ca.UpVector, ca.LookVector }
	local Bv = { cb.RightVector, cb.UpVector, cb.LookVector }
	local ea = { ha.X, ha.Y, ha.Z }
	local eb = { hb.X, hb.Y, hb.Z }
	local t = cb.Position - ca.Position
	local R = {}
	local AR = {}
	for i = 1, 3 do
		R[i] = {}
		AR[i] = {}
		for j = 1, 3 do
			R[i][j] = A[i]:Dot(Bv[j])
			AR[i][j] = math.abs(R[i][j]) + 1e-6
		end
	end
	local T = { t:Dot(A[1]), t:Dot(A[2]), t:Dot(A[3]) }
	for i = 1, 3 do
		local rb = eb[1] * AR[i][1] + eb[2] * AR[i][2] + eb[3] * AR[i][3]
		if math.abs(T[i]) > ea[i] + rb then
			return false
		end
	end
	for j = 1, 3 do
		local ra = ea[1] * AR[1][j] + ea[2] * AR[2][j] + ea[3] * AR[3][j]
		local tj = T[1] * R[1][j] + T[2] * R[2][j] + T[3] * R[3][j]
		if math.abs(tj) > ra + eb[j] then
			return false
		end
	end
	for i = 1, 3 do
		local i1, i2 = i % 3 + 1, (i + 1) % 3 + 1
		for j = 1, 3 do
			local j1, j2 = j % 3 + 1, (j + 1) % 3 + 1
			local ra = ea[i1] * AR[i2][j] + ea[i2] * AR[i1][j]
			local rb = eb[j1] * AR[i][j2] + eb[j2] * AR[i][j1]
			local tt = math.abs(T[i2] * R[i1][j] - T[i1] * R[i2][j])
			if tt > ra + rb then
				return false
			end
		end
	end
	return true
end
I.overlap = overlap

-- breathe (optional): called every part; it yields now and then (task.wait) so a long build never freezes Studio
-- (the user may be play testing in the same Studio)
function I.build(root: Instance?, breathe: (() -> ())?)
	root = root or workspace:FindFirstChild("Map")
	local cells: { [number]: { any } } = {}
	local n = 0
	local function key(cx: number, cz: number): number
		return (cx + 4096) * 8192 + (cz + 4096)
	end
	for _, p in (root :: Instance):GetDescendants() do
		if breathe then
			breathe()
		end
		if p:IsA("BasePart") then
			local h = p.Size / 2
			local mn, mx = corners(p.CFrame, h)
			local rec = { p = p, cf = p.CFrame, h = h, top = mx.Y, bottom = mn.Y }
			for cx = math.floor(mn.X / CELL), math.floor(mx.X / CELL) do
				for cz = math.floor(mn.Z / CELL), math.floor(mx.Z / CELL) do
					local k = key(cx, cz)
					local c = cells[k]
					if not c then
						c = {}
						cells[k] = c
					end
					table.insert(c, rec)
				end
			end
			n += 1
		end
	end
	local idx = { count = n }
	function idx:hits(cf: CFrame, size: Vector3, opts: any?): { BasePart }
		opts = opts or {}
		local h = size / 2
		local mn, mx = corners(cf, h)
		local seen = {}
		local out = {}
		for cx = math.floor(mn.X / CELL), math.floor(mx.X / CELL) do
			for cz = math.floor(mn.Z / CELL), math.floor(mx.Z / CELL) do
				local c = cells[key(cx, cz)]
				if c then
					for _, rec in c do
						if not seen[rec] then
							seen[rec] = true
							if rec.top >= mn.Y and rec.bottom <= mx.Y
								and not (opts.minTop and rec.top < opts.minTop)
								and not (opts.skipTransparent and rec.p.Transparency >= 0.95)
								and overlap(cf, h, rec.cf, rec.h) then
								table.insert(out, rec.p)
							end
						end
					end
				end
			end
		end
		return out
	end
	return idx
end

return I
