--!nocheck
-- m4 probe (contract M4): what each layout exports that holds names (W.Map, W.Z*, W.Places ...): keys and a sample.
local L = require("./x_lib")
local process = require("@lune/process")
local REG = { process.args[1] }
local function keys(t)
	local out = {}
	for k, v in t do
		table.insert(out, tostring(k) .. ":" .. type(v) .. (if type(v) == "table" then "#" .. #v else ""))
	end
	table.sort(out)
	return table.concat(out, " ")
end
for _, r in REG do
	local w = L.load(r)
	print("== " .. r .. ": " .. keys(w))
	for k, v in w do
		if type(v) == "table" and (string.match(tostring(k), "^Z") or k == "Map") then
			print("  W." .. k .. ": " .. keys(v))
			for k2, v2 in v do
				if type(v2) == "table" and (k2 == "districts" or k2 == "landmarks" or k2 == "names" or k2 == "squares" or k2 == "name") then
					local s = {}
					for i, x in v2 do
						if type(x) == "table" then
							local f = {}
							for a, b in x do
								if type(b) ~= "table" and type(b) ~= "function" then
									table.insert(f, tostring(a) .. "=" .. tostring(b))
								end
							end
							table.sort(f)
							table.insert(s, "{" .. table.concat(f, ",") .. "}")
						else
							table.insert(s, tostring(i) .. "=" .. tostring(x))
						end
						if #s > 30 then
							break
						end
					end
					print("    ." .. k2 .. ": " .. table.concat(s, " "))
				end
			end
		end
	end
end
