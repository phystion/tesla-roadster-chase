--!nocheck
-- tools/s1_fake.luau (contract S1, phase 2; Lune): STAND-IN INSTANCES for the client check (tools/s1_client_check.luau):
-- a class name, a bag of properties (any name may be written and read back), children, attributes with their changed
-- signals, events (any of EVENTS read off an instance is a signal one can Connect to and fire), Clone, Destroy, and
-- for models GetPivot / PivotTo / ScaleTo / GetBoundingBox by Roblox's rules. NOT Roblox: nothing is drawn, simulated
-- or replicated; a property a script writes is only kept. What a check on these proves is that the script's own code
-- runs through (no nil, no wrong name of its own, no bad enum: Enum is Lune's real one) and sets what it should.
local roblox = require("@lune/roblox")
local V3, CF = roblox.Vector3, roblox.CFrame

local F = {}

-- THE REAL API (what a stand-in that keeps any name cannot tell by itself): Lune's reflection database (rbx-dom's; the
-- Roblox version is F.api.version). Every property name a script WRITES on a stand-in, and every name it READS that the
-- stand-in knows nothing of (no kept property, no method here, no event, no child), is noted with its class;
-- F.api.problems() lists the names that are no property of that class or of a class above it in Roblox: a mistyped
-- property would pass every other check here and stop the script in Studio.
local DB = roblox.getReflectionDatabase()
local api = { version = tostring(DB.Version), wrote = {}, read = {}, classes = {} }
F.api = api
-- (true, how a script may use it: the database's Scriptability, e.g. "ReadWrite" | "Read" | "None"), false, or nil for
-- a class Roblox does not have
local function isProperty(cls: string, key: string): (boolean?, string?)
	local c = DB:FindClass(cls)
	if not c then
		return nil, nil -- (no Roblox class of that name: a stand-in's own)
	end
	while c do
		local p = c.Properties[key]
		if p ~= nil then
			return true, tostring(p.Scriptability)
		end
		c = if c.Superclass then DB:FindClass(c.Superclass) else nil
	end
	return false, nil
end
api.isProperty = isProperty
local function note(into: { [string]: boolean }, cls: string, key: any)
	if type(key) == "string" and string.sub(key, 1, 2) ~= "__" then
		into[cls .. "." .. key] = true
		api.classes[cls] = true
	end
end
-- (for another check's own stand-ins: tools/s1_builder_test.luau)
function api.noteWrite(cls: string, key: any)
	note(api.wrote, cls, key)
end
function api.noteRead(cls: string, key: any)
	note(api.read, cls, key)
end
-- allow = { ["Class.Name"] = why } for what a check's own scaffolding writes or reads (never a script's)
-- -> the names written that are no property, the names read that are none, the properties written that a script may
-- not write (the database says "Read" or "None")
function api.problems(allow: { [string]: string }?): ({ string }, { string }, { string })
	local badW, badR, readOnly = {}, {}, {}
	for _, pair in { { api.wrote, badW }, { api.read, badR } } do
		for id in pair[1] do
			local cls, key = string.match(id, "^([^.]+)%.(.+)$")
			local is, how = isProperty(cls, key)
			if not (allow and allow[id]) then
				if is == false then
					table.insert(pair[2], id)
				elseif is == true and pair[1] == api.wrote and (how == "Read" or how == "None") then
					table.insert(readOnly, id .. " (" .. tostring(how) .. ")")
				end
			end
		end
		table.sort(pair[2])
	end
	table.sort(readOnly)
	return badW, badR, readOnly
end
function api.count(): (number, number, number)
	local w, r, c = 0, 0, 0
	for _ in api.wrote do w += 1 end
	for _ in api.read do r += 1 end
	for _ in api.classes do c += 1 end
	return w, r, c
end
-- the class names met that Roblox has no class for (their names cannot be judged: a check lists the ones it expects)
function api.strangers(): { string }
	local out = {}
	for cls in api.classes do
		if DB:FindClass(cls) == nil then
			table.insert(out, cls)
		end
	end
	table.sort(out)
	return out
end
-- (for a look) every name noted, sorted: "Class.Name" with "w" / "r"
function api.list(): { string }
	local out = {}
	for id in api.wrote do table.insert(out, id .. " w") end
	for id in api.read do table.insert(out, id .. " r") end
	table.sort(out)
	return out
end

local BASEPARTS = { Part = true, WedgePart = true, CornerWedgePart = true, MeshPart = true }
local LIGHTS = { SpotLight = true, PointLight = true, SurfaceLight = true }
local SCRIPTS = { Script = true, LocalScript = true, ModuleScript = true }
local GUIS = { Frame = true, TextLabel = true, ImageLabel = true, TextButton = true, ImageButton = true }
local EVENTS = {
	Triggered = true, ChildAdded = true, ChildRemoved = true, DescendantAdded = true, Destroying = true, CharacterAdded = true,
	PlayerAdded = true, PlayerRemoving = true, RenderStepped = true, PreSimulation = true, Heartbeat = true, Changed = true,
	Stepped = true, PostSimulation = true, InputBegan = true, Died = true,
}
F.BASEPARTS = BASEPARTS

local function signal()
	local s = { fns = {} }
	function s:Connect(fn)
		table.insert(self.fns, fn)
		local c = { Connected = true }
		function c.Disconnect()
			c.Connected = false
			local i = table.find(s.fns, fn)
			if i then table.remove(s.fns, i) end
		end
		return c
	end
	function s:fire(...)
		for _, fn in table.clone(self.fns) do
			fn(...)
		end
	end
	return s
end
F.signal = signal

local methods = {}
local Inst = {}
F.made = 0
local function new(cls)
	local o = { __cls = cls, __props = { Name = cls }, __children = {}, __attrs = {}, __tags = {}, __signals = {}, __attrSignals = {}, __parent = nil }
	local p = o.__props
	if BASEPARTS[cls] then
		p.CFrame, p.Size = CF.new(), V3.new(4, 1, 2)
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency = false, true, true, true, true, 0
		p.LocalTransparencyModifier = 0
		p.AssemblyLinearVelocity = V3.new(0, 0, 0)
	elseif cls == "Motor6D" or cls == "Weld" then
		p.C0, p.C1, p.Transform = CF.new(), CF.new(), CF.new()
	elseif cls == "ScreenGui" then
		p.AbsoluteSize = roblox.Vector2.new(1280, 720)
		p.Enabled = true
	elseif cls == "UIScale" then
		p.Scale = 1
	elseif cls == "Humanoid" then
		p.Health, p.HipHeight, p.WalkSpeed, p.JumpPower = 100, 2, 16, 50
	elseif cls == "Sound" then
		p.Playing = false
	end
	F.made += 1
	return setmetatable(o, Inst)
end
F.new = new
Inst.__index = function(o, k)
	if k == "ClassName" then return o.__cls end
	if k == "Parent" then return o.__parent end
	if k == "Position" and BASEPARTS[o.__cls] then return o.__props.CFrame.Position end
	local v = o.__props[k]
	if v ~= nil then return v end -- (a property first: a stand-in may carry its own function under a method's name)
	if methods[k] then return methods[k] end
	if EVENTS[k] then
		local s = o.__signals[k]
		if not s then
			s = signal()
			o.__signals[k] = s
		end
		return s
	end
	local child = methods.FindFirstChild(o, k)
	if child == nil then
		note(api.read, o.__cls, k) -- (nothing the stand-in knows of: a property never written, or a wrong name)
	end
	return child
end
Inst.__newindex = function(o, k, v)
	if type(v) ~= "function" then
		note(api.wrote, o.__cls, k) -- (a function is a check's own stand-in method, never a script's property write)
	end
	if k == "Parent" then
		if o.__destroyed and v ~= nil then error("The Parent property of " .. tostring(o.__props.Name) .. " is locked (it was destroyed)") end
		if o.__parent then
			local list = o.__parent.__children
			local i = table.find(list, o)
			if i then table.remove(list, i) end
		end
		o.__parent = v
		if v then table.insert(v.__children, o) end
		return
	end
	if BASEPARTS[o.__cls] then
		if k == "Size" and (v.X < 0 or v.Y < 0 or v.Z < 0) then error("negative Size on " .. tostring(o.__props.Name)) end
		if k == "Position" then
			o.__props.CFrame = (o.__props.CFrame - o.__props.CFrame.Position) + v
			return
		end
	end
	if o.__cls == "Attachment" and k == "WorldPosition" then
		o.__props.WorldCFrame = CF.new(v)
	end
	o.__props[k] = v
end
Inst.__tostring = function(o) return o.__props.Name end
function F.is(v) return type(v) == "table" and getmetatable(v) == Inst end

function methods.GetChildren(o) return table.clone(o.__children) end
function methods.GetDescendants(o)
	local res = {}
	local function walk(x)
		for _, c in x.__children do
			table.insert(res, c)
			walk(c)
		end
	end
	walk(o)
	return res
end
function methods.FindFirstChild(o, name, rec)
	for _, c in o.__children do
		if c.__props.Name == name then return c end
	end
	if rec then
		for _, c in o.__children do
			local r = methods.FindFirstChild(c, name, true)
			if r then return r end
		end
	end
	return nil
end
methods.WaitForChild = function(o, name) return methods.FindFirstChild(o, name) end
local function isA(cls, want)
	if cls == want or want == "Instance" then return true end
	if want == "BasePart" then return BASEPARTS[cls] == true end
	if want == "PVInstance" then return BASEPARTS[cls] == true or cls == "Model" end
	if want == "Light" then return LIGHTS[cls] == true end
	if want == "LuaSourceContainer" then return SCRIPTS[cls] == true end
	if want == "GuiObject" then return GUIS[cls] == true end
	if want == "JointInstance" then return cls == "Motor6D" or cls == "Weld" end
	return false
end
function methods.IsA(o, cls) return isA(o.__cls, cls) end
function methods.FindFirstChildOfClass(o, cls)
	for _, c in o.__children do
		if c.__cls == cls then return c end
	end
	return nil
end
function methods.FindFirstChildWhichIsA(o, cls, rec)
	for _, c in (if rec then methods.GetDescendants(o) else o.__children) do
		if isA(c.__cls, cls) then return c end
	end
	return nil
end
function methods.IsDescendantOf(o, anc)
	local x = o.__parent
	while x do
		if x == anc then return true end
		x = x.__parent
	end
	return false
end
function methods.SetAttribute(o, k, v)
	local was = o.__attrs[k]
	o.__attrs[k] = v
	if was ~= v then
		local s = o.__attrSignals[k]
		if s then s:fire() end
	end
end
function methods.GetAttribute(o, k) return o.__attrs[k] end
function methods.GetAttributeChangedSignal(o, k)
	local s = o.__attrSignals[k]
	if not s then
		s = signal()
		o.__attrSignals[k] = s
	end
	return s
end
function methods.Destroy(o)
	for _, c in table.clone(o.__children) do
		methods.Destroy(c)
	end
	o.Parent = nil
	o.__destroyed = true
end
function methods.GetFullName(o)
	local names = {}
	local x = o
	while x and x.__cls ~= "DataModel" do
		table.insert(names, 1, x.__props.Name)
		x = x.__parent
	end
	return table.concat(names, ".")
end
function methods.Clone(o)
	local map = {}
	local function copy(x)
		local c = new(x.__cls)
		map[x] = c
		for k, v in x.__props do c.__props[k] = v end
		for k, v in x.__attrs do c.__attrs[k] = v end
		for k, v in x.__tags do c.__tags[k] = v end
		for _, ch in x.__children do
			local cc = copy(ch)
			cc.__parent = c
			table.insert(c.__children, cc)
		end
		return c
	end
	local c = copy(o)
	for old, neu in map do
		for _, key in { "PrimaryPart", "Part0", "Part1", "Attachment0", "Attachment1", "Adornee" } do
			local ref = old.__props[key]
			if ref and map[ref] then neu.__props[key] = map[ref] end
		end
	end
	return c
end
local function partsOf(o)
	local res = {}
	if BASEPARTS[o.__cls] then res[1] = o end
	for _, d in methods.GetDescendants(o) do
		if BASEPARTS[d.__cls] then res[#res + 1] = d end
	end
	return res
end
F.partsOf = partsOf
local function extentsIn(frame, parts)
	local lo, hi = V3.new(math.huge, math.huge, math.huge), V3.new(-math.huge, -math.huge, -math.huge)
	local inv = frame:Inverse()
	for _, d in parts do
		local cf, h = inv * d.__props.CFrame, d.__props.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local w = cf * V3.new(h.X * sx, h.Y * sy, h.Z * sz)
					lo = V3.new(math.min(lo.X, w.X), math.min(lo.Y, w.Y), math.min(lo.Z, w.Z))
					hi = V3.new(math.max(hi.X, w.X), math.max(hi.Y, w.Y), math.max(hi.Z, w.Z))
				end
			end
		end
	end
	return lo, hi
end
F.extentsIn = extentsIn
function methods.GetBoundingBox(o)
	local pp = o.__props.PrimaryPart
	local frame = if pp then (pp.__props.CFrame - pp.__props.CFrame.Position) else CF.new()
	local lo, hi = extentsIn(frame, partsOf(o))
	return frame * CF.new((lo + hi) / 2), hi - lo
end
function methods.GetPivot(o)
	if BASEPARTS[o.__cls] then return o.__props.CFrame end
	local pp = o.__props.PrimaryPart
	if pp then return pp.__props.CFrame end
	if o.__props.WorldPivot then return o.__props.WorldPivot end
	local parts = partsOf(o)
	if #parts == 0 then return CF.new() end
	local lo, hi = extentsIn(CF.new(), parts)
	return CF.new((lo + hi) / 2)
end
function methods.PivotTo(o, cf)
	if BASEPARTS[o.__cls] then
		o.__props.CFrame = cf
		return
	end
	local delta = cf * methods.GetPivot(o):Inverse()
	for _, d in partsOf(o) do
		d.__props.CFrame = delta * d.__props.CFrame
	end
	if not o.__props.PrimaryPart then o.__props.WorldPivot = cf end
end
function methods.ScaleTo(o, s)
	local pv = methods.GetPivot(o)
	local k = s / (o.__attrs.__scale or 1)
	for _, d in partsOf(o) do
		local rel = pv:Inverse() * d.__props.CFrame
		d.__props.CFrame = pv * (CF.new(rel.Position * k) * (rel - rel.Position))
		d.__props.Size = d.__props.Size * k
	end
	for _, d in methods.GetDescendants(o) do
		if d.__cls == "Motor6D" then
			local c0, c1 = d.__props.C0, d.__props.C1
			d.__props.C0 = (c0 - c0.Position) + c0.Position * k
			d.__props.C1 = (c1 - c1.Position) + c1.Position * k
		end
	end
	o.__attrs.__scale = s
end
function methods.GetScale(o) return o.__attrs.__scale or 1 end
-- (an Animator: tracks that only remember what they were told)
function methods.LoadAnimation(o, anim)
	local t = { Animation = anim, IsPlaying = false, Length = 1.2, TimePosition = 0, Speed = 1, played = 0 }
	function t:Play(_fade, _weight, speed)
		self.IsPlaying = true
		self.Speed = speed or 1
		self.played += 1
	end
	function t:Stop() self.IsPlaying = false end
	function t:AdjustSpeed(s) self.Speed = s end
	function t:Destroy() end
	o.__props.__tracks = o.__props.__tracks or {}
	table.insert(o.__props.__tracks, t)
	return t
end
-- (a Sound)
function methods.Play(o) o.__props.Playing = true end
function methods.Stop(o) o.__props.Playing = false end

F.Instance = { new = function(cls, parent)
	local o = new(cls)
	if parent then o.Parent = parent end
	return o
end }
F.methods = methods

-- a part, placed
function F.part(parent, name, cf, size, cls)
	local p = new(cls or "Part")
	p.Name = name
	p.CFrame, p.Size = cf, size
	p.Parent = parent
	return p
end
function F.folder(parent, name, cls)
	local f = methods.FindFirstChild(parent, name)
	if not f then
		f = new(cls or "Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end

-- AN R15 BODY as Players:CreateHumanoidModelFromDescription hands one out: the fifteen parts, a root, the joints by
-- their names, a Humanoid with its Animator, the Animate script (the look of it is nothing here)
function F.r15(name)
	local m = new("Model")
	m.Name = name or "Rig"
	local hum = new("Humanoid")
	hum.Name = "Humanoid"
	hum.Parent = m
	local an = new("Animator")
	an.Name = "Animator"
	an.Parent = hum
	local animate = new("LocalScript")
	animate.Name = "Animate"
	animate.Parent = m
	local P = {}
	local function part(n, size, at)
		local p = F.part(m, n, CF.new(at), size, "MeshPart")
		P[n] = p
		return p
	end
	part("HumanoidRootPart", V3.new(2, 2, 1), V3.new(0, 3, 0))
	part("LowerTorso", V3.new(2, 0.4, 1), V3.new(0, 2.2, 0))
	part("UpperTorso", V3.new(2, 1.6, 1), V3.new(0, 3.2, 0))
	part("Head", V3.new(1.2, 1.2, 1.2), V3.new(0, 4.6, 0))
	for _, side in { "Left", "Right" } do
		local sx = if side == "Left" then -1 else 1
		part(side .. "UpperArm", V3.new(1, 1.2, 1), V3.new(1.5 * sx, 3.4, 0))
		part(side .. "LowerArm", V3.new(1, 1.1, 1), V3.new(1.5 * sx, 2.4, 0))
		part(side .. "Hand", V3.new(1, 0.3, 1), V3.new(1.5 * sx, 1.7, 0))
		part(side .. "UpperLeg", V3.new(1, 1.3, 1), V3.new(0.5 * sx, 1.5, 0))
		part(side .. "LowerLeg", V3.new(1, 1.2, 1), V3.new(0.5 * sx, 0.7, 0))
		part(side .. "Foot", V3.new(1, 0.3, 1), V3.new(0.5 * sx, 0.15, 0))
	end
	local function joint(n, p0, p1)
		local j = new("Motor6D")
		j.Name = n
		j.Part0, j.Part1 = P[p0], P[p1]
		-- (the joint sits at the top of Part1: C0 in Part0's frame, C1 in Part1's)
		local at = P[p1].CFrame.Position + V3.new(0, P[p1].Size.Y / 2, 0)
		j.C0 = CF.new(at - P[p0].CFrame.Position)
		j.C1 = CF.new(0, P[p1].Size.Y / 2, 0)
		j.Parent = P[p1]
		return j
	end
	joint("Root", "HumanoidRootPart", "LowerTorso")
	joint("Waist", "LowerTorso", "UpperTorso")
	joint("Neck", "UpperTorso", "Head")
	for _, side in { "Left", "Right" } do
		joint(side .. "Shoulder", "UpperTorso", side .. "UpperArm")
		joint(side .. "Elbow", side .. "UpperArm", side .. "LowerArm")
		joint(side .. "Wrist", side .. "LowerArm", side .. "Hand")
		joint(side .. "Hip", "LowerTorso", side .. "UpperLeg")
		joint(side .. "Knee", side .. "UpperLeg", side .. "LowerLeg")
		joint(side .. "Ankle", side .. "LowerLeg", side .. "Foot")
	end
	m.PrimaryPart = P.HumanoidRootPart
	return m
end

return F
