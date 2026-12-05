-- Admin Abuse push: copies admin-abuse/src into this Studio (edit), compile-checks each script, and reports. Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/push.lua", true))()({...})
-- The list below is every new script; a file's path under src is its DataModel path. Hooks in existing scripts are in hooks.lua.
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/src/"

local FILES = {
	"ReplicatedStorage/Shared/AdminAbuse/Config",
	"ReplicatedStorage/Shared/AdminAbuse/State",
	"ReplicatedStorage/Shared/AdminAbuse/CineRig",
	"ReplicatedStorage/Shared/AdminAbuse/CineClips",
	"ReplicatedStorage/Shared/AdminAbuse/CineStage",
	"ReplicatedStorage/Shared/AdminAbuse/CineShots",
	"ReplicatedStorage/Shared/AdminAbuse/CineCast",
	"ReplicatedStorage/Shared/AdminAbuse/CineFx",
	"ReplicatedStorage/Shared/AdminAbuse/CineAudio",
	"ReplicatedStorage/Shared/AdminAbuse/CineDirector",
	"ReplicatedStorage/Shared/AdminAbuse/RunRules",
	"ReplicatedStorage/Shared/AdminAbuse/RunMusic",
	"ReplicatedStorage/Shared/IntroCast",
	"ServerScriptService/Lib/AdminAbuseSync",
	"ServerScriptService/Lib/AdminFreeze",
	"ServerScriptService/Lib/AdminFilmSet",
	"ServerScriptService/Lib/AdminRun",
	"ServerScriptService/Services/AdminAbuseService",
	"StarterPlayer/StarterPlayerScripts/Controllers/AdminAbuseController",
	"StarterPlayer/StarterPlayerScripts/UI/AdminBanner",
	"StarterPlayer/StarterPlayerScripts/UI/AdminAbusePanel",
	"StarterPlayer/StarterPlayerScripts/UI/AdminRunBar",
	"StarterPlayer/StarterPlayerScripts/UI/AdminRunResults",
}

local function ensure(parts, upto)
	local cur = game:GetService(parts[1])
	for i = 2, upto do
		local n = cur:FindFirstChild(parts[i])
		if not n then
			n = Instance.new("Folder")
			n.Name = parts[i]
			n.Parent = cur
		end
		cur = n
	end
	return cur
end

return function(only)
	CHS:SetWaypoint("Before Admin Abuse push")
	local out = {}
	local want = nil
	if only then
		want = {}
		for _, n in only do
			want[n] = true
		end
	end
	for _, path in FILES do
		local parts = string.split(path, "/")
		local name = parts[#parts]
		if not want or want[name] then
			local src = string.gsub(HS:GetAsync(BASE .. path .. ".luau", true), "\r", "")
			local parent = ensure(parts, #parts - 1)
			local s = parent:FindFirstChild(name)
			if not s then
				s = Instance.new("ModuleScript")
				s.Name = name
				s.Parent = parent
			end
			SES:UpdateSourceAsync(s, function()
				return src
			end)
			-- compile check: a syntax error in the file shows here, nothing is run
			local fn, err = loadstring(src)
			table.insert(out, path .. " " .. #src .. (if fn then " ok" else " ERROR " .. tostring(err)))
		end
	end
	CHS:SetWaypoint("Admin Abuse push")
	return table.concat(out, "\n")
end
