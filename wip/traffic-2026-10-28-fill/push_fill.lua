-- wip/traffic-2026-10-28-fill/push_fill.lua (fill session, 2026-10-28): build/tools/push_paths.lua
-- for ChaseConfig + Traffic, writing a script only if Studio's copy still equals the one this work
-- started from (wip/traffic-2026-10-28-fill/pre/) and the new source compiles. Own undo steps.
local WANT = {
	{ "ReplicatedStorage.Shared.ChaseConfig", "wip/traffic-2026-10-28-fill/pre/ChaseConfig.lua" },
	{ "ReplicatedStorage.Shared.Traffic", "wip/traffic-2026-10-28-fill/pre/Traffic.lua" },
}
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/"
CHS:SetWaypoint("Before push")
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
local byPath = {}
for _, e in manifest do
	byPath[e.path] = e
end
local out = {}
for _, w in WANT do
	local e = byPath[w[1]]
	local s = find(w[1])
	if not e or not s or s.ClassName ~= e.class then
		table.insert(out, "SKIP (unknown / missing / class) " .. w[1])
		continue
	end
	local src = string.gsub(HS:GetAsync(BASE .. e.file, true), "\r", "")
	if #src ~= e.len or adler32(src) ~= e.hash then
		table.insert(out, "SKIP (bad transfer) " .. w[1])
		continue
	end
	local fn, err = loadstring(src, "=" .. w[1])
	if not fn then
		table.insert(out, "SKIP (compile) " .. tostring(err))
		continue
	end
	local pre = string.gsub(HS:GetAsync(BASE .. w[2], true), "\r", "")
	local cur = SES:GetEditorSource(s)
	if cur ~= pre then
		table.insert(out, ("SKIP (Studio's copy changed since: %d b, adler %d; pre %d b) %s"):format(#cur, adler32(cur), #pre, w[1]))
		continue
	end
	SES:UpdateSourceAsync(s, function()
		return src
	end)
	table.insert(out, ("wrote %s (%d -> %d b, adler32 %d ok, compiles)"):format(w[1], #pre, #src, e.hash))
end
CHS:SetWaypoint("Claude push: highway gap fill")
return table.concat(out, "\n")
