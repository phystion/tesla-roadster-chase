-- v5_f_compile: compiles job F's staged files (Lune 0.10.5's luau.compile). Exit 1 on a failure.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local ST = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/fixes/stage_v5/src/"
local files = {
	ST .. "Shared/SkydiveIntro.lua", ST .. "Shared/SkydiveIntroClips.lua", ST .. "Client/Controllers/SkydiveIntroController.lua",
}
local ok, bad = 0, 0
for _, f in files do
	local src = fs.readFile(f)
	local good, err = pcall(luau.compile, src)
	if good then
		ok += 1
		print("ok", #src, f)
	else
		bad += 1
		print("FAIL", f, err)
	end
end
print(("v5_f_compile: %d ok, %d failed"):format(ok, bad))
process.exit(if bad > 0 then 1 else 0)
