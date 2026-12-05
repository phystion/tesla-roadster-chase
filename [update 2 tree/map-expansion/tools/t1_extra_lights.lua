-- map-expansion/tools/t1_extra_lights.lua (the coordinator, 2026-11-23): THE LOOP's tubes were black as delivered (their
-- two bands are self-lit SurfaceGuis: they glow and light nothing; the hall's four lights reached 30 of its 90 radius).
-- Run in Studio (edit mode, under build\PORT_LOCK.txt) AFTER every 79_tunnels.lua "apply" (its folder is made fresh: these
-- go with it):
--   return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/tools/t1_extra_lights.lua", true))()
-- Lays Map.MXLand.Tunnels.ExtraLights: a ceiling lamp (a 6 x 0.4 x 2.4 plate with a PointLight, Brightness 1.7, Range 46,
-- no shadows) every 46 studs along both tubes of the VAULT LINE (z -5720: x 160 .. 298 and 520 .. 934), 0.25 under the
-- roof it finds over the deck; and sets THE VAULT's own lights to Range 60, Brightness 3.2, Angle 150 (the old numbers in
-- WasRange / WasBrightness). 14 lamps: the tunnel has 18 lights in all. Its builder's "check" then reads 14 parts more
-- than its specs ("the shell has 388 parts, the specs 374"): that line is this.
local CH = game:GetService("ChangeHistoryService")
local map = workspace.Map
local T = map.MXLand.Tunnels
local roads = map.Roads:FindFirstChild("MXTunnels")
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include
rp.FilterDescendantsInstances = { roads }
local rpT = RaycastParams.new()
rpT.FilterType = Enum.RaycastFilterType.Include
rpT.FilterDescendantsInstances = { T }
CH:SetWaypoint("Before tunnel lights (coordinator)")
local old = T:FindFirstChild("ExtraLights")
if old then
	old:Destroy()
end
local f = Instance.new("Folder")
f.Name = "ExtraLights"
f:SetAttribute("By", "coordinator 2026-11-23: the tubes were black but for their bands")
local n = 0
local function lamp(x: number, z: number)
	local r = workspace:Raycast(Vector3.new(x, 2, z), Vector3.new(0, -70, 0), rp)
	if not r then
		return
	end
	local up = workspace:Raycast(r.Position + Vector3.new(0, 1, 0), Vector3.new(0, 40, 0), rpT)
	local roofY = if up then up.Position.Y else r.Position.Y + 18
	local p = Instance.new("Part")
	p.Name = "TubeLight"
	p.Size = Vector3.new(6, 0.4, 2.4)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = Color3.fromRGB(255, 240, 210)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = CFrame.new(x, roofY - 0.25, z)
	local l = Instance.new("PointLight")
	l.Brightness = 1.7
	l.Range = 46
	l.Color = Color3.fromRGB(255, 232, 196)
	l.Shadows = false
	l.Parent = p
	p.Parent = f
	n += 1
end
for x = 160, 300, 46 do
	lamp(x, -5720)
end
for x = 520, 940, 46 do
	lamp(x, -5720)
end
f.Parent = T
local hall = 0
for _, d in T.Vault:GetDescendants() do
	if d:IsA("SurfaceLight") or d:IsA("PointLight") or d:IsA("SpotLight") then
		if d:GetAttribute("WasRange") == nil then
			d:SetAttribute("WasRange", d.Range)
			d:SetAttribute("WasBrightness", d.Brightness)
		end
		d.Range = 60
		d.Brightness = 3.2
		if d:IsA("SurfaceLight") then
			d.Angle = 150
		end
		hall += 1
	end
end
CH:SetWaypoint("Tunnel lights (coordinator)")
return ("%d tube lamps laid, %d hall lights widened"):format(n, hall)
