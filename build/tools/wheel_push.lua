-- build/tools/wheel_push.lua: compare-and-swap push of the wheel work's scripts.
-- Writes a script only where Studio's copy still matches the copy this work started from, read from
-- backups/<BACK>/ (or the previous push's text, kept in _G.__wheelPushed for this Studio run).
-- Usage (execute_luau): return loadstring(HS:GetAsync(".../build/tools/wheel_push.lua", true))()("2026-11-03-wheels/pre", { paths... })
return function(back, wanted)
	local HS = game:GetService("HttpService")
	local SES = game:GetService("ScriptEditorService")
	local CHS = game:GetService("ChangeHistoryService")
	local BASE = "http://127.0.0.1:58761/"
	local function get(url)
		return (string.gsub(HS:GetAsync(BASE .. url, true), "\r", ""))
	end
	local function norm(s)
		return (string.gsub(s, "\r", ""))
	end
	local function resolve(path)
		local parts = string.split(path, ".")
		local cur = game:GetService(parts[1])
		for i = 2, #parts do
			cur = cur and cur:FindFirstChild(parts[i])
		end
		return cur
	end
	_G.__wheelPushed = _G.__wheelPushed or {}
	local out = {}
	local jobs = {}
	for _, w in wanted do
		local s = resolve(w.path)
		if not s then
			table.insert(out, "MISSING in Studio: " .. w.path)
			continue
		end
		local now = norm(s.Source)
		local base = get("backups/" .. back .. "/" .. w.base)
		if now ~= base and now ~= _G.__wheelPushed[w.path] then
			table.insert(out, "SKIP, Studio's copy changed: " .. w.path .. " (" .. #now .. " vs " .. #base .. ")")
			continue
		end
		local new = get(w.file)
		local fn, err = loadstring(new, "=" .. w.path)
		if not fn then
			table.insert(out, "SKIP, does not compile: " .. tostring(err))
			continue
		end
		table.insert(jobs, { s = s, new = new, path = w.path })
	end
	if #out > 0 then
		return "NOTHING WRITTEN\n" .. table.concat(out, "\n")
	end
	CHS:SetWaypoint("Before wheel push")
	for _, j in jobs do
		SES:UpdateSourceAsync(j.s, function()
			return j.new
		end)
		_G.__wheelPushed[j.path] = j.new
		table.insert(out, "wrote " .. j.path .. " (" .. #j.new .. ")")
	end
	CHS:SetWaypoint("Wheel push")
	return table.concat(out, "\n")
end
