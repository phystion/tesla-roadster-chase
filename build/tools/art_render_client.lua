-- ART agent (2026-10-21): renders OUR car (Visuals.createRoadster, the same model the garage's 3D
-- cards use) in a big ViewportFrame in a play-test client, for two-background matting:
-- capture with a black and a white background, then build/tools/matte_capture.py recovers the
-- exact alpha. Paste the whole file into eval_client_runtime once (it installs _G.ArtRender), then:
--   _G.ArtRender.setup()                          -- big VP centred, every other ScreenGui hidden
--   _G.ArtRender.car({ doors = "GullWing", lift = 2.6, only = function(p) ... end })
--   _G.ArtRender.frame(Vector3.new(-1, 0.22, -0.42), 0.82)   -- like ItemVisual VIEWS
--   _G.ArtRender.bg(true | false)                  -- white / black background
--   _G.ArtRender.points()                          -- projected key points (VP pixels) as JSON
--   _G.ArtRender.cleanup()                         -- restores the hidden ScreenGuis
-- Nothing here is saved or replicated; it lives in the local PlayerGui only.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local Shared = RS:WaitForChild("Shared")
local Visuals = require(Shared:WaitForChild("Visuals"))
local Config = require(Shared:WaitForChild("Config"))
local CarFeel = require(Shared:WaitForChild("CarFeelConfig"))
local pg = Players.LocalPlayer:WaitForChild("PlayerGui")

local A = _G.ArtRender or {}
_G.ArtRender = A

local STRIP = { "JointInstance", "WeldConstraint", "Light", "ParticleEmitter", "Beam", "Trail", "Sound", "Smoke", "Fire", "Sparkles" }

local function bake(m)
	local placed = {}
	local function place(p)
		local cf = placed[p]
		if cf then
			return cf
		end
		local w = p:FindFirstChildOfClass("Weld")
		if w and w.Part1 == p and w.Part0 and w.Part0 ~= p then
			cf = place(w.Part0) * w.C0 * w.C1:Inverse()
		else
			cf = p.CFrame
		end
		placed[p] = cf
		return cf
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			place(d)
		end
	end
	for p, cf in placed do
		p.CFrame = cf
		p.Anchored = true
	end
end

function A.setup(w, h)
	A.cleanup()
	A.hidden = {}
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			g.Enabled = false
			table.insert(A.hidden, g)
		end
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "_ArtRender"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 10000
	gui.ResetOnSpawn = false
	local screen = workspace.CurrentCamera.ViewportSize
	h = h or math.floor(math.min(screen.Y - 80, (screen.X - 80) * 0.75))
	w = w or math.floor(h * 4 / 3)
	local vp = Instance.new("ViewportFrame")
	vp.Name = "VP"
	vp.Size = UDim2.fromOffset(w, h)
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.Position = UDim2.new(0.5, 0, 0.5, 20)
	vp.BackgroundTransparency = 0
	vp.BackgroundColor3 = Color3.new(0, 0, 0)
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(185, 188, 196)
	vp.LightColor = Color3.fromRGB(255, 252, 246)
	vp.LightDirection = Vector3.new(-0.6, -1, -0.5)
	vp.Parent = gui
	local wm = Instance.new("WorldModel")
	wm.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = vp
	vp.CurrentCamera = cam
	gui.Parent = pg
	A.gui, A.vp, A.wm, A.cam = gui, vp, wm, cam
	task.wait()
	return { x = vp.AbsolutePosition.X, y = vp.AbsolutePosition.Y, w = vp.AbsoluteSize.X, h = vp.AbsoluteSize.Y, sx = screen.X, sy = screen.Y }
end

-- o.look = equipped table; o.doors = "Butterfly" | "GullWing"; o.lift = studs; o.only(part) -> bool keeps
-- only those parts; o.white(part) -> bool paints those parts plain white SmoothPlastic (effect masks)
function A.car(o)
	o = o or {}
	if A.model then
		A.model:Destroy()
	end
	local m = Visuals.createRoadster(nil, Config.lookAttributes(o.look or {}), Config)
	if o.doors then
		Visuals.setDoors(m, "Both", o.doors)
		for _ = 1, 12 do
			Visuals.animate(m, 0.25, { speed = 0, steer = 0, thrust = 0, time = 0, height = 0, doors = "Both", doorStyle = o.doors })
		end
	end
	if o.interior then
		Visuals.setInteriorView(m, true)
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then
			d:Destroy()
		end
	end
	bake(m)
	A.nozzles = Visuals.nozzleOffsets(m)
	for _, d in m:GetDescendants() do
		for _, cls in STRIP do
			if d:IsA(cls) then
				d:Destroy()
				break
			end
		end
	end
	local root = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
	A.root = root
	if o.lift and o.lift ~= 0 then
		m:PivotTo(m:GetPivot() + Vector3.new(0, o.lift, 0))
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			if o.only and not o.only(d) then
				d.Transparency = 1
				for _, s in d:GetDescendants() do
					if s:IsA("SurfaceGui") or s:IsA("Decal") or s:IsA("Texture") then
						s:Destroy()
					end
				end
			elseif o.white and o.white(d) then
				d.Color = Color3.new(1, 1, 1)
				d.Material = Enum.Material.SmoothPlastic
				d.Reflectance = 0
				d.Transparency = 0
			end
		end
	end
	m.Parent = A.wm
	A.model = m
	return #m:GetDescendants()
