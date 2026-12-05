-- push_files.lua: compare-and-swap push of script files into the open Studio place (edit mode).
-- Files come from http://127.0.0.1:58761/ (the project root). For every row the Studio script must equal `pre` (a path
-- under the project root; nil = the script must not exist yet and is made) before anything is written; after, each is
-- read back against `file`. CR is stripped on both sides. Two undo waypoints. Nothing is written if any check fails.
--   local run = loadstring(source)()
--   return run({ name = "what this push is", rows = { { path = "ReplicatedStorage.Shared.X", file = "src/Shared/X.lua", pre = "backups/.../X.lua" } }, dry = false })
local HttpService = game:GetService("HttpService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/"

local function get(path)
	return (HttpService:GetAsync(BASE .. path:gsub(" ", "%%20") .. "?t=" .. tostring(os.clock()), true):gsub("\r", ""))
end

local function sum(s)
	local a = 1
	for i = 1, #s do
		a = (a + string.byte(s, i)) % 65521
	end
	return a
end

local function resolve(path)
	local parts = string.split(path, ".")
	local node = game:GetService(parts[1])
	for i = 2, #parts - 1 do
		node = node:FindFirstChild(parts[i])
		if not node then
			return nil, nil, parts[#parts]
		end
	end
	return node, node:FindFirstChild(parts[#parts]), parts[#parts]
end

return function(opts)
	local out = {}
	local plan = {}
	for _, row in opts.rows do
		local parent, inst, name = resolve(row.path)
		if not parent then
			return "REFUSED: no parent for " .. row.path
		end
		local disk = get(row.file)
		local fn, err = loadstring(disk, name)
		if not fn then
			return "REFUSED: " .. row.file .. " doesn't compile: " .. tostring(err)
		end
		if row.pre then
			if not inst then
				return "REFUSED: " .. row.path .. " isn't in Studio"
			end
			local studio = (ScriptEditorService:GetEditorSource(inst):gsub("\r", ""))
			local pre = get(row.pre)
			if studio ~= pre and studio ~= disk then
				return ("REFUSED: %s in Studio (%d bytes, sum %d) is neither pre (%d, %d) nor disk (%d, %d)"):format(row.path, #studio, sum(studio), #pre, sum(pre), #disk, sum(disk))
			end
			table.insert(plan, { row = row, inst = inst, disk = disk, same = studio == disk })
		else
			if inst then
				local studio = (ScriptEditorService:GetEditorSource(inst):gsub("\r", ""))
				if studio ~= disk then
					return "REFUSED: " .. row.path .. " is already in Studio with other text"
				end
				table.insert(plan, { row = row, inst = inst, disk = disk, same = true })
			else
				table.insert(plan, { row = row, parent = parent, name = name, class = row.class or "ModuleScript", disk = disk })
			end
		end
	end
	if opts.dry then
		for _, p in plan do
			table.insert(out, ("%s: %s (%d bytes, sum %d)"):format(p.row.path, if p.same then "already = disk" elseif p.inst then "would change" else "would be made", #p.disk, sum(p.disk)))
		end
		return "DRY RUN\n" .. table.concat(out, "\n")
	end
	ChangeHistoryService:SetWaypoint("Before " .. opts.name)
	for _, p in plan do
		if not p.same then
			local inst = p.inst
			if not inst then
				inst = Instance.new(p.class)
				inst.Name = p.name
				inst.Parent = p.parent
				p.inst = inst
				p.made = true
			end
			ScriptEditorService:UpdateSourceAsync(inst, function()
				return p.disk
			end)
		end
	end
	ChangeHistoryService:SetWaypoint(opts.name)
	local bad = 0
	for _, p in plan do
		local back = (ScriptEditorService:GetEditorSource(p.inst):gsub("\r", ""))
		local ok = back == p.disk
		if not ok then
			bad += 1
		end
		table.insert(out, ("%s %s: %s, %d bytes, sum %d"):format(if ok then "ok" else "MISMATCH", p.row.path, if p.same then "was = disk" elseif p.made then "made" else "changed", #back, sum(back)))
	end
	return (if bad == 0 then "PUSHED " else "PUSHED WITH " .. bad .. " MISMATCHES ") .. #plan .. " scripts\n" .. table.concat(out, "\n")
end
