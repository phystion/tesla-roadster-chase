--!nocheck
-- tools/s3_client_check.luau (contract S3, 2026-11-24): tools/s2_client_check.luau on the STORES 4 stage (run by
-- tools/s3_checks.py), CHANGED where STORES 4 changed what the client draws, with the S3 cases added:
--   * an engine stand-in for the weld: his torch part and right hand follow his root each frame (the torch swinging a
--     little, as an animation would move it), so the lens the controller reads moves as it would in a game.
--   * THE LIT SHAPE'S APEX IS THE TORCH'S LENS: every frame of a whole round the mesh's apex vertex is the lens (the
--     torch's -Z end; with no torch model the right hand), kept in the room, within ApexMove; its rim is StoreGuard.fan's
--     on the floor (as S2 held); every face is there in both windings (a face and its twin); no DoubleSided (S2 held
--     DoubleSided true). The FALLBACK fan: the wedges' area = the slanted shape's (apex as drawn, rim), every corner on
--     the shape, the apex within ApexStep of the lens; what it writes a second while he walks (the phone's cost).
--   * THE CHARGE: drawn from GuardRun / GuardLen / GuardH alone: on the line every frame, at the clock's place (not
--     eased), "!" up; at "stop" at the line's end, "!" off, the light on (S2 held a chase following GuardAt reports).
--   (S2's header follows)
-- tools/s2_client_check.luau (contract S2, 2026-11-24): S1's tools/s1_client_check.luau on the STORES 3 stage (run by
-- tools/s2_checks.py), CHANGED where S2 changed what the client sets, with the S2 cases added:
--   * the prompt: ActionText "Steal" (StoreShops.Take.Word; S1 held it empty); its hold the FIRST hold (0.75 x 24 / N;
--     S1 held 24 / N) while nothing is held and 0 on every prompt the frame something is; the one retry of a press.
--   * the guard's light: ONE MeshPart "Light" made from an EditableMesh (S1 held 14 Beams): the AssetService and
--     EditableMesh calls as Roblox's docs give them (stand-ins: CreateEditableMesh, AddVertex, AddNormal, AddTriangle,
--     SetFaceNormals, SetPosition, Destroy, CreateMeshPartAsync(Content.fromObject(mesh))): its vertices ARE
--     StoreGuard.patch, every triangle faces up, no vertex past a wall, nothing moved while he stands still, its look
--     (one colour, PatchAlpha, SmoothPlastic, DoubleSided), off in his arms, the mesh destroyed with the shop's fx; and
--     the FALLBACK (the API erroring, or CreateEditableMesh returning nil): two WedgeParts making one flat triangle.
--   (S1's header follows)
-- tools/s1_client_check.luau (contract S1, phase 2): THE CLIENT'S THREE STAGED SCRIPTS RUN THROUGH, on stand-ins
-- (tools/s1_fake.luau: instances that keep what is written; Lune's real Enum, so a wrong enum name stops the run):
-- Controllers/BankHeistController (staged: its item drawings and the shop's alarm), Controllers/StoreShelfController
-- and Controllers/StoreGuardController, on the real staged Shared/BankHeist, StoreShops, StoreGuard and today's
-- Shared/PedConfig, IntroCast and AdminAbuse/CineRig. NOTHING IS DRAWN HERE: what this proves is that their own code
-- runs frame after frame with no error at every one of the nine shops and sets what it should:
--   the shelves: N things built, a prompt each (Roblox's own, no words, hold = 24 / N s, E / X), enabled exactly where
--     the server's rule lets a body take, its Triggered sends StoreTake(n); a taken thing hidden; the readout's pips and
--     pay; nothing during the wait, another quest or in the guard's arms; a bag on another carrier; the walk-up flag;
--     StoreInside while inside; with and without the prop templates.
--   the guard: built (the body, the torch, the "!" board, 14 beams, one light), on his round by the clock within a
--     stud of StoreGuard.pose, the beams' lengths the sight's own, the light never over its reach; off his round he
--     follows the frame part's reports; "!" in alert and chase; a caught player's root is moved onto his shoulder.
--   the bank controller at a shop: no rod, no housing, the item kind "none", RUN and the lamp from the getaway.
-- What the camera shows of any of it is Studio's.
--   lune run tools/s1_client_check.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local H = require("./s1_host")
local F = require("./s1_fake")
-- what THIS CHECK's own scaffolding writes or reads on a stand-in that is no Roblox property (never a script's doing)
local API_ALLOW: { [string]: string } = {
	-- (read-only in Roblox: this check sets the stand-in's device with them; the scripts only read them: grep)
	["UserInputService.KeyboardEnabled"] = "this check's own: the stand-in device",
	["UserInputService.TouchEnabled"] = "this check's own: the stand-in device",
}
-- `lune run tools/s1_client_check.luau list` prints every name noted
local LIST_API = require("@lune/process").args[1] == "list"
local T = H.tally()
local V3, CF = H.Vector3, H.CFrame
local FLOORS = luau.load(H.read(H.STAGE .. "build/store_floors.lua"), { debugName = "store_floors" })()

---------------------------------------------------------------------------------------------------------------------
-- a stand-in CLIENT: its services, its player, its scripts loaded from the stage (or today's src)
---------------------------------------------------------------------------------------------------------------------
local function client(opts)
	opts = opts or {}
	local C = { clock = 50, serverTime = 5000, errors = {}, sent = {} }
	local game = F.new("DataModel")
	local services = {}
	local function service(name)
		if not services[name] then
			local s = F.new(name)
			s.Name = name
			s.Parent = game
			services[name] = s
		end
		return services[name]
	end
	game.__props.GetService = function(_, name) return service(name) end
	local ws, RS, Players, Run, UIS = service("Workspace"), service("ReplicatedStorage"), service("Players"), service("RunService"), service("UserInputService")
	C.workspace, C.Players, C.Run, C.RS = ws, Players, Run, RS
	ws.__props.GetServerTimeNow = function() return C.serverTime end
	ws.__props.BulkMoveTo = function(_, parts, cfs)
		for i, p in parts do
			p.CFrame = cfs[i]
		end
	end
	local cam = F.new("Camera")
	cam.Name = "Camera"
	cam.CFrame = CF.new(0, 50, 0)
	cam.Parent = ws
	ws.__props.CurrentCamera = cam
	C.camera = cam
	UIS.TouchEnabled, UIS.KeyboardEnabled = false, true
	service("Lighting").ExposureCompensation = 0
	-- S2: AssetService's mesh calls, as the docs give them. opts.mesh: nil = works, "nil" = CreateEditableMesh returns nil
	-- (the device's editable memory budget), "error" = it throws (Mesh / Image APIs off in a published game)
	C.meshes = {}
	local AS = service("AssetService")
	AS.__props.CreateEditableMesh = function(_, options)
		assert(options == nil, "CreateEditableMesh takes no options for an empty mesh")
		if opts.mesh == "error" then
			error("Mesh / Image APIs are not enabled for this experience")
		elseif opts.mesh == "nil" then
			return nil
		end
		local m = { verts = {}, tris = {}, normals = {}, faceNormals = {}, moves = 0, destroyed = false }
		function m:AddVertex(p)
			assert(typeof(p) == "Vector3" or pcall(function() return p:Cross(p) end), "AddVertex(Vector3)")
			table.insert(self.verts, p)
			return #self.verts + 1000 -- (a vertex ID: an opaque number, not an index)
		end
		function m:AddNormal(n)
			table.insert(self.normals, n)
			return #self.normals + 5000
		end
		function m:AddTriangle(a, b, c)
			assert(self.verts[a - 1000] and self.verts[b - 1000] and self.verts[c - 1000], "AddTriangle of vertex IDs")
			table.insert(self.tris, { a - 1000, b - 1000, c - 1000 })
			return #self.tris + 9000
		end
		function m:SetFaceNormals(f, ids)
			assert(self.tris[f - 9000] and #ids == 3 and self.normals[ids[1] - 5000], "SetFaceNormals(face ID, { normal IDs })")
			self.faceNormals[f - 9000] = ids
		end
		function m:SetPosition(v, p)
			assert(self.verts[v - 1000], "SetPosition(vertex ID, Vector3)")
			self.verts[v - 1000] = p
			self.moves += 1
		end
		function m:Destroy()
			self.destroyed = true
		end
		table.insert(C.meshes, m)
		return m
	end
	AS.__props.CreateMeshPartAsync = function(_, content, options)
		assert(type(content) == "table" and content.__object, "CreateMeshPartAsync(Content.fromObject(mesh), options)")
		assert(options == nil or (options.CollisionFidelity ~= nil and options.RenderFidelity ~= nil), "options")
		local mp = F.new("MeshPart")
		mp.__props.__mesh = content.__object
		return mp
	end
	C.Content = { fromObject = function(o) return { __object = o } end }
	Run.__props.IsStudio = function() return false end
	-- the players
	local me = F.new("Player")
	me.Name = "me"
	me.UserId = 77
	me.Parent = Players
	Players.__props.LocalPlayer = me
	Players.__props.GetPlayers = function()
		local out = {}
		for _, c in Players.__children do
			if c.__cls == "Player" then out[#out + 1] = c end
		end
		return out
	end
	Players.__props.GetPlayerByUserId = function(_, id)
		for _, c in Players.__children do
			if c.__cls == "Player" and c.UserId == id then return c end
		end
		return nil
	end
	Players.__props.CreateHumanoidModelFromDescription = function(_, desc)
		C.described = desc
		return F.r15("Avatar")
	end
	local pg = F.new("PlayerGui")
	pg.Name = "PlayerGui"
	pg.Parent = me
	C.me, C.gui = me, pg
	function C:character(player, at)
		local old = player.Character
		if old then old:Destroy() end
		local ch = F.r15(player.Name)
		ch.Parent = ws
		player.Character = ch
		ch:PivotTo(CF.new(at))
		return ch
	end
	function C:other(name, id, at)
		local p = F.new("Player")
		p.Name = name
		p.UserId = id
		p.Parent = Players
		C:character(p, at)
		return p
	end
	-- Shared and the scripts' folders: tokens the fake require resolves
	local Shared = F.new("Folder")
	Shared.Name = "Shared"
	Shared.Parent = RS
	local mods = {}
	local function token(kind, name, folder) return { __token = kind, __name = name, __folder = folder } end
	local function subFolder(name)
		local f = { Name = name }
		local function child(_, n)
			return if H.exists(H.SRC .. "Shared/" .. name .. "/" .. n .. ".lua") then token("sub", n, name) else nil
		end
		f.WaitForChild, f.FindFirstChild = child, child
		return f
	end
	local function sharedChild(_, name)
		if fs.isDir(H.SRC .. "Shared/" .. name) then return subFolder(name) end
		if name == "Net" or H.exists(H.ST .. "Shared/" .. name .. ".lua") or H.exists(H.SRC .. "Shared/" .. name .. ".lua") then return token("shared", name) end
		return nil
	end
	Shared.__props.WaitForChild, Shared.__props.FindFirstChild = sharedChild, sharedChild
	local Scripts = { Name = "PlayerScripts" }
	local Controllers = { Name = "Controllers", Parent = Scripts }
	local function ctrlChild(_, name)
		if H.exists(H.ST .. "Client/Controllers/" .. name .. ".lua") then return token("controller", name) end
		return nil
	end
	Controllers.FindFirstChild, Controllers.WaitForChild = ctrlChild, ctrlChild
	local UI = { Name = "UI", Parent = Scripts, FindFirstChild = function() return nil end }
	Scripts.FindFirstChild = function(_, name)
		return if name == "Controllers" then Controllers elseif name == "UI" then UI else nil
	end
	local Net = { send = function(name, ...) table.insert(C.sent, { name, ... }) end, listen = function() return { Disconnect = function() end } end, init = function() end }
	local function pathOf(rel)
		return if H.exists(H.ST .. rel) then H.ST .. rel else H.SRC .. rel
	end
	local function env(scriptObj)
		return {
			math = math, string = string, table = table, pairs = pairs, ipairs = ipairs, next = next, type = type, tostring = tostring,
			tonumber = tonumber, select = select, pcall = pcall, xpcall = xpcall, error = error, assert = assert, setmetatable = setmetatable,
			getmetatable = getmetatable, rawget = rawget, rawset = rawset, unpack = unpack, print = print, utf8 = utf8, bit32 = bit32,
			typeof = function(v) return if F.is(v) then "Instance" else H.typeof(v) end,
			os = { clock = function() return C.clock end, time = function() return 1700000000 end },
			task = { spawn = function(fn, ...) return fn(...) end, defer = function(fn, ...) return fn(...) end, delay = function() end, wait = function() return 0 end },
			warn = function(...) table.insert(C.errors, table.concat({ tostring((...)), tostring((select(2, ...))) }, " ")) end,
			game = game, workspace = ws, script = scriptObj, Instance = F.Instance, Enum = roblox.Enum,
			Vector3 = V3, CFrame = CF, Color3 = H.Color3, Vector2 = roblox.Vector2, UDim = roblox.UDim, UDim2 = roblox.UDim2,
			ColorSequence = roblox.ColorSequence, NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
			RaycastParams = { new = function() return {} end },
			Content = C.Content, -- (S2)
		}
	end
	local load
	local function requireFake(tok)
		assert(type(tok) == "table" and tok.__token, "client check: require of something that is no module token")
		return load(tok.__token, tok.__name, tok.__folder)
	end
	load = function(kind, name, folder)
		local id = kind .. "/" .. (folder or "") .. "/" .. name
		if mods[id] ~= nil then return mods[id] end
		if kind == "shared" and name == "Net" then
			mods[id] = Net
			return Net
		end
		local rel, scriptObj
		if kind == "shared" then
			rel, scriptObj = "Shared/" .. name .. ".lua", { Name = name, Parent = Shared }
		elseif kind == "sub" then
			rel, scriptObj = "Shared/" .. folder .. "/" .. name .. ".lua", { Name = name, Parent = subFolder(folder) }
			scriptObj.Parent.Parent = Shared
		else
			rel, scriptObj = "Client/Controllers/" .. name .. ".lua", { Name = name, Parent = Controllers }
		end
		local e = env(scriptObj)
		e.require = requireFake
		mods[id] = luau.load(H.read(pathOf(rel)), { debugName = rel, environment = e })()
		return mods[id]
	end
	function C:shared(name) return load("shared", name) end
	function C:controller(name) return load("controller", name) end
	-- one frame: the clocks go on, RenderStepped then PreSimulation fire
	function C:frame(dt)
		dt = dt or 1 / 30
		C.clock += dt
		C.serverTime += dt
		Run.RenderStepped:fire(dt)
		Run.PreSimulation:fire(dt)
	end
	function C:run(s, dt)
		dt = dt or 1 / 30
		for _ = 1, math.floor(s / dt + 0.5) do
			C:frame(dt)
		end
	end
	-- the shops' frame parts, at their real frames
	C.frames, C.parts = {}, {}
	for _, r in FLOORS.stores do
		local up = V3.new(0, 1, 0)
		local front = V3.new(r.front[1], r.front[2], r.front[3])
		local frame = CF.fromMatrix(V3.new(r.at[1], r.at[2], r.at[3]), up:Cross(front), up, front)
		local at = F.folder(F.folder(F.folder(F.folder(F.folder(ws, "Map"), "Stores"), r.id), "Store", "Model"), "Heist", "Model")
		C.parts[r.id] = F.part(at, "Origin", frame, V3.new(0.4, 0.4, 0.4))
		C.frames[r.id] = frame
	end
	-- the prop templates the builder's mode "assets" puts in ReplicatedStorage (opts.templates = false: not there)
	if opts.templates ~= false then
		local props = F.folder(F.folder(RS, "RoadsterAssets"), "StoreProps")
		for name, size in { Flashlight2 = V3.new(0.5, 0.5, 2.2), SupermarketShelfA = V3.new(2.7, 1.3, 0.6), RegisterMesh = V3.new(1.7, 1.4, 1.7) } do
			local m = F.new("Model")
			m.Name = name
			F.part(m, "Mesh", CF.new(900, 5, 900) * CF.Angles(0, 0.7, 0), size, "MeshPart")
			m.Parent = props
		end
	end
	return C
end

local ROOT_UP = 3
-- (S3) THE WELD, a stand-in (the fake engine moves no joint): his right hand and the torch in it follow his root, the
-- torch swinging a little with the clock as an animation would move it. A part's CFrame is computed when read.
local function follow(part, root, offset)
	if not part or part.__followed then return end
	part.__props.CFrame = nil
	setmetatable(part.__props, { __index = function(_, k)
		if k == "CFrame" then
			return root.CFrame * offset()
		end
		return nil
	end })
	rawset(part, "__followed", true)
end
-- The arm, a stand-in for his posed body (not the real clip): the controller turns his torch arm so the torch points
-- along its heading (`torch` of debug()), so the lens is ahead of him along that heading; his shoulder is on his body,
-- which faces his walking way, so as the torch sweeps the lens moves about 1.5 x sin(sweep) back and forth in the
-- torch's frame (about 0.5 at the sweep's 20 degrees) and the walk bobs it 0.1 up and down 1.8 times a second.
local function weld(C, body, Guard, o)
	local root = body and body:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local function lensFrame(up, fwd)
		local dbg = Guard.debug()
		local th, bh = dbg.torch or 0, dbg.heading or 0
		local sweep = math.rad(((th - bh) + 180) % 360 - 180)
		local a = math.rad(th)
		local ahead = o:VectorToWorldSpace(V3.new(math.cos(a), 0, -math.sin(a)))
		local right = o:VectorToWorldSpace(V3.new(math.sin(a), 0, math.cos(a)))
		local f = fwd + 1.5 * math.sin(sweep)
		local r = 1.5 * math.cos(sweep)
		local p = root.CFrame.Position + ahead * f + right * r + V3.new(0, up + 0.1 * math.sin(2 * math.pi * C.clock * 1.8), 0)
		return CF.lookAt(p, p + ahead)
	end
	local function followWorld(part, fn)
		if not part or part.__followed then return end
		part.__props.CFrame = nil
		setmetatable(part.__props, { __index = function(_, k)
			if k == "CFrame" then return fn() end
			return nil
		end })
		rawset(part, "__followed", true)
	end
	followWorld(body:FindFirstChild("RightHand"), function() return lensFrame(1.4, 2.9) end)
	followWorld(body:FindFirstChild("Torch"), function() return lensFrame(1.85, 3.0) end)
end
-- (S3) the apex the shape should have for a lens: kept in the room and in the mesh's box, in the part's frame
local function apexFor(lens, o, shop, cf, R)
	local l = o:PointToObjectSpace(lens)
	local lu = math.clamp(l.X, -shop.U + R.ApexStep, shop.U - R.ApexStep)
	local ld = math.clamp(-l.Z, shop.d0 + R.ApexStep, shop.D - R.ApexStep)
	local w = cf:PointToObjectSpace(o * V3.new(lu, l.Y, -ld))
	local B = R.Range + 0.95
	return V3.new(math.clamp(w.X, -B, B), math.clamp(w.Y, 0, R.PatchTop - 0.05), math.clamp(w.Z, -B, B)), (lu ~= l.X or ld ~= -l.Z)
end
-- (S2) one frame of the lit patch held to StoreGuard.patch: the mesh is 6 mark vertices, his feet (7), the rim (8 ..);
-- 2 mark triangles, then the patch's. PS gathers the worst distance of a rim vertex (in the shop's frame) from the
-- polygon's own point, the rim points past the room's walls, the triangles facing down, the vertices off the floor plane.
local function patchFrame(lp, o, shop, G, R, PS, at)
	PS.frames += 1
	local m = lp.__props.__mesh
	local n = R.FanRays
	if not m or #m.verts ~= 6 + n + 2 or #m.tris ~= 2 + 2 * n or not at then -- (S3: each face and its twin)
		PS.count = false
		return
	end
	local cf = lp.CFrame
	-- the part stands where the shape was made for: his feet, the heading (float32 CFrames far from the origin: 0.01)
	local x = o:VectorToObjectSpace(cf.XVector)
	local a = o:PointToObjectSpace(cf.Position)
	local dh = math.abs(G.wrap(math.deg(math.atan2(-x.Z, x.X)) - at[3]))
	if math.abs(a.X - at[1]) > 0.01 or math.abs(-a.Z - at[2]) > 0.01 or dh > 0.01 then PS.count = false end
	-- each rim vertex, in the part's own frame, against the polygon made at the same place: never longer than its ray,
	-- shorter by at most PatchMove (a longer ray is drawn only once it grew by more)
	local poly = G.patch(shop, at[1], at[2], at[3], n)
	-- (S3) the apex (vertex 7) is the drawn apex; the drawn apex is the lens read this frame (in the room and the box)
	-- within ApexMove: the shape comes out of the torch
	local dbg = PS.dbg
	if dbg and dbg.apex and dbg.lens then
		local drawnA = V3.new(dbg.apex[1], dbg.apex[2], dbg.apex[3])
		if (m.verts[7] - drawnA).Magnitude > 1e-4 then PS.apexWrong += 1 end
		local want, clamped = apexFor(dbg.lens, o, shop, cf, R)
		local off = m.verts[7] - want
		local e = math.max(math.abs(off.X), math.abs(off.Y), math.abs(off.Z))
		PS.apexWorst = math.max(PS.apexWorst, e)
		if clamped then PS.clamped += 1 end
		PS.apexUp = math.min(PS.apexUp, m.verts[7].Y)
		if PS.lastApex and m.verts[7] ~= PS.lastApex then PS.apexMoves += 1 end
		PS.lastApex = m.verts[7]
	else
		PS.apexWrong += 1
	end
	for k = 0, n do
		local al = math.rad(-R.HalfAngle + 2 * R.HalfAngle * k / n)
		local L = math.sqrt((poly[2 * k + 3] - at[1]) ^ 2 + (poly[2 * k + 4] - at[2]) ^ 2)
		local v = m.verts[8 + k]
		local want = V3.new(L * math.cos(al), 0, -L * math.sin(al))
		local got = v.Magnitude
		local err = (v - want).Magnitude
		PS.worst = math.max(PS.worst, err)
		if got > L + 1e-4 or (L > 1e-3 and got > 1e-3 and (v.Unit - want.Unit).Magnitude > 1e-4) then PS.past += 1 end
		local w = o:PointToObjectSpace(cf * v)
		local tol = 0.011 -- (float32 CFrames)
		if w.X > shop.U + tol or w.X < -shop.U - tol or -w.Z < shop.d0 - tol or -w.Z > shop.D + tol then PS.past += 1 end
		if math.abs(w.Y - R.PatchLift) > 1e-3 or math.abs(v.Y) > 1e-9 then PS.flat += 1 end
	end
	-- (S3) faces 3 .. n + 2 = (apex, rim k, rim k + 1); faces n + 3 .. 2n + 2 = each one's twin, wound the other way
	for t = 3, 2 + n do
		local a, b = m.tris[t], m.tris[t + n]
		if not (a[1] == 7 and a[2] == 8 + (t - 3) and a[3] == 9 + (t - 3) and b[1] == a[1] and b[2] == a[3] and b[3] == a[2]) then PS.down += 1 end
	end
end
local function countDesc(root, cls)
	local n = 0
	for _, d in root:GetDescendants() do
		if d.ClassName == cls then n += 1 end
	end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- THE SHELVES, at every shop
---------------------------------------------------------------------------------------------------------------------
for pass, templates in { true, false } do
	local C = client({ templates = templates })
	local BH, Shops, G = C:shared("BankHeist"), C:shared("StoreShops"), C:shared("StoreGuard")
	C:controller("BankHeistController"):Start()
	local Shelf = C:controller("StoreShelfController")
	Shelf:Start()
	for _, place in BH.Places do
		if place.shop then
			local id = place.id
			local shop = Shops.Shops[place.shop]
			local o = C.frames[id]
			local du, dd = G.door(shop)
			local function put(u, d) C.me.Character:PivotTo(CF.new(BH.toWorld(o, u, ROOT_UP, d))) end
			C:character(C.me, BH.toWorld(o, du, ROOT_UP, dd))
			C.camera.CFrame = CF.new(BH.toWorld(o, du, 12, dd - 8))
			for _, a in { "StorePlace", "StoreTaken", "StoreCarried", "MissionId", place.readyAttr } do C.me:SetAttribute(a, nil) end
			C:run(1.2)
			local dbg = Shelf.debug()
			T.ok(#C.errors == 0, id .. ": the shelves' frames run with no error" .. (if C.errors[1] then " (" .. C.errors[1] .. ")" else ""))
			if #C.errors > 0 then break end
			T.ok(dbg.place == id and dbg.shown == shop.N and dbg.inside == id and C.me:GetAttribute("StoreInside") == id, string.format("%s: built: %d things shown, StoreInside set at the door (%s, %s)", id, shop.N, tostring(dbg.shown), tostring(dbg.inside)))
			local fx = C.workspace:FindFirstChild("StoreShelfFx")
			T.ok(fx ~= nil and countDesc(fx, "ProximityPrompt") == shop.N and countDesc(fx, "PointLight") == 0, id .. ": a prompt a thing, no light on any of them")
			local sample = fx and fx:FindFirstChild("Take", true)
			-- (S2: the word "Steal" and the FIRST hold, 0.75 x 24 / N; S1 held no words and 24 / N)
			T.ok(sample and sample.ActionText == "Steal" and Shops.Take.Word == "Steal" and sample.ObjectText == "" and math.abs(sample.HoldDuration - 0.75 * 24 / shop.N) < 1e-9 and sample.KeyboardKeyCode == roblox.Enum.KeyCode.E and sample.GamepadKeyCode == roblox.Enum.KeyCode.ButtonX and sample.Style == roblox.Enum.ProximityPromptStyle.Default,
				string.format("%s: the prompt is Roblox's own style saying \"Steal\" (%s), first hold %.2f s (%s), E / X", id, tostring(sample and sample.ActionText), 0.75 * 24 / shop.N, tostring(sample and sample.HoldDuration)))
			-- each thing: from a spot the server's rule allows, its prompt (and only prompts of things in reach) is on
			local g = G.grid(shop)
			local prompts = {}
			for _, d in fx:GetDescendants() do
				if d.ClassName == "ProximityPrompt" then prompts[tonumber(d.Parent.Name:sub(6))] = d end
			end
			local okAll = true
			for i = 1, shop.N do
				local cu, cd
				for j = 0, g.H - 1 do
					for ii = 0, g.W - 1 do
						if not cu and g.free[j * g.W + ii + 1] and G.canTake(shop, i, g.u0 + ii + 0.5, ROOT_UP, g.d0 + j + 0.5, Shops.Take.Reach) then
							cu, cd = g.u0 + ii + 0.5, g.d0 + j + 0.5
						end
					end
				end
				put(cu, cd)
				C:frame()
				for k = 1, shop.N do
					local want = G.canTake(shop, k, cu, ROOT_UP, cd, Shops.Take.Reach)
					if prompts[k].Enabled ~= want then okAll = false end
				end
				if i == 1 then
					local before = #C.sent
					prompts[1].Triggered:fire(C.me)
					T.ok(#C.sent == before + 1 and C.sent[#C.sent][1] == "StoreTake" and C.sent[#C.sent][2] == 1, id .. ": the held prompt sends StoreTake(1)")
					-- (S2) unanswered (the thing still there, the prompt still on): ONE retry 0.35 s on, never a second
					C:run(0.5)
					local again = 0
					for k = before + 2, #C.sent do
						if C.sent[k][1] == "StoreTake" and C.sent[k][2] == 1 then again += 1 end
					end
					C:run(1.0)
					T.ok(again == 1 and #C.sent == before + 2, string.format("%s (S2): an unanswered press is sent once more, once (%d, %d)", id, again, #C.sent - before))
				end
			end
			T.ok(okAll, id .. ": every prompt is on exactly where the take rule (StoreGuard.canTake, reach 4) says")
			-- taken: hidden, the readout, the pay
			C.me:SetAttribute("StorePlace", id)
			C.me:SetAttribute("StoreTaken", 5) -- (things 1 and 3)
			C:frame()
			dbg = Shelf.debug()
			T.ok(dbg.shown == shop.N - 2 and dbg.taken == 2 and dbg.pay == BH.pay(place, 2) and prompts[1].Enabled == false and prompts[3].Enabled == false, string.format("%s: two taken: %d shown, the readout says 2 and $%d", id, shop.N - 2, BH.pay(place, 2)))
			-- (S2) something held: EVERY prompt's hold is 0 from this frame (a press takes it); the word stays
			local zero = 0
			for k = 1, shop.N do
				if prompts[k].HoldDuration == 0 and prompts[k].ActionText == "Steal" then zero += 1 end
			end
			T.ok(zero == shop.N and dbg.hold == 0, string.format("%s (S2): with something held all %d prompts hold 0 (%d) the same frame", id, shop.N, zero))
			local gui = C.gui:FindFirstChild("StoreBag")
			T.ok(gui ~= nil and gui.Enabled == true and countDesc(gui, "Frame") >= shop.N, id .. ": the readout is up, a pip a thing")
			if gui then
				local gold = 0
				for _, d in gui:GetDescendants() do
					if d.ClassName == "Frame" and d.Name:sub(1, 3) == "Pip" and d.BackgroundColor3 == H.Color3.fromRGB(236, 190, 80) then gold += 1 end
				end
				T.ok(gold == 2, id .. ": two pips gold")
			end
			-- in the guard's arms, in another quest: no prompt
			put(g.u0 + (g.W // 2) + 0.5, g.d0 + 2.5)
			C.me:SetAttribute("StoreCarried", id)
			C:frame()
			T.ok(Shelf.debug().prompts == 0, id .. ": no prompt while the guard carries me")
			C.me:SetAttribute("StoreCarried", nil)
			C.me:SetAttribute("StoreTaken", nil)
			C.me:SetAttribute("StorePlace", nil)
			C.me:SetAttribute("MissionId", "theo_run")
			C:frame()
			T.ok(Shelf.debug().prompts == 0 and Shelf.debug().shown == shop.N, id .. ": in another quest: the things are there, no prompt")
			-- (S2) nothing held again (as after a catch): every prompt is back to the first hold
			local firstAll = 0
			for k = 1, shop.N do
				if math.abs(prompts[k].HoldDuration - 0.75 * 24 / shop.N) < 1e-9 then firstAll += 1 end
			end
			T.ok(firstAll == shop.N, string.format("%s (S2): nothing held: all %d prompts hold the first hold again (%d)", id, shop.N, firstAll))
			-- a getaway of mine, the wait: nothing on the shelves, no readout
			C.me:SetAttribute("MissionId", place.mission)
			C:frame()
			T.ok(Shelf.debug().shown == 0 and gui and gui.Enabled == false, id .. ": during my getaway nothing is shown")
			C.me:SetAttribute("MissionId", nil)
			C.me:SetAttribute(place.readyAttr, C.serverTime + 300)
			C:frame()
			T.ok(Shelf.debug().shown == 0 and Shelf.debug().prompts == 0, id .. ": during the store's wait nothing is shown")
			C.me:SetAttribute(place.readyAttr, nil)
			-- outside: StoreInside cleared
			put(du, -3)
			C:frame()
			T.ok(Shelf.debug().inside == nil and C.me:GetAttribute("StoreInside") == nil, id .. ": on the sidewalk StoreInside is cleared")
			-- a bag on another carrier
			local other = C:other("mate" .. id, 500 + #C.Players.__children, BH.toWorld(o, 0, ROOT_UP, 12))
			other:SetAttribute("StorePlace", id)
			other:SetAttribute("StoreTaken", 7)
			C:run(0.5)
			T.ok(Shelf.debug().bags == 1, id .. ": a bag on the other carrier's back")
			other:SetAttribute("StoreTaken", nil)
			C:run(0.5)
			T.ok(Shelf.debug().bags == 0, id .. ": gone when they hold nothing")
			other:Destroy()
			T.ok(#C.errors == 0, id .. ": no error" .. (if C.errors[1] then " (" .. C.errors[1] .. ")" else ""))
		end
	end
	if pass == 1 then
		local fx = C.workspace:FindFirstChild("StoreShelfFx")
		T.ok(fx ~= nil, "with the prop templates in ReplicatedStorage")
		-- back at the Mini Mart: its "goods" are clones of the template on a gold tray
		local place = BH.place("downtown1")
		local o = C.frames.downtown1
		C.camera.CFrame = CF.new(BH.toWorld(o, 0, 12, 4))
		C:character(C.me, BH.toWorld(o, 0, ROOT_UP, 8))
		C:run(1.2)
		fx = C.workspace:FindFirstChild("StoreShelfFx")
		local clones, trays = 0, 0
		for _, d in fx:GetDescendants() do
			if d.ClassName == "Model" and d.Name == "SupermarketShelfA" then clones += 1 end
			if d.ClassName == "Part" and d.Name:sub(1, 4) == "Tray" then trays += 1 end
		end
		T.ok(Shelf.debug().place == "downtown1" and clones == 6 and trays == 6, "the Mini Mart's six \"goods\" are clones of the prop template, each on a tray (" .. clones .. ", " .. trays .. ")")
		local bad = 0
		for _, d in fx:GetDescendants() do
			if F.BASEPARTS[d.ClassName] and (d.CanCollide or d.CanTouch or d.CanQuery or d.CastShadow or not d.Anchored) then bad += 1 end
		end
		T.ok(bad == 0, "nothing drawn for the shelves collides, is touched, queried or casts a shadow; all anchored")
	else
		local fx = C.workspace:FindFirstChild("StoreShelfFx")
		local clones = 0
		for _, d in fx:GetDescendants() do
			if d.ClassName == "Model" then clones += 1 end
		end
		T.ok(clones == 0, "without the templates no clone is made (the drawings stand in)")
	end
end

-- the walk-up flag
do
	local C = client()
	local BH, Shops, G = C:shared("BankHeist"), C:shared("StoreShops"), C:shared("StoreGuard")
	Shops.Take.WalkUp = true
	C:controller("BankHeistController"):Start()
	local Shelf = C:controller("StoreShelfController")
	Shelf:Start()
	local place = BH.place("summit2")
	local shop = Shops.Shops[place.shop]
	local o = C.frames.summit2
	local it = shop.items[1]
	C.camera.CFrame = CF.new(BH.toWorld(o, 0, 12, 4))
	C:character(C.me, BH.toWorld(o, it.u + 2.5, ROOT_UP, it.d))
	C:run(1.0)
	local fx = C.workspace:FindFirstChild("StoreShelfFx")
	T.ok(fx ~= nil and countDesc(fx, "ProximityPrompt") == 0 and #C.sent == 0, "Take.WalkUp: no prompt is made; nothing is sent on arriving")
	C:run(24 / shop.N + 0.3)
	T.ok(#C.sent >= 1 and C.sent[1][1] == "StoreTake" and C.sent[1][2] == 1, "Take.WalkUp: standing in reach for the hold sends StoreTake(1)")
	T.ok(#C.errors == 0, "Take.WalkUp: no error" .. (if C.errors[1] then " (" .. C.errors[1] .. ")" else ""))
end

---------------------------------------------------------------------------------------------------------------------
-- THE BANK CONTROLLER AT A SHOP
---------------------------------------------------------------------------------------------------------------------
do
	local C = client()
	local BH = C:shared("BankHeist")
	local Bank = C:controller("BankHeistController")
	Bank:Start()
	local place = BH.place("coral1")
	local o = C.frames.coral1
	C.camera.CFrame = CF.new(BH.toWorld(o, 0, 12, 4))
	C:character(C.me, BH.toWorld(o, 0, ROOT_UP, 10))
	C:run(1.2)
	local dbg = Bank.debug()
	T.ok(dbg.place == "coral1" and dbg.beams == 0 and dbg.emitters == 0 and dbg.holding == false and dbg.run == false, "the bank controller draws a shop with no beam and no housing")
	local fx = C.workspace:FindFirstChild("BankHeistFx")
	local lamp = fx and fx:FindFirstChildWhichIsA("PointLight", true)
	T.ok(fx ~= nil and countDesc(fx, "Part") == 1 and lamp ~= nil and lamp.Enabled == false, "... one anchor part (the wait's time over the till, the alarm lamp), the lamp off")
	T.ok(Bank.ITEMS and Bank.ITEMS.none and Bank.ITEMS.cashbag and Bank.ITEMS.diamond, "its item drawings are handed out (ITEMS), with the kind `none`")
	-- my getaway from this shop: RUN comes up, the lamp pulses, the siren is wanted
	C.me:SetAttribute("MissionId", place.mission)
	C:run(0.3)
	dbg = Bank.debug()
	T.ok(dbg.run == true and dbg.alarmWanted == true and lamp.Enabled == true, "leaving a shop with something (its getaway on): RUN, the lamp, the siren")
	C:run(3.2)
	T.ok(Bank.debug().run == false and lamp.Enabled == true, "RUN goes after its 3 s; the lamp pulses on through the getaway")
	C.me:SetAttribute("MissionId", nil)
	C:run(0.2)
	T.ok(lamp.Enabled == false and Bank.debug().alarmWanted == false, "the getaway over: lamp and siren off")
	-- a wait: its time over the till
	C.me:SetAttribute(place.readyAttr, C.serverTime + 125)
	C:run(0.2)
	local bb = fx:FindFirstChildWhichIsA("BillboardGui", true)
	local label = bb and bb:FindFirstChildWhichIsA("TextLabel", true)
	T.ok(bb and bb.Enabled == true and label and (label.Text == "2:05" or label.Text == "2:04"), "the store's wait stands over the till as m:ss (" .. tostring(label and label.Text) .. ")")
	T.ok(#C.errors == 0, "the bank controller at a shop: no error" .. (if C.errors[1] then " (" .. C.errors[1] .. ")" else ""))
end

---------------------------------------------------------------------------------------------------------------------
-- THE GUARD, at every shop
---------------------------------------------------------------------------------------------------------------------
local lensFrames, apexMovesAll = 0, 0 -- (S3)
for pass, templates in { true, false } do
	local C = client({ templates = templates })
	local BH, Shops, G = C:shared("BankHeist"), C:shared("StoreShops"), C:shared("StoreGuard")
	local Guard = C:controller("StoreGuardController")
	Guard:Start()
	local R = G.Rules
	for _, place in BH.Places do
		if place.shop and (pass == 1 or place.id == "downtown1") then
			local id = place.id
			local shop = Shops.Shops[place.shop]
			local o, part = C.frames[id], C.parts[id]
			local du, dd = G.door(shop)
			for _, a in { "GuardMode", "GuardT0", "GuardWho", "GuardH", "GuardAt" } do part:SetAttribute(a, nil) end
			C:character(C.me, BH.toWorld(o, du, ROOT_UP, dd))
			C.camera.CFrame = CF.new(BH.toWorld(o, du, 12, dd - 8))
			C:run(1.5)
			local dbg = Guard.debug()
			T.ok(#C.errors == 0, id .. ": the guard's frames run with no error" .. (if C.errors[1] then " (" .. C.errors[1] .. ")" else ""))
			if #C.errors > 0 then break end
			T.ok(dbg.place == id and dbg.built == true and dbg.mode == "patrol", id .. ": the guard is built and on his round")
			local fx = C.workspace:FindFirstChild("StoreGuardFx")
			local body = fx and fx:FindFirstChild("Guard")
			-- (S2: ONE MeshPart "Light", no Beam; S1 held 14 beams)
			local lp = fx and fx:FindFirstChild("Light")
			T.ok(body ~= nil and countDesc(fx, "Beam") == 0 and lp ~= nil and lp.ClassName == "MeshPart" and countDesc(fx, "SpotLight") == 1 and countDesc(fx, "PointLight") == 0 and Guard.debug().patch == "mesh", id .. ": his body, ONE lit patch part (a MeshPart from an EditableMesh), no beam, one light")
			if not body then continue end
			T.ok((body:FindFirstChild("Torch") ~= nil) == templates, id .. ": the torch is in his hand when its template is there (" .. tostring(templates) .. ")")
			local bang = body:FindFirstChild("Seen", true)
			T.ok(bang ~= nil and bang.Enabled == false, id .. ": the \"!\" board is made, off")
			local hum = body:FindFirstChildOfClass("Humanoid")
			local an = hum and hum:FindFirstChildOfClass("Animator")
			T.ok(an ~= nil and an.__tracks ~= nil and #an.__tracks >= 1, id .. ": a stock clip is playing on his Animator")
			-- on his round by the clock: over a whole round the drawn guard stays within a stud of StoreGuard.pose0
			local P = G.patrol(shop)
			local worst, worstLight, beamsOff = 0, 0, 0
			local PS = { frames = 0, worst = 0, past = 0, down = 0, flat = 0, count = true, apexWrong = 0, apexWorst = 0, clamped = 0, apexUp = math.huge, dbg = nil, apexMoves = 0, lastApex = nil } -- (S2; S3: the apex)
			weld(C, body, Guard, o) -- (S3)
			local frames = math.floor(P.period * 30)
			for _ = 1, frames do
				C:frame()
				dbg = Guard.debug()
				local gu, gd = G.pose0(shop, C.serverTime)
				worst = math.max(worst, math.sqrt((dbg.u - gu) ^ 2 + (dbg.d - gd) ^ 2))
				worstLight = math.max(worstLight, dbg.light)
				-- his root is where the drawn (u, d) says, in the shop's frame
				local root = body.HumanoidRootPart
				local l = o:PointToObjectSpace(root.Position)
				if math.abs(l.X - dbg.u) > 0.01 or math.abs(-l.Z - dbg.d) > 0.01 then beamsOff += 1 end
				PS.dbg = dbg
				patchFrame(lp, o, shop, G, R, PS, dbg.patchAt)
			end
			T.ok(PS.frames >= frames and PS.worst <= R.PatchMove + 1e-6 and PS.past == 0 and PS.down == 0 and PS.flat == 0 and PS.count == true,
				string.format("%s (S2, S3): over a whole round (%d frames) the shape's rim IS StoreGuard.patch's on the floor (worst %.3f, moved only past %.2f), %d past a wall, %d faces without their twin, %d rim points off the floor's plane, apex + %d rim points",
					id, PS.frames, PS.worst, R.PatchMove, PS.past, PS.down, PS.flat, R.FanRays + 1))
			T.ok(PS.apexWrong == 0 and PS.apexWorst <= R.ApexMove + 0.02 and PS.apexUp > 1,
				string.format("%s (S3): every frame the apex vertex is the torch's lens (%s; kept in the room in %d frames) within %.3f (ApexMove %.2f + float32), %.1f or more over the floor",
					id, if templates then "the torch's -Z end" else "no torch model: the right hand", PS.clamped, PS.apexWorst, R.ApexMove, PS.apexUp))
			lensFrames += PS.frames
			apexMovesAll += PS.apexMoves
			T.ok(lp.Transparency == R.PatchAlpha and lp.Material == roblox.Enum.Material.SmoothPlastic and lp.Material ~= roblox.Enum.Material.Neon and lp.Color == H.Color3.fromRGB(255, 240, 200)
				and rawget(lp.__props, "DoubleSided") == nil and lp.Anchored == true and lp.CanCollide == false and lp.CanTouch == false and lp.CanQuery == false and lp.CastShadow == false and Guard.debug().beams == R.FanRays + 1,
				string.format("%s (S2, S3): one colour, transparency %.2f, SmoothPlastic (no Neon), DoubleSided never written (S3: the twin faces), anchored, colliding / touching / queried by nothing, no shadow; %d rim points lit", id, R.PatchAlpha, Guard.debug().beams))
			-- he stands still: nothing is written (no vertex moved, the part's CFrame the same value object)
			do
				local m = lp.__props.__mesh
				local moves, cfWas = m.moves, lp.__props.CFrame
				for _ = 1, 30 do
					C:frame(0)
				end
				T.ok(m.moves == moves and rawequal(lp.__props.CFrame, cfWas), id .. " (S2): standing still for 30 frames: no vertex moved, the part not written")
			end
			T.ok(worst < 1.0, string.format("%s: on his round the drawn guard is never over a stud from StoreGuard.pose0 (worst %.2f)", id, worst))
			T.ok(worstLight <= R.LightRange and beamsOff == 0, string.format("%s: the hand light never over %d (%.1f); his root is where his place says", id, R.LightRange, worstLight))
			-- (S2: S1's check of the 14 beams' lengths and flatness is replaced by the patch checks above)
			dbg = Guard.debug()
			-- "!" and the reports: alert, then (S3) a CHARGE along the line the server gives (S2: a chase on reports)
			local gu, gd = dbg.u, dbg.d
			part:SetAttribute("GuardWho", C.me.UserId)
			part:SetAttribute("GuardH", 90)
			part:SetAttribute("GuardAt", V3.new(gu, gd, C.serverTime % 4096))
			part:SetAttribute("GuardMode", "alert")
			C:run(0.3)
			T.ok(Guard.debug().mode == "alert" and bang.Enabled == true, id .. ": alert: \"!\" over his head")
			-- the server's line: from where he stands toward the door's cell, its length by chargeLine
			local hRun = math.floor(math.deg(math.atan2(dd - gd, du - gu)) * 10 + 0.5) / 10
			local lenRun = G.chargeLine(shop, gu, gd, hRun)
			local t0Run = C.serverTime
			part:SetAttribute("GuardLen", lenRun)
			part:SetAttribute("GuardRun", V3.new(gu, gd, t0Run % 4096))
			part:SetAttribute("GuardH", hRun)
			part:SetAttribute("GuardMode", "charge")
			local worstOn, worstAt, frames2, sawRun = 0, 0, 0, false
			for _ = 1, math.floor((lenRun / R.Run + 0.6) * 30) do
				C:frame()
				frames2 += 1
				local d2 = Guard.debug()
				local want = math.clamp(R.Run * (C.serverTime - R.Behind - t0Run), 0, lenRun)
				local wu, wd = G.chargeAt(gu, gd, hRun, want)
				local a = math.rad(hRun)
				worstOn = math.max(worstOn, math.abs((d2.u - gu) * -math.sin(a) + (d2.d - gd) * math.cos(a)))
				worstAt = math.max(worstAt, math.sqrt((d2.u - wu) ^ 2 + (d2.d - wd) ^ 2))
				for _, an2 in body:GetDescendants() do
					if an2.ClassName == "Animator" then
						for _, t in an2.__tracks or {} do
							if t.IsPlaying and t.Animation and t.Animation.AnimationId == C:shared("PedConfig").Anims.Run then sawRun = true end
						end
					end
				end
			end
			dbg = Guard.debug()
			T.ok(dbg.mode == "charge" and worstOn < 1e-4 and worstAt < 0.005 and bang.Enabled == true and sawRun,
				string.format("%s (S3): in a charge he is drawn ON the line every frame (%d frames, %.1e off it) at the clock's place, Behind s late (%.1e from it), running, \"!\" up", id, frames2, worstOn, worstAt))
			-- the line's end: "stop": he stands there, "!" off, his light on
			part:SetAttribute("GuardMode", "stop")
			C:run(0.4)
			dbg = Guard.debug()
			local eu, ed = G.chargeAt(gu, gd, hRun, lenRun)
			T.ok(dbg.mode == "stop" and math.sqrt((dbg.u - eu) ^ 2 + (dbg.d - ed) ^ 2) < 0.005 and bang.Enabled == false and lp.Transparency == R.PatchAlpha and Guard.debug().beams == R.FanRays + 1,
				string.format("%s (S3): at the line's end (stop) he stands at its end (%.4f off; line %.2f), no \"!\" (%s), his light on (%.2f, %d rim points)", id,
					math.sqrt((dbg.u - eu) ^ 2 + (dbg.d - ed) ^ 2), lenRun, tostring(bang.Enabled), lp.Transparency, Guard.debug().beams))
			local tu, td = eu, ed
			part:SetAttribute("GuardAt", V3.new(tu, td, C.serverTime % 4096))
			part:SetAttribute("GuardRun", nil)
			part:SetAttribute("GuardLen", nil)
			-- the catch: the caught player's root goes onto his shoulder
			local victim = C:other("caught" .. id, 900 + #C.Players.__children, BH.toWorld(o, tu + 2, ROOT_UP, td))
			local vroot = victim.Character.HumanoidRootPart
			vroot.Anchored = true
			victim:SetAttribute("StoreCarried", id)
			local was = vroot.CFrame
			part:SetAttribute("GuardWho", victim.UserId)
			part:SetAttribute("GuardMode", "grab")
			C:run(R.Grab + 0.2)
			part:SetAttribute("GuardMode", "carry")
			C:run(0.3)
			dbg = Guard.debug()
			local groot = body.HumanoidRootPart
			local rel = groot.CFrame:PointToObjectSpace(vroot.Position)
			T.ok(dbg.carrying == true and vroot.CFrame ~= was and rel.X < 0 and rel.Y > 1 and rel.Magnitude < 5 and bang.Enabled == false, string.format("%s: the caught player lies over his left shoulder (%.1f left, %.1f up of his root)", id, -rel.X, rel.Y))
			T.ok(math.abs(vroot.CFrame.LookVector.Y + 1) < 1e-3, id .. ": ... face down")
			T.ok(Guard.debug().beams == 0 and Guard.debug().light == 0 and lp.Transparency == 1, id .. ": no light with someone in his arms (S2: the patch unseen)")
			local hip = victim.Character:FindFirstChild("RightHip", true)
			T.ok(hip ~= nil and hip.Transform ~= CF.new(), id .. ": the caught player's limbs hang (their joints are written)")
			local rs = body:FindFirstChild("RightShoulder", true)
			T.ok(rs ~= nil and rs.Transform ~= CF.new(), id .. ": his torch arm is posed after the Animator")
			-- let go, back on his round
			vroot.Anchored = false
			victim:SetAttribute("StoreCarried", nil)
			local at = vroot.CFrame
			part:SetAttribute("GuardMode", "back")
			C:run(0.3)
			T.ok(vroot.CFrame == at, id .. ": once let go their root is left alone")
			part:SetAttribute("GuardMode", nil)
			part:SetAttribute("GuardWho", nil)
			part:SetAttribute("GuardAt", nil)
			part:SetAttribute("GuardT0", C.serverTime - 3)
			C:run(1.5)
			dbg = Guard.debug()
			local ju, jd = G.pose0(shop, 3 + 1.5)
			T.ok(dbg.mode == "patrol" and math.sqrt((dbg.u - ju) ^ 2 + (dbg.d - jd) ^ 2) < 1.0, id .. ": back on his round by the new clock (GuardT0)")
			victim:Destroy()
			T.ok(#C.errors == 0, id .. ": no error" .. (if C.errors[1] then " (" .. C.errors[1] .. ")" else ""))
		end
	end
	if pass == 1 then
		local d = C.described
		T.ok(d ~= nil and d.Head == G.Look.head and d.HairAccessory == tostring(G.Look.hair) and d.HatAccessory == tostring(G.Look.hat), "he is dressed from StoreGuard.Look: the game's own head, hair and cap")
		-- (S2) one EditableMesh a shop drawn; each one destroyed (its memory back) when the next shop took over
		local live = 0
		for _, m in C.meshes do
			if not m.destroyed then live += 1 end
		end
		T.ok(#C.meshes == 11 and live == 1 and not C.meshes[#C.meshes].destroyed, string.format("(S2) nine shops drawn: nine meshes made, %d still alive (the last shop's)", live))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- (S2) THE FALLBACK: no mesh can be made (the API errors: Mesh / Image APIs off in a published game; or
-- CreateEditableMesh returns nil: the device's editable memory budget is full): ROUND 2: the same polygon as a fan of
-- pooled WedgeParts
---------------------------------------------------------------------------------------------------------------------
-- (plane geometry: the area two triangles { {x, y} x 3 } share, by clipping one to the other)
local function polyArea(p)
	local s = 0
	for i = 1, #p do
		local q, r = p[i], p[i % #p + 1]
		s += q[1] * r[2] - r[1] * q[2]
	end
	return math.abs(s) / 2
end
local function overlapArea(p, q)
	local s0 = (q[2][1] - q[1][1]) * (q[3][2] - q[1][2]) - (q[2][2] - q[1][2]) * (q[3][1] - q[1][1])
	local clip = if s0 < 0 then { q[1], q[3], q[2] } else q
	local out = p
	for i = 1, 3 do
		local a, b = clip[i], clip[i % 3 + 1]
		local function inside(pt) return (b[1] - a[1]) * (pt[2] - a[2]) - (b[2] - a[2]) * (pt[1] - a[1]) >= -1e-12 end
		local function cut(p1, p2)
			local x1, y1, x2, y2, x3, y3, x4, y4 = p1[1], p1[2], p2[1], p2[2], a[1], a[2], b[1], b[2]
			local den = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4)
			if math.abs(den) < 1e-15 then return { x1, y1 } end
			local t = ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / den
			return { x1 + t * (x2 - x1), y1 + t * (y2 - y1) }
		end
		local input = out
		out = {}
		if #input == 0 then break end
		local s = input[#input]
		for _, e in input do
			if inside(e) then
				if not inside(s) then table.insert(out, cut(s, e)) end
				table.insert(out, e)
			elseif inside(s) then
				table.insert(out, cut(s, e))
			end
			s = e
		end
	end
	return if #out >= 3 then polyArea(out) else 0
end
-- (S3) the distance from a point to a triangle in space
function ptTri(p, a, b, c)
	local ab, ac, ap = b - a, c - a, p - a
	local d1, d2 = ab:Dot(ap), ac:Dot(ap)
	if d1 <= 0 and d2 <= 0 then return (p - a).Magnitude end
	local bp = p - b
	local d3, d4 = ab:Dot(bp), ac:Dot(bp)
	if d3 >= 0 and d4 <= d3 then return (p - b).Magnitude end
	local vc = d1 * d4 - d3 * d2
	if vc <= 0 and d1 >= 0 and d3 <= 0 then
		local v = d1 / (d1 - d3)
		return (p - (a + ab * v)).Magnitude
	end
	local cp = p - c
	local d5, d6 = ab:Dot(cp), ac:Dot(cp)
	if d6 >= 0 and d5 <= d6 then return (p - c).Magnitude end
	local vb = d5 * d2 - d1 * d6
	if vb <= 0 and d2 >= 0 and d6 <= 0 then
		local w = d2 / (d2 - d6)
		return (p - (a + ac * w)).Magnitude
	end
	local va = d3 * d6 - d5 * d4
	if va <= 0 and (d4 - d3) >= 0 and (d5 - d6) >= 0 then
		local w = (d4 - d3) / ((d4 - d3) + (d5 - d6))
		return (p - (b + (c - b) * w)).Magnitude
	end
	local nrm = ab:Cross(ac)
	return math.abs(ap:Dot(nrm.Unit))
end
for _, how in { "error", "nil" } do
	local C = client({ mesh = how })
	local BH, Shops, G = C:shared("BankHeist"), C:shared("StoreShops"), C:shared("StoreGuard")
	local Guard = C:controller("StoreGuardController")
	Guard:Start()
	local R = G.Rules
	local shopsSeen, okAll, notes = 0, true, {}
	local stats = { lit = 0, pair = 0, cover = 0, sizes = 0, redraws = 0, seconds = 0, apexSizes = 0, rimSizes = 0 }
	for _, place in BH.Places do
		if place.shop then
			local id = place.id
			local shop = Shops.Shops[place.shop]
			local o, part = C.frames[id], C.parts[id]
			local du, dd = G.door(shop)
			for _, a in { "GuardMode", "GuardT0", "GuardWho", "GuardH", "GuardAt" } do part:SetAttribute(a, nil) end
			C:character(C.me, BH.toWorld(o, du, ROOT_UP, dd))
			C.camera.CFrame = CF.new(BH.toWorld(o, du, 12, dd - 8))
			C:run(1.5)
			local fx = C.workspace:FindFirstChild("StoreGuardFx")
			local folder = fx and fx:FindFirstChild("Light")
			local pool = {}
			if folder and folder.ClassName == "Folder" then
				for _, w in folder:GetChildren() do
					if w.ClassName == "WedgePart" then table.insert(pool, w) end
				end
			end
			local dbg = Guard.debug()
			-- (ROUND 2) over a whole round, 10 frames a second: the seen wedges ARE the polygon StoreGuard.patch gives where
			-- the drawn shape stands (area within 1 % + 0.5 studs2: a rim point lags by up to PatchMove), every corner in
			-- the room, each lying flat with its top at PatchLift; one colour, transparency, material; no two overlap
			-- (pairwise, every 10th lit frame); the pool never grows
			local worstOut, worstCover, worstTop, worstPair, lit, notFlat, wrongLook, grew = 0, 0, 0, 0, 0, 0, 0, 0
			local apexOff, sizeWrites, redraws, seconds, apexSizes, rimSizes, lastApex = 0, 0, 0, 0, 0, 0, nil -- (S3)
			local body = fx and fx:FindFirstChild("Guard")
			weld(C, body, Guard, o)
			local lastSize = {}
			for i, w in pool do lastSize[i] = w.__props.Size end
			for f = 1, math.floor(G.patrol(shop).period * 10) do
				C:frame(0.1)
				seconds += 0.1
				dbg = Guard.debug()
				-- (S3) what the fan wrote this frame: re-sized wedges
				local re = 0
				for i, w in pool do
					if not rawequal(w.__props.Size, lastSize[i]) then
						re += 1
						lastSize[i] = w.__props.Size
					end
				end
				sizeWrites += re
				-- (the apex redrawn this frame: every wedge re-sized for it; the rest of the writes are the rim's, as in S2)
				local ap = dbg.apex
				if lastApex and (ap[1] ~= lastApex[1] or ap[2] ~= lastApex[2] or ap[3] ~= lastApex[3]) then
					redraws += 1
					apexSizes += re
				else
					rimSizes += re
				end
				lastApex = table.clone(ap)
				if countDesc(fx, "WedgePart") ~= 2 * R.FanRays then grew += 1 end
				local tris, sum = {}, 0
				for _, w in pool do
					if w.Transparency < 1 then
						local s, cf = w.Size, w.CFrame
						local t3 = {}
						for _, c in { V3.new(0, -s.Y / 2, s.Z / 2), V3.new(0, -s.Y / 2, -s.Z / 2), V3.new(0, s.Y / 2, s.Z / 2) } do
							local p = o:PointToObjectSpace(cf * c)
							table.insert(t3, cf * c)
							worstOut = math.max(worstOut, math.max(p.X - shop.U, -shop.U - p.X, shop.d0 + p.Z, -p.Z - shop.D, 0))
						end
						sum += s.Y * s.Z / 2
						table.insert(tris, t3)
						if w.Material ~= roblox.Enum.Material.SmoothPlastic or w.Transparency ~= R.PatchAlpha or w.Color ~= H.Color3.fromRGB(255, 240, 200) or w.CastShadow or w.CanCollide or w.CanTouch or w.CanQuery or not w.Anchored then wrongLook += 1 end
					end
				end
				if #tris > 0 then
					lit += 1
					-- (S3) the slanted shape as drawn: the apex as drawn, the rim of StoreGuard.patch where the shape stands
					local at = dbg.patchAt
					local poly = G.patch(shop, at[1], at[2], at[3], R.FanRays)
					local pcf = o * CF.new(at[1], R.PatchLift, -at[2]) * CF.Angles(0, math.rad(at[3]), 0)
					local A = pcf * V3.new(dbg.apex[1], dbg.apex[2], dbg.apex[3])
					local rim = {}
					for k = 0, R.FanRays do
						rim[k + 1] = o * V3.new(poly[2 * k + 3], R.PatchLift, -poly[2 * k + 4])
					end
					local area = 0
					local faces = {}
					for k = 1, R.FanRays do
						area += (rim[k] - A):Cross(rim[k + 1] - A).Magnitude / 2
						faces[k] = { A, rim[k], rim[k + 1] }
					end
					worstCover = math.max(worstCover, math.abs(sum - area) - 0.01 * area)
					-- every wedge's corners lie on the shape (its middle plane PatchThick / 2 under a face): the nearest face
					for _, t3 in tris do
						for _, q in t3 do
							local best = math.huge
							for _, fc in faces do
								best = math.min(best, ptTri(q, fc[1], fc[2], fc[3]))
							end
							worstTop = math.max(worstTop, best)
						end
					end
					-- the apex as drawn: within ApexStep of the lens (in the shape's frame, each axis)
					if dbg.lens then
						local want = apexFor(dbg.lens, o, shop, pcf, R)
						apexOff = math.max(apexOff, math.abs(want.X - dbg.apex[1]), math.abs(want.Y - dbg.apex[2]), math.abs(want.Z - dbg.apex[3]))
					end
					if dbg.beams ~= R.FanRays + 1 then wrongLook += 1 end
				end
			end
			-- he stands still: nothing written
			local was = {}
			for i, w in pool do was[i] = { w.__props.CFrame, w.__props.Size, w.__props.Transparency } end
			for _ = 1, 30 do C:frame(0) end
			local wrote = 0
			for i, w in pool do
				if not rawequal(w.__props.CFrame, was[i][1]) or not rawequal(w.__props.Size, was[i][2]) or w.__props.Transparency ~= was[i][3] then wrote += 1 end
			end
			-- in his arms: all unseen; back on his round: seen again
			part:SetAttribute("GuardMode", "carry")
			C:run(0.2)
			local seenCarry = 0
			for _, w in pool do if w.Transparency < 1 then seenCarry += 1 end end
			part:SetAttribute("GuardMode", nil)
			C:run(0.3)
			local ok = folder ~= nil and #pool == 2 * R.FanRays and countDesc(fx, "Beam") == 0
				and dbg.patch == "wedge" and lit > 0 and worstOut < 0.011 and worstCover <= 0.5 and worstTop < R.PatchMove + R.PatchThick / 2 + 0.02
				and apexOff <= R.ApexStep + 0.02 and wrongLook == 0 and grew == 0 and wrote == 0 and seenCarry == 0
			if not ok then
				okAll = false
				table.insert(notes, string.format("%s: pool %d patch %s lit %d out %.3f cover %.3f on-shape %.4f apex %.3f look %d grew %d wrote %d carry %d",
					id, #pool, tostring(dbg.patch), lit, worstOut, worstCover, worstTop, apexOff, wrongLook, grew, wrote, seenCarry))
			end
			if how == "error" then print(string.format("    %s (frame at %.0f, %.0f): worst corner out %.4f, off the shape %.4f, apex %.3f from the lens; a second: %.2f apex redraws (%.1f wedges re-sized for them), %.1f wedges re-sized for the rim (S2's own cost)", id, o.Position.X, o.Position.Z, worstOut, worstTop, apexOff, redraws / seconds, apexSizes / seconds, rimSizes / seconds)) end
			stats.sizes += sizeWrites
			stats.redraws += redraws
			stats.apexSizes += apexSizes
			stats.rimSizes += rimSizes
			stats.seconds += seconds
			stats.lit += lit
			stats.pair = math.max(stats.pair, worstPair)
			stats.cover = math.max(stats.cover, worstCover)
			shopsSeen += 1
		end
	end
	print(string.format("  (S2 ROUND 2, S3) fallback %s: %d lit frames in nine shops, the fan's area beyond 1 %% of the slanted shape's by at most %.3f; while he walks his round (the stand-in arm), a second: %.2f apex redraws re-sizing %.1f wedges, %.1f wedges re-sized for the rim (S2's own), %.1f in all",
		how, stats.lit, stats.cover, stats.redraws / stats.seconds, stats.apexSizes / stats.seconds, stats.rimSizes / stats.seconds, stats.sizes / stats.seconds))
	if how == "error" then
		FAN_COST = { redraws = stats.redraws / stats.seconds, apexSizes = stats.apexSizes / stats.seconds, rimSizes = stats.rimSizes / stats.seconds }
	end
	T.ok(okAll and shopsSeen == 11 and #C.meshes == 0, string.format("(S2 ROUND 2, S3) CreateEditableMesh %s: in all nine shops over a whole round (%d lit frames) the light is the SAME slanted shape (apex at the lens, rim his sight on the floor) as a fan of %d pooled WedgeParts in one Folder: area = the shape's (within 1 %% + 0.5), every corner on it, the apex within ApexStep %.2f of the lens, none past a wall, SmoothPlastic %.2f in LIGHT, nothing written while he stands, unseen in his arms; no MeshPart, no beam%s",
		if how == "error" then "erroring" else "returning nil", stats.lit, 2 * R.FanRays, R.ApexStep, R.PatchAlpha, if notes[1] then " (" .. notes[1] .. ")" else ""))
	T.ok(#C.errors == 0, "(S2) fallback " .. how .. ": no error" .. (if C.errors[1] then " (" .. C.errors[1] .. ")" else ""))
end

---------------------------------------------------------------------------------------------------------------------
-- THE REAL API: every property name the three scripts (and CineRig / IntroCast under them) wrote on a stand-in, and
-- every name they read that the stand-in knew nothing of, against Roblox's own class list (tools/s1_fake.luau `api`)
---------------------------------------------------------------------------------------------------------------------
do
	local badW, badR, readOnly = F.api.problems(API_ALLOW)
	local w, r, c = F.api.count()
	print(string.format("  the API (Roblox %s): %d names written, %d read unknown to the stand-in, on %d classes", F.api.version, w, r, c))
	T.ok(#badW == 0, "every property written exists on its class in Roblox (" .. table.concat(badW, ", ") .. ")")
	T.ok(#badR == 0, "every name read off an instance is a property of its class in Roblox (" .. table.concat(badR, ", ") .. ")")
	T.ok(#readOnly == 0, "no property written is one a script cannot write (" .. table.concat(readOnly, ", ") .. ")")
	local strangers = F.api.strangers()
	T.ok(#strangers == 0, "every class a stand-in was made of is a Roblox class (" .. table.concat(strangers, ", ") .. ")")
	-- (the teeth: a wrong name is told from a right one)
	T.ok(F.api.isProperty("ProximityPrompt", "HoldDuration") == true and F.api.isProperty("ProximityPrompt", "HoldTime") == false
		and F.api.isProperty("Beam", "Width0") == true and F.api.isProperty("Beam", "Width") == false and F.api.isProperty("Part", "Anchored") == true, "the class list tells HoldDuration from HoldTime, Width0 from Width")
	if LIST_API then
		for _, line in F.api.list() do
			print("    " .. line)
		end
	end
end

print(string.format("  (S3) the mesh's apex checked against the lens in %d frames (30 a second, the stand-in arm): its ONE vertex moved in %d of them (%.1f a second)", lensFrames, apexMovesAll, 30 * apexMovesAll / math.max(1, lensFrames)))
local fails = T.done("s3_client_check")
if fails > 0 then
	error("s3_client_check failed")
end
