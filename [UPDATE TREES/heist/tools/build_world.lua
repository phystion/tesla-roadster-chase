-- build_world.lua (heist copy, WORLD agent): builds everything 3D of the missions into workspace.Map.Missions
-- from data (tools/world_data.lua + Shared.Missions.Places), re-runnable, keeping the user's hand edits.
-- Only runs in the heist copy (game.Name "heist.rbxl", PlaceId 0), edit mode. Run through execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/build_world.lua", true))()(
--       { mode = "dry" })            -- "dry" (default): report what a build would change, change nothing
--                                     -- "apply": build / update; "undo": remove everything it built, restore what it changed
--                                     -- only = { "course_skyline", ... }: limit to these groups
--
-- Record: every instance it makes carries attribute WorldId (stable id from the data) and WorldSig (a fingerprint of
-- the properties it set). A re-run finds its instances by WorldId: one whose current fingerprint still equals WorldSig
-- is updated to the new data; one that differs was edited by hand in Studio and is KEPT (reported, never overwritten).
-- Existing map parts it changes (rooms opened in solid shops) carry WorldId + WorldWas (their original values, JSON) +
-- WorldSig; "undo" puts WorldWas back.
-- Undo waypoints round every apply / undo ("Before WORLD build ..." / "WORLD build ..."), so the user's own Ctrl+Z
-- never takes our parts with it and one Ctrl+Z takes the whole build back.
local HS = game:GetService("HttpService")
local CHS = game:GetService("ChangeHistoryService")
local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")

local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/"

----------------------------------------------------------------------------------------------------------------------
-- fingerprints
----------------------------------------------------------------------------------------------------------------------
local function r3(n: number): string
	local v = math.floor(n * 1000 + 0.5) / 1000
	if v == 0 then
		v = 0 -- no "-0"
	end
	return tostring(v)
end

local function sigCF(cf: CFrame): string
	local c = { cf:GetComponents() }
	local t = {}
	for i, v in c do
		t[i] = if i <= 3 then r3(v) else tostring(math.floor(v * 10000 + 0.5) / 10000)
	end
	return table.concat(t, ",")
end

local function sigV3(v: Vector3): string
	return r3(v.X) .. "," .. r3(v.Y) .. "," .. r3(v.Z)
end

local function sigColor(c: Color3): string
	return math.floor(c.R * 255 + 0.5) .. "," .. math.floor(c.G * 255 + 0.5) .. "," .. math.floor(c.B * 255 + 0.5)
end

local function partSigOf(class: string, shape: string, cf: CFrame, size: Vector3, color: Color3, material: string,
	transparency: number, cc: boolean, cq: boolean, cs: boolean): string
	return table.concat({ class, shape, sigCF(cf), sigV3(size), sigColor(color), material,
		tostring(math.floor(transparency * 100 + 0.5)), tostring(cc), tostring(cq), tostring(cs) }, "|")
end

-- (2026-11-07, climbs agent) a part's decal (item.decal = { texture, face?, color?, transparency?, name? }): one Decal child
-- (WorldChild, made by applyPart). Its fields join the fingerprint only when there is one, so every part without a decal
-- keeps the fingerprint it had (no rebuild of them); a decal edited by hand reads as a hand edit (kept).
local function decalSigOf(texture: string, face: string, color: Color3, transparency: number): string
	return "|decal=" .. texture .. "," .. face .. "," .. sigColor(color) .. "," .. tostring(math.floor(transparency * 100 + 0.5))
end

local function specSig(s: any): string
	if s.kind == "prop" then
		return table.concat({ "prop", s.name, r3(s.scale or 1), sigCF(s.cf), sigCF(s.rot or CFrame.identity) }, "|")
	end
	local deco = ""
	if s.decal then
		local D = s.decal
		deco = decalSigOf(D.texture, (D.face or Enum.NormalId.Front).Name, D.color or Color3.new(1, 1, 1), D.transparency or 0)
	end
	return partSigOf(s.class or "Part", if s.shape then s.shape.Name else "Block", s.cf, s.size, s.color,
		s.material.Name, s.transparency or 0, s.collide ~= false, if s.query == nil then s.collide ~= false else s.query,
		s.shadow == true) .. deco
