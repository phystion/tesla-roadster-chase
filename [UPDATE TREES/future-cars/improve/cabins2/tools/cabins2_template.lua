-- cabins2 (CABIN2 2026-11-24; user: "1st person for some cars -> not the ones you made but other cars need work", "Yes, per-car seats",
-- "go", "Yes, upload both"): the REAL Devlo X and Lambro Solo templates (ReplicatedStorage.RoadsterAssets.Bodies.Devlo / .Solo) get the
-- modeller's per-car seat meshes, in the LOCAL COPY cars2 only. NOTHING IS UPLOADED here: the two meshes were uploaded by the coordinator
-- (upload\records.json "Devlo2/Trim" = 115597431085711, "Solo2/Interior" = 130738486882991). A copy of cyclone1\tools\cyclone_template.lua's
-- way of swapping a part:
--   Devlo  Trim     -> Devlo2/Trim (its seat shells lowered, the yoke column); the template's `Interior` part (the Toolbox model's own lumpy
--                      wheel, Devlo/Interior 94786711211778) is DELETED
--   Solo   Interior -> Solo2/Interior (the one-seat cockpit on its own seat)
-- A MeshPart's MeshId cannot be set by script: each new part by AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://<id>"))
-- (CollisionFidelity / RenderFidelity as the old part's), its MeshSize checked against the record's / the OBJ header's `size` (0.02; "apply"
-- refuses if any is off), Size = MeshSize, placed at the record's `center` in the root's frame (= the OBJ header's centre), welded to
-- ChassisRoot (a child "Weld", Part0 = root, C0 = the part in the root's frame), and EVERY look property, flag, attribute and tag and the
-- name copied from the old part. 0 scripts: only Model / Part / MeshPart / Weld in the result.
-- _G.CAB2_TPL = { mode = "dry" | "apply" | "undo" }
--   dry    builds the new parts, checks them, changes nothing
--   apply  first a clone of each template as it stands to ServerStorage.CarTemplateBackups.Devlo_before_seat_2026_11_24 /
--          Solo_before_seat_2026_11_24 (refused if a name exists), then swaps / deletes, with undo waypoints before and after
--   undo   puts a clone of each backup back as Bodies.Devlo / .Solo (the backups stay)
-- Runs in a thread: poll _G.CAB2_TPL_RESULT (nil = running, else the report text).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local HS = game:GetService("HttpService")
local AS = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CH = game:GetService("ChangeHistoryService")
local RunS = game:GetService("RunService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/"
local CARS = {
	{ car = "Devlo", backup = "Devlo_before_seat_2026_11_24", swap = "Trim", key = "Devlo2/Trim", oldKey = "Devlo/Trim", delete = { Interior = "Devlo/Interior" } },
	{ car = "Solo", backup = "Solo_before_seat_2026_11_24", swap = "Interior", key = "Solo2/Interior", oldKey = "Solo/Interior", delete = {} },
}
local LOOK = { "Material", "MaterialVariant", "Color", "Transparency", "Reflectance", "DoubleSided", "CastShadow", "Anchored", "Massless",
	"CanCollide", "CanTouch", "CanQuery", "Locked", "TextureID", "CollisionGroup", "EnableFluidForces", "AudioCanCollide" }
local WHITELIST = { Model = true, Part = true, MeshPart = true, Weld = true }
local cfg = _G.CAB2_TPL
assert(type(cfg) == "table" and (cfg.mode == "dry" or cfg.mode == "apply" or cfg.mode == "undo"), "set _G.CAB2_TPL = { mode = dry | apply | undo }")
assert(not RunS:IsRunning(), "a play test is running: no writes")
local function maxAbs(v)
	return math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
end

_G.CAB2_TPL_RESULT = nil
task.spawn(function()
	local lines, problems = {}, {}
	local ok, err = pcall(function()
		local bodies = RS.RoadsterAssets.Bodies
		local backups = SS:FindFirstChild("CarTemplateBackups")
		if cfg.mode == "undo" then
			CH:SetWaypoint("Before undo cabins2 templates")
			for _, C in CARS do
				local b = backups and backups:FindFirstChild(C.backup)
				assert(b, "no CarTemplateBackups." .. C.backup)
				local cur = bodies:FindFirstChild(C.car)
				if cur then cur:Destroy() end
				local c = b:Clone()
				c.Name = C.car
				c:SetAttribute("BackupOf", nil)
				c.Parent = bodies
				table.insert(lines, "undo: " .. c:GetFullName() .. " = a clone of " .. b:GetFullName())
			end
			CH:SetWaypoint("Undo cabins2 templates")
			return
		end
		local records = HS:JSONDecode(HS:GetAsync(BASE .. "upload/records.json?t=" .. os.clock(), true))
		local made = {}
		for _, C in CARS do
			local tpl = bodies:FindFirstChild(C.car)
			assert(tpl and tpl.PrimaryPart and tpl.PrimaryPart.Name == "ChassisRoot", "no RoadsterAssets.Bodies." .. C.car .. " with its ChassisRoot")
			local root = tpl.PrimaryPart
			local e = assert(records[C.key], "no record " .. C.key)
			local eOld = assert(records[C.oldKey], "no record " .. C.oldKey)
			local want = "rbxassetid://" .. tostring(e.id)
			local old = tpl:FindFirstChild(C.swap)
			assert(old and old:IsA("MeshPart"), "no " .. C.swap .. " MeshPart to swap in " .. tpl:GetFullName())
			if old.MeshId == want then
				table.insert(problems, C.car .. "." .. C.swap .. " is already " .. want .. " (applied before?)")
			elseif old.MeshId ~= "rbxassetid://" .. tostring(eOld.id) then
				table.insert(problems, C.car .. "." .. C.swap .. " is " .. old.MeshId .. ", not its record " .. C.oldKey)
			end
			for n, k in C.delete do
				local d = tpl:FindFirstChild(n)
				local r = records[k]
				if not (d and d:IsA("MeshPart") and r and d.MeshId == "rbxassetid://" .. tostring(r.id)) then
					table.insert(problems, C.car .. "." .. n .. " to delete is not its record " .. k)
				end
			end
			local p = AS:CreateMeshPartAsync(Content.fromUri(want), { CollisionFidelity = old.CollisionFidelity, RenderFidelity = old.RenderFidelity })
			local size = Vector3.new(e.size[1], e.size[2], e.size[3])
			local centre = Vector3.new(e.center[1], e.center[2], e.center[3])
			local offSize = maxAbs(p.MeshSize - size)
			if offSize > 0.02 then
				table.insert(problems, C.car .. "." .. C.swap .. " MeshSize " .. tostring(p.MeshSize) .. " is not its record's " .. tostring(size))
			end
			if maxAbs(p.Size - p.MeshSize) > 1e-3 then
				table.insert(problems, C.car .. "." .. C.swap .. " Size is not its MeshSize")
			end
			p.Name = old.Name
			for _, prop in LOOK do
				pcall(function() p[prop] = old[prop] end)
			end
			for k, v in old:GetAttributes() do p:SetAttribute(k, v) end
			for _, t in old:GetTags() do p:AddTag(t) end
			p.CFrame = root.CFrame * CFrame.new(centre)
			local w = Instance.new("Weld")
			w.Name = "Weld"
			w.Part0 = root
			w.Part1 = p
			w.C0 = root.CFrame:ToObjectSpace(p.CFrame)
			w.Parent = p
			-- every copied property equal
			local differ = {}
			for _, prop in LOOK do
				local okA, a = pcall(function() return p[prop] end)
				local okB, b = pcall(function() return old[prop] end)
				if okA and okB and a ~= b then differ[#differ + 1] = prop end
			end
			local attrs = {}
			for k, v in p:GetAttributes() do attrs[#attrs + 1] = k .. "=" .. tostring(v) end
			table.sort(attrs)
			local moved = (centre - root.CFrame:PointToObjectSpace(old.Position)).Magnitude
			table.insert(lines, string.format("  %s: swap %s %s -> %s (%s, %d tris): MeshSize %.4f x %.4f x %.4f, the header's %.4f x %.4f x %.4f, off by %.4f; centre (%.4f, %.4f, %.4f) (the old part's centre moved %.4f); %s %s t %.2f shadow %s fidelity %s / %s; attrs [%s] tags [%s]; properties differing from the old part [%s]",
				C.car, C.swap, old.MeshId, want, C.key, e.tris, p.MeshSize.X, p.MeshSize.Y, p.MeshSize.Z, size.X, size.Y, size.Z, offSize, centre.X, centre.Y, centre.Z, moved,
				p.Material.Name, p.Color:ToHex(), p.Transparency, tostring(p.CastShadow), p.CollisionFidelity.Name, p.RenderFidelity.Name, table.concat(attrs, ", "), table.concat(p:GetTags(), ","), table.concat(differ, ", ")))
			if #differ > 0 then table.insert(problems, C.car .. "." .. C.swap .. " differs in " .. table.concat(differ, ", ")) end
			made[#made + 1] = { C = C, tpl = tpl, p = p, old = old }
			task.wait()
		end
		if cfg.mode ~= "apply" then
			for _, m in made do m.p:Destroy() end
			table.insert(lines, "dry run: nothing changed")
			return
		end
		assert(#problems == 0, "refused: " .. table.concat(problems, "; "))
		if not backups then
			backups = Instance.new("Folder")
			backups.Name = "CarTemplateBackups"
			backups.Parent = SS
		end
		for _, m in made do
			assert(not backups:FindFirstChild(m.C.backup), "CarTemplateBackups." .. m.C.backup .. " exists already: refused")
		end
		CH:SetWaypoint("Before cabins2 templates")
		for _, m in made do
			local C, tpl = m.C, m.tpl
			local b = tpl:Clone()
			b.Name = C.backup
			b:SetAttribute("BackupOf", "RoadsterAssets.Bodies." .. C.car .. " before the per-car seat meshes (cabins2), " .. os.date("!%Y-%m-%d %H:%MZ"))
			b.Parent = backups
			m.old:Destroy()
			m.p.Parent = tpl
			for n in C.delete do
				local d = tpl:FindFirstChild(n)
				if d then
					d:Destroy()
					table.insert(lines, "  " .. C.car .. ": deleted " .. n)
				end
			end
			local root = tpl.PrimaryPart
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
					ids[#ids + 1] = d.Name .. " " .. d.MeshId
				end
			end
			table.sort(ids)
			table.insert(lines, string.format("apply: %s: %d parts (%d MeshParts), welds root -> part holding the part where it stands %d; MeshParts without an asset id [%s]; not whitelisted / tagged [%s]; backup %s\n    %s",
				tpl:GetFullName(), parts, #ids, welded, table.concat(noId, ", "), table.concat(bad, ", "), b:GetFullName(), table.concat(ids, "\n    ")))
		end
		CH:SetWaypoint("cabins2 templates")
	end)
	_G.CAB2_TPL_RESULT = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
		.. (if #problems > 0 then "\nPROBLEMS: " .. table.concat(problems, "; ") else "")
end)
return "started"
