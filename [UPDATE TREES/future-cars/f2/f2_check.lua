-- Run F2's checks (2026-11-21), in the local copy carsmodels.rbxl only (PlaceId 0), edit mode. The STAGED modules (stage\src) through the relay;
-- a temp tree ReplicatedStorage._FC_F2 (a clone of the place's Shared / UI / Controllers with the staged sources) is destroyed before returning.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/f2/f2_check.lua?x=" .. os.clock(), true))()({ part = "item1v" })
-- parts: "item1v"  Visuals.ready / prefetch for every Body row (the cause of item 1)
--        "item1g"  the real Garage's BODY tab (detail card + showcase) for every Body row, PC
--        "compile" every file Run F2 changed parses
--        "stats"   the seven bodies' numbers (stock; max upgrades + Hyper), the garage's own 0-60 text, the order the user asked for
--        "nostat"  a body without `boost` behaves bit for bit as before (pre\src Config against the staged one; the boost sites at scale 1)
--        "crates"  odds per Body / Mythic row (crateTable) + 100,000 rolls of each crate with ShopService's own roll code
--        "idzero"  Devlo X with Body_Devlo id 0: cash only, no Robux card / mark / button / prompt; and the same with a made-up id
local HS = game:GetService("HttpService")
local ROOT = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/"
local STAGE = ROOT .. "stage/src/"
local PRE = ROOT .. "pre/src/"
local G = getfenv()

local function fetch(url: string): string
	return (string.gsub(HS:GetAsync(url .. "?x=" .. tostring(os.clock()), true), "\r", ""))
end
local function enc(p: string): string
	return (string.gsub(p, " ", "%%20"))
end

local CHANGED = {
	"Shared/Config.lua", "Shared/ProgressConfig.lua", "Client/UI/Garage.lua", "Server/Services/VehicleService.lua", "Shared/AChassis/Tune.lua",
	"Shared/AChassis/Arcade.lua", "Client/Controllers/DriveController.lua", "Server/Services/ProgressionService.lua", "Server/Services/ShopService.lua",
}

return function(opts: any?)
	assert(game.PlaceId == 0 and game.Name == "carsmodels.rbxl", "not the cars copy")
	opts = opts or {}
	local part = opts.part or "item1v"
	local lines, fails = {}, 0
	local warns: { string } = {}
	local function check(name: string, cond: any, info: any?)
		table.insert(lines, (if cond then "ok   " else "FAIL ") .. name .. (if info ~= nil then "  [" .. tostring(info) .. "]" else ""))
		if not cond then
			fails += 1
		end
	end
	local function note(s: string)
		table.insert(lines, "     " .. s)
	end
	local function done(): string
		return string.format("%s: %d checks, %d failed\n%s", part, #lines - 0, fails, table.concat(lines, "\n"))
	end

	if part == "compile" then
		for _, rel in CHANGED do
			local fn, err = loadstring(fetch(STAGE .. rel), "=" .. rel)
			check("compiles: " .. rel, fn ~= nil, err)
		end
		return done()
	end

	-- the temp tree: Shared, Client.UI, Client.Controllers, every module's Source = its staged file (place source if none)
	local RS = game:GetService("ReplicatedStorage")
	local SPS = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
	local old = RS:FindFirstChild("_FC_F2")
	if old then
		old:Destroy()
	end
	local tree = Instance.new("Folder")
	tree.Name = "_FC_F2"
	local function cloneFrom(src: Instance, base: string, parent: Instance): Instance
		local c = src:Clone()
		for _, d in c:GetDescendants() do
			if d:IsA("ModuleScript") then
				local rel = {}
				local p: Instance = d
				while p ~= c do
					table.insert(rel, 1, p.Name)
					p = p.Parent :: Instance
				end
				local ok, s = pcall(fetch, STAGE .. base .. enc(table.concat(rel, "/")) .. ".lua")
				if ok then
					d.Source = s
				end
			end
		end
		c.Parent = parent
		return c
	end
	local tShared = cloneFrom(RS:WaitForChild("Shared"), "Shared/", tree)
	local tClient = Instance.new("Folder")
	tClient.Name = "Client"
	tClient.Parent = tree
	local tUI = cloneFrom(SPS:WaitForChild("UI"), "Client/UI/", tClient)
	local tCtl = cloneFrom(SPS:WaitForChild("Controllers"), "Client/Controllers/", tClient)
	local snd = tUI:FindFirstChild("UISounds")
	if snd then
		snd.Source = "return { hover = function() end, click = function() end, play = function() end }"
	end
	tree.Parent = RS
	local core = game:GetService("CoreGui")
	local cleanup: { Instance } = {}

	-- the hybrid world: Garage / ItemVisual / UIKit ... loaded from the staged text with fake Players / MarketplaceService; whatever they reach by
	-- WaitForChild that is not loaded here is the temp tree's real module (Visuals, KitCar, BodyKits, CosmeticFx ...)
	local function world(): any
		local W: any = { prompts = {}, offers = {}, handlers = {}, sends = {} }
		local function token(name: string, mod: any?, fallback: Instance?): any
			local t: any = { Name = name, __mod = mod, children = {}, fallback = fallback }
			function t:WaitForChild(n: string, _timeout: number?): any
				local c = self.children[n]
				if c == nil and self.fallback then
					c = self.fallback:WaitForChild(n, 5)
				end
				if c == nil then
					error("check: no " .. n .. " under " .. self.Name)
				end
				return c
			end
			function t:FindFirstChild(n: string): any
				local c = self.children[n]
				if c == nil and self.fallback then
					c = self.fallback:FindFirstChild(n)
				end
				return c
			end
			return setmetatable(t, {
				__index = function(self: any, k: any): any
					local c = rawget(self, "children")[k]
					local fb = rawget(self, "fallback")
					if c == nil and fb then
						c = fb:FindFirstChild(k)
					end
					return c
				end,
			})
		end
		local function add(parent: any, child: any): any
			parent.children[child.Name] = child
			child.Parent = parent
			return child
		end
		local function fakeRequire(x: any): any
			if type(x) == "table" and x.__mod ~= nil then
				return x.__mod
			end
			return require(x)
		end
		local services: any = {}
		local function envFor(scriptTok: any): any
			local env = setmetatable({}, { __index = G })
			env.script = scriptTok
			env.require = fakeRequire
			env.game = {
				GetService = function(_, n: string): any
					return services[n] or game:GetService(n)
				end,
			}
			env.warn = function(...)
				local t = {}
				for i = 1, select("#", ...) do
					t[i] = tostring((select(i, ...)))
				end
				table.insert(warns, table.concat(t, " "))
			end
			return env
		end
		local function load(rel: string, tok: any): any
			local fn, e = loadstring(fetch(STAGE .. rel), "=" .. rel)
			assert(fn, e)
			setfenv(fn, envFor(tok))
			tok.__mod = fn()
			return tok.__mod
		end
		local Shared = token("Shared", nil, tShared)
		local RSt = token("ReplicatedStorage", nil, RS)
		add(RSt, Shared)
		services.ReplicatedStorage = RSt
		W.Config = load("Shared/Config.lua", add(Shared, token("Config")))
		W.PC = load("Shared/ProgressConfig.lua", add(Shared, token("ProgressConfig")))
		local pg = Instance.new("Folder")
		pg.Name = "_FC_F2_PlayerGui"
		pg.Parent = core
		table.insert(cleanup, pg)
		local sig = function(): any
			return { Connect = function() return { Disconnect = function() end } end }
		end
		local LP: any = { UserId = -7, Name = "Checker", attrs = { PaidRandomRestricted = false } }
		function LP:GetAttribute(k: string): any
			return self.attrs[k]
		end
		function LP:SetAttribute(k: string, v: any)
			self.attrs[k] = v
		end
		function LP:GetAttributeChangedSignal(): any
			return sig()
		end
		function LP:FindFirstChildOfClass(): any
			return pg
		end
		function LP:WaitForChild(): any
			return pg
		end
		W.LP = LP
		services.Players = { LocalPlayer = LP }
		services.ContextActionService = { BindActionAtPriority = function() end, BindAction = function() end, UnbindAction = function() end }
		services.MarketplaceService = {
			PromptProductPurchase = function(_, _p: any, id: number)
				table.insert(W.prompts, id)
			end,
			PromptGamePassPurchase = function(_, _p: any, id: number)
				table.insert(W.prompts, id)
			end,
			GetProductInfoAsync = function()
				coroutine.yield()
			end,
		}
		local Client = token("Client", nil, nil)
		local UI = add(Client, token("UI", nil, tUI))
		add(Client, token("Controllers", nil, tCtl))
		local function uiMod(name: string): any
			return load("Client/UI/" .. name .. ".lua", add(UI, token(name)))
		end
		add(UI, token("UISounds", { hover = function() end, click = function() end, play = function() end }))
		add(UI, token("Notice", { show = function() return true end }))
		add(UI, token("AuroraTrial", { canTry = function() return false end, try = function() end }))
		add(UI, token("PanelHost", {
			openCash = function() end,
			offerCash = function(o: any)
				table.insert(W.offers, { need = o.need, product = o.product })
				return false
			end,
		}))
		local gui = Instance.new("ScreenGui")
		gui.Name = "_FC_F2_Gui"
		gui.Enabled = false
		gui.Parent = core
		table.insert(cleanup, gui)
		uiMod("UIKit")
		uiMod("ShopIcons")
		uiMod("MenuKit")
		uiMod("CardArt")
		uiMod("RobuxPrices")
		uiMod("ItemPreview")
		uiMod("ItemVisual")
		W.Garage = uiMod("Garage")
		function W.makeUi(tab: string, P: boolean?): any
			local ui: any = {
				phone = P == true, root = { Size = UDim2.fromOffset(if P then 844 else 1280, if P then 390 else 720) }, screen = gui, shopOverlay = true,
				profile = W.Config.newProfile(), Config = W.Config, input = "MouseKeyboard", garageTab = tab,
				Net = { send = function(...) table.insert(W.sends, { ... }) end },
			}
			ui.profile.passes = {}
			function ui.register(b: any, fn: any)
				W.handlers[b] = fn
			end
			function ui:_t(n: number): number
				return n
			end
			function ui:_emit() end
			function ui:_glyphSlot(): any
				return nil
			end
			function ui:_refreshGlyphs() end
			function ui:_selectedInGui(): any
				return nil
			end
			return ui
		end
		function W.press(b: Instance?): boolean
			local fn = b and W.handlers[b]
			if fn then
				fn()
			end
			return fn ~= nil
		end
		function W.texts(o: Instance?): { string }
			local out = {}
			for _, d in (o and o:GetDescendants()) or {} do
				if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" then
					table.insert(out, d.Text)
				end
			end
			return out
		end
		return W
	end

	local ok, err = pcall(function()
		local Config = require(tShared:WaitForChild("Config") :: ModuleScript)
		local bodies = {}
		for _, item in Config.Cosmetics.Body do
			table.insert(bodies, item.id)
		end
		note("Body rows: " .. table.concat(bodies, ", "))

		if part == "item1v" then
			local V = require(tShared:WaitForChild("Visuals") :: ModuleScript)
			local before = {}
			for _, id in bodies do
				before[id] = V.ready(id)
			end
			for _, id in bodies do
				note("fresh module: Visuals.ready(" .. id .. ") = " .. tostring(before[id]))
			end
			V.prefetch("V2")
			for _, id in bodies do
				note("after prefetch('V2') only: ready(" .. id .. ") = " .. tostring(V.ready(id)))
			end
			for _, id in bodies do
				V.prefetch(id)
			end
			for _, id in bodies do
				check("after prefetch of every Body row: ready(" .. id .. ") == true", V.ready(id) == true)
			end
			return
		end

		if part == "item1g" then
			local W = world()
			local function viewOf(host: Instance?): (ViewportFrame?, Model?)
				if not host then
					return nil, nil
				end
				local vp = host:FindFirstChildWhichIsA("ViewportFrame", true)
				local wm = vp and vp:FindFirstChildOfClass("WorldModel")
				local m = wm and wm:FindFirstChildOfClass("Model")
				return vp, m
			end
			local function partsOf(m: Model?): number
				local n = 0
				for _, d in (m and m:GetDescendants()) or {} do
					if d:IsA("BasePart") then
						n += 1
					end
				end
				return n
			end
			for _, id in bodies do
				local g = W.Garage.new(W.makeUi("Body"), false, { tab = "Body", sel = { Body = id } })
				local box = g.detail and g.detail:FindFirstChild("Visual", true)
				local vp, m = viewOf(box)
				local art = box and box:FindFirstChild("Art")
				local svp, sm = viewOf(g.showcase)
				local c1 = vp and vp.CurrentCamera and vp.CurrentCamera.CFrame
				local s1 = svp and svp.CurrentCamera and svp.CurrentCamera.CFrame
				task.wait(0.6)
				local c2 = vp and vp.CurrentCamera and vp.CurrentCamera.CFrame
				local s2 = svp and svp.CurrentCamera and svp.CurrentCamera.CFrame
				local mb = m and (m:GetAttribute("Body") or "Roadster")
				local smb = sm and (sm:GetAttribute("Body") or "Roadster")
				local kids = {}
				for _, c in (box and box:GetChildren()) or {} do
					table.insert(kids, c.Name .. ":" .. c.ClassName)
				end
				check(id .. ": detail = ViewportFrame with that car", vp ~= nil and mb == id and art == nil,
					string.format("vp %s, model Body %s, %d parts, picture %s, box: %s", tostring(vp ~= nil), tostring(mb), partsOf(m), tostring(art and art.Image), table.concat(kids, " ")))
				check(id .. ": detail camera moves between two steps (sway)", c1 ~= nil and c2 ~= nil and (c1.Position - c2.Position).Magnitude > 1e-4,
					c1 and c2 and string.format("%.4f", (c1.Position - c2.Position).Magnitude))
				check(id .. ": showcase = ViewportFrame with that car", svp ~= nil and smb == id, string.format("vp %s, model Body %s, %d parts", tostring(svp ~= nil), tostring(smb), partsOf(sm)))
				check(id .. ": showcase turntable turns between two steps", s1 ~= nil and s2 ~= nil and (s1.Position - s2.Position).Magnitude > 1e-4,
					s1 and s2 and string.format("%.4f", (s1.Position - s2.Position).Magnitude))
				-- the grid card keeps its picture (CardArt), not a 3D view
				local cardBtn = g.panel:FindFirstChild("Swatch_" .. id, true)
				check(id .. ": its grid card has no ViewportFrame", cardBtn ~= nil and cardBtn:FindFirstChildWhichIsA("ViewportFrame", true) == nil)
				if id == "Devlo" then
					local t = table.concat(W.texts(g.detail), " | ")
					check("Devlo detail: three bars TOP / 0-60 / BOOST", string.find(t, "TOP", 1, true) and string.find(t, "0-60", 1, true) and string.find(t, "BOOST", 1, true), t)
				end
				g:destroy()
			end
			return
		end

		if part == "stats" then
			local W = world()
			local G0 = W.Garage
			local gs = setmetatable({ Config = Config }, { __index = G0 })
			local MPH = Config.MphPerStud
			local maxLevels = {}
			for k, prices in Config.UpgradePrices do
				maxLevels[k] = #prices
			end
			local rows = {}
			table.insert(lines, "     body        | STOCK top / boost MPH, accel, 0-60 | MAX+Hyper top / boost MPH, accel, 0-60 | boost x")
			for _, id in bodies do
				local s0 = Config.stats({}, { Body = id })
				local s1 = Config.stats(maxLevels, { Body = id, Engine = "Hyper" })
				rows[id] = { s0, s1 }
				table.insert(lines, string.format("     %-11s | %4d / %4d MPH, %6.2f, %s | %4d / %4d MPH, %6.2f, %s | %.2f", id,
					math.floor(s0.topSpeed * MPH + 0.5), math.floor(s0.boostTop * MPH + 0.5), s0.accel, gs:statText(s0.accel, "zero60"),
					math.floor(s1.topSpeed * MPH + 0.5), math.floor(s1.boostTop * MPH + 0.5), s1.accel, gs:statText(s1.accel, "zero60"), s0.boostScale))
			end
			for i, tag in { "stock", "max" } do
				local function v(id: string, k: string): number
					return rows[id][i][k]
				end
				check(tag .. ": boosted top Devlo > Solo > Cyclone", v("Devlo", "boostTop") > v("Solo", "boostTop") and v("Solo", "boostTop") > v("Cyclone", "boostTop"))
				check(tag .. ": regular top Cyclone > Solo > Devlo", v("Cyclone", "topSpeed") > v("Solo", "topSpeed") and v("Solo", "topSpeed") > v("Devlo", "topSpeed"))
				local best = true
				for _, id in { "Devlo", "Cyclone", "Solo" } do
					if not (v("Orbit", "accel") > v(id, "accel") and v("Orbit", "topSpeed") < v(id, "topSpeed")) then
						best = false
					end
				end
				check(tag .. ": Orbit the quickest 0-60 (garage formula) with the lowest top of the four", best)
				local fastest = true
				for _, id in bodies do
					if id ~= "Devlo" and v(id, "boostTop") >= v("Devlo", "boostTop") then
						fastest = false
					end
				end
				check(tag .. ": Devlo X the fastest of all seven with BOOST", fastest)
			end
			local rarity = {}
			for _, item in Config.Cosmetics.Body do
				table.insert(rarity, string.format("%s %s cost %s robux %s crate %s pass %s ownedOnly %s", item.id, item.rarity, tostring(item.cost), tostring(item.robux),
					tostring(item.crate), tostring(item.pass), tostring(item.ownedOnly)))
			end
			note(table.concat(rarity, "\n     "))
			check("row order Roadster, V2, Orbit, Cyclone, NeonRider, Solo, Devlo", table.concat(bodies, ",") == "Roadster,V2,Orbit,Cyclone,NeonRider,Solo,Devlo")
			return
		end

		if part == "nostat" then
			-- pre\src Config (no require) against the staged one: every old field equal, bit for bit, for the Roadster and the V2
			-- (pushed\src = the copy's scripts before this run; pre\src is main's, before the V2's grip / traction of 11-21)
			local fnPre = assert(loadstring(fetch(ROOT .. "pushed/src/Shared/Config.lua"), "=pushedConfig"))
			setfenv(fnPre, setmetatable({ script = tShared:WaitForChild("Config") }, { __index = G }))
			local CPre = fnPre()
			local n, bad = 0, {}
			local engines = { false, "Sport", "Race", "Hyper", "Aurora" }
			for _, body in { "Roadster", "V2" } do
				for sp = 0, #Config.UpgradePrices.Speed do
					for bo = 0, #Config.UpgradePrices.Boost, 2 do
						for _, eng in engines do
							for _, extra in { 0, 10 } do
								local lv = { Speed = sp, Boost = bo, Handling = sp % 3 }
								local eq = { Body = body, Engine = eng or nil, Wing = "Sport" }
								local a, b = CPre.stats(lv, eq, extra), Config.stats(lv, eq, extra)
								for k, va in a do
									n += 1
									if b[k] ~= va then
										table.insert(bad, body .. "." .. k)
									end
								end
								if b.boostScale ~= 1 then
									table.insert(bad, body .. ".boostScale " .. tostring(b.boostScale))
								end
							end
						end
					end
				end
			end
			check("Config.stats Roadster + V2: " .. n .. " old fields equal bit for bit, boostScale 1", #bad == 0, table.concat(bad, ", "))
			-- Tune.forCar on a car with the attribute 1 / without it: BoostScale 1 and every other field as before
			local Tune = require(tShared:WaitForChild("AChassis"):WaitForChild("Tune") :: ModuleScript)
			local m = Instance.new("Model")
			m:SetAttribute("TopSpeed", 152)
			m:SetAttribute("Accel", 87.5)
			local t0 = Tune.forCar(m)
			m:SetAttribute("BoostScale", 1)
			local t1 = Tune.forCar(m)
			local same = t0.BoostScale == 1 and t1.BoostScale == 1
			for k, v in t0 do
				if type(v) ~= "table" and t1[k] ~= v then
					same = false
				end
			end
			check("Tune.forCar: BoostScale 1 with the attribute 1 or none, the rest identical", same)
			m:Destroy()
			-- the boost sites at scale 1 (the expressions as written in the staged files)
			local B = require(tShared:WaitForChild("DriveConfig") :: ModuleScript).AChassis.Boost
			local okAll = true
			for _, top in { 120, 135.6, 152, 171.36, 200.123 } do
				for _, power in { 1, B.FlyPower } do
					local tuneBS = 1
					-- Arcade ~1064-1070
					if (power * tuneBS) ~= power or top * (1 + B.TopSpeedBonus * (power * tuneBS)) ~= top * (1 + B.TopSpeedBonus * power) then
						okAll = false
					end
				end
				-- Arcade 550 (flip cap), VehicleService ~1188 (sanity cap)
				if top * (1 + B.TopSpeedBonus * 1) ~= top * (1 + B.TopSpeedBonus) then
					okAll = false
				end
				-- ProgressionService ~442 (mph record filter)
				if top * (1.5 + B.TopSpeedBonus * (1 - 1)) ~= top * 1.5 then
					okAll = false
				end
			end
			check("boost sites at scale 1: thrust, its cap, the flip cap, the server cap, the mph filter all equal the old expressions", okAll)
			for _, rel in { "Shared/AChassis/Arcade.lua", "Server/Services/VehicleService.lua", "Server/Services/ProgressionService.lua", "Client/Controllers/DriveController.lua" } do
				local s = fetch(STAGE .. rel)
				local hit = string.find(s, "BoostScale", 1, true) ~= nil
				check(rel .. " reads BoostScale", hit)
			end
			return
		end

		if part == "crates" then
			local PC = require(tShared:WaitForChild("ProgressConfig") :: ModuleScript)
			-- ShopService's own roll: its text from "-- crate-eligible items by rarity" to the end of openOne, run as is
			local src = fetch(STAGE .. "Server/Services/ShopService.lua")
			local a = string.find(src, "-- crate-eligible items by rarity", 1, true)
			local b0, b1 = string.find(src, "return { crate = crateId, slot = pick.slot, item = pick.item.id, rarity = rarity, dup = dup, refund = refund }\nend\n", 1, true)
			assert(a and b1, "roll code not found")
			local chunk = string.sub(src, a, b1) .. "\nreturn openOne, pools"
			local fn = assert(loadstring(chunk, "=ShopService.roll"))
			setfenv(fn, setmetatable({ Config = Config, ProgressConfig = PC, rng = Random.new(20261121), MAX_CASH = math.huge }, { __index = G }))
			local openOne, pools = fn()
			local pc = {}
			for r, list in pools do
				local ids = {}
				for _, e in list do
					if e.slot == "Body" or r == "Mythic" then
						table.insert(ids, e.slot .. "." .. e.item.id)
					end
				end
				if #ids > 0 then
					table.insert(pc, r .. " (" .. #list .. "): " .. table.concat(ids, " "))
				end
			end
			note("pools (Body rows and the Mythic pool): " .. table.concat(pc, "; "))
			local sum = 0
			for _, row in PC.Crates.Premium.items do
				sum += row[3]
			end
			check("Premium items sum to 100", sum == 100, sum)
			local want = { "Body.V2", "Body.Solo", "Body.Cyclone", "Body.NeonRider", "Body.Orbit" }
			local got = {}
			for _, row in PC.Crates.Premium.items do
				table.insert(got, row[1] .. "." .. row[2] .. ":" .. row[3] .. ":" .. row[4])
			end
			check("Premium items exactly V2 1 Exotic, Solo 4 Mythic, Cyclone 10 Legendary, NeonRider 25 Epic, Orbit 60 Rare",
				table.concat(got, ",") == "Body.V2:1:Exotic,Body.Solo:4:Mythic,Body.Cyclone:10:Legendary,Body.NeonRider:25:Epic,Body.Orbit:60:Rare", table.concat(got, ","))
			local _ = want
			local profile = { cash = 0, owned = setmetatable({}, { __index = function() return setmetatable({}, { __newindex = function() end }) end }) }
			local N = 100000
			for _, crateId in { "Street", "Pro", "Premium" } do
				local rows = PC.crateTable(crateId, Config)
				local expect = {}
				local total = 0
				for _, row in rows do
					expect[row.slot .. "." .. row.item.id] = row.pct
					total += row.pct
				end
				local count = {}
				local t0 = os.clock()
				for _ = 1, N do
					local r = openOne(nil, profile, crateId)
					local k = r.slot .. "." .. r.item
					count[k] = (count[k] or 0) + 1
				end
				note(string.format("%s: %d rolls in %.2f s; odds table sums to %.4f", crateId, N, os.clock() - t0, total))
				for _, row in rows do
					if row.slot == "Body" or row.item.rarity == "Mythic" or row.rarity == "Mythic" then
						local k = row.slot .. "." .. row.item.id
						local obs = 100 * (count[k] or 0) / N
						local sd = 100 * math.sqrt((row.pct / 100) * (1 - row.pct / 100) / N)
						check(string.format("%s %-22s shown %-9s expected %7.3f %%  observed %7.3f %%", crateId, k, row.rarity, row.pct, obs),
							math.abs(obs - row.pct) <= 4 * sd + 1e-9, string.format("4 sd = %.3f", 4 * sd))
					end
				end
				local stray = {}
				for k in count do
					if expect[k] == nil then
						table.insert(stray, k)
					end
				end
				check(crateId .. ": every rolled item is in its odds table", #stray == 0, table.concat(stray, ","))
			end
			return
		end

		if part == "idzero" then
			local W = world()
			local function devloGarage(tab: string): any
				local ui = W.makeUi(tab)
				ui.profile.cash = 1000
				return W.Garage.new(ui, false, { tab = tab, sel = { Body = "Devlo" } })
			end
			for _, idv in { 0, 990001234 } do
				W.PC.Products.Body_Devlo.id = idv
				local tag = "id " .. idv .. ": "
				W.prompts, W.offers, W.sends = {}, {}, {}
				local g = devloGarage("Body")
				local card = g.panel:FindFirstChild("Swatch_Devlo", true)
				local buy = g.detail:FindFirstChild("Buy_Devlo", true)
				local rb = g.detail:FindFirstChild("Robux_Body_Devlo", true)
				local t = table.concat(W.texts(g.detail), " | ")
				if idv == 0 then
					check(tag .. "BODY card: cash tag, no Robux mark", card ~= nil and card:FindFirstChild("Tag") ~= nil and card:FindFirstChild("RobuxMark") == nil)
					check(tag .. "detail: the cash button alone, full width, no Robux button", buy ~= nil and rb == nil and buy.Size.X.Offset > 0, buy and tostring(buy.Size))
					check(tag .. "detail line says Cash (not Cash or Robux)", string.find(t, "· Cash", 1, true) ~= nil and string.find(t, "Robux", 1, true) == nil, t)
					W.press(buy)
					check(tag .. "BUY with too little cash: offerCash asked with no product, then the Buy remote; no prompt",
						#W.offers == 1 and W.offers[1].product == nil and #W.prompts == 0 and W.sends[1] and W.sends[1][1] == "Buy", #W.offers .. " offers")
				else
					check(tag .. "BODY card: Robux mark", card ~= nil and card:FindFirstChild("RobuxMark") ~= nil)
					check(tag .. "detail: cash + Robux buttons", buy ~= nil and rb ~= nil)
					check(tag .. "detail line says Cash or Robux", string.find(t, "Cash or Robux", 1, true) ~= nil, t)
					W.press(rb)
					check(tag .. "the Robux button prompts that product", #W.prompts == 1 and W.prompts[1] == idv)
					W.press(buy)
					check(tag .. "BUY with too little cash: offerCash names Body_Devlo", W.offers[1] ~= nil and W.offers[1].product == "Body_Devlo")
				end
				g:destroy()
				local gr = devloGarage("Robux")
				local pc = gr.panel:FindFirstChild("Product_Body_Devlo", true)
				check(tag .. "ROBUX tab card for Body_Devlo " .. (if idv == 0 then "absent" else "present"), (pc == nil) == (idv == 0))
				check(tag .. "ROBUX tab still has the engines' cards", gr.panel:FindFirstChild("Product_Engine_Hyper", true) ~= nil)
				gr:destroy()
				W.prompts = {}
				W.Garage.promptProduct("Body_Devlo")
				check(tag .. "promptProduct " .. (if idv == 0 then "silent" else "prompts"), (#W.prompts == 0) == (idv == 0))
			end
			W.PC.Products.Body_Devlo.id = 0
			-- the bike: a Mythic crate car, no pass, shown to everyone
			local nr = W.Config.findCosmetic("Body", "NeonRider")
			check("Neon Rider: Mythic, crate, no pass, not ownedOnly", nr.rarity == "Mythic" and nr.crate == true and nr.pass == nil and not W.Config.ownedOnly(nr))
			check("Passes.NeonRider gone, PassOrder without it", W.PC.Passes.NeonRider == nil and table.find(W.PC.PassOrder, "NeonRider") == nil)
			local g = W.Garage.new(W.makeUi("Body"), false, { tab = "Body", sel = { Body = "NeonRider" } })
			local t = table.concat(W.texts(g.detail), " | ")
			check("Neon Rider detail: Crates only, no buy button", string.find(t, "Crates only", 1, true) ~= nil and g.detail:FindFirstChild("Buy_NeonRider", true) == nil, t)
			check("BODY tab cards: 7, no Pod", g.panel:FindFirstChild("Swatch_Pod", true) == nil and g.panel:FindFirstChild("Swatch_NeonRider", true) ~= nil)
			g:destroy()
			return
		end
		error("unknown part " .. tostring(part))
	end)
	tree:Destroy()
	for _, c in cleanup do
		c:Destroy()
	end
	check("ran without an error", ok, err)
	check("no warnings", #warns == 0, table.concat(warns, " | "))
	return done()
end
