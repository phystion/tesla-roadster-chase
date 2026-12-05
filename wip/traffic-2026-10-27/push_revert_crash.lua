local WANT = { "ReplicatedStorage.Shared.CarPhysics", "ReplicatedStorage.Shared.ChaseConfig", "ReplicatedStorage.Shared.Cinematic", "ReplicatedStorage.Shared.DriveConfig", "ReplicatedStorage.Shared.RoadNetwork", "ReplicatedStorage.Shared.AChassis.Arcade", "ServerScriptService.Services.PoliceService", "ServerScriptService.Services.VehicleService", "StarterPlayer.StarterPlayerScripts.Controllers.DriveController", "StarterPlayer.StarterPlayerScripts.Controllers.TrafficController" }
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/"
-- Own undo step (2026-10-24): without waypoints a push joins the user's current change set, and
-- their next Ctrl+Z in Studio silently deletes new scripts / reverts attributes with it.
CHS:SetWaypoint("Before push")
local manifest = HS:JSONDecode(HS:GetAsync(BASE .. "build/manifest.json", true))
local function adler32(s)
	local a, b = 1, 0
	for i = 1, #s do
		a = (a + string.byte(s, i)) % 65521
		b = (b + a) % 65521
	end
	return b * 65536 + a
end
local function ensurePath(parts, upto)
	local cur = game:GetService(parts[1])
	for i = 2, upto do
		local nxt = cur:FindFirstChild(parts[i])
		if not nxt then
			nxt = Instance.new("Folder")
			nxt.Name = parts[i]
			nxt.Parent = cur
		end
		cur = nxt
	end
	return cur
end
local out = {}
local byPath = {}
for _, e in manifest do
	byPath[e.path] = e
end
for _, p in WANT do
	local e = byPath[p]
	if not e then
		table.insert(out, "UNKNOWN " .. p)
		continue
	end
	local src = string.gsub(HS:GetAsync(BASE .. e.file, true), "\r", "")
	if #src ~= e.len or adler32(src) ~= e.hash then
		table.insert(out, "SKIP (bad transfer) " .. e.path)
		continue
	end
	local parts = string.split(e.path, ".")
	local parent = ensurePath(parts, #parts - 1)
	local name = parts[#parts]
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= e.class then
		table.insert(out, "SKIP (class clash) " .. e.path)
		continue
	end
	if not s then
		s = Instance.new(e.class)
		s.Name = name
		s.Parent = parent
	end
	SES:UpdateSourceAsync(s, function()
		return src
	end)
	table.insert(out, "wrote " .. e.path .. " (" .. #src .. ")")
end
CHS:SetWaypoint("Claude push")
return table.concat(out, "\n")
