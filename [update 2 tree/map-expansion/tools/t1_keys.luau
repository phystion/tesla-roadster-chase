--!nocheck
-- Contract T1 (tunnels, plan only), offline, read only: what each standing layout carries (top-level keys of W and of its
-- district / structure tables), so t1_dump.luau knows what to export.
--   lune run tools/t1_keys.luau
local L = require("./x_lib")
local REG = { "south", "main", "west", "east", "sky", "rural" }
local function keysOf(t)
	local ks = {}
	for k, v in t do
		table.insert(ks, tostring(k) .. ":" .. typeof(v) .. (if type(v) == "table" then "#" .. tostring(#v) else ""))
	end
	table.sort(ks)
	return table.concat(ks, "  ")
end
for _, r in REG do
	local ok, w = pcall(L.load, r)
	if not ok then
		print("FAILED " .. r .. ": " .. tostring(w))
		continue
	end
	print("== " .. r .. " ==")
	print(keysOf(w))
	for _, k in { "Z1", "Z1b", "Z2", "Z2b", "Z3b", "Z4b", "Tunnels", "Spots", "Map" } do
		if type(w[k]) == "table" then
			print("  W." .. k .. ": " .. keysOf(w[k]))
		end
	end
	if w.Chains and w.Chains[1] then
		print("  chain[1]: " .. keysOf(w.Chains[1]))
	end
end
