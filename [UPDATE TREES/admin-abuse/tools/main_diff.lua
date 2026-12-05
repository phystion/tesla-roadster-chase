-- Which of this copy's game scripts are behind the main game's (Roadster Escape\src, = the main Studio): each script in build\manifest.json read
-- from this Studio and compared with the main file, as it is and with Admin Abuse's hooks (tools\hooks.lua) put on it. Edit mode, reads only. Run with:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/main_diff.lua", true))()()
-- -> { same = n, hooked = n, behind = { path, ... }, missing = { ... } }   (behind: neither the main file nor the main file + hooks)
-- opts.texts = true also returns, for each behind script, { now = this Studio's, main = the main file + hooks } (big).
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local ROOT = "http://127.0.0.1:58761/"

local function get(rel: string): string
	return (string.gsub(HS:GetAsync(ROOT .. rel, true), "\r", ""))
end

local function hooksTable(): { any }
	local src = get("%5BUPDATE%20TREES/admin-abuse/tools/hooks.lua")
	local a = string.find(src, "\n-- only: optional", 1, true) or string.find(src, "\nreturn function(only)", 1, true)
	assert(a, "hooks.lua: no runner found")
	local data = string.sub(src, 1, a) .. "\nreturn HOOKS\n"
	return loadstring(data, "=hooks")()
end

local function applyHooks(text: string, list: { any }): (string, { string })
	local notes = {}
	for _, h in list do
		if string.find(text, h.mark, 1, true) then
			continue
		end
		local a, b = string.find(text, h.find, 1, true)
		if not a then
			table.insert(notes, "hook doesn't fit: " .. string.sub(h.find, 1, 40))
		else
			text = string.sub(text, 1, a - 1) .. h.put .. string.sub(text, b + 1)
		end
	end
	return text, notes
end

return function(opts)
	opts = opts or {}
	local manifest = HS:JSONDecode(get("build/manifest.json"))
	local hooks = hooksTable()
	local byScript = {}
	for _, h in hooks do
		local key = table.concat(h.path, "/")
		byScript[key] = byScript[key] or {}
		table.insert(byScript[key], h)
	end
	local out = { same = 0, hooked = 0, behind = {}, missing = {}, notes = {}, texts = {} }
	for _, e in manifest do
		local parts = string.split(e.path, ".")
		local key = table.concat(parts, "/")
		local cur = game:GetService(parts[1])
		for i = 2, #parts do
			cur = cur and cur:FindFirstChild(parts[i])
		end
		if not cur or not cur:IsA("LuaSourceContainer") then
			table.insert(out.missing, e.path)
			continue
		end
		local now = (string.gsub(SES:GetEditorSource(cur), "\r", ""))
		local okFile, main = pcall(get, e.file)
		if not okFile then
			table.insert(out.missing, e.path .. " (no file " .. e.file .. ")")
			continue
		end
		if now == main then
			out.same += 1
		else
			local list = byScript[key]
			local hookedMain, notes = main, {}
			if list then
				hookedMain, notes = applyHooks(main, list)
			end
			if list and now == hookedMain then
				out.hooked += 1
			else
				table.insert(out.behind, e.path .. string.format(" (%d vs %d chars)", #now, #hookedMain))
				for _, n in notes do
					table.insert(out.notes, e.path .. ": " .. n)
				end
				if opts.texts then
					out.texts[e.path] = { now = now, main = hookedMain }
				end
			end
		end
	end
	return out
end
