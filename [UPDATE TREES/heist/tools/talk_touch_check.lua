-- TALK check (edit mode; nothing goes in the place: everything sits in CoreGui): the talk prompt's board on touch and
-- nobody on the title screen / in the intro, with the REAL scripts (Studio's, or heist/src with opts.disk).
--   * BillboardController: a Tappable billboard (a button inside) is converted, its board's SurfaceGui goes to PlayerGui
--     (a stand-in folder here), its part CanQuery on (Roblox needs both for a world surface to take taps), ResetOnSpawn
--     off; Tappable off puts it back under its part, CanQuery off; the billboard gone, no SurfaceGui is left behind.
--   * NpcController: the prompt board on touch (phone and tablet layouts) is Tappable, bigger, has a full-size button;
--     on keyboard none of that; a tap = the talk request (NpcController.talkRequested) like T; its size on screen for a
--     phone (844 x 390) and a tablet (1180 x 820) camera at the talk distances (never under TOUCH_MIN GUI units tall);
--     ClientMode "Menu" / "Intro": the people folder out of the world and a build landing then dropped; "OnFoot": back.
-- Run:  local HS = game:GetService("HttpService")
--       return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/talk_touch_check.lua", true))()(opts)
return function(opts)
	opts = opts or {}
	assert(game.Name == "heist.rbxl" and game.PlaceId == 0, "heist only")
	local SES = game:GetService("ScriptEditorService")
	local HS = game:GetService("HttpService")
	local CS = game:GetService("CollectionService")
	local CoreGui = game:GetService("CoreGui")
	local RealPlayers = game:GetService("Players")
	local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/"
	local CTL = game.StarterPlayer.StarterPlayerScripts.Controllers
	local out, fails = {}, 0
	local function check(ok, what)
		if not ok then
			fails += 1
		end
		table.insert(out, (if ok then "  ok   " else "  FAIL ") .. what)
	end
	local function source(inst: Instance, file: string): string
		if opts.disk then
			return (string.gsub(HS:GetAsync(BASE .. file, true), "\r", ""))
		end
		return SES:GetEditorSource(inst :: any)
	end
	local root = Instance.new("Folder")
	root.Name = "TALK_touch_check"
	root.Parent = CoreGui

	-- 1. BillboardController's tappable board
	do
		local src = source(CTL.BillboardController, "StarterPlayer/StarterPlayerScripts/Controllers/BillboardController.luau")
		local a = string.find(src, "\nreturn BillboardController%s*$")
		assert(a, "BillboardController: no final return")
		src = string.sub(src, 1, a) .. "\nreturn BillboardController, { convert = convert, boards = boards, setFolder = function(f) folder = f end }\n"
		local fn = assert(loadstring(src, "=BillboardController(touch check)"))
		setfenv(fn, setmetatable({ script = CTL.BillboardController }, { __index = getfenv(0) }))
		local BC, I = fn()
		local parts = Instance.new("Folder")
		parts.Name = "Boards"
		parts.Parent = root
		local pg = Instance.new("Folder")
		pg.Name = "PlayerGuiStandIn"
		pg.Parent = root
		I.setFolder(parts)
		BC.playerGui = pg
		local anchor = Instance.new("Part")
		anchor.Anchored = true
		anchor.Parent = root
		local g = Instance.new("BillboardGui")
		g.Name = "HeistTalkPrompt"
		g.Size = UDim2.fromOffset(78, 64)
		g:SetAttribute("StudsWidth", 2.4)
		g:SetAttribute("Tappable", true)
		g.Adornee = anchor
		local btn = Instance.new("TextButton")
		btn.Name = "Tap"
		btn.Size = UDim2.fromScale(1, 1)
		btn.Parent = g
		CS:AddTag(g, "WorldBillboard")
		g.Parent = root
		I.convert(g)
		local b = I.boards[g]
		check(b ~= nil, "a Tappable billboard with a button inside is converted (others with a button aren't)")
		if b then
			check(b.gui.Parent == pg and b.part.CanQuery == true and b.gui.ResetOnSpawn == false and b.gui.Adornee == b.part,
				string.format("its SurfaceGui in PlayerGui (%s), Adornee its part, the part CanQuery %s, ResetOnSpawn %s",
					tostring(b.gui.Parent and b.gui.Parent.Name), tostring(b.part.CanQuery), tostring(b.gui.ResetOnSpawn)))
			check(btn:IsDescendantOf(b.gui) and btn.Active, "the button is on the board (Active)")
			g:SetAttribute("Tappable", false)
			check(b.gui.Parent == b.part and b.part.CanQuery == false, "Tappable off: the SurfaceGui back under its part, CanQuery off")
			g:SetAttribute("Tappable", true)
			check(b.gui.Parent == pg and b.part.CanQuery == true, "Tappable on again: back in PlayerGui")
			local surface = b.gui
			g:Destroy()
			task.wait()
			check(I.boards[g] == nil and surface.Parent == nil and #pg:GetChildren() == 0, "the billboard gone: its board and SurfaceGui gone (nothing left in PlayerGui)")
		end
		-- a plain billboard with a button stays a billboard
		local g2 = Instance.new("BillboardGui")
		g2.Size = UDim2.fromOffset(50, 20)
		Instance.new("TextButton").Parent = g2
		CS:AddTag(g2, "WorldBillboard")
		g2.Parent = root
		I.convert(g2)
		check(I.boards[g2] == nil, "a billboard with a button and no Tappable is left alone (as before)")
		g2:Destroy()
	end

	-- 2. NpcController: the board on touch, the tap, the size on screen, away
	do
		local real = CTL.NpcController
		local src = source(real, "StarterPlayer/StarterPlayerScripts/Controllers/NpcController.luau")
		local a = string.find(src, "\nreturn NpcController%s*$")
		assert(a, "NpcController: no final return")
		src = string.sub(src, 1, a) .. [[
return NpcController, {
	setup = function(c, g, pl, f) Cast, Config, Places, N = c, g, pl, c.Npc; folder = f end,
	setUI = function(u) UIC = u end, setShown = function(p) shown = p end, prompt = function() return promptGui end,
	showPromptBoard = showPromptBoard, fillPrompt = fillPrompt, syncAway = syncAway, folder = function() return folder end,
	newPerson = newPerson, startBuild = startBuild, people = function() return people end,
}
]]
		local fn = assert(loadstring(src, "=NpcController(touch check)"))
		local attrs = { ClientMode = "OnFoot" }
		local char = Instance.new("Model")
		char.Name = "FakeCharacter"
		local hum = Instance.new("Humanoid")
		hum.Parent = char
		local hrp = Instance.new("Part")
		hrp.Name = "HumanoidRootPart"
		hrp.Anchored = true
		hrp.Parent = char
		char.Parent = root
		local fakePlayer = {
			Name = "TouchCheck", Character = char,
			GetAttribute = function(_, k)
				return attrs[k]
			end,
			SetAttribute = function(_, k, v)
				attrs[k] = v
			end,
			GetAttributeChangedSignal = function()
				return { Connect = function() end }
			end,
		}
		local fakePlayers = setmetatable({ LocalPlayer = fakePlayer }, {
			__index = function(_, k)
				local v = (RealPlayers :: any)[k]
				if type(v) == "function" then
					return function(_, ...)
						return v(RealPlayers, ...)
					end
				end
				return v
			end,
		})
		local fakeGame = setmetatable({}, {
			__index = function(_, k)
				if k == "GetService" then
					return function(_, name)
						if name == "Players" then
							return fakePlayers
						end
						return game:GetService(name)
					end
				end
				local v = (game :: any)[k]
				if type(v) == "function" then
					return function(_, ...)
						return v(game, ...)
					end
				end
				return v
			end,
		})
		setfenv(fn, setmetatable({ game = fakeGame, script = real }, { __index = getfenv(0) }))
		local NC, I = fn()
		local function data(name)
			local f = assert(loadstring(source(game.ReplicatedStorage.Shared.Missions:FindFirstChild(name) :: Instance, "ReplicatedStorage/Shared/Missions/" .. name .. ".luau"), "=" .. name))
			return f()
		end
		local Cast, Config, Places = data("Cast"), data("Config"), data("Places")
		local people = Instance.new("Folder")
		people.Name = "HeistNpcs"
		people.Parent = root
		I.setup(Cast, Config, Places, people)
		local function fakeUI(input: string, phone: boolean, tabletK: number)
			return { input = input, phone = phone, tabletK = tabletK, scale = 1, modal = false, hud = nil, _t = function(_, v)
				return v
			end }
		end
		-- a prompt at Rosa's spot
		local spot = Places.Spots[Config.People.rosa.spot].cf
		local anchor = Instance.new("Part")
		anchor.Anchored = true
		anchor.CFrame = CFrame.new(spot.Position + Vector3.new(0, 3.5, 0))
		anchor.Parent = root
		local prompt = Instance.new("ProximityPrompt")
		prompt.KeyboardKeyCode = Enum.KeyCode.T
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonL1
		prompt:SetAttribute("HeistTalk", true)
		prompt:SetAttribute("Npc", "rosa")
		prompt.Parent = anchor
		local function board()
			local g = I.prompt()
			local tap = g and g:FindFirstChild("Tap", true)
			return g, tap
		end
		for _, dev in { { "phone", true, 1 }, { "tablet", false, 1.5 } } do
			I.setUI(fakeUI("Touch", dev[2], dev[3]))
			I.showPromptBoard(prompt)
			local g, tap = board()
			local base = g and g:GetAttribute("BaseStuds") or 0
			check(g ~= nil and g:GetAttribute("Tappable") == true and tap ~= nil and tap:IsA("TextButton") and tap.Active,
				string.format("%s, touch: the board is Tappable with a full-size button (%s)", dev[1], tostring(tap and tap.Size)))
			check(g ~= nil and (g:GetAttribute("StudsWidth") or 0) >= base * 1.6 - 1e-6 and g.AlwaysOnTop,
				string.format("%s, touch: the board is %.2f studs wide (keyboard size %.2f x 1.6 = %.2f at least), still over the world", dev[1],
					g and g:GetAttribute("StudsWidth") or -1, base, base * 1.6))
		end
		-- the tap starts the talk like T
		local requested = nil
		NC.talkRequested:Connect(function(id)
			requested = id
		end)
		I.setShown(prompt)
		local okTap = NC.promptTap()
		task.wait()
		check(okTap == true and requested == "rosa", "a tap on the board = the talk request for rosa (like T / the TALK button)")
		attrs.TalkActive = true
		requested = nil
		local okTap2 = NC.promptTap()
		task.wait()
		check(okTap2 == false and requested == nil, "no talk request while a talk is open (the prompt's own rules)")
		attrs.TalkActive = nil
		-- keyboard: none of that
		I.setUI(fakeUI("Keyboard", false, 1))
		I.fillPrompt(prompt)
		local gk, tapk = board()
		check(gk ~= nil and gk:GetAttribute("Tappable") == false and tapk == nil and math.abs((gk:GetAttribute("StudsWidth") or 0) - (gk:GetAttribute("BaseStuds") or -1)) < 1e-6,
			string.format("keyboard: not Tappable, no button, %.2f studs wide (its own size)", gk and gk:GetAttribute("StudsWidth") or -1))
		-- the size on screen: phone / tablet cameras at the talk distances (on foot the camera is ~12 - 22 studs from the
		-- board, in a car ~25 - 40), FOV 70
		local lines = {}
		local minPx = math.huge
		for _, dev in { { "phone 844x390", Vector2.new(844, 390) }, { "tablet 1180x820", Vector2.new(1180, 820) } } do
			local row = {}
			for _, d in { 12, 22, 30, 40 } do
				local at = Vector3.new(0, 0, 0)
				local cam = { CFrame = CFrame.new(0, 0, d), ViewportSize = dev[2], FieldOfView = 70 }
				local aspect = 78 / 64
				local studs = NC.touchStuds(78 / 52, aspect, cam, at)
				local tall = studs / aspect
				local px = tall / (2 * d * math.tan(math.rad(35))) * dev[2].Y
				minPx = math.min(minPx, px)
				table.insert(row, string.format("%d studs: %.2f x %.2f studs = %.0f x %.0f GUI units", d, studs, tall, px * aspect, px))
			end
			table.insert(lines, "  " .. dev[1] .. ": " .. table.concat(row, " | "))
		end
		for _, l in lines do
			table.insert(out, l)
		end
		check(minPx >= 49.5, string.format("the board is at least ~50 GUI units tall on screen at every distance (least %.1f)", minPx))
		-- away: the title screen / intro
		attrs.ClientMode = "Menu"
		I.syncAway()
		check(people.Parent == nil and NC.away() == true, "ClientMode Menu: the people folder is out of the world")
		attrs.ClientMode = "Intro"
		I.syncAway()
		check(people.Parent == nil and NC.away() == true, "ClientMode Intro: still out")
		-- a build that lands while away is dropped
		attrs.ClientMode = "OnFoot"
		I.syncAway()
		check(people.Parent == root, "ClientMode OnFoot: the folder is back (" .. tostring(people.Parent and people.Parent.Name) .. ")")
		local p = I.newPerson("kenji")
		p.spot = Places.Spots[Config.People.kenji.spot].cf
		I.startBuild(p)
		attrs.ClientMode = "Menu"
		I.syncAway()
		local t0 = os.clock()
		while p.state == "building" and os.clock() - t0 < 10 do
			task.wait(0.05)
		end
		task.wait(0.1)
		check(p.state == "none" and p.model == nil, "a build started before the menu and landing in it is dropped (state " .. tostring(p.state) .. ")")
		attrs.ClientMode = "OnFoot"
		I.syncAway()
		check(people.Parent == root and NC.away() == false, "back in the world: shown again, builds as before")
	end
	root:Destroy()
	table.insert(out, 1, string.format("TALK touch / away check (%s): %d failed", if opts.disk then "disk files" else "Studio's scripts", fails))
	return table.concat(out, "\n")
end
