-- v5_d_compile: compiles job D's staged files (Lune's luau.compile). Run from the stage's checks folder.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local ST = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/fixes/stage_v5/src/"
local files = {
	ST .. "Shared/Gliders.lua", ST .. "Shared/SkySfx.lua", ST .. "Client/Controllers/BouncerController.lua",
	ST .. "Client/Controllers/SkydiveController.lua", ST .. "Client/Controllers/SkydiveSkyController.lua",
	ST .. "Client/UI/SkydiveHud.lua", ST .. "Client/Controllers/RaceFeatureController.lua", ST .. "Shared/SkydiveView.lua",
}
local ok, bad = 0, 0
for _, f in files do
	if fs.isFile(f) then
		local src = fs.readFile(f)
		local good, err = pcall(luau.compile, src)
		if good then ok += 1; print("ok", #src, f) else bad += 1; print("FAIL", f, err) end
	else
		print("missing", f)
	end
end
print(("compile: %d ok, %d failed"):format(ok, bad))
