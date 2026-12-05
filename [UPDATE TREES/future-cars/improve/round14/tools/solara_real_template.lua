-- round 14b: the REAL Solara template (ReplicatedStorage.RoadsterAssets.Bodies.Solara) gets the wedge prow's four UPLOADED meshes, in the
-- LOCAL COPY cars2 only. (round8\tools\orbit_swap_meshes.lua's way, with one difference: these four meshes' boxes are not where the old
-- ones stood (the prow moved their centres and sizes), so each new part is PLACED BY ITS RECORD: `center` in the car frame, its own
-- MeshSize; orbit_swap_meshes.lua refuses a moved centre.)
-- The record key each role's mesh comes from (upload\records.json "<key>/<role>"):
local MIX = {
	-- Solara (2026-11-23): round 8's Solara3 meshes, but Paint, Trim, Accent and HeadLamp from Solara4 (the modeller's round 10, "the wedge
	-- prow"; user, shown the Roblox stills of the preview: "Yes, upload")
	Solara = { Paint = "Solara4", Trim = "Solara4", Accent = "Solara4", HeadLamp = "Solara4", TailLamp = "Solara3", Glass = "Solara3", Interior = "Solara3" },
}
-- For every role whose MeshPart's MeshId is not its record's id, a new MeshPart is made by
-- AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://<id>")) (nothing is uploaded) and takes the old part's name, material,
-- colour, transparency, reflectance, shadow, collision / touch / query, massless, anchored, attributes, children and weld (its C0 set again
-- for the new place). Its MeshSize is checked against the record's `size` (0.02); "apply" refuses if any is off.
-- _G.SOLARA_TPL = { mode = "dry" | "apply" | "undo", backup = "Solara_round8_2026_11_23" }
--   dry    builds the new parts, checks them, changes nothing
--   apply  first a clone of the template as it stands to ServerStorage.CarTemplateBackups.<backup> (refused if that name exists), then swaps
--   undo   puts a clone of CarTemplateBackups.<backup> back as Bodies.Solara (the backup stays)
-- Runs in a thread: poll _G.SOLARA_TPL_RESULT (nil = running, else the report text).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local HS = game:GetService("HttpService")
local AS = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CH = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/"
local CAR = "Solara"
local cfg = _G.SOLARA_TPL
assert(type(cfg) == "table" and cfg.mode and cfg.backup, "set _G.SOLARA_TPL = { mode =, backup = }")
local mix = MIX[CAR]
local function maxAbs(v)
	return math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
end

_G.SOLARA_TPL_RESULT = nil
task.spawn(function()
	local lines, problems = {}, {}
	local ok, err = pcall(function()
		local bodies = RS.RoadsterAssets.Bodies
		local backups = SS:FindFirstChild("CarTemplateBackups")
		if cfg.mode == "undo" then
			local b = backups and backups:FindFirstChild(cfg.backup)
			assert(b, "no CarTemplateBackups." .. cfg.backup)
			CH:SetWaypoint("Before undo " .. CAR .. " wedge prow template")
			local cur = bodies:FindFirstChild(CAR)
			if cur then cur:Destroy() end
			local c = b:Clone()
			c.Name = CAR
			c:SetAttribute("BackupOf", nil)
			c.Parent = bodies
			CH:SetWaypoint("Undo " .. CAR .. " wedge prow template")
			table.insert(lines, "undo: " .. c:GetFullName() .. " = a clone of " .. b:GetFullName())
			return
		end
		local tpl = bodies:FindFirstChild(CAR)
		assert(tpl and tpl.PrimaryPart, "no RoadsterAssets.Bodies." .. CAR .. " with a PrimaryPart")
		local root = tpl.PrimaryPart
		local records = HS:JSONDecode(HS:GetAsync(BASE .. "upload/records.json?t=" .. os.clock(), true))
		local roles = {}
		for role in mix do roles[#roles + 1] = role end
		table.sort(roles)
		local swaps = {}
		for _, role in roles do
			local key = mix[role]
			local e = records[key .. "/" .. role]
			assert(e, "no record " .. key .. "/" .. role)
			local old = tpl:FindFirstChild(role)
			assert(old and old:IsA("MeshPart"), "no " .. role .. " MeshPart in " .. tpl:GetFullName())
			local want = "rbxassetid://" .. tostring(e.id)
			if old.MeshId == want then
				table.insert(lines, string.format("  %s: already %s (%s), kept", role, want, key))
				continue
			end
			local p = AS:CreateMeshPartAsync(Content.fromUri(want), { CollisionFidelity = old.CollisionFidelity, RenderFidelity = old.RenderFidelity })
			local size = Vector3.new(e.size[1], e.size[2], e.size[3])
			local centre = Vector3.new(e.center[1], e.center[2], e.center[3])
			local offSize = maxAbs(p.MeshSize - size)
			if offSize > 0.02 then table.insert(problems, role .. " MeshSize " .. tostring(p.MeshSize) .. " is not its record's " .. tostring(size)) end
			if maxAbs(p.Size - p.MeshSize) > 1e-3 then table.insert(problems, role .. " Size is not its MeshSize") end
			local oldRel = root.CFrame:PointToObjectSpace(old.Position)
			table.insert(swaps, { role = role, old = old, new = p, centre = centre })
			table.insert(lines, string.format("  %s: %s -> %s (%s, %d tris); MeshSize vs record %.4f; centre (%.4f, %.4f, %.4f), the old part's (%.4f, %.4f, %.4f): moved %.4f",
				role, old.MeshId, want, key, e.tris, offSize, centre.X, centre.Y, centre.Z, oldRel.X, oldRel.Y, oldRel.Z, (centre - oldRel).Magnitude))
			task.wait()
		end
		if cfg.mode ~= "apply" then
			for _, s in swaps do s.new:Destroy() end
			table.insert(lines, "dry run: nothing changed")
			return
		end
		assert(#problems == 0, "refused: " .. table.concat(problems, "; "))
		if #swaps == 0 then
			table.insert(lines, "apply: nothing to swap")
			return
		end
		if not backups then
			backups = Instance.new("Folder")
			backups.Name = "CarTemplateBackups"
			backups.Parent = SS
		end
		assert(not backups:FindFirstChild(cfg.backup), "CarTemplateBackups." .. cfg.backup .. " exists already: refused")
		CH:SetWaypoint("Before " .. CAR .. " wedge prow template")
		local b = tpl:Clone()
		b.Name = cfg.backup
		b:SetAttribute("BackupOf", "RoadsterAssets.Bodies." .. CAR .. " before the wedge prow's meshes, " .. os.date("!%Y-%m-%d %H:%MZ"))
		b.Parent = backups
		for _, s in swaps do
			local old, p = s.old, s.new
			p.Name = old.Name
			for _, prop in { "Material", "Color", "Transparency", "Reflectance", "CastShadow", "Anchored", "Massless", "CanCollide", "CanTouch",
				"CanQuery", "DoubleSided" } do
				pcall(function() p[prop] = old[prop] end)
			end
			for k, v in old:GetAttributes() do p:SetAttribute(k, v) end
			p.CFrame = root.CFrame * CFrame.new(s.centre)
			for _, c in old:GetChildren() do c.Parent = p end
			p.Parent = tpl
			for _, j in tpl:GetDescendants() do
				if j:IsA("JointInstance") then
					if j.Part0 == old then j.Part0 = p end
					if j.Part1 == old then j.Part1 = p end
					if j:IsA("Weld") and j.Part1 == p and j.Part0 == root then
						j.C0 = root.CFrame:ToObjectSpace(p.CFrame)
						j.C1 = CFrame.identity
					end
				end
			end
			old:Destroy()
		end
		local welded, noId, parts, ids = 0, {}, 0, {}
		for _, w in tpl:GetDescendants() do
			if w:IsA("Weld") and w.Part0 == root and w.Part1 and w.Part1.Parent == tpl
				and (root.CFrame * w.C0 * w.C1:Inverse()):FuzzyEq(w.Part1.CFrame, 1e-4) then
				welded += 1
			end
			if w:IsA("BasePart") then parts += 1 end
			if w:IsA("MeshPart") then
				if w.MeshId == "" then table.insert(noId, w.Name) end
				local want = records[mix[w.Name] .. "/" .. w.Name]
				table.insert(ids, w.Name .. " " .. w.MeshId .. (if want and w.MeshId == "rbxassetid://" .. tostring(want.id) then " ok" else " NOT ITS RECORD"))
			end
		end
		CH:SetWaypoint(CAR .. " wedge prow template")
		table.insert(lines, string.format("apply: %d swapped; %s: %d parts, welds root -> part that hold the part where it stands %d; parts without an asset id: [%s]; backup %s",
			#swaps, tpl:GetFullName(), parts, welded, table.concat(noId, ", "), b:GetFullName()))
		table.insert(lines, table.concat(ids, "\n"))
	end)
	_G.SOLARA_TPL_RESULT = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
		.. (if #problems > 0 then "\nPROBLEMS: " .. table.concat(problems, "; ") else "")
end)
return "started"
