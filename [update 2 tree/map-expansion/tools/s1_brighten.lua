-- s1_brighten.lua (coordinator, 2026-11-24): the nine shops read as dark warehouses in the first edit still (walls
-- (44, 74, 62), floor (62, 66, 68), three or four down lamps at Brightness 1.0 .. 1.2 under a 16.5 ceiling). A shop is
-- bright: this lightens the shell's inside surfaces and turns the lamps up. NO LIGHT IS ADDED (Downtown is over the
-- phone caps as it stands) and no part.
--   _G.SB_MODE = "apply" | "undo" | "check"      (every store under Map.Stores that is a Stores 2 build)
-- RUN "apply" AGAIN AFTER ANY build_stores.lua "apply" (the builder lays the dark colours).
local CHS = game:GetService("ChangeHistoryService")
local MODE = _G.SB_MODE
_G.SB_MODE = nil
local WALLS = { WallA = true, WallB = true, WallBack = true, FrontA = true, FrontB = true, FrontHead = true, FrontTop = true }
local WALL_TO, WALL_K = Color3.fromRGB(238, 234, 224), 0.78
local FLOOR_TO, FLOOR_K = Color3.fromRGB(196, 196, 190), 0.85
local ROOF = Color3.fromRGB(240, 240, 236)
local LAMP_X, LAMP_MAX = 2.6, 3.2

local function was(inst: Instance, key: string, value: any)
	if inst:GetAttribute(key) == nil then
		inst:SetAttribute(key, value)
	end
end

local out = {}
local stores = workspace.Map.Stores
if MODE == "apply" or MODE == "undo" then
	CHS:SetWaypoint("Shops brightened: " .. MODE .. " (before)")
end
for _, st in stores:GetChildren() do
	local store = st:FindFirstChild("Store")
	if not store or not store:FindFirstChild("Props", true) then
		continue -- (a laser store, or no build)
	end
	local parts, lamps = 0, 0
	for _, d in store:GetDescendants() do
		if d:IsA("BasePart") and not d:FindFirstAncestor("Props") then
			local n = d.Name
			local to: Color3? = nil
			if WALLS[n] then
				to = (d:GetAttribute("S1ColorWas") or d.Color):Lerp(WALL_TO, WALL_K)
			elseif n == "Floor" then
				to = (d:GetAttribute("S1ColorWas") or d.Color):Lerp(FLOOR_TO, FLOOR_K)
			elseif n == "Roof" then
				to = ROOF
			end
			if to then
				parts += 1
				if MODE == "apply" then
					was(d, "S1ColorWas", d.Color)
					d.Color = to
				elseif MODE == "undo" and d:GetAttribute("S1ColorWas") ~= nil then
					d.Color = d:GetAttribute("S1ColorWas")
					d:SetAttribute("S1ColorWas", nil)
				end
			end
		elseif d:IsA("SpotLight") or d:IsA("PointLight") then
			lamps += 1
			if MODE == "apply" then
				was(d, "S1BrightWas", d.Brightness)
				d.Brightness = math.min(LAMP_MAX, d:GetAttribute("S1BrightWas") * LAMP_X)
			elseif MODE == "undo" and d:GetAttribute("S1BrightWas") ~= nil then
				d.Brightness = d:GetAttribute("S1BrightWas")
				d:SetAttribute("S1BrightWas", nil)
			end
		end
	end
	table.insert(out, string.format("%s: %d shell parts, %d lamps", st.Name, parts, lamps))
end
if MODE == "apply" or MODE == "undo" then
	CHS:SetWaypoint("Shops brightened: " .. MODE .. " (coordinator)")
end
return tostring(MODE) .. "\n" .. table.concat(out, "\n")
