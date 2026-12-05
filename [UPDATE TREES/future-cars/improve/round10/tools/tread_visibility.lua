-- round 10a: how much of each flat tyre's tread a camera sees, measured in Roblox on a STOOD car (the game's real wheels as KitCar built
-- them), the way the Orbit modeller measured it in Blender (improve\Orbit\REPORT.md "Visibility of the flat tyres' treads"):
--   a tread point = where a ray cast inward toward the tyre's axle first meets the real tyre mesh, on a grid of angles round the tyre x
--   heights across its width; it counts as SEEN if it faces the camera and the first thing on the line from the camera to it is that
--   point (no opaque mesh of the car, no wheel part, nothing of the tyre itself in between); the share = seen / all tread points.
--   Occluders: every MeshPart of the car with Transparency < 0.5 that is not Glass (its own triangles: EditableMesh-backed parts through
--   MeshContent.Object, asset meshes read back with AssetService:CreateEditableMeshAsync, scaled from MeshSize to Size), and every
--   other opaque BasePart as its box.
-- _G.TREAD_VIS = { model = <the stood car Model>, cams = { { name =, at = Vector3 (car frame) }, ... }, angles = 120, heights = 7 }
-- Runs in a thread: poll _G.TREAD_VIS_RESULT (nil = running, else the report text). LOCAL COPY cars2 only; read-only.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local AS = game:GetService("AssetService")
local cfg = _G.TREAD_VIS
assert(type(cfg) == "table" and cfg.model and cfg.cams, "set _G.TREAD_VIS")
_G.TREAD_VIS_RESULT = nil
_G.TREAD_MESHES = _G.TREAD_MESHES or {}

local function meshOf(p)
	local mc = p.MeshContent
	if mc.Object then return mc.Object end
	local key = p.MeshId
	if key == "" then return nil end
	local em = _G.TREAD_MESHES[key]
	if em == nil then
		local ok, r = pcall(function() return AS:CreateEditableMeshAsync(Content.fromUri(key), { FixedSize = true }) end)
		em = ok and r or false
		_G.TREAD_MESHES[key] = em
	end
	return em or nil
end

