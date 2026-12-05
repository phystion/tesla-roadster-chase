-- s1_rayscan.lua (coordinator, 2026-11-24): which way does each store prop face? No viewport needed.
-- Each prop is cloned far up in the sky with CanQuery on (a lone mesh is made again with precise collision), and a grid
-- of rays is cast at it from its four sides and from above: the depth maps go to stage_readback/S1Scan_<name>.lua as
-- JSON. Everything it makes is destroyed. Edit mode only.
local AS = game:GetService("AssetService")
local SS = game:GetService("ServerStorage")
local HS = game:GetService("HttpService")
local N = 56
local PROPS = {
	Shelf = { "ToolboxProps", "StoreIntake", "Shelf" },
	Desk02 = { "ToolboxProps", "StoreIntake", "Desk02" },
	DisplayCase = { "ToolboxProps", "StoreIntake", "DisplayCase" },
	ChipsShelf = { "ToolboxProps", "StoreIntake", "ChipsShelf" },
	SlotMachineA = { "ToolboxProps", "StoreIntake", "SlotMachineA" },
	SkiRackA = { "ToolboxProps", "StoreIntake", "SkiRackA" },
	CurvedTV = { "ToolboxProps", "StoreIntake", "CurvedTV" },
	CafeCounter = { "ToolboxProps", "CafeCounter" },
	FishCrates = { "ToolboxProps", "FishCrates" },
	Fridge = { "MXKitIntake", "MXExport_House", "Fridge" },
	Flashlight2 = { "ToolboxProps", "StoreIntake", "Flashlight2" },
	SupermarketShelfA = { "ToolboxProps", "StoreIntake", "SupermarketShelfA" },
	RegisterMesh = { "ToolboxProps", "StoreIntake", "RegisterMesh" },
	ToyRobot = { "ToolboxProps", "StoreIntake", "ToyRobot" }, -- S4, 2026-11-25
	ToolCabinet = { "ToolboxProps", "StoreIntake", "ToolCabinet" },
	HotAirBalloon = { "ToolboxProps", "StoreIntake", "HotAirBalloon" },
}
local only = _G.S1SCAN_ONLY
_G.S1SCAN_ONLY = nil
task.spawn(function()
	local folder = Instance.new("Folder")
	folder.Name = "S1ScanTemp"
	folder.Parent = workspace
	local log = {}
	local i = 0
	for name, path in PROPS do
		if only and not only[name] then
			continue
		end
		i += 1
		local ok, err = pcall(function()
			local src = SS
			for _, k in path do
				src = src[k]
			end
			local clone = src:Clone()
			local parts = {}
			for _, d in clone:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(parts, d)
				elseif d:IsA("LuaSourceContainer") then
					d:Destroy()
				end
			end
			if clone:IsA("BasePart") then
				table.insert(parts, clone)
			end
			local precise = "default"
			if #parts == 1 and parts[1]:IsA("MeshPart") then
				local p = parts[1]
				local okp, np = pcall(function()
					return AS:CreateMeshPartAsync(p.MeshContent, { CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition })
				end)
				if okp and np then
					np.Size = p.Size
					np.CFrame = p.CFrame
					np.Name = p.Name
					np.Anchored = true
					np.Parent = p.Parent
					p:Destroy()
					parts[1] = np
					precise = "precise"
				else
					precise = "default (" .. tostring(np) .. ")"
				end
			end
			for _, p in parts do
				p.Anchored = true
				p.CanQuery = true
				p.CanCollide = true
			end
			local holder = Instance.new("Model")
			holder.Name = name
			clone.Parent = holder
			holder.Parent = folder
			local cf0, size0 = holder:GetBoundingBox()
			holder:PivotTo(holder:GetPivot() + (Vector3.new(i * 400, 6000, 0) - cf0.Position))
			task.wait(1.5)
			-- the box in WORLD axes
			local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
			for _, p in parts do
				local c, s = p.CFrame, p.Size / 2
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							local w = c * Vector3.new(s.X * sx, s.Y * sy, s.Z * sz)
							lo = lo:Min(w)
							hi = hi:Max(w)
						end
					end
				end
			end
			local mid, size = (lo + hi) / 2, hi - lo
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Include
			rp.FilterDescendantsInstances = { holder }
			local views = {}
			-- each view: origin plane = a face of the box pushed out 2, rays go inward; a / b = the image's axes
			local function scan(key, dir, a, b)
				local ext = math.abs(dir:Dot(size)) + 4
				local wa, wb = math.abs(a:Dot(size)), math.abs(b:Dot(size))
				local rows = {}
				for r = 0, N - 1 do
					local row = table.create(N)
					for c = 0, N - 1 do
						local o = mid - dir * (ext / 2) + a * ((c + 0.5) / N - 0.5) * wa + b * (0.5 - (r + 0.5) / N) * wb
						local hit = workspace:Raycast(o, dir * ext, rp)
						row[c + 1] = if hit then math.floor((hit.Position - o).Magnitude / ext * 250 + 0.5) else -1
					end
					rows[r + 1] = row
				end
				views[key] = { w = wa, h = wb, rows = rows }
			end
			local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
			scan("from -Z (looking +Z)", Z, -X, Y) -- a camera at -Z sees +X on its left... image right = -X? (camera right = dir x up)
			scan("from +Z (looking -Z)", -Z, X, Y)
			scan("from -X (looking +X)", X, Z, Y)
			scan("from +X (looking -X)", -X, -Z, Y)
			scan("from above (image up = -Z, right = +X)", -Y, X, -Z)
			local body = HS:JSONEncode({ name = name, size = { size.X, size.Y, size.Z }, parts = #parts, fidelity = precise, n = N, views = views })
			HS:PostAsync("http://127.0.0.1:58763/save/S1Scan_" .. name, body, Enum.HttpContentType.TextPlain, false)
			table.insert(log, name .. ": " .. #parts .. " parts, " .. precise .. ", " .. string.format("%.2f x %.2f x %.2f", size.X, size.Y, size.Z))
			holder:Destroy()
		end)
		if not ok then
			table.insert(log, name .. ": FAILED " .. tostring(err))
		end
	end
	folder:Destroy()
	pcall(function()
		HS:PostAsync("http://127.0.0.1:58763/save/S1Scan_done", table.concat(log, "\n"), Enum.HttpContentType.TextPlain, false)
	end)
end)
return "started"
