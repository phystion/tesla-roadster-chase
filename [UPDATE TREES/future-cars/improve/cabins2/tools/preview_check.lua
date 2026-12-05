-- round 2 (improve\BRIEF_Round2.md, part B.5): measures the cars stand_cars.lua stood in cars2's Workspace.CarPreview (LOCAL COPY only).
-- Needs _G.R2_STAND (stand_cars.lua) and, for a preview car, _G.R2_MESHES (build_preview_templates.lua) from this Studio session; a real
-- car's geometry is read back from its uploaded meshes. Read-only: changes nothing.
-- Every number is in the car's own frame (wheels / road on y = 0, -Z = the nose, +X = the car's right). Mesh geometry is read from the
-- EditableMeshes the templates were made of (RaycastLocal and vertex positions): the MeshParts' own collision is a box.
-- Which cars: _G.R2_CHECK_CARS = { "Nightfall", ... } (nil = every car stand_cars.lua stood this session). Each car is checked with its
-- own module copies (stand_cars.lua's _G.R2_STAND.cars[name]).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
-- (cyclone1, CABIN 2026-11-24: the Cyclone stood by cyclone1\tools\stand_cyclone.lua; its copies are named in c.labels)
-- (cabins2, CABIN2 2026-11-24: the Devlo / Solo stood by cabins2\tools\stand_cabins2.lua)
local S = _G.CAB2_STAND
assert(S, "run cabins2\\tools\\stand_cabins2.lua first")
local RS = game:GetService("ReplicatedStorage")
local out, fails, passes = {}, 0, 0
local function check(ok, msg)
	if ok then passes += 1 else fails += 1 end
	out[#out + 1] = (if ok then "ok   " else "FAIL ") .. msg
end
local function note(msg)
	out[#out + 1] = "     " .. msg
end

-- per car: { role = { em = EditableMesh, c = the part's centre in the car frame } }, and its roles: every one, the opaque ones, the glass
-- ones (a car may have more than one glass mesh: round 5's Nightfall has Glass and GlassRoof)
-- (round 6: a car whose template is in RoadsterAssets.Bodies has uploaded meshes: their geometry is read back from Roblox by asset id with
-- AssetService:CreateEditableMeshAsync, read-only, kept in _G.R6_MESHES; a preview's comes from build_preview_templates.lua's _G.R2_MESHES)
local AS = game:GetService("AssetService")
_G.R6_MESHES = _G.R6_MESHES or {}
local function meshes(row)
	local t, all, opaque, glass = {}, {}, {}, {}
	local folder = row.folder or "Bodies"
	local tpl = RS.RoadsterAssets[folder][row.template]
	for _, part in tpl:GetChildren() do
		if part:IsA("MeshPart") then
			local em
			if folder == "BodiesPreview" then
				em = _G.R2_MESHES[row.template][part.Name]
			else
				local key = part.MeshId
				em = _G.R6_MESHES[key]
				if not em then
					em = AS:CreateEditableMeshAsync(Content.fromUri(key), { FixedSize = true })
					_G.R6_MESHES[key] = em
				end
			end
			assert(em, "no geometry for " .. tpl:GetFullName() .. "." .. part.Name)
			t[part.Name] = { em = em, c = part.Position }
			all[#all + 1] = part.Name
			if part.Material == Enum.Material.Glass then glass[#glass + 1] = part.Name else opaque[#opaque + 1] = part.Name end
		end
	end
	table.sort(all)
	table.sort(opaque)
	table.sort(glass)
	return t, all, opaque, glass
end
-- the highest / first hit of a ray (car frame) on the given roles; returns y-distance along dir and the role
local function cast(M, roles, origin, dir)
	local best, bestRole, bestPt = math.huge, nil, nil
	for _, role in roles do
		local m = M[role]
		-- (RaycastLocal returns face id, point, barycentric; the direction's length is the ray's reach)
		local _, pt = m.em:RaycastLocal(origin - m.c, dir)
		if pt then
			local d = (pt + m.c - origin).Magnitude
			if d < best then best, bestRole, bestPt = d, role, pt + m.c end
		end
	end
	return bestPt, bestRole, best
end
local function bottomIn(cf, p)
	local r = cf:ToObjectSpace(p.CFrame)
	local h = p.Size / 2
	return r.Y - (math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z)
end

-- which cars: _G.R2_CHECK_CARS = { "Nightfall", ... } (nil = every car stand_cars.lua has stood this session)
local names = _G.R2_CHECK_CARS
if not names then
	names = {}
	for n in S.cars do names[#names + 1] = n end
	table.sort(names)
end
for _, name in names do
	local c = S.cars[name]
	if not c then
		check(false, name .. ": not stood by stand_cars.lua this session")
		continue
	end
	local row = c.BodyKits.Rows[c.id]
	local M, ROLES, OPAQUE, GLASSES = meshes(row)
	local built = c.built
	local L = c.labels or {} -- cyclone1
	local W, N, O = built[L.wing or (c.name .. "_New_Wing")], built[L.new or (c.name .. "_New")], built[c.name .. "_Old"]
	check(W ~= nil and N ~= nil and (c.old == nil or O ~= nil), c.name .. ": the new car (with and without a wing)" .. (if c.old then " and the old car" else "")
		.. " built, no error")
	if not (W and N) then continue end
	note(string.format("%s: parts %d with the wing item, %d without; old %s %s; Roadster %s; V2 %s", c.name, W.parts, N.parts, tostring(c.old),
		if O then tostring(O.parts) else "-", if built[c.name .. "_Roadster"] then tostring(built[c.name .. "_Roadster"].parts) else "-",
		if built[c.name .. "_V2"] then tostring(built[c.name .. "_V2"].parts) else "-"))
	local Visuals = c.Visuals

	-- WING ------------------------------------------------------------------------------------------------------------------------------
	-- (cyclone1: the Cyclone's row has a yoke and a screen; no wing or plate entry was asked for in this job)
	check(row.yoke ~= nil, c.name .. ": the row has its yoke")
	note(string.format("%s: wing entry %s, plate entry %s (not part of this job)", c.name, tostring(row.wing ~= nil), tostring(row.plate ~= nil)))
	if row.wing then
	local at = row.wing.at
	local lowAll, lowName, lowShown, lowShownName = math.huge, "", math.huge, ""
	local posts, blade = math.huge, math.huge
	for _, d in W.model:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Wing" then
			local b = bottomIn(W.cf, d)
			if b < lowAll then lowAll, lowName = b, d.Name end
			if d.Name == "WingUpright" then
				posts = math.min(posts, b)
			elseif d.Transparency < 1 and b < lowShown then
				lowShown, lowShownName = b, d.Name
			end
			if d.Name == "WingBlade" then blade = math.min(blade, b) end
		end
	end
	note(string.format("%s wing (Track, out): wing.at y %.3f; lowest Wing* part %s bottom %.3f (%.3f under at: the posts' feet go into the deck by design);"
		.. " lowest shown part that is not a post: %s %.3f (%.3f over at); blade bottom %.3f", c.name, at.Y, lowName, lowAll, at.Y - lowAll, lowShownName, lowShown,
		lowShown - at.Y, blade))
	-- the endplates hang beside / below the deck point on the Roadster too, so the test is against the body's own surface: every corner
	-- (and the centre) of every shown Wing* part that is not a post, against the body's top surface straight under it (rays down),
	-- out (as built) and stowed (Visuals.poseWingAt 0, the garage loop's pose)
	local function wingGap(label)
		local worst, worstName = math.huge, ""
		for _, d in W.model:GetDescendants() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Wing" and d.Name ~= "WingUpright" and d.Transparency < 1 then
				local r = W.cf:ToObjectSpace(d.CFrame)
				local h = d.Size / 2
				for _, k in { Vector3.zero, Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, 1),
					Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1) } do
					local p = (r * CFrame.new(h * k)).Position
					local s = cast(M, OPAQUE, Vector3.new(p.X, at.Y + 4, p.Z), Vector3.new(0, -12, 0))
					if s and p.Y - s.Y < worst then worst, worstName = p.Y - s.Y, d.Name end
				end
			end
		end
		return worst, worstName
	end
	-- (poseWingAt moves the welds; the anchored parts are put where the welds say, as stand_cars.lua placed them; three passes so a
	-- part welded to the hinge follows the hinge)
	local function rePlace()
		for _ = 1, 3 do
			for _, d in W.model:GetDescendants() do
				if d:IsA("JointInstance") and d.Part0 and d.Part1 and string.sub(d.Part1.Name, 1, 4) == "Wing" then
					d.Part1.CFrame = d.Part0.CFrame * d.C0 * d.C1:Inverse()
				end
			end
		end
	end
	rePlace()
	local gOut, nOut = wingGap("out")
	Visuals.poseWingAt(W.model, 0)
	rePlace()
	local gIn, nIn = wingGap("stowed")
	Visuals.poseWingAt(W.model, nil)
	rePlace()
	check(gOut > 0, string.format("%s wing out: every shown Wing* part but the posts clears the body under it, least %.3f (%s)", c.name, gOut, nOut))
	note(string.format("%s wing stowed (garage loop only): least gap to the body %.3f (%s)", c.name, gIn, nIn))
	-- the deck itself under the posts and under the stowed blade (rays down onto the body meshes)
	local s = (row.wing.width or 6.9) / 6.9
	local worstPost, worstBlade = 0, -math.huge
	for _, x in { -1.65 * s, 1.65 * s } do
		for _, dz in { 0.05, 0.15, 0.25 } do
			local pt = cast(M, OPAQUE, Vector3.new(x, at.Y + 3, at.Z + dz), Vector3.new(0, -10, 0))
			local dy = if pt then pt.Y - at.Y else -99
			if math.abs(dy) > math.abs(worstPost) then worstPost = dy end
		end
	end
	for ix = -10, 10 do
		for iz = -3, 3 do
			local pt = cast(M, OPAQUE, Vector3.new(ix / 10 * (row.wing.width or 6.9) / 2, at.Y + 3, at.Z + iz * 0.15), Vector3.new(0, -10, 0))
			if pt then worstBlade = math.max(worstBlade, pt.Y - at.Y) end
		end
	end
	check(math.abs(worstPost) <= 0.15, string.format("%s wing: the deck at the six post points within %.3f of at (limit 0.15)", c.name, worstPost))
	check(worstBlade <= 0.01, string.format("%s wing: the deck under the stowed blade's %.2f x 0.9 rises at most %.4f over at", c.name, row.wing.width or 6.9, worstBlade))
	end

	-- YOKE ------------------------------------------------------------------------------------------------------------------------------
	if row.yoke then
	local frame = Visuals.yoke(N.model)
	check(frame ~= nil and (frame.Position - row.yoke.at).Magnitude < 1e-4, string.format("%s yoke: Visuals.yoke frame at %s (row %s)", c.name,
		if frame then tostring(frame.Position) else "nil", tostring(row.yoke.at)))
	local soft = N.model:FindFirstChild("YokeSoft", true) or N.model:FindFirstChild("YokeHub", true)
	local hub = if soft then N.cf:ToObjectSpace(soft.CFrame).Position else nil
	check(hub ~= nil and (hub - row.yoke.at).Magnitude < 0.05, string.format("%s yoke: the drawn yoke (%s) at %s, %.3f from the row's point", c.name,
		if soft then soft.Name else "none", tostring(hub), if hub then (hub - row.yoke.at).Magnitude else -1))
	check(N.model:GetAttribute("CabinMode") == "Mesh", c.name .. " yoke: CabinMode " .. tostring(N.model:GetAttribute("CabinMode")))
	local interior, detail = 0, 0
	for _, d in N.model:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("KitRole") == "Interior" then
			interior += 1
			if d:GetAttribute("Detail") == true then detail += 1 end
		end
	end
	-- (cabins2: a template whose cabin meshes carry no KitRole Interior has 0 such parts: nothing for the yoke's Detail rule)
	check(detail == interior, string.format("%s: KitRole Interior parts with Detail %d of %d%s", c.name, detail, interior,
		if interior == 0 then " (this template's cabin meshes carry no KitRole: none to hide far away)" else ""))
	end
	if row.plate then
	local plate = N.model:FindFirstChild("LicensePlate", true)
	check(plate ~= nil and (N.cf:ToObjectSpace(plate.CFrame).Position - row.plate.at).Magnitude < 0.05,
		string.format("%s plate: LicensePlate at %s (row %s)", c.name, if plate then tostring(N.cf:ToObjectSpace(plate.CFrame).Position) else "none", tostring(row.plate.at)))
	end

	-- CLEARANCE AND WHEELS -------------------------------------------------------------------------------------------------------------
	local minY, minRole = math.huge, ""
	-- every vertex of every role in the car frame, once
	local verts = {}
	for _, role in ROLES do
		local m = M[role]
		for _, v in m.em:GetVertices() do
			local p = m.em:GetPosition(v) + m.c
			verts[#verts + 1] = { p = p, role = role }
			if p.Y < minY then minY, minRole = p.Y, role end
		end
	end
	note(string.format("%s: lowest body point %.3f (%s)", c.name, minY, minRole))
	local counts = {}
	for _, d in N.model:GetDescendants() do
		if d:IsA("BasePart") then counts[d.Name] = (counts[d.Name] or 0) + 1 end
	end
	-- the built tyres: each "Tyre" part with its mount (the part its weld hangs it on), in the car frame
	local tyres = {}
	for _, d in N.model:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Tyre" then
			local w = d:FindFirstChildOfClass("Weld")
			tyres[#tyres + 1] = { part = d, cf = N.cf:ToObjectSpace(d.CFrame), mount = w and w.Part0 }
		end
	end
	local rowFlat, rowUp = {}, {}
	for _, w in row.wheels or {} do
		if w.flat then rowFlat[#rowFlat + 1] = w else rowUp[#rowUp + 1] = w end
	end
	local function tyreAt(at)
		for _, t in tyres do
			if (t.cf.Position - at).Magnitude < 0.01 then return t end
		end
		return nil
	end
	-- a point against a tyre's cylinder (axle = the tyre's own X, half width = half its X size, the row's radius): inside, its distance
	-- to the cylinder's surface when outside, its distance along the axle and from it
	local function cylinder(t, radius, p)
		local q = t.cf:PointToObjectSpace(p)
		local ax, rad, hx = math.abs(q.X), math.sqrt(q.Y * q.Y + q.Z * q.Z), t.part.Size.X / 2
		if ax <= hx and rad <= radius then return true, 0, ax, rad end
		local d
		if ax <= hx then
			d = rad - radius
		elseif rad <= radius then
			d = ax - hx
		else
			d = math.sqrt((rad - radius) ^ 2 + (ax - hx) ^ 2)
		end
		return false, d, ax, rad
	end
	local RIM = { RimEdge = true, RimDisc = true, StarSpoke = true, HubCap = true }
	if #rowFlat > 0 then
		-- FLAT WHEELS (a hover car: the game's wheel laid on its side as a hover unit)
		check((counts.HoverWheel or 0) == #rowFlat and (counts.WheelKnuckle or 0) == 0 and row.hover == true,
			string.format("%s flat wheels: %d HoverWheel mounts (row %d), %d WheelKnuckle (none may be paired with the physics wheels), row hover %s",
				c.name, counts.HoverWheel or 0, #rowFlat, counts.WheelKnuckle or 0, tostring(row.hover)))
		-- (round 11a: written for any `tilt`; the round-2 lines assumed tilt 0: "rim pieces straight under the centre", one plain cylinder)
		-- Each flat wheel is proved against the game's own rule: its HoverWheel knuckle stands at BodyKits.flatFrame(w), the rim face's
		-- normal (the tyre centre -> the rim pieces' centroid) is (side * sin t, -cos t, 0) in the car frame, the tyre's centre is `at`.
		-- The body is tested against the SWEPT SOLID of the spinning wheel (KitCar.animate turns tWeld.C0 = Angles(-spin, 0, 0), i.e. the
		-- tyre and its rim pieces about the tyre's own X axis): from the real meshes of the tyre and every rim piece (their vertices, in
		-- the tyre's frame), the largest radius from the axle in each slice along it = a solid of revolution; a body vertex is inside if
		-- its radius is under its slice's. Then the wheel is turned through a full spin in 10-degree steps, the way animate turns it, and
		-- every body vertex is tested against the turned tyre and rims' own profile (slice x angle sector) at each step.
		local AS2 = game:GetService("AssetService")
		_G.R6_MESHES = _G.R6_MESHES or {}
		local function meshVerts(p) -- a MeshPart's vertices in world space (its mesh read back by asset id or its EditableMesh)
			local em = p.MeshContent.Object
			if not em then
				em = _G.R6_MESHES[p.MeshId]
				if em == nil then
					local okM, r = pcall(function() return AS2:CreateEditableMeshAsync(Content.fromUri(p.MeshId), { FixedSize = true }) end)
					em = okM and r or false
					_G.R6_MESHES[p.MeshId] = em
				end
			end
			if not em then return nil end
			local ms = p.MeshSize
			local sc = Vector3.new(p.Size.X / ms.X, p.Size.Y / ms.Y, p.Size.Z / ms.Z)
			local out = {}
			for _, v in em:GetVertices() do
				out[#out + 1] = p.CFrame:PointToWorldSpace(em:GetPosition(v) * sc)
			end
			return out
		end
		local SLICE, SECT = 0.02, 72 -- slice depth along the axle; angle sectors for the stepped spin
		local lowWheel, highWheel = math.huge, -math.huge
		for _, w in rowFlat do
			local t = tyreAt(w.at)
			if not t then
				check(false, string.format("%s flat %s: no tyre at its at %s", c.name, w.corner, tostring(w.at)))
				continue
			end
			local side = if w.at.X < 0 then -1 else 1
			local tdeg = w.tilt or 0
			local tr = math.rad(tdeg)
			local wantN = Vector3.new(side * math.sin(tr), -math.cos(tr), 0)
			-- the knuckle against BodyKits.flatFrame(w)
			local knuck = t.mount
			local kcf = knuck and N.cf:ToObjectSpace(knuck.CFrame)
			local want = c.BodyKits.flatFrame(w)
			local kOff = kcf and math.max((kcf.Position - want.Position).Magnitude, (kcf.XVector - want.XVector).Magnitude, (kcf.YVector - want.YVector).Magnitude) or math.huge
			-- the wheel's parts (the tyre + its rim pieces) and the rim face's normal from them
			local pieces, rimC, nRims = { t.part }, Vector3.zero, 0
			for _, d in N.model:GetDescendants() do
				local wd = d:IsA("BasePart") and d:FindFirstChildOfClass("Weld")
				if wd and wd.Part0 == t.part and RIM[d.Name] then
					nRims += 1
					pieces[#pieces + 1] = d
					rimC += N.cf:PointToObjectSpace(d.Position)
				end
			end
			local gotN = if nRims > 0 then (rimC / nRims - t.cf.Position).Unit else Vector3.zero
			local nErr = math.deg(math.acos(math.clamp(gotN:Dot(wantN), -1, 1)))
			local axleTilt = math.deg(math.acos(math.clamp(math.abs(t.cf.XVector:Dot(Vector3.yAxis)), 0, 1)))
			-- every vertex of the wheel in the tyre's own frame (x = along the axle, r = from it, a = its angle), and the tyre's own
			-- lowest / highest points in the car frame
			local wv, tLow, tHigh, missingMesh = {}, math.huge, -math.huge, {}
			for _, p in pieces do
				local vs = meshVerts(p)
				if not vs then
					table.insert(missingMesh, p.Name)
					continue
				end
				for _, wp in vs do
					local cp = N.cf:PointToObjectSpace(wp)
					local q = t.cf:PointToObjectSpace(cp)
					wv[#wv + 1] = q
					if p == t.part then
						tLow, tHigh = math.min(tLow, cp.Y), math.max(tHigh, cp.Y)
					end
					lowWheel, highWheel = math.min(lowWheel, cp.Y), math.max(highWheel, cp.Y)
				end
			end
			-- the swept solid: per axial slice the largest radius; per (slice, sector) for the stepped spin
			local xmin, xmax = math.huge, -math.huge
			for _, q in wv do xmin, xmax = math.min(xmin, q.X), math.max(xmax, q.X) end
			local nS = math.max(1, math.ceil((xmax - xmin) / SLICE))
			local rSlice, rCell = {}, {}
			for _, q in wv do
				local s = math.clamp(math.floor((q.X - xmin) / SLICE), 0, nS - 1)
				local r = math.sqrt(q.Y * q.Y + q.Z * q.Z)
				local a = math.floor(((math.atan2(q.Z, q.Y) % (2 * math.pi)) / (2 * math.pi)) * SECT) % SECT
				rSlice[s] = math.max(rSlice[s] or 0, r)
				local k = s * SECT + a
				rCell[k] = math.max(rCell[k] or 0, r)
			end
			local function sliceOf(x) -- a point's slice, or nil when it is past the wheel's ends along the axle
				if x < xmin or x > xmax then return nil end
				return math.clamp(math.floor((x - xmin) / SLICE), 0, nS - 1)
			end
			local inside, nearest, nearWhere, radialNear = 0, math.huge, "", math.huge
			local Rmax = 0
			for _, R in rSlice do Rmax = math.max(Rmax, R) end
			for _, v in verts do
				local q = t.cf:PointToObjectSpace(v.p)
				local r = math.sqrt(q.Y * q.Y + q.Z * q.Z)
				local s = sliceOf(q.X)
				if s then
					local R = rSlice[s] or 0
					if r < R then
						inside += 1
					elseif r - R < radialNear then
						radialNear = r - R
					end
				end
				-- the distance to the swept solid's bounding cylinder (outside it)
				local ax = if q.X < xmin then xmin - q.X elseif q.X > xmax then q.X - xmax else 0
				local rd = math.max(0, r - Rmax)
				local d = math.sqrt(ax * ax + rd * rd)
				if (ax > 0 or rd > 0) and d < nearest then
					nearest, nearWhere = d, string.format("%s (%.2f, %.2f, %.2f)", v.role, v.p.X, v.p.Y, v.p.Z)
				end
			end
			-- the stepped spin: the wheel turned by Angles(-spin, 0, 0) about its own X (animate's own transform), 36 steps
			local stepHits, stepMin = 0, math.huge
			for k = 0, 35 do
				local spin = k * math.rad(10)
				for _, v in verts do
					local q = t.cf:PointToObjectSpace(v.p)
					local s = sliceOf(q.X)
					if s then
						-- the body point in the turned wheel's frame: turning the wheel by -spin = the point by +spin about X
						local cq = CFrame.Angles(spin, 0, 0) * q
						local r = math.sqrt(cq.Y * cq.Y + cq.Z * cq.Z)
						local a = math.floor(((math.atan2(cq.Z, cq.Y) % (2 * math.pi)) / (2 * math.pi)) * SECT) % SECT
						local R = rCell[s * SECT + a] or 0
						if r < R then stepHits += 1 elseif r - R < stepMin then stepMin = r - R end
					end
				end
			end
			check(kOff < 0.002 and nErr < 0.5 and (t.cf.Position - w.at).Magnitude < 0.005 and math.abs(t.part.Size.Y - 2 * w.radius) < 1e-3
				and knuck and knuck.Name == "HoverWheel" and nRims > 0 and #missingMesh == 0,
				string.format("%s flat %s: knuckle %s at BodyKits.flatFrame (off %.4f); tyre centre (%.3f, %.3f, %.3f) at its at; %.3f across, %.3f thick, axle %.2f deg from vertical (tilt %g); rim face normal (%.3f, %.3f, %.3f), want (%.3f, %.3f, %.3f): %.2f deg off; %d rim pieces; tyre's lowest point %.3f, highest %.3f%s",
					c.name, w.corner, knuck and knuck.Name or "none", kOff, t.cf.X, t.cf.Y, t.cf.Z, t.part.Size.Y, t.part.Size.X, axleTilt, tdeg,
					gotN.X, gotN.Y, gotN.Z, wantN.X, wantN.Y, wantN.Z, nErr, nRims, tLow, tHigh,
					#missingMesh > 0 and ("; NO MESH for " .. table.concat(missingMesh, ", ")) or ""))
			check(inside == 0, string.format("%s flat %s: %d body points inside the spinning wheel's swept solid (tyre + %d rim pieces, %.3f along the axle); nearest beside it %.3f (radially, within its length); nearest outside its bounding cylinder %.3f (%s)",
				c.name, w.corner, inside, nRims, xmax - xmin, radialNear, nearest, nearWhere))
			check(stepHits == 0, string.format("%s flat %s: full spin in 36 steps of 10 deg: %d body-point hits on the turned wheel; least gap %.3f",
				c.name, w.corner, stepHits, stepMin))
		end
		note(string.format("%s flat wheels: the lowest wheel point %.3f, the highest %.3f; the body's lowest %.3f", c.name, lowWheel, highWheel, minY))
	elseif row.hover then
		local floor = math.huge
		for _, j in row.jets do floor = math.min(floor, j.Y) end
		check(minY >= floor - 0.005, string.format("%s hover: lowest body point %.3f (%s), the hover units' %.3f: nothing in the clearance under them", c.name, minY,
			minRole, floor))
	end
	if #rowUp > 0 then
		-- UPRIGHT WHEELS (the Roadster's wheel scaled to the row's radius), one per row wheel at its at, on a WheelKnuckle
		check((counts.WheelKnuckle or 0) == #rowUp and (counts.HoverWheel or 0) == 0,
			string.format("%s wheels: %d WheelKnuckle (row %d upright wheels), %d HoverWheel", c.name, counts.WheelKnuckle or 0, #rowUp, counts.HoverWheel or 0))
		for _, w in rowUp do
			local t = tyreAt(w.at)
			if not t then
				check(false, string.format("%s wheel %s: no tyre at its at %s", c.name, w.corner, tostring(w.at)))
				continue
			end
			local upright = math.abs(t.cf.XVector:Dot(Vector3.xAxis)) > 0.9999
			-- at rest: no body point inside its cylinder; the nearest one over its width (radially); then how far it may rise before a
			-- body point over its width meets the tread (points only: a triangle's inside could come first)
			local inside, nearest, nearWhere, rise, riseWhere = 0, math.huge, "", math.huge, ""
			for _, v in verts do
				local inn, _, ax, rad = cylinder(t, w.radius, v.p)
				if inn then inside += 1 end
				if not inn and ax <= t.part.Size.X / 2 then
					if rad - w.radius < nearest then
						nearest, nearWhere = rad - w.radius, string.format("%s (%.2f, %.2f, %.2f)", v.role, v.p.X, v.p.Y, v.p.Z)
					end
					local dy, dz = v.p.Y - t.cf.Y, v.p.Z - t.cf.Z
					if dy > 0 and math.abs(dz) < w.radius then
						local h = dy - math.sqrt(w.radius * w.radius - dz * dz)
						if h < rise then rise, riseWhere = h, string.format("%s (%.2f, %.2f, %.2f)", v.role, v.p.X, v.p.Y, v.p.Z) end
					end
				end
			end
			check(upright and math.abs(t.part.Size.Y - 2 * w.radius) < 1e-3 and (t.mount and t.mount.Name == "WheelKnuckle") and inside == 0,
				string.format("%s wheel %s: tyre at its at, %.3f across (want %.3f), %.3f wide, upright %s, on %s; %d body points inside; nearest over its width %.3f outside the tread (%s); first touch after %.3f of rise (%s)",
					c.name, w.corner, t.part.Size.Y, 2 * w.radius, t.part.Size.X, tostring(upright), t.mount and t.mount.Name or "none", inside, nearest, nearWhere, rise, riseWhere))
			-- (round 13a) a steered wheel at FULL LOCK both ways: the tyre's cylinder turned about the upright axis through its centre (the
			-- knuckle's), against every body point. Angles: the shop / display turn (KitCar STEER_MAX 0.3 rad = 17.2 deg) and the physics
			-- car's lock as AChassis Build / Drive compute it from Tune (LockToLock 2.4, SteerRatio 14, Ackerman 1.1): outer 30.86 deg,
			-- inner 33.94 deg (the visual wheels follow the physical ones in play). The cylinder is the tyre's box shape (its real shoulders
			-- are rounded): a conservative test.
			if w.steer then
				local outer = 2.4 * 180 / 14
				local inner = math.min(outer - outer * (1 - 1.1), outer * 1.2)
				local worstIn, worstNear, worstWhere, rows = 0, math.huge, "", {}
				for _, deg in { math.deg(0.3), outer, inner } do
					for _, sgn in { 1, -1 } do
						local a = math.rad(deg) * sgn
						local st = { cf = CFrame.new(t.cf.Position) * CFrame.Angles(0, a, 0) * t.cf.Rotation, part = t.part }
						local nIn, near, where = 0, math.huge, ""
						for _, v in verts do
							local inn, d = cylinder(st, w.radius, v.p)
							if inn then
								nIn += 1
							elseif d < near then
								near, where = d, string.format("%s (%.2f, %.2f, %.2f)", v.role, v.p.X, v.p.Y, v.p.Z)
							end
						end
						rows[#rows + 1] = string.format("%+.1f deg: %d in, nearest %.3f", deg * sgn, nIn, near)
						worstIn = math.max(worstIn, nIn)
						if near < worstNear then worstNear, worstWhere = near, string.format("%+.1f deg, %s", deg * sgn, where) end
					end
				end
				check(worstIn == 0, string.format("%s wheel %s steered to full lock both ways (display 17.2 / physics outer %.2f / inner %.2f deg): %s; nearest body point of all %.3f at %s",
					c.name, w.corner, outer, inner, table.concat(rows, "; "), worstNear, worstWhere))
			end
		end
	end

	-- THE SEATED DUMMY ------------------------------------------------------------------------------------------------------------------
	if N.dummy then
		local head = N.dummy:FindFirstChild("Head")
		local hc = N.cf:ToObjectSpace(head.CFrame)
		local top = (hc * CFrame.new(0, head.Size.Y / 2, 0)).Position
		local minGap, firstOpaque = math.huge, nil
		for _, dx in { -0.4, 0, 0.4 } do
			for _, dz in { -0.4, 0, 0.4 } do
				local o = Vector3.new(top.X + dx, top.Y, top.Z + dz)
				local gp = cast(M, GLASSES, o, Vector3.new(0, 20, 0))
				local op, orole = cast(M, OPAQUE, o, Vector3.new(0, 20, 0))
				if gp then minGap = math.min(minGap, gp.Y - top.Y) else minGap = -1 end
				if op and (not gp or op.Y < gp.Y) then firstOpaque = (orole or "?") .. string.format(" %.3f over", op.Y - top.Y) end
			end
		end
		local hrp = N.dummy:FindFirstChild("HumanoidRootPart")
		local hip = N.cf:ToObjectSpace(hrp.CFrame).Position
		local dm = N.dummyMeasure or {}
		note(string.format("%s dummy (default R15, scaled x%.3f to fit as the game does; unscaled its head top would be %.3f): root at (%.2f, %.2f, %.2f), head top at (%.2f, %.3f, %.2f)",
			c.name, dm.scale or 1, dm.headTopUnscaled or -1, hip.X, hip.Y, hip.Z, top.X, top.Y, top.Z))
		check(minGap > 0 and firstOpaque == nil, string.format("%s dummy: glass over every point of the head top, at least %.3f above it%s", c.name, minGap,
			if firstOpaque then "; an opaque part first: " .. firstOpaque else ""))
	end
end
return string.format("%d passed, %d failed\n", passes, fails) .. table.concat(out, "\n")