task.spawn(function()
	local lines = {}
	local ok, err = pcall(function()
		local model = cfg.model
		local root = model.PrimaryPart
		local carCF = root.CFrame
		-- occluders
		local occ, boxes, missing = {}, {}, {}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 0.5 and d.Material ~= Enum.Material.Glass then
				if d:IsA("MeshPart") then
					local em = meshOf(d)
					if em then
						local ms = d.MeshSize
						table.insert(occ, { part = d, em = em, scale = Vector3.new(d.Size.X / ms.X, d.Size.Y / ms.Y, d.Size.Z / ms.Z) })
					else
						table.insert(missing, d.Name)
						table.insert(boxes, d)
					end
				else
					table.insert(boxes, d)
				end
			end
		end
		local function meshHit(o, part, em, scale, origin, dir) -- world ray -> distance to the first hit or nil
			local cf = part.CFrame
			local ol = cf:PointToObjectSpace(origin) / scale
			local dl = cf:VectorToObjectSpace(dir) / scale
			local _, pt = em:RaycastLocal(ol, dl)
			if not pt then return nil end
			return (cf:PointToWorldSpace(pt * scale) - origin).Magnitude
		end
		local function boxHit(b, origin, dir) -- slab test, dir carries the reach
			local cf, h = b.CFrame, b.Size / 2
			local o, d = cf:PointToObjectSpace(origin), cf:VectorToObjectSpace(dir)
			local tmin, tmax = 0, 1
			for _, ax in { "X", "Y", "Z" } do
				if math.abs(d[ax]) < 1e-9 then
					if math.abs(o[ax]) > h[ax] then return nil end
				else
					local t1, t2 = (-h[ax] - o[ax]) / d[ax], (h[ax] - o[ax]) / d[ax]
					if t1 > t2 then t1, t2 = t2, t1 end
					tmin, tmax = math.max(tmin, t1), math.min(tmax, t2)
					if tmin > tmax then return nil end
				end
			end
			return tmin * dir.Magnitude
		end
		local function firstHit(origin, dir, skip)
			local best = math.huge
			for _, o in occ do
				if skip and skip[o.part] then continue end
				local t = meshHit(o, o.part, o.em, o.scale, origin, dir)
				if t and t < best then best = t end
			end
			for _, b in boxes do
				local t = boxHit(b, origin, dir)
				if t and t < best then best = t end
			end
			return best
		end
		-- the tyres
		local tyres = {}
		for _, d in model:GetDescendants() do
			if d:IsA("MeshPart") and d.Name == "Tyre" then table.insert(tyres, d) end
		end
		local NA, NH = cfg.angles or 120, cfg.heights or 7
		local samples = {} -- [tyre] = { { p = world point, n = world normal } }
		local names = {}
		local skipOf = {} -- [tyre] = the parts that do not block that wheel's own samples (rim mode: its rim pieces, the bars count as rim)
		local RIM = { RimEdge = true, RimDisc = true, StarSpoke = true, HubCap = true }
		if cfg.target == "rim" then
			-- (round 11a) RIM mode: the sample points are on each wheel's own rim pieces (the game's RimEdge, RimDisc, StarSpoke, HubCap
			-- welded to its tyre): a polar grid, even by area, over a disc as wide as the widest rim piece, round the rim face's normal
			-- (the tyre centre -> the rim pieces' centroid); each grid ray, cast from outside along the normal, keeps the first point it
			-- meets if that is a rim piece (not the tyre). A point counts as SEEN if it faces the camera within cfg.facing degrees (the
			-- modeller's 80) and nothing but that wheel's own rim pieces lies on the line from the camera to it (the bars count as rim).
			local NR, NAr = cfg.rings or 14, cfg.rimAngles or 48
			for _, ty in tyres do
				local rel = carCF:PointToObjectSpace(ty.Position)
				names[ty] = (rel.Z < 0 and "F" or "R") .. (rel.X < 0 and "L" or "R")
				local rims, c, Rr = {}, Vector3.zero, 0
				for _, d in model:GetDescendants() do
					local wd = d:IsA("BasePart") and d:FindFirstChildOfClass("Weld")
					if wd and wd.Part0 == ty and RIM[d.Name] then
						rims[d] = true
						c += d.Position
						Rr = math.max(Rr, math.max(d.Size.Y, d.Size.Z) / 2)
					end
				end
				local nR = 0
				for _ in rims do nR += 1 end
				assert(nR > 0, "no rim pieces on " .. names[ty])
				local n = (c / nR - ty.Position).Unit
				local u = n:Cross(Vector3.zAxis)
				if u.Magnitude < 0.1 then u = n:Cross(Vector3.xAxis) end
				u = u.Unit
				local v = n:Cross(u).Unit
				local cand = {}
				for _, x in occ do
					if rims[x.part] or x.part == ty then table.insert(cand, x) end
				end
				local list = {}
				for i = 1, NR do
					local r = Rr * math.sqrt((i - 0.5) / NR)
					for j = 0, NAr - 1 do
						local a = (j + 0.5) / NAr * math.pi * 2
						local from = ty.Position + n * 1.2 + u * (r * math.cos(a)) + v * (r * math.sin(a))
						local dir = -n * 2.4
						local best, bestPart = math.huge, nil
						for _, x in cand do
							local t = meshHit(x, x.part, x.em, x.scale, from, dir)
							if t and t < best then best, bestPart = t, x.part end
						end
						if bestPart and rims[bestPart] then
							table.insert(list, { p = from + dir.Unit * best, n = n })
						end
					end
				end
				samples[ty] = list
				skipOf[ty] = rims
			end
			tyres = {}
		end
		for _, ty in tyres do
			local rel = carCF:PointToObjectSpace(ty.Position)
			local name = (rel.Z < 0 and "F" or "R") .. (rel.X < 0 and "L" or "R")
			names[ty] = name
			local o = occ[1] and nil
			local tem
			for _, x in occ do if x.part == ty then tem = x end end
			assert(tem, "no mesh for the tyre " .. name)
			local list = {}
			local half = ty.Size.X / 2 -- the tyre's axle is its own X (size X = its width)
			for i = 0, NA - 1 do
				local a = (i + 0.5) / NA * math.pi * 2
				local radial = Vector3.new(0, math.cos(a), math.sin(a))
				for j = 1, NH do
					local h = -half * 0.9 + (j - 0.5) / NH * half * 1.8
					local fromL = Vector3.new(h, 0, 0) + radial * (ty.Size.Y / 2 + 0.6)
					local from = ty.CFrame:PointToWorldSpace(fromL)
					local dir = ty.CFrame:VectorToWorldSpace(-radial * (ty.Size.Y / 2 + 0.6))
					local t = meshHit(tem, ty, tem.em, tem.scale, from, dir)
					if t then
						table.insert(list, { p = from + dir.Unit * t, n = ty.CFrame:VectorToWorldSpace(radial) })
					end
				end
			end
			samples[ty] = list
		end
		-- the cameras
		local order = { "FL", "FR", "RL", "RR" }
		local rimMode = cfg.target == "rim"
		local cosFace = if rimMode then math.cos(math.rad(cfg.facing or 80)) else 0
		table.insert(lines, string.format("%s per wheel (found: %s); occluders %d meshes, %d boxes%s",
			if rimMode then "rim points" else string.format("tread points: %d angles x %d heights", NA, NH),
			(function() local t = {} for ty, l in samples do table.insert(t, names[ty] .. " " .. #l) end table.sort(t) return table.concat(t, ", ") end)(),
			#occ, #boxes, #missing > 0 and (", as boxes (no mesh): " .. table.concat(missing, ", ")) or ""))
		for _, cam in cfg.cams do
			local cpos = carCF:PointToWorldSpace(cam.at)
			local row = {}
			local pct = {}
			for ty, list in samples do
				local seen = 0
				for _, s in list do
					local to = s.p - cpos
					if s.n:Dot(-to.Unit) > cosFace then
						local t = firstHit(cpos, to * 1.01, skipOf[ty])
						if t >= to.Magnitude - 0.03 then seen += 1 end
					end
				end
				pct[names[ty]] = 100 * seen / (if rimMode then math.max(1, #list) else NA * NH)
			end
			for _, n in order do table.insert(row, string.format("%s %5.1f", n, pct[n] or -1)) end
			table.insert(lines, string.format("%-26s %s", cam.name, table.concat(row, "   ")))
			task.wait()
		end
	end)
	_G.TREAD_VIS_RESULT = (if ok then "" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
end)
return "started"
