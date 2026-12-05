-- heist verify (read-only): (1) every file in heist/manifest.json is in THIS Studio with the same source,
-- (2) every script in the place compiles, (3) the heist hooks' markers are present.
-- Run tools/manifest.py first, then, through execute_luau on the heist instance:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/verify.lua", true))()()
-- Changes nothing (no waypoints needed).
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/"

local function find(path: string): Instance?
	local cur: Instance? = game
	for _, n in string.split(path, ".") do
		cur = cur and cur:FindFirstChild(n)
	end
	return cur
end

return function(): string
	assert(game.Name == "heist.rbxl" and game.PlaceId == 0, "heist verify refused: this Studio is '" .. game.Name .. "'")
	local out = {}
	-- (1) manifest vs Studio
	local manifest = HS:JSONDecode(HS:GetAsync(BASE .. "manifest.json", true))
	local same, missing, diff = 0, {}, {}
	for _, e in manifest do
		local s = find(e.path)
		if not s or not s:IsA("LuaSourceContainer") then
			table.insert(missing, e.path)
		else
			local disk = string.gsub(HS:GetAsync(BASE .. "src/" .. e.file, true), "\r", "")
			if SES:GetEditorSource(s :: any) == disk then
				same += 1
			else
				table.insert(diff, e.path)
			end
		end
	end
	table.insert(out, string.format("heist files: %d / %d match", same, #manifest))
	for _, p in missing do
		table.insert(out, "  MISSING " .. p)
	end
	for _, p in diff do
		table.insert(out, "  DIFFERS " .. p)
	end
	-- (2) compile every script in the place (game scripts only: skip CoreGui / plugins)
	local n, bad = 0, {}
	for _, root in { game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("ReplicatedFirst"),
		game:GetService("StarterPlayer"), game:GetService("StarterGui"), game:GetService("ServerStorage"), workspace } do
		for _, d in root:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				n += 1
				local fn, err = loadstring(SES:GetEditorSource(d :: any), "=" .. d:GetFullName())
				if not fn then
					table.insert(bad, tostring(err))
				end
			end
		end
	end
	table.insert(out, string.format("compile: %d scripts, %d failed", n, #bad))
	for _, b in bad do
		table.insert(out, "  " .. b)
	end
	-- (3) hook markers (each hooks_<agent>.lua that exists)
	for _, who in { "mission", "talk", "map", "world" } do
		local ok, body = pcall(function()
			return HS:GetAsync(BASE .. "tools/hooks_" .. who .. ".lua", true)
		end)
		if ok and body and #body > 0 then
			local okL, hooks = pcall(function()
				return (loadstring(body) :: any)()
			end)
			if okL and type(hooks) == "table" then
				local inn, total = 0, 0
				for _, h in hooks do
					total += 1
					local s = find(h.path)
					if s and h.marker and string.find(SES:GetEditorSource(s :: any), h.marker, 1, true) then
						inn += 1
					else
						table.insert(out, string.format("  hook NOT IN (%s): %s %s", who, h.path, tostring(h.marker)))
					end
				end
				table.insert(out, string.format("hooks_%s: %d / %d in", who, inn, total))
			end
		end
	end
	return table.concat(out, "\n")
end
