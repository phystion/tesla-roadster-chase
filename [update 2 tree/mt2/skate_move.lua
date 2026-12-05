-- mt2/skate_move.lua: take the skate park OUT of its old place between the suburbs' road and the Marina road (it stood
-- next to the soccer field; user, 2026-11-14: "the skatepark shouldnt be next to the soccer field", "move the skate
-- park, not the soccer field"). The old park's parts go, the ground it was dug out of comes back, and the trees that
-- stood there return to where they were. skate3.lua then builds the park in the west slot. Modes: "dry" / "apply".
local C, mode = ...
local L = C.lib()
local map = C.map
local T = workspace.Terrain
local V3 = Vector3.new
local X0, X1, Z0, Z1 = -106, 846, 1190, 1920 -- the old basin
local mp = L.folder(map, "MidPark")
local park = mp:FindFirstChild("SkatePark")
local removed = C.removed("Mid")
local function resolve(path: string): Instance?
	local inst: Instance? = nil
	for name in string.gmatch(path, "[^%.]+") do
		if inst == nil then
			inst = if name == "Workspace" then workspace else game:FindFirstChild(name)
		else
			inst = inst:FindFirstChild(name)
		end
		if not inst then return nil end
	end
	return inst
end
local back, lost = {}, 0
for _, t in removed:GetChildren() do
	if t:IsA("Model") then
		local p = t:GetPivot().Position
		if p.X > X0 - 36 and p.X < X1 + 36 and p.Z > Z0 - 36 and p.Z < Z1 + 36 then
			local path = t:GetAttribute("MT2Parent")
			local home = if typeof(path) == "string" then resolve(path) else nil
			if home then table.insert(back, { t, home }) else lost += 1 end
		end
	end
end
if mode ~= "apply" then
	return ("dry: old park %s (%d parts); %d trees would return, %d have no home any more"):format(
		tostring(park ~= nil), if park then C.count(park) else 0, #back, lost)
end
C.waypoint("Before skate park moved out of the middle slot")
local n = 0
if park then
	n = C.count(park)
	park:Destroy()
end
-- the ground back: grass from y -20 up to y -2.2 = the top cell 0.45 full, which is how the map's own ground reads
-- (level -0.19; a box up to -0.19 itself came out 2 studs too high), 6 past the old cut
for x = X0 - 6, X1 + 6 - 0.01, 64 do
	for z = Z0 - 6, Z1 + 6 - 0.01, 64 do
		local x1, z1 = math.min(x + 64, X1 + 6), math.min(z + 64, Z1 + 6)
		T:FillBlock(CFrame.new((x + x1) / 2, -11.1, (z + z1) / 2), V3(x1 - x, 17.8, z1 - z), Enum.Material.Grass)
	end
end
for _, b in back do
	b[1].Parent = b[2]
end
C.waypoint("Skate park moved out of the middle slot")
-- proof: the ground's level over the old place
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include
rp.FilterDescendantsInstances = { T }
local rays, off = 0, 0
for x = X0 - 6, X1 + 6, 12 do
	for z = Z0 - 6, Z1 + 6, 12 do
		rays += 1
		local hit = workspace:Raycast(V3(x, 60, z), V3(0, -200, 0), rp)
		if not hit or math.abs(hit.Position.Y + 0.19) > 0.6 then off += 1 end
	end
end
return ("old skate park gone (%d parts); ground back: %d of %d rays off level; %d trees back, %d with no home"):format(n, off, rays, #back, lost)
