-- hidebars1 (HIDEBARS 2026-11-24): the Lambro Solo seen from its row's eye, measured on the car AS THE GAME BUILDS IT (a fresh clone of
-- ReplicatedStorage.Shared: Visuals.createRoadster -> KitCar, default look, built detached) with first person ON (Visuals.setInteriorView:
-- whatever it hides is left out) or OFF. READ-ONLY. Every shown part of the built car is ray-tested: a MeshPart by its real mesh read back
-- by asset id (AssetService:CreateEditableMeshAsync, FixedSize, both faces), any other part as its box (an upper bound).
-- The picture = the game's first-person rest camera on a 16:9 screen: 100 degrees across (CameraController FP_HFOV), 67.7 high, yaw 0,
-- pitch _G.HB1_EYE.pitch (default -5). A 96 x 54 grid of rays from the eye:
--   per part: the share of the picture's UPPER half (and of the whole) its surface covers first
--   road share: the share of the WHOLE picture whose ray meets the road plane (y 0) within 400 studs before any part of the car
--   the nearest shown surface to the eye (26 directions, 1.5 long)
-- _G.HB1_EYE = { body = "Solo", inside = true | false, pitch = -5 }; returns the text.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local AS = game:GetService("AssetService")
local O = _G.HB1_EYE or {}
local BODY = O.body or "Solo"
_G.R6_MESHES = _G.R6_MESHES or {}
local function meshOf(id)
	local em = _G.R6_MESHES[id]
	if em == nil then
		local ok, r = pcall(function() return AS:CreateEditableMeshAsync(Content.fromUri(id), { FixedSize = true }) end)
		em = ok and r or false
		_G.R6_MESHES[id] = em
	end
	return em or nil
