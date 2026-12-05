-- build/tools/interior_play_ab.lua (interior agent, 2026-10-25): play-test A/B of the mesh cabin vs the
-- parts cabin, in a play client (paste the whole file into eval_client_runtime: client loadstring /
-- HttpService are off). Builds N Roadsters with the game's own Visuals (require cache) above the
-- player's character, puts a Scriptable camera at one car's driver eye ("fp") or behind the rows
-- ("tp") and, every frame, animates every test car (yoke turning, like other players' cars) and
-- samples Stats. The variant is chosen with ReplicatedStorage.RoadsterEscape ForcePartsCabin
-- (set on the client only; Visuals reads it at build time). A play client has no
-- ReplicatedStorage.RoadsterEscape, so "start" makes a client-only Folder of that name (attribute
-- CabinPlayABTemp) and "cleanup" removes it again. Protocol used on 2026-10-25: start, wait 1.5 s,
-- reset the sums (S.sum / S.dts / S.n), wait 6 s, collect; alternate the variants, two runs per cell.
-- Set _G.__CabinPlayAB_args before pasting:
--   { op = "start", variant = "mesh" | "parts", view = "fp" | "tp", cars = 8 }  builds + starts sampling
--   { op = "collect" }  stops sampling, returns the averages (frame, render CPU / GPU, triangles, draws,
--                       the Lua time of the per-frame animate, dt p50 / p95)
--   { op = "cleanup" }  removes the cars, clears ForcePartsCabin, gives the camera back
-- The sampling RenderStepped writes the camera last every frame, so it wins over the game's cameras
-- (on 2026-10-25 the player sat in their own car the whole time). For still shots bind a RenderStep at
-- Enum.RenderPriority.Last.Value + 5 instead (the samples stop with "collect").
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local Stats = game:GetService("Stats")
local args = _G.__CabinPlayAB_args or {}
local S = _G.__CabinPlayAB or {}
_G.__CabinPlayAB = S
local Visuals = require(RS.Shared.Visuals)
local folder = RS:FindFirstChild("RoadsterEscape")
local cam = workspace.CurrentCamera

local function stop()
	if S.conn then S.conn:Disconnect() S.conn = nil end
end
local function clearCars()
	for _, car in S.cars or {} do car:Destroy() end
	S.cars = nil
end

if args.op == "cleanup" then
	stop()
	clearCars()
	if S.lab then S.lab:Destroy() S.lab = nil end
	if folder and folder:GetAttribute("CabinPlayABTemp") then
		folder:Destroy()
	elseif folder then
		folder:SetAttribute("ForcePartsCabin", nil)
	end
	cam.CameraType = Enum.CameraType.Custom
	return "clean"
end

if args.op == "collect" then
	stop()
	local sum, n = S.sum, math.max(1, S.n or 0)
	if not sum then return "nothing sampled" end
	local dts = S.dts
	table.sort(dts)
	local out = { variant = S.variant, mode = S.mode, view = S.view, cars = #(S.cars or {}), frames = S.n, buildMsPerCar = S.buildMs }
	for key, v in sum do out[key] = math.floor(v / n * 1000) / 1000 end
	out.dtP50 = dts[math.max(1, math.ceil(#dts * 0.5))]
	out.dtP95 = dts[math.max(1, math.ceil(#dts * 0.95))]
	return out
end

-- op = "start"
stop()
clearCars()
local char = Players.LocalPlayer.Character
local hrp = char and char:FindFirstChild("HumanoidRootPart")
S.base = S.base or (hrp and CFrame.new(hrp.Position + Vector3.new(0, 60, 0)) or CFrame.new(0, 300, 0))
local base = S.base
local function slot(i)
	local col, row = (i - 1) % 4, (i - 1) // 4
	return base * CFrame.new((col - 1.5) * 9, 0, -row * 20)
end
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "RoadsterEscape"
	folder:SetAttribute("CabinPlayABTemp", true)
	folder.Parent = RS
end
folder:SetAttribute("ForcePartsCabin", if args.variant == "parts" then true else nil)
if not S.lab then
	S.lab = Instance.new("Folder")
	S.lab.Name = "_CabinPlayAB"
	S.lab.Parent = workspace
end
S.cars = {}
local n = args.cars or 8
local t0 = os.clock()
for i = 1, n do
	local car = Visuals.createRoadster(nil, { Paint = "Silver", Interior = "Ivory" }, nil)
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then d:Destroy() end
	end
	car.Name = "AB" .. i
	Visuals.place(car, slot(i))
	car.Parent = S.lab
	S.cars[i] = car
end
S.buildMs = math.floor((os.clock() - t0) * 1000 / n * 100) / 100
S.mode = S.cars[1]:GetAttribute("CabinMode")
S.variant, S.view = args.variant, args.view or "tp"

cam.CameraType = Enum.CameraType.Scriptable
local eyeCF = if S.view == "fp"
	then slot(2) * CFrame.new(-1.3, 3.45, 1.05) * CFrame.Angles(math.rad(-5), 0, 0)
	else CFrame.lookAt((base * CFrame.new(0, 6.6, 16)).Position, (base * CFrame.new(0, 2, -12)).Position)
cam.CFrame = eyeCF
cam.FieldOfView = if S.view == "fp" then 68 else 70

S.sum = { frame = 0, cpu = 0, gpu = 0, tris = 0, draws = 0, lua = 0, dt = 0 }
S.dts, S.n = {}, 0
local k, warm = 0, 30
S.conn = Run.RenderStepped:Connect(function(dt)
	k += 1
	cam.CFrame = eyeCF
	local c0 = os.clock()
	local steer = math.sin(k * 0.15)
	for _, car in S.cars do
		Visuals.animate(car, dt, { speed = 30, steer = steer })
	end
	local lua = (os.clock() - c0) * 1000
	if k > warm then
		local s = S.sum
		s.frame += Stats.FrameTime * 1000
		s.cpu += Stats.RenderCPUFrameTime * 1000
		s.gpu += Stats.RenderGPUFrameTime * 1000
		s.tris += Stats.SceneTriangleCount
		s.draws += Stats.SceneDrawcallCount
		s.lua += lua
		s.dt += dt * 1000
		S.n += 1
		S.dts[S.n] = dt * 1000
	end
end)
return { started = S.variant, view = S.view, mode = S.mode, buildMsPerCar = S.buildMs }
