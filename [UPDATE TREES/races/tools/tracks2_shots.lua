-- races-tracks (tracks2, 2026-11-06): edit-mode stills of the city tracks as built by TrackKit (src via
-- tools/sky_harness.lua). Hold locks\screen while anything of this is on screen.
--   local S = loadstring(HS:GetAsync(BASE .. "tools/tracks2_shots.lua", true))()
--   S.build({ "CityRing" })                  -- into workspace.RacePreview_tracks2 (undo waypoints round it)
--   S.view(eye, at, fov)                      -- the edit camera (the first call remembers the user's camera)
--   S.burst(t)                                -- the boost burst overlay (RaceFeatureController's own code) posed t s
--                                                into a boost, in CoreGui (edit mode)
--   S.cleanup()                               -- preview, overlay and camera back
local HS = game:GetService("HttpService")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"
local S = {}

local G = _G :: any
G.tracks2Shots = G.tracks2Shots or {}
local st = G.tracks2Shots

local function harness()
	if not st.H then
		st.H = loadstring(HS:GetAsync(BASE .. "tools/sky_harness.lua", true))()
	end
	return st.H
end

function S.build(ids: { string })
	local H = harness()
	local TrackKit = H.load("ReplicatedStorage/Shared/Race/TrackKit")
	CHS:SetWaypoint("Before tracks2 shots preview")
	local root = workspace:FindFirstChild("RacePreview_tracks2")
	if root then
		root:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "RacePreview_tracks2"
	root.Parent = workspace
	local out = {}
	for _, id in ids do
		local track = H.load("ReplicatedStorage/Shared/Race/Tracks/" .. id)
		TrackKit.clearCache(id)
		local m = TrackKit.build(track, root)
		table.insert(out, id .. " " .. tostring(m:GetAttribute("Parts")))
	end
	CHS:SetWaypoint("tracks2 shots preview built")
	return table.concat(out, ", ")
end

function S.view(eye: Vector3, at: Vector3, fov: number?)
	local cam = workspace.CurrentCamera
	if not st.camSaved then
		st.camSaved = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, kind = cam.CameraType }
	end
	cam.CameraType = Enum.CameraType.Fixed
	cam.CFrame = CFrame.lookAt(eye, at)
	cam.Focus = CFrame.new(at)
	cam.FieldOfView = fov or 70
end

-- the boost burst: the real controller's buildGui / trigger / animate on a fake clock and a fake LocalPlayer whose
-- PlayerGui is CoreGui (edit mode draws CoreGui ScreenGuis over the viewport)
function S.burst(t: number)
	local H = harness()
	local T = 0
	local fakeOs = setmetatable({ clock = function()
		return T
	end }, { __index = os })
	local pg = game:GetService("CoreGui")
	local fakePlayers = setmetatable({ LocalPlayer = { FindFirstChildOfClass = function()
		return pg
	end, GetAttribute = function()
		return nil
	end } }, { __index = function(_, k)
		return (game:GetService("Players") :: any)[k]
	end })
	local realRS = game:GetService("ReplicatedStorage")
	local function proxy(real: Instance, child: (string) -> any?): any
		return setmetatable({}, { __index = function(_, k)
			if k == "WaitForChild" or k == "FindFirstChild" then
				return function(_, name: string)
					return child(name) or real:FindFirstChild(name)
				end
			end
			return (real :: any)[k]
		end })
	end
	local sharedProxy = proxy(realRS:WaitForChild("Shared"), function(name: string)
		return if name == "Race" then H.node("ReplicatedStorage/Shared/Race") else nil
	end)
	local rsProxy = proxy(realRS, function(name: string)
		return if name == "Shared" then sharedProxy else nil
	end)
	local gameProxy = setmetatable({}, { __index = function(_, k)
		if k == "GetService" then
			return function(_, name: string)
				if name == "ReplicatedStorage" then
					return rsProxy
				elseif name == "Players" then
					return fakePlayers
				end
				return game:GetService(name)
			end
		end
		return (game :: any)[k]
	end })
	local C = H.load("StarterPlayer/StarterPlayerScripts/Controllers/RaceFeatureController", { os = fakeOs, game = gameProxy })
	local old = pg:FindFirstChild("RaceBoostFx")
	if old then
		old:Destroy()
	end
	C.debugBoost("Hoop")
	T = t
	C._test.animate()
	local gui = pg:FindFirstChild("RaceBoostFx")
	st.burstGui = gui
	return gui ~= nil
end

function S.cleanup()
	local gui = game:GetService("CoreGui"):FindFirstChild("RaceBoostFx")
	if gui then
		gui:Destroy()
	end
	local root = workspace:FindFirstChild("RacePreview_tracks2")
	if root then
		CHS:SetWaypoint("Before removing the tracks2 shots preview")
		root:Destroy()
		CHS:SetWaypoint("tracks2 shots preview removed")
	end
	local c = st.camSaved
	if c then
		local cam = workspace.CurrentCamera
		cam.CameraType = c.kind
		cam.CFrame = c.cf
		cam.Focus = c.focus
		cam.FieldOfView = c.fov
		st.camSaved = nil
	end
	return "clean"
end

return S
