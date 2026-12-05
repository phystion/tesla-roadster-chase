-- MAP check: the new MapIcons (from disk) inside the REAL UI/MissionHud tracker and the REAL UI/TalkPanel offer card
-- (both from disk too), with MISSION's Missions.Config from disk (the m_<id> icons), so the check doesn't wait for any
-- push. Edit view, CoreGui only (nothing goes into the place); takes the shared HeistView lock. Through execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/quest_icons_inplace.lua", true))()("show")
--   ...("clear")
local HS = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local CHS = game:GetService("ChangeHistoryService")
local RS = game:GetService("ReplicatedStorage")
local SPS = game:GetService("StarterPlayer").StarterPlayerScripts
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/"

assert(game.Name == "heist.rbxl" and game.PlaceId == 0, "heist only")

local function src(path: string): string
	return (string.gsub(HS:GetAsync(BASE .. path .. ".luau", true), string.char(13), ""))
end

local function lock(): (boolean, string)
	local v = workspace:GetAttribute("HeistView")
	if type(v) == "string" and v ~= "" then
		local who, exp = string.match(v, "^(%w+)|(%d+)$")
		if who and who ~= "MAP" and tonumber(exp) and tonumber(exp) > os.time() then
			return false, "view held by " .. v
		end
	end
	CHS:SetWaypoint("Before MAP view lock")
	workspace:SetAttribute("HeistView", "MAP|" .. (os.time() + 120))
	CHS:SetWaypoint("MAP view lock")
	return true, "ok"
end

local function unlock()
	local v = workspace:GetAttribute("HeistView")
	if type(v) == "string" and string.sub(v, 1, 4) == "MAP|" then
		CHS:SetWaypoint("Before MAP view unlock")
		workspace:SetAttribute("HeistView", nil)
		CHS:SetWaypoint("MAP view unlock")
	end
end

local function clear()
	local made = (_G :: any).MAP_inplace
	if made then
		for _, p in made.panels do
			pcall(p.destroy, p)
		end
	end
	(_G :: any).MAP_inplace = nil
	for _, g in CoreGui:GetChildren() do
		if g:GetAttribute("MapPreview") or string.sub(g.Name, 1, 11) == "MAPPREVIEW_" then
			g:Destroy()
		end
	end
end

