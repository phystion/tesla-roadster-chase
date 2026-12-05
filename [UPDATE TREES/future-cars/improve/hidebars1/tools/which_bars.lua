-- hidebars1 (HIDEBARS 2026-11-24): READ-ONLY. Why the bars still show in first person with the CanopyFrame hidden. On the stood car
-- Workspace.CarPreview.Screens.Solo_Cabin2 (restand_solo.lua; _G.HB1_STAND), the meshes read back by asset id (cached in _G.R6_MESHES):
--   (1) the first-person picture's UPPER half (eye = the row's eye, 100 x 67.7 degrees, pitch -5, 96 x 54 rays) against Interior and
--       CanopyFrame only (the glass is hidden in first person): how many rays each meets first, and the Interior triangles met first
--       (count, their box in the car's frame)
--   (2) each CanopyFrame triangle: is there an Interior surface within 0.1 of its centre along its normal (a doubled skin)?
--   (3) the Interior triangles wholly above y 3.3 in the car's frame: count, box
-- _G.HB1_BARS_TEXT holds the text.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local AS = game:GetService("AssetService")
local S = assert(_G.HB1_STAND, "run restand_solo.lua first")
local car = S.cars.Solo_Cabin2
local row = require(game:GetService("ServerStorage")._HideBars1Stand.BodyKits).Rows.Solo
_G.R6_MESHES = _G.R6_MESHES or {}
local function meshOf(id)
	local em = _G.R6_MESHES[id]
	if em == nil then
		local ok, r = pcall(function() return AS:CreateEditableMeshAsync(Content.fromUri(id), { FixedSize = true }) end)
		em = ok and r or false
		_G.R6_MESHES[id] = em
	end
	return em or nil
end
local function entry(name)
	local p = car.model:FindFirstChild(name, true)
	assert(p and p:IsA("MeshPart"), "no " .. name)
	local em = assert(meshOf(p.MeshId), "cannot read " .. name)
	return { name = name, p = p, em = em, c = p.CFrame, sc = p.Size / p.MeshSize }
end
local I, F = entry("Interior"), entry("CanopyFrame")
local function cast(e, o, dir)
	local tri, pt = e.em:RaycastLocal(e.c:PointToObjectSpace(o) / e.sc, e.c:VectorToObjectSpace(dir) / e.sc)
	if pt then return (e.c:PointToWorldSpace(pt * e.sc) - o).Magnitude, tri end
	return nil
end
local function carLocal(e, v) return car.cf:PointToObjectSpace(e.c:PointToWorldSpace(v * e.sc)) end
local out = {}
-- (1)
local eye = car.cf * CFrame.new(row.eye) * CFrame.Angles(math.rad(-5), 0, 0)
local tx = math.tan(math.rad(50))
local ty = tx * 9 / 16
local NX, NY = 96, 54
local nUp, hitI, hitF = 0, 0, 0
local triI = {}
for j = 0, NY / 2 - 1 do
	local v2 = 1 - (j + 0.5) / NY * 2
	for i = 0, NX - 1 do
		local u = (i + 0.5) / NX * 2 - 1
		local dir = eye:VectorToWorldSpace(Vector3.new(u * tx, v2 * ty, -1).Unit) * 60
		nUp += 1
		local dI, tI = cast(I, eye.Position, dir)
		local dF = cast(F, eye.Position, dir)
		if dI and (not dF or dI <= dF) then
			hitI += 1
			triI[tI] = (triI[tI] or 0) + 1
		elseif dF then
			hitF += 1
		end
	end
end
local lo, hi, nTri = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge), 0
for t in triI do
	nTri += 1
	for _, vid in I.em:GetFaceVertices(t) do
		local q = carLocal(I, I.em:GetPosition(vid))
		lo, hi = lo:Min(q), hi:Max(q)
	end
end
out[#out + 1] = string.format("(1) first person, upper half (%d rays), glass left out: Interior first %d (%.3f), CanopyFrame first %d (%.3f); %d Interior triangles met first, box x %.2f .. %.2f, y %.2f .. %.2f, z %.2f .. %.2f",
	nUp, hitI, hitI / nUp, hitF, hitF / nUp, nTri, lo.X, hi.X, lo.Y, hi.Y, lo.Z, hi.Z)
-- (2)
local nF, doubled = 0, 0
local flo, fhi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
for _, f in F.em:GetFaces() do
	local vs = F.em:GetFaceVertices(f)
	if #vs == 3 then
		nF += 1
		local a, b, c = F.em:GetPosition(vs[1]), F.em:GetPosition(vs[2]), F.em:GetPosition(vs[3])
		for _, v in { a, b, c } do
			local q = carLocal(F, v)
			flo, fhi = flo:Min(q), fhi:Max(q)
		end
		local nrm = (b - a):Cross(c - a)
		if nrm.Magnitude > 1e-9 then
			nrm = F.c:VectorToWorldSpace(nrm.Unit * F.sc).Unit
			local mid = F.c:PointToWorldSpace((a + b + c) / 3 * F.sc)
			local d1 = cast(I, mid - nrm * 0.1, nrm * 0.2)
			local d2 = cast(I, mid + nrm * 0.1, -nrm * 0.2)
			if d1 or d2 then doubled += 1 end
		end
	end
end
out[#out + 1] = string.format("(2) CanopyFrame: %d triangles, box x %.2f .. %.2f, y %.2f .. %.2f, z %.2f .. %.2f; with an Interior surface within 0.1 of the centre along the normal: %d",
	nF, flo.X, fhi.X, flo.Y, fhi.Y, flo.Z, fhi.Z, doubled)
-- (3)
local nHigh, nAll = 0, 0
local hlo, hhi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
for _, f in I.em:GetFaces() do
	nAll += 1
	local vs = I.em:GetFaceVertices(f)
	local all = true
	local pts = {}
	for _, vid in vs do
		local q = carLocal(I, I.em:GetPosition(vid))
		pts[#pts + 1] = q
		if q.Y < 3.3 then all = false end
	end
	if all then
		nHigh += 1
		for _, q in pts do hlo, hhi = hlo:Min(q), hhi:Max(q) end
	end
end
out[#out + 1] = string.format("(3) Interior: %d triangles, %d wholly above y 3.3 (the eye is at %.3f), their box x %.2f .. %.2f, y %.2f .. %.2f, z %.2f .. %.2f",
	nAll, nHigh, row.eye.Y, hlo.X, hhi.X, hlo.Y, hhi.Y, hlo.Z, hhi.Z)
_G.HB1_BARS_TEXT = table.concat(out, "\n")
return _G.HB1_BARS_TEXT
