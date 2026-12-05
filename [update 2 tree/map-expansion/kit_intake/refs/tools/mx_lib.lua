-- mx_lib.lua : the stripping library of contract P (reference buildings), as used.
-- Pasted into execute_luau in the two REFERENCE Studio windows only (South Philly, New Hampshire).
-- It never touches a source model. For each queued building it
--   1. clones the source in memory and destroys every script in that clone (counted, sources pattern-checked),
--   2. clones that into ServerStorage.MXExport_Stage (a WorldModel: its parts can be ray-tested outside Workspace),
--   3. keeps only whitelisted classes (parts, decals / textures, meshes, surface appearances, SurfaceGuis),
--      drops seats, spawn locations, Humanoid models, furniture by name and invisible parts,
--   4. casts rays into the clone from its four sides and the top (7 directions a side, 5 from above; through
--      glass a ray goes on and may keep only large parts behind it) and destroys every part no ray met,
--   5. trims to a part cap (least-seen parts first), anchors, CanTouch off, shadows off under 10 studs,
--      removes textures on faces of plain blocks that no ray met,
--   6. leaves ONE flat Model in the stage, pivot at the footprint centre on the ground looking out of the front
--      (footprint from a top-down ray silhouette), attributes Width / Depth / Height / Below / Kind / Source.
-- MX.auto() runs the queue MX.Q; each finished stage is renamed ServerStorage.MXExport_done_<name> and exported
-- with export_rbxm (path ServerStorage.MXExport_done_<name>.<name>); MX.wipeAll() destroys every stage.
local SS = game:GetService("ServerStorage")
local MX = {}
_G.MX = MX
MX.jobs, MX.pre, MX.Q, MX.qi, MX.log = {}, {}, {}, 0, {}
MX.DIR = {["+X"] = Vector3.new(1, 0, 0), ["-X"] = Vector3.new(-1, 0, 0), ["+Z"] = Vector3.new(0, 0, 1), ["-Z"] = Vector3.new(0, 0, -1)}

local FURN = {"chair", "couch", "sofa", "bed", "table", "desk", "fridge", "toilet", "sink", "stove", "shelf", "tv",
	"lamp", "cabinet", "dresser", "bath", "microwave", "computer", "monitor", "keyboard", "locker", "washer", "dryer",
	"radiator", "wardrobe", "closet", "bookcase", "counter", "oven", "mattress", "pillow", "curtain", "carpet", "rug",
	"painting", "poster", "mirror", "stash", "atm", "vending", "shower", "cupboard", "drawer", "stool", "bench"}

local function isFurnName(n)
	n = string.gsub(string.lower(n), "[^%a]", "")
	for _, w in ipairs(FURN) do
		if n == w or (string.find(n, w, 1, true) and #n <= #w + 5) then return true end
	end
	return false
end

local function keepClass(d)
	if d:IsA("BasePart") then
		return not (d:IsA("Seat") or d:IsA("VehicleSeat") or d:IsA("SpawnLocation"))
	end
	return d:IsA("Decal") or d:IsA("SurfaceAppearance") or d:IsA("DataModelMesh") or d:IsA("Model") or d:IsA("Folder")
		or d:IsA("SurfaceGui")
end

function MX.flagSource(src)
	local f = {}
	if string.find(src, "require%s*%(%s*%d%d%d%d") then table.insert(f, "require(id)") end
	if string.find(src, "getfenv") then table.insert(f, "getfenv") end
	if string.find(src, "loadstring") then table.insert(f, "loadstring") end
	if string.find(src, "HttpService") then table.insert(f, "HttpService") end
	if string.find(src, "\\%d%d%d?\\%d%d%d?\\%d%d%d?\\%d%d%d?\\%d%d") then table.insert(f, "escaped-bytes") end
	if string.find(src, "string%.char%s*%(%s*%d+%s*,%s*%d+%s*,%s*%d+") then table.insert(f, "string.char chain") end
	for tok in string.gmatch(src, "[%w+/=]+") do
		if #tok >= 400 then table.insert(f, "400+ char blob") break end
	end
	if string.find(src, "InsertService") then table.insert(f, "InsertService") end
	if string.find(src, "TeleportService") then table.insert(f, "TeleportService") end
	if string.find(src, "MarketplaceService") then table.insert(f, "MarketplaceService") end
	return f
end

local function extent(part, F)
	local cf, s = part.CFrame, part.Size * 0.5
	local rx, ry, rz = cf.RightVector, cf.UpVector, cf.LookVector
	local function along(a)
		return math.abs(a:Dot(rx)) * s.X + math.abs(a:Dot(ry)) * s.Y + math.abs(a:Dot(rz)) * s.Z
	end
	return F:PointToObjectSpace(part.Position), along(F.RightVector), along(F.UpVector), along(F.LookVector)
end

local function bounds(parts, F)
	local mn = Vector3.new(math.huge, math.huge, math.huge)
	local mx = -mn
	for _, p in ipairs(parts) do
		local c, ex, ey, ez = extent(p, F)
		mn = mn:Min(c - Vector3.new(ex, ey, ez))
		mx = mx:Max(c + Vector3.new(ex, ey, ez))
	end
	return mn, mx
end

local function faceOf(part, normal)
	local ln = part.CFrame:VectorToObjectSpace(normal)
	local ax, ay, az = math.abs(ln.X), math.abs(ln.Y), math.abs(ln.Z)
	if ax >= ay and ax >= az then return ln.X > 0 and Enum.NormalId.Right or Enum.NormalId.Left end
	if ay >= ax and ay >= az then return ln.Y > 0 and Enum.NormalId.Top or Enum.NormalId.Bottom end
	return ln.Z > 0 and Enum.NormalId.Back or Enum.NormalId.Front
end

function MX.wipeAll()
	local n = 0
	for _, c in ipairs(SS:GetChildren()) do
		if string.sub(c.Name, 1, 9) == "MXExport_" then c:Destroy() n += 1 end
	end
	return n
end

function MX.prep(src, name, o)
	local J = {done = false, stage = "clone", name = name}
	MX.jobs[name] = J
	task.spawn(function()
		local ok, err = pcall(function()
			local t0 = os.clock()
			local function breathe()
				if os.clock() - t0 > 0.025 then task.wait() t0 = os.clock() end
			end
			local wm = Instance.new("WorldModel")
			wm.Name = "MXExport_Stage"
			local clone = src:Clone()
			clone.Parent = wm
			wm.Parent = SS
			J.stage = "strip"
			local removed = {}
			local startParts = 0
			for _, d in ipairs(clone:GetDescendants()) do
				if d:IsA("BasePart") then startParts += 1 end
			end
			for _, d in ipairs(clone:GetDescendants()) do
				if d.Parent and not d:FindFirstAncestorWhichIsA("SurfaceGui") then
					local kill = not keepClass(d)
					if not kill and d:IsA("Model") and d:FindFirstChildOfClass("Humanoid") then kill = true end
					if not kill and d:IsA("SurfaceGui") then
						for _, g in ipairs(d:GetDescendants()) do
							if not (g:IsA("GuiObject") or g:IsA("UIBase")) then g:Destroy() end
						end
					end
					if not kill and (d:IsA("Model") or d:IsA("BasePart")) and d ~= clone and isFurnName(d.Name) then
						kill = true
						removed.FurnitureByName = (removed.FurnitureByName or 0) + 1
					end
					if kill then
						removed[d.ClassName] = (removed[d.ClassName] or 0) + 1
						d:Destroy()
					end
				end
				breathe()
			end
			local parts = {}
			local all = clone:GetDescendants()
			for _, d in ipairs(all) do
				if d:IsA("BasePart") and d.Parent ~= clone then d.Parent = clone end
			end
			for _, d in ipairs(all) do
				if d:IsA("BasePart") then
					local gone = false
					if d.Transparency >= 0.98 and not d:FindFirstChildWhichIsA("Decal") and not d:FindFirstChildWhichIsA("SurfaceGui") then gone = true end
					if o.box and not gone then
						local p = d.Position
						if p.X < o.box[1] or p.X > o.box[2] or p.Z < o.box[3] or p.Z > o.box[4] then gone = true end
					end
					if o.maxPart and not gone and math.max(d.Size.X, d.Size.Y, d.Size.Z) > o.maxPart then gone = true end
					if o.minY and not gone and d.Position.Y + d.Size.Y * 0.5 < o.minY then gone = true end
					if gone then d:Destroy() else
						d.CanQuery = true
						d.Anchored = true
						table.insert(parts, d)
					end
				end
			end
			J.afterClass = #parts
			task.wait()
			J.stage = "rays"
			local front = o.front.Unit
			local F = CFrame.lookAt(Vector3.zero, front)
			local mn, mx = bounds(parts, F)
			local size = mx - mn
			local diag = size.Magnitude + 20
			local hits, thru, faceHits = {}, {}, {}
			local rays = 0
			local function cast(originL, dirL, sideFace)
				local o3 = F:PointToWorldSpace(originL)
				local d3 = F:VectorToWorldSpace(dirL)
				local start = o3 - d3 * 60
				local len = 60 + diag
				local glass = false
				for _ = 1, 4 do
					local r = wm:Raycast(start, d3 * len)
					rays += 1
					if not r then break end
					local inst = r.Instance
					local big = math.max(inst.Size.X, inst.Size.Y, inst.Size.Z) >= 8
					if not (sideFace and o.sideBig and not big) then
						if glass then thru[inst] = (thru[inst] or 0) + 1 else hits[inst] = (hits[inst] or 0) + 1 end
						local fh = faceHits[inst]
						if not fh then fh = {} faceHits[inst] = fh end
						fh[faceOf(inst, r.Normal)] = true
					end
					if inst.Transparency >= 0.35 then
						glass = true
						start = r.Position + d3 * 0.06
						len = len - r.Distance
						if len <= 1 then break end
					else
						break
					end
				end
			end
			local c40, s40 = math.cos(math.rad(40)), math.sin(math.rad(40))
			local c35, s35 = math.cos(math.rad(35)), math.sin(math.rad(35))
			local c25, s25 = math.cos(math.rad(25)), math.sin(math.rad(25))
			local faces = {
				{id = "F", n = Vector3.new(0, 0, -1), t = Vector3.new(1, 0, 0), a = {mn.X, mx.X}, fixed = mn.Z, axis = "z"},
				{id = "B", n = Vector3.new(0, 0, 1), t = Vector3.new(1, 0, 0), a = {mn.X, mx.X}, fixed = mx.Z, axis = "z"},
				{id = "L", n = Vector3.new(-1, 0, 0), t = Vector3.new(0, 0, 1), a = {mn.Z, mx.Z}, fixed = mn.X, axis = "x"},
				{id = "R", n = Vector3.new(1, 0, 0), t = Vector3.new(0, 0, 1), a = {mn.Z, mx.Z}, fixed = mx.X, axis = "x"},
			}
			local rng = Random.new(7)
			local up = Vector3.new(0, 1, 0)
			for _, f in ipairs(faces) do
				local w = f.a[2] - f.a[1]
				local step = math.max(o.step or 0.3, math.sqrt(w * size.Y / (o.grid or 20000)))
				local base = -f.n
				local dirs = {base, (base * c40 + f.t * s40), (base * c40 - f.t * s40), (base * c35 - up * s35), (base * c25 + up * s25),
					((base * c40 + f.t * s40) * c25 - up * s25).Unit, ((base * c40 - f.t * s40) * c25 - up * s25).Unit}
				local side = (f.id == "L" or f.id == "R")
				for _, dir in ipairs(dirs) do
					local a = f.a[1] + step * 0.5
					while a < f.a[2] do
						local y = mn.Y + step * 0.5
						while y < mx.Y do
							local ja, jy = a + rng:NextNumber(-0.4, 0.4) * step, y + rng:NextNumber(-0.4, 0.4) * step
							local pL
							if f.axis == "z" then pL = Vector3.new(ja, jy, f.fixed) else pL = Vector3.new(f.fixed, jy, ja) end
							cast(pL, dir, side)
							y += step
						end
						a += step
						breathe()
					end
				end
			end
			do
				local step = math.max(o.step or 0.3, math.sqrt(size.X * size.Z / (o.grid or 20000)))
				local down = Vector3.new(0, -1, 0)
				local c30, s30 = math.cos(math.rad(30)), math.sin(math.rad(30))
				local dirs = {down, down * c30 + Vector3.new(s30, 0, 0), down * c30 - Vector3.new(s30, 0, 0), down * c30 + Vector3.new(0, 0, s30), down * c30 - Vector3.new(0, 0, s30)}
				for _, dir in ipairs(dirs) do
					local x = mn.X + step * 0.5
					while x < mx.X do
						local z = mn.Z + step * 0.5
						while z < mx.Z do
							cast(Vector3.new(x + rng:NextNumber(-0.4, 0.4) * step, mx.Y, z + rng:NextNumber(-0.4, 0.4) * step), dir, false)
							z += step
						end
						x += step
						breathe()
					end
				end
			end
			J.rays = rays
			J.stage = "drop"
			local minHits = o.minHits or 2
			local kept = {}
			for _, p in ipairs(parts) do
				local big = math.max(p.Size.X, p.Size.Y, p.Size.Z) >= 6
				local score = (hits[p] or 0) + ((big and thru[p]) or 0)
				if score >= minHits then table.insert(kept, {p = p, score = score}) else p:Destroy() end
			end
			J.visible = #kept
			local cap = o.cap or 250
			table.sort(kept, function(a, b) return a.score > b.score end)
			local dropped = 0
			while #kept > cap do
				table.remove(kept).p:Destroy()
				dropped += 1
			end
			J.capDropped = dropped
			J.leastScoreKept = kept[#kept] and kept[#kept].score or 0
			local decals, decalsCut, mesh, union, noCollide, guis = 0, 0, 0, 0, 0, 0
			local final = Instance.new("Model")
			final.Name = name
			local keptParts = {}
			for _, e in ipairs(kept) do
				local p = e.p
				table.insert(keptParts, p)
				p.Anchored = true
				p.CanTouch = false
				p.Massless = false
				if math.max(p.Size.X, p.Size.Y, p.Size.Z) < 10 then p.CastShadow = false end
				if p:IsA("MeshPart") then mesh += 1 elseif p:IsA("UnionOperation") then union += 1 end
				if not p.CanCollide then noCollide += 1 end
				local plain = p:IsA("Part") and p.Shape == Enum.PartType.Block and not p:FindFirstChildWhichIsA("DataModelMesh")
				for _, c in ipairs(p:GetChildren()) do
					if c:IsA("Decal") then
						if plain and e.score >= 12 and faceHits[p] and not faceHits[p][c.Face] then
							c:Destroy()
							decalsCut += 1
						else
							decals += 1
						end
					elseif c:IsA("SurfaceGui") then
						guis += 1
					end
				end
			end
			for _, p in ipairs(keptParts) do p.Parent = final end
			final.Parent = wm
			clone:Destroy()
			task.wait()
			local mn2, mx2 = bounds(keptParts, F)
			local size2 = mx2 - mn2
			local cW = F:PointToWorldSpace(Vector3.new((mn2.X + mx2.X) * 0.5, mn2.Y, (mn2.Z + mx2.Z) * 0.5))
			final.WorldPivot = CFrame.lookAt(cW, cW + front)
			final:SetAttribute("Width", size2.X)
			final:SetAttribute("Depth", size2.Z)
			final:SetAttribute("Height", size2.Y)
			final:SetAttribute("Kind", o.kind or "other")
			final:SetAttribute("Source", o.source or "")
			local cover = {}
			for _, f in ipairs(faces) do
				local w = f.a[2] - f.a[1]
				local n, near, any = 0, 0, 0
				local stepC = math.max(1, math.sqrt(w * size.Y / 900))
				local a = f.a[1] + stepC * 0.5
				while a < f.a[2] do
					local y = mn.Y + stepC * 0.5
					while y < mx.Y do
						local pL
						if f.axis == "z" then pL = Vector3.new(a, y, f.fixed) else pL = Vector3.new(f.fixed, y, a) end
						local d3 = F:VectorToWorldSpace(-f.n)
						local r = wm:Raycast(F:PointToWorldSpace(pL) - d3 * 60, d3 * (60 + diag))
						n += 1
						if r then
							any += 1
							if r.Distance - 60 <= 4 then near += 1 end
						end
						y += stepC
					end
					a += stepC
				end
				cover[f.id] = string.format("%d/%d", math.floor(near / n * 100 + 0.5), math.floor(any / n * 100 + 0.5))
			end
			J.cover = cover
			J.parts, J.startParts = #kept, startParts
			J.mesh, J.union, J.decals, J.decalsCut, J.guis, J.noCollide = mesh, union, decals, decalsCut, guis, noCollide
			J.removed = removed
			J.instances = #final:GetDescendants()
		end)
		J.err = (not ok) and tostring(err) or nil
		J.stage = ok and "ready" or "failed"
		J.done = true
	end)
	return "started " .. name
end

-- true footprint from a top-down ray silhouette (a union's box can be far bigger than its shape); pivot to the ground
function MX.fin(name, groundY)
	local J = MX.jobs[name]
	local wm = SS.MXExport_Stage
	local m = wm:FindFirstChild(name)
	if not m then return "no model" end
	local pv = m.WorldPivot
	local W, D, H = m:GetAttribute("Width"), m:GetAttribute("Depth"), m:GetAttribute("Height")
	local step = (W * D > 4000) and 0.5 or 0.25
	local x0, x1, z0, z1, top = math.huge, -math.huge, math.huge, -math.huge, -math.huge
	local yTop = pv.Position.Y + H + 20
	local x = -W / 2 - 1
	while x <= W / 2 + 1 do
		local z = -D / 2 - 1
		while z <= D / 2 + 1 do
			local o = pv:PointToWorldSpace(Vector3.new(x, 0, z))
			local r = wm:Raycast(Vector3.new(o.X, yTop, o.Z), Vector3.new(0, -(H + 60), 0))
			if r then
				if x < x0 then x0 = x end
				if x > x1 then x1 = x end
				if z < z0 then z0 = z end
				if z > z1 then z1 = z end
				if r.Position.Y > top then top = r.Position.Y end
			end
			z += step
		end
		x += step
	end
	local r1 = function(v) return math.floor(v * 10 + 0.5) / 10 end
	local newC = pv:PointToWorldSpace(Vector3.new((x0 + x1) / 2, 0, (z0 + z1) / 2))
	local below = groundY - pv.Position.Y
	local c = Vector3.new(newC.X, groundY, newC.Z)
	m.WorldPivot = CFrame.lookAt(c, c + pv.LookVector)
	J.width, J.depth, J.height, J.below = r1(x1 - x0 + step), r1(z1 - z0 + step), r1(top - groundY), r1(below)
	m:SetAttribute("Width", J.width)
	m:SetAttribute("Depth", J.depth)
	m:SetAttribute("Height", J.height)
	m:SetAttribute("Below", J.below)
	J.x, J.y, J.z = math.floor(newC.X + 0.5), groundY, math.floor(newC.Z + 0.5)
	J.look = string.format("%.0f,%.0f", pv.LookVector.X, pv.LookVector.Z)
	local scr = 0
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then scr += 1 end
	end
	J.scriptsLeft = scr
	return "ok"
end

function MX.line(name)
	local J = MX.jobs[name]
	if not J then return name .. ": no job" end
	if not J.done then return name .. ": running " .. J.stage end
	if J.err then return name .. ": FAILED " .. J.err end
	local P = MX.pre[name] or {scripts = -1, flagged = {}}
	local rem = {}
	for k, v in pairs(J.removed) do table.insert(rem, k .. "=" .. v) end
	table.sort(rem)
	return string.format("%s | parts %d (src %d, vis %d, capdrop %d, least %d) mesh %d union %d decals %d (cut %d) guis %d nocollide %d | W %.1f D %.1f H %.1f below %.1f at %d,%d look %s | cover F %s B %s L %s R %s | rays %d | srcScripts %d left %d flagged [%s] | inst %d | removed %s",
		name, J.parts, J.startParts, J.visible, J.capDropped, J.leastScoreKept, J.mesh, J.union, J.decals, J.decalsCut, J.guis, J.noCollide,
		J.width or 0, J.depth or 0, J.height or 0, J.below or 0, J.x or 0, J.z or 0, J.look or "?", J.cover.F, J.cover.B, J.cover.L, J.cover.R, J.rays,
		P.scripts, J.scriptsLeft or -1, table.concat(P.flagged, "; "), J.instances, table.concat(rem, " "))
end

-- runs the whole queue; every finished stage stays as ServerStorage.MXExport_done_<name> until wipeAll
function MX.auto()
	if MX.running then return "already running" end
	MX.running = true
	task.spawn(function()
		while MX.qi < #MX.Q do
			MX.qi += 1
			local q = MX.Q[MX.qi]
			local okAll, e = pcall(function()
				local m = q.inst
				local pre = m:Clone()
				local P = {scripts = 0, flagged = {}}
				for _, d in ipairs(pre:GetDescendants()) do
					if d:IsA("LuaSourceContainer") then
						P.scripts += 1
						local okS, src = pcall(function() return d.Source end)
						if okS then
							local f = MX.flagSource(src)
							if #f > 0 and #P.flagged < 10 then table.insert(P.flagged, d.Name .. "[" .. table.concat(f, ",") .. "]") end
						end
					end
				end
				for _, d in ipairs(pre:GetDescendants()) do
					if d:IsA("LuaSourceContainer") and d.Parent then d:Destroy() end
				end
				MX.pre[q.name] = P
				local o = q.o or {}
				o.front = MX.DIR[q.front] or q.front
				o.kind = q.kind
				o.source = q.source
				MX.prep(pre, q.name, o)
				pre:Destroy()
				local J = MX.jobs[q.name]
				while not J.done do task.wait(0.2) end
				if not J.err then
					MX.fin(q.name, q.ground)
					local old = SS:FindFirstChild("MXExport_done_" .. q.name)
					if old then old:Destroy() end
					SS.MXExport_Stage.Name = "MXExport_done_" .. q.name
				else
					local st = SS:FindFirstChild("MXExport_Stage")
					if st then st:Destroy() end
				end
			end)
			table.insert(MX.log, q.name .. (okAll and " ok" or (" ERR " .. tostring(e))))
		end
		MX.running = false
	end)
	return "auto started"
end

function MX.aabb(m)
	local mn, mx
	local n = 0
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.98 then
			n += 1
			local cf, s = d.CFrame, d.Size * 0.5
			local e = Vector3.new(
				math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z,
				math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z,
				math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z)
			if not mn then mn = d.Position - e mx = d.Position + e else mn = mn:Min(d.Position - e) mx = mx:Max(d.Position + e) end
		end
	end
	return mn, mx, n
end

function MX.desc(m)
	local area, texts, names = {}, {}, {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.5 then
			local s = d.Size
			local k = d.Material.Name .. " " .. math.floor(d.Color.R * 255) .. "," .. math.floor(d.Color.G * 255) .. "," .. math.floor(d.Color.B * 255)
			area[k] = (area[k] or 0) + s.X * s.Y + s.Y * s.Z + s.X * s.Z
		elseif d:IsA("TextLabel") and #d.Text > 1 and #texts < 6 then
			table.insert(texts, string.sub(d.Text, 1, 24))
		elseif d:IsA("Model") and d.Name ~= "Model" and #names < 8 then
			table.insert(names, string.sub(d.Name, 1, 18))
		end
	end
	local arr = {}
	for k, v in pairs(area) do table.insert(arr, {k, v}) end
	table.sort(arr, function(a, b) return a[2] > b[2] end)
	local top = {}
	for i = 1, math.min(4, #arr) do table.insert(top, arr[i][1]) end
	return table.concat(top, " ; ") .. " | texts: " .. table.concat(texts, "/") .. " | models: " .. table.concat(names, "/")
end

-- camera only: look at an instance from its `front` side
function MX.look(inst, front, dist, side, up)
	local mn, mx = MX.aabb(inst)
	local c = (mn + mx) / 2
	local f = MX.DIR[front]
	local r = Vector3.new(-f.Z, 0, f.X)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = CFrame.lookAt(c + f * (dist or 60) + r * (side or 25) + Vector3.new(0, up or 12, 0), c + Vector3.new(0, 2, 0))
	cam.Focus = CFrame.new(c)
	return string.format("look %.0f,%.0f,%.0f size %.0fx%.0fx%.0f base %.1f", c.X, c.Y, c.Z, mx.X - mn.X, mx.Y - mn.Y, mx.Z - mn.Z, mn.Y)
end

return "MX installed"
