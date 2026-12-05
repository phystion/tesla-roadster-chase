-- map-expansion/tools/kickwall_fill.lua (2026-11-22, the coordinator, while the map session could not be reached): THE KICK WALLS
-- CLOSED. The user, their Studio camera on Map.MXLand.RoadStuntsmain.kickwall_2: "why is this ramp cut off fix that".
-- As 62_roadstunts.lua built it, bands 4 .. 6 of the quarter pipe ended on a slanted edge before the lip (s = Ls) and under the
-- lip stood only the paving and the three low bands: from the road the banked surface stopped on a diagonal and a dark hollow
-- showed under the leaning wall. This tool changes the pieces that stand, in place (a rebuild by 62 needs 63 undone first):
--   1. bands 4 .. 6 run square to Ls (their slanted end triangles are taken out to ServerStorage.MXRemoved.KickwallFill,
--      their slabs are lengthened: the old Size / CFrame are kept in attributes KWSize / KWCFrame);
--   2. an INFILL closes the hollow: flat triangles (two WedgeParts each, named Infill, attribute KWFill) from the top edge
--      of band 3 (and, where the low bands fall away at the end, along their slanted ends down to the deck) up to the lip's
--      lower edge (band 7's low edge on each bent sheet). Solid, dark as the backing, not a ride panel (no Stick tag).
-- 62_roadstunts.lua's kickWall has the same two changes, so a rebuild gives the same thing.
--   local run = loadstring(source)()   return run("dry" | "apply" | "undo")
-- Edit mode, the main place only. Geometry numbers = 62_roadstunts.lua's (HALF, F, WALL, KICK); the frame is read from each
-- model's attributes Origin / Travel / Right (proved against its own Rail before anything is written).
local ServerStorage = game:GetService("ServerStorage")
local CH = game:GetService("ChangeHistoryService")
local V3, Y = Vector3.new, Vector3.yAxis

local HALF, F = 33, 12
local WALL = { R = 20, nq = 8, H = 30 }
local KICK = { Ls = 250, seg = { 18, 18, 48 }, step = math.rad(4) }
local T = 1.6
local KEEP = "KickwallFill"

local function pipe(R, nq, tops)
	local P = { { 0, 0 } }
	for k = 1, nq do
		local th = (math.pi / 2) * k / nq
		table.insert(P, { R * math.sin(th), R * (1 - math.cos(th)) })
	end
	for _, h in tops do table.insert(P, { R, h }) end
	return P
end
local function sheet(origin, ax, out, P)
	local S = { P = P, ax = ax, out = out }
	function S.pt(d, h, s) return origin + out * d + Y * h + ax * s end
	function S.band(i)
		local a, b = P[i], P[i + 1]
		local dd, dh = b[1] - a[1], b[2] - a[2]
		local w = math.sqrt(dd * dd + dh * dh)
		return (out * dd + Y * dh) / w, (out * -dh + Y * dd) / w, w, a, b
	end
	return S
end
-- where 62's slab / tri put a band's box and its end triangle
local function slabCF(S, i, s0, s1)
	local ux, n, w, a, b = S.band(i)
	local c = S.pt((a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (s0 + s1) / 2)
	return CFrame.fromMatrix(c - n * (T / 2), ux, n), V3(w + 0.12, T, s1 - s0)
end
local function triPos(S, i, sB, sA)
	local ux, n, w, a = S.band(i)
	return S.pt(a[1], a[2], sB) + S.ax * (sA - sB) / 2 + ux * w / 2 - n * (T / 2)
end

-- a flat triangle a b c as two WedgeParts, its front face on the triangle, the body `thick` behind it (away from `front`)
local function fillTri(parent, a, b, c, thick, front, look, made)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local cross = ac:Cross(ab)
	if cross.Magnitude < 1e-3 then return end
	local right = cross.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	if height < 0.06 then return end
	local f = if right:Dot(front) >= 0 then right else -right
	local shift = -f * (thick / 2)
	for k = 1, 2 do
		local leg = if k == 1 then ab else ac
		local len = math.abs(leg:Dot(back))
		if len >= 0.06 then
			local p = Instance.new("WedgePart")
			p.Anchored, p.CanTouch, p.CastShadow = true, false, false
			p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			p.Material, p.Color, p.MaterialVariant = look.Material, look.Color, look.MaterialVariant
			p.Name = "Infill"
			p.Size = V3(thick, height, len)
			local mid = (a + (if k == 1 then b else c)) / 2 + shift
			p.CFrame = if k == 1 then CFrame.fromMatrix(mid, right, up, back) else CFrame.fromMatrix(mid, -right, up, -back)
			p:SetAttribute("MX", true)
			p:SetAttribute("KWFill", true)
			p.Parent = parent
			table.insert(made, p)
		end
	end
end

local function near(p, want, tol) return (p - want).Magnitude <= (tol or 0.15) end

local function plan(m)
	local q0, td, right = m:GetAttribute("Origin"), m:GetAttribute("Travel"), m:GetAttribute("Right")
	assert(typeof(q0) == "Vector3" and typeof(td) == "Vector3" and typeof(right) == "Vector3", m.Name .. ": no frame attributes")
	td, right = td.Unit, right.Unit
	local top = q0.Y
	local function at(s, d, h) return V3(q0.X, top + h, q0.Z) + td * s + right * (HALF + d) end
	local R, n, Ls = WALL.R, WALL.nq + 1, KICK.Ls
	local P = pipe(R, WALL.nq, { WALL.H })
	local S = sheet(at(0, 0, 0), td, right, P)
	-- proof of the frame: the piece's first Rail runs from s = n F to Ls - 0.2 at (R - 0.35, H + 0.3)
	local railAt = (S.pt(R - 0.35, WALL.H + 0.3, n * F) + S.pt(R - 0.35, WALL.H + 0.3, Ls - 0.2)) / 2
	local proved = false
	for _, d in m:GetChildren() do
		if d.Name == "Rail" and d:IsA("BasePart") and near(d.Position, railAt, 0.2) then proved = true end
	end
	local out = { model = m, proved = proved, slabs = {}, tris = {}, S = S, P = P, at = at, td = td, right = right }
	local shells = {}
	for _, d in m:GetChildren() do
		if d.Name == "Shell" and d:IsA("BasePart") then table.insert(shells, d) end
	end
	for i = 4, 6 do
		local a, b = (i - 1) * F, Ls - (i - 4) * F
		local cfOld = slabCF(S, i, a + F, b - F)
		local cfNew, sizeNew = slabCF(S, i, a + F, Ls)
		local tp = triPos(S, i, b - F, b)
		for _, d in shells do
			if d:IsA("WedgePart") then
				if near(d.Position, tp) then out.tris[i] = d end
			elseif near(d.Position, cfOld.Position) then
				out.slabs[i] = { part = d, cf = cfNew, size = sizeNew, state = "old" }
			elseif near(d.Position, cfNew.Position) and math.abs(d.Size.Z - sizeNew.Z) < 0.1 then
				out.slabs[i] = { part = d, cf = cfNew, size = sizeNew, state = "new" }
			end
		end
	end
	-- the lip's lower edge (band 7's low edge) on its three bent sheets, and the low bands' top line / falling end
	local origin, ang = at(Ls, 0, 0), 0
	local sheets = {}
	for j, len in KICK.seg do
		ang += KICK.step
		local ax = td * math.cos(ang) - right * math.sin(ang)
		local o = right * math.cos(ang) + td * math.sin(ang)
		sheets[j] = sheet(origin, ax, o, P)
		origin += ax * len
	end
	local E = Ls + KICK.seg[1] + KICK.seg[2] + KICK.seg[3]
	local p7, p4, p3, p2 = P[7], P[4], P[3], P[2]
	local A = {
		S.pt(p4[1], p4[2], Ls), S.pt(p4[1], p4[2], Ls + 18), S.pt(p4[1], p4[2], Ls + 36), S.pt(p4[1], p4[2], E - 3 * F),
		S.pt(p3[1], p3[2], E - 2 * F), S.pt(p2[1], p2[2], E - F), S.pt(0, 0, E),
	}
	local B = {
		sheets[1].pt(p7[1], p7[2], 0), sheets[2].pt(p7[1], p7[2], 0), sheets[3].pt(p7[1], p7[2], 0), sheets[3].pt(p7[1], p7[2], 12),
		sheets[3].pt(p7[1], p7[2], 24), sheets[3].pt(p7[1], p7[2], 36), sheets[3].pt(p7[1], p7[2], 48),
	}
	out.A, out.B = A, B
	out.joint = S.pt(p7[1], p7[2], Ls) -- band 6's top corner where it now ends
	return out
end

local function has(m)
	for _, d in m:GetChildren() do
		if d:GetAttribute("KWFill") then return true end
	end
	return false
end

return function(mode)
	assert(mode == "dry" or mode == "apply" or mode == "undo", "mode: dry | apply | undo")
	assert(game.PlaceId == 122379697375766, "the main place only")
	local land = workspace.Map.MXLand
	local lines = {}
	local pieces = {}
	for _, folder in land:GetChildren() do
		if string.sub(folder.Name, 1, 10) == "RoadStunts" then
			for _, m in folder:GetChildren() do
				if m:GetAttribute("Kind") == "kickwall" then table.insert(pieces, m) end
			end
		end
	end
	if mode == "undo" then
		CH:SetWaypoint("Before kick wall infill undone")
		local keep = ServerStorage:FindFirstChild("MXRemoved") and ServerStorage.MXRemoved:FindFirstChild(KEEP)
		for _, m in pieces do
			local gone, back, short = 0, 0, 0
			for _, d in m:GetChildren() do
				if d:GetAttribute("KWFill") then
					d:Destroy()
					gone += 1
				elseif typeof(d:GetAttribute("KWCFrame")) == "CFrame" then
					d.Size, d.CFrame = d:GetAttribute("KWSize"), d:GetAttribute("KWCFrame")
					d:SetAttribute("KWSize", nil)
					d:SetAttribute("KWCFrame", nil)
					short += 1
				end
			end
			for _, d in (if keep then keep:GetChildren() else {}) do
				if d:GetAttribute("KWModel") == m:GetFullName() then
					d:SetAttribute("KWModel", nil)
					d.Parent = m
					back += 1
				end
			end
			table.insert(lines, ("%s: %d infill parts out, %d slabs short again, %d end triangles back"):format(m:GetFullName(), gone, short, back))
		end
		CH:SetWaypoint("Kick wall infill undone")
		return "UNDONE\n" .. table.concat(lines, "\n")
	end
	local plans = {}
	for _, m in pieces do
		local pl = plan(m)
		local okS, okT = 0, 0
		for i = 4, 6 do
			if pl.slabs[i] then okS += 1 end
			if pl.tris[i] then okT += 1 end
		end
		pl.ready = pl.proved and okS == 3 and (okT == 3 or has(m))
		table.insert(lines, ("%s: frame proved %s, band 4-6 slabs found %d / 3, their end triangles %d / 3, infill there already %s"):format(m:GetFullName(), tostring(pl.proved), okS, okT, tostring(has(m))))
		table.insert(plans, pl)
	end
	if mode == "dry" then
		return "DRY (" .. #pieces .. " kick walls)\n" .. table.concat(lines, "\n")
	end
	for _, pl in plans do
		if not pl.ready or has(pl.model) then
			return "REFUSED, nothing written (a piece is not as 62 built it, or is filled already)\n" .. table.concat(lines, "\n")
		end
	end
	CH:SetWaypoint("Before kick walls closed (bands square to the lip, infill under it)")
	local keepRoot = ServerStorage:FindFirstChild("MXRemoved") or Instance.new("Folder")
	keepRoot.Name = "MXRemoved"
	keepRoot.Parent = ServerStorage
	local keep = keepRoot:FindFirstChild(KEEP) or Instance.new("Folder")
	keep.Name = KEEP
	keep.Parent = keepRoot
	for _, pl in plans do
		local m = pl.model
		local look
		for _, d in m:GetChildren() do
			if d.Name == "Backing" and d:IsA("BasePart") then look = { Material = d.Material, Color = d.Color, MaterialVariant = d.MaterialVariant } end
		end
		assert(look, "no backing to take the dark look from")
		for i = 4, 6 do
			local s = pl.slabs[i]
			if s.state == "old" then
				s.part:SetAttribute("KWSize", s.part.Size)
				s.part:SetAttribute("KWCFrame", s.part.CFrame)
				s.part.Size, s.part.CFrame = s.size, s.cf
			end
			local t = pl.tris[i]
			if t then
				t:SetAttribute("KWModel", m:GetFullName())
				t.Parent = keep
			end
		end
		local made = {}
		local front = -pl.right
		local A, B = pl.A, pl.B
		-- (the small corner between band 6's square end and the first bent sheet)
		fillTri(m, A[1], pl.joint, B[1], T, front, look, made)
		for k = 1, #A - 1 do
			fillTri(m, A[k], A[k + 1], B[k + 1], T, front, look, made)
			fillTri(m, A[k], B[k + 1], B[k], T, front, look, made)
		end
		table.insert(lines, ("%s: bands 4-6 square to the lip, %d infill parts"):format(m:GetFullName(), #made))
	end
	CH:SetWaypoint("Kick walls closed (bands square to the lip, infill under it)")
	return "APPLIED\n" .. table.concat(lines, "\n")
end
