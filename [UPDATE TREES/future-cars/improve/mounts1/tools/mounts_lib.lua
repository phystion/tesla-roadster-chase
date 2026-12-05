-- mounts1 (MOUNTS 2026-11-24): shared helpers for the wing / plate mount tools: a template's REAL meshes read back by asset id
-- (AssetService:CreateEditableMeshAsync, FixedSize, cached in _G.R6_MESHES; rays hit both faces), in the car frame (wheels on y 0, -Z the nose,
-- +X the right). READ-ONLY. Returns a function(body) -> L with:
--   L.M[name] = { em, c, sc, glass, part }     L.names / L.opaque (no Glass) / L.solid (no Glass, lamps)
--   L.first(names, origin, dir) -> dist?, who?, point?, normal?   the first hit along dir (its length = the reach), the face's normal
--   L.down(x, z, names?) -> y?, who?, normal?                     the first surface met coming down from y 12
--   L.inBox(names, cf, size, n?) -> depth, who, at               how deep any car surface reaches into an oriented box (rays across it on
--                                                                 three axes, n x n each: every hit inside the box, its depth = the least
--                                                                 distance to the box's faces; 0 = nothing inside)
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local RS = game:GetService("ReplicatedStorage")
local AS = game:GetService("AssetService")
_G.R6_MESHES = _G.R6_MESHES or {}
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
return function(body, tplOverride)
	local tpl = tplOverride or RS.RoadsterAssets.Bodies:FindFirstChild(body)
	assert(tpl and tpl.PrimaryPart, "no template " .. tostring(body))
	local L = { M = {}, names = {}, opaque = {}, solid = {}, unread = {} }
	for _, p in tpl:GetDescendants() do
		if p:IsA("MeshPart") and p.MeshId ~= "" and p.Transparency < 1 then
			local em = meshOf(p.MeshId)
			if em then
				local ms = p.MeshSize
				L.M[p.Name] = { em = em, c = tpl.PrimaryPart.CFrame:ToObjectSpace(p.CFrame), sc = Vector3.new(p.Size.X / ms.X, p.Size.Y / ms.Y, p.Size.Z / ms.Z),
					glass = p.Material == Enum.Material.Glass, part = p }
				table.insert(L.names, p.Name)
				if p.Material ~= Enum.Material.Glass then
					table.insert(L.opaque, p.Name)
					if p.Name ~= "HeadLamp" and p.Name ~= "TailLamp" then
						table.insert(L.solid, p.Name)
					end
				end
			else
				table.insert(L.unread, p.Name)
			end
		end
	end
	table.sort(L.names)
	function L.first(names, o, dir)
		local best, who, bp, bn = math.huge, nil, nil, nil
		for _, n in names do
			local m = L.M[n]
			if m then
				local fid, pt = m.em:RaycastLocal(m.c:PointToObjectSpace(o) / m.sc, m.c:VectorToObjectSpace(dir) / m.sc)
				if pt then
					local wp = m.c:PointToWorldSpace(pt * m.sc)
					local d = (wp - o).Magnitude
					if d < best then
						local nrm = nil
						pcall(function()
							local vs = m.em:GetFaceVertices(fid)
							local a, b, c = m.em:GetPosition(vs[1]) * m.sc, m.em:GetPosition(vs[2]) * m.sc, m.em:GetPosition(vs[3]) * m.sc
							nrm = m.c:VectorToWorldSpace((b - a):Cross(c - a)).Unit
						end)
						best, who, bp, bn = d, n, wp, nrm
					end
				end
			end
		end
		if not who then
			return nil
		end
		-- (a face's winding may point either way: the normal returned faces back along the ray)
		if bn and bn:Dot(dir) > 0 then
			bn = -bn
		end
		return best, who, bp, bn
	end
	function L.down(x, z, names)
		local d, who, _, n = L.first(names or L.names, Vector3.new(x, 12, z), Vector3.new(0, -14, 0))
		if not d then
			return nil
		end
		return 12 - d, who, n
	end
	function L.inBox(names, cf, size, n)
		n = n or 7
		local h = size / 2
		local deep, dWho, dAt = 0, "", nil
		local axes = { { "X", cf.XVector, h.X, "Y", "Z" }, { "Y", cf.YVector, h.Y, "X", "Z" }, { "Z", cf.ZVector, h.Z, "X", "Y" } }
		for _, A in axes do
			for i = 0, n - 1 do
				for j = 0, n - 1 do
					local u = (i / (n - 1)) * 2 - 1
					local v = (j / (n - 1)) * 2 - 1
					local lp = Vector3.zero
					local function set(ax, val)
						if ax == "X" then lp = Vector3.new(val, lp.Y, lp.Z) elseif ax == "Y" then lp = Vector3.new(lp.X, val, lp.Z) else lp = Vector3.new(lp.X, lp.Y, val) end
					end
					set(A[4], u * h[A[4]] * 0.999)
					set(A[5], v * h[A[5]] * 0.999)
					set(A[1], -A[3])
					local o = cf * lp
					local dir = A[2] * (2 * A[3])
					-- every surface crossing along the segment (step past each hit)
					local travelled, tot = 0, dir.Magnitude
					local oo = o
					for _ = 1, 12 do
						local d, who, p = L.first(names, oo, dir.Unit * (tot - travelled))
						if not d then break end
						local l = cf:PointToObjectSpace(p)
						local dep = math.min(h.X - math.abs(l.X), h.Y - math.abs(l.Y), h.Z - math.abs(l.Z))
						if dep > deep then deep, dWho, dAt = dep, who, p end
						travelled += d + 1e-3
						if travelled >= tot then break end
						oo = p + dir.Unit * 1e-3
					end
				end
			end
		end
		return deep, dWho, dAt
	end
	return L
end
