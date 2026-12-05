-- THE MIX BELOW IS THE TRUTH FOR ORBIT AGAIN (round 12, 2026-11-23): for a few hours (round 11b) the real Orbit was the teardrop restyle
-- with tilted wheels built from "Orbit4" by improve\round6\tools\kit_from_meshes2.lua; the user saw it and preferred the sharper wedge
-- ("the right car looks strange the old model was better since it was sharper and made more sense"), so the round-5 wedge with these
-- meshes is the real Orbit again (a clone of ServerStorage.CarTemplateBackups.Orbit_round5_2026_11_23 in cars2); the restyle is kept as
-- CarTemplateBackups.Orbit_restyle_tilted_2026_11_23 (Orbit4 uploads, unused).
-- round 8b: swap single meshes of a REAL car template (RoadsterAssets.Bodies.<car>) for newer uploads, in the LOCAL COPY cars2 only.
-- The record key each role's mesh comes from (upload\records.json "<key>/<role>") is written down here, per car, not done by hand:
local MIX = {
	-- Orbit (2026-11-23): round 6's Orbit2 meshes, but Paint and Trim from Orbit3 (round 8: the twin louvred bonnet vents replaced by one
	-- cowl vent panel; user, shown the preview: "Yes, upload")
	Orbit = { Paint = "Orbit3", Trim = "Orbit3", Accent = "Orbit2", HeadLamp = "Orbit2", TailLamp = "Orbit2", Glass = "Orbit2", Interior = "Orbit2" },
}
-- For every role of the car whose MeshPart's MeshId is not its record's id, a new MeshPart is made by
-- AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://<id>")) (nothing is uploaded) and takes the old part's name, CFrame, size,
-- material, colour, transparency, reflectance, shadow, collision / touch / query, massless, anchored, attributes and weld. Its MeshSize is
-- checked against the record's `size` (0.02) and its record's `center` against the old part's position (0.02); "apply" refuses if any is off.
-- _G.ORBIT_SWAP = { car = "Orbit", mode = "dry" | "apply" | "undo", backup = "Orbit_twin_vents_2026_11_23" }
--   dry    builds the new parts, checks them, changes nothing
--   apply  first a clone of the template as it stands to ServerStorage.CarTemplateBackups.<backup> (refused if that name exists), then swaps
--   undo   puts a clone of CarTemplateBackups.<backup> back as Bodies.<car> (the backup stays)
-- Runs in a thread: poll _G.ORBIT_SWAP_RESULT (nil = running, else the report text).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local HS = game:GetService("HttpService")
local AS = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CH = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/"
local cfg = _G.ORBIT_SWAP
assert(type(cfg) == "table" and cfg.car and cfg.mode and cfg.backup, "set _G.ORBIT_SWAP = { car =, mode =, backup = }")
local mix = MIX[cfg.car]
assert(mix, "no MIX row for " .. cfg.car)
local function maxAbs(v)
	return math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
end

_G.ORBIT_SWAP_RESULT = nil
task.spawn(function()
	local lines, problems = {}, {}
	local ok, err = pcall(function()
		local bodies = RS.RoadsterAssets.Bodies
		local backups = SS:FindFirstChild("CarTemplateBackups")
		if cfg.mode == "undo" then
			local b = backups and backups:FindFirstChild(cfg.backup)
			assert(b, "no CarTemplateBackups." .. cfg.backup)
			CH:SetWaypoint("Before undo " .. cfg.car .. " mesh swap")
			local cur = bodies:FindFirstChild(cfg.car)
			if cur then cur:Destroy() end
			local c = b:Clone()
			c.Name = cfg.car
			c.Parent = bodies
			CH:SetWaypoint("Undo " .. cfg.car .. " mesh swap")
			table.insert(lines, "undo: " .. c:GetFullName() .. " = a clone of " .. b:GetFullName())
			return
		end
		local tpl = bodies:FindFirstChild(cfg.car)
		assert(tpl, "no RoadsterAssets.Bodies." .. cfg.car)
		local records = HS:JSONDecode(HS:GetAsync(BASE .. "upload/records.json?t=" .. os.clock(), true))
		local swaps = {}
		for role, key in mix do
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
			local offCentre = maxAbs(centre - (tpl.PrimaryPart.CFrame:PointToObjectSpace(old.Position)))
			if offSize > 0.02 then table.insert(problems, role .. " MeshSize " .. tostring(p.MeshSize) .. " is not its record's " .. tostring(size)) end
			if offCentre > 0.02 then table.insert(problems, role .. " record centre " .. tostring(centre) .. " is not where the old part stands") end
			table.insert(swaps, { role = role, old = old, new = p, key = key, e = e })
			table.insert(lines, string.format("  %s: %s -> %s (%s, %d tris); MeshSize vs record %.4f, size vs the old part %.4f, centre vs the old part %.4f",
				role, old.MeshId, want, key, e.tris, offSize, maxAbs(p.MeshSize - old.Size), offCentre))
		end
		if cfg.mode ~= "apply" then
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
		CH:SetWaypoint("Before " .. cfg.car .. " mesh swap")
		local b = tpl:Clone()
		b.Name = cfg.backup
		b:SetAttribute("BackupOf", "RoadsterAssets.Bodies." .. cfg.car .. " before the mesh swap of " .. os.date("!%Y-%m-%d %H:%MZ"))
		b.Parent = backups
		for _, s in swaps do
			local old, p = s.old, s.new
			p.Name = old.Name
			for _, prop in { "Material", "Color", "Transparency", "Reflectance", "CastShadow", "Anchored", "Massless", "CanCollide", "CanTouch",
				"CanQuery", "DoubleSided" } do
				pcall(function() p[prop] = old[prop] end)
			end
			p.Size = old.Size
			for k, v in old:GetAttributes() do p:SetAttribute(k, v) end
			p.CFrame = old.CFrame
			for _, c in old:GetChildren() do c.Parent = p end
			p.Parent = tpl
			for _, j in tpl:GetDescendants() do
				if j:IsA("JointInstance") then
					if j.Part0 == old then j.Part0 = p end
					if j.Part1 == old then j.Part1 = p end
				end
			end
			old:Destroy()
		end
		local keys = {}
		for role, key in mix do table.insert(keys, role .. "=" .. key) end
		table.sort(keys)
		tpl:SetAttribute("Meshes", table.concat(keys, ", ") .. " (upload\\records.json), round 8b 2026-11-23")
		CH:SetWaypoint(cfg.car .. " mesh swap")
		local welded, noId = 0, 0
		for _, w in tpl:GetDescendants() do
			if w:IsA("Weld") and w.Part0 == tpl.PrimaryPart and w.Part1 and w.Part1.Parent == tpl then welded += 1 end
			if w:IsA("MeshPart") and w.MeshId == "" then noId += 1 end
		end
		table.insert(lines, string.format("apply: backup %s; %d parts swapped; welds root -> part %d; MeshParts without an asset id %d", b:GetFullName(), #swaps, welded, noId))
	end)
	_G.ORBIT_SWAP_RESULT = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
		.. (if #problems > 0 then "\nPROBLEMS:\n" .. table.concat(problems, "\n") else "\nproblems: 0")
end)
return "started"
