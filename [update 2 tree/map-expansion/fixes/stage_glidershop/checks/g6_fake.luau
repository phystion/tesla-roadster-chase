--!nocheck
-- fixes/stage_glidershop/checks/g6_fake.luau (G6 2026-11-28): fixes/stage_v5/checks/v5_u_fake.luau carried over with ONE change: the
-- modules' CFrame is Lune's with Roblox's CFrame.lookAt (Lune's looks AWAY from the target; tools/g2_check.luau and
-- fixes/stage_a2/checks/a2_host.luau replace it the same way). What follows is v5_u_fake's own text.
-- fixes/stage_v5/checks/v5_u_fake.luau (V5 2026-11-28, job U): fixes/stage_a2/checks/a2_fake.luau carried over, plus Model
-- methods (PivotTo / GetPivot / ScaleTo / GetBoundingBox, recorded, no geometry engine), GetGuiObjectsAtPosition (nothing),
-- ScrollingFrame's AbsoluteWindowSize (via the read hook) and the services' extra calls job U's files make. What follows is a2's header:
-- fixes/stage_a2/checks/a2_fake.luau (RING RUN 2026-11-27, contract A2b "C"; Lune 0.10.5): a small stand-in for Roblox's GUI
-- side, enough to RUN the game's own UI modules (UI/AdminEventBar, UI/AdminRunResults, UI/AdminAbusePanel, UI/SkydiveHud and
-- what they require) off the engine and dump what they build. NOT Roblox: no layout engine (Absolute* are what a check sets),
-- no rendering, no tweens played (TweenService records them), no events fired unless a check fires them.
--   local F = require("./a2_fake")
--   local W = F.world({ files = { [DataModel path] = disk path }, screen = Vector2 })   a fresh DataModel; W.require(path)
--   F.dump(instance) -> string                                   every instance under it: class, name, every property SET
-- Datatypes are Lune's (@lune/roblox): Vector2 / Vector3 / CFrame / Color3 / UDim / UDim2 / ColorSequence / NumberSequence /
-- Enum (a member Lune's database lacks reads as a token of its own, so BorderStrokePosition etc. never throw).
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local CFX = (function()
	local CF = roblox.CFrame
	local function lookAt(at, target, up)
		local look = (target - at).Unit
		local right = look:Cross(up or roblox.Vector3.new(0, 1, 0))
		if right.Magnitude < 1e-6 then
			right = look:Cross(roblox.Vector3.new(0, 0, 1))
		end
		right = right.Unit
		return CF.fromMatrix(at, right, right:Cross(look), -look)
	end
	return setmetatable({ lookAt = lookAt, identity = CF.new() }, { __index = CF })
end)()

local F = {}

local function sortedKeys(t)
	local out = {}
	for k in t do
		table.insert(out, k)
	end
	table.sort(out, function(a, b)
		return tostring(a) < tostring(b)
	end)
	return out
end

-- Enum: Lune's, missing members as tokens
local tokens = {}
local function token(name)
	if not tokens[name] then
		tokens[name] = setmetatable({ __enumToken = name, Name = string.match(name, "[^%.]+$") }, { __tostring = function() return "<" .. name .. ">" end })
	end
	return tokens[name]
end
local EnumProxy = setmetatable({}, {
	__index = function(_, kind)
		local okK, e = pcall(function()
			return roblox.Enum[kind]
		end)
		return setmetatable({}, {
			__index = function(_, item)
				if okK and e then
					local okI, v = pcall(function()
						return e[item]
					end)
					if okI and v ~= nil then
						return v
					end
				end
				return token("Enum." .. kind .. "." .. item)
			end,
		})
	end,
})
F.Enum = EnumProxy

---------------------------------------------------------------------------------------------------------------------
-- Instances
---------------------------------------------------------------------------------------------------------------------
local IS = {
	GuiObject = { Frame = true, TextLabel = true, TextButton = true, TextBox = true, ImageLabel = true, ImageButton = true, ViewportFrame = true, ScrollingFrame = true, CanvasGroup = true },
	GuiButton = { TextButton = true, ImageButton = true },
	LayerCollector = { ScreenGui = true, SurfaceGui = true, BillboardGui = true },
	GuiBase2d = { Frame = true, TextLabel = true, TextButton = true, TextBox = true, ImageLabel = true, ImageButton = true, ViewportFrame = true, ScrollingFrame = true, ScreenGui = true, SurfaceGui = true, BillboardGui = true, CanvasGroup = true },
	UIComponent = { UICorner = true, UIStroke = true, UIGradient = true, UIListLayout = true, UIPadding = true, UIScale = true, UIAspectRatioConstraint = true, UITextSizeConstraint = true, UISizeConstraint = true },
	BasePart = { Part = true, MeshPart = true, WedgePart = true },
	LuaSourceContainer = { ModuleScript = true, LocalScript = true, Script = true },
}
local EVENTS = {
	Activated = true, MouseButton1Down = true, MouseButton1Up = true, MouseButton1Click = true, MouseEnter = true, MouseLeave = true,
	InputBegan = true, InputChanged = true, InputEnded = true, FocusLost = true, Changed = true, ChildAdded = true, ChildRemoved = true,
	DescendantAdded = true, DescendantRemoving = true, AncestryChanged = true, SelectionGained = true, SelectionLost = true, Destroying = true,
	CharacterAdded = true, CharacterRemoving = true, Died = true, Touched = true,
}
local DEFAULTS = {
	Visible = true, Enabled = true, BackgroundTransparency = 0, Transparency = 0, TextTransparency = 0, ImageTransparency = 0,
	ZIndex = 1, LayoutOrder = 0, Rotation = 0, Scale = 1, Text = "", Image = "", TextSize = 14, Thickness = 1, TextStrokeTransparency = 1,
	ClipsDescendants = false, AutoButtonColor = true, Selectable = true, Active = false,
}
local Signal = {}
Signal.__index = Signal
function Signal.new()
	return setmetatable({ fns = {} }, Signal)
end
function Signal:Connect(fn)
	table.insert(self.fns, fn)
	local s = self
	return { Connected = true, Disconnect = function()
		local i = table.find(s.fns, fn)
		if i then
			table.remove(s.fns, i)
		end
	end }
end
function Signal:Once(fn)
	return self:Connect(fn)
end
function Signal:Fire(...)
	for _, fn in table.clone(self.fns) do
		fn(...)
	end
end
function Signal:Wait()
	return nil
end
F.Signal = Signal

local InstanceMT = {}
local methods = {}
local function isA(class, want)
	if class == want or want == "Instance" then
		return true
	end
	local set = IS[want]
	return set ~= nil and set[class] == true
end
InstanceMT.__index = function(self, k)
	local raw = rawget(self, "_p")
	if k == "Parent" then
		return rawget(self, "_parent")
	elseif k == "Name" then
		return raw.Name or rawget(self, "_class")
	elseif k == "ClassName" then
		return rawget(self, "_class")
	end
	if methods[k] then
		return methods[k]
	end
	local v = raw[k]
	if v ~= nil then
		return v
	end
	if EVENTS[k] then
		local sigs = rawget(self, "_sig")
		sigs[k] = sigs[k] or Signal.new()
		return sigs[k]
	end
	-- a child by name (Roblox lets `a.B` find a child)
	for _, c in rawget(self, "_kids") do
		if c.Name == k then
			return c
		end
	end
	local d = DEFAULTS[k]
	if d ~= nil then
		return d
	end
	local hook = rawget(self, "_world") and rawget(self, "_world").read
	if hook then
		local hv = hook(self, k)
		if hv ~= nil then
			return hv
		end
	end
	return nil
end
InstanceMT.__newindex = function(self, k, v)
	if k == "Parent" then
		local old = rawget(self, "_parent")
		if old == v then
			return
		end
		if old then
			local kids = rawget(old, "_kids")
			local i = table.find(kids, self)
			if i then
				table.remove(kids, i)
			end
		end
		rawset(self, "_parent", v)
		if v then
			table.insert(rawget(v, "_kids"), self)
		end
		return
	end
	rawget(self, "_p")[k] = v
	local order = rawget(self, "_order")
	if not order[k] then
		order[k] = true
	end
end
InstanceMT.__tostring = function(self)
	return self.Name
end

local worldNow = nil
function F.new(class, world)
	local o = setmetatable({ _class = class, _p = {}, _order = {}, _kids = {}, _sig = {}, _attrs = {}, _parent = nil, _world = world or worldNow }, InstanceMT)
	return o
end
function methods:IsA(c)
	return isA(rawget(self, "_class"), c)
end
function methods:GetChildren()
	return table.clone(rawget(self, "_kids"))
end
function methods:GetDescendants()
	local out = {}
	local function walk(o)
		for _, c in rawget(o, "_kids") do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function methods:FindFirstChild(name, recursive)
	for _, c in rawget(self, "_kids") do
		if c.Name == name then
			return c
		end
	end
	if recursive then
		for _, c in rawget(self, "_kids") do
			local f = c:FindFirstChild(name, true)
			if f then
				return f
			end
		end
	end
	return nil
end
function methods:WaitForChild(name)
	return self:FindFirstChild(name)
end
function methods:FindFirstChildOfClass(cl)
	for _, c in rawget(self, "_kids") do
		if rawget(c, "_class") == cl then
			return c
		end
	end
	return nil
end
function methods:FindFirstChildWhichIsA(cl)
	for _, c in rawget(self, "_kids") do
		if c:IsA(cl) then
			return c
		end
	end
	return nil
end
function methods:FindFirstAncestorOfClass(cl)
	local p = rawget(self, "_parent")
	while p do
		if rawget(p, "_class") == cl then
			return p
		end
		p = rawget(p, "_parent")
	end
	return nil
end
function methods:IsDescendantOf(a)
	local p = rawget(self, "_parent")
	while p do
		if p == a then
			return true
		end
		p = rawget(p, "_parent")
	end
	return false
end
function methods:Destroy()
	self.Parent = nil
	rawset(self, "_destroyed", true)
	for _, c in table.clone(rawget(self, "_kids")) do
		c:Destroy()
	end
end
function methods:ClearAllChildren()
	for _, c in table.clone(rawget(self, "_kids")) do
		c:Destroy()
	end
end
function methods:SetAttribute(k, v)
	rawget(self, "_attrs")[k] = v
	local s = rawget(self, "_sig")["attr:" .. k]
	if s then
		s:Fire()
	end
end
function methods:GetAttribute(k)
	return rawget(self, "_attrs")[k]
end
function methods:GetAttributes()
	return table.clone(rawget(self, "_attrs"))
end
function methods:GetAttributeChangedSignal(k)
	local sigs = rawget(self, "_sig")
	sigs["attr:" .. k] = sigs["attr:" .. k] or Signal.new()
	return sigs["attr:" .. k]
end
function methods:GetPropertyChangedSignal(k)
	local sigs = rawget(self, "_sig")
	sigs["prop:" .. k] = sigs["prop:" .. k] or Signal.new()
	return sigs["prop:" .. k]
end
function methods:Clone()
	local c = F.new(rawget(self, "_class"), rawget(self, "_world"))
	for k, v in rawget(self, "_p") do
		c[k] = v
	end
	for _, k in rawget(self, "_kids") do
		k:Clone().Parent = c
	end
	return c
end
function methods:GetFullName()
	local parts = {}
	local o = self
	while o do
		table.insert(parts, 1, o.Name)
		o = rawget(o, "_parent")
	end
	return table.concat(parts, ".")
end
-- (V5 2026-11-28) Models: a pivot and a scale recorded; the bounding box from the parts' CFrames and Sizes (axis-aligned)
function methods:GetPivot()
	return rawget(self, "_p").WorldPivot or roblox.CFrame.new()
end
function methods:PivotTo(cf)
	local old = self:GetPivot()
	local delta = cf * old:Inverse()
	for _, d in self:GetDescendants() do
		local dp = rawget(d, "_p")
		if dp.CFrame then
			dp.CFrame = delta * dp.CFrame
		end
	end
	rawget(self, "_p").WorldPivot = cf
end
function methods:ScaleTo(k)
	rawget(self, "_p").Scale = k
end
function methods:GetScale()
	return rawget(self, "_p").Scale or 1
end
function methods:GetBoundingBox()
	local lo, hi
	for _, d in self:GetDescendants() do
		local dp = rawget(d, "_p")
		if dp.CFrame and dp.Size and typeof(dp.Size) ~= "UDim2" then
			local h = dp.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = dp.CFrame:PointToWorldSpace(roblox.Vector3.new(h.X * sx, h.Y * sy, h.Z * sz))
						lo = if lo then lo:Min(p) else p
						hi = if hi then hi:Max(p) else p
					end
				end
			end
		end
	end
	if not lo then
		return roblox.CFrame.new(), roblox.Vector3.new(0, 0, 0)
	end
	return roblox.CFrame.new((lo + hi) / 2), hi - lo
end
function methods:GetGuiObjectsAtPosition()
	return {}
end
F.isInstance = function(v)
	return type(v) == "table" and getmetatable(v) == InstanceMT
end

---------------------------------------------------------------------------------------------------------------------
-- A dump: every instance, its class, name and every property set (sorted), values as text
---------------------------------------------------------------------------------------------------------------------
local function valueText(v)
	if F.isInstance(v) then
		return "@" .. v:GetFullName()
	end
	local t = type(v)
	if t == "number" then
		return string.format("%.6g", v)
	elseif t == "table" and v.__enumToken then
		return v.__enumToken
	elseif t == "function" then
		return "<function>"
	elseif t == "table" then
		return "<table>"
	end
	return tostring(v)
end
F.valueText = valueText
function F.dump(root, skip)
	local lines = {}
	local function walk(o, depth)
		if skip and skip(o) then
			return
		end
		local props = {}
		for _, k in sortedKeys(rawget(o, "_p")) do
			table.insert(props, k .. "=" .. valueText(rawget(o, "_p")[k]))
		end
		local attrs = {}
		for _, k in sortedKeys(rawget(o, "_attrs")) do
			table.insert(attrs, "@" .. k .. "=" .. valueText(rawget(o, "_attrs")[k]))
		end
		table.insert(lines, string.rep(" ", depth) .. rawget(o, "_class") .. " " .. o.Name .. " {" .. table.concat(props, "; ") .. (if #attrs > 0 then " | " .. table.concat(attrs, "; ") else "") .. "}")
		for _, c in rawget(o, "_kids") do
			walk(c, depth + 1)
		end
	end
	walk(root, 0)
	return table.concat(lines, "\n"), #lines
end

---------------------------------------------------------------------------------------------------------------------
-- A world: services, the module tree (DataModel paths -> files on disk), require
---------------------------------------------------------------------------------------------------------------------
-- opts = { files = { ["ReplicatedStorage.Shared.Config"] = "C:/.../Config.lua", ... }, screen = Vector2, now = number,
--          touch = boolean, lastInput = Enum.UserInputType? }
function F.world(opts)
	local W = { now = opts.now or 1000, tweens = {}, delays = {}, binds = {}, sent = {}, modules = {}, spawned = setmetatable({}, { __mode = "k" }) }
	worldNow = W
	local function inst(class, name, parent)
		local o = F.new(class, W)
		if name then
			o.Name = name
		end
		if parent then
			o.Parent = parent
		end
		return o
	end
	W.inst = inst
	local game = inst("DataModel", "game")
	W.game = game
	local RS = inst("ReplicatedStorage", "ReplicatedStorage", game)
	local Players = inst("Players", "Players", game)
	local workspaceO = inst("Workspace", "Workspace", game)
	W.workspace = workspaceO
	local camera = inst("Camera", "Camera", workspaceO)
	rawget(camera, "_p").ViewportSize = opts.screen or roblox.Vector2.new(1280, 720)
	rawget(workspaceO, "_p").CurrentCamera = camera
	rawset(workspaceO, "GetServerTimeNow", nil)
	local player = inst("Player", "Tester", Players)
	rawget(player, "_p").UserId = 1001
	rawget(Players, "_p").LocalPlayer = player
	W.player = player
	local pg = inst("PlayerGui", "PlayerGui", player)
	W.playerGui = pg
	local ps = inst("PlayerScripts", "PlayerScripts", player)
	-- the module tree
	for path, file in opts.files or {} do
		local parts = string.split(path, ".")
		local o = game
		for i = 1, #parts do
			local nm = parts[i]
			local c = o:FindFirstChild(nm)
			if not c then
				local root = if i == 1 then (game:FindFirstChild(nm)) else nil
				if root then
					c = root
				else
					c = inst(if i == #parts then "ModuleScript" else "Folder", nm, o)
				end
			end
			o = c
		end
		rawset(o, "_file", file)
	end
	-- services
	local services = {}
	services.ReplicatedStorage = RS
	services.Players = Players
	services.Workspace = workspaceO
	services.TextService = { GetTextSize = function(_, text, size, _font, _frame)
		return roblox.Vector2.new(math.floor(#tostring(text) * size * 0.62 + 0.5), math.floor(size * 1.2 + 0.5))
	end }
	services.TweenService = { Create = function(_, o, info, props)
		local tw = { o = o, props = props, info = info, Completed = Signal.new() }
		function tw:Play()
			table.insert(W.tweens, self)
		end
		function tw:Cancel() end
		function tw:Pause() end
		return tw
	end }
	services.UserInputService = {
		TouchEnabled = opts.touch == true, KeyboardEnabled = opts.touch ~= true, GamepadEnabled = false, MouseEnabled = opts.touch ~= true,
		MouseIconEnabled = true, MouseBehavior = EnumProxy.MouseBehavior.Default,
		GetLastInputType = function()
			return W.lastInput or opts.lastInput or (if opts.touch then EnumProxy.UserInputType.Touch else EnumProxy.UserInputType.Keyboard)
		end,
		GetImageForKeyCode = function()
			return "rbxasset://pad"
		end,
		GetStringForKeyCode = function(_, kc)
			return kc.Name
		end,
		GetFocusedTextBox = function()
			return nil
		end,
		InputBegan = Signal.new(), InputEnded = Signal.new(), InputChanged = Signal.new(), LastInputTypeChanged = Signal.new(),
		GamepadConnected = Signal.new(), GamepadDisconnected = Signal.new(),
	}
	services.GuiService = { IsTenFootInterface = function()
		return opts.tv == true
	end, GetGuiInset = function()
		return roblox.Vector2.new(0, opts.inset or 0), roblox.Vector2.new(0, 0)
	end, SelectedObject = nil, MenuOpened = Signal.new(), MenuClosed = Signal.new() }
	services.RunService = { Heartbeat = Signal.new(), RenderStepped = Signal.new(), Stepped = Signal.new(),
		BindToRenderStep = function(_, name, _p, fn)
			W.binds[name] = fn
		end, UnbindFromRenderStep = function(_, name)
			W.binds[name] = nil
		end, IsStudio = function()
			return false
		end, IsClient = function()
			return true
		end, IsServer = function()
			return false
		end }
	services.ContextActionService = { actions = {}, BindAction = function(self, name, fn, _touch, ...)
		self.actions[name] = { fn = fn, keys = { ... } }
	end, BindActionAtPriority = function(self, name, fn, _touch, _pri, ...)
		self.actions[name] = { fn = fn, keys = { ... } }
	end, UnbindAction = function(self, name)
		self.actions[name] = nil
	end, SetTitle = function() end, SetImage = function() end, GetButton = function()
		return nil
	end }
	services.ContentProvider = { PreloadAsync = function() end }
	services.SocialService = {}
	services.StarterGui = { GetCoreGuiEnabled = function()
		return true
	end, SetCoreGuiEnabled = function() end, SetCore = function() end }
	services.SoundService = inst("SoundService", "SoundService", game)
	services.Lighting = inst("Lighting", "Lighting", game)
	services.HttpService = { JSONEncode = function()
		return "{}"
	end, GenerateGUID = function()
		return "guid"
	end }
	W.services = services
	-- (V5) a service the checks don't model: anything read from it is a callable that returns nil and has Connect / Wait
	local stubs = {}
	function stubService(name)
		if not stubs[name] then
			local any
			any = setmetatable({}, {
				__index = function(_, k)
					if k == "Connect" or k == "Once" then
						return function()
							return { Connected = true, Disconnect = function() end }
						end
					end
					return any
				end,
				__call = function()
					return nil
				end,
			})
			stubs[name] = any
		end
		return stubs[name]
	end
	rawget(game, "_p").GetService = nil
	local gameProxy = setmetatable({}, { __index = function(_, k)
		if k == "GetService" then
			return function(_, name)
				return services[name] or stubService(name)
			end
		end
		return game[k]
	end })
	W.gameProxy = gameProxy
	local wsProxy = setmetatable({}, { __index = function(_, k)
		if k == "GetServerTimeNow" then
			return function()
				return W.now
			end
		end
		local v = workspaceO[k]
		if type(v) == "function" and methods[k] == v then
			return function(_, ...)
				return v(workspaceO, ...)
			end
		end
		return v
	end, __newindex = function(_, k, v)
		workspaceO[k] = v
	end })
	W.wsProxy = wsProxy
	-- task: spawn runs at once (with task.wait a no-op), delay is recorded
	local taskLib = {
		spawn = function(fn, ...)
			local co = coroutine.create(fn)
			W.spawned[co] = true -- (V5: its task.wait yields to W.delays; a check resumes it by running them)
			local ok, err = coroutine.resume(co, ...)
			if not ok then
				error(err)
			end
			return co
		end,
		defer = function(fn, ...)
			table.insert(W.delays, { 0, fn, { ... } })
		end,
		delay = function(t, fn, ...)
			table.insert(W.delays, { t, fn, { ... } })
		end,
		wait = function(t)
			-- (V5: in a spawned thread the wait yields: a check resumes it by running W.delays, the world's clock moved by
			-- the wait; anywhere else the clock moves and it returns at once)
			local co = coroutine.running()
			if W.spawned[co] then
				table.insert(W.delays, { t or 0, function()
					W.clock += (t or 0.03)
					local ok, err = coroutine.resume(co)
					if not ok then
						error(err)
					end
				end, {} })
				return coroutine.yield()
			end
			W.clock += (t or 0.03)
			return t or 0
		end,
		cancel = function() end,
	}
	W.task = taskLib
	local function typeofX(v)
		if F.isInstance(v) then
			return "Instance"
		end
		if type(v) == "table" and v.__enumToken then
			return "EnumItem"
		end
		return typeof(v)
	end
	local requireX
	-- os.clock is the world's own (W.clock, moved by a check)
	W.clock = 100
	local fakeOs = setmetatable({ clock = function()
		return W.clock
	end }, { __index = os })
	local function env(scriptObj)
		return {
			math = math, string = string, table = table, pairs = pairs, ipairs = ipairs, next = next, type = type, tostring = tostring,
			tonumber = tonumber, select = select, pcall = pcall, xpcall = xpcall, error = error, assert = assert, setmetatable = setmetatable,
			getmetatable = getmetatable, rawget = rawget, rawset = rawset, rawequal = rawequal, unpack = unpack, print = print, utf8 = utf8,
			bit32 = bit32, buffer = buffer, coroutine = coroutine, os = fakeOs, tick = function()
				return W.clock
			end, debug = debug, warn = function(...)
				local t = {}
				for i = 1, select("#", ...) do
					t[i] = tostring((select(i, ...)))
				end
				table.insert(W.warns, table.concat(t, " "))
			end,
			typeof = typeofX, game = gameProxy, workspace = wsProxy, script = scriptObj, require = requireX, task = taskLib,
			Instance = { new = function(class, parent)
				local o = inst(class)
				if parent then
					o.Parent = parent
				end
				return o
			end },
			Enum = EnumProxy, Vector2 = roblox.Vector2, Vector3 = roblox.Vector3, CFrame = CFX, Color3 = roblox.Color3,
			UDim = roblox.UDim, UDim2 = roblox.UDim2, ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
			NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, NumberRange = roblox.NumberRange,
			Rect = roblox.Rect, Font = roblox.Font, BrickColor = roblox.BrickColor,
			TweenInfo = { new = function(...)
				return { ... }
			end },
			DateTime = { now = function()
				return { UnixTimestampMillis = math.floor(W.now * 1000) }
			end },
		}
	end
	W.warns = {}
	requireX = function(m)
		if type(m) ~= "table" or not F.isInstance(m) then
			error("require of a non-module: " .. tostring(m))
		end
		local cached = W.modules[m]
		if cached ~= nil then
			return cached
		end
		local file = rawget(m, "_file")
		if not file then
			error("no file for " .. m:GetFullName())
		end
		local src = string.gsub(fs.readFile(file), "\r", "")
		local fn = luau.load(src, { debugName = m.Name, environment = env(m) })
		local out = fn()
		W.modules[m] = out
		return out
	end
	W.require = function(path)
		local o = game
		for _, nm in string.split(path, ".") do
			o = o:FindFirstChild(nm) or error("no " .. path)
		end
		return requireX(o)
	end
	W.find = function(path)
		local o = game
		for _, nm in string.split(path, ".") do
			o = o and o:FindFirstChild(nm)
		end
		return o
	end
	return W
end

-- the files of a src tree as DataModel paths (Shared -> ReplicatedStorage.Shared, Client/UI -> Players.Tester.PlayerScripts.UI,
-- Client/Controllers -> ...Controllers); over = { [relative path] = disk path } replaces single files (a stage's)
function F.tree(srcRoot, over, leaveOut)
	local files = {}
	local function walk(dir, dm)
		for _, name in fs.readDir(dir) do
			local p = dir .. "/" .. name
			if fs.isDir(p) then
				walk(p, dm .. "." .. name)
			elseif string.sub(name, -4) == ".lua" then
				local base = string.sub(name, 1, -5)
				if not (leaveOut and leaveOut[base]) then
					files[dm .. "." .. base] = p
				end
			end
		end
	end
	walk(srcRoot .. "Shared", "ReplicatedStorage.Shared")
	walk(srcRoot .. "Client/UI", "Players.Tester.PlayerScripts.UI")
	walk(srcRoot .. "Client/Controllers", "Players.Tester.PlayerScripts.Controllers")
	for rel, disk in over or {} do
		local dm
		if string.sub(rel, 1, 7) == "Shared/" then
			dm = "ReplicatedStorage.Shared." .. string.gsub(string.sub(rel, 8, -5), "/", ".")
		elseif string.sub(rel, 1, 10) == "Client/UI/" then
			dm = "Players.Tester.PlayerScripts.UI." .. string.sub(rel, 11, -5)
		elseif string.sub(rel, 1, 19) == "Client/Controllers/" then
			dm = "Players.Tester.PlayerScripts.Controllers." .. string.sub(rel, 20, -5)
		end
		if dm then
			files[dm] = disk
		end
	end
	return files
end

return F
