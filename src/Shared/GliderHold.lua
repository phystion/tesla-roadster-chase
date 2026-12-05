--!strict
-- GliderHold (G6 2026-11-28, the user: "make it so it displays the player holding them, not the car"): the shop's glider with
-- a copy of the player's own avatar hanging under it as in the dive. ONE way for every shop view:
--   Shared/Showroom:setGlider (the garage's turntable), UI/ItemVisual (the in-world shop's turning showcase), UI/ItemPreview
--   "Glider" with attrs.Holder (the detail card). (RING RUN's prize pictures ask for no holder: the glider alone, as before.)
-- How, reusing what the game already has:
--   * the copy: Shared/AdminAbuse/CineRig.fromCharacter, as the skydive film's standing copy (CineRig.new strips its scripts
--     and makes every joint a Motor6D); while the player sits in a car (DriverPoseController hides the hats that stand out of
--     the cabin on this client) CineRig.fromUser, fetched once in the background
--   * the legs, waist and neck: the dive's own canopy pose at rest (Shared/SkydiveView.pose "canopy")
--   * each hand on what the style holds (Shared/Gliders.hold: a line, the delta's control bar) by DriverPose.solve, the
--     two-bone solve the bike's rider and the yoke's arms use
--   * every part then placed ONCE through its own joints (Motor6D C0 * Transform * C1^-1, the accessories by their welds) and
--     anchored: nothing moves per frame, nothing is simulated (a ViewportFrame needs no WorldModel for it)
--   * the glider's lines re-hung from the copy's shoulders (Gliders.shoulder: the dive's points)
-- API:
--   GliderHold.Config                         the numbers (below)
--   GliderHold.avatar(onReady?) -> Model?     a fresh copy of the local player's R15 avatar, the caller's to keep or destroy.
--                                             nil = no character, an R6 one, every way failed, or seated with the fetch still
--                                             out (onReady is then called once when it lands)
--   GliderHold.pose(id, body?, paint?) -> (Model, info)
--       Gliders.model(id, paint) (pivot = the body's root) with `body` posed under it as its child Model "Holder". A body that
--       is nil, R6 or lacks a joint the pose needs is destroyed and the glider comes alone (never an error: a failure is
--       warned once). info = { holder = bool, hands = { Right = studs?, Left = studs? } (a held hand's grip point from its
--       target), hats = accessories left off (they would stand in the canopy), minY / maxY = the lowest / highest shown part
--       corner (glider space, before any scale), parts = BaseParts in the model }
--   GliderHold.release()                      drops the kept templates (a new character replaces them by itself)
-- Everything made: anchored, no collision / query / touch, no shadow; never Neon, no light. The caller owns the model.
local Players = game:GetService("Players")
local Shared = script.Parent
local Gliders: any = require(Shared:WaitForChild("Gliders") :: any)
local DriverPose: any = require(Shared:WaitForChild("DriverPose") :: any)
local SkydiveView: any = require(Shared:WaitForChild("SkydiveView") :: any)
local CineRig: any = require((Shared:WaitForChild("AdminAbuse") :: any):WaitForChild("CineRig") :: any)

local GliderHold = {}

local V3 = Vector3.new
local rad = math.rad

GliderHold.Config = {
	-- what each style's hands hold: "mid" = the middle pair of lines (a hand on each, up over the head), "outer" = the outer
	-- pair, "bar" = the delta's control bar, "one" = the right hand on its line and the left arm free
	Hold = { ram = "mid", para = "mid", twin = "mid", checker = "mid", admin = "mid", dome = "outer", delta = "bar", kite = "one" },
	Reach = 0.9, -- a held point on a line: this share of the arm's whole reach from its shoulder joint
	BarOut = 0.35, -- the delta: each hand this far outside its shoulder joint along the bar (kept BarEnd inside the bar's ends)
	BarEnd = 0.2,
	-- the right elbow points this way (glider axes: +X right, +Y up, -Z ahead; the left one mirrored)
	Pole = { line = V3(1, -0.5, 0.4), bar = V3(1, -1, 0.3) },
	Elbow = 12, -- degrees: the solve's starting elbow (DriverPose.POSE.elbow)
	Free = { shoulder = { 0, 0, -22 }, elbow = { 30, 0, 0 } }, -- "one": the free left arm, degrees (SkydiveView's convention)
	HatClear = 0.2, -- an accessory whose handle's box comes within this of a glider part's box is left off the copy
}
local K = GliderHold.Config

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, ...: any)
	if not warned[key] then
		warned[key] = true
		warn("[GliderHold]", ...)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- THE COPY
---------------------------------------------------------------------------------------------------------------------
-- (strong references only; `char` is replaced by the next call after a respawn)
local cache: any = { char = nil, sig = -1, tpl = nil, user = nil, userDone = false, fetching = false, waiters = {} }

local function clean(m: Model?): Model?
	if not m then
		return nil
	end
	local ok, err = pcall(CineRig.new, m, nil)
	if ok then
		return m
	end
	warnOnce("clean", "the copy could not be prepared:", err)
	m:Destroy()
	return nil
end

function GliderHold.avatar(onReady: (() -> ())?): Model?
	local player = Players.LocalPlayer
	local char = player and player.Character
	if not player or not char or char:FindFirstChild("UpperTorso") == nil then
		return nil -- no character, or an R6 one: the glider alone
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart ~= nil then
		-- seated: the saved avatar (the character's own hats may be hidden by DriverPoseController), once, in the background
		if cache.user then
			return cache.user:Clone()
		end
		if onReady then
			table.insert(cache.waiters, onReady)
		end
		if not cache.fetching and not cache.userDone then
			cache.fetching = true
			local uid = player.UserId
			task.spawn(function()
				local m = CineRig.fromUser(uid) or CineRig.fromCharacter(player)
				cache.user = clean(m)
				cache.userDone = true
				cache.fetching = false
				local list = cache.waiters
				cache.waiters = {}
				for _, f in list do
					task.spawn(f)
				end
			end)
		end
		return nil
	end
	-- standing: a copy of the character as it stands (made again when the character or what it wears changes)
	local sig = #char:GetChildren()
	if cache.tpl == nil or cache.char ~= char or cache.sig ~= sig then
		if cache.tpl then
			cache.tpl:Destroy()
		end
		cache.char, cache.sig = char, sig
		cache.tpl = clean(CineRig.fromCharacter(player))
	end
	return if cache.tpl then cache.tpl:Clone() else nil
end

function GliderHold.release()
	if cache.tpl then
		cache.tpl:Destroy()
	end
	if cache.user then
		cache.user:Destroy()
	end
	cache.char, cache.sig, cache.tpl, cache.user, cache.userDone = nil, -1, nil, nil, false
end

---------------------------------------------------------------------------------------------------------------------
-- THE POSE
---------------------------------------------------------------------------------------------------------------------
local NEEDED = { "Root", "Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist" }
local JOINTS = { Motor6D = true, Weld = true, ManualWeld = true, AccessoryWeld = true, Motor = true, Snap = true, Glue = true }

-- the dive's canopy pose at rest (no sway, no snap, no flare), as joint Transforms
local function divePose(): { [string]: CFrame }
	local out: any = {}
	SkydiveView.pose("canopy", { t = 0, sink = 0, lean = 0, turn = 0, flare = 0, seed = 0 }, out)
	local pose: { [string]: CFrame } = {}
	for name, a in out do
		pose[name] = CFrame.Angles(rad(a[1]), rad(a[2]), rad(a[3]))
	end
	return pose
end

local function angles(a: { number }): CFrame
	return CFrame.Angles(rad(a[1]), rad(a[2]), rad(a[3]))
end

-- the point a + u (b - a), u in 0 .. 1, that lies d from c (the root further along the line); the nearest point when none
local function onLine(a: Vector3, b: Vector3, c: Vector3, d: number): Vector3
	local ab, ca = b - a, a - c
	local A = ab:Dot(ab)
	if A < 1e-9 then
		return a
	end
	local B = 2 * ab:Dot(ca)
	local C = ca:Dot(ca) - d * d
	local disc = B * B - 4 * A * C
	if disc < 0 then
		return a + ab * math.clamp(-ca:Dot(ab) / A, 0, 1)
	end
	return a + ab * math.clamp((-B + math.sqrt(disc)) / (2 * A), 0, 1)
end

-- one arm's grip point onto `target` (glider space) from the upper torso at UT: (shoulder Transform, elbow Transform, the
-- shoulder joint's place, the arm's reach, the grip point in the hand) or nil when the arm's joints are not all there
local function armTo(body: Model, side: string, UT: CFrame, target: Vector3?, pole: Vector3): (CFrame?, CFrame?, Vector3?, number, Vector3)
	local _, c0a, _, c1a = DriverPose.jointFrames(body, side .. "Shoulder")
	local _, c0b, _, c1b = DriverPose.jointFrames(body, side .. "Elbow")
	local _, c0c, hand, c1c = DriverPose.jointFrames(body, side .. "Wrist")
	if not hand then
		return nil, nil, nil, 0, Vector3.zero
	end
	local P = UT * c0a
	local toEnd = c1b:Inverse() * c0c
	local g = (hand :: BasePart):FindFirstChild(side .. "GripAttachment")
	local gp = if g and g:IsA("Attachment") then (g :: Attachment).Position else Vector3.zero
	local seg = toEnd * c1c:Inverse() * gp
	local s = { M = c1a:Inverse() * c0b, Ts = CFrame.identity }
	local len = (s.M.Position.Magnitude + seg.Magnitude) * 0.995
	if not target then
		return nil, nil, P.Position, len, gp
	end
	local Ts, th = DriverPose.solve(s, seg, P:PointToObjectSpace(target), len, rad(K.Elbow), P:VectorToObjectSpace(pole))
	return Ts, CFrame.Angles(th, 0, 0), P.Position, len, gp
end

-- every part where its joints put it with the root at rootAt and each Motor6D turned by `pose`; anchored, inert
local function bake(body: Model, root: BasePart, rootAt: CFrame, pose: { [string]: CFrame })
	local links: { [BasePart]: { any } } = {}
	local function link(a: BasePart, b: BasePart, off: CFrame)
		local la = links[a] or {}
		links[a] = la
		table.insert(la, { b, off })
		local lb = links[b] or {}
		links[b] = lb
		table.insert(lb, { a, off:Inverse() })
	end
	for _, d in body:GetDescendants() do
		local cls = d.ClassName
		if JOINTS[cls] then
			local j = d :: any
			local p0, p1 = j.Part0, j.Part1
			if p0 and p1 and p0 ~= p1 and p0:IsA("BasePart") and p1:IsA("BasePart") then
				local t = if cls == "Motor6D" then (pose[d.Name] or CFrame.identity) else CFrame.identity
				link(p0, p1, j.C0 * t * j.C1:Inverse())
			end
		elseif cls == "WeldConstraint" then
			local w = d :: any
			local p0, p1 = w.Part0, w.Part1
			if p0 and p1 and p0 ~= p1 and p0:IsA("BasePart") and p1:IsA("BasePart") then
				link(p0, p1, p0.CFrame:ToObjectSpace(p1.CFrame))
			end
		end
	end
	local old = root.CFrame
	local placed: { [BasePart]: CFrame } = { [root] = rootAt }
	local queue = { root }
	local i = 1
	while i <= #queue do
		local p = queue[i]
		i += 1
		local cf = placed[p]
		for _, l in links[p] or {} do
			local q = l[1]
			if placed[q] == nil then
				placed[q] = cf * l[2]
				table.insert(queue, q)
			end
		end
	end
	for _, d in body:GetDescendants() do
		if d:IsA("BasePart") then
			local p = d :: BasePart
			p.CFrame = placed[p] or rootAt * old:ToObjectSpace(p.CFrame)
			p.Anchored = true
			p.Massless = true
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
			p.CastShadow = false
		end
	end
end

local function corners(cf: CFrame, size: Vector3): { Vector3 }
	local h = size / 2
	local out = {}
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(out, cf:PointToWorldSpace(V3(h.X * sx, h.Y * sy, h.Z * sz)))
			end
		end
	end
	return out
end

-- do two boxes (frame, half size) overlap? (the separating-axis test: their 3 + 3 axes and the 9 crossings)
local function boxesMeet(a: CFrame, ha: Vector3, b: CFrame, hb: Vector3): boolean
	local A = { a.RightVector, a.UpVector, a.LookVector }
	local B = { b.RightVector, b.UpVector, b.LookVector }
	local ea, eb = { ha.X, ha.Y, ha.Z }, { hb.X, hb.Y, hb.Z }
	local t = b.Position - a.Position
	local axes = { A[1], A[2], A[3], B[1], B[2], B[3] }
	for i = 1, 3 do
		for j = 1, 3 do
			local c = A[i]:Cross(B[j])
			if c.Magnitude > 1e-6 then
				table.insert(axes, c.Unit)
			end
		end
	end
	for _, ax in axes do
		local ra, rb = 0, 0
		for i = 1, 3 do
			ra += ea[i] * math.abs(A[i]:Dot(ax))
			rb += eb[i] * math.abs(B[i]:Dot(ax))
		end
		if math.abs(t:Dot(ax)) > ra + rb then
			return false
		end
	end
	return true
end

-- the body under the glider (glider space: the body's root at the origin, facing -Z)
local function hang(model: Model, body: Model, id: string, info: any)
	if body:FindFirstChild("UpperTorso") == nil or body:FindFirstChild("Torso") ~= nil or body:FindFirstChild("HumanoidRootPart") == nil then
		return -- R6 (or not a body): the glider alone
	end
	CineRig.new(body, nil) -- (scripts out, joints Motor6Ds, no Animator; a second call changes nothing)
	for _, name in NEEDED do
		local _, _, p1 = DriverPose.jointFrames(body, name)
		if not p1 then
			warnOnce("joint" .. name, "the copy has no joint", name, ": the glider alone")
			return
		end
	end
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart
	local utPart = body:FindFirstChild("UpperTorso") :: BasePart
	local rootAt = CFrame.identity
	local pose = divePose()
	local UT = DriverPose.partAt(body, utPart, rootAt, pose)
	if not UT then
		warnOnce("chain", "the copy's upper torso can't be followed through its joints: the glider alone")
		return
	end
	local hold = Gliders.hold(id)
	local mode = K.Hold[hold.style] or "mid"
	local targets: { [string]: Vector3 } = {}
	local grips: { [string]: Vector3 } = {}
	for _, side in { "Right", "Left" } do
		local sx = if side == "Right" then 1 else -1
		local mirror = V3(sx, 1, 1)
		if mode == "one" and side == "Left" then
			pose.LeftShoulder = angles(K.Free.shoulder)
			pose.LeftElbow = angles(K.Free.elbow)
			pose.LeftWrist = CFrame.identity
			continue
		end
		-- where the shoulder joint is and how far the arm reaches (no target yet)
		local _, _, pivot, len = armTo(body, side, UT, nil, Vector3.zero)
		if not pivot then
			return
		end
		local target: Vector3? = nil
		if mode == "bar" and hold.bar then
			local a, b = hold.bar[1], hold.bar[2]
			local lo, hi = math.min(a.X, b.X) + K.BarEnd, math.max(a.X, b.X) - K.BarEnd
			local x = math.clamp(sx * (math.abs(pivot.X) + K.BarOut), lo, hi)
			local u = if math.abs(b.X - a.X) > 1e-6 then (x - a.X) / (b.X - a.X) else 0.5
			target = a + (b - a) * u
		else
			local want = sx * (if mode == "mid" then 0.45 else 1)
			for _, ln in hold.lines do
				if math.abs(ln.side - want) < 1e-3 then
					target = onLine(UT * Gliders.shoulder(utPart, ln.side), ln.at, pivot, K.Reach * len)
					break
				end
			end
		end
		if not target then
			warnOnce("target" .. hold.style, "no hold for", hold.style, side, ": the glider alone")
			return
		end
		local Ts, Te, _, _, gp = armTo(body, side, UT, target, (if mode == "bar" then K.Pole.bar else K.Pole.line) * mirror)
		if not Ts or not Te then
			return
		end
		pose[side .. "Shoulder"] = Ts
		pose[side .. "Elbow"] = Te
		pose[side .. "Wrist"] = CFrame.identity
		targets[side] = target
		grips[side] = gp
	end
	bake(body, root, rootAt, pose)
	-- how close each held hand came
	for side, target in targets do
		local hand = body:FindFirstChild(side .. "Hand")
		if hand and hand:IsA("BasePart") then
			info.hands[side] = ((hand :: BasePart).CFrame * grips[side] - target).Magnitude
		end
	end
	-- the lines from the copy's own shoulders (where the dive hangs them), not the stand-in points Gliders.model left
	local utNow = utPart.CFrame
	for _, d in model:GetDescendants() do
		if d:IsA("Beam") then
			local a0 = (d :: Beam).Attachment0
			local part = a0 and a0.Parent
			if a0 and a0.Name == "GliderShoulder" and part and part:IsA("BasePart") then
				local w = (part :: BasePart).CFrame * a0.Position
				local side = w.X / 0.9
				local best, bestD = 1, math.huge
				for _, v in { -1, -0.45, 0.45, 1 } do
					if math.abs(v - side) < bestD then
						best, bestD = v, math.abs(v - side)
					end
				end
				a0.Position = (part :: BasePart).CFrame:PointToObjectSpace(utNow * Gliders.shoulder(utPart, best))
			end
		end
	end
	-- a hat that would stand inside the glider is left off (a tall hat under the delta's keel)
	local gparts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(gparts, d)
		end
	end
	for _, acc in body:GetChildren() do
		if acc:IsA("Accessory") then
			local handle = acc:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				local h = handle :: BasePart
				local hh = h.Size / 2 + V3(K.HatClear, K.HatClear, K.HatClear)
				local hit = false
				for _, gp in gparts do
					local q = gp :: BasePart
					if boxesMeet(h.CFrame, hh, q.CFrame, q.Size / 2) then
						hit = true
						break
					end
				end
				if hit then
					acc:Destroy()
					info.hats += 1
				end
			end
		end
	end
	body.Name = "Holder"
	body.Parent = model
	info.holder = true
end

function GliderHold.pose(id: string, body: Model?, paint: Color3?): (Model, any)
	local model: Model = Gliders.model(id, paint)
	local info: any = { holder = false, hands = {}, hats = 0, minY = 0, maxY = 0, parts = 0 }
	if body then
		local ok, err = pcall(hang, model, body, id, info)
		if not ok then
			warnOnce("hang", "the copy could not be posed:", err, ": the glider alone")
		end
		if not info.holder then
			if body.Parent == model then
				body.Parent = nil
			end
			body:Destroy()
			info.holder, info.hands, info.hats = false, {}, 0
		end
	end
	local lo, hi, n = math.huge, -math.huge, 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
			local p = d :: BasePart
			if p.Transparency < 1 then
				for _, c in corners(p.CFrame, p.Size) do
					lo, hi = math.min(lo, c.Y), math.max(hi, c.Y)
				end
			end
		end
	end
	info.minY, info.maxY, info.parts = if n > 0 then lo else 0, if n > 0 then hi else 0, n
	model:SetAttribute("GliderHolder", info.holder)
	return model, info
end

return GliderHold
