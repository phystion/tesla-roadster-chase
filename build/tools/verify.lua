local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local BASE = "http://127.0.0.1:58761/"
local manifest = HS:JSONDecode(HS:GetAsync(BASE .. "build/manifest.json", true))
local function adler32(s)
	local a, b = 1, 0
	for i = 1, #s do
		a = (a + string.byte(s, i)) % 65521
		b = (b + a) % 65521
	end
	return b * 65536 + a
end
local function find(path)
	local parts = string.split(path, ".")
	local cur = game:GetService(parts[1])
	for i = 2, #parts do
		cur = cur and cur:FindFirstChild(parts[i])
	end
	return cur
end
local ok, bad = 0, {}
local known = {}
for _, e in manifest do
	local s = find(e.path)
	if not s then
		table.insert(bad, "MISSING " .. e.path)
		continue
	end
	known[s] = true
	local got
	SES:UpdateSourceAsync(s, function(old)
		got = old
		return old
	end)
	if got and #got == e.len and adler32(got) == e.hash then
		ok += 1
	else
		table.insert(bad, "MISMATCH " .. e.path .. " len=" .. tostring(got and #got))
	end
end
-- stray scripts the manifest doesn't know about
for _, root in { game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("StarterPlayer").StarterPlayerScripts } do
	for _, d in root:GetDescendants() do
		if d:IsA("LuaSourceContainer") and not known[d] then
			table.insert(bad, "STRAY " .. d:GetFullName())
		end
	end
end
return ("%d/%d intact\n%s"):format(ok, #manifest, table.concat(bad, "\n"))
