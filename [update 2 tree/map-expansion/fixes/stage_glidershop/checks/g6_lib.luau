--!nocheck
-- fixes/stage_glidershop/checks/g6_lib.luau (G6 2026-11-28; Lune 0.10.5): what the G6 checks share: the paths, worlds on the
-- fake of fixes/stage_v5/checks/v5_u_fake.luau (src with a stage's files over it), a standard R15 built as fake instances
-- (the joint table of fixes/stage_v5/checks/v5_g_check.luau: C0 / C1 of a default R15, the root 3.0 over the soles), an R6
-- stand-in, the device table and the garage's panels by UI/Garage's and UIController's own numbers.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local F = require("./g6_fake")

local L = {}
L.F = F
L.ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
L.WORK = L.ROOT .. "[update 2 tree/map-expansion/"
L.ST = L.WORK .. "fixes/stage_glidershop/src/"
L.PRE = L.WORK .. "fixes/stage_glidershop/pre/src/"
L.SRC = L.ROOT .. "src/"
local V2, V3, CF = roblox.Vector2.new, roblox.Vector3.new, roblox.CFrame
L.V2, L.V3, L.CF = V2, V3, CF

function L.overlay(dir: string): { [string]: string }
	local out = {}
	local function walk(d, rel)
		for _, name in fs.readDir(d) do
			local p = d .. name
			if fs.isDir(p) then
				walk(p .. "/", rel .. name .. "/")
			elseif string.sub(name, -4) == ".lua" then
				out[rel .. name] = p
			end
		end
	end
	walk(dir, "")
	return out
end
L.OVER_ST = L.overlay(L.ST)
L.OVER_PRE = L.overlay(L.PRE)

function L.world(over: { [string]: string }, screen: any, extra: any?)
	local files = F.tree(L.SRC, over, { UISounds = true })
	if over == L.OVER_PRE then
		files["ReplicatedStorage.Shared.GliderHold"] = nil -- (before: no such module)
	end
	local W = F.world({
		files = files, screen = screen, touch = extra and extra.touch, lastInput = extra and extra.lastInput,
		inset = extra and extra.inset, tv = extra and extra.tv,
	})
	W.read = function(o, k)
		if k == "AbsolutePosition" then
			return V2(0, 0)
		elseif k == "AbsoluteSize" or k == "AbsoluteWindowSize" then
			return screen
		elseif k == "AbsoluteContentSize" then
			return V2(0, 600)
		end
		return nil
	end
	return W
end

-- a default R15's joints: { Part0, Part1, C0 position, C1 position } (v5_g_check's table)
L.J1 = {
	Root = { "HumanoidRootPart", "LowerTorso", V3(0, -1, 0), V3(0, -0.2, 0) },
	Waist = { "LowerTorso", "UpperTorso", V3(0, 0.2, 0), V3(0, -0.8, 0) },
	Neck = { "UpperTorso", "Head", V3(0, 0.8, 0), V3(0, -0.5, 0) },
	RightShoulder = { "UpperTorso", "RightUpperArm", V3(1, 0.563, 0), V3(-0.5, 0.42, 0) },
	RightElbow = { "RightUpperArm", "RightLowerArm", V3(0, -0.334, 0), V3(0, 0.259, 0) },
	RightWrist = { "RightLowerArm", "RightHand", V3(0, -0.501, 0), V3(0, 0.125, 0) },
	LeftShoulder = { "UpperTorso", "LeftUpperArm", V3(-1, 0.563, 0), V3(0.5, 0.42, 0) },
	LeftElbow = { "LeftUpperArm", "LeftLowerArm", V3(0, -0.334, 0), V3(0, 0.259, 0) },
	LeftWrist = { "LeftLowerArm", "LeftHand", V3(0, -0.501, 0), V3(0, 0.125, 0) },
	RightHip = { "LowerTorso", "RightUpperLeg", V3(0.5, -0.2, 0), V3(0, 0.421, 0) },
	RightKnee = { "RightUpperLeg", "RightLowerLeg", V3(0, -0.401, 0), V3(0, 0.379, 0) },
	RightAnkle = { "RightLowerLeg", "RightFoot", V3(0, -0.547, 0), V3(0, 0.101, 0) },
	LeftHip = { "LowerTorso", "LeftUpperLeg", V3(-0.5, -0.2, 0), V3(0, 0.421, 0) },
	LeftKnee = { "LeftUpperLeg", "LeftLowerLeg", V3(0, -0.401, 0), V3(0, 0.379, 0) },
	LeftAnkle = { "LeftLowerLeg", "LeftFoot", V3(0, -0.547, 0), V3(0, 0.101, 0) },
}
L.HALF1 = {
	Head = V3(0.6, 0.6, 0.6), UpperTorso = V3(1, 0.8, 0.5), LowerTorso = V3(1, 0.2, 0.5),
	RightUpperArm = V3(0.5, 0.6, 0.5), LeftUpperArm = V3(0.5, 0.6, 0.5), RightLowerArm = V3(0.5, 0.55, 0.5), LeftLowerArm = V3(0.5, 0.55, 0.5),
	RightHand = V3(0.5, 0.15, 0.5), LeftHand = V3(0.5, 0.15, 0.5),
	RightUpperLeg = V3(0.5, 0.65, 0.5), LeftUpperLeg = V3(0.5, 0.65, 0.5), RightLowerLeg = V3(0.5, 0.65, 0.5), LeftLowerLeg = V3(0.5, 0.65, 0.5),
	RightFoot = V3(0.5, 0.15, 0.5), LeftFoot = V3(0.5, 0.15, 0.5),
}

local function setCF(p, cf)
	p.CFrame = cf
	p.Position = cf.Position
end
L.setCF = setCF

-- a fake R15 standing at `at` (its root): o = { k = scale, wide = shoulder width x, hat = a tall hat's height on the head,
-- hair = a small hat, drop = a joint name left out, name }
function L.r15(W, o)
	o = o or {}
	local k, wide = o.k or 1, o.wide or 1
	local m = W.inst("Model", o.name or "Avatar")
	W.inst("Humanoid", "Humanoid", m)
	local P = {}
	local function mk(name, size)
		local p = W.inst("Part", name, m)
		p.Size = size
		p.Transparency = 0
		setCF(p, CF.new())
		P[name] = p
		return p
	end
	mk("HumanoidRootPart", V3(2, 2, 1) * k).Transparency = 1
	for name, h in L.HALF1 do
		local s = h * 2 * k
		if name == "UpperTorso" then
			s = V3(s.X * wide, s.Y, s.Z)
		end
		mk(name, s)
	end
	local c0s = {}
	for name, j in L.J1 do
		local c0 = j[3] * k
		if name == "RightShoulder" or name == "LeftShoulder" then
			c0 = V3(c0.X * wide, c0.Y, c0.Z)
		end
		c0s[name] = c0
		if o.drop ~= name then
			local mo = W.inst("Motor6D", name, P[j[2]])
			mo.Part0, mo.Part1, mo.C0, mo.C1 = P[j[1]], P[j[2]], CF.new(c0), CF.new(j[4] * k)
		end
	end
	for _, s in { "Right", "Left" } do
		local a = W.inst("Attachment", s .. "GripAttachment", P[s .. "Hand"])
		a.Position = V3(0, -0.15 * k, 0)
	end
	local placed = { [P.HumanoidRootPart] = (o.at or CF.new(0, 3 * k, 0)) }
	local more = true
	while more do
		more = false
		for name, j in L.J1 do
			local p0, p1 = P[j[1]], P[j[2]]
			if placed[p0] and not placed[p1] then
				placed[p1] = placed[p0] * CF.new(c0s[name]) * CF.new(j[4] * k):Inverse()
				more = true
			end
		end
	end
	for p, cf in placed do
		setCF(p, cf)
	end
	local function hat(name, h)
		local acc = W.inst("Accessory", name, m)
		local handle = W.inst("Part", "Handle", acc)
		handle.Size = V3(1.2 * k, h, 1.2 * k)
		handle.Transparency = 0
		local head = P.Head
		setCF(handle, head.CFrame * CF.new(0, head.Size.Y / 2 + h / 2, 0))
		local w = W.inst("Weld", "AccessoryWeld", handle)
		w.Part0, w.Part1 = handle, head
		w.C0 = CF.new(0, -h / 2, 0)
		w.C1 = CF.new(0, head.Size.Y / 2, 0)
		return acc
	end
	if o.hat then
		hat("TallHat", o.hat)
	end
	if o.hair then
		hat("Hair", o.hair)
	end
	return m, P
end

function L.r6(W)
	local m = W.inst("Model", "R6")
	W.inst("Humanoid", "Humanoid", m)
	for _, n in { "HumanoidRootPart", "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
		local p = W.inst("Part", n, m)
		p.Size = V3(1, 1, 1)
		setCF(p, CF.new())
	end
	return m
end

function L.destroyed(o): boolean
	return rawget(o, "_destroyed") == true
end

function L.parts(m)
	local out = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

-- devices: { name, W, H, top inset, side inset, bottom inset, tv, touch } (fixes/stage_v5/checks/v5_u_check's eight + a laptop)
L.DEVICES = {
	{ "iPhone SE", 667, 375, 36, 0, 0, false, true },
	{ "iPhone 12-14", 844, 390, 36, 47, 21, false, true },
	{ "iPhone Pro Max", 932, 430, 36, 59, 21, false, true },
	{ "Android", 640, 360, 36, 0, 0, false, true },
	{ "iPad", 1024, 768, 58, 0, 0, false, true },
	{ "iPad Pro", 1366, 1024, 58, 0, 20, false, true },
	{ "Laptop", 1366, 768, 58, 0, 0, false, false },
	{ "PC", 1920, 1080, 58, 0, 0, false, false },
	{ "TV", 1920, 1080, 58, 0, 0, true, false },
}

-- the garage's panels on a device as screen fractions (UI/Garage's layout numbers, UIController's scale rule):
-- -> { free = { x0, y0, x1, y1 } (the 3D view's open area, hard), soft = { list of { x0, y0, x1, y1 } } (the leaderboard,
--    a tablet's bottom-right cash box), phone }
function L.panels(d)
	local W, H, top, side, bottom, tv = d[2], d[3], d[4], d[5], d[6], d[7]
	local gw, gh = W - 2 * side, H - top - bottom
	local phone = math.min(gw, gh) < 520
	local dx, dy = if phone then 844 else 1280, if phone then 390 else 720
	local s = math.clamp(math.min(gw / dx, gh / dy), 0.5, 3.2)
	if tv and not phone then
		s = math.min(3.2, s * 1.15)
	end
	local rw, rh = gw / s, gh / s
	local function px(xr, yr)
		return (side + xr * s) / W, (top + yr * s) / H
	end
	local free = {}
	local soft = {}
	local M = 6 -- units kept clear of a panel
	if phone then
		local x0, y0 = px(16 + 250 + M, 16 + 34 + M)
		local x1, y1 = px(rw - M, rh - 116 - M)
		free = { x0, y0, x1, y1 }
	else
		local x0, y0 = px(22 + 340 + 12 + 342 + M, 22 + 42 + M)
		local x1, y1 = px(rw - M, rh - M)
		free = { x0, y0, x1, y1 }
		if not tv then
			-- Roblox's leaderboard (UIController LIST_CLEAR 260 px from the right, 62 px down, half the screen tall + 16.5 + 48)
			table.insert(soft, { (W - 260) / W, 62 / H, 1, (62 + H / 2 + 16.5 + 48) / H })
			if d[8] then
				local a, b = px(rw - 22 - 210, rh - 22 - 42)
				table.insert(soft, { a, b, 1, 1 })
			end
		end
	end
	return { free = free, soft = soft, phone = phone, s = s }
end

return L
