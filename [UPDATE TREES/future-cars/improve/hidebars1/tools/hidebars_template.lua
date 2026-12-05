-- hidebars1 (HIDEBARS 2026-11-24; user, shown the Solo's first person with its canopy frame bars across the road view: "Yes, hide bars"):
-- the REAL Lambro Solo template (ReplicatedStorage.RoadsterAssets.Bodies.Solo) gets its one-seat Interior split in two, in the LOCAL COPY
-- cars2 only. NOTHING IS UPLOADED here: the coordinator split Solo2/Interior triangle for triangle and uploaded both halves
-- (upload\records.json "Solo3/Interior" = 130725656595255, "Solo3/Frame" = 112287483740085). A copy of cabins2\tools\cabins2_template.lua:
--   swapped  Interior     -> Solo3/Interior (the cockpit without the frame), every look property / attribute / tag / name of the old part
--   added    CanopyFrame  Solo3/Frame (the canopy frame alone), every look property of the old Interior (SmoothPlastic, white = the mesh's
--                         own vertex colour, shadow, collision / query / touch flags, fidelities; no KitRole: the old part had none), its
--                         own name, attribute HideInside = true (KitCar hides it in first person as it hides the glass)
-- Each new part by AssetService:CreateMeshPartAsync, its MeshSize checked against the record's / the OBJ header's `size` (0.02; "apply"
-- refuses if any is off), Size = MeshSize, placed at the record's `center` in the root's frame, welded to ChassisRoot (a child "Weld",
-- Part0 = root, C0 = the part in the root's frame). 0 scripts: only Model / Part / MeshPart / Weld in the result.
-- _G.HB1_TPL = { mode = "dry" | "apply" | "undo" }
--   dry    builds the new parts, checks them, changes nothing
--   apply  first a clone of the template as it stands to ServerStorage.CarTemplateBackups.Solo_before_frame_split_2026_11_24 (refused if
--          that name exists), then swaps / adds, with undo waypoints before and after
--   undo   puts a clone of that backup back as Bodies.Solo (the backup stays)
-- Runs in a thread: poll _G.HB1_TPL_RESULT (nil = running, else the report text).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local HS = game:GetService("HttpService")
local AS = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CH = game:GetService("ChangeHistoryService")
local RunS = game:GetService("RunService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/"
local CAR, BACKUP = "Solo", "Solo_before_frame_split_2026_11_24"
local LOOK = { "Material", "MaterialVariant", "Color", "Transparency", "Reflectance", "DoubleSided", "CastShadow", "Anchored", "Massless",
	"CanCollide", "CanTouch", "CanQuery", "Locked", "TextureID", "CollisionGroup", "EnableFluidForces", "AudioCanCollide" }
local WHITELIST = { Model = true, Part = true, MeshPart = true, Weld = true }
local cfg = _G.HB1_TPL
assert(type(cfg) == "table" and (cfg.mode == "dry" or cfg.mode == "apply" or cfg.mode == "undo"), "set _G.HB1_TPL = { mode = dry | apply | undo }")
assert(not RunS:IsRunning(), "a play test is running: no writes")
local function maxAbs(v)
	return math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
end

_G.HB1_TPL_RESULT = nil
task.spawn(function()
	local lines, problems = {}, {}
	local ok, err = pcall(function()
		local bodies = RS.RoadsterAssets.Bodies
		local backups = SS:FindFirstChild("CarTemplateBackups")
		if cfg.mode == "undo" then
			local b = backups and backups:FindFirstChild(BACKUP)
			assert(b, "no CarTemplateBackups." .. BACKUP)
			CH:SetWaypoint("Before undo hidebars1 template")
			local cur = bodies:FindFirstChild(CAR)
			if cur then cur:Destroy() end
			local c = b:Clone()
			c.Name = CAR
			c:SetAttribute("BackupOf", nil)
			c.Parent = bodies
			CH:SetWaypoint("Undo hidebars1 template")
			table.insert(lines, "undo: " .. c:GetFullName() .. " = a clone of " .. b:GetFullName())
			return
		end
		local records = HS:JSONDecode(HS:GetAsync(BASE .. "upload/records.json?t=" .. os.clock(), true))
		local tpl = bodies:FindFirstChild(CAR)
		assert(tpl and tpl.PrimaryPart and tpl.PrimaryPart.Name == "ChassisRoot", "no RoadsterAssets.Bodies.Solo with its ChassisRoot")
		local root = tpl.PrimaryPart
		local old = tpl:FindFirstChild("Interior")
		assert(old and old:IsA("MeshPart"), "no Interior MeshPart")
		if old.MeshId ~= "rbxassetid://" .. tostring(records["Solo2/Interior"].id) then
			table.insert(problems, "Interior is " .. old.MeshId .. ", not Solo2/Interior (applied before?)")
		end
		if tpl:FindFirstChild("CanopyFrame") then table.insert(problems, "a CanopyFrame stands already (applied before?)") end
		local made = {}
		for _, L in { { key = "Solo3/Interior", name = "Interior" }, { key = "Solo3/Frame", name = "CanopyFrame", attrs = { HideInside = true } } } do
			local e = assert(records[L.key], "no record " .. L.key)
			local want = "rbxassetid://" .. tostring(e.id)
			local p = AS:CreateMeshPartAsync(Content.fromUri(want), { CollisionFidelity = old.CollisionFidelity, RenderFidelity = old.RenderFidelity })
			local size = Vector3.new(e.size[1], e.size[2], e.size[3])
			local centre = Vector3.new(e.center[1], e.center[2], e.center[3])
			local offSize = maxAbs(p.MeshSize - size)
			if offSize > 0.02 then table.insert(problems, L.name .. " MeshSize " .. tostring(p.MeshSize) .. " is not its record's " .. tostring(size)) end
			if maxAbs(p.Size - p.MeshSize) > 1e-3 then table.insert(problems, L.name .. " Size is not its MeshSize") end
			p.Name = L.name
			for _, prop in LOOK do
				pcall(function() p[prop] = old[prop] end)
			end
			for k, v in old:GetAttributes() do p:SetAttribute(k, v) end
			for _, t in old:GetTags() do p:AddTag(t) end
			for k, v in L.attrs or {} do p:SetAttribute(k, v) end
			p.CFrame = root.CFrame * CFrame.new(centre)
			local w = Instance.new("Weld")
			w.Name = "Weld"
			w.Part0 = root
			w.Part1 = p
			w.C0 = root.CFrame:ToObjectSpace(p.CFrame)
			w.Parent = p
			local differ = {}
			for _, prop in LOOK do
				local okA, a = pcall(function() return p[prop] end)
				local okB, b = pcall(function() return old[prop] end)
				if okA and okB and a ~= b then differ[#differ + 1] = prop end
			end
			local attrs = {}
			for k, v in p:GetAttributes() do attrs[#attrs + 1] = k .. "=" .. tostring(v) end
			table.sort(attrs)
			table.insert(lines, string.format("  %s %s %s (%s, %d tris): MeshSize %.4f x %.4f x %.4f, the header's %.4f x %.4f x %.4f, off by %.4f; centre (%.4f, %.4f, %.4f); %s %s t %.2f shadow %s cc %s cq %s ct %s fidelity %s / %s; attrs [%s]; properties differing from the old Interior [%s]",
				if L.name == "Interior" then "swap" else "add ", L.name, want, L.key, e.tris, p.MeshSize.X, p.MeshSize.Y, p.MeshSize.Z, size.X, size.Y, size.Z, offSize,
				centre.X, centre.Y, centre.Z, p.Material.Name, p.Color:ToHex(), p.Transparency, tostring(p.CastShadow), tostring(p.CanCollide), tostring(p.CanQuery),
				tostring(p.CanTouch), p.CollisionFidelity.Name, p.RenderFidelity.Name, table.concat(attrs, ", "), table.concat(differ, ", ")))
			if #differ > 0 then table.insert(problems, L.name .. " differs in " .. table.concat(differ, ", ")) end
			made[#made + 1] = p
			task.wait()
		end
		if cfg.mode ~= "apply" then
			for _, p in made do p:Destroy() end
			table.insert(lines, "dry run: nothing changed")
			return
		end
		assert(#problems == 0, "refused: " .. table.concat(problems, "; "))
		if not backups then
			backups = Instance.new("Folder")
			backups.Name = "CarTemplateBackups"
			backups.Parent = SS
		end
		assert(not backups:FindFirstChild(BACKUP), "CarTemplateBackups." .. BACKUP .. " exists already: refused")
		CH:SetWaypoint("Before hidebars1 template")
		local b = tpl:Clone()
		b.Name = BACKUP
		b:SetAttribute("BackupOf", "RoadsterAssets.Bodies.Solo before the canopy frame split (hidebars1), " .. os.date("!%Y-%m-%d %H:%MZ"))
		b.Parent = backups
		old:Destroy()
		for _, p in made do p.Parent = tpl end
		tpl:SetAttribute("Meshes", nil)
		local welded, parts, noId, ids, bad = 0, 0, {}, {}, {}
		for _, d in tpl:GetDescendants() do
			if not WHITELIST[d.ClassName] then bad[#bad + 1] = d:GetFullName() end
			if #d:GetTags() > 0 then bad[#bad + 1] = "tagged " .. d:GetFullName() end
			if d:IsA("Weld") and d.Part0 == root and d.Part1 and d.Part1.Parent == tpl and (root.CFrame * d.C0 * d.C1:Inverse()):FuzzyEq(d.Part1.CFrame, 1e-4) then
				welded += 1
			end
			if d:IsA("BasePart") then parts += 1 end
			if d:IsA("MeshPart") then
				if d.MeshId == "" then noId[#noId + 1] = d.Name end
				ids[#ids + 1] = d.Name .. " " .. d.MeshId .. (if d:GetAttribute("HideInside") then " HideInside" else "")
			end
		end
		table.sort(ids)
		CH:SetWaypoint("hidebars1 template")
		table.insert(lines, string.format("apply: %s: %d parts (%d MeshParts), welds root -> part holding the part where it stands %d; MeshParts without an asset id [%s]; not whitelisted / tagged [%s]; backup %s\n    %s",
			tpl:GetFullName(), parts, #ids, welded, table.concat(noId, ", "), table.concat(bad, ", "), b:GetFullName(), table.concat(ids, "\n    ")))
	end)
	_G.HB1_TPL_RESULT = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
		.. (if #problems > 0 then "\nPROBLEMS: " .. table.concat(problems, "; ") else "")
end)
return "started"
