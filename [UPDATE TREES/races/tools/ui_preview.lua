-- ui agent (races local copy): draws the race screens from disk (src\...) in this Studio's EDIT view with fake messages and
-- attributes: no server, no test, nothing in the place except, for the 3D checkpoint marker only, workspace.RacePreview_ui
-- (between undo waypoints, removed by "clear"). Everything else lives under CoreGui (never saved). PrintWindow shows it
-- (capture_screenshot doesn't draw CoreGui). Sounds are muted (RaceKit.muted).
-- Run with execute_luau on races.rbxl:
--   local HS = game:GetService("HttpService")
--   local fresh = function() return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/ui_preview.lua", true))() end
--   return fresh()("panel", { phone = false })     screens: panel (the RACES hub menu), panelInvite, panelOff, panelJoined,
--                                                   panelRacing, panelLobby (the hub while in a lobby), next, nextEmpty,
--                                                   nextJoined, nextRefused (opts.why), nextLater (joined the slot after),
--                                                   pick, pickChange, invite, lobby, lobbyMember, boards, boardsEmpty, board,
--                                                   boardMe (me past the ten), boardEmpty, alerts (opts.joined, opts.why),
--                                                   count, lights, go, hud, hudBehind, respawn, finish, finish3, finishBest,
--                                                   finishRecord, results, payout (opts.amount; a stand-in HUD cash bar),
--                                                   clear
--   (third pass, races-ui: fake best-time boards in rc.debugBoards, my bests in the fake profile's raceBest, a stand-in camera
--    that records snapForward calls in out.camera; opts.textK = 0.88 draws like a small touch screen (iPhone 7 / Android 360),
--    opts.board = a track id for board / boardMe / boardEmpty)
--   opts: phone (bool; default: by the view size like UIController), touch (bool), tablet (bool), tracks = 0 (no tracks yet),
--         picked = "SkyLoop", nextTrack = "SkyHalo", freezeAfter = s (the race clock stops then: a still frame of a countdown /
--         the lights for a screenshot), stay = true (GO and the "1ST" moment don't fade),
--         atlas = "rbxassetid://..." (an uploaded atlas in place of RaceUIConfig.TrackShots.atlas),
--         atlasFile = true (upload\trackshots.b64, the trackshots agent's pack, as an EditableImage: edit mode only, no upload)
--         scale = n (UIController's scale for the picture; default: by the view size like UIController)
--         hidden = true (every ScreenGui it makes stays disabled: laid out, never drawn; for tools\ui_dump.lua while
--         someone else's shots use the viewport. Not for hud / hudBehind / respawn: their 3D marker shows)
-- Returns the rects (UI units and px) of what it drew and the text checks (labels whose text doesn't fit, outside the panel).
-- 2026-11-06 redesign: the real 15 tracks (ids, names, orders, laps, lengths read from TrackKit.resolve), ZIndexBehavior
-- Sibling like the game's ScreenGuis, atlas previews, text-fit checks on every screen.
local HS = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local RealPlayers = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/src/"
local UPLOAD = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/upload/"
local UIF = game:GetService("StarterPlayer").StarterPlayerScripts.UI

local G = _G.RaceUIPreview or {}
_G.RaceUIPreview = G

local srcBase = BASE -- opts.base = "pushed": the last pushed copies (a "before" picture)
local function source(path)
	return (string.gsub(HS:GetAsync(srcBase .. string.gsub(path, " ", "%%20") .. ".lua", true), "\r", ""))
end

local function noop() end
local function signal()
	return { Connect = function() return { Disconnect = noop } end }
end

local myId = 1
pcall(function()
	myId = game:GetService("StudioService"):GetUserId()
end)
if myId == 0 then
	myId = 1
end

local attrs = {}
local fakePlayer = {
	UserId = myId, Name = "You", DisplayName = "You",
	GetAttribute = function(_, k) return attrs[k] end,
	SetAttribute = function(_, k, v) attrs[k] = v end,
	GetAttributeChangedSignal = function() return signal() end,
	WaitForChild = function() return CoreGui end,
	FindFirstChildOfClass = function() return nil end,
	IsFriendsWith = function() return false end,
}
local fakePlayers = setmetatable({
	LocalPlayer = fakePlayer, PlayerAdded = signal(), PlayerRemoving = signal(),
	GetPlayers = function() return {} end, GetPlayerByUserId = function() return nil end,
}, { __index = function(_, k)
	local v = RealPlayers[k]
	if type(v) == "function" then
		return function(_, ...) return v(RealPlayers, ...) end
	end
	return v
end })
local fakeGame = setmetatable({
	GetService = function(_, n)
		if n == "Players" then
			return fakePlayers
		end
		return game:GetService(n)
	end,
}, { __index = function(_, k) return (game :: any)[k] end })

local cache = {}
local load
local function req(m)
	if type(m) == "table" and m.__module then
		local n = m.__module
		if n == "Net" then
			return { send = function(...) print("[race preview] send", ...) end, listen = function() return { Disconnect = noop } end }
		end
		for _, own in { "RaceKit", "RaceAlerts", "RaceMoments", "RaceHud", "RacesPanel", "PanelHost" } do
			if n == own then
				return load("StarterPlayer/StarterPlayerScripts/UI/" .. n, n)
			end
		end
		if n == "RaceController" then
			return load("StarterPlayer/StarterPlayerScripts/Controllers/RaceController", n)
		end
		local inst = UIF:FindFirstChild(n)
		if inst then
			return require(inst)
		end
		error("preview: no module " .. tostring(n))
	end
	if typeof(m) == "Instance" and m.Name == "RaceUIConfig" then
		return load("ReplicatedStorage/Shared/Race/RaceUIConfig", "RaceUIConfig")
	end
	return require(m)
end

local function token(name)
	return {
		__module = name,
		WaitForChild = function(self, n) return { __module = n, WaitForChild = function(_, n2) return { __module = n2 } end } end,
		FindFirstChild = function(self, n) return { __module = n } end,
	}
end

function load(path, name)
	if cache[name] then
		return cache[name]
	end
	local chunk = assert(loadstring(source(path), name))
	local parent = token("UI")
	parent.Parent = token("StarterPlayerScripts")
	setfenv(chunk, setmetatable({ game = fakeGame, script = { Parent = parent, Name = name }, require = req }, { __index = getfenv(0) }))
	local out = chunk()
	cache[name] = out
	return out
end

-- RaceUIConfig is reached through UIKit.Shared:WaitForChild("Race"):WaitForChild("RaceUIConfig") (a real instance):
-- the push makes it; until then the preview can't run.
assert(RS.Shared:FindFirstChild("Race") and RS.Shared.Race:FindFirstChild("RaceUIConfig"), "push RaceUIConfig first")

-- the real tracks (2026-11-06: TrackKit.resolve in this Studio): id, name, kind, laps, length (studs), order
local NAMES = {
	{ "SkyLoop", "CLOUD LOOP", "Sky", 3, 2702 }, { "CityDowntown", "DOWNTOWN", "Ground", 2, 3878 },
	{ "SkyHalo", "HALO", "Sky", 3, 2785 }, { "CityRing", "RING", "Ground", 2, 9274 },
	{ "SkySpiral", "SPIRAL", "Sky", 2, 4348 }, { "CityCoast", "COAST", "Ground", 2, 8648 },
	{ "SkyForge", "FORGE", "Sky", 3, 2758 }, { "CityUptown", "UPTOWN", "Ground", 2, 7673 },
	{ "SkySwitchback", "SWITCHBACK", "Sky", 2, 3808 }, { "CityIndustry", "INDUSTRY", "Ground", 2, 6303 },
	{ "SkyCoaster", "COASTER", "Sky", 2, 4251 }, { "CityPark", "STUNT PARK", "Ground", 2, 4179 },
	{ "SkyLeap", "LEAP", "Sky", 3, 3250 }, { "CityViaduct", "VIADUCT", "Ground", 2, 8182 },
	{ "SkyStratos", "STRATOS", "Sky", 2, 4006 },
}

local function fakeTracks(n, around)
	local out = {}
	local cam = workspace.CurrentCamera
	local base = around or (cam.CFrame * CFrame.new(0, -10, -140))
	for i = 1, math.min(n, #NAMES) do
		local d = NAMES[i]
		local cps = {}
		for k = 1, 12 do
			table.insert(cps, { cf = base * CFrame.new((k - 1) * 30, 0, -(k - 1) * 60), size = Vector3.new(46, 26, 10) })
		end
		table.insert(out, { id = d[1], name = d[2], kind = d[3], laps = d[4], length = d[5], order = i, allowFly = d[3] == "Sky", cps = cps })
	end
	return out
end

local FAKE_PEOPLE = {
	{ 156, "builderman", true }, { 261, "Shedletsky", true }, { 1, "Roblox", false }, { 2, "John", false },
	{ 3, "Jane", false }, { 4, "Speedy", false }, { 5, "Nova", false }, { 6, "Drift King", false },
}

-- the boards (third pass): every map's record + one map's ten. Times from each map's length at a record pace (~125 studs/s
-- over its laps), slower down the list; names are a mix of the fake server and people who left.
local BOARD_NAMES = {
	{ 156, "builderman" }, { 261, "Shedletsky" }, { 7, "TurboTom" }, { 5, "Nova" }, { 8, "Kai_Rush" }, { 6, "Drift King" },
	{ 0, "You" }, { 9, "MidnightGT" }, { 3, "Jane" }, { 10, "xXSpeedDemonXx_2009" }, { 2, "John" },
}
local function fakeBoards(me, mode)
	local out = { ["*"] = { tracks = {}, pending = false } }
	for i, d in NAMES do
		local id, laps, len = d[1], d[4], d[5]
		local recMs = math.floor(len * laps / 125 * 1000 + (i * 137) % 900)
		if mode ~= "empty" and i ~= 4 and i ~= 11 then -- (RING and COASTER: no time yet)
			local holder = if id == "CityPark" then { me, "You" } else BOARD_NAMES[(i % 6) + 1]
			out["*"].tracks[id] = { name = holder[2], userId = holder[1], ms = recMs }
		end
		local rows = {}
		if mode ~= "empty" then
			for k = 1, 10 do
				local who = BOARD_NAMES[k]
				local uid = if who[1] == 0 then me else who[1]
				if mode == "me" and uid == me then
					who, uid = BOARD_NAMES[11], BOARD_NAMES[11][1]
				end
				table.insert(rows, { rank = k, userId = uid, name = who[2], user = string.lower(who[2]), ms = recMs + (k - 1) * 1880 + (k * k * 53) })
			end
		end
		local mine = if mode == "empty" then nil elseif mode == "me" then { ms = recMs + 26442, rank = 23 } else { ms = recMs + 6 * 1880 + 49 * 53, rank = 7 }
		out[id] = { track = id, rows = rows, me = mine or {}, fresh = true }
	end
	return out
end

local function clear()
	if G.rc then
		pcall(function()
			G.moments.close()
			G.hud.show(false)
			G.alerts.clear()
		end)
	end
	if G.panel then
		pcall(function()
			G.panel:destroy()
		end)
		G.panel = nil
	end
	if G.fakeHud then
		pcall(function()
			G.fakeHud:Destroy()
		end)
		G.fakeHud = nil
	end
	if G.moments then
		pcall(function()
			G.moments.debugPayout = nil
		end)
	end
	for _, n in { "RoadsterRace", "RoadsterRaceEdge", "RacePreview_Panels", "RaceCheckpointMarker" } do
		for _, g in CoreGui:GetChildren() do
			if g.Name == n then
				g:Destroy()
			end
		end
	end
	if G.kit then
		pcall(G.kit.destroyLayers)
	end
	-- (opts.textK: the real UIKit's text factor back to 1)
	pcall(function()
		require(UIF:FindFirstChild("UIKit")).textK = 1
	end)
	if G.atlasImage then
		pcall(function()
			G.atlasImage:Destroy()
		end)
		G.atlasImage = nil
	end
	local f = workspace:FindFirstChild("RacePreview_ui")
	if f then
		CHS:SetWaypoint("Before race UI preview clear")
		f:Destroy()
		CHS:SetWaypoint("Race UI preview cleared")
	end
end

local function rect(g)
	if not g or not g.Parent then
		return nil
	end
	return string.format("pos (%d, %d) size %d x %d", g.AbsolutePosition.X, g.AbsolutePosition.Y, g.AbsoluteSize.X, g.AbsoluteSize.Y)
end

-- labels under `root` whose text doesn't fit their box (not counting ones that truncate on purpose)
local function overflow(root)
	local out = {}
	if not root then
		return out
	end
	for _, d in root:GetDescendants() do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and d.Visible and d.AbsoluteSize.X > 1 then
			local tb = d.TextBounds
			local over = (not d.TextFits) or tb.X > d.AbsoluteSize.X + 1.5 or tb.Y > d.AbsoluteSize.Y + 1.5
			if over and d.TextTruncate == Enum.TextTruncate.None and d.AutomaticSize == Enum.AutomaticSize.None then
				table.insert(out, string.format("%s (%dx%d in %dx%d)", d.Text, tb.X, tb.Y, d.AbsoluteSize.X, d.AbsoluteSize.Y))
			end
		end
	end
	return out
end

-- the atlas pack (upload\trackshots.b64: zstd raw RGBA, base64) as an EditableImage -> Content
local function atlasFromFile()
	local ok, res = pcall(function()
		local ES = game:GetService("EncodingService")
		local AS = game:GetService("AssetService")
		local info = HS:JSONDecode(HS:GetAsync(UPLOAD .. "trackshots.json", true))
		local raw = ES:DecompressBuffer(ES:Base64Decode(buffer.fromstring(HS:GetAsync(UPLOAD .. "trackshots.b64", true))), Enum.CompressionAlgorithm.Zstd)
		assert(buffer.len(raw) == info.w * info.h * 4, "size")
		local size = Vector2.new(info.w, info.h)
		local img = AS:CreateEditableImage({ Size = size })
		img:WritePixelsBuffer(Vector2.zero, size, raw)
		return img
	end)
	if not ok then
		return nil, tostring(res)
	end
	G.atlasImage = res
	return Content.fromObject(res), nil
end

return function(what, opts)
	opts = opts or {}
	clear()
	if what == "clear" then
		G.rc, G.kit = nil, nil
		return "cleared"
	end
	srcBase = if opts.base == "pushed" then string.gsub(BASE, "/src/$", "/pushed/") else BASE
	cache = {}
	-- the fake UIController, sized like UIController._resize
	local pg = Instance.new("ScreenGui")
	pg.Name = "RacePreview_Panels"
	pg.DisplayOrder = 53
	pg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- (PanelHost's RoadsterPanels: Sibling)
	pg.Enabled = opts.hidden ~= true
	pg.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	pg.Parent = CoreGui
	local proot = Instance.new("Frame")
	proot.Name = "Root"
	proot.BackgroundTransparency = 1
	proot.Size = UDim2.fromScale(1, 1)
	proot.Parent = pg
	task.wait()
	local abs = pg.AbsoluteSize
	local phone = if opts.phone ~= nil then opts.phone else math.min(abs.X, abs.Y) < 520
	local design = if phone then Vector2.new(844, 390) else Vector2.new(1280, 720)
	local s = math.clamp(math.min(abs.X / design.X, abs.Y / design.Y), 0.5, 3.2)
	if type(opts.scale) == "number" then
		s = opts.scale -- (a narrow Studio window: draw the PC layout bigger for a sharper picture; the panel fits itself)
	end
	local sc = Instance.new("UIScale")
	sc.Scale = s
	sc.Parent = proot
	proot.Size = UDim2.fromOffset(abs.X / s, abs.Y / s)
	local touch = opts.touch == true or phone
	if type(opts.textK) == "number" then
		require(UIF:FindFirstChild("UIKit")).textK = opts.textK -- ("clear" puts it back)
	end
	local ui = {
		phone = phone, scale = s, minT = if touch then math.ceil(44 / s) else 0, tablet = opts.tablet == true, tabletK = if opts.tablet then 1.5 else 1,
		input = if touch then "Touch" else "Keyboard", mode = "HUD", profile = { settings = { races = opts.racesOff ~= true } },
		root = proot, screen = proot, register = function(b, fn) b.Activated:Connect(fn) end,
		_t = function(self, h) return math.max(h, self.minT) end,
	}
	local kit = load("StarterPlayer/StarterPlayerScripts/UI/RaceKit", "RaceKit")
	if opts.hidden then
		-- (before the other modules load: a layer is switched off in the same step it is made, so it never draws)
		local layer = kit.layer
		kit.layer = function(...)
			local root = layer(...)
			local g = root and root.Parent
			if g and g:IsA("ScreenGui") then
				g.Enabled = false
			end
			return root
		end
	end
	local cfg = load("ReplicatedStorage/Shared/Race/RaceUIConfig", "RaceUIConfig")
	local rc = load("StarterPlayer/StarterPlayerScripts/Controllers/RaceController", "RaceController")
	local alerts = load("StarterPlayer/StarterPlayerScripts/UI/RaceAlerts", "RaceAlerts")
	local moments = load("StarterPlayer/StarterPlayerScripts/UI/RaceMoments", "RaceMoments")
	local hud = load("StarterPlayer/StarterPlayerScripts/UI/RaceHud", "RaceHud")
	G.rc, G.kit, G.alerts, G.moments, G.hud = rc, kit, alerts, moments, hud
	kit.debugUI, kit.debugGui, kit.debugRC, kit.muted = ui, CoreGui, rc, true
	local out = { screen = tostring(abs), phone = phone, scale = string.format("%.3f", s) }
	if type(opts.atlas) == "string" then
		cfg.TrackShots.atlas = opts.atlas
	end
	if opts.atlasFile then
		local content, err = atlasFromFile()
		kit.debugAtlas = content
		out.atlas = if content then "upload/trackshots.b64 (EditableImage)" else ("no atlas file: " .. tostring(err))
	end
	local now = workspace:GetServerTimeNow()
	rc.debugAttrs = attrs
	rc.debugState = { NextAt = now + (opts.nextIn or 412), NextTrack = opts.nextTrack or "SkyHalo" }
	rc.debugTracks = fakeTracks(if opts.tracks then opts.tracks else 15)
	rc.debugFriends = {}
	rc.debugPlayers = {}
	for _, p in FAKE_PEOPLE do
		rc.debugFriends[p[1]] = p[3]
		local pa = {}
		table.insert(rc.debugPlayers, { UserId = p[1], DisplayName = p[2], Name = p[2], GetAttribute = function(_, k) return pa[k] end })
		if p[1] == 4 then
			pa.RaceState = "Racing"
		elseif p[1] == 3 then
			pa.RaceInvites = false -- (race invites off in her settings)
		end
	end
	table.insert(rc.debugPlayers, { UserId = myId, DisplayName = "You", Name = "You", GetAttribute = function(_, k) return attrs[k] end })
	rc.debugUI = { RaceKit = kit, RaceAlerts = alerts, RaceMoments = moments, RaceHud = hud, UIController = ui }
	-- the boards (third pass) and my bests
	local boardMode = if what == "boardsEmpty" or what == "boardEmpty" or what == "nextEmpty" then "empty" elseif what == "boardMe" then "me" else nil
	rc.debugBoards = fakeBoards(myId, boardMode)
	local bests = {}
	if boardMode ~= "empty" then
		for i, d in NAMES do
			local b = rc.debugBoards[d[1]]
			local rec = rc.debugBoards["*"].tracks[d[1]]
			if rec and rec.userId == myId then
				bests[d[1]] = rec.ms
			elseif b and b.me and b.me.ms and (i <= 3 or i == 5 or i == 7 or i == 9 or i == 13) then
				bests[d[1]] = b.me.ms
			end
		end
	end
	ui.profile.raceBest = bests
	local cam = { calls = {} }
	cam.snapForward = function(s)
		table.insert(cam.calls, s)
	end
	rc.debugCamera = cam
	G.camera = cam
	table.clear(attrs)
	rc.state.lobby, rc.state.invites, rc.state.finish, rc.state.goAt = nil, {}, nil, nil
	rc.state.joinWant, rc.state.joinNo = nil, nil
	rc.debugNow = nil
	moments.debugHold = opts.stay == true
	if opts.freezeAfter then
		-- the clock stops after this many seconds (a still frame for a screenshot); "clear" or the next call restarts it
		task.delay(opts.freezeAfter, function()
			if G.rc == rc then
				rc.debugNow = workspace:GetServerTimeNow()
			end
		end)
	end

	local panels = {
		panel = "menu", panelInvite = "menu", panelOff = "menu", panelJoined = "menu", panelRacing = "menu", panelLobby = "menu",
		next = "next", nextEmpty = "next", nextJoined = "next", nextRefused = "next", nextLater = "next",
		pick = "pick", pickChange = "pick", invite = "invite", lobby = "lobby", lobbyMember = "lobby",
		boards = "boards", boardsEmpty = "boards", board = "board", boardMe = "board", boardEmpty = "board",
	}
	if panels[what] then
		if what == "panelInvite" then
			rc.state.invites.L7 = { id = "L7", from = 156, track = "CityCoast", expires = now + 14 }
		elseif what == "panelJoined" or what == "nextJoined" then
			attrs.RaceJoined = rc.debugState.NextAt -- (the server's: the slot I'm in)
		elseif what == "nextLater" then
			attrs.RaceJoined = rc.debugState.NextAt + 900 -- (a join after the next one's count-in had begun)
		elseif what == "nextRefused" then
			rc.inject("joinNo", { why = opts.why or "chase" })
		elseif what == "panelRacing" then
			attrs.RaceState = "Racing"
		elseif what == "panelOff" then
			ui.profile.settings.races = false
		end
		if what == "lobby" or what == "lobbyMember" or what == "invite" or what == "pickChange" or what == "panelLobby" then
			attrs.RaceState = "Lobby"
			local host = if what == "lobbyMember" then 261 else myId
			local others = if host == myId then { 261, 5 } else { myId, 5 }
			rc.state.lobby = { id = "L1", host = host, track = opts.lobbyTrack or "SkyLoop", members = { host, others[1], others[2] }, invited = { 1 }, max = 8 }
		end
		local PanelHost = load("StarterPlayer/StarterPlayerScripts/UI/PanelHost", "PanelHost")
		local RacesPanel = load("StarterPlayer/StarterPlayerScripts/UI/RacesPanel", "RacesPanel")
		local p = RacesPanel.new(ui)
		local view = panels[what]
		if what == "pickChange" then
			p.changing = true
		end
		if opts.picked then
			p.picked = opts.picked
		end
		if view == "board" then
			p.boardTrack = opts.board or "SkyLoop"
		end
		if p.show and (view ~= "menu" or what == "panelLobby") then
			p:show(view)
		end
		out.view = p.view
		G.panel = p
		local _ = PanelHost
		task.wait(0.15)
		-- the INVITE list: each row's state (INVITE button or its tag), in list order; opts.scrollList shows its end
		local plist = p.shell.panel:FindFirstChild("Players", true)
		if plist and plist:IsA("ScrollingFrame") then
			local states = {}
			for _, r in plist:GetChildren() do
				if r:IsA("Frame") then
					local st = r:FindFirstChild("State")
					local word = st and st:FindFirstChild("Word")
					local nameL = r:FindFirstChild("Name", true)
					table.insert(states, (if nameL and nameL:IsA("TextLabel") then nameL.Text else r.Name) .. "=" .. (if word then word.Text elseif r:FindFirstChild("Invite") then "INVITE" else "?"))
				end
			end
			out.rows = table.concat(states, ", ")
			local allBtn = p.shell.panel:FindFirstChild("InviteAll", true)
			out.inviteAllDisabled = allBtn and allBtn:GetAttribute("Disabled")
			if opts.scrollList then
				plist.CanvasPosition = Vector2.new(0, math.max(0, plist.AbsoluteCanvasSize.Y - plist.AbsoluteWindowSize.Y))
				task.wait()
			end
		end
		out.panel = rect(p.shell.panel)
		out.panelUnits = string.format("%d x %d units (root %d x %d)", p.shell.panel.Size.X.Offset, p.shell.panel.Size.Y.Offset, proot.Size.X.Offset, proot.Size.Y.Offset)
		out.textOver = overflow(p.shell.panel)
		-- anything poking out of the panel
		local pp, ps = p.shell.panel.AbsolutePosition, p.shell.panel.AbsoluteSize
		local outside = {}
		for _, d in p.shell.panel:GetDescendants() do
			local inList = d:FindFirstAncestor("Players") ~= nil -- (the player list scrolls: rows below it are clipped, not out)
			if d:IsA("GuiObject") and d.Visible and d.AbsoluteSize.X > 2 and d.Name ~= "Shadow" and d.Name ~= "Focus" and not inList then
				local a, b = d.AbsolutePosition, d.AbsolutePosition + d.AbsoluteSize
				if a.X < pp.X - 2 or a.Y < pp.Y - 2 or b.X > pp.X + ps.X + 2 or b.Y > pp.Y + ps.Y + 6 then
					table.insert(outside, d:GetFullName():sub(-60))
				end
			end
		end
		out.outside = outside
		-- the smallest touch target (px) among the panel's buttons
		local minBtn = math.huge
		for _, d in p.shell.panel:GetDescendants() do
			if d:IsA("GuiButton") and d.Visible and d.AbsoluteSize.X > 2 then
				minBtn = math.min(minBtn, d.AbsoluteSize.X, d.AbsoluteSize.Y)
			end
		end
		out.minButtonPx = minBtn
		-- the NEXT RACE record box against the JOIN / LEAVE button or the refusal (px between them: < 0 = overlapping)
		local recBox = p.shell.panel:FindFirstChild("Record", true)
		local skipBtn = p.shell.panel:FindFirstChild("Join", true) or p.shell.panel:FindFirstChild("Leave", true) or p.shell.panel:FindFirstChild("Refused", true)
		if recBox and skipBtn and recBox:IsA("GuiObject") and skipBtn:IsA("GuiObject") then
			out.recordAboveSkipPx = math.floor(skipBtn.AbsolutePosition.Y - (recBox.AbsolutePosition.Y + recBox.AbsoluteSize.Y) + 0.5)
		end
	elseif what == "alerts" then
		if opts.joined then
			attrs.RaceJoined = now + 27
		end
		if opts.why then
			rc.inject("joinNo", { why = opts.why })
		end
		alerts.soon({ at = now + 27, track = "SkyHalo", joined = opts.joined == true })
		alerts.invite({ id = "L2", from = 156, track = "CityCoast", expires = now + 18 })
		alerts.invite({ id = "L3", from = 261, track = "SkySpiral", expires = now + 6 })
		task.wait(0.4)
		local st = alerts.debugStack()
		out.stack = rect(st)
		out.cards = {}
		for _, c in st:GetChildren() do
			if c:IsA("Frame") then
				table.insert(out.cards, c.Name .. " " .. rect(c))
			end
		end
		out.textOver = overflow(st)
	elseif what == "cameraCheck" then
		-- RaceController's race-start camera calls ("grid" then "go"), with the HUD and the moments stubbed out (nothing drawn)
		local noop2 = function() end
		rc.debugUI.RaceHud = { show = noop2, checkpoint = noop2, respawn = noop2, finished = noop2 }
		rc.debugUI.RaceMoments = { grid = noop2, go = noop2, count = noop2, close = noop2, finish = noop2, closeUnlessResults = noop2 }
		rc.inject("grid", { id = "L1", track = "SkyLoop", slot = 1, goAt = now + 2.5, racers = { myId } })
		local afterGrid = #cam.calls
		rc.inject("go", { id = "L1", at = now + 2.5 })
		out.camera = cam.calls
		out.cameraAfterGrid = afterGrid
	elseif what == "count" then
		moments.count({ id = "L1", track = "SkyLoop", at = now + (opts.at or 3.4) })
		task.wait(0.2)
		out.count = rect(moments.debugHolders().count)
		out.textOver = overflow(moments.debugHolders().count)
	elseif what == "lights" or what == "go" then
		moments.grid({ id = "L1", track = "SkyLoop", slot = 1, goAt = now + (if what == "go" then 0.05 else (opts.hold or 2.5)), racers = { myId } })
		task.wait(if what == "go" then 0.4 else (opts.wait or 1.0))
		out.lights = rect(moments.debugHolders().lights)
		out.textOver = overflow(moments.debugHolders().lights)
	elseif what == "hud" or what == "hudBehind" or what == "respawn" then
		local f = Instance.new("Folder")
		CHS:SetWaypoint("Before race UI preview")
		f.Name = "RacePreview_ui"
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency = true, false, false, false, 1
		part.Size = Vector3.one
		part.CFrame = CFrame.new()
		part.Parent = f
		f.Parent = workspace
		CHS:SetWaypoint("Race UI preview")
		hud.debugAttachParent = part
		local cam = workspace.CurrentCamera
		local base = if what == "hudBehind" then cam.CFrame * CFrame.new(-60, -10, 200) else cam.CFrame * CFrame.new(0, -30, -160)
		rc.debugTracks = fakeTracks(15, base)
		-- (opts.finished: the race over for me: no next checkpoint, so no 3D marker or edge chevron: safe with hidden = true)
		attrs.RaceState, attrs.RaceTrack, attrs.RaceNext, attrs.RaceLap = if opts.finished then "Finished" else "Racing", "SkyLoop", opts.next or 4, opts.lap or 1
		attrs.RacePos, attrs.RaceCount, attrs.RaceStartAt = opts.pos or 2, opts.count or 5, now - 72.4
		rc.state.goAt = now - 72.4
		hud.show(true)
		hud.debugStep()
		task.wait(0.15)
		hud.debugStep()
		if what == "respawn" then
			hud.respawn({ reason = "fell" })
		end
		local parts = hud.debugParts()
		out.panel = parts and rect(parts.p.panel)
		out.edge = parts and parts.edge.holder.Visible and rect(parts.edge.holder) or "hidden"
		out.marker = parts and (parts.marker.bb.Enabled and tostring(parts.marker.bb.AbsoluteSize) or "off")
		out.textOver = overflow(parts and parts.p.panel)
	elseif what == "finishBest" or what == "finishRecord" then
		-- (through RaceController: its "finish" handling marks the new best and reads the track from RaceTrack)
		attrs.RaceState, attrs.RaceTrack = "Finished", "SkyLoop"
		if what == "finishRecord" then
			rc.inject("finish", { pos = 1, time = 81.2, cash = 1500, ms = 81204, best = true, prev = 82990, rank = 1, record = true })
		else
			rc.inject("finish", { pos = 2, time = 83.42, cash = 1130, ms = 83418, best = true, prev = 84230, rank = 4, record = false })
		end
		task.wait(0.5)
		out.finish = rect(moments.debugHolders().finish)
		out.textOver = overflow(moments.debugHolders().finish)
		out.best = rc.best("SkyLoop")
	elseif what == "finish" or what == "finish3" then
		attrs.RaceState = "Finished"
		moments.finish({ pos = if what == "finish3" then 3 else 1, time = 83.42, cash = 1250 })
		task.wait(0.5)
		out.finish = rect(moments.debugHolders().finish)
		out.textOver = overflow(moments.debugHolders().finish)
	elseif what == "payout" then
		-- back home: the winnings fly into a stand-in of the HUD's cash bar (bottom left, as the HUD's); moments.debugPayout
		-- stands in for the HUD's held credit. Rects at the start, mid-hold and after landing; released = the HUD let it go.
		local fg = Instance.new("ScreenGui")
		fg.Name = "RacePreview_FakeHud"
		fg.DisplayOrder = 50
		fg.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
		fg.Parent = CoreGui
		local froot = Instance.new("Frame")
		froot.Name = "Root"
		froot.BackgroundTransparency = 1
		froot.Size = proot.Size
		froot.Parent = fg
		local fsc = Instance.new("UIScale")
		fsc.Scale = s
		fsc.Parent = froot
		local barH = if phone then 28 else 46
		local fbar = Instance.new("Frame")
		fbar.Name = "CashBar"
		fbar.AnchorPoint = Vector2.new(0, 1)
		fbar.Position = UDim2.new(0, if phone then 4 else 20, 1, -(if phone then 4 else 20))
		fbar.Size = UDim2.fromOffset(if phone then 150 else 290, barH)
		fbar.BackgroundColor3 = Color3.fromRGB(28, 31, 36)
		fbar.BackgroundTransparency = if opts.hidden then 1 else 0.25
		fbar.Parent = froot
		local famt = Instance.new("TextLabel")
		famt.Name = "Amount"
		famt.BackgroundTransparency = 1
		famt.AnchorPoint = Vector2.new(0, 0.5)
		famt.Position = UDim2.new(0, math.floor(barH * 0.95), 0.5, 0)
		famt.Size = UDim2.fromOffset((if phone then 150 else 290) - math.floor(barH * 0.95) - barH, math.floor(barH * 0.7))
		famt.Text = "48,250"
		famt.TextSize = if phone then 14 else 24
		famt.Font = Enum.Font.GothamBlack
		famt.TextColor3 = Color3.fromRGB(105, 222, 120)
		famt.TextTransparency = if opts.hidden then 1 else 0
		famt.TextXAlignment = Enum.TextXAlignment.Left
		famt.Parent = fbar
		G.fakeHud = fg
		ui.hud = { root = froot, cashBar = fbar, cashValue = famt, cashDrawnW = if phone then 52 else 86 }
		moments.debugPayout = { amount = opts.amount or 1500, released = 0 }
		local cfgT = cfg.Time
		moments.payout()
		task.wait(cfgT.PayoutDelay + 0.4)
		local h = moments.debugHolders().payout
		out.atStart = rect(h and h:FindFirstChild("Money"))
		out.textOver = overflow(h)
		task.wait(cfgT.PayoutHold - 0.4 + cfgT.PayoutFly * 0.5)
		local h2 = moments.debugHolders().payout
		out.midFlight = rect(h2 and h2:FindFirstChild("Money"))
		task.wait(cfgT.PayoutFly * 0.5 + 0.15)
		out.released = moments.debugPayout.released
		out.payoutGone = moments.debugHolders().payout == nil
		out.barCentre = string.format("(%d, %d)", fbar.AbsolutePosition.X + fbar.AbsoluteSize.X / 2, fbar.AbsolutePosition.Y + fbar.AbsoluteSize.Y / 2)
		out.amountAt = string.format("(%d, %d)", famt.AbsolutePosition.X + (ui.hud.cashDrawnW * s) / 2, famt.AbsolutePosition.Y + famt.AbsoluteSize.Y / 2)
		local flash = moments.debugHolders().payout == nil and kit.layer("RoadsterRace", 51):FindFirstChild("PayoutFlash")
		out.flash = if flash then rect(flash) else "gone"
		out.played = table.concat(kit.played, " ")
	elseif what == "results" then
		moments.results({ id = "L1", track = "SkyLoop", rows = {
			{ userId = 156, name = "builderman", pos = 1, time = 81.2, cash = 1500, best = true },
			{ userId = myId, name = "You", pos = 2, time = 83.42, cash = 1130, best = true },
			{ userId = 261, name = "Shedletsky", pos = 3, time = 90.05, cash = 900 },
			{ userId = 5, name = "Nova", pos = 4, time = 97.6, cash = 750 },
			{ userId = 6, name = "Drift King with a long name", pos = 5, time = 101.3, cash = 630 },
			{ userId = 3, name = "Jane", dnf = true, cash = 0 },
		} })
		task.wait(0.5)
		out.results = rect(moments.debugHolders().results)
		out.textOver = overflow(moments.debugHolders().results)
	end
	-- pops: the edit view doesn't finish the entrance tweens, so every pop scale is set to where its tween ends (1) for the
	-- picture (not the layers' own UIScale, bigText's "Size", the panel's "Fit")
	for _, gname in { "RoadsterRace", "RoadsterRaceEdge" } do
		local g = CoreGui:FindFirstChild(gname)
		if g then
			for _, d in g:GetDescendants() do
				if d:IsA("UIScale") and d.Name ~= "Size" and d.Name ~= "Fit" and not (d.Parent and d.Parent.Name == "Root" and d.Parent.Parent == g) then
					d.Scale = 1
				end
			end
		end
	end
	out.sounds = table.concat(kit.played, ", ")
	out.sent = table.concat(rc.sent, " | ")
	return out
end
