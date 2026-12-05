-- cyclone1 (CABIN 2026-11-24; user: "1st person for some cars -> not the ones you made but other cars need work", "lambo especially",
-- "wrong screen , should all have autopilot", shown the modeller's painted roof against the glass roof: "Yes, glass roof"): the REAL
-- Lambro Cyclone template (ReplicatedStorage.RoadsterAssets.Bodies.Cyclone) gets the glass-roof cabin (variant B,
-- improve\Cyclone\REPORT_B.md), in the LOCAL COPY cars2 only. NOTHING IS UPLOADED here: the five meshes were uploaded by the coordinator
-- (upload\records.json "Cyclone2/<Role>").
--   swapped  Paint  -> Cyclone2/Paint (the roof panel cut out; its box is NOT the old Paint's: placed by its record's `center`); the old
--                      part's look kept (SmoothPlastic, colour, KitRole Paint, shadow)
--            Glass  -> Cyclone2/Glass (no inner sheet): Material Glass, Transparency 0.3 (was 0: the old `opaqueGlass` build), colour
--                      (24, 26, 30), no KitRole
--   added    GlassRoof  Cyclone2/GlassRoof: Material Glass, Transparency 0.2, colour (24, 26, 30), no KitRole
--            Interior   Cyclone2/Interior: SmoothPlastic (232, 226, 212), KitRole "Interior" (KitCar paints it the player's cabin colour; the
--                       row's `yoke` gives it Detail), as round6\tools\kit_from_meshes2.lua makes it
--            CabinTrim  Cyclone2/CabinTrim: SmoothPlastic (30, 31, 35), no KitRole, attribute Detail = true (CarVisualController hides it
--                       beyond 150 studs, as the Roadster's cabin)
--   kept     Trim, HeadLamp, TailLamp, ChassisRoot (checked: their ids are the records' "Cyclone/<Role>")
-- Every new part by AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://<id>")) (so it loads by asset id and survives a save),
-- its MeshSize checked against its record's `size` (0.02; "apply" refuses if any is off), its Size = its MeshSize, placed at its record's
-- `center` in the root's frame, welded to ChassisRoot as the other parts are (a child "Weld", Part0 = root, C0 = the part in the root's
-- frame, C1 = identity), flags as the template's other parts (Anchored false, Massless, CanCollide / CanTouch / CanQuery off,
-- CollisionFidelity Box, RenderFidelity Automatic) and the optimize rule (kit_from_meshes2.lua: no shadow from a part under 1.5 studs, none
-- from glass). 0 scripts: only Model / Part / MeshPart / Weld in the result.
-- _G.CYC_TPL = { mode = "dry" | "apply" | "undo" }
--   dry    builds the new parts, checks them, changes nothing
--   apply  first a clone of the template as it stands to ServerStorage.CarTemplateBackups.Cyclone_before_cabin_2026_11_24 (refused if that
--          name exists), then swaps and adds, with undo waypoints before and after
--   undo   puts a clone of that backup back as Bodies.Cyclone (the backup stays)
-- Runs in a thread: poll _G.CYC_TPL_RESULT (nil = running, else the report text).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local HS = game:GetService("HttpService")
local AS = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CH = game:GetService("ChangeHistoryService")
local RunS = game:GetService("RunService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/"
local CAR = "Cyclone"
local BACKUP = "Cyclone_before_cabin_2026_11_24"
local KEY = "Cyclone2"
local KEPT_KEY = "Cyclone"
local GLASS = Color3.fromRGB(24, 26, 30)
local SMOOTH = Enum.Material.SmoothPlastic
local SHADOW_MIN = 1.5
-- the five uploads: `swap` = the template part of that name it replaces (its look kept unless the line sets one)
local ROLES = {
	{ role = "Paint", swap = true },
	{ role = "Glass", swap = true, material = Enum.Material.Glass, color = GLASS, transparency = 0.3, kit = false },
	{ role = "GlassRoof", material = Enum.Material.Glass, color = GLASS, transparency = 0.2 },
	{ role = "Interior", material = SMOOTH, color = Color3.fromRGB(232, 226, 212), kit = "Interior" },
	{ role = "CabinTrim", material = SMOOTH, color = Color3.fromRGB(30, 31, 35), attrs = { Detail = true } },
}
local KEEP_ROLES = { "Trim", "HeadLamp", "TailLamp" }
local WHITELIST = { Model = true, Part = true, MeshPart = true, Weld = true }
local cfg = _G.CYC_TPL
assert(type(cfg) == "table" and (cfg.mode == "dry" or cfg.mode == "apply" or cfg.mode == "undo"), "set _G.CYC_TPL = { mode = dry | apply | undo }")
assert(not RunS:IsRunning(), "a play test is running: no writes")
local function maxAbs(v)
	return math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
end

_G.CYC_TPL_RESULT = nil
task.spawn(function()
	local lines, problems = {}, {}
	local ok, err = pcall(function()
		local bodies = RS.RoadsterAssets.Bodies
		local backups = SS:FindFirstChild("CarTemplateBackups")
		if cfg.mode == "undo" then
			local b = backups and backups:FindFirstChild(BACKUP)
			assert(b, "no CarTemplateBackups." .. BACKUP)
			CH:SetWaypoint("Before undo Cyclone cabin template")
			local cur = bodies:FindFirstChild(CAR)
			if cur then cur:Destroy() end
			local c = b:Clone()
			c.Name = CAR
			c:SetAttribute("BackupOf", nil)
			c.Parent = bodies
			CH:SetWaypoint("Undo Cyclone cabin template")
			table.insert(lines, "undo: " .. c:GetFullName() .. " = a clone of " .. b:GetFullName())
			return
		end
		local tpl = bodies:FindFirstChild(CAR)
		assert(tpl and tpl.PrimaryPart and tpl.PrimaryPart.Name == "ChassisRoot", "no RoadsterAssets.Bodies.Cyclone with its ChassisRoot")
		local root = tpl.PrimaryPart
		local records = HS:JSONDecode(HS:GetAsync(BASE .. "upload/records.json?t=" .. os.clock(), true))
		-- the kept parts are today's records
		for _, r in KEEP_ROLES do
			local p, e = tpl:FindFirstChild(r), records[KEPT_KEY .. "/" .. r]
			if not (p and p:IsA("MeshPart") and e and p.MeshId == "rbxassetid://" .. tostring(e.id)) then
				table.insert(problems, r .. " is not its record " .. KEPT_KEY .. "/" .. r)
			else
				table.insert(lines, string.format("  kept %s %s (%s/%s)", r, p.MeshId, KEPT_KEY, r))
			end
		end
		local made = {}
		for _, L in ROLES do
			local e = records[KEY .. "/" .. L.role]
			assert(e, "no record " .. KEY .. "/" .. L.role)
			local want = "rbxassetid://" .. tostring(e.id)
			local old = tpl:FindFirstChild(L.role)
			if L.swap then
				assert(old and old:IsA("MeshPart"), "no " .. L.role .. " MeshPart to swap in " .. tpl:GetFullName())
				if old.MeshId == want then
					table.insert(problems, L.role .. " is already " .. want .. " (applied before?)")
				end
			else
				if old then
					table.insert(problems, "a part " .. L.role .. " stands in the template already (applied before?)")
				end
			end
			local p = AS:CreateMeshPartAsync(Content.fromUri(want), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic })
			local size = Vector3.new(e.size[1], e.size[2], e.size[3])
			local centre = Vector3.new(e.center[1], e.center[2], e.center[3])
			local offSize = maxAbs(p.MeshSize - size)
			if offSize > 0.02 then
				table.insert(problems, L.role .. " MeshSize " .. tostring(p.MeshSize) .. " is not its record's " .. tostring(size))
			end
			if maxAbs(p.Size - p.MeshSize) > 1e-3 then
				table.insert(problems, L.role .. " Size is not its MeshSize")
			end
			p.Name = L.role
			-- the look: the old part's (a swap), then the line's own
			if L.swap then
				for _, prop in { "Material", "Color", "Transparency", "Reflectance", "DoubleSided" } do
					pcall(function() p[prop] = old[prop] end)
				end
				for k, v in old:GetAttributes() do p:SetAttribute(k, v) end
			end
			if L.material then p.Material = L.material end
			if L.color then p.Color = L.color end
			if L.transparency then p.Transparency = L.transparency end
			if L.kit == false then p:SetAttribute("KitRole", nil) elseif L.kit then p:SetAttribute("KitRole", L.kit) end
			for k, v in L.attrs or {} do p:SetAttribute(k, v) end
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = maxAbs(p.Size) >= SHADOW_MIN and p.Material ~= Enum.Material.Glass
			p.CFrame = root.CFrame * CFrame.new(centre)
			local w = Instance.new("Weld")
			w.Name = "Weld"
			w.Part0 = root
			w.Part1 = p
			w.C0 = root.CFrame:ToObjectSpace(p.CFrame)
			w.Parent = p
			local attrs = {}
			for k, v in p:GetAttributes() do attrs[#attrs + 1] = k .. "=" .. tostring(v) end
			table.sort(attrs)
			local moved = if old then (centre - root.CFrame:PointToObjectSpace(old.Position)).Magnitude else 0
			table.insert(lines, string.format("  %s %s %s (%s/%s, %d tris): MeshSize %.3f x %.3f x %.3f (record within %.4f), centre (%.4f, %.4f, %.4f)%s; %s %s t %.2f shadow %s [%s]",
				if L.swap then "swap" else "add ", L.role, want, KEY, L.role, e.tris, p.MeshSize.X, p.MeshSize.Y, p.MeshSize.Z, offSize, centre.X, centre.Y, centre.Z,
				if old then string.format(" (the old part's moved %.4f)", moved) else "", p.Material.Name, p.Color:ToHex(), p.Transparency, tostring(p.CastShadow), table.concat(attrs, ", ")))
			made[#made + 1] = { L = L, p = p, old = if L.swap then old else nil }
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
		assert(not backups:FindFirstChild(BACKUP), "CarTemplateBackups." .. BACKUP .. " exists already: refused")
		CH:SetWaypoint("Before Cyclone cabin template")
		local b = tpl:Clone()
		b.Name = BACKUP
		b:SetAttribute("BackupOf", "RoadsterAssets.Bodies.Cyclone before the glass-roof cabin (cyclone1), " .. os.date("!%Y-%m-%d %H:%MZ"))
		b.Parent = backups
		for _, m in made do
			if m.old then m.old:Destroy() end
			m.p.Parent = tpl
		end
		tpl:SetAttribute("Meshes", "Cyclone2 Paint, Glass, GlassRoof, Interior, CabinTrim + Cyclone Trim, HeadLamp, TailLamp (upload\\records.json); cyclone1 2026-11-24")
		-- read back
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
		CH:SetWaypoint("Cyclone cabin template")
		table.insert(lines, string.format("apply: %s: %d parts (%d MeshParts), welds root -> part holding the part where it stands %d; MeshParts without an asset id [%s]; not whitelisted / tagged [%s]; backup %s",
			tpl:GetFullName(), parts, #ids, welded, table.concat(noId, ", "), table.concat(bad, ", "), b:GetFullName()))
		table.insert(lines, table.concat(ids, "\n"))
	end)
	_G.CYC_TPL_RESULT = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
		.. (if #problems > 0 then "\nPROBLEMS: " .. table.concat(problems, "; ") else "")
end)
return "started"
