-- cabins2 (CABIN2 2026-11-24): the Devlo X / Lambro Solo per-car seats measured on the REAL thing in cars2: a copy of
-- seats1\tools\measure_cabin.lua (cyclone1\tools\measure_heads.lua's way) with the game's OWN modules and scripts as cars2 holds them now:
--   BodyKits, DriverPose, Visuals, Config = a FRESH CLONE of ReplicatedStorage.Shared (ServerStorage._Cab2Measure, deleted at the end;
--   the rows are the pushed cabins2 rows unless _G.CAB2_MEASURE.seat / .yoke / .eye / .screen override them in the clone for a try);
--   VehicleService addSeats + placeSeats and CharacterService's measuring lines + fitSeat = the place's own script texts (read with
--   ScriptEditorService). The default R15 (Players:CreateHumanoidModelFromDescription), stood on its joints, seated by Seat:Sit + fitSeat
--   (the scale the seat code gives it), drawn by its joints in DriverPose's seated pose from the root the SeatWeld holds, the driver's arms
--   by DriverPose.armRig / armPose on the row's yoke with the seat's elbow (what other clients draw).
--   The car = the template's REAL meshes read back by asset id (AssetService:CreateEditableMeshAsync, FixedSize; rays hit both faces);
--   the built car (the clone's Visuals.createRoadster: the yoke and the centre screen as the game builds them) for the screen's view.
-- Reports per seat: the scale; the head (box = upper bound, inscribed ellipsoid = lower bound for a round head; Roblox will not let the
-- head mesh be read) against the shell over it: the most THROUGH the outside and INTO the underside; the seat of the pants into what is
-- under it; the feet into the floor; the outer upper arm / forearm against the side's inside and outside; the hands off the yoke's grips;
-- for the Devlo the two inner arms' overlap; the row eye: nearest surface (all, and opaque = first person, glass hidden), straight up,
-- inside-a-closed-mesh test (crossing parity on 6 axes); the centre screen from the eye: a 9 x 5 grid of the display + corners seen past
-- the template's opaque meshes and the yoke's parts, its distance, the angle off its face, its nearest point to the yoke's parts.
-- LOCAL COPY cars2 only; everything it makes (Workspace._Cab2Cabin, ServerStorage._Cab2Measure) is deleted before it returns.
--   _G.CAB2_MEASURE = { body = "Devlo" | "Solo", seat = {..}?, yoke = {..}?, eye = Vector3?, eyePassenger = Vector3?, screen = {..}? }
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local AS = game:GetService("AssetService")
local SES = game:GetService("ScriptEditorService")
local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local O = _G.CAB2_MEASURE or {}
local BODY = O.body or "Devlo"
local function cut(text, a, b)
	local i = assert(string.find(text, a, 1, true), a)
	local j = assert(string.find(text, b, i + #a, true), b)
	return string.sub(text, i, j - 1)
end
local function chunk(src, env, name)
	local fn = assert(loadstring(src, name))
	setfenv(fn, setmetatable(env, { __index = getfenv(1) }))
	return fn()
end
_G.R6_MESHES = _G.R6_MESHES or {}
local function meshOf(id)
	local em = _G.R6_MESHES[id]
	if em == nil then
		local ok, r = pcall(function()
			return AS:CreateEditableMeshAsync(Content.fromUri(id), { FixedSize = true })
		end)
		em = ok and r or false
		_G.R6_MESHES[id] = em
	end
	return em or nil
end
local tpl = RS.RoadsterAssets.Bodies:FindFirstChild(BODY)
assert(tpl and tpl.PrimaryPart, "no template " .. BODY)
local M = {}
local meshList = {}
for _, p in tpl:GetDescendants() do
	if p:IsA("MeshPart") and p.MeshId ~= "" and p.Transparency < 1 then
		local em = meshOf(p.MeshId)
		if em then
			local ms = p.MeshSize
			M[p.Name] = { em = em, c = tpl.PrimaryPart.CFrame:ToObjectSpace(p.CFrame), sc = Vector3.new(p.Size.X / ms.X, p.Size.Y / ms.Y, p.Size.Z / ms.Z), glass = p.Material == Enum.Material.Glass }
			table.insert(meshList, p.Name .. " " .. p.MeshId)
		else
			table.insert(meshList, p.Name .. " " .. p.MeshId .. " UNREADABLE")
		end
	end
end
table.sort(meshList)
local SHELL, ALL, OPAQUE = {}, {}, {}
for n, m in M do
	table.insert(ALL, n)
	if n ~= "HeadLamp" and n ~= "TailLamp" then
		table.insert(SHELL, n)
	end
	if not m.glass then
		table.insert(OPAQUE, n)
	end
end
local function first(names, o, dir)
	local best, who = math.huge, nil
	for _, n in names do
		local m = M[n]
		local _, pt = m.em:RaycastLocal(m.c:PointToObjectSpace(o) / m.sc, m.c:VectorToObjectSpace(dir) / m.sc)
		if pt then
			local d = (m.c:PointToWorldSpace(pt * m.sc) - o).Magnitude
			if d < best then
				best, who = d, n
			end
		end
	end
	return if who then best else nil, who
end
-- crossings of one mesh along a ray (stepping past each hit): odd = the origin is inside that closed mesh
local function crossings(m, o, dir, len)
	local n, travelled = 0, 0
	local u = dir.Unit
	while travelled < len and n < 60 do
		local _, pt = m.em:RaycastLocal(m.c:PointToObjectSpace(o) / m.sc, m.c:VectorToObjectSpace(u * (len - travelled)) / m.sc)
		if not pt then break end
		local w = m.c:PointToWorldSpace(pt * m.sc)
		local d = (w - o).Magnitude
		n += 1
		travelled += d + 1e-3
		o = w + u * 1e-3
	end
	return n
end

local G = CFrame.new(0, 3000, 0) -- the car's ground frame here
local box = SS:FindFirstChild("_Cab2Measure")
if box then box:Destroy() end
local ws = workspace:FindFirstChild("_Cab2Cabin")
if ws then ws:Destroy() end
local lines = { BODY .. ": template meshes " .. table.concat(meshList, ", ") }
local function L(s) table.insert(lines, s) end
local ok, err = pcall(function()
	box = RS.Shared:Clone()
	box.Name = "_Cab2Measure"
	box.Parent = SS
	local BK, DP = require(box.BodyKits), require(box.DriverPose)
	local Visuals, Config = require(box.Visuals), require(box.Config)
	local row = BK.Rows[BODY]
	if O.seat or O.yoke or O.eye or O.eyePassenger or O.screen then
		row = table.clone(row)
		for _, k in { "seat", "yoke", "eye", "eyePassenger", "screen" } do
			if O[k] ~= nil then row[k] = O[k] end
		end
		BK.Rows[BODY] = row
		L("TRYING overrides in the clone (nothing pushed): " .. table.concat((function()
			local t = {}
			for _, k in { "seat", "yoke", "eye", "eyePassenger", "screen" } do if O[k] ~= nil then t[#t + 1] = k end end
			return t
		end)(), ", "))
	end
	L(string.format("row: eye %s, eyePassenger %s, yoke at %s tilt %s, seat hip %s headTop %s elbow %s passenger %s; hasPassenger %s",
		tostring(row.eye), tostring(row.eyePassenger), tostring(row.yoke and row.yoke.at), tostring(row.yoke and row.yoke.tilt),
		tostring(row.seat and row.seat.hip), tostring(row.seat and row.seat.headTop), tostring(row.seat and row.seat.elbow), tostring(row.seat and row.seat.passenger),
		tostring(BK.hasPassenger(BODY))))
	local VS = SES:GetEditorSource(SSS.Services.VehicleService):gsub("\r", "")
	local CS = SES:GetEditorSource(SSS.Services.CharacterService):gsub("\r", "")
	local V = chunk(cut(VS, "local SEATS = {", "-- Chassis CFrame for a ground-level CFrame.") .. "\nreturn { addSeats = addSeats, placeSeats = placeSeats }",
		{ GROUP = "Default", BodyKits = BK }, "VS")
	local measureCS = chunk("return function(char)\n" .. cut(CS, "\t-- how far the head reaches above the root", "\tlocal function sitDown()")
		.. "\nreturn headUp, hipDrop, thighHalf\nend", {}, "measure")
	local fitSeat = chunk(cut(CS, "type Fit =", "function CharacterService:seat(") .. "\nreturn fitSeat",
		{ DriverPose = DP, SEAT_MIN_SCALE = BK.Seat.MinScale }, "fitSeat")
	ws = Instance.new("Model")
	ws.Name = "_Cab2Cabin"
	local ch = Instance.new("Part")
	ch.Name = "Chassis"
	ch.Anchored = true
	ch.CanCollide, ch.CanTouch, ch.CanQuery = false, false, false
	ch.Transparency = 1
	ch.CFrame = G * CFrame.new(0, 1.85, 0)
	ch.Parent = ws
	ws.PrimaryPart = ch
	ws.Parent = workspace
	V.addSeats(ws, ch)
	for _, n in { "DriverSeat", "PassengerSeat" } do
		ws[n].Anchored = true
	end
	ws:SetAttribute("Body", BODY)
	local evicted = {}
	local changed = V.placeSeats(ws, function(n) table.insert(evicted, n) end)
	L(string.format("placeSeats: changed [%s], evict asked for [%s]; seats now: DriverSeat %s, PassengerSeat %s", table.concat(changed, ", "), table.concat(evicted, ", "),
		ws:FindFirstChild("DriverSeat") and tostring(ws.DriverSeat.SeatMount.C0.Position) or "none",
		ws:FindFirstChild("PassengerSeat") and tostring(ws.PassengerSeat.SeatMount.C0.Position) or "none"))
	local function draw(rig, rootCF, pose)
		local js = {}
		for _, d in rig:GetDescendants() do
			if d:IsA("Motor6D") and d.Part0 and d.Part1 then
				js[#js + 1] = { d.Part0, d.C0, d.Part1, d.C1, d.Name }
			elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
				js[#js + 1] = { d.Attachment0.Parent, d.Attachment0.CFrame, d.Attachment1.Parent, d.Attachment1.CFrame, d.Name }
			end
		end
		local at = { [rig.HumanoidRootPart] = rootCF }
		local more = true
		while more do
			more = false
			for _, j in js do
				if at[j[1]] and not at[j[3]] then
					at[j[3]] = at[j[1]] * j[2] * (pose and pose[j[5]] or CFrame.identity) * j[4]:Inverse()
					more = true
				end
			end
		end
		for p, cf in at do
			p.CFrame = cf
		end
	end
	local function meshPoints(part)
		local em = part:IsA("MeshPart") and part.MeshId ~= "" and meshOf(part.MeshId)
		local pts = {}
		local cf = G:ToObjectSpace(part.CFrame)
		if em then
			local ms = part.MeshSize
			local sc = Vector3.new(part.Size.X / ms.X, part.Size.Y / ms.Y, part.Size.Z / ms.Z)
			for _, v in em:GetVertices() do
				pts[#pts + 1] = cf * (em:GetPosition(v) * sc)
			end
		else
			local h = part.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						pts[#pts + 1] = cf * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)
					end
				end
			end
		end
		return pts
	end
	local rigs = {}
	local yf = BK.yokeFrame(row)
	for _, who in { { "DriverSeat", -1 }, { "PassengerSeat", 1 } } do
		local seat = ws:FindFirstChild(who[1])
		if not seat then
			L(who[1] .. ": no such seat on this body (one-seat car): nobody measured")
			continue
		end
		local rig = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		for _, d in rig:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			end
		end
		rig.Parent = ws
		draw(rig, G * CFrame.new(0, 40, 0), nil)
		local hu, hd, th = measureCS(rig)
		rig:PivotTo(seat.CFrame * CFrame.new(0, 2.5, 0))
		seat.Disabled = false
		seat:Sit(rig:FindFirstChildOfClass("Humanoid"))
		local sw = assert(seat:FindFirstChild("SeatWeld"), "no SeatWeld")
		fitSeat(rig, seat, sw, ch, { base = sw.C0, c1 = sw.C1, headUp = hu, hipDrop = hd, thighHalf = th }, who[1] == "PassengerSeat")
		local rootCF = seat.CFrame * sw.C0 * sw.C1:Inverse()
		local R = tonumber(seat:GetAttribute("Recline")) or 0
		draw(rig, rootCF, DP.pose(false, R, who[1] == "PassengerSeat"))
		local spec = BK.seat(BODY, who[1] == "PassengerSeat")
		local held = ""
		if spec.elbow then
			local arm = yf and DP.armRig(rig, R, G, yf, spec.elbow)
			if arm then
				draw(rig, rootCF, DP.armPose(arm, 0))
				local off = {}
				for _, side in { "Left", "Right" } do
					local g = rig[side .. "Hand"][side .. "GripAttachment"].WorldPosition
					off[side] = (G:PointToObjectSpace(g) - yf * Vector3.new(if side == "Right" then 0.43 else -0.43, -0.01, 0)).Magnitude
				end
				held = string.format("; held yoke at %s (tilt %s): left hand %.3f, right hand %.3f off their grips", tostring(yf.Position), tostring(row.yoke.tilt), off.Left, off.Right)
				rigs[who[1] .. "_hands"] = math.max(off.Left, off.Right)
			else
				held = "; NO arm rig (the held yoke is not drawn)"
			end
		end
		sw:Destroy()
		rigs[who[1]] = rig
		local own = rig:GetAttribute("RE_SeatScale") or rig:GetScale()
		local head = rig.Head
		local hc = G:ToObjectSpace(head.CFrame)
		local hip = G:PointToObjectSpace(rig.LowerTorso.Position)
		L(string.format("%s: seated by the game's code: scale x%.4f of its size (HeadTop attr %.4f = %.4f in the car frame); head box %.3f x %.3f x %.3f, top %.4f, centre (%.3f, %.3f, %.3f); LowerTorso at (%.3f, %.3f, %.3f); seat part at %s%s",
			who[1], rig:GetScale() / own, seat:GetAttribute("HeadTop") or -1, (seat:GetAttribute("HeadTop") or -1.85) + 1.85, head.Size.X, head.Size.Y, head.Size.Z,
			hc.Y + head.Size.Y / 2, hc.X, hc.Y, hc.Z, hip.X, hip.Y, hip.Z, tostring(seat.SeatMount.C0.Position), held))
		-- the head
		local h = head.Size / 2
		for _, shape in { "box", "ellipsoid" } do
			local through, into, tAt, iAt, tWho, iWho = -math.huge, -math.huge, "", "", "", ""
			for i = -4, 4 do
				for j = -4, 4 do
					for _, f in { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } } do
						local u, w = i / 4, j / 4
						local q = if f[1] ~= 0 then Vector3.new(f[1], u, w) elseif f[2] ~= 0 then Vector3.new(u, f[2], w) else Vector3.new(u, w, f[3])
						if shape == "ellipsoid" then
							q = q.Unit
						end
						local p = hc * (q * h)
						local dd, wo = nil, nil
						for _, o in { Vector3.zero, Vector3.new(0.04, 0, 0), Vector3.new(-0.04, 0, 0), Vector3.new(0, 0, 0.04), Vector3.new(0, 0, -0.04) } do
							local d1, w1 = first(SHELL, Vector3.new(p.X, 8, p.Z) + o, Vector3.new(0, -8, 0))
							if d1 and (dd == nil or d1 < dd) then
								dd, wo = d1, w1
							end
						end
						if dd and p.Y - (8 - dd) > through then
							through, tAt, tWho = p.Y - (8 - dd), string.format("(%.2f, %.2f, %.2f)", p.X, p.Y, p.Z), wo
						end
						-- (from the head's centre height straight up: a surface met under the head's point is one the head reaches into;
						-- seats1's start 0.6 under the centre met the Solo's headrest top behind the head instead of the canopy)
						local du, uw = first(SHELL, Vector3.new(p.X, hc.Y, p.Z), Vector3.new(0, 4, 0))
						if du and p.Y - (hc.Y + du) > into then
							into, iAt, iWho = p.Y - (hc.Y + du), string.format("(%.2f, %.2f, %.2f)", p.X, p.Y, p.Z), uw
						end
					end
				end
			end
			L(string.format("   head as its %s: the most THROUGH the outside %.3f at %s (%s); the most INTO the shell's underside over it %.3f at %s (%s)  [negative = clear]",
				shape, through, tAt, tWho, into, iAt, iWho))
		end
		-- the shoulders / outer arm
		local side = who[2]
		local least, past, lAt, pAt = math.huge, -math.huge, "", ""
		for _, pn in { "UpperTorso", if side < 0 then "LeftUpperArm" else "RightUpperArm", if side < 0 then "LeftLowerArm" else "RightLowerArm" } do
			for _, p in meshPoints(rig[pn]) do
				if p.Y > hip.Y + 1.0 then
					local dOut = first(SHELL, Vector3.new(hip.X, p.Y, p.Z), Vector3.new(side * 5, 0, 0))
					if dOut then
						local gap = side * ((hip.X + side * dOut) - p.X)
						if gap < least then
							least, lAt = gap, string.format("%s (%.2f, %.2f, %.2f)", pn, p.X, p.Y, p.Z)
						end
					end
					local dIn = first(SHELL, Vector3.new(side * 6, p.Y, p.Z), Vector3.new(-side * 5, 0, 0))
					if dIn then
						local pp = side * (p.X - (side * 6 - side * dIn))
						if pp > past then
							past, pAt = pp, string.format("%s (%.2f, %.2f, %.2f)", pn, p.X, p.Y, p.Z)
						end
					end
				end
			end
		end
		L(string.format("   outer upper arm / forearm (real meshes, over hip + 1.0): the least gap to the side's inside %.3f (at %s; negative = into it), the most past the side's OUTSIDE %.3f (at %s; negative = inside)",
			least, lAt, past, pAt))
		-- the seat of the pants and the feet
		local butt, bAt, bWho = -math.huge, "", ""
		for _, pn in { "LowerTorso", "LeftUpperLeg", "RightUpperLeg" } do
			for _, p in meshPoints(rig[pn]) do
				if math.abs(p.Z - hip.Z) < 0.6 and p.Y < hip.Y then
					local d, wo = first(SHELL, Vector3.new(p.X, hip.Y + 0.5, p.Z), Vector3.new(0, -3, 0))
					if d and (hip.Y + 0.5 - d) - p.Y > butt then
						butt, bAt, bWho = (hip.Y + 0.5 - d) - p.Y, string.format("(%.2f, %.2f, %.2f)", p.X, p.Y, p.Z), wo
					end
				end
			end
		end
		local feet, fWho = -math.huge, ""
		local soleGap, overFoot, ofAt = math.huge, math.huge, ""
		for _, pn in { "LeftFoot", "RightFoot" } do
			for _, p in meshPoints(rig[pn]) do
				local d, wo = first(SHELL, Vector3.new(p.X, p.Y + 0.6, p.Z), Vector3.new(0, -3, 0))
				if d and (p.Y + 0.6 - d) - p.Y > feet then
					feet, fWho = (p.Y + 0.6 - d) - p.Y, wo
				end
				local dd = first(SHELL, p + Vector3.new(0, 0.001, 0), Vector3.new(0, -3, 0))
				if dd then soleGap = math.min(soleGap, dd - 0.001) end
				local du = first(SHELL, p, Vector3.new(0, 3, 0))
				if du and du < overFoot then overFoot, ofAt = du, string.format("(%.2f, %.2f, %.2f)", p.X, p.Y + du, p.Z) end
			end
		end
		L(string.format("   feet: the least gap from a foot vertex down to the floor %.3f; the nearest surface straight over a foot vertex %.3f (at %s)", soleGap, overFoot, ofAt))
		L(string.format("   the seat of the pants INTO what is under it %.3f at %s (%s); the feet into the floor %.3f (%s) (negative = over it; a surface within 0.6 over a foot reads as 'into')", butt, bAt, bWho, feet, fWho))
		-- every body part against the car: from the part's centre to each of its mesh vertices (the head: its box grid), the first car
		-- surface met before the vertex = that surface cuts the part; depth = how far past it the vertex lies (an upper bound of the overlap)
		local cutT = {}
		for _, part in rig:GetChildren() do
			if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
				local pts
				if part == head then
					pts = {}
					for i = -2, 2 do for j = -2, 2 do for _, f in { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } } do
						local q = if f[1] ~= 0 then Vector3.new(f[1], i / 2, j / 2) elseif f[2] ~= 0 then Vector3.new(i / 2, f[2], j / 2) else Vector3.new(i / 2, j / 2, f[3])
						pts[#pts + 1] = hc * (q.Unit * h) -- the ellipsoid (a round head)
					end end end
				else
					pts = meshPoints(part)
				end
				local c = G:PointToObjectSpace(part.Position)
				local deep, dWho, dAt = 0, "", ""
				for _, p in pts do
					local to = p - c
					if to.Magnitude > 1e-3 then
						local d, wo = first(SHELL, c, to)
						if d and to.Magnitude - d > deep then
							local hit = c + to.Unit * d
							deep, dWho, dAt = to.Magnitude - d, wo, string.format("surface at (%.2f, %.2f, %.2f), vertex (%.2f, %.2f, %.2f)", hit.X, hit.Y, hit.Z, p.X, p.Y, p.Z)
						end
					end
				end
				if deep > 0.005 then
					table.insert(cutT, string.format("%s %.3f (%s; %s)", part.Name, deep, dWho, dAt))
				end
			end
		end
		table.sort(cutT)
		L("   body parts the car cuts into (centre-to-vertex rays, real meshes, the head as its ellipsoid; > 0.005): " .. (if #cutT > 0 then table.concat(cutT, ", ") else "none"))
	end
	-- the Devlo's two inner arms (driver's right, passenger's left): the deepest driver arm vertex inside a passenger arm part's box, and back
	if rigs.DriverSeat and rigs.PassengerSeat then
		local function depthIn(pts, part)
			local best = -math.huge
			local cf = G:ToObjectSpace(part.CFrame)
			local h = part.Size / 2
			for _, p in pts do
				local l = cf:PointToObjectSpace(p)
				local d = math.min(h.X - math.abs(l.X), h.Y - math.abs(l.Y), h.Z - math.abs(l.Z))
				if d > best then best = d end
			end
			return best
		end
		local worst, wAt = -math.huge, ""
		for _, a in { "RightUpperArm", "RightLowerArm", "RightHand" } do
			local pts = meshPoints(rigs.DriverSeat[a])
			for _, b in { "LeftUpperArm", "LeftLowerArm", "LeftHand" } do
				local d = depthIn(pts, rigs.PassengerSeat[b])
				if d > worst then worst, wAt = d, "driver " .. a .. " in passenger " .. b end
			end
		end
		for _, b in { "LeftUpperArm", "LeftLowerArm", "LeftHand" } do
			local pts = meshPoints(rigs.PassengerSeat[b])
			for _, a in { "RightUpperArm", "RightLowerArm", "RightHand" } do
				local d = depthIn(pts, rigs.DriverSeat[a])
				if d > worst then worst, wAt = d, "passenger " .. b .. " in driver " .. a end
			end
		end
		L(string.format("inner arms: the deepest mesh vertex of one occupant's inner arm inside the other's arm part box %.3f (%s) (negative = apart)", worst, wAt))
	end
	-- the eyes
	for _, E in { { "eye", row.eye }, { "eyePassenger", row.eyePassenger } } do
		local eye = E[2]
		if not eye then
			L(E[1] .. ": none in the row" .. (if E[1] == "eyePassenger" then " (the camera code then uses `eye`)" else ""))
			continue
		end
		local least, lw, leastO, lwO = math.huge, "", math.huge, ""
		for dx = -1, 1 do
			for dy = -1, 1 do
				for dz = -1, 1 do
					if dx ~= 0 or dy ~= 0 or dz ~= 0 then
						local dir = Vector3.new(dx, dy, dz).Unit * 1.5
						local d, wn = first(ALL, eye, dir)
						if d and d < least then least, lw = d, wn end
						local d2, wn2 = first(OPAQUE, eye, dir)
						if d2 and d2 < leastO then leastO, lwO = d2, wn2 end
					end
				end
			end
		end
		local up, uw = first(ALL, eye, Vector3.new(0, 3, 0))
		local inside = {}
		for _, n in ALL do
			local odd = 0
			for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis } do
				if crossings(M[n], eye, dir, 20) % 2 == 1 then odd += 1 end
			end
			if odd > 0 then table.insert(inside, n .. " " .. odd .. "/6") end
		end
		L(string.format("%s %s: the nearest surface (26 rays, 1.5 long) %s (%s); the nearest OPAQUE (first person hides the glass) %s (%s); straight up %s (%s); axes with an ODD crossing count per mesh [%s] (6/6 = inside that closed mesh; fewer = an open sheet wrapping over or round the eye)",
			E[1], tostring(eye), if least < math.huge then string.format("%.3f", least) else "none", lw, if leastO < math.huge then string.format("%.3f", leastO) else "none", lwO,
			if up then string.format("%.3f", up) else "none within 3", tostring(uw), table.concat(inside, ", ")))
	end
	-- the centre screen from the eye, on the car as the game builds it (the clone's Visuals; the yoke and the screen)
	do
		local t0 = os.clock()
		while os.clock() - t0 < 20 and not (Visuals.ensureCabin() and Visuals.ensureWheels()) do task.wait(0.25) end
		local eq = Config.lookAttributes({})
		eq.Body = BODY
		local holder = Instance.new("Folder")
		holder.Parent = box
		local v = Visuals.createRoadster(holder, eq, Config)
		local root = v.PrimaryPart
		-- every part's place from its weld chain (detached build)
		local function placeOf(p, seen)
			seen = seen or {}
			if p == root then return CFrame.identity end
			if seen[p] then return nil end
			seen[p] = true
			for _, w in p:GetChildren() do
				if w:IsA("JointInstance") and w.Part1 == p and w.Part0 then
					local a = placeOf(w.Part0, seen)
					if a then return a * w.C0 * w.C1:Inverse() end
				end
			end
			for _, w in v:GetDescendants() do
				if w:IsA("JointInstance") and w.Part1 == p and w.Part0 and w.Parent ~= p then
					local a = placeOf(w.Part0, seen)
					if a then return a * w.C0 * w.C1:Inverse() end
				end
			end
			return root.CFrame:ToObjectSpace(p.CFrame)
		end
		local S, yokeParts = nil, {}
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") then
				if d.Name == "CenterScreen" then S = d end
				if string.sub(d.Name, 1, 4) == "Yoke" and d.Transparency < 1 then table.insert(yokeParts, d) end
			end
		end
		if not S then
			L("screen: the built car has NO CenterScreen")
		else
			local Sc = placeOf(S)
			local yfB = Visuals.yoke(v)
			L(string.format("screen: CenterScreen %.3f x %.3f at (%.3f, %.3f, %.3f) (row at %s); the built yoke's frame %s (row %s); %d yoke parts",
				S.Size.X, S.Size.Y, Sc.X, Sc.Y, Sc.Z, tostring(row.screen and row.screen.at), tostring(yfB and yfB.Position), tostring(yf and yf.Position), #yokeParts))
			-- yoke parts as boxes (an upper bound) or their meshes
			local Y = {}
			for _, p in yokeParts do
				local c = placeOf(p)
				local em = p:IsA("MeshPart") and p.MeshId ~= "" and meshOf(p.MeshId)
				local ms = if p:IsA("MeshPart") then p.MeshSize else p.Size
				Y[#Y + 1] = { p = p, c = c, em = em, sc = if em then Vector3.new(p.Size.X / ms.X, p.Size.Y / ms.Y, p.Size.Z / ms.Z) else nil, h = p.Size / 2 }
			end
			local function rayBox(o, d, e)
				local lo, ld = e.c:PointToObjectSpace(o), e.c:VectorToObjectSpace(d)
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
				return tmin
			end
			local function yokeHit(o, d)
				for _, e in Y do
					if e.em then
						local _, pt = e.em:RaycastLocal(e.c:PointToObjectSpace(o) / e.sc, e.c:VectorToObjectSpace(d) / e.sc)
						if pt then return e.p.Name end
					elseif rayBox(o, d, e) then
						return e.p.Name .. " (box)"
					end
				end
				return nil
			end
			local eye = row.eye
			local hid, n, by = 0, 0, {}
			local hw, hh = S.Size.X / 2, S.Size.Y / 2
			local pts = {}
			for i = 0, 8 do
				for j = 0, 4 do
					pts[#pts + 1] = Vector3.new(-hw + 2 * hw * i / 8, -hh + 2 * hh * j / 4, S.Size.Z / 2)
				end
			end
			for _, q in pts do
				local p = Sc * q
				local to = p - eye
				n += 1
				local d, wn = first(OPAQUE, eye, to * 0.995)
				local yk = yokeHit(eye, to * 0.995)
				if d or yk then
					hid += 1
					by[wn or yk] = (by[wn or yk] or 0) + 1
				end
			end
			local byT = {}
			for k, c in by do byT[#byT + 1] = k .. " " .. c end
			local toC = Sc.Position - eye
			local off = math.deg(math.acos(math.clamp(Sc.ZVector:Dot(-toC.Unit), -1, 1)))
			-- the screen's nearest point to the unturned yoke's parts (box corners / mesh vertices of the yoke against the display's box)
			local nearYoke = math.huge
			for _, e in Y do
				local vs = {}
				if e.em then
					for _, vid in e.em:GetVertices() do vs[#vs + 1] = e.c * (e.em:GetPosition(vid) * e.sc) end
				else
					for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do vs[#vs + 1] = e.c * Vector3.new(sx * e.h.X, sy * e.h.Y, sz * e.h.Z) end end end
				end
				for _, w in vs do
					local l = Sc:PointToObjectSpace(w)
					local dx = math.max(math.abs(l.X) - S.Size.X / 2 - 0.04, 0)
					local dy = math.max(math.abs(l.Y) - S.Size.Y / 2 - 0.04, 0)
					local dz = math.max(math.abs(l.Z) - S.Size.Z / 2 - 0.054, 0)
					nearYoke = math.min(nearYoke, math.sqrt(dx * dx + dy * dy + dz * dz))
				end
			end
			L(string.format("screen from the eye: %d of %d display points (9 x 5 grid) hidden [%s]; %.2f studs to its centre, %.1f deg off its face; the unturned yoke's nearest point %.3f from the bezel's box (section 8 of the kit check measures its full-turn sweep)",
				hid, n, table.concat(byT, ", "), toC.Magnitude, off, nearYoke))
			-- the bezel's rim (kit check section 8's 24 points: 9 along the top and the bottom, 3 up each side of its front face) seen from the
			-- eye, and what hides each hidden one (the template's opaque meshes, the yoke's parts)
			local Bz
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "ScreenBezel" then Bz = d end
			end
			if Bz then
				local Bc, Bs = placeOf(Bz), Bz.Size
				local rim = {}
				for i = 0, 8 do
					rim[#rim + 1] = { "top", Bc * Vector3.new((i / 4 - 1) * Bs.X / 2, Bs.Y / 2, Bs.Z / 2) }
					rim[#rim + 1] = { "bottom", Bc * Vector3.new((i / 4 - 1) * Bs.X / 2, -Bs.Y / 2, Bs.Z / 2) }
				end
				for j = 1, 3 do
					rim[#rim + 1] = { "left", Bc * Vector3.new(-Bs.X / 2, (j / 2 - 1) * Bs.Y / 2, Bs.Z / 2) }
					rim[#rim + 1] = { "right", Bc * Vector3.new(Bs.X / 2, (j / 2 - 1) * Bs.Y / 2, Bs.Z / 2) }
				end
				local hiddenR = {}
				for _, r in rim do
					local to = r[2] - eye
					local d, wn = first(OPAQUE, eye, to)
					local who = nil
					if d and d < to.Magnitude - 0.01 then who = wn .. string.format(" %.3f before it", to.Magnitude - d) end
					local yk = yokeHit(eye, to * ((to.Magnitude - 0.01) / to.Magnitude))
					if yk then who = (if who then who .. " + " else "") .. yk end
					if who then table.insert(hiddenR, r[1] .. " edge: " .. who) end
				end
				L(string.format("screen's bezel rim from the eye: %d of %d rim points hidden [%s]", #hiddenR, #rim, table.concat(hiddenR, "; ")))
			end
		end
		holder:Destroy()
	end
end)
pcall(function()
	box:Destroy()
end)
local w = workspace:FindFirstChild("_Cab2Cabin")
if w then
	w:Destroy()
end
local text = (if ok then "" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
_G.CAB2_MEASURE_TEXT = text
return text
