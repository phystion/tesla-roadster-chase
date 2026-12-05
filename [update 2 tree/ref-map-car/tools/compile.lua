-- ref-map-car/tools/compile.lua (READ ONLY): every kit source on disk compiles (loadstring), before anything is installed.
local G = ...
G.check("compile", true)
local HttpService = game:GetService("HttpService")
local rows = HttpService:JSONDecode(G.fetch("manifest.json")).rows
local ok, bad = 0, {}
for _, row in rows do
	if row.file then
		local file = if row.file == "config/<key>.lua" then "config/" .. G.key .. ".lua" else row.file
		local src = G.fetch(file)
		local fn, err = loadstring(src, "=" .. row.path)
		if fn then
			ok += 1
		else
			bad[#bad + 1] = row.path .. ": " .. tostring(err)
		end
		if row.bytes and #src ~= row.bytes then
			bad[#bad + 1] = row.path .. ": " .. #src .. " bytes, manifest says " .. row.bytes
		end
	end
end
return ("compile: %d ok, %d problems\n%s"):format(ok, #bad, table.concat(bad, "\n"))
