-- HALO ROBBERY 2026-11-25: A COPY of backups/2026-11-20-garage-bank/tools/clerk_check.lua for Halo City's bank (contract S4b), written by
-- fixes/stage_halo_robbery/check/make_studio_checks.py: 2 lines changed there (each marked HALO ROBBERY 2026-11-25); every other line is the standing tool's.
--[[
	clerk_check.lua: the bank lobby's sleeping clerk, checked by numbers (edit mode, READ-ONLY: nothing is parented anywhere).
	Run in the main place's EDIT DataModel (execute_luau); the files come from disk through the local relay (127.0.0.1:58761),
	so it checks what is written, before or after a push.

	It builds the clerk UNPARENTED with the controller's own code (Controllers/BankClerkController.make with the disk
	BankClerk, CineRig and IntroCast), so the check and the game run the same build, pose and freeze. The desk is checked
	where the builder's prop line WILL put it (BankClerk.Desk, through the builder's own placement formula on
	ServerStorage.ToolboxProps.ReceptionDesk), and the place's desk is compared with that.

	Returns "checks n, fails m", the key numbers, every failure, a side view (u, y) and a top view (u, d) of the posed body
	(part: centre and box extent in the bank frame).

	ASLEEP (v5 / v5b, 2026-11-21: breathing, a bubble at his mouth, Zs over his head, the snore; BankClerk.Sleep): the
	same unparented clerk is drawn frame by frame through BankClerkController.animate(sleep, now, cameraCFrame) at chosen
	clock times (no RenderStep in edit mode; no Sound plays unparented, so the clock alone drives it): the frozen pose at
	phase 0, three whole breaths every 1/30 s (two fake cameras), the travel of the shoulders (and how much of it is up) /
	head / hands against the coordinator's second set of limits, the backrest, the hands on the thighs, parts that
	aren't jointed, the drawn bubble (its sphere on the mouth corner, its board at the sphere's near point, clear of the
	chest, arms, desk and chair), the three Zs (rising, never east, in the room, never overlapping on screen from either
	camera), every new part's flags, the parts that must never be written, the cost of a frame, the breath catching up
	with a stand-in playing snore, the waist staying closed under the chest's lift (both meshes' precise shapes). The
	controller's own switching (near = bound + snoring, far = unbound + silent + back at rest + hidden, removed = silent)
	runs on the fake world with a fake RunService that records BindToRenderStep / UnbindFromRenderStep and a fake
	SoundService that hands out a stand-in SFX SoundGroup.
	It yields (task.wait) between its parts, so no stretch of it holds Studio for long (the avatar builds take ~0.3 s each).

	LOOKS (v8c, 2026-11-21: each new bank its own clerk; BankHeist.Places `clerkLook`, BankClerk.Looks), counted apart
	(the head line's third number; Downtown's checks and the places' are what they were): for the two looks the list's
	banks name (jackpot: croupier, coral: summer): the row's key gives that look (and Downtown's row, with none, gives
	BankClerk.Look); every item is on IntroCast's free lists and the head is the "Man Face" the bubble's mouth corner was
	measured on; it is not Downtown's look nor the other one; the dressed avatar builds through the controller's own
	make(origin, deps, look); 26 parts, the same as Downtown's; every body part that look's skin colour; frozen; every
	body part, the chair and the sleep effects' start exactly where Downtown's are (the same pose, chair and bubble
	point: nothing but the look differs); its hair clear of the wall and the desk, its box against the backrest printed
	beside Downtown's. And the controller itself, on the fake world: at a pretend place whose row says clerkLook
	"summer" it builds THAT clerk (his shirt, trousers and hair the summer look's), at one with no key Downtown's.

	Run (main window, edit DataModel only), the whole file through the relay:
	  local HS = game:GetService("HttpService")
	  return loadstring(HS:GetAsync("http://127.0.0.1:58761/backups/2026-11-20-garage-bank/tools/clerk_check.lua?t=" .. os.clock(), true))()
]]

local HS = game:GetService("HttpService")
local SS = game:GetService("ServerStorage")
local function source(path: string): string
	return HS:GetAsync("http://127.0.0.1:58761/" .. path .. "?t=" .. os.clock(), true)
end
local function load(path: string): any
	local f, err = loadstring(source(path), "=" .. path)
	assert(f, err)
	return f()
end

