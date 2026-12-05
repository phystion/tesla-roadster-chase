-- map-update/tools/survey.lua: READ ONLY. Samples the terrain surface on a grid and posts it to the
-- receiver (tools/recv/<name>) for the layout drawing and planning.
--   _G.MU_Survey = { x0, x1, z0, z1, step, name }   (defaults below)
-- Row format: one line per z, comma separated heights (1 decimal); "w" suffix = water surface, "n" = nothing.
local HttpService = game:GetService("HttpService")
local o = _G.MU_Survey or {}
local X0, X1, Z0, Z1, STEP = o.x0 or -4200, o.x1 or 5200, o.z0 or -5200, o.z1 or 3700, o.step or 50
local name = o.name or "heights.csv"
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }
params.IgnoreWater = false
local rows = {}
table.insert(rows, string.format("#grid %d %d %d %d %d", X0, X1, Z0, Z1, STEP))
local n = 0
for z = Z0, Z1, STEP do
	local row = table.create((X1 - X0) / STEP + 1)
	for x = X0, X1, STEP do
		local r = workspace:Raycast(Vector3.new(x, 900, z), Vector3.new(0, -1100, 0), params)
		if r then
			row[#row + 1] = string.format("%.1f%s", r.Position.Y, if r.Material == Enum.Material.Water then "w" else "")
		else
			row[#row + 1] = "n"
		end
		n += 1
	end
	table.insert(rows, table.concat(row, ","))
	if #rows % 8 == 0 then
		task.wait()
	end
end
local body = table.concat(rows, "\n")
local ok, res = pcall(function()
	return HttpService:PostAsync("http://127.0.0.1:58763/" .. name, body, Enum.HttpContentType.TextPlain)
end)
return string.format("survey %s: %d samples, %d bytes, post %s %s", name, n, #body, tostring(ok), tostring(res))
