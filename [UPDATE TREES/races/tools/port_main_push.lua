-- RACES PORT into the MAIN place "Tesla Roadster Chase" (PlaceId 122379697375766), edit mode. The user, 2026-11-06 ~16:00Z
-- (races session): "port changes to live game Tesla Roadster Chase". Compare-and-swap, so nobody's work is overwritten:
--   * the paths are DataModel dot paths from main's build/manifest.json (written by build\tools\pack.py from main's src\);
--     the new source is the manifest entry's file (its len + adler32 checked after the transfer);
--   * the EXPECTED old source of a path = backups/2026-11-06-races-port/pre/<entry file> (main's src as it was when this
--     port took build\PORT_LOCK.txt); a script is written only if Studio holds exactly that, or already the new source;
--   * a path with no backup file is a NEW script: written only if Studio has no script there yet (or the new source);
--   * anything else = STOPPED, nothing written (it names the script).
-- Missing parent containers are made as Folders (pass a ModuleScript before its children: Race.TrackKit, then its kids).
-- Undo waypoints before and after; every written script read back.
-- Run (execute_luau on the main Studio):
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/port_main_push.lua", true))()({
--       paths = { "ReplicatedStorage.Shared.NetDefs", ... }, dry = true })
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/"
-- opts.pre (a later single change, 2026-11-06): another backup folder for the expected old sources; opts.label: the
-- waypoint name ("Before <label>" / "<label>"). Defaults: the port's own.
local PRE_DEFAULT = "backups/2026-11-06-races-port/pre"
local MAIN_PLACE = 122379697375766

local function get(url: string): string?
	local ok, body = pcall(function()
		return HS:GetAsync(url, true)
	end)
	if not ok then
		return nil
	end
	return (string.gsub(body, "\r", ""))
end

local function adler32(s: string): number
	local a, b = 1, 0
	for i = 1, #s do
		a = (a + string.byte(s, i)) % 65521
		b = (b + a) % 65521
	end
	return b * 65536 + a
end

local function enc(path: string): string
	return (string.gsub(string.gsub(path, " ", "%%20"), "%[", "%%5B"))
end

local function at(path: string): Instance?
	local parts = string.split(path, ".")
	local ok, cur = pcall(function()
		return game:GetService(parts[1])
	end)
	if not ok then
		return nil
	end
	for i = 2, #parts do
		cur = cur and cur:FindFirstChild(parts[i])
	end
	return cur
end

local function ensureParent(path: string): Instance
	local parts = string.split(path, ".")
	local cur: Instance = game:GetService(parts[1])
	for i = 2, #parts - 1 do
		local n = cur:FindFirstChild(parts[i])
		if not n then
			n = Instance.new("Folder")
			n.Name = parts[i]
			n.Parent = cur
		end
		cur = n
	end
	return cur
end

local function sourceOf(s: Instance?): string?
	if s and s:IsA("LuaSourceContainer") then
		return (string.gsub((s :: any).Source, "\r", ""))
	end
	return nil
end

return function(opts: any?)
	opts = opts or {}
	local PRE = BASE .. (opts.pre or PRE_DEFAULT) .. "/"
	local label = opts.label or "Races port push"
	if game.PlaceId ~= MAIN_PLACE then
		return "REFUSED: this Studio is '" .. game.Name .. "' (PlaceId " .. game.PlaceId .. "), not the main place"
	end
	local manifest = HS:JSONDecode(HS:GetAsync(BASE .. "build/manifest.json", true))
	local byPath = {}
	for _, e in manifest do
		byPath[e.path] = e
	end
	local plan, out = {}, {}
	for _, path in opts.paths or {} do
		local e = byPath[path]
		if not e then
			return "STOPPED, nothing written: " .. path .. " is not in build/manifest.json (run pack.py)"
		end
		local new = get(BASE .. enc(e.file))
		if not new or #new ~= e.len or adler32(new) ~= e.hash then
			return "STOPPED, nothing written: bad transfer of " .. e.file
		end
		local fn, err = loadstring(new, "=" .. path)
		if not fn then
			return "STOPPED, nothing written: " .. path .. " does not compile: " .. tostring(err)
		end
		local expect = get(PRE .. enc(e.file))
		local s = at(path)
		local cur = sourceOf(s)
		local ok
		if s == nil then
			ok = expect == nil
		elseif not s:IsA("LuaSourceContainer") or s.ClassName ~= e.class then
			ok = false
		else
			ok = cur == new or (expect ~= nil and cur == expect)
		end
		if not ok then
			return "STOPPED, nothing written: " .. path .. (if s == nil then " is missing from Studio but has a backup (an original)" elseif expect == nil then " already exists in Studio with other code" else " holds something else than main's src at lock time")
		end
		table.insert(plan, { path = path, e = e, s = s, src = new, same = cur == new })
	end
	if #plan == 0 then
		return "nothing to push"
	end
	if opts.dry then
		for _, p in plan do
			table.insert(out, p.path .. (if p.same then " already new" elseif p.s then " would change" else " would be created"))
		end
		return "DRY\n" .. table.concat(out, "\n")
	end
	CHS:SetWaypoint(if opts.label then "Before " .. label else "Before races port push")
	for _, p in plan do
		if not p.same then
			local s = p.s
			if not s then
				local parent = ensureParent(p.path)
				local parts = string.split(p.path, ".")
				local m = Instance.new(p.e.class)
				m.Name = parts[#parts]
				m.Parent = parent
				s = m
			end
			SES:UpdateSourceAsync(s :: any, function()
				return p.src
			end)
		end
	end
	CHS:SetWaypoint(label)
	local bad = 0
	for _, p in plan do
		local back = sourceOf(at(p.path))
		if back ~= p.src then
			bad += 1
		end
		table.insert(out, p.path .. " " .. #p.src .. (if back == p.src then (if p.same then " same" else " ok") else " READBACK DIFFERS"))
	end
	return ("%d pushed, %d read back wrong\n"):format(#plan, bad) .. table.concat(out, "\n")
end
