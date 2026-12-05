-- pick_preview.lua (COPS RP, local copy only): the cop / thief pick screen in this Studio's EDIT view, to look at it: the real scene
-- (Shared/RoleScene and CopsConfig from disk, what they require from Studio; built once, the camera on it; for the night look with the
-- lamps on run tools\look_preview.lua's "look" / "lamps" first, and its "restore" after this one's "clear") and the real UI/RolePick from disk (`src\`) under CoreGui, with a fake
-- LocalPlayer and a stub Net (nothing is sent, nothing goes in the place's scripts). The scene's folder is in the workspace while it shows:
-- "clear" takes it out again and puts the camera and Lighting.ClockTime back. Needs no test running. PrintWindow sees CoreGui
-- (capture_screenshot doesn't).
--   local HS = game:GetService("HttpService")
--   local P = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/cops-rp/tools/pick_preview.lua?x=" .. os.clock(), true))()
--   P("scene")  P("gui", { cash = 12000, owned = false })  P("hover", "Cop")  P("numbers")  P("clear")
local HS = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local Rep = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/cops-rp/src/"

local G = _G.__pickPreview or {}
_G.__pickPreview = G

local function source(path)
	return (string.gsub(HS:GetAsync(BASE .. path .. ".lua?x=" .. os.clock(), true), "\r", ""))
end

-- Shared modules from disk (`src\`), so the scene previews what's about to be pushed: CopsConfig and RoleScene from disk, every other
-- module they require from Studio.
local DISK = { CopsConfig = true, RoleScene = true }
local diskCache: { [string]: any } = {}
local function diskShared(name: string): any
	if diskCache[name] then
		return diskCache[name]
	end
	local proxy = {
		WaitForChild = function(_, n)
			return if DISK[n] then { __disk = n } else Rep.Shared:WaitForChild(n)
		end,
		FindFirstChild = function(_, n)
			return if DISK[n] then { __disk = n } else Rep.Shared:FindFirstChild(n)
		end,
	}
	local chunk = assert(loadstring(source("ReplicatedStorage/Shared/" .. name), name))
	setfenv(chunk, setmetatable({
		script = { Parent = proxy, Name = name },
		require = function(m)
			if type(m) == "table" and m.__disk then
				return diskShared(m.__disk)
			end
			return require(m)
		end,
	}, { __index = getfenv(0) }))
	local mod = chunk()
	diskCache[name] = mod
	return mod
end

local function noop() end
local function signal()
	return { Connect = function() return { Disconnect = noop } end, Wait = noop }
end

local function clearGui()
	for _, name in { "RolePick", "RolePickShade", "RolePickCentre" } do
		local g = CoreGui:FindFirstChild(name)
		if g then
			g:Destroy()
		end
	end
end

local function loadRolePick(opts)
	local attrs = { MenuReady = true }
	local profile = { cash = opts.cash or 12000, cop = { owned = opts.owned == true } }
	local fakePlayer = {
		UserId = 79943553, Name = "Cedar_RB", DisplayName = "Cedar_RB",
		GetAttribute = function(_, k) return attrs[k] end,
		SetAttribute = function(_, k, v) attrs[k] = v end,
		GetAttributeChangedSignal = function() return signal() end,
		WaitForChild = function() return CoreGui end,
		FindFirstChildOfClass = function() return CoreGui end,
		Character = nil,
	}
	local fakeCAS = { BindActionAtPriority = noop, UnbindAction = noop }
	local ui = game:GetService("StarterPlayer").StarterPlayerScripts.UI
	-- UIController stand-in: the profile (cash, the cop role) and a no-op fade
	local fakeUIC = { profile = profile, fade = noop }
	local fakeUIFolder = {
		FindFirstChild = function(_, n)
			if n == "UIController" then
				return { __fake = fakeUIC }
			end
			return nil
		end,
	}
	local fakeScriptParent = {
		WaitForChild = function(_, n) return ui:WaitForChild(n) end,
		FindFirstChild = function(_, n) return ui:FindFirstChild(n) end,
		Parent = {
			FindFirstChild = function(_, n)
				if n == "UI" then
					return fakeUIFolder
				end
				return nil
			end,
		},
	}
	local fakeGame = {
		GetService = function(_, n)
			if n == "Players" then
				return { LocalPlayer = fakePlayer }
			elseif n == "ContextActionService" then
				return fakeCAS
			end
			return game:GetService(n)
		end,
	}
	local NetModule = Rep.Shared:FindFirstChild("Net")
	local chunk = assert(loadstring(source("StarterPlayer/StarterPlayerScripts/UI/RolePick"), "RolePick"))
	setfenv(chunk, setmetatable({
		game = fakeGame,
		script = { Parent = fakeScriptParent, Name = "RolePick" },
		require = function(m)
			if type(m) == "table" and m.__fake then
				return m.__fake
			end
			if m == NetModule then
				return { send = function(...) print("[pick preview] send", ...) end, on = noop, fire = noop }
			end
			return require(m)
		end,
	}, { __index = getfenv(0) }))
	return chunk()
end

return function(what, opts)
	opts = opts or {}
	if what == "clear" then
		clearGui()
		if G.rp and G.rp.debugClear then
			pcall(G.rp.debugClear)
		end
		G.rp = nil
		if G.scene then
			pcall(G.scene.destroy, G.scene)
			G.scene = nil
		end
		local cam = workspace.CurrentCamera
		if G.cam then
			cam.CameraType = G.cam.type
			cam.CFrame = G.cam.cf
			cam.Focus = G.cam.focus
			cam.FieldOfView = G.cam.fov
			G.cam = nil
		end
		if G.clock then
			Lighting.ClockTime = G.clock
			G.clock = nil
		end
		return "cleared"
	end
	if what == "scene" then
		local cam = workspace.CurrentCamera
		if not G.cam then
			G.cam = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, type = cam.CameraType }
		end
		if not G.clock then
			G.clock = Lighting.ClockTime
		end
		Lighting.ClockTime = opts.clock or 23.5
		if not G.scene then
			local RoleScene = diskShared("RoleScene")
			local Visuals = require(Rep.Shared.Visuals)
			local Config = require(Rep.Shared.Config)
			local s = RoleScene.new({ visuals = Visuals, config = Config, camera = cam, look = Config.lookAttributes(nil) })
			assert(s:_build(), "scene build failed")
			s.folder.Parent = workspace
			s:_park()
			G.scene = s
		end
		G.scene:focus(opts.focus)
		for _ = 1, 40 do
			G.scene:_frame(1 / 15)
		end
		return "scene up: viewport " .. tostring(cam.ViewportSize)
	end
	if what == "hover" then
		if G.scene then
			G.scene:focus(opts)
			for _ = 1, 40 do
				G.scene:_frame(1 / 15)
			end
		end
		return "focus " .. tostring(opts)
	end
	if what == "gui" then
		clearGui()
		local rp = loadRolePick(opts)
		G.rp = rp
		rp.debugGui()
		task.wait(1.2) -- (the slide in)
		return "gui up"
	end
	if what == "numbers" then
		local out = {}
		local g = CoreGui:FindFirstChild("RolePick")
		if not g then
			return "no gui"
		end
		table.insert(out, "screen " .. tostring(g.AbsoluteSize))
		local NAMES = { Side_Cop = true, Side_Thief = true, Versus = true, Head = true, TopLeft = true, Word = true, Line = true, Action = true, Count = true, Car = true, Status = true }
		for _, root in { g, CoreGui:FindFirstChild("RolePickCentre") } do
			for _, d in root:GetDescendants() do
				if d:IsA("GuiObject") and NAMES[d.Name] then
					local extra = ""
					if d:IsA("TextLabel") then
						extra = string.format(" text %q %d px fits %s", d.Text, d.TextSize, tostring(d.TextFits))
					end
					table.insert(out, string.format("%s %s pos %s size %s%s", d.Name, d:GetFullName():sub(-40), tostring(d.AbsolutePosition), tostring(d.AbsoluteSize), extra))
				end
			end
		end
		return table.concat(out, "\n")
	end
	return "what?"
end
