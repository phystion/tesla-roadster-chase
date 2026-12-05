-- build/map/npprops.lua: builds the North Pole prop library ServerStorage.MapProps.NorthPole
-- from the raw template copy in ServerStorage.MapSource.NorthPoleRaw.
-- The raw copy is build/extract/NorthPoleRaw-trimmed.rbxm (import it into
-- ServerStorage.MapSource; it is the folder NorthPoleRaw): one each of the template's
-- Tree, Tree 2, Bush, FallenTree and LoTensionPoleWI2 plus its Skythings, exported
-- read-only from D:/[Roblox Dev/Template Packs/Horror/North Pole.rbxl (0 scripts). The
-- full template export is build/extract/NorthPole-workspace.rbxm.
--
-- Every prop gets its WorldPivot at the bottom centre with LookVector = the side that
-- should face the street, so builders place them with PivotTo(CFrame.new(ground) * yaw).
--   Pine1, Pine2    snowy PBR pines (trunk collides, foliage is decoration)
--   Bush, FallenTree
--   PowerPole       wooden pole and cross arm; attachments WireA/WireB for Beam wires
--   Aurora          the template's aurora beams (Skythings), recentred on the origin
-- The template's log-cabin houses are deliberately not used (user, 2026-10-20: modern dark
-- city buildings instead, nothing furnished, keep the big map light).
-- Run after materials.lua.

local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local V3, CF = L.V3, L.CF
local MAT = Enum.Material

local raw = ServerStorage:FindFirstChild("MapSource") and ServerStorage.MapSource:FindFirstChild("NorthPoleRaw")
assert(raw, "import build/extract/NorthPole-workspace.rbxm into ServerStorage.MapSource.NorthPoleRaw first")
local props = L.folder(ServerStorage, "MapProps")
local lib = L.folder(props, "NorthPole", true)
local report = {}

local STRIP = {
	Script = true, LocalScript = true, ModuleScript = true, PackageLink = true, Camera = true,
	Sound = true, ClickDetector = true, ProximityPrompt = true, Fire = true, Smoke = true, Sparkles = true,
}

-- Common clean-up: no code, anchored, never touch events.
local function clean(root: Instance)
	for _, d in root:GetDescendants() do
		if STRIP[d.ClassName] or d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	L.sanitize(root)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
		end
	end
end

-- Pivot at the bottom centre of the bounding box, LookVector = front.
local function setPivot(m: Model, front: Vector3)
	local cf, size = m:GetBoundingBox()
	local bottom = V3(cf.X, cf.Y - size.Y / 2, cf.Z)
	m.WorldPivot = CFrame.lookAt(bottom, bottom + L.flat(front).Unit)
	m:PivotTo(CF(0, 0, 0))
end

----------------------------------------------------------------------------------------
-- Vegetation
----------------------------------------------------------------------------------------
local function tree(srcName: string, name: string)
	local m = raw.Vegetation:FindFirstChild(srcName):Clone()
	m.Name = name
	clean(m)
	for _, p in m:GetDescendants() do
		if p:IsA("MeshPart") then
			local trunk = p.Material == MAT.Wood
			p.CanCollide = trunk
			p.CanQuery = trunk
			p.CastShadow = true
			p.Name = if trunk then "Trunk" else "Foliage"
		end
	end
	-- pivot at the trunk's foot
	local trunk = m:FindFirstChild("Trunk")
	local _, size = m:GetBoundingBox()
	local cf = m:GetBoundingBox()
	local foot = V3(trunk.Position.X, cf.Y - size.Y / 2, trunk.Position.Z)
	m.WorldPivot = CFrame.lookAt(foot, foot + V3(0, 0, -1))
	m:PivotTo(CF(0, 0, 0))
	m.PrimaryPart = trunk
	m.Parent = lib
	table.insert(report, string.format("%s: %d parts, %.0f tall", name, L.count(m), size.Y))
end
tree("Tree", "Pine1")
tree("Tree 2", "Pine2")

do
	local b = raw.Vegetation:FindFirstChild("Bush"):Clone()
	clean(b)
	b.CanCollide = false
	b.CanQuery = false
	b.CastShadow = false
	local m = Instance.new("Model")
	m.Name = "Bush"
	b.Parent = m
	setPivot(m, V3(0, 0, -1))
	m.Parent = lib
	local f = raw.Vegetation:FindFirstChild("FallenTree"):Clone()
	clean(f)
	f.CanCollide = true
	f.CanQuery = true
	local fm = Instance.new("Model")
	fm.Name = "FallenTree"
	f.Parent = fm
	setPivot(fm, V3(0, 0, -1))
	fm.Parent = lib
end

----------------------------------------------------------------------------------------
-- Power pole: wire attachment points on the cross arm
----------------------------------------------------------------------------------------
do
	local m = raw.Powerlines:FindFirstChild("LoTensionPoleWI2"):Clone()
	m.Name = "PowerPole"
	local sag = m:FindFirstChild("WireSag")
	if sag then
		sag:Destroy()
	end
	clean(m)
	local arm = m:FindFirstChild("Union")
	local pole = m:FindFirstChild("Pole")
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = p == pole
			p.CanQuery = p == pole
		end
	end
	-- the arm runs along its X; wires hang from both ends
	for k, s in { -1, 1 } do
		local a = Instance.new("Attachment")
		a.Name = if k == 1 then "WireA" else "WireB"
		a.Position = V3(s * (arm.Size.X / 2 - 0.4), arm.Size.Y / 2 + 0.2, 0)
		a.Parent = arm
	end
	for _, n in { "Connector1", "Connector2" } do
		local c = m:FindFirstChild(n)
		if c then
			c:Destroy()
		end
	end
	m.PrimaryPart = pole
	setPivot(m, arm.CFrame.LookVector)
	m.Parent = lib
	table.insert(report, string.format("PowerPole: %d parts, arm %.1f", L.count(m), arm.Size.X))
end

----------------------------------------------------------------------------------------
-- Aurora beams (Skythings), recentred so the group's centre is the origin
----------------------------------------------------------------------------------------
do
	local m = Instance.new("Model")
	m.Name = "Aurora"
	for _, p in raw.Skythings:GetChildren() do
		if p.Name == "Aurora" then
			p:Clone().Parent = m
		end
	end
	clean(m)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.CastShadow = false
			p.Transparency = 1
		end
	end
	local cf = m:GetBoundingBox()
	m.WorldPivot = CF(cf.Position)
	m:PivotTo(CF(0, 0, 0))
	m.Parent = lib
	table.insert(report, "Aurora: " .. #m:GetChildren() .. " beam parts")
end

-- asset ids used by the library (for the creator/date audit)
local ids = {}
for _, d in lib:GetDescendants() do
	for _, prop in { "MeshId", "TextureID", "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap", "Texture", "TextureId" } do
		local ok, v = pcall(function()
			return (d :: any)[prop]
		end)
		if ok and type(v) == "string" and v ~= "" then
			local n = string.match(v, "%d+$")
			if n then
				ids[n] = true
			end
		end
	end
end
local list = {}
for n in ids do
	table.insert(list, n)
end
table.sort(list)
lib:SetAttribute("AssetIds", table.concat(list, ","))
table.insert(report, "asset ids: " .. #list)
return table.concat(report, "\n")
