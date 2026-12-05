-- HIDEBARS 2026-11-24, section 13 of hidebars1's kit_systems_check.lua (spliced in by hidebars1\tools\make_checks.py; never run alone).
-- The Lambro Solo's canopy frame as its own template part, hidden in first person (user: "Yes, hide bars"):
--   a. the templates: HideInside is on ONE part of RoadsterAssets, Bodies.Solo.CanopyFrame (true, Solo3/Frame's id), and the Solo's
--      Interior is Solo3/Interior's id; no other template part carries the attribute
--   b. every real kit row built from NEW: first person (Visuals.setInteriorView(car, true), twice, then an animate step) hides exactly the
--      TEMPLATE parts that are Glass or carry HideInside and changes nothing else (KitCar's own centre screen has a Glass face and stays
--      shown, as before); out of it (false) every part has its own transparency again;
--      only the Solo has a HideInside part
--   c. the Solo built from the NEW template = the Solo built from the backup made before the split (CarTemplateBackups.
--      Solo_before_frame_split_2026_11_24, put for the build in a temporary RoadsterAssets._HB1Backup and removed after), every census row
--      but those of the Interior / CanopyFrame parts and their welds; the new Interior + CanopyFrame together fill the old Interior's box
--      (0.002) with its look (colour, material, transparency, reflectance, shadow, collision / query / touch)
local function hidebarsSection(N, Config, check, note, placer, census, sameCensus)
	local RS = game:GetService("ReplicatedStorage")
	local SS = game:GetService("ServerStorage")
	local HS = game:GetService("HttpService")
	local NB = N.BodyKits
	local records = HS:JSONDecode(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/upload/records.json?t=" .. os.clock(), true))
	local function look(id)
		local a = Config.lookAttributes({})
		a.Body = id
		return a
	end
	-- a. the templates
	do
		local marked = {}
		for _, d in RS.RoadsterAssets:GetDescendants() do
			if d:GetAttribute("HideInside") ~= nil then
				table.insert(marked, d:GetFullName() .. "=" .. tostring(d:GetAttribute("HideInside")))
			end
		end
		table.sort(marked)
		local solo = RS.RoadsterAssets.Bodies.Solo
		local fr, int = solo:FindFirstChild("CanopyFrame"), solo:FindFirstChild("Interior")
		local wantF = "rbxassetid://" .. tostring(records["Solo3/Frame"].id)
		local wantI = "rbxassetid://" .. tostring(records["Solo3/Interior"].id)
		check(#marked == 1 and marked[1] == "ReplicatedStorage.RoadsterAssets.Bodies.Solo.CanopyFrame=true" and fr and fr:IsA("MeshPart")
			and fr.MeshId == wantF and int and int:IsA("MeshPart") and int.MeshId == wantI,
			string.format("13a. HideInside in RoadsterAssets only on [%s]; Solo CanopyFrame %s (Solo3/Frame %s), Interior %s (Solo3/Interior %s)",
				table.concat(marked, ", "), tostring(fr and fr.MeshId), wantF, tostring(int and int.MeshId), wantI))
	end
	-- b. first person on every real kit row
	do
		local withMark = {}
		for id, row in NB.Rows do
			if row.module == "KitCar" and string.sub(id, 1, 2) ~= "__" then
				local okB, v = pcall(N.Visuals.createRoadster, N.cars, look(id), Config)
				if not okB then
					check(false, "13b. " .. id .. " builds: " .. tostring(v))
					continue
				end
				-- (only the TEMPLATE's parts: KitCar's own pieces, e.g. the centre screen's Glass face, are built after the glass is collected and
				-- stay shown in first person, as before this round)
				local fromTpl = {}
				local tpl = RS.RoadsterAssets:FindFirstChild(row.folder or "Bodies")
				tpl = tpl and tpl:FindFirstChild(row.template)
				for _, d in (if tpl then tpl:GetDescendants() else {}) do
					if d:IsA("BasePart") then
						fromTpl[d.Name] = true
					end
				end
				local before, want = {}, {}
				for _, d in v:GetDescendants() do
					if d:IsA("BasePart") then
						before[d] = d.Transparency
						if fromTpl[d.Name] and (d.Material == Enum.Material.Glass or d:GetAttribute("HideInside") == true) then
							want[d] = true
						end
						if d:GetAttribute("HideInside") == true then
							table.insert(withMark, id .. "." .. d.Name)
						end
					end
				end
				N.Visuals.setInteriorView(v, true)
				N.Visuals.setInteriorView(v, true)
				pcall(N.Visuals.animate, v, 1 / 60, { speed = 20, steer = 0.3 })
				local hidden, missed, wrong = {}, {}, {}
				for d, t in before do
					if want[d] then
						if d.Transparency == 1 then
							table.insert(hidden, d.Name)
						else
							table.insert(missed, d.Name)
						end
					elseif d.Transparency ~= t then
						table.insert(wrong, d.Name)
					end
				end
				N.Visuals.setInteriorView(v, false)
				local notBack = {}
				for d, t in before do
					if d.Transparency ~= t then
						table.insert(notBack, d.Name)
					end
				end
				table.sort(hidden)
				check(#missed == 0 and #wrong == 0 and #notBack == 0,
					string.format("13b. %s first person hides [%s] (every Glass / HideInside part of the template; nothing else changes)%s%s; out of it every part's own transparency again%s", id,
						table.concat(hidden, ", "), if #missed > 0 then "; NOT HIDDEN " .. table.concat(missed, ", ") else "",
						if #wrong > 0 then "; ALSO CHANGED " .. table.concat(wrong, ", ") else "",
						if #notBack > 0 then "; NOT BACK " .. table.concat(notBack, ", ") else ""))
				v:Destroy()
			end
		end
		table.sort(withMark)
		check(#withMark == 1 and withMark[1] == "Solo.CanopyFrame", "13b. built cars with a HideInside part: [" .. table.concat(withMark, ", ") .. "] (only the Solo's frame)")
	end
	-- c. the Solo from the backup made before the split
	do
		local backup = SS:FindFirstChild("CarTemplateBackups") and SS.CarTemplateBackups:FindFirstChild("Solo_before_frame_split_2026_11_24")
		if not backup then
			check(false, "13c. no ServerStorage.CarTemplateBackups.Solo_before_frame_split_2026_11_24")
			return
		end
		local tmp = RS.RoadsterAssets:FindFirstChild("_HB1Backup")
		if tmp then
			tmp:Destroy()
		end
		tmp = Instance.new("Folder")
		tmp.Name = "_HB1Backup"
		local c = backup:Clone()
		c.Name = "Solo"
		c:SetAttribute("BackupOf", nil)
		c.Parent = tmp
		tmp.Parent = RS.RoadsterAssets
		local okC, err = pcall(function()
			local row = NB.Rows.Solo
			local oldRow = table.clone(row)
			oldRow.folder = "_HB1Backup"
			local vNew = N.Visuals.createRoadster(N.cars, look("Solo"), Config)
			NB.Rows.Solo = oldRow
			local okO, vOld = pcall(N.Visuals.createRoadster, N.cars, look("Solo"), Config)
			NB.Rows.Solo = row
			assert(okO, tostring(vOld))
			local SPLIT = { Interior = true, CanopyFrame = true }
			local function rows(v)
				local r = {}
				for _, s in census(v) do
					local name, parent = string.match(s, "^%S+ (%S+) < (%S+)")
					if not (SPLIT[name] or SPLIT[parent]) then
						r[#r + 1] = s
					end
				end
				table.sort(r)
				return r
			end
			sameCensus(rows(vOld), rows(vNew), "13c. the Solo from the backup (\"BASE\") and from the split template (\"NEW\"), every census row but the Interior / CanopyFrame parts and their welds (sorted)")
			-- the two new parts fill the old Interior's box with its look
			local function box(v, names)
				local place = placer()
				local root = v.PrimaryPart
				local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
				local parts = {}
				for _, d in v:GetDescendants() do
					if d:IsA("BasePart") and names[d.Name] then
						table.insert(parts, d)
						local cf = root.CFrame:ToObjectSpace(place(d))
						local h = d.Size / 2
						for _, sx in { -1, 1 } do
							for _, sy in { -1, 1 } do
								for _, sz in { -1, 1 } do
									local q = cf * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)
									lo, hi = lo:Min(q), hi:Max(q)
								end
							end
						end
					end
				end
				return lo, hi, parts
			end
			local loO, hiO, pO = box(vOld, { Interior = true })
			local loN, hiN, pN = box(vNew, SPLIT)
			local off = math.max((loO - loN).Magnitude, (hiO - hiN).Magnitude)
			local LOOK = { "Color", "Material", "Transparency", "Reflectance", "CastShadow", "CanCollide", "CanQuery", "CanTouch" }
			local differ = {}
			for _, p in pN do
				for _, k in LOOK do
					if pO[1] and p[k] ~= pO[1][k] then
						table.insert(differ, p.Name .. "." .. k)
					end
				end
			end
			check(#pO == 1 and #pN == 2 and off < 0.002 and #differ == 0,
				string.format("13c. the built Solo's Interior + CanopyFrame (%d parts) fill the old Interior's box (%d part): %s .. %s against %s .. %s, off %.4f; look differs [%s]",
					#pN, #pO, tostring(loN), tostring(hiN), tostring(loO), tostring(hiO), off, table.concat(differ, ", ")))
			vOld:Destroy()
			vNew:Destroy()
		end)
		tmp:Destroy()
		if not okC then
			check(false, "13c. ERROR " .. tostring(err))
		end
		check(RS.RoadsterAssets:FindFirstChild("_HB1Backup") == nil, "13c. the temporary RoadsterAssets._HB1Backup removed")
	end
end
