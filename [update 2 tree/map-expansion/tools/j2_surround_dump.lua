-- j2_surround_dump.lua (coordinator, 2026-11-24): what stands round Halo City's two leftover jump pieces (GardenDeck,
-- LabsLaunch), READ ONLY (edit mode). Per piece: its own parts in full; every other BasePart whose box reaches into a
-- square of +-R round it and the heights -40 .. +160 (name, full path, class / shape, CFrame 12 numbers, size, collide,
-- transparency, tags); the ground on a grid (step G: the terrain's height by a terrain-only ray, and the highest solid
-- visible thing by an all-things ray with its name). POSTs JSON chunks to the receiver: stage_readback\J2_<piece>_<i>.lua.
local HttpService = game:GetService("HttpService")
local CS = game:GetService("CollectionService")
local R, G = 420, 10
local map = workspace:FindFirstChild("Map")
local function r2(v: number): number
	return math.floor(v * 100 + 0.5) / 100
end
local function row(p: BasePart): any
	local c = { p.CFrame:GetComponents() }
	for i = 1, 12 do
		c[i] = math.floor(c[i] * 1000 + 0.5) / 1000
	end
	local shape = p.ClassName
	if p:IsA("Part") then
		shape = p.Shape.Name
	end
	local at = {}
	for k, v in p:GetAttributes() do
		if k ~= "RideFaces" then
			at[k] = string.sub(tostring(v), 1, 80)
		end
	end
	return { n = p.Name, path = p:GetFullName(), k = shape, cf = c, s = { r2(p.Size.X), r2(p.Size.Y), r2(p.Size.Z) }, cc = p.CanCollide, tr = r2(p.Transparency), t = CS:GetTags(p), a = at, m = p.Material.Name }
end
local function post(name: string, text: string)
	HttpService:PostAsync("http://127.0.0.1:58763/save/" .. name, text, Enum.HttpContentType.TextPlain, false)
end
local state = { done = false, log = {} }
_G.J2_DUMP = state
task.spawn(function()
	local ok, err = pcall(function()
		local terrainOnly = RaycastParams.new()
		terrainOnly.FilterType = Enum.RaycastFilterType.Include
		terrainOnly.FilterDescendantsInstances = { workspace.Terrain }
		for _, name in { "GardenDeck", "LabsLaunch" } do
			local m = map.City2Buildings.Landmarks:FindFirstChild(name)
			assert(m, name .. " is not in Map.City2Buildings.Landmarks")
			local c = m:GetPivot().Position
			local own = {}
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(own, row(d))
				end
			end
			local op = OverlapParams.new()
			op.FilterType = Enum.RaycastFilterType.Exclude
			op.FilterDescendantsInstances = { m }
			local near = workspace:GetPartBoundsInBox(CFrame.new(c.X, 60, c.Z), Vector3.new(2 * R, 200, 2 * R), op)
			local rows = {}
			for i, p in near do
				if not p:IsA("Terrain") and (p.CanCollide or p.Transparency < 1) then
					table.insert(rows, row(p))
				end
				if i % 2000 == 0 then
					task.wait()
				end
			end
			local grid = {}
			local allP = RaycastParams.new()
			allP.FilterType = Enum.RaycastFilterType.Exclude
			allP.FilterDescendantsInstances = { m }
			local k = 0
			for x = c.X - R, c.X + R, G do
				for z = c.Z - R, c.Z + R, G do
					local t = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -600, 0), terrainOnly)
					local a = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -600, 0), allP)
					table.insert(grid, { r2(x), r2(z), t and r2(t.Position.Y) or -999, a and r2(a.Position.Y) or -999, a and a.Instance.Name or "", t and t.Material.Name or "" })
					k += 1
					if k % 1500 == 0 then
						task.wait()
					end
				end
			end
			post("J2_" .. name .. "_head", HttpService:JSONEncode({ piece = name, pivot = { r2(c.X), r2(c.Y), r2(c.Z) }, R = R, G = G, own = own, grid_note = "rows: x, z, terrain y, highest thing y, its name, terrain material", parts = #rows, grid = #grid }))
			local CH = 1500
			local i, nfile = 1, 0
			while i <= #rows do
				local chunk = table.move(rows, i, math.min(#rows, i + CH - 1), 1, {})
				nfile += 1
				post("J2_" .. name .. "_parts_" .. nfile, HttpService:JSONEncode(chunk))
				i += CH
				task.wait()
			end
			local GC = 4000
			local j, gfile = 1, 0
			while j <= #grid do
				local chunk = table.move(grid, j, math.min(#grid, j + GC - 1), 1, {})
				gfile += 1
				post("J2_" .. name .. "_grid_" .. gfile, HttpService:JSONEncode(chunk))
				j += GC
				task.wait()
			end
			table.insert(state.log, ("%s: own %d parts, %d parts round it in %d files, %d grid points in %d files"):format(name, #own, #rows, nfile, #grid, gfile))
		end
	end)
	if not ok then
		table.insert(state.log, "ERROR " .. tostring(err))
	end
	state.done = true
end)
return "J2 dump started; poll _G.J2_DUMP"
