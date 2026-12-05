-- verify_all.lua: every script in build/manifest.json against the open Studio place (edit mode, read-only).
-- Files from http://127.0.0.1:58761/ (the project root). For a script that differs, says which of the given backup
-- roots holds exactly Studio's text (so a push can prove nobody else changed it since).
--   local run = loadstring(source)(); return run({ roots = { "backups/x/pre/" } })
-- Returns { text = report, differ = { { path, file, pre } }, missing = { { path, file, class } }, unknown = n }
local HttpService = game:GetService("HttpService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local BASE = "http://127.0.0.1:58761/"

local function get(path)
	local ok, res = pcall(function()
		return HttpService:GetAsync(BASE .. path:gsub(" ", "%%20"):gsub("%[", "%%5B"):gsub("%]", "%%5D") .. "?t=" .. tostring(os.clock()), true)
	end)
	if not ok then
		return nil
	end
	return (res:gsub("\r", ""))
end

local function resolve(path)
	local parts = string.split(path, ".")
	local node = game:GetService(parts[1])
	for i = 2, #parts do
		node = node and node:FindFirstChild(parts[i])
	end
	return node
end

return function(opts)
	local manifest = HttpService:JSONDecode(get("build/manifest.json"))
	local out = {}
	local same, differ, missing, unknown = 0, {}, {}, 0
	for _, row in manifest do
		local disk = get(row.file)
		local inst = resolve(row.path)
		if not disk then
			table.insert(out, "NO FILE " .. row.file)
		elseif not inst then
			table.insert(missing, { path = row.path, file = row.file, class = row.class })
		else
			local studio = (ScriptEditorService:GetEditorSource(inst):gsub("\r", ""))
			if studio == disk then
				same += 1
			else
				local pre = nil
				local base = row.file:match("[^/]+$")
				local rel = row.file:gsub("^src/", "")
				for _, root in opts.roots or {} do
					for _, cand in { root .. row.file, root .. rel, root .. base } do
						local t = get(cand)
						if t and t == studio then
							pre = cand
							break
						end
					end
					if pre then
						break
					end
				end
				if not pre then
					unknown += 1
				end
				table.insert(differ, { path = row.path, file = row.file, pre = pre, studio = #studio, disk = #disk })
			end
		end
	end
	table.insert(out, ("%d scripts: %d same, %d differ (%d with no matching backup), %d not in Studio"):format(#manifest, same, #differ, unknown, #missing))
	for _, d in differ do
		table.insert(out, ("DIFF %s  studio %d -> disk %d  pre: %s"):format(d.path, d.studio, d.disk, d.pre or "NONE"))
	end
	for _, m in missing do
		table.insert(out, "NEW  " .. m.path)
	end
	return { text = table.concat(out, "\n"), differ = differ, missing = missing, unknown = unknown }
end
