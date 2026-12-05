-- f5_stunt_dump.lua (coordinator, 2026-11-24): every stunt bay, road stunt and jump-like activity of the new land as
-- data, READ ONLY (edit mode): each part's name, class, shape, CFrame (12 numbers), size, tags, attributes, collide.
-- POSTs JSON to the read-back receiver: stage_readback\F5_stunts.lua (+ _2 ...). The user's words: "the spin on halo
-- spur just doesnt work", "the jumps in the map make no sesne either".
local HttpService = game:GetService("HttpService")
local CS = game:GetService("CollectionService")
local n = 0
local function tick1()
	n += 1
	if n % 1500 == 0 then
		task.wait()
	end
end
local function r(v: number): number
	return math.floor(v * 100 + 0.5) / 100
end
local function partRow(p: BasePart): any
	local c = { p.CFrame:GetComponents() }
	for i = 1, 12 do
		c[i] = math.floor(c[i] * 1000 + 0.5) / 1000
	end
	local at = {}
	for k, v in p:GetAttributes() do
		at[k] = tostring(v)
	end
	local shape = p.ClassName
	if p:IsA("Part") then
		shape = p.Shape.Name
	end
	return { n = p.Name, k = shape, cf = c, s = { r(p.Size.X), r(p.Size.Y), r(p.Size.Z) }, t = CS:GetTags(p), a = at, cc = p.CanCollide, tr = r(p.Transparency), m = p.Material.Name }
end
local function unit(inst: Instance, label: string): any
	local u = { name = label, parts = {}, models = {} }
	local at = {}
	for k, v in inst:GetAttributes() do
		at[k] = tostring(v)
	end
	u.attrs = at
	u.tags = CS:GetTags(inst)
	for _, d in inst:GetDescendants() do
		tick1()
		if d:IsA("BasePart") then
			local row = partRow(d)
			if d.Parent ~= inst then
				row.p = d.Parent.Name
			end
			table.insert(u.parts, row)
		elseif d:IsA("Model") then
			local a2 = {}
			for k, v in d:GetAttributes() do
				a2[k] = tostring(v)
			end
			table.insert(u.models, { n = d.Name, tags = CS:GetTags(d), attrs = a2 })
		end
	end
	return u
end

task.spawn(function()
	local ok, err = pcall(function()
		local L = workspace.Map.MXLand
		local units = {}
		for _, fname in { "StuntBaysmain", "RoadStuntsmain", "RoadStuntssouth", "RoadStuntswest" } do
			local f = L:FindFirstChild(fname)
			if f then
				for _, c in f:GetChildren() do
					table.insert(units, unit(c, fname .. "/" .. c.Name))
				end
			end
		end
		-- other StuntBays* / RoadStunts* folders, if any
		for _, f in L:GetChildren() do
			if (string.sub(f.Name, 1, 9) == "StuntBays" or string.sub(f.Name, 1, 10) == "RoadStunts") and f.Name ~= "StuntBaysmain" and f.Name ~= "RoadStuntsmain" and f.Name ~= "RoadStuntssouth" and f.Name ~= "RoadStuntswest" then
				for _, c in f:GetChildren() do
					table.insert(units, unit(c, f.Name .. "/" .. c.Name))
				end
			end
		end
		-- the jump-like things to do (pads, darts, hops, road jump, gap) and the cannon
		local A = L:FindFirstChild("Activities")
		if A then
			for _, c in A:GetChildren() do
				table.insert(units, unit(c, "Activities/" .. c.Name))
			end
		end
		-- the originals the bays were copied from
		local SP = workspace.Map:FindFirstChild("StuntPark")
		if SP then
			for _, c in SP:GetChildren() do
				if c:IsA("Model") then
					table.insert(units, unit(c, "StuntPark/" .. c.Name))
				end
			end
		end
		local text = {}
		for _, u in units do
			table.insert(text, HttpService:JSONEncode(u))
			tick1()
		end
		-- one unit a line; a post per ~800 KB
		local buf, size, k = {}, 0, 0
		local function flush()
			if #buf > 0 then
				k += 1
				HttpService:PostAsync("http://127.0.0.1:58763/save/F5_stunts" .. (k > 1 and ("_" .. k) or ""), table.concat(buf, "\n"), Enum.HttpContentType.TextPlain, false)
				buf, size = {}, 0
			end
		end
		for _, line in text do
			if size + #line > 800000 then
				flush()
			end
			table.insert(buf, line)
			size += #line
		end
		flush()
		HttpService:PostAsync("http://127.0.0.1:58763/save/F5_done", #units .. " units, " .. k .. " files, gravity " .. tostring(workspace.Gravity), Enum.HttpContentType.TextPlain, false)
	end)
	if not ok then
		pcall(function()
			HttpService:PostAsync("http://127.0.0.1:58763/save/F5_done", "ERROR " .. tostring(err), Enum.HttpContentType.TextPlain, false)
		end)
	end
end)
return "started"
