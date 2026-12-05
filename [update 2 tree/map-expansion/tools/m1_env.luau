-- m1_env.luau (contract M1, 2026-11-23): stand-ins for the Roblox things the map scripts touch, so the REAL modules
-- (UI/UIKit, UI/MapIcons, UI/MapMarkers, UI/MinimapPOI, UI/Minimap, UI/WorldMap, Shared/BankHeist, Shared/Activities,
-- UI/MapData) run under Lune with no Studio. Instances are plain tables (properties, children, attributes, signals,
-- AbsoluteSize / AbsolutePosition worked out from Size / Position / AnchorPoint / UIScale); the datatypes are Lune's own
-- (@lune/roblox: Vector3, UDim2, Color3 ...). Tweens never play (as in Studio's edit mode); task.delay never runs;
-- task.defer / task.spawn run at once.
--   local Env = require("./m1_env")
--   local E = Env.new({ root = <project root>, files = { ["UI/MinimapPOI"] = <path>, ... } })   -- see Env.new below
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any

local Env = {}

local Vector2, Vector3, UDim, UDim2, Color3 = roblox.Vector2, roblox.Vector3, roblox.UDim, roblox.UDim2, roblox.Color3

---------------------------------------------------------------------------------------------------------------------
-- signals
---------------------------------------------------------------------------------------------------------------------
local function newSignal(): any
	local sig: any = { _conns = {} }
	function sig:Connect(fn: (...any) -> ()): any
		local c: any = { Connected = true }
		function c:Disconnect()
			c.Connected = false
		end
		c.fn = fn
		table.insert(sig._conns, c)
		return c
	end
	function sig:Once(fn: (...any) -> ()): any
		local c: any
		c = sig:Connect(function(...)
			c:Disconnect()
			fn(...)
		end)
		return c
	end
	function sig:Fire(...: any)
		local live = {}
		for _, c in sig._conns do
			if c.Connected then
				table.insert(live, c)
			end
		end
		sig._conns = live
		for _, c in table.clone(live) do
			if c.Connected then
				c.fn(...)
			end
		end
	end
	function sig:count(): number
		local n = 0
		for _, c in sig._conns do
			if c.Connected then
				n += 1
			end
		end
		return n
	end
	return sig
end
Env.newSignal = newSignal

---------------------------------------------------------------------------------------------------------------------
-- instances
---------------------------------------------------------------------------------------------------------------------
local GUI = { Frame = true, TextLabel = true, TextButton = true, ImageLabel = true, ImageButton = true, ScrollingFrame = true, CanvasGroup = true }
local EVENTS = {
	Activated = true, MouseEnter = true, MouseLeave = true, SelectionGained = true, SelectionLost = true, InputBegan = true,
	InputChanged = true, InputEnded = true, Completed = true, Event = true, ChildAdded = true, ChildRemoved = true,
	Heartbeat = true, RenderStepped = true, MouseButton1Click = true, MouseButton1Down = true, MouseButton1Up = true,
	Changed = true, TouchTap = true, Focused = true, FocusLost = true, Destroying = true, AncestryChanged = true,
	DescendantAdded = true, DescendantRemoving = true, LastInputTypeChanged = true, GamepadConnected = true, GamepadDisconnected = true,
}
local COMMON = {
	Visible = true, ZIndex = 1, Rotation = 0, AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(0, 0, 0, 0),
	BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(163, 162, 165), BorderSizePixel = 1, ClipsDescendants = false,
	Selectable = false, Active = false, LayoutOrder = 0, Text = "", TextTransparency = 0, TextStrokeTransparency = 1, Enabled = true,
}
local BYCLASS: { [string]: { [string]: any } } = {
	UIStroke = { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0, Enabled = true },
	UIGradient = { Rotation = 0, Enabled = true },
	UIScale = { Scale = 1 },
	UICorner = { CornerRadius = UDim.new(0, 0) },
	ScreenGui = { Enabled = true, DisplayOrder = 0 },
}

local Inst: { [string]: any } = {}
local META = {}
local NIL = {}

local function isInst(x: any): boolean
	return type(x) == "table" and getmetatable(x) == META
end
Env.isInst = isInst

local function scaleOf(o: any): number
	local k = 1
	local at = o
	while at do
		for _, c in at._children do
			if c.ClassName == "UIScale" then
				k *= c.Scale
			end
		end
		at = at._parent
	end
	return k
end

-- the unrotated layout rect of a gui thing (x, y, w, h) in screen px
local function rect(o: any): (number, number, number, number)
	if o.ClassName == "ScreenGui" then
		local a = rawget(o, "_abs") or Vector2.new(1280, 720)
		return 0, 0, a.X, a.Y
	end
	if not GUI[o.ClassName] then
		return 0, 0, 0, 0
	end
	local p = o._parent
	local px, py, pw, ph = 0, 0, 0, 0
	if p then
		px, py, pw, ph = rect(p)
	end
	local k = scaleOf(o)
	local sz, pos, an = o.Size, o.Position, o.AnchorPoint
	local w = pw * sz.X.Scale + sz.X.Offset * k
	local h = ph * sz.Y.Scale + sz.Y.Offset * k
	-- (offsets of a child are scaled by its ancestors' UIScale, not by its own)
	local kp = if p then scaleOf(p) else 1
	local x = px + pw * pos.X.Scale + pos.X.Offset * kp - an.X * w
	local y = py + ph * pos.Y.Scale + pos.Y.Offset * kp - an.Y * h
	return x, y, w, h
end
Env.rect = rect

META.__index = function(self: any, k: any): any
	local m = Inst[k]
	if m ~= nil then
		return m
	end
	local extra = rawget(self, "_methods")
	if extra and extra[k] ~= nil then
		return extra[k]
	end
	if k == "Parent" then
		return rawget(self, "_parent")
	end
	local props = rawget(self, "_props")
	local v = props[k]
	if v ~= nil then
		return if v == NIL then nil else v
	end
	if k == "AbsoluteSize" then
		local _, _, w, h = rect(self)
		return Vector2.new(w, h)
	elseif k == "AbsolutePosition" then
		local x, y = rect(self)
		return Vector2.new(x, y)
	end
	if EVENTS[k] then
		local sigs = rawget(self, "_events")
		if not sigs[k] then
			sigs[k] = newSignal()
		end
		return sigs[k]
	end
	for _, c in rawget(self, "_children") do
		if c.Name == k then
			return c
		end
	end
	local d = BYCLASS[rawget(self, "ClassName")]
	if d and d[k] ~= nil then
		return d[k]
	end
	return COMMON[k]
end

META.__newindex = function(self: any, k: any, v: any)
	if k == "Parent" then
		local old = rawget(self, "_parent")
		if old == v then
			return
		end
		if old then
			local i = table.find(old._children, self)
			if i then
				table.remove(old._children, i)
			end
			local s = rawget(old, "_events").ChildRemoved
			if s then
				s:Fire(self)
			end
		end
		rawset(self, "_parent", v)
		if v then
			assert(isInst(v), "Parent must be an instance")
			table.insert(v._children, self)
			local s = rawget(v, "_events").ChildAdded
			if s then
				s:Fire(self)
			end
		end
		return
	end
	local props = rawget(self, "_props")
	local was = props[k]
	props[k] = if v == nil then NIL else v
	if was ~= v then
		local s = rawget(self, "_propSignals")[k]
		if s then
			s:Fire()
		end
	end
end
META.__tostring = function(self: any): string
	return self:GetFullName()
end

local function new(class: string, parent: any?): any
	local o = setmetatable({ ClassName = class, _props = { Name = class }, _children = {}, _attrs = {}, _events = {}, _propSignals = {}, _attrSignals = {} }, META)
	if class == "BindableEvent" then
		local sig = newSignal()
		rawget(o, "_events").Event = sig
		rawset(o, "_methods", { Fire = function(_, ...)
			sig:Fire(...)
		end })
	end
	if parent then
		(o :: any).Parent = parent
	end
	return o
end
Env.newInstance = new

function Inst.IsA(self: any, class: string): boolean
	local c = self.ClassName
	if c == class or class == "Instance" then
		return true
	end
	if class == "GuiObject" then
		return GUI[c] == true
	elseif class == "GuiButton" then
		return c == "TextButton" or c == "ImageButton"
	elseif class == "GuiBase2d" then
		return GUI[c] == true or c == "ScreenGui"
	elseif class == "BasePart" then
		return c == "Part" or c == "MeshPart"
	end
	return false
end
function Inst.FindFirstChild(self: any, name: string, deep: boolean?): any
	for _, c in self._children do
		if c.Name == name then
			return c
		end
	end
	if deep then
		for _, c in self._children do
			local r = c:FindFirstChild(name, true)
			if r then
				return r
			end
		end
	end
	return nil
end
function Inst.WaitForChild(self: any, name: string, _timeout: number?): any
	return self:FindFirstChild(name)
end
function Inst.FindFirstChildOfClass(self: any, class: string): any
	for _, c in self._children do
		if c.ClassName == class then
			return c
		end
	end
	return nil
end
function Inst.FindFirstChildWhichIsA(self: any, class: string): any
	for _, c in self._children do
		if c:IsA(class) then
			return c
		end
	end
	return nil
end
function Inst.GetChildren(self: any): { any }
	return table.clone(self._children)
end
function Inst.GetDescendants(self: any): { any }
	local out = {}
	local function walk(o: any)
		for _, c in o._children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function Inst.IsDescendantOf(self: any, other: any): boolean
	local at = self._parent
	while at do
		if at == other then
			return true
		end
		at = at._parent
	end
	return false
end
function Inst.GetFullName(self: any): string
	local names = {}
	local at = self
	while at do
		table.insert(names, 1, at.Name)
		at = at._parent
	end
	return table.concat(names, ".")
end
function Inst.Destroy(self: any)
	(self :: any).Parent = nil
	rawset(self, "_destroyed", true)
	for _, c in table.clone(self._children) do
		c:Destroy()
	end
end
function Inst.ClearAllChildren(self: any)
	for _, c in table.clone(self._children) do
		c:Destroy()
	end
end
function Inst.GetAttribute(self: any, name: string): any
	return self._attrs[name]
end
function Inst.GetAttributes(self: any): any
	return table.clone(self._attrs)
end
function Inst.SetAttribute(self: any, name: string, v: any)
	local was = self._attrs[name]
	self._attrs[name] = v
	if was ~= v then
		local s = self._attrSignals[name]
		if s then
			s:Fire()
		end
	end
end
function Inst.GetAttributeChangedSignal(self: any, name: string): any
	local s = self._attrSignals[name]
	if not s then
		s = newSignal()
		self._attrSignals[name] = s
	end
	return s
end
function Inst.GetPropertyChangedSignal(self: any, name: string): any
	local s = self._propSignals[name]
	if not s then
		s = newSignal()
		self._propSignals[name] = s
	end
	return s
end

---------------------------------------------------------------------------------------------------------------------
-- Enum: any Enum.A.B is a token that is the same every time
---------------------------------------------------------------------------------------------------------------------
local ENUM_ITEM = {}
ENUM_ITEM.__tostring = function(self: any): string
	return "Enum." .. self.EnumType .. "." .. self.Name
end
local function enumProxy(): any
	local types: { [string]: any } = {}
	return setmetatable({}, {
		__index = function(_, tname: string): any
			local t = types[tname]
			if not t then
				local items: { [string]: any } = {}
				t = setmetatable({}, {
					__index = function(_, iname: string): any
						local it = items[iname]
						if not it then
							it = setmetatable({ Name = iname, EnumType = tname, Value = 0 }, ENUM_ITEM)
							items[iname] = it
						end
						return it
					end,
				})
				types[tname] = t
			end
			return t
		end,
	})
end

---------------------------------------------------------------------------------------------------------------------
-- An environment: a small DataModel, the services, a module loader
---------------------------------------------------------------------------------------------------------------------
-- opts.root   the project root (absolute)
-- opts.ui     { [name] = path | { value = any } }   modules under PlayerScripts.UI: a path (from the root) is loaded from
--             disk when first required; { value = x } is a stand-in
-- opts.shared { [name] = path | { value = any } }   the same under ReplicatedStorage.Shared
-- opts.controllers { [name] = { value = any } }     under PlayerScripts.Controllers
function Env.new(opts: any): any
	local E: any = { warnings = {}, now = 1000 }
	local Enum = enumProxy()
	local game = new("DataModel")
	game.Name = "game"
	local workspace = new("Workspace", game)
	rawset(workspace, "_methods", {
		GetServerTimeNow = function(): number
			return E.now
		end,
	})
	E.workspace = workspace

	local services: { [string]: any } = { Workspace = workspace }
	local function service(name: string, methods: { [string]: any }?): any
		local s = new(name, game)
		rawset(s, "_methods", methods or {})
		services[name] = s
		return s
	end
	local player = new("Player")
	player.Name = "LocalStandIn"
	player.UserId = 1
	E.player = player
	local players = service("Players", {
		GetPlayers = function(): { any }
			return { player }
		end,
	})
	players.LocalPlayer = player
	local RS = service("ReplicatedStorage")
	local shared = new("Folder", RS)
	shared.Name = "Shared"
	service("TweenService", {
		Create = function(_, _obj: any, _info: any, _props: any): any
			local tw: any = { Completed = newSignal(), played = false }
			function tw:Play()
				tw.played = true -- (edit mode: a tween starts and never plays)
			end
			function tw:Cancel() end
			return tw
		end,
	})
	local uis = service("UserInputService", {
		GetFocusedTextBox = function()
			return nil
		end,
		GetMouseLocation = function()
			return Vector2.new(0, 0)
		end,
		GetImageForKeyCode = function()
			return ""
		end,
		GetLastInputType = function()
			return Enum.UserInputType.MouseMovement
		end,
		GetStringForKeyCode = function()
			return ""
		end,
	})
	uis.MouseEnabled = true
	uis.TouchEnabled = false
	uis.GamepadEnabled = false
	uis.KeyboardEnabled = true
	service("GuiService", {
		GetGuiInset = function()
			return Vector2.new(0, 0), Vector2.new(0, 0)
		end,
	})
	local gps = service("GamepadService", {
		EnableGamepadCursor = function() end,
		DisableGamepadCursor = function() end,
	})
	gps.GamepadCursorEnabled = false
	service("TextService", {
		GetTextSize = function(_, text: string, size: number): any
			return Vector2.new(#text * size * 0.62, size * 1.2)
		end,
	})
	service("RunService", {
		IsStudio = function()
			return true
		end,
		IsRunning = function()
			return false
		end,
	})
	service("ContextActionService", {
		BindActionAtPriority = function() end,
		BindAction = function() end,
		UnbindAction = function() end,
	})
	service("TextChatService")
	service("SoundService")
	service("CollectionService", {
		GetTagged = function()
			return {}
		end,
	})
	local coreGui = service("CoreGui")
	E.coreGui = coreGui
	rawset(game, "_methods", {
		GetService = function(_, name: string): any
			local s = services[name]
			if not s then
				s = service(name)
			end
			return s
		end,
	})

	local scripts = new("PlayerScripts", player)
	local uiFolder = new("Folder", scripts)
	uiFolder.Name = "UI"
	local ctlFolder = new("Folder", scripts)
	ctlFolder.Name = "Controllers"
	E.uiFolder, E.sharedFolder, E.controllers = uiFolder, shared, ctlFolder

	local function typeofX(x: any): string
		if isInst(x) then
			return "Instance"
		elseif type(x) == "table" and getmetatable(x) == ENUM_ITEM then
			return "EnumItem"
		end
		return typeof(x)
	end

	local loaded: { [any]: any } = {}
	local requireX: (any) -> any
	local function warnX(...: any)
		local parts = {}
		for _, v in { ... } do
			table.insert(parts, tostring(v))
		end
		table.insert(E.warnings, table.concat(parts, " "))
	end
	local fakeTask = {
		wait = function(): number
			return 0
		end,
		delay = function() end,
		defer = function(fn: (...any) -> (), ...: any)
			fn(...)
		end,
		spawn = function(fn: (...any) -> (), ...: any)
			fn(...)
		end,
	}
	local function envFor(script: any): any
		return {
			script = script, game = game, workspace = workspace, require = requireX, typeof = typeofX, warn = warnX, Enum = Enum,
			Instance = { new = new }, task = fakeTask,
			Vector2 = Vector2, Vector3 = Vector3, UDim = UDim, UDim2 = UDim2, Color3 = Color3, CFrame = roblox.CFrame,
			NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
			ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
			NumberRange = roblox.NumberRange, Rect = roblox.Rect, Font = roblox.Font,
			TweenInfo = { new = function(...: any): any
				return { args = { ... } }
			end },
		}
	end
	requireX = function(m: any): any
		assert(isInst(m) and m.ClassName == "ModuleScript", "require: not a module (" .. tostring(m) .. ")")
		if loaded[m] ~= nil then
			return loaded[m]
		end
		local value = rawget(m, "_value")
		if value == nil then
			local path = rawget(m, "_file")
			local src = fs.readFile(path)
			local fn = luau.load(src, { debugName = m.Name, environment = envFor(m) })
			value = fn()
		end
		loaded[m] = value
		return value
	end
	E.require = requireX
	E.typeof = typeofX

	-- a module under a folder: from a file (path from the root, or absolute) or a stand-in value
	function E.module(folder: any, name: string, what: any): any
		local parent = folder
		local parts = string.split(name, "/")
		for i = 1, #parts - 1 do
			local f = parent:FindFirstChild(parts[i])
			if not f then
				f = new("Folder", parent)
				f.Name = parts[i]
			end
			parent = f
		end
		local old = parent:FindFirstChild(parts[#parts])
		if old then
			old:Destroy()
		end
		local m = new("ModuleScript", parent)
		m.Name = parts[#parts]
		if type(what) == "string" then
			local p = what
			if not (string.sub(p, 2, 2) == ":" or string.sub(p, 1, 1) == "/") then
				p = opts.root .. "/" .. p
			end
			rawset(m, "_file", p)
		else
			rawset(m, "_value", what.value)
		end
		return m
	end
	for name, what in opts.ui or {} do
		E.module(uiFolder, name, what)
	end
	for name, what in opts.shared or {} do
		E.module(shared, name, what)
	end
	for name, what in opts.controllers or {} do
		E.module(ctlFolder, name, what)
	end
	function E.ui(name: string): any
		return requireX(assert(uiFolder:FindFirstChild(name), "no UI module " .. name))
	end
	function E.shared(name: string): any
		local at = shared
		for _, part in string.split(name, "/") do
			at = assert(at:FindFirstChild(part), "no Shared module " .. name)
		end
		return requireX(at)
	end

	-- a folder path under Workspace, made as needed: E.folder("Map", "Stores", "coral1")
	function E.folder(...: string): any
		local at = workspace
		for _, n in { ... } do
			local f = at:FindFirstChild(n)
			if not f then
				f = new("Folder", at)
				f.Name = n
			end
			at = f
		end
		return at
	end
	function E.screen(w: number, h: number, name: string?): any
		local g = new("ScreenGui", coreGui)
		g.Name = name or "Screen"
		rawset(g, "_abs", Vector2.new(w, h))
		return g
	end
	E.Enum = Enum
	E.game = game
	return E
end

-- the HUD's ui object, as the maps read it (backups/2026-11-21-getup-radio-admin/tools/map_marks_check.lua's fakeUI)
function Env.fakeUI(phone: boolean): any
	return {
		phone = phone, scale = 1, minT = 0, input = "Keyboard", mode = "HUD", modal = false, tablet = false,
		_cars = function()
			return nil
		end,
		_put = function(_, obj: any, prop: string, v: any)
			if obj[prop] ~= v then
				obj[prop] = v
			end
		end,
		_t = function(_, h: number)
			return h
		end,
	}
end

return Env