end
local box = SS:FindFirstChild("_HideBars1Eye")
if box then box:Destroy() end
box = RS.Shared:Clone()
box.Name = "_HideBars1Eye"
box.Parent = SS
local out = {}
local ok, err = pcall(function()
	local V, Config, BK = require(box.Visuals), require(box.Config), require(box.BodyKits)
	do
		local w = V.createRoadster(Instance.new("Folder"), Config.lookAttributes({}), Config)
		local t0 = os.clock()
		while os.clock() - t0 < 20 and not (V.ensureCabin() and V.ensureWheels()) do task.wait(0.25) end
		w:Destroy()
	end
	local eq = Config.lookAttributes({})
	eq.Body = BODY
	local holder = Instance.new("Folder")
	holder.Parent = box
	local v = V.createRoadster(holder, eq, Config)
	pcall(V.setInteriorView, v, O.inside ~= false)
	local root = v.PrimaryPart
	local function place(p)
		local seen = {}
		local function go(q)
			if q == root then return CFrame.identity end
			if seen[q] then return root.CFrame:ToObjectSpace(q.CFrame) end
			seen[q] = true
			for _, w in q:GetChildren() do
				if w:IsA("JointInstance") and w.Part1 == q and w.Part0 then return go(w.Part0) * w.C0 * w.C1:Inverse() end
			end
			return root.CFrame:ToObjectSpace(q.CFrame)
		end
		return go(p)
	end
	local P, hiddenNames, unread = {}, {}, {}
	for _, d in v:GetDescendants() do
		if d:IsA("BasePart") and d ~= root then
			if d.Transparency >= 1 then
				hiddenNames[d.Name] = (hiddenNames[d.Name] or 0) + 1
			else
				local c = place(d)
				local em = d:IsA("MeshPart") and d.MeshId ~= "" and meshOf(d.MeshId)
				if d:IsA("MeshPart") and d.MeshId ~= "" and not em then unread[#unread + 1] = d.Name end
				local ms = if d:IsA("MeshPart") then d.MeshSize else d.Size
				P[#P + 1] = { name = d.Name, c = c, em = em or nil, sc = if em then Vector3.new(d.Size.X / ms.X, d.Size.Y / ms.Y, d.Size.Z / ms.Z) else nil, h = d.Size / 2 }
			end
		end
	end
	local function rayBox(o, dir, e)
		local lo, ld = e.c:PointToObjectSpace(o), e.c:VectorToObjectSpace(dir)
		local tmin, tmax = 0, 1
		for _, ax in { "X", "Y", "Z" } do
			local oo, dd, hh = lo[ax], ld[ax], e.h[ax]
			if math.abs(dd) < 1e-9 then
				if math.abs(oo) > hh then return nil end
			else
				local t1, t2 = (-hh - oo) / dd, (hh - oo) / dd
				if t1 > t2 then t1, t2 = t2, t1 end
				tmin, tmax = math.max(tmin, t1), math.min(tmax, t2)
				if tmin > tmax then return nil end
			end
		end
		return tmin * dir.Magnitude
	end
	local function first(o, dir)
		local best, who = math.huge, nil
		for _, e in P do
			local d
			if e.em then
				local _, pt = e.em:RaycastLocal(e.c:PointToObjectSpace(o) / e.sc, e.c:VectorToObjectSpace(dir) / e.sc)
				if pt then d = (e.c:PointToWorldSpace(pt * e.sc) - o).Magnitude end
			else
				d = rayBox(o, dir, e)
			end
			if d and d < best then best, who = d, e.name end
		end
		return if who then best else nil, who
	end
	local row = BK.Rows[BODY]
	local eye = row.eye
	local pitch = math.rad(O.pitch or -5)
	local cam = CFrame.new(eye) * CFrame.Angles(pitch, 0, 0)
	local tx = math.tan(math.rad(50))
	local ty = tx * 9 / 16
	local NX, NY = 96, 54
	local upper, whole, road = {}, {}, 0
	local nUpper, nWhole = 0, 0
	for j = 0, NY - 1 do
		local v2 = 1 - (j + 0.5) / NY * 2 -- +1 top .. -1 bottom
		for i = 0, NX - 1 do
			local u = (i + 0.5) / NX * 2 - 1
			local dir = cam:VectorToWorldSpace(Vector3.new(u * tx, v2 * ty, -1).Unit)
			local d, who = first(eye, dir * 60)
			nWhole += 1
			if v2 > 0 then nUpper += 1 end
			if who then
				whole[who] = (whole[who] or 0) + 1
				if v2 > 0 then upper[who] = (upper[who] or 0) + 1 end
			elseif dir.Y < 0 then
				local t = -eye.Y / dir.Y
				if t < 400 then road += 1 end
			end
		end
	end
	local function share(t, n)
		local rows = {}
		for k, c in t do rows[#rows + 1] = { k, c / n } end
		table.sort(rows, function(a, b) return a[2] > b[2] end)
		local s = {}
		for _, r in rows do s[#s + 1] = string.format("%s %.3f", r[1], r[2]) end
		return table.concat(s, ", ")
	end
	local least, lw = math.huge, ""
	for dx = -1, 1 do for dy = -1, 1 do for dz = -1, 1 do
		if dx ~= 0 or dy ~= 0 or dz ~= 0 then
			local d, w = first(eye, Vector3.new(dx, dy, dz).Unit * 1.5)
			if d and d < least then least, lw = d, w end
		end
	end end end
	local hid = {}
	for k, n in hiddenNames do hid[#hid + 1] = k .. " " .. n end
	table.sort(hid)
	out[#out + 1] = string.format("%s from the eye %s, first person %s, pitch %d, 16:9 100 x 67.7 degrees, %d x %d rays; parts not shown [%s]; meshes unreadable [%s]",
		BODY, tostring(eye), tostring(O.inside ~= false), O.pitch or -5, NX, NY, table.concat(hid, ", "), table.concat(unread, ", "))
	out[#out + 1] = "  the picture's UPPER half covered by: " .. (if next(upper) then share(upper, nUpper) else "nothing")
	out[#out + 1] = "  the WHOLE picture covered by: " .. share(whole, nWhole)
	out[#out + 1] = string.format("  road share (rays meeting y 0 within 400 before the car) %.3f", road / nWhole)
	out[#out + 1] = string.format("  the nearest shown surface to the eye %s (%s)", if least < math.huge then string.format("%.3f", least) else "none within 1.5", lw)
end)
pcall(function() box:Destroy() end)
local text = (if ok then "" else "ERROR " .. tostring(err) .. "\n") .. table.concat(out, "\n")
_G.HB1_EYE_TEXT = text
return text
