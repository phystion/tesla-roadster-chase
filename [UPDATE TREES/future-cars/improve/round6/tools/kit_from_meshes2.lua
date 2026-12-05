-- Kit car template from UPLOADED meshes, round 6 of the car improvement (2026-11-23): ReplicatedStorage.RoadsterAssets.<folder>.<name>,
-- the template Shared/KitCar clones, made the way [UPDATE TREES\future-cars\tools\kit_from_meshes.lua makes one (that file is left as it
-- is): each role's MeshPart by AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://<id>")) from upload\records.json (keys
-- "<key>/<Role>", `center` = where the mesh's box centre sits in the car frame), so the parts load by asset id and survive a save and a
-- play test. NOTHING IS UPLOADED here. LOCAL COPY cars2 only.
-- Changes against kit_from_meshes.lua (the improved cars' meshes are white everywhere; the old tool's meshes were vertex-coloured):
--   Trim      KitRole "Trim"      (KitCar paints it the row's `trim`; the old tool left Trim untagged and white)
--   Interior  KitRole "Interior"  (KitCar paints it the player's cabin colour, the row's `yoke` gives it Detail; it was untagged)
--   glass     several glass meshes, each its own transparency (Nightfall2: Glass 0.28 and GlassRoof 0.20), colour (24, 26, 30), no KitRole
--   no wheels (KitCar puts the Roadster's wheel at each of the row's `wheels`: upright, or laid flat on a hover row), no `lift`
-- Every part's MeshSize is checked against its record's `size` (0.02); "apply" refuses if any is off.
-- Set _G.KIT_MESHES2 = {
--   key = "Nightfall2",            the records' car key
--   name = "Nightfall",            the template to make (= the BodyKits row's `template`; the ids never change: players' saves hold them)
--   folder = "Bodies",             under ReplicatedStorage.RoadsterAssets (nil = "Bodies")
--   glass = { Glass = 0.28, GlassRoof = 0.2 } | 0.4,   the glass roles' transparency (a number = the one role "Glass")
--   colors = { Paint = {r,g,b}, Interior = {r,g,b} },   the template's own default colours (optional; the equipped look repaints them)
--   backup = "Nightfall_old_2026_11_23",               apply: the template standing there now moves to ServerStorage.CarTemplateBackups
--                                                      under this name first (refused if that name is taken there)
--   mode = "dry" | "apply" }
-- It runs in a thread: poll _G.KIT_MESHES2_RESULT (nil = running; then a table).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local cfg = _G.KIT_MESHES2
assert(type(cfg) == "table" and cfg.key and cfg.name and cfg.mode, "set _G.KIT_MESHES2")
local HS = game:GetService("HttpService")
local AS = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CH = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/"

local WHITE = Color3.new(1, 1, 1)
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local GLASS = Color3.fromRGB(24, 26, 30) -- the kit templates' glass (what the TINT item tints from)
local SHADOW_MIN = 1.5 -- parts whose largest side is under this cast no shadow (the optimize rule: no small shadows)
local OPAQUE = {
	{ role = "Paint", material = SMOOTH, color = Color3.fromRGB(160, 160, 160), kit = "Paint" },
	{ role = "Trim", material = SMOOTH, color = Color3.fromRGB(30, 31, 35), kit = "Trim" },
	{ role = "Accent", material = NEON, color = WHITE, kit = "Accent" },
	{ role = "Interior", material = SMOOTH, color = Color3.fromRGB(232, 226, 212), kit = "Interior" },
	{ role = "HeadLamp", material = NEON, color = WHITE, kit = "HeadLamp" },
	{ role = "TailLamp", material = NEON, color = WHITE, kit = "TailLamp" },
}
local KEEP = { Model = true, Part = true, MeshPart = true, Weld = true }

_G.KIT_MESHES2_RESULT = nil
task.spawn(function()
	local report = { key = cfg.key, name = cfg.name, mode = cfg.mode, parts = {}, problems = {} }
	local ok, err = pcall(function()
		local records = HS:JSONDecode(HS:GetAsync(BASE .. "upload/records.json?t=" .. os.clock(), true))
		local looks = table.clone(OPAQUE)
		local glass = if type(cfg.glass) == "table" then cfg.glass else { Glass = cfg.glass or 0.4 }
		local gk = {}
		for k in glass do gk[#gk + 1] = k end
		table.sort(gk)
		for _, k in gk do
			looks[#looks + 1] = { role = k, material = Enum.Material.Glass, color = GLASS, transparency = glass[k] }
		end
		for _, look in looks do
			assert(records[cfg.key .. "/" .. look.role], "no uploaded mesh for " .. cfg.key .. "/" .. look.role)
		end

		local out = Instance.new("Model")
		out.Name = cfg.name
		out:SetAttribute("Meshes", cfg.key .. " (upload\\records.json), round 6 2026-11-23")
		local root = Instance.new("Part")
		root.Name = "ChassisRoot"
		root.Size = Vector3.new(0.4, 0.4, 0.4)
		root.CFrame = CFrame.identity
		root.Transparency = 1
		root.Anchored = true
		root.CanCollide = false
		root.CanTouch = false
		root.CanQuery = false
		root.CastShadow = false
		root.TopSurface = Enum.SurfaceType.Smooth
		root.BottomSurface = Enum.SurfaceType.Smooth
		root.Parent = out
		out.PrimaryPart = root

		local colors = cfg.colors or {}
		local tris = 0
		for _, look in looks do
			local e = records[cfg.key .. "/" .. look.role]
			local okP, p = pcall(function()
				return AS:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. e.id), {
					CollisionFidelity = Enum.CollisionFidelity.Box, -- (it never collides: the cheapest collision data)
					RenderFidelity = Enum.RenderFidelity.Automatic,
				})
			end)
			assert(okP, "CreateMeshPartAsync " .. look.role .. " (" .. e.id .. "): " .. tostring(p))
			local want = Vector3.new(e.size[1], e.size[2], e.size[3])
			local d = p.MeshSize - want
			local off = math.max(math.abs(d.X), math.abs(d.Y), math.abs(d.Z))
			if off > 0.02 then
				table.insert(report.problems, string.format("%s MeshSize %s is not its record's %s", look.role, tostring(p.MeshSize), tostring(want)))
			end
			p.Name = look.role
			p.Material = look.material
			local rgb = colors[look.role]
			p.Color = if rgb then Color3.fromRGB(rgb[1], rgb[2], rgb[3]) else look.color
			p.Transparency = look.transparency or 0
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = math.max(p.Size.X, p.Size.Y, p.Size.Z) >= SHADOW_MIN and look.material ~= Enum.Material.Glass
			if look.kit then p:SetAttribute("KitRole", look.kit) end
			p.CFrame = CFrame.new(e.center[1], e.center[2], e.center[3])
			p.Parent = out
			local w = Instance.new("Weld")
			w.Part0 = root
			w.Part1 = p
			w.C0 = root.CFrame:ToObjectSpace(p.CFrame)
			w.Parent = p
			tris += e.tris
			table.insert(report.parts, string.format("%s id %d MeshSize %.3f x %.3f x %.3f (record within %.4f), %d tris, %s %s t %.2f%s", look.role, e.id,
				p.MeshSize.X, p.MeshSize.Y, p.MeshSize.Z, off, e.tris, look.material.Name, p.Color:ToHex(), p.Transparency,
				if look.kit then " KitRole " .. look.kit else ""))
		end
		for _, dd in out:GetDescendants() do
			assert(KEEP[dd.ClassName], "not whitelisted: " .. dd:GetFullName())
			assert(#dd:GetTags() == 0, "tagged: " .. dd:GetFullName())
		end
		out.WorldPivot = CFrame.identity
		local box, size = out:GetBoundingBox()
		report.tris = tris
		report.bounds = string.format("centre (%.3f, %.3f, %.3f) size (%.3f, %.3f, %.3f)", box.X, box.Y, box.Z, size.X, size.Y, size.Z)

		local assets = RS:FindFirstChild("RoadsterAssets")
		local bodies = assets and assets:FindFirstChild(cfg.folder or "Bodies")
		assert(bodies, "no RoadsterAssets." .. tostring(cfg.folder or "Bodies"))
		local old = bodies:FindFirstChild(cfg.name)
		report.replaces = if old then old:GetFullName() .. " (" .. #old:GetDescendants() .. " descendants)" else "nothing"
		if cfg.mode == "apply" then
			assert(#report.problems == 0, "problems: " .. table.concat(report.problems, "; "))
			local backups = SS:FindFirstChild("CarTemplateBackups")
			if old then
				assert(type(cfg.backup) == "string", "a template stands there: give `backup`")
				if not backups then
					backups = Instance.new("Folder")
					backups.Name = "CarTemplateBackups"
					backups.Parent = SS
				end
				assert(not backups:FindFirstChild(cfg.backup), "ServerStorage.CarTemplateBackups." .. cfg.backup .. " exists already")
			end
			CH:SetWaypoint("Before round6 template " .. cfg.name)
			if old then
				old.Name = cfg.backup
				old.Parent = backups
				report.backup = old:GetFullName()
			end
			out.Parent = bodies
			CH:SetWaypoint("round6 template " .. cfg.name)
			report.stored = out:GetFullName()
		else
			out:Destroy()
		end
	end)
	if not ok then report.error = tostring(err) end
	_G.KIT_MESHES2_RESULT = report
end)
return "started"
