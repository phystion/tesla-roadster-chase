-- tools/t3_stairs_solid.lua (2026-11-28): the buildings' entrance stairs are solid.
-- The user: "many places in map that are ... expected to have collisions"; shown the survey, they picked
-- "Knockables + stairs". Every `Bldg_A_Addon_15_Stairs_A` MeshPart under workspace.Map (the kit's entrance stairs,
-- about 13 x 9 x 16, Downtown, Uptown and the new cities) had CanCollide off: cars and bodies went through them.
--   _G.T3S_MODE = "dry" | "apply" | "undo" | "check"       (execute_luau: loadstring(source)())
--   apply  CanCollide on (attribute StairsSolidWas = false), CanTouch off; the mesh's own collision shape is used
--          (CollisionFidelity Default: a script cannot set another)
--   undo   CanCollide off again where StairsSolidWas says so
-- THE BUILDING BUILDERS LAY THEM NON-SOLID: run "apply" again after any 57_fill / 78_citykit / 76_scale_fix /
-- 72_district_* "apply" (it only touches stairs that are not solid yet).
local CHS = game:GetService("ChangeHistoryService")
local map = workspace:FindFirstChild("Map")
assert(map, "no workspace.Map")
local MODE = _G.T3S_MODE or "dry"
local NAME = "Bldg_A_Addon_15_Stairs_A"

local list = {}
for _, d in map:GetDescendants() do
	if d.Name == NAME and d:IsA("BasePart") then
		table.insert(list, d)
	end
end
local solid, marked, fid = 0, 0, {}
for _, p in list do
	if p.CanCollide then
		solid += 1
	end
	if p:GetAttribute("StairsSolidWas") ~= nil then
		marked += 1
	end
	local k = if p:IsA("MeshPart") then p.CollisionFidelity.Name else p.ClassName
	fid[k] = (fid[k] or 0) + 1
end
local f = {}
for k, v in fid do
	table.insert(f, k .. " " .. v)
end
local head = string.format("%s: %d entrance stairs, %d solid, %d marked by this tool (%s)", MODE, #list, solid, marked, table.concat(f, ", "))
if MODE == "dry" or MODE == "check" then
	return head
end
if MODE == "apply" then
	CHS:SetWaypoint("Before entrance stairs solid (t3)")
	local n = 0
	for _, p in list do
		if not p.CanCollide then
			p:SetAttribute("StairsSolidWas", false)
			p.CanCollide = true
			p.CanTouch = false
			n += 1
		end
	end
	CHS:SetWaypoint("Entrance stairs solid (t3)")
	return head .. string.format(" | made solid %d", n)
elseif MODE == "undo" then
	CHS:SetWaypoint("Before entrance stairs undo (t3)")
	local n = 0
	for _, p in list do
		if p:GetAttribute("StairsSolidWas") == false then
			p.CanCollide = false
			p:SetAttribute("StairsSolidWas", nil)
			n += 1
		end
	end
	CHS:SetWaypoint("Entrance stairs undo (t3)")
	return head .. string.format(" | back to non-solid %d", n)
end
return "unknown mode " .. tostring(MODE)