end

local function instSig(inst: Instance): string
	if inst:IsA("Model") then
		return table.concat({ "prop", tostring(inst:GetAttribute("WorldProp")), r3(inst:GetAttribute("WorldScale") or 1),
			sigCF(inst:GetPivot()), tostring(inst:GetAttribute("WorldRot")) }, "|")
	end
	local p = inst :: BasePart
	local shape = if p:IsA("Part") then (p :: Part).Shape.Name else "Block"
	local deco = ""
	for _, c in p:GetChildren() do
		if c:IsA("Decal") and c:GetAttribute("WorldChild") then
			local d = c :: Decal
			deco = decalSigOf(d.Texture, d.Face.Name, d.Color3, d.Transparency)
			break
		end
	end
	return partSigOf(p.ClassName, shape, p.CFrame, p.Size, p.Color, p.Material.Name, p.Transparency, p.CanCollide,
		p.CanQuery, p.CastShadow) .. deco
end

-- mods (existing map parts): only the keys the data sets
local function modSigOf(values: { [string]: any }): string
	local keys = {}
	for k in values do
		table.insert(keys, k)
	end
	table.sort(keys)
	local t = {}
	for _, k in keys do
		local v = values[k]
		local s
		if typeof(v) == "CFrame" then
			s = sigCF(v)
		elseif typeof(v) == "Vector3" then
			s = sigV3(v)
		elseif typeof(v) == "Color3" then
			s = sigColor(v)
		elseif typeof(v) == "number" then
			s = r3(v)
		else
			s = tostring(v)
		end
		table.insert(t, k .. "=" .. s)
	end
	return table.concat(t, ";")
end

local function encodeVal(v: any): any
	if typeof(v) == "CFrame" then
		return { t = "CF", v = { v:GetComponents() } }
	elseif typeof(v) == "Vector3" then
		return { t = "V3", v = { v.X, v.Y, v.Z } }
	elseif typeof(v) == "Color3" then
		return { t = "C3", v = { v.R, v.G, v.B } }
	elseif typeof(v) == "EnumItem" then
		return { t = "E", v = tostring(v) }
	end
	return { t = "P", v = v }
end

local function decodeVal(e: any): any
	if e.t == "CF" then
		return CFrame.new(table.unpack(e.v))
	elseif e.t == "V3" then
		return Vector3.new(e.v[1], e.v[2], e.v[3])
	elseif e.t == "C3" then
		return Color3.new(e.v[1], e.v[2], e.v[3])
	elseif e.t == "E" then
		local _, enumName, item = string.match(e.v, "^(Enum)%.(%w+)%.(%w+)$")
		return (Enum :: any)[enumName][item]
	end
	return e.v
end

----------------------------------------------------------------------------------------------------------------------
-- making instances
----------------------------------------------------------------------------------------------------------------------
local function applyPart(p: BasePart, s: any)
	p.Name = s.name or "Part"
	if s.shape and p:IsA("Part") then
		(p :: Part).Shape = s.shape
	end
	p.Size = s.size
	p.CFrame = s.cf
	p.Color = s.color
	p.Material = s.material
	p.Transparency = s.transparency or 0
	p.Anchored = true
	p.CanCollide = s.collide ~= false
	p.CanQuery = if s.query == nil then s.collide ~= false else s.query
	p.CanTouch = false
	p.CastShadow = s.shadow == true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Reflectance = s.reflectance or 0
	for _, c in p:GetChildren() do
		if c:GetAttribute("WorldChild") then
			c:Destroy()
		end
	end
	if s.light then
		local L = s.light
		local l: Light
		if L.kind == "Surface" then
			local sl = Instance.new("SurfaceLight")
			sl.Face = L.face or Enum.NormalId.Bottom
			sl.Angle = L.angle or 90
			l = sl
		elseif L.kind == "Spot" then
			local sp = Instance.new("SpotLight")
			sp.Face = L.face or Enum.NormalId.Bottom
			sp.Angle = L.angle or 90
			l = sp
		else
			l = Instance.new("PointLight")
		end
		l.Brightness = L.brightness or 1
		l.Range = L.range or 16
		l.Color = L.color or Color3.new(1, 1, 1)
		l.Shadows = false
		l:SetAttribute("WorldChild", true)
		l.Parent = p
	end
	if s.decal then
		local D = s.decal
		local d = Instance.new("Decal")
		d.Name = D.name or "Decal"
		d.Texture = D.texture
		d.Face = D.face or Enum.NormalId.Front
		d.Color3 = D.color or Color3.new(1, 1, 1)
		d.Transparency = D.transparency or 0
		d:SetAttribute("WorldChild", true)
		d.Parent = p
	end
	if s.tags then
		for _, t in s.tags do
			CS:AddTag(p, t)
		end
	end
	if s.attrs then
		for k, v in s.attrs do
			p:SetAttribute(k, v)
		end
	end
