-- tools/p1_readback.lua (contract P1, PEDS EVERYWHERE 2026-11-24): the sidewalk readback the people's data tool needs,
-- in the format of stage_readback/P1_sidewalks.lua (+ _2): one tab-separated row per walk part. Studio, EDIT mode, READ
-- ONLY (nothing is made or changed). Run it after a city is re-laid (Halo City once contract Z5's district is built),
-- save the returned text(s) as stage_readback/P1_sidewalks.lua and P1_sidewalks_2.lua (a second file only if it says
-- so), then, in tools/: `sh p1_loop.sh fresh` (for Halo: add its folder name(s) to p1_geom.CITY_OF_FOLDER as "Halo City"
-- and the row ("Halo City", 9) to p1_walks.CITY_IDS first).
--   return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/tools/p1_readback.lua", true))()
-- Rows: path under Workspace.Map (e.g. MXLand.DistrictE.Sidewalks), name, class, centre x y z, size x y z, r00 r02 r20 r22
-- of its rotation, the up vector's Y. Parts: every BasePart under Workspace.Map.MXLand named Sidewalk, Walkway, Kerb or
-- MarketWalk*, and the kerb palms' trunks / foliage (KerbPalms).
local map = workspace:FindFirstChild("Map")
assert(map and map:FindFirstChild("MXLand"), "no Workspace.Map.MXLand")
local root = map.MXLand
local rows = { "path\tname\tclass\tx\ty\tz\tsx\tsy\tsz\tr00\tr02\tr20\tr22\tupY" }
local n = 0
for _, d in root:GetDescendants() do
	if d:IsA("BasePart") then
		local name = d.Name
		local want = name == "Sidewalk" or name == "Walkway" or name == "Kerb" or string.sub(name, 1, 10) == "MarketWalk"
			or (d.Parent and d.Parent.Parent and d.Parent.Parent.Name == "KerbPalms")
		if want then
			local path = {}
			local p = d.Parent
			while p and p ~= map do
				table.insert(path, 1, p.Name)
				p = p.Parent
			end
			local cf, s = d.CFrame, d.Size
			local _, _, _, r00, _, r02, _, r11, _, r20, _, r22 = cf:GetComponents()
			table.insert(rows, string.format("%s\t%s\t%s\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%.4f\t%.4f\t%.4f\t%.4f\t%.4f",
				table.concat(path, "."), name, d.ClassName, cf.X, cf.Y, cf.Z, s.X, s.Y, s.Z, r00, r02, r20, r22, r11))
			n += 1
		end
	end
end
-- (two files of at most ~7,000 rows each, as the first readback was split)
local half = 7000
if #rows - 1 <= half then
	return { count = n, files = 1, text = table.concat(rows, "\n") .. "\n" }
end
local a = table.concat(rows, "\n", 1, half + 1) .. "\n"
local b = rows[1] .. "\n" .. table.concat(rows, "\n", half + 2, #rows) .. "\n"
return { count = n, files = 2, text = a, text2 = b }
