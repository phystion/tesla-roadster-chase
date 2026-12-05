local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/"
local manifest = HS:JSONDecode(HS:GetAsync(BASE .. "build/manifest.json", true))
local bad, n = {}, 0
for _, e in manifest do
	local src = string.gsub(HS:GetAsync(BASE .. e.file, true), "\r", "")
	local fn, err = loadstring(src, "=" .. e.path)
	n += 1
	if not fn then
		table.insert(bad, err)
	end
end
return ("%d scripts, %d failed\n%s"):format(n, #bad, table.concat(bad, "\n"))
