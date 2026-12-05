-- round 2: push the systems stage's three Shared files into cars2 (LOCAL COPY ONLY) with build\tools\push_files.lua.
-- _G.R2_PUSH = { dry = true | false, pre = "src" | "systems" }: pre "src" = cars2 must hold src\ (first push); "systems" = cars2 must
-- hold the systems stage already (a later push of fixed files, from round2's own stage when it has the file).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local HS = game:GetService("HttpService")
local cfg = _G.R2_PUSH or { dry = true, pre = "src" }
local run = loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/push_files.lua?t=" .. os.clock(), true))()
local SYS = "%5BUPDATE%20TREES/future-cars/improve/systems/stage/src/Shared/"
local rows = {}
for _, n in { "Visuals", "KitCar", "BodyKits" } do
	local file = SYS .. n .. ".lua"
	if cfg.files and cfg.files[n] then file = cfg.files[n] end
	local pre = if cfg.pre == "src" then "src/Shared/" .. n .. ".lua" else (cfg.preFiles and cfg.preFiles[n]) or SYS .. n .. ".lua"
	table.insert(rows, { path = "ReplicatedStorage.Shared." .. n, file = file, pre = pre })
end
return run({ name = "round2 systems push", rows = rows, dry = cfg.dry })
