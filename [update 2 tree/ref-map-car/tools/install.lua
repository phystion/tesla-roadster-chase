-- ref-map-car/tools/install.lua: put the RoadsterKit package into the place this Studio has open (edit mode).
--   R.start("tools/install.lua", { mode = "dry" | "install" | "verify" })
-- The package is ONE folder, ServerScriptService.RoadsterKit, built here from manifest.json + src/ (the same folder
-- RoadsterKit.rbxm holds: dragging that file into ServerScriptService by hand is the same install). It carries the
-- CollectionService tag "RoadsterKit". Idempotent: an existing tagged RoadsterKit folder is replaced, its setting
-- attributes kept. Nothing else in the place is touched: no service property, no collision group, no other instance.
-- Refused in Tesla Roadster Chase itself (guard.lua), and where an untagged ServerScriptService.RoadsterKit exists.
-- Map-specific steps (a RoadsterSpawn part, switching off a map's own scripts) are tools/mapstep.lua, not this.
local G, opts = ...
opts = opts or {}
local mode = opts.mode or "dry"
G.check("install", mode ~= "install")

local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local CHS = game:GetService("ChangeHistoryService")
local SSS = game:GetService("ServerScriptService")
local TAG = G.TAG

local manifest = HttpService:JSONDecode(G.fetch("manifest.json")).rows
local DEFAULTS = { StockCar = false, Hud = true, Boost = true, Fly = true, WallRide = true, RespawnKey = "R" }
local OVERRIDES = { "WorldMin", "WorldMax", "FloorY", "CeilingY" }
local VARIANTS = {
	{ "RE_Carbon", Enum.Material.Metal, { 4544954463, 4544953387, 4544953655, 4544953003 }, 1.6 },
	{ "RE_Chrome", Enum.Material.Metal, { 8035492489, 8035495344, 8035493638, 8035496869 }, 4 },
	{ "RE_Paint", Enum.Material.SmoothPlastic, { 0, 0, 0, 8035496869 }, 6 }, -- (build/tools/car_materials.lua)
}

local out = {}
local function add(s)
	out[#out + 1] = s
end

local sources = {}
local function sourceOf(row)
	local s = sources[row.path]
	if not s then
		s = G.fetch(row.file)
		sources[row.path] = s
	end
	return s
end

local function find(root, path)
	local names = string.split(path, "/")
	local cur = root
	for i = 2, #names do
		cur = cur and cur:FindFirstChild(names[i])
	end
	return cur
end

local function verify(kit)
	local okN, bad, compiled, failed, bytes = 0, {}, 0, {}, 0
	for _, row in manifest do
		local inst = find(kit, row.path)
		if not inst then
			bad[#bad + 1] = row.path .. " (missing)"
		elseif inst.ClassName ~= row.class then
			bad[#bad + 1] = row.path .. " (class " .. inst.ClassName .. ")"
		elseif row.file then
			local want = sourceOf(row)
			bytes += #inst.Source
			local wantEnabled = row.enabled ~= false
			local rc = if row.runContext then Enum.RunContext[row.runContext] else nil
			if inst.Source ~= want then
				bad[#bad + 1] = row.path .. " (source differs: " .. #inst.Source .. " vs " .. #want .. ")"
			elseif inst:IsA("BaseScript") and (inst.Enabled ~= wantEnabled or (rc and inst.RunContext ~= rc)) then
				bad[#bad + 1] = row.path .. " (Enabled / RunContext)"
			else
				okN += 1
			end
			local fn, err = loadstring(inst.Source, "=" .. inst.Name)
			if fn then
				compiled += 1
			else
				failed[#failed + 1] = row.path .. ": " .. tostring(err)
			end
		else
			okN += 1
		end
	end
	local extra = #kit:GetDescendants() + 1 - #manifest
	local mats = kit:FindFirstChild("Materials")
	add(("verify: %d of %d rows equal disk, %d scripts compile, %d fail, %d bytes of source, %d other instances (Materials: %d variants)"):format(
		okN, #manifest, compiled, #failed, bytes, extra, mats and #mats:GetChildren() or 0))
	for _, b in bad do
		add("  BAD " .. b)
	end
	for _, f in failed do
		add("  COMPILE " .. f)
	end
	local attrs = {}
	for k, v in kit:GetAttributes() do
		attrs[#attrs + 1] = k .. "=" .. tostring(v)
	end
	table.sort(attrs)
	add("settings on the folder: " .. table.concat(attrs, " "))
	return #bad == 0 and #failed == 0
end

local old = SSS:FindFirstChild("RoadsterKit")
if mode == "verify" then
	if not old then
		return "no ServerScriptService.RoadsterKit"
	end
	verify(old)
	add("tagged instances in the place: " .. #CollectionService:GetTagged(TAG))
	return table.concat(out, "\n")
end

local clash = old and not CollectionService:HasTag(old, TAG)
add(("%s: %d manifest rows; RoadsterKit folder %s"):format(game.Name, #manifest, if clash then "EXISTS UNTAGGED (not ours)" elseif old then "present (ours: will be replaced)" else "absent"))
if mode == "dry" then
	local total = 0
	for _, row in manifest do
		if row.file then
			total += #sourceOf(row)
		end
	end
	add(("would write %d bytes of source"):format(total))
	return table.concat(out, "\n")
end
assert(not clash, "refused: ServerScriptService.RoadsterKit exists and is not the kit's")
for _, row in manifest do
	if row.file then
		sourceOf(row) -- every file read before anything is written
	end
end

CHS:SetWaypoint("Before RoadsterKit install (ref-map-car)")
local keep = {}
if old then
	for k, v in old:GetAttributes() do
		keep[k] = v
	end
	old:Destroy()
end

local kit
for _, row in manifest do
	local names = string.split(row.path, "/")
	local inst = Instance.new(row.class)
	inst.Name = names[#names]
	if row.file then
		inst.Source = sourceOf(row)
	end
	if inst:IsA("BaseScript") then
		if row.runContext then
			inst.RunContext = Enum.RunContext[row.runContext]
		end
		inst.Enabled = row.enabled ~= false
	end
	if #names == 1 then
		kit = inst
	else
		local parent = find(kit, table.concat(names, "/", 1, #names - 1))
		assert(parent, "parent missing for " .. row.path)
		inst.Parent = parent
	end
end
for _, v in VARIANTS do
	local m = Instance.new("MaterialVariant")
	m.Name = v[1]
	m.BaseMaterial = v[2]
	local function id(n)
		return if n == 0 then "" else "rbxassetid://" .. n
	end
	m.ColorMap, m.NormalMap, m.MetalnessMap, m.RoughnessMap = id(v[3][1]), id(v[3][2]), id(v[3][3]), id(v[3][4])
	m.StudsPerTile = v[4]
	m.Parent = kit.Materials
end
for k, d in DEFAULTS do
	kit:SetAttribute(k, if typeof(keep[k]) == typeof(d) then keep[k] else d)
end
for _, k in OVERRIDES do
	if keep[k] ~= nil then
		kit:SetAttribute(k, keep[k])
	end
end
CollectionService:AddTag(kit, TAG)
kit.Parent = SSS
CHS:SetWaypoint("RoadsterKit installed (ref-map-car): the Roadster drop-in folder in ServerScriptService")

add(("built ServerScriptService.RoadsterKit: %d instances"):format(#kit:GetDescendants() + 1))
local ok = verify(kit)
add(ok and "INSTALLED" or "INSTALLED WITH PROBLEMS")
return table.concat(out, "\n")