end

local function newPart(s: any): BasePart
	local p = Instance.new(s.class or "Part") :: BasePart
	applyPart(p, s)
	return p
end

-- Props: a clone of ServerStorage.ToolboxProps[name], scaled, turned by rot (world axes, about its pivot) so its front
-- faces -Z, then its world-aligned bounding box's bottom centre put on cf.Position and turned by cf's rotation.
local function makeProp(s: any): Model?
	local lib = SS:FindFirstChild("ToolboxProps")
	local src = lib and lib:FindFirstChild(s.name)
	if not src then
		return nil
	end
	local m = src:Clone() :: Model
	-- (no PrimaryPart: with one, WorldPivot can't be set and GetBoundingBox measures in the part's own frame)
	m.PrimaryPart = nil
	if s.scale and s.scale ~= 1 then
		m:ScaleTo(m:GetScale() * s.scale)
	end
	local p0 = m:GetPivot()
	m:PivotTo(CFrame.new(p0.Position) * (s.rot or CFrame.identity) * p0.Rotation)
	m.WorldPivot = CFrame.new(m:GetPivot().Position)
	local bcf, bsize = m:GetBoundingBox()
	m.WorldPivot = CFrame.new(bcf.Position - Vector3.new(0, bsize.Y / 2, 0))
	m:PivotTo(s.cf)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			if s.collide == false then
				d.CanCollide = false
				d.CanQuery = false
			end
			-- small parts never cast shadows (perf pass rule); a big prop keeps its own setting
			if d.Size.Magnitude < 6 then
				d.CastShadow = false
			end
			if d:IsA("MeshPart") then
				pcall(function()
					(d :: MeshPart).RenderFidelity = Enum.RenderFidelity.Automatic
				end)
			end
		end
	end
	m.Name = s.label or s.name
	m:SetAttribute("WorldProp", s.name)
	m:SetAttribute("WorldScale", s.scale or 1)
	m:SetAttribute("WorldRot", sigCF(s.rot or CFrame.identity))
	return m
end

----------------------------------------------------------------------------------------------------------------------
-- finding things
----------------------------------------------------------------------------------------------------------------------
local function resolvePath(path: string): Instance?
	local cur: Instance? = workspace
	for name in string.gmatch(path, "[^%.]+") do
		cur = cur and cur:FindFirstChild(name)
	end
	return cur
end

-- a map part to change: by its WorldId if already changed, else by parent path + name (+ the point it was nearest to)
local function findModTarget(spec: any, byId: { [string]: Instance }): Instance?
	local hit = byId[spec.id]
	if hit then
		return hit
	end
	local parent = resolvePath(spec.path)
	if not parent then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, c in parent:GetChildren() do
		if c.Name == spec.name and c:IsA("BasePart") and not c:GetAttribute("WorldId") then
			local d = if spec.near then (c.Position - spec.near).Magnitude else 0
			if d < bestD then
				best, bestD = c, d
			end
		end
	end
	if best and spec.near and bestD > (spec.nearTol or 2) then
		return nil
	end
	return best
end

local function readValues(inst: Instance, keys: { string }): { [string]: any }
	local t = {}
	for _, k in keys do
		t[k] = (inst :: any)[k]
	end
	return t
end