-- (v10) _G.GB_CLERK_STAGE = true (read once and cleared): BankClerk and BankHeist are the STAGED files of v10
-- (backups/2026-11-20-garage-bank/stage_v10/src), before their push; none: src's, as before
local STAGE10 = _G.GB_CLERK_STAGE == true
_G.GB_CLERK_STAGE = nil
local SHARED10 = if STAGE10 then "%5Bupdate%202%20tree/map-expansion/fixes/stage_halo_robbery/src/Shared/" else "src/Shared/" -- (HALO ROBBERY 2026-11-25: the stage's)
local BC = load(SHARED10 .. "BankClerk.lua")
local Ctl = load("src/Client/Controllers/BankClerkController.lua")
local Rig = load("src/Shared/AdminAbuse/CineRig.lua")
local IntroCast = load("src/Shared/IntroCast.lua")

local checks, fails = 0, {}
local placesChecks = 0 -- (v8a) the checks of the PLACES part, counted apart from the ones this file had
local looksChecks = 0 -- (v8c) the checks of the LOOKS part, counted apart too
local lines = {}
local function check(name: string, ok: boolean, detail: string?)
	checks += 1
	if not ok then
		table.insert(fails, name .. (if detail then ": " .. detail else ""))
	end
end
local function note(s: string)
	table.insert(lines, s)
end
local function f2(x: number): string
	return string.format("%.2f", x)
end
local function f3(x: number): string
	return string.format("%.3f", x)
end

local bank = workspace.Map.GarageBank.Bank
local originPart = bank.Heist.Origin
local O = originPart.CFrame

-- bank frame (u, y, d) of a world point
local function uyd(p: Vector3): Vector3
	local q = O:PointToObjectSpace(p)
	return Vector3.new(q.X, q.Y, -q.Z)
end

-- oriented boxes: { cf, size }
local function ext(cf: CFrame, s: Vector3, axis: Vector3): number
	return math.abs(cf.RightVector:Dot(axis)) * s.X / 2 + math.abs(cf.UpVector:Dot(axis)) * s.Y / 2 + math.abs(cf.LookVector:Dot(axis)) * s.Z / 2
end
-- SAT: > 0 = penetration depth (the smallest overlap over the 15 axes), <= 0 = apart by that much on some axis
local function pen(a: CFrame, sa: Vector3, b: CFrame, sb: Vector3): number
	local axes = { a.RightVector, a.UpVector, a.LookVector, b.RightVector, b.UpVector, b.LookVector }
	for _, u in { a.RightVector, a.UpVector, a.LookVector } do
		for _, v in { b.RightVector, b.UpVector, b.LookVector } do
			local c = u:Cross(v)
			if c.Magnitude > 1e-6 then
				table.insert(axes, c.Unit)
			end
		end
	end
	local d = b.Position - a.Position
	local best = math.huge
	for _, ax in axes do
		local ov = ext(a, sa, ax) + ext(b, sb, ax) - math.abs(d:Dot(ax))
		if ov < best then
			best = ov
		end
	end
	return best
end
local UP_W = O.UpVector
local EAST_W = O.RightVector
local function lowest(cf: CFrame, s: Vector3): number -- bank y of the box's lowest point
	return uyd(cf.Position).Y - ext(cf, s, UP_W)
end
local function highest(cf: CFrame, s: Vector3): number
	return uyd(cf.Position).Y + ext(cf, s, UP_W)
end
local function eastmost(cf: CFrame, s: Vector3): number -- bank u
	return uyd(cf.Position).X + ext(cf, s, EAST_W)
end

---------------------------------------------------------------------------------------------------------------------
-- the desk where the builder's line puts it: prop("ReceptionDesk", "Counter", u, d, turn)
---------------------------------------------------------------------------------------------------------------------
local srcDesk = SS.ToolboxProps.ReceptionDesk
local function placeDesk(u: number, d: number, turnDeg: number): { { cf: CFrame, size: Vector3 } }
	local cf0, size0 = srcDesk:GetBoundingBox()
	local want = O * CFrame.new(u, size0.Y / 2, -d) * CFrame.Angles(0, math.rad(turnDeg), 0)
	local out = {}
	for _, p in srcDesk:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(out, { cf = want * cf0:ToObjectSpace(p.CFrame), size = p.Size })
		end
	end
	return out
end
local desk = placeDesk(BC.Desk.u, BC.Desk.d, BC.Desk.turn)
check("desk: 39 parts", #desk == 39, tostring(#desk))
-- the formula against the place's desk: it is either still at the old line (15.5, 23, 90) or already at the new one
local live = {}
for _, p in bank.Props.Counter:GetDescendants() do
	if p:IsA("BasePart") then
		table.insert(live, p)
	end
end
local function offFrom(list): number
	local worst = 0
	for _, p in live do
		local best = math.huge
		for _, q in list do
			if (q.size - p.Size).Magnitude < 1e-3 then
				best = math.min(best, (q.cf.Position - p.Position).Magnitude + (q.cf.LookVector - p.CFrame.LookVector).Magnitude)
			end
		end
		worst = math.max(worst, best)
	end
	return worst
end
local offNew, offOld = offFrom(desk), offFrom(placeDesk(15.5, 23, 90))
local deskState = if offNew < 0.01 then "the place's desk is already at the new line" elseif offOld < 0.01 then "the place's desk is still at the old line (15.5, 23, pi/2): the builder line is not applied yet" else "the place's desk matches neither line"
check("desk: the builder's formula reproduces the place's desk (old or new line)", offNew < 0.01 or offOld < 0.01, "new " .. f3(offNew) .. " old " .. f3(offOld))
local main = desk[1]
for _, q in desk do
	if q.size.X * q.size.Y * q.size.Z > main.size.X * main.size.Y * main.size.Z then
		main = q
	end
end
local deskTop = highest(main.cf, main.size)
local deskEast = eastmost(main.cf, main.size)
local deskWest, deskN, deskS = math.huge, -math.huge, math.huge
for _, q in desk do
	local c = uyd(q.cf.Position)
	deskWest = math.min(deskWest, c.X - ext(q.cf, q.size, EAST_W))
	local e = ext(q.cf, q.size, O.LookVector)
	deskS = math.min(deskS, c.Z - e)
	deskN = math.max(deskN, c.Z + e)
end
local deskEastAll = -math.huge
for _, q in desk do
	deskEastAll = math.max(deskEastAll, eastmost(q.cf, q.size))
end

-- the lobby's walls and floor (bank frame)
local wallE = bank.Body.WallE
local WALL_U = uyd(wallE.Position).X - wallE.Size.X / 2 -- 19.5
local FLOOR_Y = 0
local CEIL_Y = uyd(bank.Body.Ceiling.Position).Y - bank.Body.Ceiling.Size.Y / 2
check("desk: >= 2 studs from the east wall", WALL_U - deskEastAll >= 2, f2(WALL_U - deskEastAll))
-- the walking line front door (u 0, d 11) -> hall door (u -13.5, d 34): its distance to the desk's footprint
local function segDist(px: number, pz: number): number
	local ax, az, bx, bz = 0, 11, -13.5, 34
	local vx, vz = bx - ax, bz - az
	local t = math.clamp(((px - ax) * vx + (pz - az) * vz) / (vx * vx + vz * vz), 0, 1)
	return math.sqrt((ax + vx * t - px) ^ 2 + (az + vz * t - pz) ^ 2)
end
local walk = math.huge
for _, u in { deskWest, deskEastAll } do
	for _, d in { deskS, deskN } do
		walk = math.min(walk, segDist(u, d))
	end
end
check("desk: clear of the walking line door -> hall door", walk >= 3 and deskWest > 0, f2(walk))
check("desk: inside the lobby (u -19.5..19.5, d 12.5..34)", deskWest > -19.5 and deskEastAll < 19.5 and deskS > 12.5 and deskN < 34, string.format("u %s..%s d %s..%s", f2(deskWest), f2(deskEastAll), f2(deskS), f2(deskN)))

---------------------------------------------------------------------------------------------------------------------
-- the clerk, built by the controller's code with the disk modules, unparented
---------------------------------------------------------------------------------------------------------------------
local t0 = os.clock()
local model, why, sleep = Ctl.make(O, { BankClerk = BC, Rig = Rig, Body = IntroCast.Config.Body })
local buildTime = os.clock() - t0
check("built", model ~= nil, tostring(why))
if not model then
	return "checks " .. checks .. ", fails " .. #fails .. "\n" .. table.concat(fails, "\n")
end
check("unparented", model.Parent == nil)
local clerk = model:FindFirstChild("Clerk") :: Model
local chairM = model:FindFirstChild("Chair") :: Model
check("has Clerk and Chair", clerk ~= nil and chairM ~= nil)

local parts: { [string]: BasePart } = {}
local all: { BasePart } = {}
for _, d in model:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(all, d)
		if d:IsDescendantOf(clerk) then
			parts[BC.keyOf(d)] = d
		end
	end
end
local chair: { [string]: BasePart } = {}
for _, p in chairM:GetChildren() do
	if p:IsA("BasePart") then
		chair[p.Name] = p
	end
end
local BODY = { "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }
local nBody = 0
for _, k in BODY do
	if parts[k] then
		nBody += 1
	end
end
check("all 15 body parts", nBody == 15, tostring(nBody))
local nChair = #chairM:GetChildren()
check("chair: at most 5 parts", nChair >= 1 and nChair <= 5, tostring(nChair))
local sleepM = model:FindFirstChild("Sleep") :: Model?
local nSleep = 0
if sleepM then
	for _, d in sleepM:GetDescendants() do
		if d:IsA("BasePart") then
			nSleep += 1
		end
	end
end
note(string.format("parts: %d (body %d + root box %d + accessories %d + chair %d + sleep effects %d), instances %d (the sleep model %d), build %.2f s",
	#all, nBody, if parts.HumanoidRootPart then 1 else 0, #all - nBody - nChair - nSleep - (if parts.HumanoidRootPart then 1 else 0), nChair, nSleep,
	#model:GetDescendants(), if sleepM then #sleepM:GetDescendants() + 1 else 0, buildTime))

-- frozen: anchored, nothing jointed / colliding / touched / queried / shadowed, no scripts / sounds / animator, no name or bar
local bad = {}
for _, p in all do
	if not p.Anchored then table.insert(bad, p.Name .. " unanchored") end
	if p.CanCollide then table.insert(bad, p.Name .. " CanCollide") end
	if p.CanTouch then table.insert(bad, p.Name .. " CanTouch") end
	if p.CanQuery then table.insert(bad, p.Name .. " CanQuery") end
	if p.CastShadow then table.insert(bad, p.Name .. " CastShadow") end
	if p:IsDescendantOf(clerk) and p.CollisionGroup ~= "HeistNpcBody" then table.insert(bad, p.Name .. " group " .. p.CollisionGroup) end
end
check("frozen parts: anchored, no collide / touch / query / shadow, body in HeistNpcBody", #bad == 0, table.concat(bad, ", "))
local kinds = {}
local zBoards, bubbleBoards, snores = 0, 0, 0
for _, d in model:GetDescendants() do
	-- (v5: the three "Z" boards are SurfaceGuis named "Z" on the Sleep model's Z parts; v5b: + the bubble's board, a
	-- SurfaceGui named "Bubble" on the Sleep model's part Bubble, and the one snore, a Sound named "Snore" in his Head
	-- with the configured id; any other board or sound still fails)
	local onPart = d.Parent ~= nil and sleepM ~= nil and (d.Parent :: Instance).Parent == sleepM
	local isZ = d:IsA("SurfaceGui") and d.Name == "Z" and onPart and (d.Parent :: Instance).Name:match("^Z%d$") ~= nil
	local isBubble = d:IsA("SurfaceGui") and d.Name == "Bubble" and onPart and (d.Parent :: Instance).Name == "Bubble"
	local isSnore = d:IsA("Sound") and d.Name == "Snore" and d.Parent == clerk:FindFirstChild("Head") and BC.Sleep ~= nil
		and (d :: Sound).SoundId == "rbxassetid://" .. tostring(BC.Sleep.Sound.Id)
	if isZ then
		zBoards += 1
	elseif isBubble then
		bubbleBoards += 1
	elseif isSnore then
		snores += 1
	elseif d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") or d:IsA("NoCollisionConstraint") or d:IsA("LuaSourceContainer") or d:IsA("Sound")
		or d:IsA("Animator") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") or d:IsA("ClickDetector") or d:IsA("SurfaceGui") then
		kinds[d.ClassName] = (kinds[d.ClassName] or 0) + 1
	end
end
local kl = {}
for k, n in kinds do
	table.insert(kl, k .. " x" .. n)
end
local sleepOn = BC.Sleep ~= nil and BC.Sleep.Enabled
check("no joints, constraints, scripts, sounds, animator, prompts or boards (but the three Z boards, the bubble's board and the one snore)",
	#kl == 0 and zBoards == (if sleepOn then BC.Sleep.Z.Count else 0) and bubbleBoards == (if sleepOn then 1 else 0) and snores == (if sleepOn and BC.Sleep.Sound.Enabled then 1 else 0),
	table.concat(kl, ", ") .. " Z boards " .. zBoards .. ", bubble boards " .. bubbleBoards .. ", snores " .. snores)
local hum = clerk:FindFirstChildOfClass("Humanoid")
check("humanoid kept for the clothes", hum ~= nil and clerk:FindFirstChildOfClass("Shirt") ~= nil and clerk:FindFirstChildOfClass("Pants") ~= nil)
if hum then
	check("no name, no health bar", hum.DisplayDistanceType == Enum.HumanoidDisplayDistanceType.None and hum.HealthDisplayType == Enum.HumanoidHealthDisplayType.AlwaysOff and hum.NameDisplayDistance == 0)
	check("no state machine", hum.EvaluateStateMachine == false and hum.PlatformStand == true)
end
-- the skin rule (PedController, 2026-11-21): every body part the skin colour where no clothing covers it
local off = {}
for _, k in BODY do
	local p = parts[k]
	if p and (p.Color.R - BC.Look.skin.R) ^ 2 + (p.Color.G - BC.Look.skin.G) ^ 2 + (p.Color.B - BC.Look.skin.B) ^ 2 > 1e-4 then
		table.insert(off, k)
	end
end
check("skin rule: all 15 body parts are the skin colour", #off == 0, table.concat(off, ", "))
local fc = parts.Head and parts.Head:FindFirstChildOfClass("FaceControls")
if fc then
	local fOK = true
	for name, v in BC.Face do
		if math.abs((fc :: any)[name] - v) > 1e-3 then
			fOK = false
		end
	end
	check("face set (eyes shut, mouth open)", fOK)
end

---------------------------------------------------------------------------------------------------------------------
-- the pose by numbers
---------------------------------------------------------------------------------------------------------------------
local function P(k: string): BasePart
	return parts[k]
end
local seatTop = BC.Seat.y
local cushion, back = chair.Cushion, chair.Back
-- hips on the seat
local low = math.huge
for _, k in { "LowerTorso", "LeftUpperLeg", "RightUpperLeg" } do
	low = math.min(low, lowest(P(k).CFrame, P(k).Size))
end
note("hips: lowest point of the pelvis / thighs " .. f3(low) .. ", seat top " .. f3(seatTop) .. " (gap " .. f3(low - seatTop) .. ")")
check("hips on the seat (|gap| <= 0.05)", math.abs(low - seatTop) <= 0.05, f3(low - seatTop))
check("seat cushion's top = Seat.y", cushion ~= nil and math.abs(highest(cushion.CFrame, cushion.Size) - seatTop) < 0.01)
-- the joints' pivots: the frozen clerk has no joints left, so their offsets come from a second rig built the same way
-- (unparented, destroyed at once); a pivot = its parent part's posed CFrame * C0
local J = {}
do
	local look = { head = BC.Look.head, hair = BC.Look.hair, shirt = BC.Look.shirt, pants = BC.Look.pants, skin = BC.Look.skin, suit = BC.Look.skin, legs = BC.Look.skin }
	local raw = Rig.fromLook(look, IntroCast.Config.Body)
	Rig.new(raw, nil)
	raw:ScaleTo(BC.Scale)
	local mm = BC.measure(raw)
	for _, l in mm.links do
		J[l.name] = l
	end
	raw:Destroy()
end
local function jointAt(name: string): Vector3 -- a joint's pivot (world), from its parent part's posed CFrame
	local l = J[name]
	return P(l.p0).CFrame * l.c0.Position
end
local hipsMid = (jointAt("LeftHip") + jointAt("RightHip")) / 2
local hipsLocal = cushion.CFrame:PointToObjectSpace(hipsMid)
check("hips over the cushion", math.abs(hipsLocal.X) < cushion.Size.X / 2 and math.abs(hipsLocal.Z) < cushion.Size.Z / 2, f2(hipsLocal.X) .. ", " .. f2(hipsLocal.Z))
for _, side in { "Left", "Right" } do
	local hip, knee, ankle = jointAt(side .. "Hip"), jointAt(side .. "Knee"), jointAt(side .. "Ankle")
	local th = knee - hip
	local thighDeg = math.deg(math.asin(math.clamp(th.Unit:Dot(UP_W), -1, 1)))
	local sh = ankle - knee
	local kneeDeg = math.deg(math.acos(math.clamp(th.Unit:Dot(sh.Unit), -1, 1)))
	local foot = P(side .. "Foot")
	local sole = lowest(foot.CFrame, foot.Size)
	local flat = math.deg(math.acos(math.clamp(foot.CFrame.UpVector:Dot(UP_W), -1, 1)))
	note(string.format("%s leg: thigh %+.1f deg from level, knee bent %.1f deg, sole %.3f over the floor, foot %.1f deg from flat", side, thighDeg, kneeDeg, sole, flat))
	check(side .. " thigh level (<= 6 deg)", math.abs(thighDeg) <= 6, f2(thighDeg))
	check(side .. " knee bent 70..115 deg", kneeDeg >= 70 and kneeDeg <= 115, f2(kneeDeg))
	check(side .. " foot on the floor (sole within 0.05)", math.abs(sole - FLOOR_Y) <= 0.05, f3(sole))
	check(side .. " foot flat (<= 8 deg)", flat <= 8, f2(flat))
end
-- the back on the backrest, the trunk reclined, the head lolled
local ut = P("UpperTorso")
local backGap = pen(ut.CFrame, ut.Size, back.CFrame, back.Size)
note("back against the backrest: box overlap " .. f3(backGap) .. " (> 0 = touching / into it)")
check("back resting on the backrest (-0.08 .. 0.15)", backGap >= -0.08 and backGap <= 0.15, f3(backGap))
local recline = math.deg(math.acos(math.clamp(ut.CFrame.UpVector:Dot(UP_W), -1, 1)))
local backward = ut.CFrame.UpVector:Dot(-ut.CFrame.LookVector) -- (the UpVector leaning to the back)
local facing = BC.seatFrame(O).LookVector
local lean = ut.CFrame.UpVector:Dot(facing)
note(string.format("trunk reclined %.1f deg from upright (toward the back: %s)", recline, tostring(lean < 0)))
check("trunk reclined 12..35 deg, backward", recline >= 12 and recline <= 35 and lean < 0, f2(recline))
local head = P("Head")
local loll = math.deg(math.acos(math.clamp(head.CFrame.UpVector:Dot(ut.CFrame.UpVector), -1, 1)))
local side = head.CFrame.UpVector:Dot(ut.CFrame.RightVector)
note(string.format("head lolled %.1f deg from the chest's line (to the %s), face looking %s", loll, if side > 0 then "right" else "left", if head.CFrame.LookVector:Dot(UP_W) > 0 then "up" else "down"))
check("head lolled 15..50 deg", loll >= 15 and loll <= 50, f2(loll))
note("head / chest boxes overlap " .. f3(pen(head.CFrame, head.Size, ut.CFrame, ut.Size)) .. " (jointed at the neck, so not counted as a clash; any tilt of a box head on a box chest does this, standing upright it is 0.06)")
-- the head-down pose's measures, for the record (this pose has the hands in the lap and the head over the chest)
do
	local s = {}
	for _, k in { "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand" } do
		table.insert(s, string.format("%s %+.2f", k, lowest(P(k).CFrame, P(k).Size) - deskTop))
	end
	note("arms' lowest points against the desk's top (" .. f3(deskTop) .. "): " .. table.concat(s, ", "))
	local armTop = -math.huge
	for _, k in { "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand" } do
		armTop = math.max(armTop, highest(P(k).CFrame, P(k).Size))
	end
	note(string.format("head's lowest point %.3f, the arms' highest %.3f (%.2f apart)", lowest(head.CFrame, head.Size), armTop, lowest(head.CFrame, head.Size) - armTop))
end
-- hands resting on the body (belly / lap)
for _, s in { "Left", "Right" } do
	local h = P(s .. "Hand")
	local best, on = -math.huge, ""
	for _, k in { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg" } do
		local v = pen(h.CFrame, h.Size, P(k).CFrame, P(k).Size)
		if v > best then
			best, on = v, k
		end
	end
	note(s .. " hand resting on the " .. on .. ": box overlap " .. f3(best))
	check(s .. " hand resting on the body (-0.08 .. 0.15)", best >= -0.08 and best <= 0.15, on .. " " .. f3(best))
end

---------------------------------------------------------------------------------------------------------------------
-- nothing through the desk, the wall, the floor, the chair
---------------------------------------------------------------------------------------------------------------------
local worstDesk, worstDeskWho = -math.huge, ""
local nearDesk = math.huge
for _, k in BODY do
	local p = P(k)
	for i, q in desk do
		local v = pen(p.CFrame, p.Size, q.cf, q.size)
		if v > worstDesk then
			worstDesk, worstDeskWho = v, k .. " / desk part " .. i
		end
		nearDesk = math.min(nearDesk, -v)
	end
end
note("desk: deepest body part into a desk part " .. f3(math.max(worstDesk, 0)) .. " (" .. worstDeskWho .. "); nearest gap " .. f3(nearDesk))
check("nothing in the desk (<= 0.15)", worstDesk <= 0.15, worstDeskWho .. " " .. f3(worstDesk))
check("the body clear of the desk (gap >= 0.1)", nearDesk >= 0.1, f3(nearDesk))
local worstWall, worstFloor, worstCeil = -math.huge, -math.huge, -math.huge
local wallWho, floorWho = "", ""
for _, k in BODY do
	local p = P(k)
	local e = eastmost(p.CFrame, p.Size) - WALL_U
	if e > worstWall then worstWall, wallWho = e, k end
	local f = FLOOR_Y - lowest(p.CFrame, p.Size)
	if f > worstFloor then worstFloor, floorWho = f, k end
	worstCeil = math.max(worstCeil, highest(p.CFrame, p.Size) - CEIL_Y)
end
note("wall: nearest body part " .. f3(-worstWall) .. " from the east wall (" .. wallWho .. "); floor: deepest " .. f3(math.max(worstFloor, 0)) .. " (" .. floorWho .. ")")
check("nothing through the east wall (<= 0.15)", worstWall <= 0.15, wallWho .. " " .. f3(worstWall))
check("nothing through the floor (<= 0.15)", worstFloor <= 0.15, floorWho .. " " .. f3(worstFloor))
check("nothing through the ceiling", worstCeil <= 0)
local worstChair, chairWho = -math.huge, ""
for _, k in BODY do
	for n, c in chair do
		local v = pen(P(k).CFrame, P(k).Size, c.CFrame, c.Size)
		if v > worstChair then
			worstChair, chairWho = v, k .. " / " .. n
		end
	end
end
note("chair: deepest body part into it " .. f3(math.max(worstChair, 0)) .. " (" .. chairWho .. ")")
check("body not through the chair (<= 0.15)", worstChair <= 0.15, chairWho .. " " .. f3(worstChair))
local chairDesk, chairWall, chairFloor = -math.huge, -math.huge, -math.huge
local baseLow = math.huge
for _, c in chair do
	for _, q in desk do
		chairDesk = math.max(chairDesk, pen(c.CFrame, c.Size, q.cf, q.size))
	end
	chairWall = math.max(chairWall, eastmost(c.CFrame, c.Size) - WALL_U)
	chairFloor = math.max(chairFloor, FLOOR_Y - lowest(c.CFrame, c.Size))
	baseLow = math.min(baseLow, lowest(c.CFrame, c.Size))
end
check("chair clear of the desk", chairDesk <= 0, f3(chairDesk))
check("chair clear of the east wall", chairWall <= 0, f3(chairWall))
check("chair standing on the floor (lowest within 0.02)", math.abs(baseLow - FLOOR_Y) <= 0.02, f3(baseLow))
-- body parts not through each other (beyond the joints' own overlap)
local worstSelf, selfWho = -math.huge, ""
for _, pair in { { "LeftHand", "RightHand" }, { "LeftLowerArm", "RightLowerArm" }, { "LeftLowerArm", "UpperTorso" }, { "RightLowerArm", "UpperTorso" },
	{ "LeftLowerArm", "LowerTorso" }, { "RightLowerArm", "LowerTorso" }, { "LeftHand", "UpperTorso" }, { "RightHand", "UpperTorso" },
	{ "LeftUpperLeg", "RightUpperLeg" }, { "LeftLowerLeg", "RightLowerLeg" }, { "LeftFoot", "RightFoot" }, { "Head", "LeftUpperArm" }, { "Head", "RightUpperArm" },
	{ "LeftLowerArm", "LeftUpperLeg" }, { "RightLowerArm", "RightUpperLeg" }, { "LeftHand", "LeftUpperLeg" }, { "RightHand", "RightUpperLeg" } } do
	local v = pen(P(pair[1]).CFrame, P(pair[1]).Size, P(pair[2]).CFrame, P(pair[2]).Size)
	if v > worstSelf then
		worstSelf, selfWho = v, pair[1] .. " / " .. pair[2]
	end
end
note("self: deepest overlap of two body parts that aren't jointed " .. f3(math.max(worstSelf, 0)) .. " (" .. selfWho .. ")")
check("no body part through another (<= 0.15)", worstSelf <= 0.15, selfWho .. " " .. f3(worstSelf))
-- the hair (an accessory: its box is looser than its mesh; only wall / desk / backrest)
for key, p in parts do
	if key:find("Handle") then
		local w = eastmost(p.CFrame, p.Size) - WALL_U
		local dd = -math.huge
		for _, q in desk do
			dd = math.max(dd, pen(p.CFrame, p.Size, q.cf, q.size))
		end
		note(key .. ": " .. f3(-w) .. " from the wall, " .. f3(math.max(dd, 0)) .. " into the desk, " .. f3(math.max(pen(p.CFrame, p.Size, back.CFrame, back.Size), 0)) .. " into the backrest (its box)")
		check(key .. " clear of the wall and the desk", w <= 0.15 and dd <= 0.15)
	end
end
-- the clerk and chair inside the lobby
local minU, maxU, minD, maxD = math.huge, -math.huge, math.huge, -math.huge
for _, p in all do
	local c = uyd(p.Position)
	local eu, ed = ext(p.CFrame, p.Size, EAST_W), ext(p.CFrame, p.Size, O.LookVector)
	minU, maxU = math.min(minU, c.X - eu), math.max(maxU, c.X + eu)
	minD, maxD = math.min(minD, c.Z - ed), math.max(maxD, c.Z + ed)
end
note(string.format("clerk + chair span u %.2f..%.2f, d %.2f..%.2f; the desk u %.2f..%.2f (staff face %.2f, top %.3f), d %.2f..%.2f; east wall %.2f; %s",
	minU, maxU, minD, maxD, deskWest, deskEastAll, deskEast, deskTop, deskS, deskN, WALL_U, deskState))
check("clerk + chair between the desk and the east wall", minU >= deskEast - 0.05 and maxU <= WALL_U, f2(minU) .. ".." .. f2(maxU))
check("clerk + chair inside the lobby's d range", minD > 12.5 and maxD < 34)

---------------------------------------------------------------------------------------------------------------------
-- ASLEEP (v5 / v5b): the breathing, the bubble, the Zs and the snore, drawn through the controller's own animate() at
-- chosen clock times (the clock's zero t0 = 0 until the effects start, as the check leaves it)
---------------------------------------------------------------------------------------------------------------------
task.wait() -- (Studio gets a frame between the parts of this check)
local S = BC.Sleep
check("sleep: built (Sleep.Enabled; make's third result; a model 'Sleep' in his model)", S ~= nil and S.Enabled == true and sleep ~= nil and sleepM ~= nil)
local function boxDist(p: Vector3, cf: CFrame, s: Vector3): number -- a point to an oriented box (0 inside)
	local q = cf:PointToObjectSpace(p)
	local c = Vector3.new(math.clamp(q.X, -s.X / 2, s.X / 2), math.clamp(q.Y, -s.Y / 2, s.Y / 2), math.clamp(q.Z, -s.Z / 2, s.Z / 2))
	return (q - c).Magnitude
end
local function cornersOf(cf: CFrame, s: Vector3): { Vector3 }
	local t = {}
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				table.insert(t, cf * Vector3.new(x * s.X / 2, y * s.Y / 2, z * s.Z / 2))
			end
		end
	end
	return t
end
local function cfOff(a: CFrame, b: CFrame): number -- how far apart two CFrames are (position, and each axis)
	return math.max((a.Position - b.Position).Magnitude, (a.RightVector - b.RightVector).Magnitude, (a.UpVector - b.UpVector).Magnitude, (a.LookVector - b.LookVector).Magnitude)
end
local PB = BC.period() -- s a breath (the snore's beat with the sync on)
local T0 = (1000 - BC.shift()) * PB -- a clock time at phase 0 (1000 whole breaths)
local camA = CFrame.lookAt(O * Vector3.new(0, 7, -22), parts.Head.Position) -- the lobby's middle, 18 studs off
local camB = CFrame.lookAt(O * Vector3.new(-2, 6, -12), parts.Head.Position) -- inside the front door, 22 studs off
if sleep and sleepM and S then
	-- the new parts and instances
	local eff = {}
	for _, d in sleepM:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(eff, d)
		end
	end
	check("sleep: 4 parts (the bubble's board, three Z boards) and 24 instances in its model", #eff == 4 and #sleep.effects == 4 and #sleepM:GetDescendants() + 1 == 24, #eff .. " parts, " .. (#sleepM:GetDescendants() + 1) .. " instances")
	check("counts: 26 parts and 212 instances in all (the clerk and chair as before, 22 / 187, + the sleep model's 4 / 24 + the snore)", #all == 26 and #model:GetDescendants() == 212,
		#all .. " parts, " .. #model:GetDescendants() .. " instances")
	local badFlags = {}
	for _, p in eff do
		if not p.Anchored then table.insert(badFlags, p.Name .. " unanchored") end
		if p.CanCollide or p.CanTouch or p.CanQuery then table.insert(badFlags, p.Name .. " collides / touches / queried") end
		if p.CastShadow then table.insert(badFlags, p.Name .. " casts a shadow") end
		if not p.Massless then table.insert(badFlags, p.Name .. " not massless") end
		if p:IsA("Part") and (p.TopSurface ~= Enum.SurfaceType.Smooth or p.BottomSurface ~= Enum.SurfaceType.Smooth) then table.insert(badFlags, p.Name .. " studs") end
		if p.Material == Enum.Material.Glass or p.Material == Enum.Material.Neon or p.Material == Enum.Material.ForceField then table.insert(badFlags, p.Name .. " " .. p.Material.Name) end
	end
	check("sleep: every new part anchored, no collide / touch / query / shadow, massless, no studs, not Glass / Neon / ForceField", #badFlags == 0, table.concat(badFlags, ", "))
	local extra = {}
	for _, d in sleepM:GetDescendants() do
		if d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Sound") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("BillboardGui") or d:IsA("LuaSourceContainer")
			or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("Highlight") then
			table.insert(extra, d.ClassName)
		end
	end
	check("sleep: no lights, particles, sounds, beams, billboards, highlights or scripts", #extra == 0, table.concat(extra, ", "))
	-- the bubble: drawn on one board (v5b): a round see-through disc with a ring and a glint, its radius a UIScale
	local Bu = S.Bubble
	local bWhy = {}
	local bg = sleep.bubble:FindFirstChild("Bubble")
	local pps = Bu.Disc / (2 * Bu.Max)
	if not (bg and bg:IsA("SurfaceGui") and bg == sleep.bubbleGui and bg.Face == Enum.NormalId.Front and bg.SizingMode == Enum.SurfaceGuiSizingMode.PixelsPerStud
		and math.abs(bg.PixelsPerStud - pps) < 1e-3 and bg.LightInfluence == 0 and bg.AlwaysOnTop == false) then
		table.insert(bWhy, "board")
	end
	local side = Bu.Canvas / pps
	if (sleep.bubble.Size - Vector3.new(side, side, 0.05)).Magnitude > 1e-3 or sleep.bubble.Transparency ~= 1 then
		table.insert(bWhy, "part " .. tostring(sleep.bubble.Size))
	end
	local disc = bg and bg:FindFirstChild("Disc")
	local corner = disc and disc:FindFirstChildOfClass("UICorner")
	local ring = disc and disc:FindFirstChildOfClass("UIStroke")
	local glint = disc and disc:FindFirstChild("Glint")
	local function closeColor(a: Color3, b: Color3): boolean
		return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.01
	end
	if not (disc and disc:IsA("Frame") and disc.Size == UDim2.fromOffset(Bu.Disc, Bu.Disc) and closeColor(disc.BackgroundColor3, Bu.Fill)
		and math.abs(disc.BackgroundTransparency - Bu.FillTransparency) < 1e-3 and disc.AnchorPoint == Vector2.new(0.5, 0.5) and disc.Position == UDim2.fromScale(0.5, 0.5)) then
		table.insert(bWhy, "disc")
	end
	if not (corner and corner.CornerRadius == UDim.new(1, 0)) then
		table.insert(bWhy, "round")
	end
	if not (ring and ring.ApplyStrokeMode == Enum.ApplyStrokeMode.Border and closeColor(ring.Color, Bu.Line) and ring.Thickness == Bu.LineThickness
		and ring.BorderStrokePosition == Enum.BorderStrokePosition.Center) then
		table.insert(bWhy, "ring")
	end
	if not (glint and glint:IsA("Frame") and glint.Size == UDim2.fromOffset(Bu.Glint.Size.X, Bu.Glint.Size.Y) and glint.Position == UDim2.fromScale(Bu.Glint.At.X, Bu.Glint.At.Y)
		and glint.Rotation == Bu.Glint.Turn and closeColor(glint.BackgroundColor3, Color3.new(1, 1, 1)) and math.abs(glint.BackgroundTransparency - Bu.Glint.Transparency) < 1e-3
		and glint:FindFirstChildOfClass("UICorner") ~= nil) then
		table.insert(bWhy, "glint")
	end
	if not (sleep.bubbleScale.Parent == disc) then
		table.insert(bWhy, "scale")
	end
	check("bubble: one board (Front, 130 px a stud, unlit, NOT AlwaysOnTop) with a round see-through disc (104 px at Max), its ring (Border, Center, 5 px), a white tilted glint and a UIScale",
		#bWhy == 0, table.concat(bWhy, ", "))
	local hiddenAtBuild = not sleep.bubbleGui.Enabled
	for _, z in sleep.zs do
		hiddenAtBuild = hiddenAtBuild and not z.gui.Enabled
	end
	check("sleep: hidden until drawn (the bubble's board and the Z boards off)", hiddenAtBuild)
	-- the snore: exactly one Sound, in his Head, looped, Linear 6 / 30, not playing until the effects start
	local Sd = S.Sound
	local snd = sleep.sound
	local sounds = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Sound") then
			table.insert(sounds, d)
		end
	end
	check("snore: exactly one Sound, in his Head, the id, looped, Linear roll-off 6 .. 30, volume 0.5, not playing at build",
		#sounds == 1 and snd == sounds[1] and snd.Parent == parts.Head and snd.SoundId == "rbxassetid://" .. tostring(Sd.Id) and snd.Looped == true
			and snd.RollOffMode == Enum.RollOffMode.Linear and snd.RollOffMinDistance == Sd.Min and snd.RollOffMaxDistance == Sd.Max
			and math.abs(snd.Volume - Sd.Volume) < 1e-4 and snd.Playing == false,
		#sounds .. " sounds" .. (if snd then ", " .. snd.SoundId .. " " .. tostring(snd.RollOffMode) .. " " .. snd.RollOffMinDistance .. " / " .. snd.RollOffMaxDistance .. " playing " .. tostring(snd.Playing) else ""))
	local zWhy = {}
	for k, z in sleep.zs do
		local g, l, st = z.gui, z.label, z.line
		if not (g.Face == Enum.NormalId.Front and g.SizingMode == Enum.SurfaceGuiSizingMode.PixelsPerStud and g.LightInfluence == 0 and g.AlwaysOnTop == false and g.Parent == z.part) then
			table.insert(zWhy, k .. " board")
		end
		if not (l.Text == "Z" and l.Font == S.Z.Font and l.BackgroundTransparency == 1 and l.TextStrokeTransparency == 1 and l.TextScaled == false) then
			table.insert(zWhy, k .. " label")
		end
		local fh, _, fv = l.TextColor3:ToHSV()
		local lh, _, lv = st.Color:ToHSV()
		local dh = math.abs(fh - lh) * 360
		dh = math.min(dh, 360 - dh)
		if not (st.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual and dh <= 6 and lv <= fv - 0.2) then
			table.insert(zWhy, string.format("%d stroke: hue %.1f deg off, value %.2f against %.2f", k, dh, lv, fv))
		end
		if z.part.Parent ~= sleepM or z.part.Transparency ~= 1 then
			table.insert(zWhy, k .. " part")
		end
	end
	check("Z: three boards (Front, PixelsPerStud, unlit, NOT AlwaysOnTop), text 'Z' in the display font, no backdrop, the outline the fill's hue darker",
		#sleep.zs == 3 and #zWhy == 0, table.concat(zWhy, ", "))
	-- the parts the breath moves: above the waist only
	local moving: { [BasePart]: boolean } = {}
	local moverKeys = {}
	for _, mv in sleep.movers do
		moving[mv.part] = true
		table.insert(moverKeys, mv.key)
	end
	table.sort(moverKeys)
	local expect = { "Head", "LeftHand", "LeftLowerArm", "LeftUpperArm", "RightHand", "RightLowerArm", "RightUpperArm", "UpperTorso" }
	for key in parts do
		if key:find("%.Handle$") then
			table.insert(expect, key) -- (the hair: carried by the head)
		end
	end
	table.sort(expect)
	check("breath: moves exactly the chest, head, hair and both arms (9 parts); never the pelvis, legs, root or chair", table.concat(moverKeys, ",") == table.concat(expect, ","), table.concat(moverKeys, ","))

	-- phase 0 = the frozen pose exactly
	local frozen: { [BasePart]: CFrame } = {}
	for _, p in all do
		frozen[p] = p.CFrame
	end
	Ctl.animate(sleep, T0, camA)
	local off0 = 0
	for _, mv in sleep.movers do
		off0 = math.max(off0, cfOff(mv.part.CFrame, frozen[mv.part]))
	end
	check("breath: phase 0 = the frozen pose (to 1e-4)", off0 <= 1e-4, string.format("%.6f", off0))

	-- what must never be written: the pelvis, legs, root box, chair (watched for CFrame changes too)
	local still: { [BasePart]: CFrame } = {}
	local writes = 0
	local conns = {}
	for _, p in all do
		if not moving[p] and not p:IsDescendantOf(sleepM) then
			still[p] = p.CFrame
			table.insert(conns, p:GetPropertyChangedSignal("CFrame"):Connect(function()
				writes += 1
			end))
		end
	end

	-- two whole breaths every 1/30 s: the first seen from the lobby's middle, the second from inside the front door
	local ut, hd = parts.UpperTorso, parts.Head
	local topsRest = { frozen[ut] * Vector3.new(-ut.Size.X / 2, ut.Size.Y / 2, 0), frozen[ut] * Vector3.new(ut.Size.X / 2, ut.Size.Y / 2, 0) }
	local backRest = pen(frozen[ut], ut.Size, back.CFrame, back.Size)
	local HANDS = { "LeftHand", "RightHand" }
	local lowRest, thighRest = {}, {}
	for _, h in HANDS do
		local hp = parts[h]
		lowRest[h] = lowest(frozen[hp], hp.Size)
		local t = -math.huge
		for _, th in { "LeftUpperLeg", "RightUpperLeg" } do
			t = math.max(t, pen(frozen[hp], hp.Size, parts[th].CFrame, parts[th].Size))
		end
		thighRest[h] = t
	end
	local attachL = S.Bubble.Attach * hd.Size -- (the check's own reading of the config: the corner in the head's frame)
	local clearOf = {}
	for _, k in BODY do
		if k ~= "Head" then
			table.insert(clearOf, { name = k, part = parts[k] })
		end
	end
	for n, c in chair do
		table.insert(clearOf, { name = "chair " .. n, part = c })
	end
	for i, q in desk do
		table.insert(clearOf, { name = "desk part " .. i, cf = q.cf, size = q.size })
	end
	local B = S.Breath
	local Z = S.Z
	local st = {
		step = 0, stepWho = "", top = { 0, 0 }, topUp = { 0, 0 }, head = 0, hand = { LeftHand = 0, RightHand = 0 },
		low = { LeftHand = math.huge, RightHand = math.huge }, thigh = { LeftHand = -math.huge, RightHand = -math.huge }, back = -math.huge,
		centreOff = 0, boardOff = 0, bubbleFace = 1, rMin = math.huge, rMax = -math.huge, clear = math.huge, clearWho = "", bubbleStep = 0,
		plateau = 0, order = 0, face = 1, upFace = 1, visMin = math.huge, visMax = -math.huge, zTop = -math.huge, zEast = -math.huge, zWest = math.huge,
		zLow = math.huge, zNorth = -math.huge, zSouth = math.huge, down = 0, east = 0, zStep = 0, gap = math.huge, gapWho = "", gapStuds = math.huge,
		self = -math.huge, selfWho = "",
	}
	local prev: { [BasePart]: CFrame }? = nil
	local prevR, prevPh, prevC = nil, nil, nil
	local lastLife, lastPos = {}, {}
	local maxR = -math.huge
	-- a point on `cam`'s screen (tangents of the angles from its middle) and its depth: on-screen gaps and sizes
	local function screen(cam: CFrame, p: Vector3): (Vector2, number)
		local v = cam:PointToObjectSpace(p)
		local depth = -v.Z
		return Vector2.new(v.X / depth, v.Y / depth), depth
	end
	-- the pairs of body parts that aren't jointed (the frozen pose's own self check), now through the whole breath
	local SELF = { { "LeftHand", "RightHand" }, { "LeftLowerArm", "RightLowerArm" }, { "LeftLowerArm", "UpperTorso" }, { "RightLowerArm", "UpperTorso" },
		{ "LeftLowerArm", "LowerTorso" }, { "RightLowerArm", "LowerTorso" }, { "LeftHand", "UpperTorso" }, { "RightHand", "UpperTorso" }, { "Head", "LeftUpperArm" },
		{ "Head", "RightUpperArm" }, { "LeftLowerArm", "LeftUpperLeg" }, { "RightLowerArm", "RightUpperLeg" }, { "LeftHand", "LeftUpperLeg" }, { "RightHand", "RightUpperLeg" } }
	local N = math.ceil(3 * PB * 30) -- three whole breaths (one whole play of the snore with the sync on)
	for i = 0, N do
		local now = T0 + i / 30
		local cam = if i < N / 2 then camA else camB
		Ctl.animate(sleep, now, cam)
		local ph = BC.breaths(now) % 1 -- (the clock's zero is 0 here)
		-- the body
		local cur: { [BasePart]: CFrame } = {}
		for _, mv in sleep.movers do
			cur[mv.part] = mv.part.CFrame
		end
		if prev then
			for p, cf in cur do
				local a, b = cornersOf(cf, p.Size), cornersOf(prev[p], p.Size)
				for j = 1, 8 do
					local d = (a[j] - b[j]).Magnitude
					if d > st.step then
						st.step, st.stepWho = d, p.Name .. " at sample " .. i
					end
				end
			end
		end
		prev = cur
		for j, sgn in { -1, 1 } do
			local dv = cur[ut] * Vector3.new(sgn * ut.Size.X / 2, ut.Size.Y / 2, 0) - topsRest[j]
			if dv.Magnitude > st.top[j] then
				st.top[j] = dv.Magnitude
				st.topUp[j] = O:VectorToObjectSpace(dv).Y
			end
		end
		local hc, hr = cornersOf(cur[hd], hd.Size), cornersOf(frozen[hd], hd.Size)
		for j = 1, 8 do
			st.head = math.max(st.head, (hc[j] - hr[j]).Magnitude)
		end
		for _, h in HANDS do
			local hp = parts[h]
			local a, b = cornersOf(cur[hp], hp.Size), cornersOf(frozen[hp], hp.Size)
			for j = 1, 8 do
				st.hand[h] = math.max(st.hand[h], (a[j] - b[j]).Magnitude)
			end
			st.low[h] = math.min(st.low[h], lowest(cur[hp], hp.Size) - lowRest[h])
			for _, th in { "LeftUpperLeg", "RightUpperLeg" } do
				st.thigh[h] = math.max(st.thigh[h], pen(cur[hp], hp.Size, parts[th].CFrame, parts[th].Size) - thighRest[h])
			end
		end
		st.back = math.max(st.back, pen(cur[ut], ut.Size, back.CFrame, back.Size) - backRest)
		for _, pair in SELF do
			local pa, pb = parts[pair[1]], parts[pair[2]]
			local v = pen(pa.CFrame, pa.Size, pb.CFrame, pb.Size)
			if v > st.self then
				st.self, st.selfWho = v, pair[1] .. " / " .. pair[2]
			end
		end
		-- the bubble: the sphere (the check's own reading of the config: the corner + the skin's normal x the drawn radius)
		-- inside its range, clear of the chest, arms, legs, desk and chair; its board at the sphere's near point
		local r = sleep.bubbleScale.Scale * Bu.Max
		local A = hd.CFrame * attachL
		local c = A + hd.CFrame:VectorToWorldSpace(Bu.Out.Unit) * r
		st.centreOff = math.max(st.centreOff, (sleep.centre - c).Magnitude)
		st.boardOff = math.max(st.boardOff, (sleep.bubble.Position - (c + (cam.Position - c).Unit * r)).Magnitude)
		st.bubbleFace = math.min(st.bubbleFace, sleep.bubble.CFrame.LookVector:Dot(-cam.LookVector), sleep.bubble.CFrame.UpVector:Dot(cam.UpVector))
		st.rMin, st.rMax = math.min(st.rMin, r), math.max(st.rMax, r)
		maxR = math.max(maxR, r)
		for _, o in clearOf do
			local d = (if o.part then boxDist(c, o.part.CFrame, o.part.Size) else boxDist(c, o.cf, o.size)) - r
			if d < st.clear then
				st.clear, st.clearWho = d, o.name
			end
		end
		if prevC then
			st.bubbleStep = math.max(st.bubbleStep, (c - prevC).Magnitude, math.abs(r - prevR))
		end
		-- the radius: full once he is breathed out, growing while he breathes out, shrinking while he breathes in
		if ph >= B.In + B.Out or ph < 1e-9 then
			st.plateau = math.max(st.plateau, math.abs(r - S.Bubble.Max))
		end
		if prevPh and prevR then
			if prevPh >= B.In and ph <= B.In + B.Out and ph > prevPh and r < prevR - 1e-9 then
				st.order += 1
			elseif ph <= B.In and ph > prevPh and r > prevR + 1e-9 then
				st.order += 1
			end
		end
		prevR, prevPh, prevC = r, ph, c
		-- the Zs
		local vis = 0
		local shown = {}
		for k, z in sleep.zs do
			if z.gui.Enabled then
				local cf = z.part.CFrame
				st.face = math.min(st.face, cf.LookVector:Dot(-cam.LookVector))
				st.upFace = math.min(st.upFace, cf.UpVector:Dot(cam.UpVector))
				if z.label.TextTransparency < 1 then
					vis += 1
					table.insert(shown, { k = k, p = cf.Position, half = Z.Size * z.scale.Scale / 2 })
				end
				for _, q in cornersOf(cf, z.part.Size) do
					local b = uyd(q)
					st.zTop = math.max(st.zTop, b.Y)
					st.zLow = math.min(st.zLow, b.Y)
					st.zEast = math.max(st.zEast, b.X)
					st.zWest = math.min(st.zWest, b.X)
					st.zNorth = math.max(st.zNorth, b.Z)
					st.zSouth = math.min(st.zSouth, b.Z)
				end
				local at = uyd(cf.Position)
				if lastLife[k] == z.life and lastPos[k] then
					if at.Y < lastPos[k].Y - 1e-6 then
						st.down += 1
					end
					if at.X > lastPos[k].X + 1e-6 then
						st.east += 1
					end
					st.zStep = math.max(st.zStep, (at - lastPos[k]).Magnitude)
				end
				lastLife[k], lastPos[k] = z.life, at
			else
				lastLife[k], lastPos[k] = nil, nil
			end
		end
		st.visMin, st.visMax = math.min(st.visMin, vis), math.max(st.visMax, vis)
		-- on screen two shown Zs never overlap: the gap between their centres >= the sum of their half sizes, from both
		-- test cameras at every sample (the Zs' places don't depend on the camera, only their turn)
		for _, c2 in { camA, camB } do
			for a = 1, #shown do
				for b2 = a + 1, #shown do
					local sa, da = screen(c2, shown[a].p)
					local sb, db = screen(c2, shown[b2].p)
					local margin = (sa - sb).Magnitude - (shown[a].half / da + shown[b2].half / db)
					if margin < st.gap then
						st.gap = margin
						st.gapStuds = margin * (da + db) / 2
						st.gapWho = string.format("Z%d / Z%d from camera %s at sample %d", shown[a].k, shown[b2].k, if c2 == camA then "A" else "B", i)
					end
				end
			end
		end
		if i % 30 == 29 then
			task.wait()
		end
	end
	note(string.format("breath (3 breaths of %.3f s, every 1/30 s): shoulders' tops L %.3f (up %.3f) R %.3f (up %.3f); head %.3f (box corners); hands L %.5f R %.5f; biggest step %.4f (%s); parts not jointed overlap at most %.3f (%s)",
		PB, st.top[1], st.topUp[1], st.top[2], st.topUp[2], st.head, st.hand.LeftHand, st.hand.RightHand, st.step, st.stepWho, st.self, st.selfWho))
	check("breath: no part moves more than 0.02 between samples 1/30 s apart (the loop's seam included)", st.step <= 0.02, f3(st.step) .. " " .. st.stepWho)
	-- (the coordinator's second set of limits, after stills: shoulders' tops 0.18 .. 0.24 with 0.07+ of it up, head
	-- 0.26 at most, hands 0.05 at most)
	check("breath: the shoulders' tops move 0.18 .. 0.24, at least 0.07 of it up", math.min(st.top[1], st.top[2]) >= 0.18 and math.max(st.top[1], st.top[2]) <= 0.24
		and math.min(st.topUp[1], st.topUp[2]) >= 0.07, f3(st.top[1]) .. " (" .. f3(st.topUp[1]) .. " up) / " .. f3(st.top[2]) .. " (" .. f3(st.topUp[2]) .. " up)")
	check("breath: the head moves no more than 0.26 (its box's corners)", st.head <= 0.26, f3(st.head))
	check("breath: the hands move no more than 0.05 (their boxes' corners)", math.max(st.hand.LeftHand, st.hand.RightHand) <= 0.05, f3(st.hand.LeftHand) .. " / " .. f3(st.hand.RightHand))
	check("breath: the hands' lowest points never lower than at rest, never deeper into the thighs", math.min(st.low.LeftHand, st.low.RightHand) >= -1e-3 and math.max(st.thigh.LeftHand, st.thigh.RightHand) <= 1e-3,
		string.format("lowest %.4f / %.4f, thighs %.4f / %.4f", st.low.LeftHand, st.low.RightHand, st.thigh.LeftHand, st.thigh.RightHand))
	check("breath: the back never deeper into the backrest than at rest", st.back <= 1e-4, string.format("%.5f", st.back))
	check("breath: no two parts that aren't jointed go through each other (<= 0.15, the frozen pose's limit) at any sample", st.self <= 0.15, f3(st.self) .. " " .. st.selfWho)
	note(string.format("bubble: corner (bank) %s, grows along %s; radius %.3f .. %.3f; drawn centre off the sphere's by at most %.5f, board off its near point by %.5f; nearest box %.3f (%s)",
		tostring(uyd(hd.CFrame * attachL)), tostring(O:VectorToObjectSpace(hd.CFrame:VectorToWorldSpace(S.Bubble.Out.Unit)) * Vector3.new(1, 1, -1)),
		st.rMin, st.rMax, st.centreOff, st.boardOff, st.clear, st.clearWho))
	check("bubble: its sphere touches the mouth corner (centre = corner + normal x radius, to 1e-3) at every sample", st.centreOff <= 1e-3, string.format("%.5f", st.centreOff))
	check("bubble: its board at the sphere's near point toward the camera (to 1e-3), flat to the screen, upright", st.boardOff <= 1e-3 and st.bubbleFace >= math.cos(math.rad(0.5)),
		string.format("%.5f, facing %.5f", st.boardOff, st.bubbleFace))
	check("bubble: radius inside Min .. Max, reaching both", st.rMin >= S.Bubble.Min - 1e-6 and st.rMax <= S.Bubble.Max + 1e-6 and st.rMin <= S.Bubble.Min + S.Bubble.Step and st.rMax >= S.Bubble.Max - S.Bubble.Step,
		f3(st.rMin) .. ".." .. f3(st.rMax))
	check("bubble: largest once breathed out (full from the end of the out-breath to the next in-breath), growing out, shrinking in", st.plateau <= S.Bubble.Step and st.order == 0 and maxR >= S.Bubble.Max - S.Bubble.Step,
		string.format("plateau off %.4f, %d out of order", st.plateau, st.order))
	check("bubble: clear of the chest, arms, legs, desk and chair boxes at every sample", st.clear >= 0, f3(st.clear) .. " " .. st.clearWho)
	-- (no jump = no step past its own pace: the radius' fastest change on the eased curve (the shorter of the in- and
	-- out-breath) plus the head's largest step, 1/30 s of it, + 10 %; v5's flat 0.02 was for a 4 s breath)
	local bubblePace = (Bu.Max - Bu.Min) * math.pi / (2 * math.min(B.In, B.Out) * PB) / 30
	check("bubble: no jump between samples (centre and radius within its own pace + the head's step, + 10 %)", st.bubbleStep <= 1.1 * (bubblePace + st.step),
		f3(st.bubbleStep) .. " against " .. f3(1.1 * (bubblePace + st.step)))
	note(string.format("Zs: 1 .. 3 shown: %d .. %d; top %.2f (ceiling %.2f), east %.2f .. west %.2f (east wall %.2f), d %.2f .. %.2f; facing: dot %.5f, upright dot %.4f; largest step within a life %.3f; on-screen spacing: least margin %.4f (%.2f studs at their depth, %s)",
		st.visMin, st.visMax, st.zTop, CEIL_Y, st.zEast, st.zWest, WALL_U, st.zSouth, st.zNorth, st.face, st.upFace, st.zStep, st.gap, st.gapStuds, st.gapWho))
	check("Z: on screen two shown Zs never overlap (centres apart by at least the sum of their half sizes) from both test cameras at every sample", st.gap >= 0, string.format("%.4f %s", st.gap, st.gapWho))
	check("Z: each rises the whole of a life and never drifts east", st.down == 0 and st.east == 0, st.down .. " down, " .. st.east .. " east")
	check("Z: each faces the camera it is drawn for (two cameras), upright within the sway", st.face >= math.cos(math.rad(0.5)) and st.upFace >= math.cos(math.rad(S.Z.Sway + 0.5)), string.format("%.5f / %.4f", st.face, st.upFace))
	check("Z: at any moment 1 .. 3 shown", st.visMin >= 1 and st.visMax <= 3, st.visMin .. " .. " .. st.visMax)
	check("Z: under the ceiling and west of the east wall (their whole boards)", st.zTop < CEIL_Y and st.zEast < WALL_U, f2(st.zTop) .. " / " .. f2(st.zEast))
	check("Z: inside the lobby (u -19.5 .. the east wall, d 12.5 .. 34, over his head)", st.zWest > -19.5 and st.zSouth > 12.5 and st.zNorth < 34 and st.zLow > highest(frozen[hd], hd.Size) - 0.6,
		string.format("u %.2f.., d %.2f..%.2f, lowest %.2f", st.zWest, st.zSouth, st.zNorth, st.zLow))
	-- (a Z's fastest pace: its path's length at the start of a life over the life's seconds, 1/30 s of it, + 10 %)
	local zPace = math.sqrt((Z.Rise * (1 + Z.Ease)) ^ 2 + Z.North ^ 2 + Z.West ^ 2) / (Z.Life * PB)
	check("Z: no jump within a life (at most its own pace a sample, + 10 %)", st.zStep <= zPace / 30 * 1.1, f3(st.zStep) .. " against " .. f3(zPace / 30 * 1.1))
	task.wait()
	-- born and gone fully see-through: each Z at its next birth and death, to the 1e-4 s
	local endsOK, endsWhy = true, {}
	for k, z in sleep.zs do
		local every = Z.Count / Z.PerBreath -- breaths between two births of one Z
		local x = (BC.breaths(T0) - Z.First - (k - 1) / Z.PerBreath) / every
		local bornAt = math.ceil(x) * every + Z.First + (k - 1) / Z.PerBreath -- breaths
		local born = (bornAt - BC.shift()) * PB -- s (the clock's zero is 0 here)
		local life = Z.Life * PB
		Ctl.animate(sleep, born + 1e-4, camA)
		local atBirth = z.label.TextTransparency
		local onAtBirth = z.gui.Enabled
		Ctl.animate(sleep, born + life - 1e-4, camA)
		local atDeath = z.label.TextTransparency
		local lineAtDeath = z.line.Transparency
		Ctl.animate(sleep, born + life + 1e-3, camA)
		local offAfter = not z.gui.Enabled
		if not (atBirth >= 0.999 and onAtBirth and atDeath >= 0.999 and lineAtDeath >= 0.999 and offAfter) then
			endsOK = false
			table.insert(endsWhy, string.format("Z%d born %.3f (%s) dies %.3f gone %s", k, atBirth, tostring(onAtBirth), atDeath, tostring(offAfter)))
		end
	end
	check("Z: fully see-through at birth and at death, then off", endsOK, table.concat(endsWhy, "; "))
	-- the cost of a frame (the camera moving a little each time, as in play)
	local t1 = os.clock()
	for i = 1, 300 do
		Ctl.animate(sleep, T0 + 20 + i / 60, camA * CFrame.new(i * 0.01, 0, 0))
	end
	local per = (os.clock() - t1) / 300
	note(string.format("a frame: %.4f ms of Lua (300 frames, edit mode, BulkMoveTo included)", per * 1000))
	check("a frame costs under 0.2 ms of Lua", per < 0.0002, string.format("%.4f ms", per * 1000))
	-- the breath keeps time with a playing snore: a stand-in for a loaded, playing Sound whose place runs 0.3 breaths
	-- ahead of (then behind) the bare clock; the drawn breath must catch it up and never jump (at most 1.5 x / never
	-- under 0.5 x its own pace a frame while it does)
	task.wait()
	local real = sleep.sound
	local syncWhy = {}
	for _, lead in { 0.3, -0.3 } do
		local fake = { IsLoaded = true, IsPlaying = true, TimeLength = S.Sound.Length, TimePosition = 0 }
		sleep.sound = fake :: any
		sleep.t0 = 0
		sleep.lastNow = nil
		local start = T0 + 200 * PB
		local fastest, slowest, endGap = 0, math.huge, 1
		local prevDrawn = nil
		for i = 0, 300 do -- 5 s at 60 frames a second
			local now = start + i / 60
			fake.TimePosition = ((BC.breaths(now) - BC.shift() + lead) % S.Sound.Cycles) * PB
			Ctl.animate(sleep, now, camA)
			local drawn = (now - sleep.t0) / PB + BC.shift()
			local heard = fake.TimePosition / fake.TimeLength * S.Sound.Cycles + BC.shift()
			endGap = math.abs((heard - drawn + 0.5) % 1 - 0.5)
			if prevDrawn then
				local pace = (drawn - prevDrawn) / ((1 / 60) / PB)
				fastest, slowest = math.max(fastest, pace), math.min(slowest, pace)
			end
			prevDrawn = drawn
		end
		if not (endGap <= 0.01 and fastest <= 1.5 + 1e-6 and slowest >= 0.5 - 1e-6) then
			table.insert(syncWhy, string.format("lead %.1f: left %.4f, pace %.2f .. %.2f", lead, endGap, slowest, fastest))
		end
		note(string.format("sync, the snore %+.1f breaths off: caught within 5 s to %.4f breaths, pace %.2f .. %.2f x", lead, endGap, slowest, fastest))
	end
	sleep.sound = real
	sleep.t0 = 0
	sleep.lastNow = nil
	check("sync: with a playing snore 0.3 breaths ahead or behind, the breath catches it within 5 s (to 0.01 breath) at 0.5 .. 1.5 x its pace", #syncWhy == 0, table.concat(syncWhy, "; "))
	-- the waist stays closed at full breath (the chest is lifted 0.065): the chest's and the pelvis' own meshes (their
	-- precise shapes) still overlap along the pelvis' up axis round the waist (rings at 50 % and 70 % of its half width
	-- and depth, 8 columns each)
	task.wait()
	local AS = game:GetService("AssetService")
	local function precise(p: BasePart): BasePart?
		local ok, mp = pcall(function()
			return AS:CreateMeshPartAsync(Content.fromUri((p :: any).MeshId), { CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition })
		end)
		if not ok or not mp then
			return nil
		end
		mp.Size = p.Size
		return mp
	end
	local utP, ltP = precise(ut), precise(parts.LowerTorso)
	local fullUT = nil
	for _, mv in sleep.movers do
		if mv.part == ut then
			fullUT = mv.breathIn
		end
	end
	if utP and ltP and fullUT then
		local ltCF = frozen[parts.LowerTorso]
		ltP.CFrame = ltCF
		local pivot = J.Waist.c0.Position
		local half = parts.LowerTorso.Size / 2
		local function inside(m: BasePart, q: Vector3): boolean
			return (m:GetClosestPointOnSurface(q) - q).Magnitude < 1e-5
		end
		local function leastOverlap(utCF: CFrame): (number, string)
			utP.CFrame = utCF
			local least, where = math.huge, ""
			for _, ring in { 0.5, 0.7 } do
				for a = 0, 7 do
					local ang = a * math.pi / 4
					local dx, dz = math.cos(ang) * ring * half.X, math.sin(ang) * ring * half.Z
					local both = 0
					for i = 0, 100 do
						local q = ltCF * Vector3.new(pivot.X + dx, pivot.Y + 0.5 - i * 0.01, pivot.Z + dz)
						if inside(utP, q) and inside(ltP, q) then
							both += 1
						end
					end
					if both * 0.01 < least then
						least, where = both * 0.01, string.format("ring %d %%, %d deg", ring * 100, a * 45)
					end
				end
			end
			return least, where
		end
		local atRest, restWhere = leastOverlap(frozen[ut])
		local atFull, fullWhere = leastOverlap(fullUT)
		note(string.format("waist: the chest's and pelvis' solids overlap at least %.2f round it at rest (%s), %.2f at full breath (%s)", atRest, restWhere, atFull, fullWhere))
		check("breath: the waist stays closed at full breath (the chest's and pelvis' precise shapes still overlap, 0.03+, all round)", atFull >= 0.03, f2(atFull) .. " at " .. fullWhere)
	else
		check("breath: the waist stays closed at full breath (the meshes' precise shapes loaded)", false, "a precise shape didn't load")
	end
	if utP then
		utP:Destroy()
	end
	if ltP then
		ltP:Destroy()
	end
	-- after all those frames: nothing that must stay was written
	task.wait()
	local movedStill = 0
	for p, cf in still do
		if p.CFrame ~= cf then
			movedStill += 1
		end
	end
	for _, cn in conns do
		cn:Disconnect()
	end
	check("breath: the pelvis, legs, root box and chair never written (CFrames identical, no change signal) after ~1,100 frames", movedStill == 0 and writes == 0, movedStill .. " moved, " .. writes .. " writes")
	-- back to phase 0: the frozen pose again (the views below show it)
	Ctl.animate(sleep, T0 + 20 * PB, camA)
	local off1 = 0
	for _, mv in sleep.movers do
		off1 = math.max(off1, cfOff(mv.part.CFrame, frozen[mv.part]))
	end
	check("breath: back at phase 0 after it all = the frozen pose again (to 1e-4)", off1 <= 1e-4, string.format("%.6f", off1))
end
task.wait()

---------------------------------------------------------------------------------------------------------------------
-- the controller's distance logic, on a fake world: its `workspace` is an unparented Folder holding a Camera named
-- CurrentCamera (the real Workspace and Studio's camera are never touched); the bank's origin is the real one. Its
-- `game` hands out a fake RunService that only records BindToRenderStep / UnbindFromRenderStep (nothing is bound in
-- Studio); every other service is the real one (the BulkMoveTo of the unparented parts goes through the real Workspace).
---------------------------------------------------------------------------------------------------------------------
do
	local fakeWS = Instance.new("Folder")
	local cam = Instance.new("Camera")
	cam.Name = "CurrentCamera"
	cam.Parent = fakeWS
	local binds: { [string]: { prio: number, fn: () -> () } } = {}
	local fakeRS = {
		BindToRenderStep = function(_, name: string, prio: number, fn: () -> ())
			binds[name] = { prio = prio, fn = fn }
		end,
		UnbindFromRenderStep = function(_, name: string)
			binds[name] = nil
		end,
	}
	-- (v5b) the SFX SoundGroup the snore must go in: a stand-in, unparented, handed out by a fake SoundService
	local sfx = Instance.new("SoundGroup")
	sfx.Name = "RoadsterSfx"
	local fakeSS = {
		FindFirstChild = function(_, name: string, _recursive: boolean?): Instance?
			return if name == "RoadsterSfx" then sfx else nil
		end,
	}
	local fakeGame = setmetatable({
		GetService = function(_, name: string): any
			if name == "RunService" then
				return fakeRS
			elseif name == "SoundService" then
				return fakeSS
			end
			return game:GetService(name)
		end,
	}, { __index = function(_, k)
		return (game :: any)[k]
	end })
	local chunk = assert(loadstring(source("src/Client/Controllers/BankClerkController.lua"), "=BankClerkController"))
	setfenv(chunk, setmetatable({ workspace = fakeWS, game = fakeGame }, { __index = getfenv(1) }))
	local C2 = chunk()
	-- (v8a) the real Shared/BankHeist from disk: the controller asks it for the nearest place with a clerk
	-- (BankHeist.nearest) and for that place's frame (BankHeist.origin(place)); Downtown's frame part is the real one
	local BHd = load(SHARED10 .. "BankHeist.lua")
	local D = { BankClerk = BC, Rig = Rig, Body = IntroCast.Config.Body, BankHeist = BHd }
	local function at(dist: number)
		cam.CFrame = CFrame.new(O.Position + Vector3.new(0, 5, dist))
	end
	local function waitState(s: string, limit: number): string
		local t = os.clock()
		while C2.debug().state ~= s and os.clock() - t < limit do
			task.wait(0.05)
		end
		return C2.debug().state
	end
	at(BC.Far + 30)
	C2.tick(D)
	check("controller: beyond Far = nothing", C2.debug().state == "idle" and not fakeWS:FindFirstChild("LocalBankClerk"))
	at((BC.Near + BC.Far) / 2)
	C2.tick(D)
	check("controller: between Near and Far = nothing built", C2.debug().state == "idle")
	at(BC.Near - 10)
	C2.tick(D)
	check("controller: within Near = building", C2.debug().state == "building")
	C2.tick(D) -- (a second check while it builds: no second build)
	local s = waitState("built", 15)
	check("controller: built once, in its folder", s == "built" and #fakeWS:GetChildren() == 2 and C2.debug().parts == #all and C2.debug().built, s .. ", " .. #fakeWS:GetChildren() .. " children, " .. C2.debug().parts .. " parts")

	-- ASLEEP (v5 / v5b): bound and snoring near his head, still in the 6 studs between, unbound + silent + back at rest
	-- + hidden beyond
	local S2 = BC.Sleep
	local built = fakeWS:FindFirstChild("LocalBankClerk") and fakeWS.LocalBankClerk:FindFirstChild("BankClerk")
	local snore2: Sound? = nil
	if S2 and S2.Enabled and built then
		snore2 = built.Clerk.Head:FindFirstChild("Snore") :: Sound?
		check("controller: the snore built in his Head, in the SFX group, not playing", snore2 ~= nil and snore2.SoundGroup == sfx and snore2.Playing == false,
			if snore2 then tostring(snore2.SoundGroup) .. " playing " .. tostring(snore2.Playing) else "no Sound")
		local headPos = parts.Head.Position -- (the first build's frozen head: the same pose from the same origin)
		local away = O:VectorToWorldSpace(Vector3.new(-1, 0.15, 0)).Unit -- (out into the lobby, a little up)
		local function camAt(d: number)
			cam.CFrame = CFrame.lookAt(headPos + away * d, headPos)
		end
		local frozen2: { [BasePart]: CFrame } = {}
		for _, d in built:GetDescendants() do
			if d:IsA("BasePart") and not d:IsDescendantOf(built.Sleep) then
				frozen2[d] = d.CFrame
			end
		end
		local dbg = C2.debug()
		check("controller: built and asleep but not drawn yet (nothing bound, 4 effect parts)", dbg.animating == false and next(binds) == nil and dbg.effects == 4, tostring(dbg.animating) .. ", effects " .. dbg.effects)
		camAt(S2.Far - 3)
		C2.tick(D)
		check("controller: camera between Sleep.Near and Sleep.Far of his head, coming in = not started, silent", C2.debug().animating == false and next(binds) == nil
			and snore2 ~= nil and snore2.Playing == false)
		camAt(S2.Near - 20)
		C2.tick(D)
		local b = binds.RoadsterBankClerk
		check("controller: camera within Sleep.Near = one RenderStep bound, at Last - 2", C2.debug().animating == true and b ~= nil and b.prio == Enum.RenderPriority.Last.Value - 2,
			tostring(C2.debug().animating) .. " " .. (if b then tostring(b.prio) else "unbound"))
		check("controller: ...and the snore playing", snore2 ~= nil and snore2.Playing == true)
		if b then
			for _ = 1, 6 do
				b.fn() -- (the bound function: the fake camera, os.clock)
				task.wait()
			end
		end
		local fr = C2.debug().frames
		local bubbleGui2 = built.Sleep.Bubble.Bubble
		local anyZ = false
		for k = 1, S2.Z.Count do
			anyZ = anyZ or built.Sleep["Z" .. k].Z.Enabled
		end
		check("controller: drawn by the bound function: frames counted, the bubble shown, a Z up", fr >= 6 and bubbleGui2.Enabled == true and anyZ, fr .. " frames")
		camAt(S2.Far - 3)
		C2.tick(D)
		check("controller: camera between Sleep.Near and Sleep.Far, going out = still drawn and snoring (no flutter)", C2.debug().animating == true and binds.RoadsterBankClerk ~= nil
			and snore2 ~= nil and snore2.Playing == true)
		camAt(S2.Far + 6)
		C2.tick(D)
		local offRest = 0
		for p, cf in frozen2 do
			offRest = math.max(offRest, (p.Position - cf.Position).Magnitude, (p.CFrame.LookVector - cf.LookVector).Magnitude, (p.CFrame.UpVector - cf.UpVector).Magnitude)
		end
		local zOff = true
		for k = 1, S2.Z.Count do
			zOff = zOff and not built.Sleep["Z" .. k].Z.Enabled
		end
		check("controller: camera beyond Sleep.Far = unbound, nothing per frame, the snore stopped", C2.debug().animating == false and binds.RoadsterBankClerk == nil and C2.debug().state == "built"
			and snore2 ~= nil and snore2.Playing == false)
		check("controller: ...his body back at the frozen pose (to 1e-4), the bubble and the Zs hidden", offRest <= 1e-4 and bubbleGui2.Enabled == false and zOff,
			string.format("%.6f", offRest))
		-- 300 more frames: nothing is bound to call them; the old frame function, called anyway, draws nothing
		local snap: { [BasePart]: CFrame } = {}
		for _, d in built:GetDescendants() do
			if d:IsA("BasePart") then
				snap[d] = d.CFrame
			end
		end
		local fr2 = C2.debug().frames
		if b then
			for _ = 1, 300 do
				b.fn()
			end
		end
		local moved2 = 0
		for p, cf in snap do
			if p.CFrame ~= cf then
				moved2 += 1
			end
		end
		check("controller: unbound, 300 calls of the old frame function draw nothing (frames and every CFrame unchanged)", C2.debug().frames == fr2 and moved2 == 0, moved2 .. " moved")
		-- (snoring again, then removed beyond Far while it plays: the snore stops with him)
		camAt(S2.Near - 20)
		C2.tick(D)
		check("controller: back within Sleep.Near = drawn and snoring again", C2.debug().animating == true and snore2 ~= nil and snore2.Playing == true)
	end

	at(BC.Far + 30)
	C2.tick(D)
	check("controller: beyond Far = removed", C2.debug().state == "idle" and not fakeWS:FindFirstChild("LocalBankClerk") and next(binds) == nil)
	if snore2 then
		check("controller: removed while snoring = the snore stopped, gone with him", snore2.Playing == false and not snore2:IsDescendantOf(fakeWS))
	end
	at(BC.Near - 10)
	C2.tick(D)
	at(BC.Far + 30)
	C2.tick(D)
	waitState("idle", 15)
	check("controller: a build finished after the camera left is thrown away", C2.debug().state == "idle" and not fakeWS:FindFirstChild("LocalBankClerk"))

	-- PLACES (v8a, 2026-11-21: BankHeist.Places): the clerk is built at the place passed, one at a time. Two pretend places
	-- on this check's own BankHeist (never the game's), their frame parts unparented: "test", a bank with a clerk 500 studs
	-- east of Downtown's frame, turned 90 degrees; "bare", a bank WITHOUT one 300 east. Counted apart (placesChecks).
	local before = checks
	local stand = Instance.new("Folder")
	local okPlaces, errPlaces = pcall(function()
		local pT = Instance.new("Part")
		pT.Name, pT.Anchored, pT.CFrame = "Origin", true, O * CFrame.new(500, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
		pT.Parent = stand
		local pB = Instance.new("Part")
		pB.Name, pB.Anchored, pB.CFrame = "Bare", true, O * CFrame.new(300, 0, 0)
		pB.Parent = stand
		local T = BHd.add({ id = "test", kind = "bank", name = "TEST BANK", root = stand, path = { "Origin" }, mark = pT.Position, clerk = true })
		local B = BHd.add({ id = "bare", kind = "bank", name = "BARE BANK", root = stand, path = { "Bare" }, mark = pB.Position })
		check("places: the pretend places were added (test with a clerk, bare without)", T ~= nil and B ~= nil and T.clerk == true and B.clerk == false and BHd.place().clerk == true)
		local OT = pT.CFrame
		local function folders(): number
			local c = 0
			for _, ch in fakeWS:GetChildren() do
				if ch.Name == "LocalBankClerk" then
					c += 1
				end
			end
			return c
		end
		-- at a bank without a clerk (Downtown's is 300 away, beyond Near): nothing
		cam.CFrame = CFrame.new(pB.Position + Vector3.new(0, 5, 20))
		C2.tick(D)
		check("places: at a place without a clerk = nothing built", C2.debug().state == "idle" and C2.debug().place == nil and folders() == 0, C2.debug().state)
		-- at test: built there, in ITS frame
		cam.CFrame = CFrame.new(OT.Position + Vector3.new(0, 5, BC.Near - 10))
		C2.tick(D)
		check("places: within Near of test = building there", C2.debug().state == "building" and C2.debug().place == "test", C2.debug().state .. " at " .. tostring(C2.debug().place))
		local s1 = waitState("built", 15)
		local built1 = fakeWS:FindFirstChild("LocalBankClerk") and fakeWS.LocalBankClerk:FindFirstChild("BankClerk")
		local cushion = built1 and built1:FindFirstChild("Chair") and built1.Chair:FindFirstChild("Cushion")
		local torso = built1 and built1:FindFirstChild("Clerk") and built1.Clerk:FindFirstChild("LowerTorso")
		local seatT = BC.seatFrame(OT)
		local wantCushion = (seatT * BC.Chair[1].at).Position
		check("places: built at test, his chair and body on test's seat (its frame, turned 90 degrees), one clerk", s1 == "built" and folders() == 1 and cushion ~= nil and torso ~= nil
			and (cushion.Position - wantCushion).Magnitude < 1e-3 and (torso.Position - seatT.Position).Magnitude < 2.5 and (torso.Position - BC.seatFrame(O).Position).Magnitude > 400,
			s1 .. ", cushion off by " .. (if cushion then string.format("%.4f", (cushion.Position - wantCushion).Magnitude) else "?"))
		-- still within Far of test, with Downtown's nearer?  They are 500 apart: Downtown is never in range while he is here.
		-- the camera goes to Downtown: gone at test (beyond its Far), then built at Downtown; never two
		cam.CFrame = CFrame.new(O.Position + Vector3.new(0, 5, BC.Near - 10))
		C2.tick(D)
		check("places: the camera at Downtown = removed at test", C2.debug().state == "idle" and C2.debug().place == nil and folders() == 0 and (built1 == nil or built1.Parent == nil), C2.debug().state)
		C2.tick(D)
		check("places: the next look = building at Downtown", C2.debug().state == "building" and C2.debug().place == "downtown" and folders() == 0)
		local s2 = waitState("built", 15)
		local built2 = fakeWS:FindFirstChild("LocalBankClerk") and fakeWS.LocalBankClerk:FindFirstChild("BankClerk")
		local cushion2 = built2 and built2:FindFirstChild("Chair") and built2.Chair:FindFirstChild("Cushion")
		check("places: built at Downtown, where the first build's chair is, one clerk", s2 == "built" and folders() == 1 and cushion2 ~= nil
			and (cushion2.Position - (BC.seatFrame(O) * BC.Chair[1].at).Position).Magnitude < 1e-3 and C2.debug().parts == #all, s2)
		-- test's frame part gone while he is built at Downtown changes nothing; Downtown's own "gone" is the camera beyond Far
		pT.Parent = nil
		C2.tick(D)
		check("places: another place's frame part gone = he stays", C2.debug().state == "built" and C2.debug().place == "downtown" and folders() == 1)
		cam.CFrame = CFrame.new(O.Position + Vector3.new(0, 5, BC.Far + 30))
		C2.tick(D)
		check("places: beyond Far = removed", C2.debug().state == "idle" and folders() == 0 and next(binds) == nil)
	end)
	check("places: the part ran to its end", okPlaces, tostring(errPlaces))
	placesChecks = checks - before

	-- LOOKS (v8c, 2026-11-21: each new bank its own clerk; see the header). Counted apart (looksChecks).
	local beforeLooks = checks
	local okLooks, errLooks = pcall(function()
		local Cfg = IntroCast.Config
		local function has(list: { any }, v: any): boolean
			for _, x in list do
				if x == v then return true end
			end
			return false
		end
		local function wearing(m: Model?): (string, string, string)
			local c = m and m:FindFirstChild("Clerk")
			local shirt = c and c:FindFirstChildOfClass("Shirt")
			local pants = c and c:FindFirstChildOfClass("Pants")
			local acc = c and c:FindFirstChildOfClass("Accessory")
			return if shirt then (shirt :: Shirt).ShirtTemplate else "", if pants then (pants :: Pants).PantsTemplate else "", if acc then acc.Name else ""
		end
		check("looks: BankClerk has Looks and lookOf; Downtown's row names none and gets BankClerk.Look", type(BC.Looks) == "table" and type(BC.lookOf) == "function"
			and BHd.place("downtown").clerkLook == nil and BC.lookOf(BHd.place("downtown")) == BC.Look and BC.lookOf(nil) == BC.Look and BC.lookOf({ clerkLook = "nobody" }) == BC.Look)
		local dShirt, dPants, dHair = wearing(model)
		local dHairKey, dHairBack = "", 0
		for key, p in parts do
			if key:find("Handle") then
				dHairKey, dHairBack = key, math.max(pen(p.CFrame, p.Size, back.CFrame, back.Size), 0)
			end
		end
		local worn: { [string]: { string } } = {}
		local seenLooks: { any } = { BC.Look }
		for _, pair in { { "jackpot", "croupier" }, { "coral", "summer" }, { "neon", "nightshift" }, { "summit", "lodge" }, { "halo", "helix" } } do -- (v10: + the two new banks; HALO ROBBERY 2026-11-25: + Halo City's)
			local id, key = pair[1], pair[2]
			local row = BHd.place(id)
			local look = BC.Looks[key]
			check("looks: " .. id .. "'s row names the look \"" .. key .. "\" and lookOf gives it", row ~= nil and row.clerk == true and row.clerkLook == key and look ~= nil and BC.lookOf(row) == look,
				tostring(row and row.clerkLook))
			if not look then continue end
			check("looks: " .. key .. ": Roblox's free items from IntroCast's lists only, on the \"Man Face\" head", has(Cfg.Heads, look.head) and look.head == BC.Look.head and has(Cfg.Hair, look.hair)
				and has(Cfg.Shirts, look.shirt) and has(Cfg.Pants, look.pants) and has(Cfg.Skin, look.skin),
				string.format("head %s hair %s shirt %s pants %s", tostring(look.head), tostring(look.hair), tostring(look.shirt), tostring(look.pants)))
			local own = true
			for _, other in seenLooks do
				if other.hair == look.hair or other.shirt == look.shirt or other.pants == look.pants then own = false end
			end
			check("looks: " .. key .. ": its hair, shirt and trousers are no other bank's", own)
			table.insert(seenLooks, look)
			task.wait()
			local tb = os.clock()
			local m2, why2, sleep2 = Ctl.make(O, { BankClerk = BC, Rig = Rig, Body = IntroCast.Config.Body }, look)
			local took = os.clock() - tb
			check("looks: " .. key .. ": the dressed avatar builds (make with the look), unparented", m2 ~= nil and m2.Parent == nil, tostring(why2))
			if not m2 then continue end
			local clerk2 = m2:FindFirstChild("Clerk") :: Model
			local all2: { BasePart } = {}
			local parts2: { [string]: BasePart } = {}
			for _, d in m2:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(all2, d)
					if d:IsDescendantOf(clerk2) then parts2[BC.keyOf(d)] = d end
				end
			end
			local shirt2, pants2, hair2 = wearing(m2)
			worn[key] = { shirt2, pants2, hair2 }
			check("looks: " .. key .. ": dressed in its own shirt, trousers and hair (not Downtown's)", shirt2 ~= "" and pants2 ~= "" and hair2 ~= "" and shirt2 ~= dShirt and pants2 ~= dPants and hair2 ~= dHair,
				string.format("%s / %s / %s", shirt2, pants2, hair2))
			check("looks: " .. key .. ": " .. #all .. " parts, as Downtown's clerk (15 body parts, the root box, one accessory, the chair's 5, the sleep effects' 4)", #all2 == #all and #all2 == 26, tostring(#all2))
			local offSkin, frozenBad, poseOff, missing = {}, 0, 0, 0
			for _, k in BODY do
				local p2 = parts2[k]
				if not p2 then
					missing += 1
				else
					if (p2.Color.R - look.skin.R) ^ 2 + (p2.Color.G - look.skin.G) ^ 2 + (p2.Color.B - look.skin.B) ^ 2 > 1e-4 then table.insert(offSkin, k) end
					poseOff = math.max(poseOff, cfOff(p2.CFrame, parts[k].CFrame), (p2.Size - parts[k].Size).Magnitude)
				end
			end
			for _, p2 in all2 do
				if not p2.Anchored or p2.CanCollide or p2.CanTouch or p2.CanQuery or p2.CastShadow then frozenBad += 1 end
			end
			check("looks: " .. key .. ": skin rule: all 15 body parts are its skin colour", missing == 0 and #offSkin == 0, table.concat(offSkin, ", "))
			check("looks: " .. key .. ": frozen: every part anchored, no collide / touch / query / shadow", frozenBad == 0, tostring(frozenBad))
			-- the same pose, chair, sleep effects: only the look differs
			local chairOff = 0
			local chair2 = m2:FindFirstChild("Chair")
			for name, c in chair do
				local c2 = chair2 and chair2:FindFirstChild(name)
				chairOff = math.max(chairOff, if c2 and c2:IsA("BasePart") then cfOff(c2.CFrame, c.CFrame) + (c2.Size - c.Size).Magnitude else math.huge)
			end
			check("looks: " .. key .. ": every body part where Downtown's clerk has it (2e-3), the same sizes; the same chair", poseOff <= 2e-3 and chairOff <= 1e-4, string.format("%.5f / %.5f", poseOff, chairOff))
			local sameSleep = sleep ~= nil and sleep2 ~= nil and #sleep2.effects == #sleep.effects and #sleep2.movers == #sleep.movers
				and (sleep2.attach - sleep.attach).Magnitude <= 1e-4 and (sleep2.out - sleep.out).Magnitude <= 1e-6 and (sleep2.headRest - sleep.headRest).Magnitude <= 2e-3
				and (sleep2.zFrom - sleep.zFrom).Magnitude <= 2e-3 and sleep2.sound ~= nil and sleep.sound ~= nil and sleep2.sound.SoundId == sleep.sound.SoundId
			check("looks: " .. key .. ": the sleep effects are Downtown's (4 parts, the 9 breathing parts, the bubble's mouth corner on the same head, the Zs' start, the snore)", sameSleep,
				if sleep2 then string.format("%d effects, %d movers, mouth corner %.5f off", #sleep2.effects, #sleep2.movers, if sleep then (sleep2.attach - sleep.attach).Magnitude else -1) else "no sleep")
			-- its hair: an accessory on the head (its box is looser than its mesh): wall, desk, backrest
			local hairNote = "no hair part"
			local hairOk = false
			for key2, p2 in parts2 do
				if key2:find("Handle") then
					local w = eastmost(p2.CFrame, p2.Size) - WALL_U
					local dd = -math.huge
					for _, q in desk do
						dd = math.max(dd, pen(p2.CFrame, p2.Size, q.cf, q.size))
					end
					local intoBack = math.max(pen(p2.CFrame, p2.Size, back.CFrame, back.Size), 0)
					hairOk = w <= 0.15 and dd <= 0.15
					hairNote = string.format("%s: box %.2f x %.2f x %.2f, %s from the wall, %s into the desk, %s into the backrest (its box; Downtown's %s: %s)", key2, p2.Size.X, p2.Size.Y, p2.Size.Z, f3(-w), f3(math.max(dd, 0)), f3(intoBack), dHairKey, f3(dHairBack))
				end
			end
			check("looks: " .. key .. ": its hair clear of the wall and the desk", hairOk, hairNote)
			note(string.format("LOOK %s (%s): %d parts, %d instances, build %.2f s; body parts off Downtown's by at most %.5f, chair %.5f; %s", key, id, #all2, #m2:GetDescendants(), took, poseOff, chairOff, hairNote))
			m2:Destroy()
		end
		-- the controller reads the row's key: a pretend place with clerkLook "summer" (700 studs east), on the fake world
		task.wait()
		local pL = Instance.new("Part")
		pL.Name, pL.Anchored, pL.CFrame = "LookOrigin", true, O * CFrame.new(700, 0, 0)
		pL.Parent = stand
		local L = BHd.add({ id = "looktest", kind = "bank", name = "LOOK TEST", root = stand, path = { "LookOrigin" }, mark = pL.Position, clerk = true, clerkLook = "summer" })
		cam.CFrame = CFrame.new(pL.Position + Vector3.new(0, 5, BC.Near - 10))
		C2.tick(D)
		local s3 = waitState("built", 15)
		local built3 = fakeWS:FindFirstChild("LocalBankClerk") and fakeWS.LocalBankClerk:FindFirstChild("BankClerk")
		local shirt3, pants3, hair3 = wearing(built3)
		local want = worn.summer
		check("looks: the controller, at a place whose row says clerkLook \"summer\", builds the summer clerk", L ~= nil and s3 == "built" and C2.debug().place == "looktest" and want ~= nil
			and shirt3 == want[1] and pants3 == want[2] and hair3 == want[3] and shirt3 ~= dShirt, string.format("%s: %s / %s / %s", s3, shirt3, pants3, hair3))
		cam.CFrame = CFrame.new(pL.Position + Vector3.new(0, 5, BC.Far + 30))
		C2.tick(D)
		check("looks: ...and removes him beyond Far", C2.debug().state == "idle" and not fakeWS:FindFirstChild("LocalBankClerk"))
		-- (a place with no key = Downtown's clerk: the PLACES part's "test" and Downtown builds above went that way, their
		-- part count checked against Downtown's)
	end)
	check("looks: the part ran to its end", okLooks, tostring(errLooks))
	looksChecks = checks - beforeLooks
	stand:Destroy()
	fakeWS:Destroy()
	sfx:Destroy()
end

---------------------------------------------------------------------------------------------------------------------
-- the views
---------------------------------------------------------------------------------------------------------------------
local view = {}
local function row(name: string, p: BasePart)
	local c = uyd(p.Position)
	local eu, ey, ed = ext(p.CFrame, p.Size, EAST_W), ext(p.CFrame, p.Size, UP_W), ext(p.CFrame, p.Size, O.LookVector)
	table.insert(view, string.format("  %-16s u %6.2f (%5.2f..%5.2f)  y %5.2f (%5.2f..%5.2f)  d %6.2f (%5.2f..%5.2f)", name, c.X, c.X - eu, c.X + eu, c.Y, c.Y - ey, c.Y + ey, c.Z, c.Z - ed, c.Z + ed))
end
table.insert(view, "posed body and chair, bank frame (centre (box from..to)); side view = u, y; top view = u, d:")
for _, k in BODY do
	row(k, P(k))
end
for key, p in parts do
	if key:find("Handle") then
		row(key:sub(1, 16), p)
	end
end
for n, c in chair do
	row("chair " .. n, c)
end
table.insert(view, "  desk (main block): u " .. f2(deskWest) .. ".." .. f2(deskEast) .. " (rail / trim to u " .. f2(deskWest) .. "), top y " .. f3(deskTop) .. ", d " .. f2(deskS) .. ".." .. f2(deskN))

model:Destroy()
local head = string.format("checks %d, fails %d  (the checks from before v8a, Downtown: %d; places: %d; looks, v8c: %d)", checks, #fails, checks - placesChecks - looksChecks, placesChecks, looksChecks)
return head .. "\n" .. table.concat(lines, "\n") .. (if #fails > 0 then "\nFAILS:\n  " .. table.concat(fails, "\n  ") else "") .. "\n" .. table.concat(view, "\n")
