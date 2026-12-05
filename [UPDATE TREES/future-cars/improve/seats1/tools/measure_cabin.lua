-- seats1 (SEATS 2026-11-24): a candidate `seat` for a body, tried on its template's REAL meshes with the REAL default R15 seated THE GAME'S
-- WAY (the staged VehicleService addSeats + placeSeats and CharacterService fitSeat texts, as restand_dummies.lua; a sandbox BodyKits whose
-- row gets the candidate entry, nothing pushed), drawn by its joints in the seated pose (the held yoke when the entry has `elbow`), then
-- measured like cyclone1\tools\measure_heads.lua. LOCAL COPY cars2 only; everything it makes (Workspace._Seats1Cabin,
-- ServerStorage._Seats1C) is deleted before it returns; nothing in the place changes.
--   _G.SEATS1_CABIN = { body = "Devlo", seat = { hip = Vector3, passenger = Vector3?, headTop = number, elbow = Vector3? }, yoke = { at, tilt }? (the row's yoke
--   for this try: the held yoke needs one), desc = { HeightScale = 1.05, ... }? }
-- Reports, driver and passenger: the scale, the head's box top and centre; the head (box = upper bound, inscribed ellipsoid = lower bound
-- for a round head) against the body over it: the most THROUGH the outside (what shows from outside) and INTO the roof's underside; the
-- shoulders (UpperTorso + the outer upper arm over hip height + 1.0) against the side's inside (rays out from the hip's x) and outside
-- (rays in from x +-6); the seat of the pants (LowerTorso and the thighs' lower faces within 0.6 of the hip in z) INTO what is under it
-- (rays down from 0.5 over the hip); the feet into the floor under them. The body = every visible MeshPart but Interior, HeadLamp,
-- TailLamp and those in O.skip (nil = { "Interior" }: the modellers' new cabins are not uploaded; the Solo's old Interior is its cockpit
-- tub and canopy frame: { } there).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local HS = game:GetService("HttpService")
local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local AS = game:GetService("AssetService")
local Players = game:GetService("Players")
local O = _G.SEATS1_CABIN or {}
local BODY = O.body or "Devlo"
local I = "%5BUPDATE%20TREES/future-cars/improve/"
local function get(p)
	return (HS:GetAsync("http://127.0.0.1:58761/" .. p:gsub(" ", "%%20") .. "?t=" .. os.clock(), true):gsub("\r", ""))
end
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
for _, p in tpl:GetDescendants() do
	if p:IsA("MeshPart") and p.MeshId ~= "" and p.Transparency < 1 then
		local em = meshOf(p.MeshId)
		if em then
			local ms = p.MeshSize
			M[p.Name] = { em = em, c = tpl.PrimaryPart.CFrame:ToObjectSpace(p.CFrame), sc = Vector3.new(p.Size.X / ms.X, p.Size.Y / ms.Y, p.Size.Z / ms.Z) }
		end
	end
end
local SHELL = {}
local SKIP = { HeadLamp = true, TailLamp = true }
for _, n in O.skip or { "Interior" } do
	SKIP[n] = true
end
for n in M do
	if not SKIP[n] then
		table.insert(SHELL, n)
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

local G = CFrame.new(0, 3000, 0) -- the car's ground frame here
local box = SS:FindFirstChild("_Seats1C")
if box then
	box:Destroy()
end
box = Instance.new("Folder")
box.Name = "_Seats1C"
box.Parent = SS
local ws = workspace:FindFirstChild("_Seats1Cabin")
if ws then
	ws:Destroy()
end
local lines = { string.format("%s, seat %s", BODY, HS:JSONEncode({ hip = O.seat and O.seat.hip and tostring(O.seat.hip), headTop = O.seat and O.seat.headTop,
	elbow = O.seat and O.seat.elbow and tostring(O.seat.elbow) })) }
local ok, err = pcall(function()
	local a = Instance.new("ModuleScript")
	a.Name = "BodyKits"
	a.Source = get(I .. "seats1/stage/src/Shared/BodyKits.lua")
	a.Parent = box
	local b = Instance.new("ModuleScript")
	b.Name = "DriverPose"
	b.Source = get(I .. "seats1/stage/src/Shared/DriverPose.lua")
	b.Parent = box
	local BK, DP = require(a), require(b)
	BK.Rows[BODY] = table.clone(BK.Rows[BODY])
	BK.Rows[BODY].seat = O.seat
	if O.yoke then
		BK.Rows[BODY].yoke = O.yoke
	end
	local VS = get(I .. "seats1/stage/src/Server/Services/VehicleService.lua")
	local CS = get(I .. "seats1/stage/src/Server/Services/CharacterService.lua")
	local V = chunk(cut(VS, "local SEATS = {", "-- Chassis CFrame for a ground-level CFrame.") .. "\nreturn { addSeats = addSeats, placeSeats = placeSeats }",
		{ GROUP = "Default", BodyKits = BK }, "VS")
	local measureCS = chunk("return function(char)\n" .. cut(CS, "\t-- how far the head reaches above the root", "\tlocal function sitDown()")
		.. "\nreturn headUp, hipDrop, thighHalf\nend", {}, "measure")
	local fitSeat = chunk(cut(CS, "type Fit =", "function CharacterService:seat(") .. "\nreturn fitSeat",
		{ DriverPose = DP, SEAT_MIN_SCALE = BK.Seat.MinScale }, "fitSeat")
	ws = Instance.new("Model")
	ws.Name = "_Seats1Cabin"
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
	V.placeSeats(ws)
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
	for _, who in { { "DriverSeat", -1 }, { "PassengerSeat", 1 } } do
		local desc = Instance.new("HumanoidDescription")
		for k, v in O.desc or {} do
			desc[k] = v
		end
		local rig = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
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
		local seat = ws[who[1]]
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
			local yf = BK.yokeFrame(BK.Rows[BODY])
			local arm = yf and DP.armRig(rig, R, G, yf, spec.elbow)
			if arm then
				draw(rig, rootCF, DP.armPose(arm, 0))
				local worst = 0
				for _, side in { "Left", "Right" } do
					local g = rig[side .. "Hand"][side .. "GripAttachment"].WorldPosition
					worst = math.max(worst, (G:PointToObjectSpace(g) - yf * Vector3.new(if side == "Right" then 0.43 else -0.43, -0.01, 0)).Magnitude)
				end
				held = string.format("; held yoke at %s, the hands up to %.3f off the grips", tostring(yf.Position), worst)
			end
		end
		local own = rig:GetAttribute("RE_SeatScale") or rig:GetScale()
		local head = rig.Head
		local hc = G:ToObjectSpace(head.CFrame)
		local hip = G:PointToObjectSpace(rig.LowerTorso.Position)
		table.insert(lines, string.format("%s: x%.4f of its size; head box top %.3f, centre (%.2f, %.2f, %.2f); LowerTorso at (%.2f, %.2f, %.2f)%s",
			who[1], rig:GetScale() / own, hc.Y + head.Size.Y / 2, hc.X, hc.Y, hc.Z, hip.X, hip.Y, hip.Z, held))
		-- the head
		local h = head.Size / 2
		for _, shape in { "box", "ellipsoid" } do
			local through, into, tAt, iAt, tWho = -math.huge, -math.huge, "", "", ""
			for i = -4, 4 do
				for j = -4, 4 do
					for _, f in { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } } do
						local u, w = i / 4, j / 4
						local q = if f[1] ~= 0 then Vector3.new(f[1], u, w) elseif f[2] ~= 0 then Vector3.new(u, f[2], w) else Vector3.new(u, w, f[3])
						if shape == "ellipsoid" then
							q = q.Unit
						end
						local p = hc * (q * h)
						-- the roof's outside: the highest of five rays 0.04 apart (one ray can slip through a seam between two meshes)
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
						local du = first(SHELL, Vector3.new(p.X, hc.Y - 0.6, p.Z), Vector3.new(0, 4, 0))
						if du and p.Y - (hc.Y - 0.6 + du) > into then
							into, iAt = p.Y - (hc.Y - 0.6 + du), string.format("(%.2f, %.2f, %.2f)", p.X, p.Y, p.Z)
						end
					end
				end
			end
			table.insert(lines, string.format("   head as its %s: the most THROUGH the outside %.3f at %s (%s); the most INTO the roof's underside %.3f at %s",
				shape, through, tAt, tWho, into, iAt))
		end
		-- an eye for the row: at the face, as the Cyclone's (its eye = the seated head's centre + (0, 0.15, -0.35)); the nearest surface
		-- of the whole car (Interior too) along 26 directions within 1.5, and straight up
		do
			local E = hc.Position + Vector3.new(0, 0.15, -0.35)
			local ALLN = {}
			for n in M do
				table.insert(ALLN, n)
			end
			local least, lw = math.huge, ""
			for dx = -1, 1 do
				for dy = -1, 1 do
					for dz = -1, 1 do
						if dx ~= 0 or dy ~= 0 or dz ~= 0 then
							local d, wn = first(ALLN, E, Vector3.new(dx, dy, dz).Unit * 1.5)
							if d and d < least then
								least, lw = d, wn
							end
						end
					end
				end
			end
			local up, uw = first(ALLN, E, Vector3.new(0, 3, 0))
			table.insert(lines, string.format("   eye at the face (%.2f, %.2f, %.2f): the nearest surface %.3f (%s), straight up %s (%s)", E.X, E.Y, E.Z,
				least, lw, if up then string.format("%.3f", up) else "none", tostring(uw)))
		end
		-- the shoulders
		local side = who[2]
		local least, past, lAt = math.huge, -math.huge, ""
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
						past = math.max(past, side * (p.X - (side * 6 - side * dIn)))
					end
				end
			end
		end
		table.insert(lines, string.format("   shoulders / upper arms: the least gap to the side's inside %.3f (at %s; negative = into it), the most past the side's OUTSIDE %.3f (negative = inside)",
			least, lAt, past))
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
		local feet = -math.huge
		for _, pn in { "LeftFoot", "RightFoot" } do
			for _, p in meshPoints(rig[pn]) do
				local d = first(SHELL, Vector3.new(p.X, p.Y + 0.6, p.Z), Vector3.new(0, -3, 0))
				if d then
					feet = math.max(feet, (p.Y + 0.6 - d) - p.Y)
				end
			end
		end
		table.insert(lines, string.format("   the seat of the pants INTO what is under it %.3f at %s (%s); the feet into the floor %.3f (negative = over it)", butt, bAt, bWho, feet))
	end
end)
pcall(function()
	box:Destroy()
end)
local w = workspace:FindFirstChild("_Seats1Cabin")
if w then
	w:Destroy()
end
return (if ok then "" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
