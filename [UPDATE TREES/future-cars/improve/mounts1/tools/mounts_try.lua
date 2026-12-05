-- mounts1 (MOUNTS 2026-11-24): builds a car THE GAME'S WAY (a fresh clone of ReplicatedStorage.Shared: Visuals.createRoadster -> KitCar,
-- the shop's look) with a candidate `wing` / `plate` written into the clone's row (nothing pushed), and measures the built wing and plate
-- against the template's REAL meshes (mounts_lib.lua: rays across each part's box, both faces). READ-ONLY for the place: the clone lives
-- in ServerStorage._Mounts1 (`_G.MNT_TRY = { clean = true }` deletes it) and every car is built detached.
--   _G.MNT_TRY = { body = "Solo", wing = { at, normal?, width? } | false | nil (the row's), plate = { at, normal? } | false | nil,
--                  items = { "Sport", ... }? (nil = every shop WING item + the Admin wing), keep = true? (leave the last car in _G.MNT_TRY_CAR) }
-- For every wing item, stowed (Visuals.poseWingAt 0) and raised (1): every SHOWN Wing* part (not the hinge) as an oriented box (a
-- WedgePart as its wedge): how deep any car surface reaches into it (0 = clear); the posts (WingUpright, whose feet go 0.19 into the deck
-- by design) are listed apart with the deck straight under each foot; the Admin wing (fixed) stands as built. The plate: LicensePlate's
-- box, its face against the surface behind it (9 x 5 rays along its normal), seen from straight behind.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local O = _G.MNT_TRY or {}
if O.clean then
	local f = SS:FindFirstChild("_Mounts1")
	if f then f:Destroy() end
	_G.MNT_TRY_MODS = nil
	return "removed ServerStorage._Mounts1"
end
local mk = _G.MNT_LIB or loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/improve/mounts1/tools/mounts_lib.lua?x=" .. os.clock(), true))()
_G.MNT_LIB = mk
local mods = _G.MNT_TRY_MODS
if not (mods and mods.folder and mods.folder.Parent) then
	local f = SS:FindFirstChild("_Mounts1")
	if f then f:Destroy() end
	f = RS.Shared:Clone()
	f.Name = "_Mounts1"
	f.Parent = SS
	mods = { folder = f, Visuals = require(f.Visuals), BodyKits = require(f.BodyKits), Config = require(f.Config) }
	local w = mods.Visuals.createRoadster(Instance.new("Folder"), mods.Config.lookAttributes({}), mods.Config)
	local t0 = os.clock()
	while os.clock() - t0 < 20 and not (mods.Visuals.ensureCabin() and mods.Visuals.ensureWheels()) do task.wait(0.25) end
	w:Destroy()
	_G.MNT_TRY_MODS = mods
end
local V, BK, Config = mods.Visuals, mods.BodyKits, mods.Config
local body = O.body
local L = mk(body)
local base = BK.Rows[body]
_G.MNT_BASE_ROWS = _G.MNT_BASE_ROWS or {}
_G.MNT_BASE_ROWS[body] = _G.MNT_BASE_ROWS[body] or base
base = _G.MNT_BASE_ROWS[body]
local row = table.clone(base)
if O.wing ~= nil then row.wing = O.wing or nil end
if O.plate ~= nil then row.plate = O.plate or nil end
BK.Rows[body] = row
local items = O.items
if not items then
	items = {}
	for _, it in Config.Cosmetics.Wing do
		if it.id ~= "None" then table.insert(items, it.id) end
	end
end
local function place(p, root)
	local seen = {}
	local function go(q)
		if q == root then return root.CFrame end
		if seen[q] then return q.CFrame end
		seen[q] = true
		for _, w in q:GetChildren() do
			if w:IsA("JointInstance") and w.Part1 == q and w.Part0 then
				return go(w.Part0) * w.C0 * w.C1:Inverse()
			end
		end
		return q.CFrame
	end
	return root.CFrame:ToObjectSpace(go(p))
end
-- the wedge's depth test: a WedgePart fills y <= the slope from (y -hy, z -hz) to (y +hy, z +hz) of its box
local function inPart(names, cf, part)
	local size = part.Size
	if not part:IsA("WedgePart") then
		return L.inBox(names, cf, size)
	end
	-- sample the box's rays, keep the hits inside the wedge, depth = min(box depth, distance to the slope)
	local h = size / 2
	local nrm = Vector3.new(0, 2 * h.Z, -2 * h.Y).Unit
	local deep, who = 0, ""
	local n = 7
	for _, A in { { cf.XVector, h.X, "Y", "Z", "X" }, { cf.YVector, h.Y, "X", "Z", "Y" }, { cf.ZVector, h.Z, "X", "Y", "Z" } } do
		for i = 0, n - 1 do
			for j = 0, n - 1 do
				local u, v = (i / (n - 1)) * 2 - 1, (j / (n - 1)) * 2 - 1
				local lp = { X = 0, Y = 0, Z = 0 }
				lp[A[3]] = u * h[A[3]] * 0.999
				lp[A[4]] = v * h[A[4]] * 0.999
				lp[A[5]] = -A[2]
				local o = cf * Vector3.new(lp.X, lp.Y, lp.Z)
				local dir = A[1] * (2 * A[2])
				local travelled, tot, oo = 0, dir.Magnitude, o
				for _ = 1, 12 do
					local d, w, p = L.first(names, oo, dir.Unit * (tot - travelled))
					if not d then break end
					local l = cf:PointToObjectSpace(p)
					local slope = -(nrm:Dot(l - Vector3.new(0, -h.Y, -h.Z)))
					local dep = math.min(h.X - math.abs(l.X), h.Y - math.abs(l.Y), h.Z - math.abs(l.Z), slope)
					if dep > deep then deep, who = dep, w end
					travelled += d + 1e-3
					if travelled >= tot then break end
					oo = p + dir.Unit * 1e-3
				end
			end
		end
	end
	return deep, who
end
local out = { string.format("%s: wing %s, plate %s", body, if row.wing then string.format("at %s normal %s width %s", tostring(row.wing.at), tostring(row.wing.normal), tostring(row.wing.width)) else "none",
	if row.plate then string.format("at %s normal %s", tostring(row.plate.at), tostring(row.plate.normal)) else "none") }
local summary = { worstPart = 0, worstWho = "", posts = {} }
local holder = Instance.new("Folder")
holder.Parent = mods.folder
local ok, err = pcall(function()
	if row.wing then
		for _, id in items do
			local eq = Config.lookAttributes({ Wing = id })
			eq.Body = body
			local v = V.createRoadster(holder, eq, Config)
			local root = v.PrimaryPart
			for _, pose in { 0, 1 } do
				pcall(V.poseWingAt, v, pose)
				local worst, wWho, wPart, shown, postRows = 0, "", "", 0, {}
				local feet = {} -- [side] = the lowest point of that side's posts (the deck wing's WingUpright, the Admin wing's WingAdminNeck)
				for _, d in v:GetDescendants() do
					if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Wing" and d.Name ~= "WingHinge" and d.Transparency < 1 then
						shown += 1
						local cf = place(d, root)
						if d.Name == "WingUpright" or d.Name == "WingAdminNeck" then
							-- a post (its foot goes into the deck by design): its lowest point, kept per side
							local h = d.Size / 2
							local low, lp = math.huge, nil
							for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
								local p = cf * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)
								if p.Y < low then low, lp = p.Y, p end
							end end end
							local side = if cf.X < 0 then -1 else 1
							if not feet[side] or lp.Y < feet[side].Y then feet[side] = lp end
						else
							local dep, who = inPart(L.names, cf, d)
							if dep > worst then worst, wWho, wPart = dep, who, d.Name end
						end
					end
				end
				for _, side in { -1, 1 } do
					local lp = feet[side]
					if lp then
						local deck, dWho = L.down(lp.X, lp.Z, L.names)
						postRows[#postRows + 1] = string.format("foot (%.2f, %.3f, %.2f) deck %s %s", lp.X, lp.Y, lp.Z, if deck then string.format("%.3f", deck) else "none",
							if deck then string.format("(foot %.3f %s it, %s)", math.abs(deck - lp.Y), if lp.Y < deck then "into" else "OVER", dWho) else "")
						summary.posts[#summary.posts + 1] = { id = id, pose = pose, foot = lp.Y, deck = deck, who = dWho }
					end
				end
				pcall(V.poseWingAt, v, nil)
				local fixed = v:GetAttribute("Wing")
				out[#out + 1] = string.format("  %s %s (Wing %s): %d shown Wing parts; the deepest any car surface reaches into one %.3f (%s in %s)%s",
					id, if pose == 0 then "stowed" else "raised", tostring(fixed), shown, worst, wWho, wPart,
					if #postRows > 0 then "; posts: " .. table.concat(postRows, "; ") else "")
				if worst > summary.worstPart then summary.worstPart, summary.worstWho = worst, id .. " " .. (if pose == 0 then "stowed" else "raised") .. " " .. wPart .. " in " .. wWho end
				if fixed and fixed ~= "Track" and fixed ~= "None" then break end -- (an event's fixed wing has one pose)
			end
			if O.keep and id == (O.keepItem or "Sport") then
				_G.MNT_TRY_CAR = v
			else
				v:Destroy()
			end
		end
	end
	if row.plate then
		local eq = Config.lookAttributes({})
		eq.Body = body
		local v = V.createRoadster(holder, eq, Config)
		local root = v.PrimaryPart
		pcall(V.setPlate, v, "PLAYER", false)
		local lp = v:FindFirstChild("LicensePlate", true)
		if not lp then
			out[#out + 1] = "  plate: NO LicensePlate built"
		else
			local cf = place(lp, root)
			local dep, who = L.inBox(L.names, cf, lp.Size)
			-- its back face against the surface: 9 x 5 rays along -X (the plate's X = its outward normal)
			local devMin, devMax, gaps, offBody, hidden = math.huge, -math.huge, 0, {}, 0
			local hx = lp.Size.X / 2
			for i = -4, 4 do
				for j = -2, 2 do
					local q = cf * Vector3.new(-hx, j / 2 * lp.Size.Y / 2 * 0.98, i / 4 * lp.Size.Z / 2 * 0.98)
					local n = cf.XVector
					local d, w = L.first(L.names, q + n * 0.5, -n * 1.0)
					if not d then gaps += 1 else
						local dev = 0.5 - d -- + = the surface in front of the plate's back (sunk), - = behind it (floating)
						devMin, devMax = math.min(devMin, dev), math.max(devMax, dev)
						if w ~= "Paint" and w ~= "Trim" and w ~= "Interior" and w ~= "CabinTrim" then offBody[w] = (offBody[w] or 0) + 1 end
					end
					local front = cf * Vector3.new(hx + 0.002, j / 2 * lp.Size.Y / 2 * 0.98, i / 4 * lp.Size.Z / 2 * 0.98)
					if L.first(L.names, front, Vector3.new(0, 0, 30)) then hidden += 1 end
				end
			end
			local ob = {}
			for k, c in offBody do ob[#ob + 1] = k .. " " .. c end
			local texts = {}
			for _, t in lp:GetDescendants() do
				if t:IsA("TextLabel") then texts[#texts + 1] = t.Text end
			end
			out[#out + 1] = string.format("  plate: LicensePlate %.3f x %.3f x %.3f at (%.3f, %.3f, %.4f), normal (%.3f, %.3f, %.3f); a car surface reaches %.3f into its box (%s); its back against the body %+.3f .. %+.3f (+ = sunk, - = floating), gaps %d, not body [%s]; front points hidden from straight behind %d of 45; texts [%s]",
				lp.Size.X, lp.Size.Y, lp.Size.Z, cf.X, cf.Y, cf.Z, cf.XVector.X, cf.XVector.Y, cf.XVector.Z, dep, who, if devMin < math.huge then devMin else 0,
				if devMax > -math.huge then devMax else 0, gaps, table.concat(ob, ", "), hidden, table.concat(texts, " | "))
			summary.plate = { dep = dep, devMin = devMin, devMax = devMax, gaps = gaps, hidden = hidden }
		end
		v:Destroy()
	end
end)
BK.Rows[body] = base
holder:Destroy()
out[#out + 1] = string.format("SUMMARY: the deepest into a wing part (not a post) %.3f (%s)", summary.worstPart, summary.worstWho)
_G.MNT_TRY_SUMMARY = summary
return (if ok then "" else "ERROR " .. tostring(err) .. "\n") .. table.concat(out, "\n")