end

local function corners(cf, size)
	local out = {}
	local h = size / 2
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(out, cf:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)))
			end
		end
	end
	return out
end

-- camera direction from the framed centre (car faces -Z), fill < 1 = closer; extra = more world
-- points the frame must hold (effects drawn later: the glow pool, the jets, the ribbons)
function A.frame(dir, fill, extra)
	local pts = {}
	for _, d in A.model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 and d.Size.Magnitude < 40 then
			for _, q in corners(d.CFrame, d.Size) do
				table.insert(pts, q)
			end
		end
	end
	for _, p in extra or {} do
		table.insert(pts, p)
	end
	local lo, hi = pts[1], pts[1]
	for _, p in pts do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local c = (lo + hi) / 2
	local s = A.vp.AbsoluteSize
	local aspect = s.X / s.Y
	local look = CFrame.lookAt(c + dir.Unit, c)
	local tv = math.tan(math.rad(A.cam.FieldOfView / 2)) * fill
	local th = tv * aspect
	local dist = 0
	for _, p in pts do
		local lp = look:PointToObjectSpace(p) - look:PointToObjectSpace(c)
		local z = -lp.Z
		dist = math.max(dist, z + math.abs(lp.X) / th, z + math.abs(lp.Y) / tv)
	end
	A.cam.CFrame = CFrame.lookAt(c + dir.Unit * dist, c)
	return dist
end

function A.bg(white)
	A.vp.BackgroundColor3 = if white then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
end

-- VP pixel position of a world point (nil behind the camera) and px per stud there
local function project(p)
	local cam = A.cam
	local lp = cam.CFrame:PointToObjectSpace(p)
	if lp.Z >= -0.05 then
		return nil
	end
	local s = A.vp.AbsoluteSize
	local t = math.tan(math.rad(cam.FieldOfView / 2))
	local x = (0.5 + (lp.X / -lp.Z) / (t * (s.X / s.Y)) * 0.5) * s.X
	local y = (0.5 - (lp.Y / -lp.Z) / t * 0.5) * s.Y
	local pps = s.Y / (2 * -lp.Z * t)
	return { math.floor(x * 10 + 0.5) / 10, math.floor(y * 10 + 0.5) / 10, math.floor(pps * 100 + 0.5) / 100 }
end
A.project = project

-- Key points for the effect layers, in car space (root CFrame), projected: the four wheel contact
-- points and the footprint corners (glow), the nozzles + the ground under them (jets), the side jets,
-- and the two rear-corner trail paths.
function A.points(o)
	o = o or {}
	local root = A.root
	local rcf = root.CFrame
	local cf, size = A.model:GetBoundingBox()
	local rel = rcf:ToObjectSpace(cf)
	local out = { footprint = {}, nozzles = {}, ground = {}, side = {}, trail = {}, ppsCenter = project(cf.Position) }
	local lift = o.lift or 0
	local groundY = (rcf.Position.Y - lift)
	-- footprint at ground level (car space x / z from the box)
	local hx, hz = size.X / 2, size.Z / 2
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local p = rcf:PointToWorldSpace(Vector3.new(rel.Position.X + sx * hx, 0, rel.Position.Z + sz * hz))
			table.insert(out.footprint, project(Vector3.new(p.X, groundY, p.Z)))
		end
	end
	for _, off in A.nozzles or {} do
		local n = (rcf * off).Position
		table.insert(out.nozzles, project(n))
		table.insert(out.ground, project(Vector3.new(n.X, groundY, n.Z)))
	end
	local S = CarFeel.Fly.Side
	for _, sgn in { 1, -1 } do
		local a = rcf:PointToWorldSpace(Vector3.new(sgn * S.X, S.Y, S.Z))
		local b = rcf:PointToWorldSpace(Vector3.new(sgn * (S.X + (o.sideLen or 4.5)), S.Y, S.Z))
		table.insert(out.side, { a = project(a), b = project(b), sgn = sgn })
	end
	-- trails: from the rear corners (CosmeticFxController: rearZ = box rear - 0.4, halfX = box half - 0.5,
	-- y 0.75 .. 1.1), streaming back along +Z with a gentle S
	local rearZ = rel.Position.Z + size.Z / 2 - 0.4
	local halfX = size.X / 2 - 0.5
	for _, sgn in { -1, 1 } do
		local path = {}
		for i = 0, 12 do
			local u = i / 12
			local z = rearZ + u * (o.trailLen or 22)
			local x = sgn * halfX + math.sin(u * math.pi * 1.2) * (o.trailSway or 1.6)
			local y = 0.92 + u * (o.trailRise or 0.6)
			table.insert(path, project(rcf:PointToWorldSpace(Vector3.new(x, y, z))))
		end
		table.insert(out.trail, { sgn = sgn, path = path })
	end
	return HttpService:JSONEncode(out)
end

function A.cleanup()
	if A.gui then
		A.gui:Destroy()
		A.gui = nil
	end
	if A.model then
		A.model:Destroy()
		A.model = nil
	end
	for _, g in A.hidden or {} do
		if g.Parent then
			g.Enabled = true
		end
	end
	A.hidden = {}
	return "clean"
end

return "ArtRender installed"
