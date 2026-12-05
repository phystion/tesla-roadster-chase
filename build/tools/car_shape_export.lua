-- The Roadster's shape for an offline paint preview (2026-11-07, the paint agent: the Admin Blue candidates' stills, rendered in Blender
-- by build/tools/paint_preview_blender.py (runner: build/tools/paint_preview.py)). Read-only for the place: the real modules from main's src loaded from their text on stand-ins, a car
-- built under ServerStorage and destroyed before it returns. POSTs JSON to the project relay (build/relay.py on 8794):
--   groups: the body's mesh groups from RoadsterGeometry.build("hi") (the body is built from them): verts (x, y, z ...), tris (1-based),
--           and how the built car wears each (colour, material, transparency, reflectance)
--   parts:  every other BasePart of a built Roadster (lamps, wheels, plate, interior ...): class, shape, size, CFrame in the root's frame,
--           colour, material, transparency, reflectance
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/car_shape_export.lua", true))()({ paint = "Blaze" })
local HS = game:GetService("HttpService")
local ROOT = "http://127.0.0.1:58761/"
local RELAY = "http://127.0.0.1:8794/upload/"
local ENV = getfenv()

return function(opts: any?)
	opts = opts or {}
	local BASE = ROOT .. "src/"
	local realRS = game:GetService("ReplicatedStorage")
	local realShared = realRS:WaitForChild("Shared")
	local loaded = {}
	local function folderTok(name: string, real: Instance?): any
		local t: any = { Name = name, children = {}, real = real }
		function t:WaitForChild(n: string): any
			local c = self.children[n]
			if c ~= nil then
				return c
			end
			return if self.real then self.real:WaitForChild(n, 5) else nil
		end
		function t:FindFirstChild(n: string): any
			local c = self.children[n]
			if c ~= nil then
				return c
			end
			return if self.real then self.real:FindFirstChild(n) else nil
		end
		return t
	end
	local shared = folderTok("Shared", realShared)
	local rsTok = folderTok("ReplicatedStorage", realRS)
	rsTok.children.Shared = shared
	local fakeGame = setmetatable({}, {
		__index = function(_, k)
			if k == "GetService" then
				return function(_, name: string)
					if name == "ReplicatedStorage" then
						return rsTok
					end
					return game:GetService(name)
				end
			end
			local v = (game :: any)[k]
			if type(v) == "function" then
				return function(_, ...)
					return v(game, ...)
				end
			end
			return v
		end,
	})
	local req: any
	req = function(x: any): any
		if type(x) == "table" and x.rel then
			local m = loaded[x]
			if m == nil then
				local fn, err = loadstring((string.gsub(HS:GetAsync(BASE .. x.rel, true), "\r", "")), "=" .. x.Name)
				if not fn then
					error("compile " .. x.Name .. ": " .. tostring(err))
				end
				setfenv(fn, setmetatable({ script = x, require = req, game = fakeGame }, { __index = ENV }))
				m = fn()
				loaded[x] = m
			end
			return m
		end
		return require(x)
	end
	for _, n in { "GalaxyTiles", "PaintStars", "Visuals", "VisualsV2", "Config", "CosmeticTiers", "RoadsterGeometry", "RoadsterGeometryV2" } do
		shared.children[n] = { Name = n, Parent = shared, rel = "Shared/" .. n .. ".lua" }
	end
	local Config = req(shared.children.Config)
	local Visuals = req(shared.children.Visuals)
	local G = req(shared.children[if opts.body == "V2" then "RoadsterGeometryV2" else "RoadsterGeometry"])
	local geo = G.build("hi")
	local holder = Instance.new("Folder")
	holder.Name = "PaintPreviewExport"
	holder.Archivable = false
	holder.Parent = game:GetService("ServerStorage")
	local ok, err = pcall(function()
		local look = Config.lookAttributes({ Paint = opts.paint or "Blaze", Body = opts.body })
		local car = Visuals.createRoadster(nil, look, Config)
		car.Parent = holder
		local root = car.PrimaryPart
		local rootCf = root.CFrame
		local function r4(x: number): number
			return math.floor(x * 10000 + 0.5) / 10000
		end
		local function looks(p: BasePart): any
			return {
				color = { math.floor(p.Color.R * 255 + 0.5), math.floor(p.Color.G * 255 + 0.5), math.floor(p.Color.B * 255 + 0.5) },
				material = p.Material.Name,
				variant = p.MaterialVariant,
				transparency = r4(p.Transparency),
				reflectance = r4(p.Reflectance),
			}
		end
		local groupNames = {}
		local out = { groups = {}, parts = {}, paint = opts.paint or "Blaze", body = opts.body or "Roadster" }
		for name, g in geo.groups do
			local verts = table.create(#g.verts * 3)
			for _, v in g.verts do
				table.insert(verts, r4(v.X))
				table.insert(verts, r4(v.Y))
				table.insert(verts, r4(v.Z))
			end
			local tris = table.create(#g.tris * 3)
			for _, t in g.tris do
				table.insert(tris, t[1])
				table.insert(tris, t[2])
				table.insert(tris, t[3])
			end
			-- how the built car wears it (the body MeshPart "Body<name>", a door piece by its own name)
			local mp = car:FindFirstChild("Body" .. name, true) or car:FindFirstChild(name, true)
			local entry: any = { verts = verts, tris = tris }
			if mp and mp:IsA("BasePart") then
				entry.look = looks(mp)
				entry.galaxy = mp:FindFirstChild("Galaxy") ~= nil
				groupNames[mp] = true
			end
			out.groups[name] = entry
		end
		for _, p in car:GetDescendants() do
			if p:IsA("BasePart") and not groupNames[p] and p ~= root then
				local rel = rootCf:ToObjectSpace(p.CFrame)
				local comps = { rel:GetComponents() }
				for i, c in comps do
					comps[i] = r4(c)
				end
				local e = looks(p)
				e.name = p.Name
				e.class = p.ClassName
				e.shape = if p:IsA("Part") then p.Shape.Name else nil
				e.size = { r4(p.Size.X), r4(p.Size.Y), r4(p.Size.Z) }
				e.cf = comps
				e.mesh = if p:IsA("MeshPart") then true else nil
				table.insert(out.parts, e)
			end
		end
		local body = HS:JSONEncode(out)
		local res = HS:PostAsync(RELAY .. (opts.file or "roadster_export.json"), body, Enum.HttpContentType.TextPlain)
		out = nil
		return res
	end)
	holder:Destroy()
	if not ok then
		return "FAILED: " .. tostring(err)
	end
	return "ok " .. tostring(err)
end
