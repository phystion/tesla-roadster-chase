-- seats1 (SEATS 2026-11-24): READ-ONLY survey of a body's cabin on its template's REAL meshes (AssetService:CreateEditableMeshAsync, cached
-- in _G.R6_MESHES; rays hit both faces), car frame (wheels on y 0, -Z nose, +X right). LOCAL COPY cars2 only. _G.SEATS1_SURVEY = { body =
-- "Devlo", x = { -1.1, -1.0 }, z0 = -3, z1 = 2, dz = 0.2, ys = { 2.2, 2.6, 3.0 } }. For each x and z: the first surface going down from
-- y 2.6 (cushion / floor), the first going up from y 1.5 (seat shells, dash, roof underside), the roof's outside (first down from y 8); for
-- each y and z: the side's inside (first out from x) and outside (first in from x +-6).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local RS = game:GetService("ReplicatedStorage")
local AS = game:GetService("AssetService")
local O = _G.SEATS1_SURVEY or {}
_G.R6_MESHES = _G.R6_MESHES or {}
local tpl = RS.RoadsterAssets.Bodies:FindFirstChild(O.body or "Devlo")
assert(tpl and tpl.PrimaryPart, "no template")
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
local M, ALL = {}, {}
for _, p in tpl:GetDescendants() do
	if p:IsA("MeshPart") and p.MeshId ~= "" and p.Transparency < 1 then
		local em = meshOf(p.MeshId)
		if em then
			local ms = p.MeshSize
			M[p.Name] = { em = em, c = tpl.PrimaryPart.CFrame:ToObjectSpace(p.CFrame), sc = Vector3.new(p.Size.X / ms.X, p.Size.Y / ms.Y, p.Size.Z / ms.Z) }
			table.insert(ALL, p.Name)
		end
	end
end
local function first(o, dir)
	local best, who = math.huge, nil
	for n, m in M do
		local _, pt = m.em:RaycastLocal(m.c:PointToObjectSpace(o) / m.sc, m.c:VectorToObjectSpace(dir) / m.sc)
		if pt then
			local d = (m.c:PointToWorldSpace(pt * m.sc) - o).Magnitude
			if d < best then
				best, who = d, n
			end
		end
	end
	return if who then best else nil, who
end
local function f(d, base, sgn, who)
	return if d then string.format("%.2f%s", base + sgn * d, who and ("(" .. string.sub(who, 1, 4) .. ")") or "") else "-"
end
local out = { "parts: " .. table.concat(ALL, ", ") }
for _, x in O.x or { -1.1 } do
	local row = {}
	for z = O.z0 or -3, O.z1 or 2, O.dz or 0.2 do
		local dd, wd = first(Vector3.new(x, 2.6, z), Vector3.new(0, -3, 0))
		local du, wu = first(Vector3.new(x, 1.5, z), Vector3.new(0, 4, 0))
		local dr, wr = first(Vector3.new(x, 8, z), Vector3.new(0, -8, 0))
		table.insert(row, string.format("z %.1f: down %s up %s roof %s", z, f(dd, 2.6, -1, wd), f(du, 1.5, 1, wu), f(dr, 8, -1, wr)))
	end
	table.insert(out, "x " .. x .. ":\n  " .. table.concat(row, "\n  "))
end
for _, y in O.ys or { 2.2, 2.6, 3.0 } do
	local row = {}
	for _, z in O.zs or { -1.5, -1.0, -0.5, 0, 0.5 } do
		local sx = O.sideFrom or -1.1
		local di, wi = first(Vector3.new(sx, y, z), Vector3.new(-5, 0, 0))
		local dout, wo = first(Vector3.new(-6, y, z), Vector3.new(5, 0, 0))
		table.insert(row, string.format("z %.1f in %s out %s", z, f(di, sx, -1, wi), f(dout, -6, 1, wo)))
	end
	table.insert(out, string.format("side at y %.1f: %s", y, table.concat(row, "; ")))
end
return table.concat(out, "\n")