----------------------------------------------------------------------------------------------------------------------
-- context for the data file
----------------------------------------------------------------------------------------------------------------------
local function loadPlaces(): any
	local m = RS:FindFirstChild("Shared") and RS.Shared:FindFirstChild("Missions") and RS.Shared.Missions:FindFirstChild("Places")
	if not m then
		return nil
	end
	local clone = m:Clone() -- a fresh require (edit mode caches the old result)
	clone.Parent = SS
	local ok, P = pcall(require, clone)
	clone:Destroy()
	return if ok then P else nil
end

local function fetch(name: string): string
	local src = HS:GetAsync(BASE .. name, true)
	return (string.gsub(src, "\r", ""))
end

----------------------------------------------------------------------------------------------------------------------
-- main
----------------------------------------------------------------------------------------------------------------------
return function(opts: any?): string
	assert(game.Name == "heist.rbxl" and game.PlaceId == 0, "build_world refused: this Studio is '" .. game.Name .. "', not heist.rbxl")
	opts = opts or {}
	local mode = opts.mode or "dry"
	local only: { [string]: boolean }? = nil
	if opts.only then
		only = {}
		for _, g in opts.only do
			(only :: any)[g] = true
		end
	end
	local t0 = os.clock()

	local Places = loadPlaces()
	assert(Places, "Shared.Missions.Places missing or failed to require")
	local dataFn = assert(loadstring(fetch("world_data.lua"), "=world_data"))()
	local plan: { any } = {}
	local groupsInfo: { [string]: any } = {}
	-- ground under (x, z): the map without our own parts (terrain, roads, roofs), water ignored
	local groundParams = RaycastParams.new()
	groundParams.FilterType = Enum.RaycastFilterType.Exclude
	groundParams.RespectCanCollide = true
	groundParams.IgnoreWater = true
	local ownRoot = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Missions")
	groundParams.FilterDescendantsInstances = if ownRoot then { ownRoot } else {}
	local ctx = {
		Places = Places,
		add = function(item: any)
			assert(type(item.id) == "string" and type(item.group) == "string", "item needs id and group")
			table.insert(plan, item)
		end,
		group = function(name: string, info: any)
			groupsInfo[name] = info
		end,
		find = resolvePath,
		ground = function(x: number, z: number): number
			local r = workspace:Raycast(Vector3.new(x, 900, z), Vector3.new(0, -1000, 0), groundParams)
			return if r then r.Position.Y else 0
		end,
	}
	dataFn(ctx)

	-- the plan, filtered and indexed
	local planById: { [string]: any } = {}
	local ordered: { any } = {}
	for _, item in plan do
		if only and not only[item.group] then
			continue
		end
		assert(planById[item.id] == nil, "duplicate id " .. item.id)
		planById[item.id] = item
		table.insert(ordered, item)
	end

	-- what exists
	local map = workspace:FindFirstChild("Map")
	assert(map, "workspace.Map missing")
	local root = map:FindFirstChild("Missions")
	local existing: { [string]: Instance } = {}
	local modsById: { [string]: Instance } = {}
	-- (built parts can live outside Map.Missions: a room's walls sit in their building's model, item.parent)
	for _, d in map:GetDescendants() do
		local id = d:GetAttribute("WorldId")
		if type(id) == "string" then
			if d:GetAttribute("WorldWas") ~= nil then
				modsById[id] = d
			else
				existing[id] = d
			end
		end
	end
	local function groupOfId(id: string): string
		return string.match(id, "^[^%.]+") or id
	end

	local report = { new = {}, updated = {}, same = 0, kept = {}, removed = {}, keptOrphans = {}, missing = {}, modsApplied = {}, modsKept = {} }

	if mode == "apply" or mode == "undo" then
		CHS:SetWaypoint("Before WORLD build " .. mode)
	end

	if mode == "undo" then
		local removed, kept = 0, 0
		for id, inst in existing do
			if only and not only[groupOfId(id)] then
				continue
			end
			if inst:IsA("Folder") or (inst:IsA("Model") and inst:GetAttribute("WorldGroup")) then
				continue
			end
			if instSig(inst) == inst:GetAttribute("WorldSig") or opts.force then
				inst:Destroy()
				removed += 1
			else
				kept += 1
				table.insert(report.kept, id)
			end
		end
		local restored = 0
		for id, inst in modsById do
			if only and not only[groupOfId(id)] then
				continue
			end
			local was = HS:JSONDecode(inst:GetAttribute("WorldWas"))
			for k, e in was do
				(inst :: any)[k] = decodeVal(e)
			end
			inst:SetAttribute("WorldWas", nil)
			inst:SetAttribute("WorldSig", nil)
			inst:SetAttribute("WorldId", nil)
			restored += 1
		end
		-- empty group models / folders go too
		if root then
			for _, g in root:GetChildren() do
				if #g:GetDescendants() == 0 then
					g:Destroy()
				end
			end
			if #root:GetChildren() == 0 then
				root:Destroy()
			end
		end
		CHS:SetWaypoint("WORLD build undo")
		return string.format("undo: removed %d, kept %d hand-edited (%s), restored %d map parts", removed, kept,
			table.concat(report.kept, ", "), restored)
	end

	-- ensure the root and group models
	local function ensureRoot(): Folder
		local r = map:FindFirstChild("Missions")
		if not r then
			r = Instance.new("Folder")
			r.Name = "Missions"
			r.Parent = map
		end
		return r :: Folder
	end
	local groupModels: { [string]: Model } = {}
	local function groupModel(name: string): Model
		if groupModels[name] then
			return groupModels[name]
		end
		local r = ensureRoot()
		local g = r:FindFirstChild(name)
		if not g then
			g = Instance.new("Model")
			g.Name = name
			g:SetAttribute("WorldGroup", true)
			g.Parent = r
		end
		local info = groupsInfo[name]
		local wantMode = if info and info.streaming == "Persistent" then Enum.ModelStreamingMode.Persistent else Enum.ModelStreamingMode.Default
		if (g :: Model).ModelStreamingMode ~= wantMode then
			(g :: Model).ModelStreamingMode = wantMode
		end
		groupModels[name] = g :: Model
		return g :: Model
	end

	-- 1) every planned item
	for _, s in ordered do
		if s.kind == "mod" then
			local target = findModTarget(s, modsById)
			if not target then
				table.insert(report.missing, s.id .. " (" .. s.path .. "." .. s.name .. ")")
				continue
			end
			local keys = {}
			for k in s.set do
				table.insert(keys, k)
			end
			local want = modSigOf(s.set)
			local recorded = target:GetAttribute("WorldSig")
			if recorded ~= nil and modSigOf(readValues(target, keys)) ~= recorded then
				table.insert(report.modsKept, s.id)
				continue
			end
			if recorded == want then
				report.same += 1
				continue
			end
			table.insert(report.modsApplied, s.id)
			if mode == "apply" then
				if target:GetAttribute("WorldWas") == nil then
					local was = {}
					for _, k in keys do
						was[k] = encodeVal((target :: any)[k])
					end
					target:SetAttribute("WorldWas", HS:JSONEncode(was))
				end
				for k, v in s.set do
					(target :: any)[k] = v
				end
				target:SetAttribute("WorldId", s.id)
				target:SetAttribute("WorldSig", want)
			end
			continue
		end

		local want = specSig(s)
		local inst = existing[s.id]
		if inst then
			local recorded = inst:GetAttribute("WorldSig")
			local cur = instSig(inst)
			if cur ~= recorded then
				table.insert(report.kept, s.id)
				continue
			end
			local wantParent = if s.parent then resolvePath(s.parent) else nil
			local parentOk = if s.parent then inst.Parent == wantParent else (inst.Parent ~= nil and inst.Parent.Name == s.group)
			if recorded == want and parentOk then
				report.same += 1
				continue
			end
			table.insert(report.updated, s.id)
			if mode == "apply" then
				local parent = wantParent or groupModel(s.group)
				if s.kind == "prop" then
					local m = makeProp(s)
					if m then
						inst:Destroy()
						m:SetAttribute("WorldId", s.id)
						m:SetAttribute("WorldSig", instSig(m))
						m.Parent = parent
					end
				else
					applyPart(inst :: BasePart, s)
					inst:SetAttribute("WorldSig", instSig(inst))
					if inst.Parent ~= parent then
						inst.Parent = parent
					end
				end
			end
		else
			table.insert(report.new, s.id)
			if mode == "apply" then
				local parent = (if s.parent then resolvePath(s.parent) else nil) or groupModel(s.group)
				local made: Instance? = nil
				if s.kind == "prop" then
					made = makeProp(s)
					if not made then
						table.insert(report.missing, s.id .. " (ToolboxProps." .. s.name .. ")")
					end
				else
					made = newPart(s)
				end
				if made then
					made:SetAttribute("WorldId", s.id)
					made:SetAttribute("WorldSig", instSig(made))
					made.Parent = parent
				end
			end
		end
	end

	-- 2) what was built before and is no longer in the data
	for id, inst in existing do
		if planById[id] or inst:GetAttribute("WorldGroup") then
			continue
		end
		if only and not only[groupOfId(id)] then
			continue
		end
		if instSig(inst) == inst:GetAttribute("WorldSig") then
			table.insert(report.removed, id)
			if mode == "apply" then
				inst:Destroy()
			end
		else
			table.insert(report.keptOrphans, id)
		end
	end

	if mode == "apply" then
		CHS:SetWaypoint("WORLD build apply")
	end

	-- counts per group (what is in Studio now, or what the plan would make on a dry run)
	local counts: { [string]: { parts: number, props: number, tris: number } } = {}
	local function addCount(g: string, parts: number, props: number, tris: number)
		local c = counts[g] or { parts = 0, props = 0, tris = 0 }
		c.parts += parts
		c.props += props
		c.tris += tris
		counts[g] = c
	end
	local lib = SS:FindFirstChild("ToolboxProps")
	for _, s in ordered do
		if s.kind == "prop" then
			local src = lib and lib:FindFirstChild(s.name)
			local n = 0
			if src then
				for _, d in src:GetDescendants() do
					if d:IsA("BasePart") then
						n += 1
					end
				end
			end
			addCount(s.group, n, 1, (src and src:GetAttribute("Tris")) or 0)
		elseif s.kind ~= "mod" then
			local tris = 12
			if s.class == "WedgePart" then
				tris = 8
			elseif s.shape == Enum.PartType.Cylinder then
				tris = 76
			elseif s.shape == Enum.PartType.Ball then
				tris = 192
			end
			addCount(s.group, 1, 0, tris)
		end
	end
	local gnames = {}
	for g in counts do
		table.insert(gnames, g)
	end
	table.sort(gnames)
	local lines = {}
	local tp, tt = 0, 0
	for _, g in gnames do
		local c = counts[g]
		tp += c.parts
		tt += c.tris
		table.insert(lines, string.format("  %-22s parts %4d (props %d)  ~tris %d", g, c.parts, c.props, c.tris))
	end

	local function list(t: { string }, max: number): string
		if #t == 0 then
			return "-"
		end
		local s = table.concat(t, ", ", 1, math.min(#t, max))
		return if #t > max then s .. ", ... (" .. #t .. ")" else s
	end
	return table.concat({
		string.format("WORLD build %s in %.2f s: %d planned items", mode, os.clock() - t0, #ordered),
		"  new " .. #report.new .. ": " .. list(report.new, 12),
		"  updated " .. #report.updated .. ": " .. list(report.updated, 12),
		"  unchanged " .. report.same,
		"  HAND-EDITED, kept " .. #report.kept .. ": " .. list(report.kept, 30),
		"  removed (no longer in data) " .. #report.removed .. ": " .. list(report.removed, 12),
		"  hand-edited orphans kept " .. #report.keptOrphans .. ": " .. list(report.keptOrphans, 12),
		"  map parts changed " .. #report.modsApplied .. ": " .. list(report.modsApplied, 12),
		"  map parts hand-edited after our change, kept " .. #report.modsKept .. ": " .. list(report.modsKept, 12),
		"  MISSING " .. #report.missing .. ": " .. list(report.missing, 12),
		"per group (planned):",
		table.concat(lines, "\n"),
		string.format("  total parts %d, ~tris %d", tp, tt),
	}, "\n")
end
