--!nocheck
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
			T.ok(sample and sample.ActionText == "" and sample.ObjectText == "" and math.abs(sample.HoldDuration - 24 / shop.N) < 1e-9 and sample.KeyboardKeyCode == roblox.Enum.KeyCode.E and sample.GamepadKeyCode == roblox.Enum.KeyCode.ButtonX and sample.Style == roblox.Enum.ProximityPromptStyle.Default,
				string.format("%s: the prompt is Roblox's own style with no words, hold %.2f s, E / X", id, 24 / shop.N))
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
				end
			end
			T.ok(okAll, id .. ": every prompt is on exactly where the take rule (StoreGuard.canTake, reach 4) says")
			-- taken: hidden, the readout, the pay
			C.me:SetAttribute("StorePlace", id)
			C.me:SetAttribute("StoreTaken", 5) -- (things 1 and 3)
			C:frame()
			dbg = Shelf.debug()
			T.ok(dbg.shown == shop.N - 2 and dbg.taken == 2 and dbg.pay == BH.pay(place, 2) and prompts[1].Enabled == false and prompts[3].Enabled == false, string.format("%s: two taken: %d shown, the readout says 2 and $%d", id, shop.N - 2, BH.pay(place, 2)))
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
			T.ok(body ~= nil and countDesc(fx, "Beam") == R.FanBeams and countDesc(fx, "SpotLight") == 1 and countDesc(fx, "PointLight") == 0, id .. ": his body, " .. R.FanBeams .. " beams, one light")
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
			end
			T.ok(worst < 1.0, string.format("%s: on his round the drawn guard is never over a stud from StoreGuard.pose0 (worst %.2f)", id, worst))
			T.ok(worstLight <= R.LightRange and beamsOff == 0, string.format("%s: the hand light never over %d (%.1f); his root is where his place says", id, R.LightRange, worstLight))
			-- the beams are the sight's own: each lit wedge as long as StoreGuard.fanMid says, lying flat
			dbg = Guard.debug()
			local lens = G.fanMid(shop, dbg.u, dbg.d, 0, R.FanBeams)
			local lit, flat = 0, true
			for _, b in fx:GetDescendants() do
				if b.ClassName == "Beam" and b.Enabled then
					lit += 1
					local a0, a1 = b.Attachment0.WorldCFrame, b.Attachment1.WorldCFrame
					if math.abs(a0.Position.Y - a1.Position.Y) > 1e-3 or math.abs(a0.Position.Y - (o.Position.Y + 0.08)) > 1e-3 or b.FaceCamera ~= false then flat = false end
					if math.abs(a0.UpVector.Y) < 0.99 then flat = false end
				end
			end
			T.ok(lit == dbg.beams and lit >= 1 and flat and #lens == R.FanBeams, string.format("%s: %d beams lit, level on the floor, their up axis up", id, lit))
			-- "!" and the reports: alert, then a chase along a line
			local gu, gd = dbg.u, dbg.d
			part:SetAttribute("GuardWho", C.me.UserId)
			part:SetAttribute("GuardH", 90)
			part:SetAttribute("GuardAt", V3.new(gu, gd, C.serverTime % 4096))
			part:SetAttribute("GuardMode", "alert")
			C:run(0.3)
			T.ok(Guard.debug().mode == "alert" and bang.Enabled == true, id .. ": alert: \"!\" over his head")
			part:SetAttribute("GuardMode", "chase")
			local tu, td = gu, gd
			for step = 1, 12 do
				-- (the server's reports, ten a second, 2.1 studs each toward the door)
				local dx, dy = du - tu, dd - td
				local L = math.max(math.sqrt(dx * dx + dy * dy), 1e-6)
				local s = math.min(2.1, L)
				tu, td = tu + dx / L * s, td + dy / L * s
				part:SetAttribute("GuardH", math.deg(math.atan2(dy, dx)))
				part:SetAttribute("GuardAt", V3.new(tu, td, C.serverTime % 4096))
				C:run(0.1)
			end
			C:run(0.4)
			dbg = Guard.debug()
			T.ok(dbg.mode == "chase" and math.sqrt((dbg.u - tu) ^ 2 + (dbg.d - td) ^ 2) < 0.5 and bang.Enabled == true, string.format("%s: in a chase he follows the frame part's reports (%.2f from the last)", id, math.sqrt((dbg.u - tu) ^ 2 + (dbg.d - td) ^ 2)))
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
			T.ok(Guard.debug().beams == 0 and Guard.debug().light == 0, id .. ": no light with someone in his arms")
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
	end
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

local fails = T.done("s1_client_check")
if fails > 0 then
	error("s1_client_check failed")
end
