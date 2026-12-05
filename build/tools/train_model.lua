-- train_model.lua: builds the freight train's stored model from the Creator Store set 15083930074 ("Freight Train Mesh",
-- 0 scripts, 40 MeshParts, one texture). Edit mode. Returns a function; nothing is parented unless opts.parent is given.
--   local build = loadstring(source)()
--   local model, report = build({ parent = nil })
-- Reference frame of the result (what Controllers/TrainController expects):
--   x = 0 the track's centre line, y = 0 the rail top, z = 0 the train's SOUTH end, the train runs back to z = -Length.
--   Model attributes Length, HalfWidth, Height; children Models V1..Vn (south to north) with attributes ZMin / ZMax;
--   every part anchored, no collision / touch / query; only the long body meshes cast shadows.
local ASSET = 15083930074
local WIDTH = 10.5 -- studs: the widest body after scaling
local BODY_MIN = 30 -- a part at least this long is a body (casts a shadow)

local function aabb(inst)
	local lo, hi = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
	local list = inst:GetDescendants()
	if inst:IsA("BasePart") then
		table.insert(list, inst)
	end
	for _, d in list do
		if d:IsA("BasePart") then
			local cf, h = d.CFrame, d.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = cf * Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)
						lo = lo:Min(p)
						hi = hi:Max(p)
					end
				end
			end
		end
	end
	return lo, hi
end

return function(opts)
	opts = opts or {}
	local src = (opts.source or game:GetObjects("rbxassetid://" .. ASSET)[1]):Clone()
	local scripts = 0
	for _, d in src:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			scripts += 1
		end
		if d:IsA("Camera") or d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	assert(scripts == 0, "the asset has scripts now: " .. scripts)
	-- long axis to Z, engine at +Z
	local lo, hi = aabb(src)
	local s = hi - lo
	if s.X > s.Z and s.X > s.Y then
		src:PivotTo(CFrame.Angles(0, math.rad(90), 0) * src:GetPivot())
	elseif s.Y > s.X and s.Y > s.Z then
		src:PivotTo(CFrame.Angles(math.rad(90), 0, 0) * src:GetPivot())
	end
	lo, hi = aabb(src)
	src:ScaleTo(src:GetScale() * WIDTH / (hi.X - lo.X))
	local vehicles = {}
	for _, v in src:GetChildren() do
		if v:IsA("Model") then
			local a, b = aabb(v)
			table.insert(vehicles, { model = v, lo = a, hi = b, engine = v.Name:find("Engine") ~= nil })
		end
	end
	table.sort(vehicles, function(p, q)
		return p.hi.Z > q.hi.Z
	end)
	if not vehicles[1].engine then -- engine at the -Z end: turn the whole set round
		local c = (lo + hi) / 2
		src:PivotTo(CFrame.new(c) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-c) * src:GetPivot())
		for _, e in vehicles do
			e.lo, e.hi = aabb(e.model)
		end
		table.sort(vehicles, function(p, q)
			return p.hi.Z > q.hi.Z
		end)
	end
	assert(vehicles[1].engine, "no engine at the south end")
	lo, hi = aabb(src)
	-- the second engine: a copy turned round, coupled behind the last wagon with the set's own overlap
	local last = vehicles[#vehicles]
	local couple = vehicles[1].lo.Z - vehicles[2].hi.Z -- (negative: the couplers overlap)
	local e2 = vehicles[1].model:Clone()
	e2.Parent = src
	local a, b = aabb(e2)
	local c = (a + b) / 2
	e2:PivotTo(CFrame.new(c) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-c) * e2:GetPivot())
	a, b = aabb(e2)
	e2:PivotTo(e2:GetPivot() + Vector3.new(0, 0, (last.lo.Z - couple) - b.Z))
	a, b = aabb(e2)
	table.insert(vehicles, { model = e2, lo = a, hi = b, engine = true })
	lo, hi = aabb(src)
	-- into the reference frame
	local cx = (vehicles[1].lo.X + vehicles[1].hi.X) / 2
	local shift = Vector3.new(-cx, -lo.Y, -hi.Z)
	local out = Instance.new("Model")
	out.Name = "FreightTrain"
	local parts, bodies = 0, 0
	local report = {}
	for i, e in vehicles do
		local v = e.model
		v:PivotTo(v:GetPivot() + shift)
		v.Name = "V" .. i
		local za, zb = aabb(v)
		v:SetAttribute("ZMin", za.Z)
		v:SetAttribute("ZMax", zb.Z)
		v:SetAttribute("Engine", e.engine)
		local n = 0
		-- flatten: parts straight under the vehicle
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") then
				n += 1
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.Massless = true
				-- Performance = the engine's lower-detail copies of each mesh: 41,011 triangles for the whole train in view at
				-- 300 studs against 85,968 on Automatic (measured in the edit view, 2026-11-21), no visible loss close up.
				-- Only Studio can set it (not a running game), so it is stored in the model.
				if d:IsA("MeshPart") then
					d.RenderFidelity = Enum.RenderFidelity.Performance
				end
				local long = math.max(d.Size.X, d.Size.Y, d.Size.Z) >= BODY_MIN
				d.CastShadow = long
				d.Name = if long then "Body" else "Detail"
				if long then
					bodies += 1
				end
				d.Parent = v
			end
		end
		for _, d in v:GetChildren() do
			if not d:IsA("BasePart") then
				d:Destroy()
			end
		end
		parts += n
		v.Parent = out
		table.insert(report, ("V%d %s z %.2f..%.2f (%.1f long) x %.2f..%.2f y %.2f..%.2f parts %d"):format(i, if e.engine then "engine" else "wagon", za.Z, zb.Z, zb.Z - za.Z, za.X, zb.X, za.Y, zb.Y, n))
	end
	local l2, h2 = aabb(out)
	out:SetAttribute("Length", h2.Z - l2.Z)
	out:SetAttribute("HalfWidth", math.max(-l2.X, h2.X))
	out:SetAttribute("Height", h2.Y)
	out:SetAttribute("Source", "Creator Store 15083930074 Freight Train Mesh (Champer_Dev; its page credits Maker Games Studios on Sketchfab)")
	table.insert(report, 1, ("FreightTrain: length %.2f, x %.2f..%.2f, height %.2f, z %.2f..%.2f, parts %d (bodies casting shadows %d)"):format(h2.Z - l2.Z, l2.X, h2.X, h2.Y, l2.Z, h2.Z, parts, bodies))
	if opts.parent then
		out.Parent = opts.parent
	end
	return out, table.concat(report, "\n")
end
