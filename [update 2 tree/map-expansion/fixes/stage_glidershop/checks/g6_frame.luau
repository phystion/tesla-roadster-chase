--!nocheck
-- fixes/stage_glidershop/checks/g6_frame.luau (G6 2026-11-28; Lune 0.10.5): THE GLIDER VIEW'S FRAMING, device by device. The
-- staged Showroom on the fake (src + the stage): setGlider with a standard R15 copy (and a x1.3 one), the turntable at the
-- view's own yaw, garageCamera("Glider", t) over the drift's whole cycle, then MenuController's tiltView (its base pitch, its
-- ShiftX; copied below: a local of MenuController), every shown part's corners projected; the box they make against the
-- garage's panels (g6_lib.panels). Used as a library by g6_check.luau (L.frame) and run alone it prints the table.
local roblox = require("@lune/roblox")
local L = require("./g6_lib")
local V2, V3, CF = L.V2, L.V3, L.CF

local Fr = {}
local IDS = { "Classic", "Dome", "Para", "Kite", "Delta", "Twin", "Checker", "Neon", "Admin" }
Fr.IDS = IDS

-- MenuController's tiltView at rest (spin.tilt = 0), copied: TILT = { Base 7 deg, Floor 1.2, ShiftX 0.065 }
local TILT = { Base = math.rad(7), Floor = 1.2, ShiftX = 0.065 }
local function tiltView(target, fov, carPos, originY, vp)
	local centre = carPos + V3(0, 1.6, 0)
	local eye = target.Position
	local look = target.LookVector
	local depth = math.max(2, (centre - eye):Dot(look))
	local pivot = eye + look * depth
	local floorY = originY + TILT.Floor
	local function at(pitch)
		local r = CF.fromAxisAngle(target.RightVector, -pitch)
		return CF.new(pivot) * r * CF.new(-pivot) * target
	end
	local pitch = TILT.Base
	local cf = at(pitch)
	if cf.Position.Y < floorY then
		for _ = 1, 12 do
			pitch += math.rad(2)
			cf = at(pitch)
			if cf.Position.Y >= floorY then
				break
			end
		end
	end
	local aspect = vp.X / vp.Y
	local halfH = math.atan(math.tan(math.rad((fov or 50) / 2)) * aspect)
	local yaw = math.atan(2 * TILT.ShiftX * math.tan(halfH))
	return CF.new(cf.Position) * CF.fromAxisAngle(V3(0, 1, 0), yaw) * cf.Rotation
end
Fr.tiltView = tiltView

local function corners(cf, size)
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

-- one device, one glider: -> { box = { x0, y0, x1, y1 } (screen fractions), eye = the camera (room frame), k, holder }
-- views = an override of Showroom.Views.Glider (tuning) or nil
function Fr.measure(d, id, bodyOpts, views)
	local vp = V2(d[2], d[3])
	local W = L.world(L.OVER_ST, vp, { tv = d[7], touch = d[8] })
	local Sh = W.require("ReplicatedStorage.Shared.Showroom")
	if views then
		for k, v in views do
			Sh.Views.Glider[k] = v
		end
		local spec = Sh.Views.Glider
		local toCamera = spec.eye - spec.look
		spec.yaw = math.atan2(-toCamera.X, -toCamera.Z) + spec.present
	end
	local GH = W.require("ReplicatedStorage.Shared.GliderHold")
	GH.avatar = function()
		return if bodyOpts == false then nil else (L.r15(W, bodyOpts))
	end
	local set = W.inst("Model", "RoadsterShowroom", W.workspace)
	local tt = W.inst("Part", "Turntable", set)
	local car = W.inst("Model", "Car", set)
	local origin = CF.new(0, 3000, 0)
	local spec = Sh.Views.Glider
	local self = setmetatable({ set = set, origin = origin, tableAngle = spec.yaw, turntable = tt, visWarned = {}, carModel = car,
		visuals = {}, view = "Glider", shown = true, time = 0 }, Sh)
	Sh.setGlider(self, id)
	local g = set:FindFirstChild("ShowroomGlider")
	local k = self.gliderScale or 1
	local pivot = origin * CF.Angles(0, self.tableAngle, 0) * self.gliderAt
	-- every shown part's corners, scaled about the pivot (the fake's ScaleTo only records)
	local pts = {}
	for _, p in L.parts(g) do
		if (p.Transparency or 0) < 1 then
			local lcf = pivot:Inverse() * p.CFrame
			local scaled = CF.new(lcf.Position * k) * lcf.Rotation
			for _, c in corners(pivot * scaled, p.Size * k) do
				table.insert(pts, c)
			end
		end
	end
	local box = { math.huge, math.huge, -math.huge, -math.huge }
	local eyes = {}
	for i = 0, 60 do
		local t = i * 1.0
		local target, fov = Sh.garageCamera(self, "Glider", t)
		local cam = tiltView(target, fov, origin.Position, origin.Position.Y, vp)
		table.insert(eyes, origin:PointToObjectSpace(cam.Position))
		local tv = math.tan(math.rad(fov / 2))
		local aspect = vp.X / vp.Y
		for _, p in pts do
			local lp = cam:PointToObjectSpace(p)
			local x = 0.5 + 0.5 * (lp.X / -lp.Z) / (tv * aspect)
			local y = 0.5 - 0.5 * (lp.Y / -lp.Z) / tv
			box[1], box[2] = math.min(box[1], x), math.min(box[2], y)
			box[3], box[4] = math.max(box[3], x), math.max(box[4], y)
		end
	end
	return { box = box, eyes = eyes, k = k, held = self.gliderHeld, carParent = car.Parent, warns = W.warns, self = self, set = set, car = car, W = W, Sh = Sh }
end

-- inside the panels' open area? -> ok, the worst overshoot (fraction), soft overlap (fraction of the box's area)
function Fr.judge(d, box)
	local pn = L.panels(d)
	local f = pn.free
	local over = math.max(f[1] - box[1], f[2] - box[2], box[3] - f[3], box[4] - f[4])
	local area = math.max(1e-9, (box[3] - box[1]) * (box[4] - box[2]))
	local soft = 0
	for _, r in pn.soft do
		local ix = math.max(0, math.min(box[3], r[3]) - math.max(box[1], r[1]))
		local iy = math.max(0, math.min(box[4], r[4]) - math.max(box[2], r[2]))
		soft = math.max(soft, ix * iy / area)
	end
	return over <= 0, over, soft, pn
end

if not _G.G6_FRAME_LIB then
	print(("%-15s %-8s %-6s  x %5s .. %5s  y %5s .. %5s  | free x %5s .. %5s  y %5s .. %5s | over  soft"):format("device", "glider", "body", "", "", "", "", "", "", "", ""))
	for _, d in L.DEVICES do
		for _, id in IDS do
			for _, bo in { {}, { k = 1.3 } } do
				local r = Fr.measure(d, id, bo)
				local ok, over, soft, pn = Fr.judge(d, r.box)
				local f = pn.free
				print(("%-15s %-8s %-6s  x %.3f .. %.3f  y %.3f .. %.3f  | free x %.3f .. %.3f  y %.3f .. %.3f | %s %+.3f %.2f k %.2f"):format(d[1], id, if bo.k then "x1.3" else "std",
					r.box[1], r.box[3], r.box[2], r.box[4], f[1], f[3], f[2], f[4], if ok then "ok " else "OUT", over, soft, r.k))
			end
		end
	end
end
return Fr
