-- tools/s2_light_preview.lua (STORES 3 2026-11-24, contract S2): THE GUARD'S LIT PATCH, STOOD IN A SHOP IN EDIT MODE,
-- so a still can be sent to the user ("the light looks very strange should be one solid light part").
-- It builds the patch with the game's own code: Shared/StoreGuard.newPatch (the same function the client's
-- Controllers/StoreGuardController calls), on the real Shared/StoreGuard and Shared/StoreShops, each required from a
-- CLONE (a require in edit mode caches: the live modules are never required here; the clones are destroyed after).
-- Everything it makes is under workspace.S2Preview (a "Feet" disc where the guard would stand, and the patch).
--   _G.S2P = { store = "downtown1", mode = "show" }          the guard where his round has him at t = 0
--   _G.S2P = { store = "downtown1", mode = "show", t = 12.5 } ... at that moment of his round (s)
--   _G.S2P = { store = "downtown1", mode = "show", u = 0, d = 20, heading = 90 }   at (u, d), the torch along heading
--            (the shop's frame: u across, d into the shop; degrees: 0 = +u, 90 = +d)
--   add wedge = true to see the FALLBACK instead of the mesh (ROUND 2: the same polygon as a fan of 48 WedgeParts)
--   _G.S2P = { mode = "clear" }                              removes workspace.S2Preview (and lets the mesh go)
-- STORES 4 2026-11-24 (contract S3: "make the flashlight like indication come out of his flashlight not the ground"):
-- the shape's apex is the torch's lens, here (no body) where a standing guard's torch is: StoreGuard.torchRest (his
-- right hand's rest place by the client's own numbers, StoreGuard.Rules.TorchRest); a small dark "Lens" ball marks it.
-- The arguments are as before. Push fixes/stage_stores4 first: before that the place's StoreGuard has no torchRest and
-- the shape lies flat on the floor (this tool says which it drew).
--   return loadstring(game:GetService("HttpService"):GetAsync(
--     "http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/tools/s2_light_preview.lua", true), "=s2_light_preview")()
-- Push the staged Shared/StoreGuard and Shared/StoreShops first (fixes/stage_stores3/push_rows.lua): before that the
-- place's StoreGuard has no newPatch and this tool says so. No emoji anywhere.
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local args = _G.S2P or {}
local mode = args.mode or "show"

local function clear()
	local live = _G.S2P_live
	if live and live.destroy then
		pcall(function()
			live:destroy()
		end)
	end
	_G.S2P_live = nil
	local f = workspace:FindFirstChild("S2Preview")
	if f then
		f:Destroy()
	end
	local m = SS:FindFirstChild("S2PreviewModules")
	if m then
		m:Destroy()
	end
end

if mode == "clear" then
	clear()
	return "S2 preview: cleared"
end
if mode ~= "show" then
	return "S2 preview: mode must be \"show\" or \"clear\""
end
clear()

-- the two modules, required from clones
local Shared = RS:FindFirstChild("Shared")
local srcG = Shared and Shared:FindFirstChild("StoreGuard")
local srcS = Shared and Shared:FindFirstChild("StoreShops")
if not srcG or not srcS then
	return "S2 preview: ReplicatedStorage.Shared.StoreGuard / StoreShops not found"
end
local holder = Instance.new("Folder")
holder.Name = "S2PreviewModules"
holder.Parent = SS
local cG, cS = srcG:Clone(), srcS:Clone()
cG.Parent, cS.Parent = holder, holder
local okG, G = pcall(require, cG)
local okS, Shops = pcall(require, cS)
holder:Destroy()
if not okG or not okS then
	return "S2 preview: a module did not load: " .. tostring(if okG then Shops else G)
end
if type(G.newPatch) ~= "function" then
	return "S2 preview: this place's StoreGuard has no newPatch yet (push fixes/stage_stores3 first)"
end

local id = args.store or "downtown1"
local shop = Shops.ById[id]
if not shop then
	return "S2 preview: no shop " .. tostring(id)
end
local stores = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Stores")
local frame = stores and stores:FindFirstChild(id)
frame = frame and frame:FindFirstChild("Store")
frame = frame and frame:FindFirstChild("Heist")
frame = frame and frame:FindFirstChild("Origin")
if not frame or not frame:IsA("BasePart") then
	return "S2 preview: no frame part at workspace.Map.Stores." .. id .. ".Store.Heist.Origin"
end
local o = frame.CFrame

-- where he stands and which way the torch points
local u, d, heading = args.u, args.d, args.heading
if u == nil or d == nil or heading == nil then
	local pu, pd, ph = G.pose(shop, args.t or 0)
	u, d, heading = u or pu, d or pd, heading or ph
end

local folder = Instance.new("Folder")
folder.Name = "S2Preview"
folder.Parent = workspace
-- his feet (BankHeist.toWorld(origin, u, y, d) = origin * Vector3.new(u, y, -d))
local feet = Instance.new("Part")
feet.Name = "Feet"
feet.Shape = Enum.PartType.Cylinder
feet.Size = Vector3.new(0.1, 1.2, 1.2)
feet.CFrame = o * CFrame.new(u, 0.1, -d) * CFrame.Angles(0, 0, math.pi / 2)
feet.Anchored, feet.CanCollide, feet.CanTouch, feet.CanQuery, feet.CastShadow = true, false, false, false, false
feet.Material = Enum.Material.SmoothPlastic
feet.Color = Color3.fromRGB(30, 32, 40)
feet.Parent = folder

local LIGHT = Color3.fromRGB(255, 240, 200) -- (Controllers/StoreGuardController's LIGHT)
local patch = G.newPatch(folder, LIGHT, { sync = true, wedge = args.wedge == true })
patch:show(true)
-- STORES 4 2026-11-24: the apex at the torch's lens of a standing guard (none before the STORES 4 push: flat)
local lens = if type(G.torchRest) == "function" then G.torchRest(o, u, d, heading) else nil
if lens then
	local ball = Instance.new("Part")
	ball.Name = "Lens"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(0.4, 0.4, 0.4)
	ball.CFrame = CFrame.new(lens)
	ball.Anchored, ball.CanCollide, ball.CanTouch, ball.CanQuery, ball.CastShadow = true, false, false, false, false
	ball.Material = Enum.Material.SmoothPlastic
	ball.Color = Color3.fromRGB(30, 32, 40)
	ball.Parent = folder
end
patch:set(o, shop, u, d, heading, lens)
_G.S2P_live = patch

local rays = G.fan(shop, u, d, heading, G.Rules.FanRays) -- (the coordinator, 2026-11-24: was named `lens` too, hiding the torch's point above: the report's format then failed)
local lo, hi = math.huge, 0
for _, l in rays do
	lo, hi = math.min(lo, l), math.max(hi, l)
end
local at = o * Vector3.new(u, 0, -d)
return string.format(
	"S2 preview: %s, the guard at (u %.1f, d %.1f) facing %.0f: the patch is %s%s; %d rim points, rays %.1f .. %.1f studs; world (%.1f, %.1f, %.1f); %s. Clear with _G.S2P = { mode = \"clear\" }",
	id, u, d, heading, patch.kind, if patch.why then " (" .. tostring(patch.why) .. ")" else "", patch.rim, lo, hi, at.X, at.Y, at.Z,
	if lens then string.format("apex at the torch's lens (%.1f, %.1f, %.1f), %.1f over the floor (STORES 4)", lens.X, lens.Y, lens.Z, G.Rules.TorchRest.up) else "apex at his feet (flat: no torchRest in this place's StoreGuard)"
)