return function(what: string): string
	if what == "clear" then
		clear()
		unlock()
		return "cleared"
	end
	local ok, msg = lock()
	if not ok then
		clear()
		return "NOT DRAWN: " .. msg
	end
	clear()
	local made = { panels = {} }
	(_G :: any).MAP_inplace = made

	-- MapIcons and Missions.Config from disk
	local miFn = assert(loadstring(src("StarterPlayer/StarterPlayerScripts/UI/MapIcons"), "=MapIcons(disk)"))
	setfenv(miFn, setmetatable({ script = { Name = "MapIcons", Parent = SPS.UI } }, { __index = getfenv(0) }))
	local MI = miFn()
	local Config = assert(loadstring(src("ReplicatedStorage/Shared/Missions/Config"), "=Config(disk)"))()
	local MI_TOKEN = { __mapicons = true }
	local CONFIG = RS.Shared.Missions.Config

	-- a backdrop (a dim street) and the capture marker
	local g = Instance.new("ScreenGui")
	g.Name = "MAPPREVIEW_InPlace"
	g.DisplayOrder = 400
	g.IgnoreGuiInset = true
	g.Parent = CoreGui
	local back = Instance.new("Frame")
	back.BorderSizePixel = 0
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.new(1, 1, 1)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromRGB(108, 132, 156), Color3.fromRGB(52, 56, 62))
	grad.Parent = back
	back.Parent = g
	local mark = Instance.new("Frame")
	mark.BorderSizePixel = 0
	mark.BackgroundColor3 = Color3.fromRGB(255, 0, 255)
	mark.Size = UDim2.fromOffset(2, 2)
	mark.Parent = g

	-- the REAL MissionHud: one per tracker card, each with its own stub player / controller state
	local mhSrc = src("StarterPlayer/StarterPlayerScripts/UI/MissionHud")
	local now = workspace:GetServerTimeNow()
	local cards = {
		{ "firstflight", { kind = "tokens", count = 2, goal = 8 }, UDim2.fromOffset(12, 12) },
		{ "groceries", { kind = "talk", count = 0, goal = 1, target = "rosa" }, UDim2.fromOffset(240, 12) },
		{ "yard", { kind = "tokens", count = 5, goal = 8 }, UDim2.fromOffset(12, 80) },
		{ "getaway", { kind = "reach", count = 0, goal = 1 }, UDim2.fromOffset(240, 80) },
		{ "cloudring", { kind = "rings", count = 6, goal = 10 }, UDim2.fromOffset(12, 148) },
		{ "highsociety", { kind = "talk", count = 0, goal = 1, target = "vale" }, UDim2.fromOffset(240, 148) },
	}
	for _, cd in cards do
		local id, a, pos = cd[1], table.clone(cd[2]), cd[3]
		local m = Config.Missions[id]
		a.id = id
		local ends = if m and m.time then now + math.floor(m.time * 0.6) else nil
		local state = { active = a, ends = ends }
		local attrs = { ClientMode = "Driving", MissionEnds = ends, MissionId = id }
		local playerStub = {}
		function playerStub:GetAttribute(k)
			return attrs[k]
		end
		function playerStub:WaitForChild()
			return CoreGui
		end
		function playerStub:FindFirstChildOfClass()
			return nil
		end
		local UISTUB, MCSTUB = {}, {}
		local fakeUI = {
			WaitForChild = function(_, n)
				return SPS.UI:WaitForChild(n)
			end,
			FindFirstChild = function(_, n)
				if n == "UIController" then
					return UISTUB
				elseif n == "MapIcons" then
					return MI_TOKEN
				end
				return SPS.UI:FindFirstChild(n)
			end,
			Parent = { FindFirstChild = function(_, n)
				return if n == "Controllers" then { FindFirstChild = function()
					return MCSTUB
				end } else nil
			end },
		}
		local fn = assert(loadstring(mhSrc, "=MissionHud(disk)"))
		local env = setmetatable({
			script = { Parent = fakeUI, Name = "MissionHud" },
			game = setmetatable({ GetService = function(_, n)
				if n == "Players" then
					return { LocalPlayer = playerStub }
				end
				return game:GetService(n)
			end }, { __index = game }),
		}, { __index = getfenv(0) })
		env.require = function(tok)
			if tok == UISTUB then
				return { scale = 1, phone = false }
			elseif tok == MCSTUB then
				return { state = function()
					return state
				end, changed = Instance.new("BindableEvent").Event }
			elseif tok == MI_TOKEN then
				return MI
			elseif tok == CONFIG then
				return Config
			end
			return require(tok)
		end
		setfenv(fn, env)
		local MH = fn()
		MH:Start()
		local h = MH.debugHud()
		h.gui:SetAttribute("MapPreview", true)
		h.gui.DisplayOrder = 450
		h.root.Size = UDim2.fromOffset(workspace.CurrentCamera.ViewportSize.X, workspace.CurrentCamera.ViewportSize.Y)
		MH.preview(state, nil)
		h.card.Position = pos
	end

	-- the REAL TalkPanel: a PC and a phone offer card
	local tpFn = assert(loadstring(src("StarterPlayer/StarterPlayerScripts/UI/TalkPanel"), "=TalkPanel(disk)"))
	local tpScript = {
		Name = "TalkPanel",
		Parent = {
			WaitForChild = function(_, n)
				return SPS.UI:WaitForChild(n)
			end,
			FindFirstChild = function(_, n)
				if n == "MapIcons" then
					return MI_TOKEN
				end
				return SPS.UI:FindFirstChild(n)
			end,
		},
	}
	local tpEnv = setmetatable({ script = tpScript }, { __index = getfenv(0) })
	tpEnv.require = function(tok)
		if tok == MI_TOKEN then
			return MI
		end
		return require(tok)
	end
	setfenv(tpFn, tpEnv)
	local TP = tpFn()
	TP.mute = true
	local offers = {
		{ false, "getaway", Color3.fromRGB(255, 205, 60) },
		{ true, "delivery", Color3.fromRGB(196, 140, 96) },
	}
	for i, of in offers do
		local phone, id, color = of[1], of[2], of[3]
		local m = Config.Missions[id]
		local ui = { phone = phone, scale = 1, input = "Keyboard", tabletK = 1, player = { PlayerGui = CoreGui, UserId = 1 },
			_t = function(_, v)
				return v
			end }
		local panel = TP.new(ui, { manual = true })
		table.insert(made.panels, panel)
		panel.gui:SetAttribute("MapPreview", true)
		panel.back:SetAttribute("MapPreview", true)
		panel.back.Enabled = false
		panel.gui.DisplayOrder = 460 + i
		panel:open()
		panel.back.Enabled = false
		panel:offer({ icon = m.icon, title = m.title, reward = m.reward, time = m.time, color = color }, function() end)
	end
	task.wait(0.9) -- (the cards' rise-in tweens)
	-- stack them: the phone card at the bottom, the PC card above it
	local pc, ph = made.panels[1], made.panels[2]
	pc.holder.Position = pc.holder.Position + UDim2.fromOffset(0, -(ph.L.H + 34))
	return string.format("drawn: %d tracker cards (real MissionHud), 2 offer cards (real TalkPanel); viewport %s",
		#cards, tostring(workspace.CurrentCamera.ViewportSize))
end
