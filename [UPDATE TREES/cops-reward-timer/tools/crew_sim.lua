-- Crews + reward codes check (cops reward timer + community + crew local copy, 2026-11-06). Loads this folder's REAL
-- modules from disk (CrewConfig, CrewStore in memory, CrewService, CodeConfig, RewardCodes, CodeService; and for "ui"
-- the real UIKit, ShopIcons, TextField, Slider, CrewPanel, SettingsPanel) on fake players, a fake DataService, a fake
-- Net and a fake clock, in edit mode. Nothing in the place is changed: the UI is built in a disabled ScreenGui in
-- CoreGui and removed. No play test.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/cops-reward-timer/tools/crew_sim.lua", true))()({ part = "server" })
-- part = "server" (crews: rules, create / join / leave / owner / best chase / stale / the LEADERBOARD) | "codes" | "ui"
local HS = game:GetService("HttpService")
local ROOT = "http://127.0.0.1:58761/"
local HERE = ROOT .. "%5BUPDATE%20TREES/cops-reward-timer/"
local G = getfenv()

local function fetch(url: string): string
	return (string.gsub(HS:GetAsync(url, true), "\r", ""))
end

return function(opts: any?)
	opts = opts or {}
	local part = opts.part or "server"
	-- opts.at: nil = this copy's files; "stage" = port/stage (main's files with the crews + codes port, before it is
	-- written into main); "main" = main's own src (after the port). Same modules, main's folder names.
	local MAINDIR = {
		{ "src/ReplicatedStorage/Shared/", "src/Shared/" }, { "src/ServerScriptService/Lib/", "src/Server/Lib/" },
		{ "src/ServerScriptService/Services/", "src/Server/Services/" }, { "src/StarterPlayer/StarterPlayerScripts/UI/", "src/Client/UI/" },
		{ "src/StarterPlayer/StarterPlayerScripts/Controllers/", "src/Client/Controllers/" },
	}
	local function SRC(rel: string): string
		if opts.at == nil then
			return HERE .. rel
		end
		for _, pair in MAINDIR do
			if string.sub(rel, 1, #pair[1]) == pair[1] then
				rel = pair[2] .. string.sub(rel, #pair[1] + 1)
				break
			end
		end
		return (if opts.at == "stage" then HERE .. "port/stage/" else ROOT) .. rel
	end
	if part == "clear" then
		-- (the panel a "ui" run with stopAt left on screen)
		local g = game:GetService("CoreGui"):FindFirstChild("ClaudeCrewSim")
		if g then
			g:Destroy()
		end
		return if g then "cleared" else "nothing to clear"
	end
	local lines, fails = {}, 0
	local warns = {}
	local function check(name: string, cond: any, info: any?)
		table.insert(lines, (if cond then "ok   " else "FAIL ") .. name .. (if info ~= nil then "  [" .. tostring(info) .. "]" else ""))
		if not cond then
			fails += 1
		end
	end

	-- fake clock, task (coroutines resumed by hand), signals, players -----------------------------------------
	local clock = 1000
	local mineCo: { [thread]: boolean } = {}
	local parked: { thread } = {}
	local ftask = {}
	function ftask.spawn(f: any, ...): thread
		local co = if type(f) == "thread" then f else coroutine.create(f)
		mineCo[co] = true
		local ok, err = coroutine.resume(co, ...)
		if not ok then
			table.insert(warns, "spawned error: " .. tostring(err))
		end
		if coroutine.status(co) == "suspended" then
			table.insert(parked, co)
		end
		return co
	end
	ftask.defer = ftask.spawn
	function ftask.wait(t: number?): number
		local co = coroutine.running()
		if not mineCo[co] then
			error("sim: task.wait on the main thread")
		end
		coroutine.yield()
		return t or 0
	end
	function ftask.delay(_t: number, _f: any, ...)
		-- (not needed by the server modules' tested paths)
	end

	local function signal(): any
		local s = { fns = {} }
		function s:Connect(fn: any): any
			table.insert(self.fns, fn)
			local c = {}
			function c.Disconnect()
				local i = table.find(s.fns, fn)
				if i then
					table.remove(s.fns, i)
				end
			end
			return c
		end
		function s:Fire(...)
			for _, f in table.clone(self.fns) do
				f(...)
			end
		end
		return s
	end

	local players: { any } = {}
	local function fakePlayer(id: number, name: string, deferred: boolean?): any
		local hum = { DisplayName = name .. "_D" }
		local p: any = { UserId = id, Name = name, DisplayName = name .. "_D", Parent = "Players", attrs = {}, attrSig = {}, hum = hum }
		p.CharacterAdded = signal()
		p.Character = {
			FindFirstChildOfClass = function(_, cls: string)
				return if cls == "Humanoid" then hum else nil
			end,
			WaitForChild = function()
				return hum
			end,
		}
		function p:GetAttribute(k: string): any
			return self.attrs[k]
		end
		function p:SetAttribute(k: string, v: any)
			if self.attrs[k] ~= v then
				self.attrs[k] = v
				local s = self.attrSig[k]
				if s then
					if deferred then
						task.defer(function()
							s:Fire()
						end)
					else
						s:Fire()
					end
				end
			end
		end
		function p:GetAttributeChangedSignal(k: string): any
			self.attrSig[k] = self.attrSig[k] or signal()
			return self.attrSig[k]
		end
		table.insert(players, p)
		return p
	end

	-- tokens: fake instances that `require` turns into a module --------------------------------------------------
	local function token(name: string, mod: any?, children: { [string]: any }?): any
		local t: any = { Name = name, __mod = mod, children = children or {}, attrs = {} }
		function t:WaitForChild(n: string): any
			local c = self.children[n]
			if c == nil then
				error("sim: no " .. n .. " under " .. self.Name)
			end
			return c
		end
		function t:FindFirstChild(n: string): any
			return self.children[n]
		end
		function t:GetAttribute(k: string): any
			return self.attrs[k]
		end
		for _, c in t.children do
			c.Parent = t
		end
		return t
	end
	local function add(parent: any, child: any): any
		parent.children[child.Name] = child
		child.Parent = parent
		return child
	end
	local overrides: { [string]: any } = {} -- real ModuleScripts swapped by name (client part)
	local function fakeRequire(x: any): any
		if type(x) == "table" and x.__mod ~= nil then
			return x.__mod
		end
		if typeof(x) == "Instance" and overrides[x.Name] ~= nil then
			return overrides[x.Name]
		end
		return require(x)
	end

	local function envFor(scriptTok: any, services: { [string]: any }, extra: { [string]: any }?): any
		local env = setmetatable({}, { __index = G })
		env.script = scriptTok
		env.require = fakeRequire
		env.game = {
			GetService = function(_, n: string): any
				return services[n] or game:GetService(n)
			end,
		}
		env.os = setmetatable({
			clock = function()
				return clock
			end,
		}, { __index = os })
		env.warn = function(...)
			local t = {}
			for i = 1, select("#", ...) do
				t[i] = tostring((select(i, ...)))
			end
			table.insert(warns, table.concat(t, " "))
		end
		for k, v in extra or {} do
			env[k] = v
		end
		return env
	end
	local function load(url: string, env: any): any
		local fn, err = loadstring(fetch(url), "=" .. (string.match(url, "[^/]+$") or url))
		assert(fn, err)
		setfenv(fn, env)
		return fn()
	end

	-- the server world: fake DataService, Net, Players; real crews + codes modules ---------------------------
	local CrewConfig = load(SRC("src/ReplicatedStorage/Shared/CrewConfig.lua"), envFor(token("CrewConfig"), {}))
	local CodeConfig = load(SRC("src/ReplicatedStorage/Shared/CodeConfig.lua"), envFor(token("CodeConfig"), {}))
	local function server()
		local W: any = { net = {}, profiles = {}, sanitizers = {}, ready = {}, crates = {} }
		local Net = {
			handle = function(name: string, fn: any)
				W.net[name] = fn
			end,
			on = function() end,
			fire = function() end,
			fireAll = function() end,
		}
		local DS: any = {}
		function DS:get(p: any): any
			return W.profiles[p]
		end
		function DS:push(p: any)
			local pr = W.profiles[p]
			if pr then
				p:SetAttribute("BestChase", math.floor(pr.bestChase or 0))
			end
		end
		function DS:isPersistent(): boolean
			return true
		end
		function DS:saveNow(): boolean
			return true
		end
		function DS:addSanitizer(fn: any, owner: string?)
			table.insert(W.sanitizers, { fn = fn, owner = owner })
		end
		function DS:OnProfileReady(fn: any)
			table.insert(W.ready, fn)
		end
		function DS:addCash(p: any, n: number)
			W.profiles[p].cash += n
		end
		function DS:spendCash(p: any, n: number): boolean
			W.profiles[p].cash -= n
			return true
		end
		local Shop = {}
		function Shop:giveCrate(p: any, id: string, n: number?)
			table.insert(W.crates, { p = p, id = id, n = n })
		end
		local Players = { PlayerAdded = signal(), PlayerRemoving = signal() }
		function Players:GetPlayers(): { any }
			return players
		end
		local services = {
			Players = Players,
			RunService = {
				IsStudio = function()
					return true
				end,
			},
			ReplicatedStorage = token("ReplicatedStorage", nil, {
				Shared = token("Shared", nil, { Net = token("Net", Net), CrewConfig = token("CrewConfig", CrewConfig), CodeConfig = token("CodeConfig", CodeConfig) }),
			}),
		}
		local sss = token("ServerScriptService")
		local svc = add(sss, token("Services"))
		local lib = add(sss, token("Lib"))
		add(svc, token("DataService", DS))
		add(svc, token("ShopService", Shop))
		local storeScript = add(lib, token("CrewStore"))
		local CrewStore = load(SRC("src/ServerScriptService/Lib/CrewStore.lua"), envFor(storeScript, services, { task = ftask }))
		storeScript.__mod = CrewStore
		local codesScript = add(lib, token("RewardCodes"))
		codesScript.__mod = load(SRC("src/ServerScriptService/Lib/RewardCodes.lua"), envFor(codesScript, services))
		local crewScript = add(svc, token("CrewService"))
		local CrewService = load(SRC("src/ServerScriptService/Services/CrewService.lua"), envFor(crewScript, services, { task = ftask }))
		local codeScript = add(svc, token("CodeService"))
		local CodeService = load(SRC("src/ServerScriptService/Services/CodeService.lua"), envFor(codeScript, services, { task = ftask }))
		CrewService:Init()
		CodeService:Init()
		CrewService:Start()
		CodeService:Start()
		W.loop = parked[#parked] -- CrewService's 1 s loop (parked at its task.wait)
		W.CrewStore, W.CrewService, W.CodeService, W.Players = CrewStore, CrewService, CodeService, Players
		function W.join(p: any, best: number?, profile: any?)
			W.profiles[p] = profile or { cash = 0, bestChase = best or 0 }
			Players.PlayerAdded:Fire(p)
			for _, fn in W.ready do
				fn(p, W.profiles[p])
			end
		end
		function W.call(name: string, p: any, ...): any
			return W.net[name](p, ...)
		end
		function W.tick(seconds: number)
			clock += seconds
			if W.loop and coroutine.status(W.loop) == "suspended" then
				local ok, err = coroutine.resume(W.loop)
				if not ok then
					table.insert(warns, "loop error: " .. tostring(err))
				end
			end
		end
		function W.data(): any
			return CrewStore.debugData()
		end
		return W
	end

	if part == "server" then
		local W = server()
		check("store in memory", W.CrewStore.mode == "mock", W.CrewStore.mode)
		-- the sanitizer
		local san
		for _, s in W.sanitizers do
			if s.owner == "CrewService" then
				san = s.fn
			end
		end
		local pr = {}
		san(pr, { crew = "abc123" })
		check("sanitizer keeps an id", pr.crew == "abc123")
		san(pr, { crew = string.rep("x", 65) })
		check("sanitizer drops a 65-long id", pr.crew == nil)
		san(pr, { crew = 5 })
		check("sanitizer drops a number", pr.crew == nil)
		-- the rules
		check("cleanName trims + one space", CrewConfig.cleanName("  Night   Owls ") == "Night Owls", CrewConfig.cleanName("  Night   Owls "))
		check("cleanName refuses 2 letters", CrewConfig.cleanName("ab") == nil)
		check("cleanName refuses digits only", CrewConfig.cleanName("123") == nil)
		check("cleanName refuses symbols", CrewConfig.cleanName("Owls!") == nil)
		check("cleanName refuses 17", CrewConfig.cleanName(string.rep("a", 17)) == nil)
		check("cleanTag capitals", CrewConfig.cleanTag("now") == "NOW")
		check("cleanTag refuses 4", CrewConfig.cleanTag("abcd") == nil)
		check("cleanTag refuses a digit", CrewConfig.cleanTag("a1") == nil)
		if opts.at then -- (main's codes have no vowels or Y)
			check("cleanCode dashes / spaces / case", CrewConfig.cleanCode("bc-df gh") == "BCDFGH")
			check("cleanCode refuses vowels and Y", CrewConfig.cleanCode("BCDFGA") == nil and CrewConfig.cleanCode("BCDFGE") == nil and CrewConfig.cleanCode("BCDFGY") == nil)
		else
			check("cleanCode dashes / spaces / case", CrewConfig.cleanCode("ab-cd ef") == "ABCDEF")
		end
		check("cleanCode refuses O and 0", CrewConfig.cleanCode("BCDFG0") == nil and CrewConfig.cleanCode("BCDFGO") == nil)
		check("typing tag", CrewConfig.typing("tag", "a1b-cd") == "ABC", CrewConfig.typing("tag", "a1b-cd"))
		local typed = if opts.at then { "bc-d0f1gh9", "BCDFGH" } else { "ab-c0d1ef9", "ABCDEF" }
		check("typing code", CrewConfig.typing("code", typed[1]) == typed[2], CrewConfig.typing("code", typed[1]))
		check("typing name", CrewConfig.typing("name", "Night_Owls!") == "NightOwls", CrewConfig.typing("name", "Night_Owls!"))
		check("tagText", CrewConfig.tagText("NOW") == "[NOW] " and CrewConfig.tagText(nil) == "")

		W.CrewService.debug.filter = function(text: string): boolean?
			local l = string.lower(text)
			if string.find(l, "errname", 1, true) then
				return nil
			end
			return not string.find(l, "bad", 1, true)
		end
		local A, B, C, D, E = fakePlayer(101, "A"), fakePlayer(102, "B"), fakePlayer(103, "C"), fakePlayer(104, "D"), fakePlayer(105, "E")
		W.join(A, 1000)
		W.join(B, 2000)
		W.join(C, 300)
		W.join(D, 400)
		W.join(E, 50)
		-- refusals
		check("create: name rule", W.call("CrewCreate", A, "ab", "NOW").why == "name")
		check("create: tag rule", W.call("CrewCreate", A, "Night Owls", "N0W").why == "tag")
		check("create: filtered", W.call("CrewCreate", A, "Bad Boys", "BB").why == "filtered")
		check("create: filter error = try", W.call("CrewCreate", A, "Errname Crew", "ER").why == "try")
		-- create
		local res = W.call("CrewCreate", A, "Night Owls", "now")
		check("create ok", res and res.ok, res and res.why)
		local crew = res.crew
		local id = crew.id
		check("snapshot: tag / name / owner / count", crew.tag == "NOW" and crew.name == "Night Owls" and crew.owner == 101 and crew.count == 1)
		check("snapshot: code is 6 of the alphabet", CrewConfig.cleanCode(crew.code) == crew.code, crew.code)
		check("profile.crew set", W.profiles[A].crew == id)
		check("attributes set", A:GetAttribute("CrewId") == id and A:GetAttribute("CrewTag") == "NOW" and A:GetAttribute("CrewName") == "Night Owls")
		check("name over the character", A.hum.DisplayName == "[NOW] A_D", A.hum.DisplayName)
		local d = W.data()
		check("stored: the crew, its name key, its code key", d.crews["c_" .. id] ~= nil and HS:JSONDecode(d.crews["name_night owls"]) == id and HS:JSONDecode(d.crews["code_" .. crew.code]) == id)
		check("board: the owner's best", d.board[id] == 1000, d.board[id])
		-- taken, in a crew
		check("create: name taken (any case)", W.call("CrewCreate", B, "night OWLS", "XYZ").why == "taken")
		check("create: already in a crew", W.call("CrewCreate", A, "Other Crew", "OC").why == "increw")
		check("join: already in a crew", W.call("CrewJoin", A, crew.code).why == "increw")
		-- join
		check("join: short code", W.call("CrewJoin", B, "12").why == "code")
		check("join: unknown code", W.call("CrewJoin", B, "ZZZZZZ").why == "code")
		local lowered = string.lower(string.sub(crew.code, 1, 3)) .. "-" .. string.lower(string.sub(crew.code, 4))
		res = W.call("CrewJoin", B, lowered)
		check("join ok (lower case, a dash)", res and res.ok, res and res.why)
		check("join: 2 members, total 3000", res.crew and res.crew.count == 2 and res.crew.total == 3000, res.crew and res.crew.total)
		check("join: B's name tagged", B.hum.DisplayName == "[NOW] B_D", B.hum.DisplayName)
		check("join: board total", W.data().board[id] == 3000)
		check("join: members best first", res.crew.members[1].id == 102 and res.crew.members[2].id == 101)
		-- full
		local max = CrewConfig.MaxMembers
		CrewConfig.MaxMembers = 3
		check("join: C fills it to 3", W.call("CrewJoin", C, crew.code).ok)
		check("join: D finds it full", W.call("CrewJoin", D, crew.code).why == "full")
		CrewConfig.MaxMembers = max
		-- Best Chase goes in SyncDelay later
		W.profiles[C].bestChase = 5000
		W.profiles[C].cash = 0
		C:SetAttribute("BestChase", 5000) -- (what DataService:push does)
		W.tick(CrewConfig.SyncDelay - 1)
		local rec = HS:JSONDecode(W.data().crews["c_" .. id])
		check("best chase: not yet before SyncDelay", rec.members["103"].b == 300)
		W.tick(2)
		rec = HS:JSONDecode(W.data().crews["c_" .. id])
		check("best chase: in after SyncDelay", rec.members["103"].b == 5000, rec.members["103"].b)
		check("best chase: total 8000", rec.total == 8000 and W.data().board[id] == 8000, rec.total)
		-- info
		clock += 30
		local info = W.call("CrewInfo", B)
		check("info: C first now", info.ok and info.crew and info.crew.members[1].id == 103)
		-- the owner leaves: C (best) takes over
		res = W.call("CrewLeave", A)
		check("leave ok", res and res.ok)
		rec = HS:JSONDecode(W.data().crews["c_" .. id])
		check("owner passes to the best chase", rec.owner == 103, rec.owner)
		check("leave: A's name plain, attributes gone", A.hum.DisplayName == "A_D" and A:GetAttribute("CrewId") == nil and W.profiles[A].crew == nil)
		check("leave: total 7000", rec.total == 7000 and W.data().board[id] == 7000)
		check("leave: not in a crew", W.call("CrewLeave", A).why == "nocrew")
		-- the last ones out: the crew is gone, its name and code free
		W.call("CrewLeave", B)
		W.call("CrewLeave", C)
		d = W.data()
		check("last out: crew removed", d.crews["c_" .. id] == nil)
		check("last out: name + code free", HS:JSONDecode(d.crews["name_night owls"]) == "" and HS:JSONDecode(d.crews["code_" .. crew.code]) == "")
		check("last out: off the board", d.board[id] == nil)
		res = W.call("CrewCreate", E, "night owls", "NO")
		check("the name can be used again", res and res.ok, res and res.why)
		local idE = res.crew.id
		-- a name held by a crew that no longer exists (a crash between writes) is free
		res = W.call("CrewCreate", D, "Ghosts", "GH")
		local idD = res.crew.id
		W.CrewStore.remove("c_" .. idD)
		W.profiles[D].crew = nil
		res = W.call("CrewCreate", A, "GHOSTS", "GG")
		check("a stale name hold is free", res and res.ok, res and res.why)
		local idA = res.crew.id
		-- stale profiles
		local F = fakePlayer(106, "F")
		W.join(F, 10, { cash = 0, bestChase = 10, crew = "deadbeefdeadbeef" })
		check("stale crew cleared on load", W.profiles[F].crew == nil and F:GetAttribute("CrewId") == nil)
		local Gp = fakePlayer(107, "G")
		W.join(Gp, 10, { cash = 0, bestChase = 10, crew = idE })
		check("a crew that doesn't list you is cleared", W.profiles[Gp].crew == nil)
		local H = fakePlayer(108, "H")
		W.join(H, 0, { cash = 0, bestChase = 0, crew = idE }) -- not listed either
		-- a member rejoining: tagged again
		local E2 = E
		E2.hum.DisplayName = "E_D"
		E2:SetAttribute("CrewTag", nil)
		W.CrewService:syncNow(E2)
		check("rejoin: tag back", E2.hum.DisplayName == "[NO] E_D" and E2:GetAttribute("CrewTag") == "NO", E2.hum.DisplayName)
		-- the LEADERBOARD (named TOP GANGS until 11-06)
		W.call("CrewJoin", B, W.call("CrewInfo", A).crew.code) -- B (2000) into A's GHOSTS (1000)
		W.CrewStore.setScore("gonecrew0000001", 999999) -- a board entry whose crew is gone (never seen here)
		-- (Ghosts, removed behind the server's back above, stays on the board while its name / tag is cached, up to
		-- Top.InfoLife; past that it is checked and taken off)
		clock += CrewConfig.Top.Refresh + 1
		local early = W.call("CrewTop", B)
		local cachedStale = false
		for _, r in early.rows do
			cachedStale = cachedStale or r.id == idD
		end
		check("top: a cached gone crew stays until InfoLife", cachedStale)
		clock += CrewConfig.Top.InfoLife + 1
		local top = W.call("CrewTop", B)
		check("top: answer", top and top.ok and type(top.rows) == "table")
		check("top: gone crew dropped", #top.rows == 2, #top.rows)
		check("top: order by total", top.rows[1].id == idA and top.rows[1].total == 3000 and top.rows[2].id == idE, top.rows[1] and top.rows[1].total)
		check("top: rank, tag, size", top.rows[1].rank == 1 and top.rows[1].tag == "GG" and top.rows[1].n == 2 and top.rows[2].rank == 2)
		check("top: mine", top.mine == idA)
		check("top: gone crew off the board", W.data().board["gonecrew0000001"] == nil)
		check("top: cached inside Refresh", W.call("CrewTop", B).rows == top.rows)
	elseif part == "codes" then
		local W = server()
		local san
		for _, s in W.sanitizers do
			if s.owner == "CodeService" then
				san = s.fn
			end
		end
		check("normalize", CodeConfig.normalize(" ab c ") == "ABC" and CodeConfig.normalize("x-y_z") == "X-Y_Z")
		check("normalize refuses", CodeConfig.normalize("") == nil and CodeConfig.normalize(string.rep("a", 21)) == nil and CodeConfig.normalize("a!b") == nil)
		local P1 = fakePlayer(201, "P1")
		W.join(P1, 0)
		check("no codes yet: INVALID", W.call("RedeemCode", P1, "FREE5K").why == "invalid")
		W.CodeService.debugCodes = {
			FREE5K = { cash = 5000 },
			CRATES = { crate = "Street", crates = 2 },
			OLD = { cash = 1, expires = os.time() - 10 },
		}
		check("unknown code", W.call("RedeemCode", P1, "NOPE").why == "invalid")
		local r = W.call("RedeemCode", P1, "free 5k")
		check("cash code", r.ok and r.cash == 5000 and W.profiles[P1].cash == 5000, W.profiles[P1].cash)
		check("used once", W.call("RedeemCode", P1, "FREE5K").why == "used" and W.profiles[P1].cash == 5000)
		check("expired", W.call("RedeemCode", P1, "old").why == "expired")
		r = W.call("RedeemCode", P1, "crates")
		check("crate code", r.ok and r.crate == "Street" and r.crates == 2 and #W.crates == 1 and W.crates[1].n == 2)
		check("remembered in the profile", type(W.profiles[P1].codes) == "table" and W.profiles[P1].codes.FREE5K ~= nil and W.profiles[P1].codes.CRATES ~= nil)
		local P2 = fakePlayer(202, "P2")
		W.join(P2, 0)
		check("another player can use it", W.call("RedeemCode", P2, "FREE5K").ok)
		local raw = { codes = { BAD = "x", [5] = 1 } }
		for i = 1, 305 do
			raw.codes["C" .. i] = i
		end
		local pr = {}
		san(pr, raw)
		local n = 0
		for _ in pr.codes do
			n += 1
		end
		check("sanitizer keeps the newest 300", n == 300 and pr.codes.C305 == 305 and pr.codes.C5 == nil, n)
		check("sanitizer drops bad rows", pr.codes.BAD == nil)
	elseif part == "ui" then
		local W = server()
		W.CrewService.debug.filter = function()
			return true
		end
		W.CodeService.debugCodes = { FREE5K = { cash = 5000 } }
		-- other crews for the LEADERBOARD (and "Desert Kings" for the taken-name check)
		local others = {}
		for i, def in { { "Desert Kings", "DK", 9000 }, { "Neon Riders", "NEO", 4000 }, { "Midnight Highway", "LNG", 2500 } } do
			local p = fakePlayer(300 + i, "Other" .. i)
			W.join(p, def[3])
			table.insert(others, W.call("CrewCreate", p, def[1], def[2]).crew)
		end
		local me = fakePlayer(400, "Cedar_RB_with_a_long_name", true)
		W.join(me, 1234)
		-- the client side: real UI modules, a fake panel host, Net -> the server above
		local clientNet = {
			invoke = function(name: string, ...): any
				return W.net[name](me, ...)
			end,
			send = function() end,
		}
		overrides.Net = clientNet
		overrides.CrewConfig = CrewConfig
		overrides.CodeConfig = CodeConfig
		local realShared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
		local sharedTok: any = {
			Name = "Shared",
			WaitForChild = function(_, n: string): any
				if overrides[n] ~= nil then
					return token(n, overrides[n])
				end
				return realShared:WaitForChild(n, 5)
			end,
			FindFirstChild = function(_, n: string): any
				if overrides[n] ~= nil then
					return token(n, overrides[n])
				end
				return realShared:FindFirstChild(n)
			end,
		}
		local sounds: { string } = {}
		local uiFolder = token("UI")
		local sps = token("StarterPlayerScripts", nil, { UI = uiFolder })
		local SC = {
			get = function()
				return nil
			end,
			set = function() end,
			touchDevice = function()
				return false
			end,
		}
		add(sps, token("Controllers", nil, { SettingsController = token("SettingsController", SC) }))
		add(uiFolder, token("UISounds", {
			hover = function() end,
			click = function() end,
			play = function(k: string)
				table.insert(sounds, k)
			end,
		}))
		local cliPlayers = { LocalPlayer = me }
		local cli = { Players = cliPlayers, GroupService = {
			GetGroupInfoAsync = function()
				return { EmblemUrl = "rbxassetid://1" }
			end,
			PromptJoinAsync = function() end,
		} }
		local ctask = setmetatable({
			spawn = function(f: any, ...): any
				return task.spawn(function(...)
					local ok, err = pcall(f, ...)
					if not ok then
						table.insert(warns, "ui thread: " .. tostring(err))
					end
				end, ...)
			end,
		}, { __index = task })
		local function mod(name: string, url: string): any
			local tok = add(uiFolder, token(name))
			tok.__mod = load(url, envFor(tok, cli, { os = os, task = ctask }))
			return tok.__mod
		end
		-- this copy's own ProgressConfig (main's + the CREW icon, 11-06), loaded fresh from disk: ShopIcons draws the
		-- uploaded icons from it (require would hand back the module as Studio first loaded it)
		do
			local cfgShared = token("Shared", nil, { Config = token("Config", require(realShared:WaitForChild("Config"))) })
			overrides.ProgressConfig = load(SRC("src/ReplicatedStorage/Shared/ProgressConfig.lua"), envFor(add(cfgShared, token("ProgressConfig")), {}))
		end
		local UIKit = mod("UIKit", ROOT .. "src/Client/UI/UIKit.lua")
		UIKit.Shared = sharedTok
		local ShopIcons = mod("ShopIcons", SRC("src/StarterPlayer/StarterPlayerScripts/UI/ShopIcons.lua"))
		mod("TextField", SRC("src/StarterPlayer/StarterPlayerScripts/UI/TextField.lua"))
		mod("Slider", ROOT .. "src/Client/UI/Slider.lua")
		-- the panel host's shell, as PanelHost.shell draws it
		local closed = 0
		local PH: any = {}
		function PH.button(ui: any, parent: Instance, o: any): any
			local fn = o.onActivate
			if fn and ui.register then
				local o2 = table.clone(o)
				o2.onActivate = nil
				local b = UIKit.button(parent, o2)
				ui.register(b, fn)
				return b
			end
			return UIKit.button(parent, o)
		end
		function PH.close()
			closed += 1
		end
		function PH.shell(ui: any, o: any): any
			local C, F = UIKit.C, UIKit.F
			local P = ui.phone
			local W_ = o.w or (if P then 420 else 520)
			local H = o.h or (if P then 360 else 560)
			local maxH = ui.root.Size.Y.Offset - (if P then 16 else 60)
			if maxH > 100 then
				H = math.min(H, maxH)
			end
			local pd = if P then 10 else 18
			local panel = UIKit.frame(ui.screen, {
				Name = o.name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(W_, H), BackgroundTransparency = 0.06, BackgroundColor3 = C.panel,
			})
			local hh = ui:_t(if P then 36 else 42)
			ShopIcons.draw(o.icon, panel, if P then 22 else 26, C.silver, UDim2.fromOffset(pd + hh / 2, pd + hh / 2))
			if o.title then
				UIKit.label(panel, o.title, if P then 15 else 19, F.display, C.silver, { Size = UDim2.fromOffset(240, hh), Position = UDim2.fromOffset(pd + hh + 4, pd) })
			end
			local close = PH.button(ui, panel, {
				name = "Close", style = "ghost", size = UDim2.fromOffset(hh, hh), radius = hh // 2,
				anchor = Vector2.new(1, 0), pos = UDim2.new(1, -pd, 0, pd), onActivate = PH.close,
			})
			local bodyY = pd + hh + (if P then 8 else 14)
			local body = UIKit.new("ScrollingFrame", {
				Name = "Body", BackgroundTransparency = 1, BorderSizePixel = 0, Selectable = false,
				Position = UDim2.fromOffset(pd, bodyY), Size = UDim2.new(1, -pd * 2, 1, -(bodyY + pd)),
				CanvasSize = UDim2.new(), ScrollBarThickness = 3, VerticalScrollBarInset = Enum.ScrollBarInset.Always,
			}, panel)
			return {
				panel = panel, body = body, close = close, W = W_ - pd * 2 - 8, pd = pd,
				button = function(parent: Instance, oo: any): any
					return PH.button(ui, parent, oo)
				end,
			}
		end
		add(uiFolder, token("PanelHost", PH))
		local CrewPanel = mod("CrewPanel", SRC("src/StarterPlayer/StarterPlayerScripts/UI/CrewPanel.lua"))
		local SettingsPanel = mod("SettingsPanel", SRC("src/StarterPlayer/StarterPlayerScripts/UI/SettingsPanel.lua"))

		local gui = Instance.new("ScreenGui")
		gui.Name = "ClaudeCrewSim"
		gui.Enabled = opts.show == true
		gui.Parent = game:GetService("CoreGui")
		-- opts.stopAt = "<phone|pc>:<start|step1|step2|taken|mine|top|settings>": the run stops there and leaves that panel on
		-- screen (the ScreenGui shown, its device root scaled to fit the view) for a picture of the Studio window
		-- (PrintWindow: capture_screenshot doesn't show CoreGui); part = "clear" removes it afterwards
		local STOP = {}
		local stoppedAt = nil
		local okRun, errRun = pcall(function()
			for _, dev in { { "phone", true, 900, 420, 40 }, { "pc", false, 1500, 860, 0 } } do
				local tag, P = dev[1], dev[2]
				local root = UIKit.frame(gui, { Name = "Root_" .. tag, Size = UDim2.fromOffset(dev[3], dev[4]) })
				local function stopHere(at: string, bottom: boolean?)
					if opts.stopAt ~= tag .. ":" .. at then
						return
					end
					gui.Enabled = true
					task.wait()
					-- the device root centred in the view, scaled so its panel fills the view (not past its own size);
					-- bottom = its body scrolled to the end
					local vs = gui.AbsoluteSize
					local panel = (root:FindFirstChild("Crew") or root:FindFirstChild("Settings")) :: any
					local pbody = panel and panel:FindFirstChild("Body")
					if bottom and pbody then
						pbody.CanvasPosition = Vector2.new(0, 1e5)
					end
					local pw, ph = if panel then panel.Size.X.Offset else root.Size.X.Offset, if panel then panel.Size.Y.Offset else root.Size.Y.Offset
					root.AnchorPoint = Vector2.new(0.5, 0.5)
					root.Position = UDim2.fromScale(0.5, 0.5)
					local sc = Instance.new("UIScale")
					sc.Name = "PreviewScale"
					sc.Scale = math.min(1, (vs.X - 16) / pw, (vs.Y - 16) / ph)
					sc.Parent = root
					task.wait()
					task.wait()
					stoppedAt = opts.stopAt
					error(STOP, 0)
				end
				local regs: { [any]: any } = {}
				local ui: any = {
					phone = P, screen = root, root = root, minT = dev[5], input = "Keyboard", profile = { settings = {} },
					register = function(b: any, fn: any)
						regs[b] = fn
					end,
					listCovers = function()
						return false
					end,
					listCut = function()
						return 0
					end,
				}
				function ui:_t(h: number): number
					return math.max(h, self.minT)
				end
				local function press(panelRoot: Instance, name: string): boolean
					local b = panelRoot:FindFirstChild(name, true)
					local fn = b and regs[b]
					if fn and not b:GetAttribute("Disabled") then
						fn()
						return true
					end
					return false
				end
				local function find(panelRoot: Instance, name: string): any
					return panelRoot:FindFirstChild(name, true)
				end
				-- everything inside the scrolling body stays inside its width; text that may not be cut fits
				local function layout(p: any, what: string)
					task.wait()
					task.wait()
					local body = p.shell.body
					local x0, x1 = body.AbsolutePosition.X - 1, body.AbsolutePosition.X + body.AbsoluteSize.X + 1
					local bad, cut = {}, {}
					for _, o in body:GetDescendants() do
						if o:IsA("GuiObject") and o.Visible and o.AbsoluteSize.X > 0 then
							local a, b = o.AbsolutePosition.X, o.AbsolutePosition.X + o.AbsoluteSize.X
							if a < x0 or b > x1 then
								table.insert(bad, o.Name .. string.format("(%d..%d)", a - x0, b - x1))
							end
							if o:IsA("TextLabel") and o.Text ~= "" and o.TextTruncate == Enum.TextTruncate.None and not o.TextScaled
								and (o.TextBounds.X > o.AbsoluteSize.X + 1 or o.TextBounds.Y > o.AbsoluteSize.Y + 1) then
								table.insert(cut, string.format("%s:%s (%dx%d text %dx%d size %d)", o.Name, o.Text, o.AbsoluteSize.X, o.AbsoluteSize.Y, o.TextBounds.X, o.TextBounds.Y, o.TextSize))
							end
						end
					end
					check(tag .. " " .. what .. ": inside the body's width", #bad == 0, table.concat(bad, ", "))
					check(tag .. " " .. what .. ": text fits", #cut == 0, table.concat(cut, ", "))
					local tb = p.tabBar
					if tb then
						local tbad = {}
						for _, o in tb:GetChildren() do
							if o:IsA("GuiObject") then
								local lbl = o:FindFirstChild("Label")
								if o.AbsolutePosition.X + o.AbsoluteSize.X > tb.AbsolutePosition.X + tb.AbsoluteSize.X + 1 or (lbl and not lbl.TextFits) then
									table.insert(tbad, o.Name)
								end
							end
						end
						check(tag .. " " .. what .. ": tabs fit", #tbad == 0, table.concat(tbad, ", "))
					end
				end
				-- CREW panel, not in a crew: JOIN / CREATE (the create card and the join card on one page) + LEADERBOARD
				local cp = CrewPanel.new(ui)
				local pr = cp.shell.panel
				local crewArt = overrides.ProgressConfig.Icons.crew
				local crewImg = find(pr, "Icon_crew") and find(pr, "Icon_crew"):FindFirstChild("Image")
				check(tag .. " CREW title icon = the uploaded art", type(crewArt) == "string" and string.match(crewArt, "^rbxassetid://%d+$") ~= nil
					and crewImg ~= nil and crewImg.Image == crewArt, if crewImg then crewImg.Image else "drawn")
				local function tabWord(n: string): string?
					local b = find(pr, n)
					local l = b and b:FindFirstChild("Label")
					return l and l.Text
				end
				-- a RichText label's words without the marks, and whether its brackets are the tag's blue
				local function plain(l: any): string
					return if l then (string.gsub(l.Text, "<[^>]->", "")) else "?"
				end
				local function blueBrackets(l: any): boolean
					local b = '<font color="' .. CrewConfig.TagBlue .. '">'
					return l ~= nil and l.RichText == true and string.find(l.Text, b .. "[</font>", 1, true) ~= nil and string.find(l.Text, b .. "]</font>", 1, true) ~= nil
				end
				-- the tabs: on phones in the title row (right of CREW, left of the X), on PC their own row under it
				task.wait()
				local tb, closeB = cp.tabBar, cp.shell.close
				local titleL = pr:FindFirstChildWhichIsA("TextLabel")
				local tbX0, tbX1 = tb.AbsolutePosition.X, tb.AbsolutePosition.X + tb.AbsoluteSize.X
				if P then
					check(tag .. " tabs in the title row", math.abs(tb.AbsolutePosition.Y - closeB.AbsolutePosition.Y) < 1 and tbX1 <= closeB.AbsolutePosition.X - 4
						and titleL ~= nil and tbX0 >= titleL.AbsolutePosition.X + titleL.TextBounds.X + 6,
						string.format("tabs x %d..%d y %d, X at %d y %d, title ends %d", tbX0, tbX1, tb.AbsolutePosition.Y, closeB.AbsolutePosition.X, closeB.AbsolutePosition.Y, titleL and titleL.AbsolutePosition.X + titleL.TextBounds.X or -1))
				else
					check(tag .. " tabs in their own row", tb.AbsolutePosition.Y >= closeB.AbsolutePosition.Y + closeB.AbsoluteSize.Y)
				end
				check(tag .. " opens on JOIN / CREATE + LEADERBOARD", cp.tab == "join" and cp.step == nil and tabWord("Tab_join") == "JOIN / CREATE"
					and tabWord("Tab_top") == "LEADERBOARD" and not find(pr, "Tab_create") and not find(pr, "Tab_mine"), tostring(tabWord("Tab_join")) .. " | " .. tostring(tabWord("Tab_top")))
				local cc, jc = find(pr, "CreateCard"), find(pr, "JoinCard")
				check(tag .. " create and join on one page", cc ~= nil and jc ~= nil and find(cc, "Create_Start") ~= nil and find(cc, "Emblem") ~= nil and find(jc, "Join_Code") ~= nil and find(jc, "Join_Go") ~= nil)
				task.wait()
				check(tag .. " the two cards side by side, one height", cc.AbsolutePosition.X + cc.AbsoluteSize.X < jc.AbsolutePosition.X
					and math.abs(cc.AbsolutePosition.Y - jc.AbsolutePosition.Y) < 1 and cc.AbsoluteSize.Y == jc.AbsoluteSize.Y,
					string.format("create x %d..%d y %d h %d, join x %d y %d h %d", cc.AbsolutePosition.X, cc.AbsolutePosition.X + cc.AbsoluteSize.X, cc.AbsolutePosition.Y, cc.AbsoluteSize.Y, jc.AbsolutePosition.X, jc.AbsolutePosition.Y, jc.AbsoluteSize.Y))
				check(tag .. " the page fits the panel (no scrolling)", cp.shell.body.CanvasSize.Y.Offset <= cp.shell.body.AbsoluteSize.Y + 1, cp.shell.body.CanvasSize.Y.Offset .. " / " .. cp.shell.body.AbsoluteSize.Y)
				stopHere("start")
				local box = find(pr, "Join_Code"):FindFirstChild("Box")
				box.Text = if opts.at then "bc-df g" else "ab-cd e"
				check(tag .. " code box filters as you type", box.Text == (if opts.at then "BCDFG" else "ABCDE"), box.Text)
				check(tag .. " JOIN dim until the code is whole", find(pr, "Join_Go"):GetAttribute("Disabled") == true)
				box.Text = "ZZZZZZ"
				check(tag .. " JOIN lit at 6", find(pr, "Join_Go"):GetAttribute("Disabled") == false)
				press(pr, "Join_Go")
				check(tag .. " unknown code: red line", find(pr, "Answer").Text == "CODE NOT FOUND", find(pr, "Answer").Text)
				box.Text = "ZZZZZY"
				check(tag .. " typing clears the red line", find(pr, "Answer").Text == "", find(pr, "Answer").Text)
				layout(cp, "JOIN / CREATE")
				-- CREATE, step 1: the name
				press(pr, "Create_Start")
				check(tag .. " CREATE: step 1, the name", cp.step == 1 and cp.tab == "join" and find(pr, "Preview") ~= nil and find(pr, "Create_Name") ~= nil
					and find(pr, "Create_Tag") == nil and find(pr, "Join_Code") == nil and find(pr, "StepTitle").Text == "NAME YOUR CREW" and find(pr, "Count").Text == "1/2")
				check(tag .. " NEXT dim until the name passes, no tick", find(pr, "Create_Next"):GetAttribute("Disabled") == true and find(pr, "Rule"):FindFirstChild("Icon_check").Visible == false)
				local nameBox = find(pr, "Create_Name"):FindFirstChild("Box")
				nameBox.Text = "Road Wolves!"
				check(tag .. " name box filters", nameBox.Text == "Road Wolves", nameBox.Text)
				check(tag .. " preview follows the name", find(pr, "CrewName").Text == "Road Wolves" and plain(find(pr, "TagLine")) == "[---]" and blueBrackets(find(pr, "TagLine")),
					find(pr, "CrewName").Text .. " | " .. plain(find(pr, "TagLine")))
				local over = find(pr, "OverName")
				check(tag .. " the name line: no icon, centred, the whole width", over ~= nil and find(pr, "Preview"):FindFirstChild("Line2") == nil
					and over.TextXAlignment == Enum.TextXAlignment.Center and math.abs(over.AbsolutePosition.X + over.AbsoluteSize.X / 2 - (find(pr, "Preview").AbsolutePosition.X + find(pr, "Preview").AbsoluteSize.X / 2)) < 1)
				check(tag .. " the rule ticks, NEXT lit", find(pr, "Create_Next"):GetAttribute("Disabled") == false and find(pr, "Rule"):FindFirstChild("Icon_check").Visible == true)
				stopHere("step1")
				check(tag .. " the step fits the panel", cp.shell.body.CanvasSize.Y.Offset <= cp.shell.body.AbsoluteSize.Y + 1, cp.shell.body.CanvasSize.Y.Offset .. " / " .. cp.shell.body.AbsoluteSize.Y)
				layout(cp, "CREATE 1/2")
				-- step 2: the tag
				press(pr, "Create_Next")
				check(tag .. " step 2, the tag", cp.step == 2 and find(pr, "Create_Tag") ~= nil and find(pr, "Create_Name") == nil and find(pr, "StepTitle").Text == "PICK A TAG" and find(pr, "Count").Text == "2/2")
				check(tag .. " CREATE dim until the tag passes", find(pr, "Create_Go"):GetAttribute("Disabled") == true)
				local tagBox = find(pr, "Create_Tag"):FindFirstChild("Box")
				tagBox.Text = "rw1x"
				check(tag .. " tag box filters", tagBox.Text == "RWX", tagBox.Text)
				-- (the name line: "[RWX] " and the display name, cut with "..." by the panel when it doesn't fit)
				local ov = plain(find(pr, "OverName"))
				local nm = string.sub(ov, 7)
				local cutOk = nm == me.DisplayName or (#nm > 3 and string.sub(nm, -3) == "..." and string.sub(me.DisplayName, 1, #nm - 3) == string.sub(nm, 1, -4))
				check(tag .. " preview follows", find(pr, "CrewName").Text == "Road Wolves" and plain(find(pr, "TagLine")) == "[RWX]" and string.sub(ov, 1, 6) == "[RWX] " and cutOk,
					plain(find(pr, "TagLine")) .. " | " .. ov)
				check(tag .. " the tag's brackets blue (tag line and name line)", blueBrackets(find(pr, "TagLine")) and blueBrackets(find(pr, "OverName")))
				local tbox, stepCard = find(pr, "Create_Tag"), find(pr, "StepCard")
				check(tag .. " the tag box centred", math.abs(tbox.AbsolutePosition.X + tbox.AbsoluteSize.X / 2 - (stepCard.AbsolutePosition.X + stepCard.AbsoluteSize.X / 2)) < 1.5)
				check(tag .. " CREATE lit", find(pr, "Create_Go"):GetAttribute("Disabled") == false)
				stopHere("step2")
				layout(cp, "CREATE 2/2")
				-- BACK keeps what was typed; a name the server refuses sends you back to step 1
				press(pr, "Create_Back")
				check(tag .. " BACK: step 1, the name kept", cp.step == 1 and find(pr, "Create_Name"):FindFirstChild("Box").Text == "Road Wolves")
				find(pr, "Create_Name"):FindFirstChild("Box").Text = "Desert Kings"
				press(pr, "Create_Next")
				check(tag .. " NEXT: the tag kept", cp.step == 2 and find(pr, "Create_Tag"):FindFirstChild("Box").Text == "RWX")
				press(pr, "Create_Go")
				task.wait()
				check(tag .. " a taken name: back to step 1, NAME TAKEN", cp.step == 1 and cp.crew == nil and find(pr, "Answer").Text == "NAME TAKEN"
					and find(pr, "Create_Name"):FindFirstChild("Box").Text == "Desert Kings", tostring(cp.step) .. " | " .. find(pr, "Answer").Text)
				stopHere("taken")
				-- a pad's B goes a step back, then closes
				local closed0 = closed
				cp:onKey(Enum.KeyCode.ButtonB)
				check(tag .. " B: back to JOIN / CREATE", cp.step == nil and find(pr, "Join_Code") ~= nil and closed == closed0)
				cp:onKey(Enum.KeyCode.ButtonB)
				check(tag .. " B again closes", closed == closed0 + 1)
				-- make it
				press(pr, "Create_Start")
				local myName = if P then "Road Wolves" else "Night Shift"
				find(pr, "Create_Name"):FindFirstChild("Box").Text = myName
				press(pr, "Create_Next")
				press(pr, "Create_Go")
				task.wait()
				check(tag .. " created: MY CREW", cp.tab == "mine" and cp.step == nil and cp.crew and cp.crew.name == myName and cp.crew.tag == "RWX", cp.tab)
				check(tag .. " the tag over my character", me.hum.DisplayName == "[RWX] " .. me.DisplayName, me.hum.DisplayName)
				check(tag .. " MY CREW + LEADERBOARD tabs", find(pr, "Tab_mine") and tabWord("Tab_top") == "LEADERBOARD" and not find(pr, "Tab_join"))
				check(tag .. " the invite code shown", find(pr, "Code").Text == cp.crew.code)
				check(tag .. " MY CREW: [TAG] in blue brackets", plain(find(find(pr, "Header"), "Tag")) == "[RWX]" and blueBrackets(find(find(pr, "Header"), "Tag")))
				-- two others join, one with a long name
				local o1, o2 = fakePlayer(500 + (if P then 0 else 10), "Friend_With_A_Very_Long_Name_X"), fakePlayer(501 + (if P then 0 else 10), "Pal")
				W.join(o1, 99999)
				W.join(o2, 10)
				W.call("CrewJoin", o1, cp.crew.code)
				W.call("CrewJoin", o2, cp.crew.code)
				clock += 30
				cp:fetchInfo()
				task.wait()
				check(tag .. " members listed best first", cp.crew.count == 3 and find(pr, "Member_" .. o1.UserId) ~= nil and cp.crew.members[1].id == o1.UserId)
				check(tag .. " you striped", find(pr, "Member_400"):FindFirstChild("Stripe") ~= nil and find(pr, "Member_" .. o1.UserId):FindFirstChild("Stripe") == nil)
				stopHere("mine")
				layout(cp, "MY CREW")
				-- LEADERBOARD
				clock += CrewConfig.Top.Refresh + 1
				press(pr, "Tab_top")
				check(tag .. " LEADERBOARD rows", cp.tab == "top" and find(pr, "Gang_1") ~= nil and find(pr, "Gang_4") ~= nil, #(cp.topRows or {}))
				local mineRow
				for _, r in cp.topRows or {} do
					if r.id == cp.crew.id then
						mineRow = r
					end
				end
				check(tag .. " my crew on the board, striped", mineRow ~= nil and find(pr, "Gang_" .. mineRow.rank):FindFirstChild("Stripe") ~= nil)
				local noTag, plates, byMoney = true, true, true
				for i, r in cp.topRows or {} do
					local row = find(pr, "Gang_" .. r.rank)
					noTag = noTag and row ~= nil and row:FindFirstChild("Tag", true) == nil and row:FindFirstChild("Name").Text == r.name
					local pl = row and row:FindFirstChild("Place")
					plates = plates and pl ~= nil and pl.ClipsDescendants == true and pl:FindFirstChild("Plate") ~= nil and pl:FindFirstChild("Rank").Text == "P" .. r.rank
					local nxt = (cp.topRows :: any)[i + 1]
					byMoney = byMoney and (nxt == nil or (tonumber(r.total) or 0) >= (tonumber(nxt.total) or 0))
				end
				check(tag .. " LEADERBOARD: names only, no tag", noTag)
				check(tag .. " LEADERBOARD: P1, P2 ... racing plates", plates)
				check(tag .. " LEADERBOARD: ordered by $ (the members' Best Chase)", byMoney)
				stopHere("top")
				layout(cp, "LEADERBOARD")
				-- leave (twice), then a re-join with the code
				press(pr, "Tab_mine")
				local code = cp.crew.code
				press(pr, "Leave")
				check(tag .. " first LEAVE asks", cp.crew ~= nil and find(pr, "Leave"):FindFirstChild("Label").Text == "SURE?")
				task.wait(0.3) -- (the panel host's own debounce is 0.25 s; the fake host has none)
				press(pr, "Leave")
				check(tag .. " second LEAVE leaves", cp.crew == nil and cp.tab == "join" and cp.step == nil and find(pr, "Join_Code") ~= nil and me.hum.DisplayName == me.DisplayName, cp.tab)
				find(pr, "Join_Code"):FindFirstChild("Box").Text = code
				press(pr, "Join_Go")
				check(tag .. " joined back by code", cp.tab == "mine" and cp.crew and cp.crew.code == code)
				W.call("CrewLeave", me)
				W.call("CrewLeave", o1)
				W.call("CrewLeave", o2)
				cp:destroy()
				check(tag .. " no sound errors", true, table.concat(sounds, ","))
				table.clear(sounds)
				-- SETTINGS > CODES
				local sp = SettingsPanel.new(ui)
				local spr = sp.shell.panel
				stopHere("settings", true)
				local head, join, row = find(spr, "Row_codes"), find(spr, "Codes_Join"), find(spr, "Codes_Row")
				check(tag .. " CODES section", head ~= nil and join ~= nil and row ~= nil and find(spr, "Codes_Redeem") ~= nil)
				local lastRow = 0
				for _, c in sp.shell.body:GetChildren() do
					if c:IsA("GuiObject") and string.sub(c.Name, 1, 4) == "Row_" and c ~= head then
						lastRow = math.max(lastRow, c.Position.Y.Offset + c.Size.Y.Offset)
					end
				end
				check(tag .. " CODES under the last setting", head.Position.Y.Offset >= lastRow, head.Position.Y.Offset .. " >= " .. lastRow)
				check(tag .. " the canvas reaches the answer", sp.shell.body.CanvasSize.Y.Offset >= find(spr, "Codes_Answer").Position.Y.Offset + find(spr, "Codes_Answer").Size.Y.Offset)
				check(tag .. " the community line", find(spr, "Line").Text == "Join Community for Reward Codes!")
				local grp = find(join, "Group")
				check(tag .. " the line fits the panel", grp.AbsoluteSize.X <= join.AbsoluteSize.X - 8, grp.AbsoluteSize.X .. " / " .. join.AbsoluteSize.X)
				local dc = find(join, "Discord")
				check(tag .. " the community line: Discord icon, no card, nothing to press", join.ClassName == "Frame" and join.BackgroundTransparency == 1
					and not press(spr, "Codes_Join") and dc ~= nil and dc:IsA("ImageLabel") and string.find(dc.Image, "discord", 1, true) ~= nil
					and find(join, "Emblem") == nil, join.ClassName .. " " .. tostring(dc and dc.Image))
				if opts.at then
					-- (main's version) the Discord icon only where Roblox's policy allows it; edit mode can't ask: hidden
					check(tag .. " Discord icon hidden without the policy's yes", dc ~= nil and dc.Visible == false, tostring(dc and dc.Visible))
					SettingsPanel.debugDiscord = true
					sp:render()
					local join2 = find(spr, "Codes_Join")
					local dc2 = find(join2, "Discord")
					check(tag .. " Discord icon shown when allowed", dc2 ~= nil and dc2.Visible == true)
					local grp2 = find(join2, "Group")
					check(tag .. " the line still fits with the icon", grp2.AbsoluteSize.X <= join2.AbsoluteSize.X - 8, grp2.AbsoluteSize.X .. " / " .. join2.AbsoluteSize.X)
					SettingsPanel.debugDiscord = nil
					sp:render()
				end
				local cbox = find(spr, "Codes_Box"):FindFirstChild("Box")
				cbox.Text = "free 5k!"
				check(tag .. " code box filters", cbox.Text == "FREE5K", cbox.Text)
				press(spr, "Codes_Redeem")
				local ans = find(spr, "Codes_Answer")
				local val = find(ans, "Value")
				check(tag .. " redeemed: +5,000 in green", val ~= nil and val.Text == "5,000" and cbox.Text == "", val and val.Text)
				cbox.Text = "FREE5K"
				press(spr, "Codes_Redeem")
				local said = ans:FindFirstChildWhichIsA("TextLabel")
				check(tag .. " again: ALREADY USED", said ~= nil and said.Text == "ALREADY USED", said and said.Text)
				cbox.Text = "NOPE"
				press(spr, "Codes_Redeem")
				said = ans:FindFirstChildWhichIsA("TextLabel")
				check(tag .. " unknown: INVALID CODE", said ~= nil and said.Text == "INVALID CODE")
				sp:render()
				check(tag .. " typed text kept on a redraw", find(spr, "Codes_Box"):FindFirstChild("Box").Text == "NOPE")
				layout(sp, "SETTINGS")
				sp:destroy()
				W.profiles[me].codes = nil
				root:Destroy()
			end
			-- tablets with Roblox's leaderboard on (it covers the screen's right ~380 units): the wide CREW panel moves left
			-- until its right edge clears the list
			do
				local root = UIKit.frame(gui, { Name = "Root_tablet", Size = UDim2.fromOffset(1280, 720) })
				local ui: any = {
					phone = false, screen = root, root = root, minT = 0, input = "Keyboard", profile = { settings = {} },
					register = function() end,
					listCovers = function()
						return true
					end,
					listCut = function()
						return 380
					end,
				}
				function ui:_t(h: number): number
					return math.max(h, self.minT)
				end
				local cp = CrewPanel.new(ui)
				local p = cp.shell.panel
				local right = 640 + p.Position.X.Offset + p.Size.X.Offset / 2
				local leftEdge = 640 + p.Position.X.Offset - p.Size.X.Offset / 2
				check("tablet: the CREW panel clears the leaderboard", right <= 1280 - 380 - 9 and leftEdge >= 10, string.format("panel %d..%d", leftEdge, right))
				check("tablet: the X stays in its corner", cp.shell.close.Position.X.Offset == -cp.shell.pd, tostring(cp.shell.close.Position.X.Offset))
				cp:destroy()
				root:Destroy()
			end
		end)
		if stoppedAt then
			return "STOPPED at " .. stoppedAt .. ", the panel on screen (part = \"clear\" removes it)"
		end
		if not opts.keep then
			gui:Destroy()
		end
		check("ui ran without an error", okRun, errRun)
	elseif part == "nametag" then
		-- The real CrewNametagController (the names over crew members' characters) on fake players: a character = a table
		-- with a fake humanoid (its property signals fired by setHum) and a head; a fake camera; its plates go into an
		-- unparented folder; update() run by hand. Nothing in the place is touched.
		local NONE, VIEWER = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidDisplayDistanceType.Viewer
		local function npc(name: string): any
			local p: any = { Name = name, DisplayName = name .. "_D", attrs = {}, attrSig = {} }
			p.CharacterAdded, p.CharacterRemoving = signal(), signal()
			function p:GetAttribute(k: string): any
				return self.attrs[k]
			end
			function p:SetAttribute(k: string, v: any)
				if self.attrs[k] ~= v then
					self.attrs[k] = v
					local s = self.attrSig[k]
					if s then
						s:Fire()
					end
				end
			end
			function p:GetAttributeChangedSignal(k: string): any
				self.attrSig[k] = self.attrSig[k] or signal()
				return self.attrSig[k]
			end
			local hum: any = { DisplayDistanceType = VIEWER, Health = 100, SeatPart = nil, NameDisplayDistance = 100, sigs = {} }
			function hum:GetPropertyChangedSignal(k: string): any
				self.sigs[k] = self.sigs[k] or signal()
				return self.sigs[k]
			end
			local char: any = {}
			local head: any = { Position = Vector3.new(0, 5, 0), Size = Vector3.new(2, 1, 1), Parent = char }
			function char:WaitForChild(n: string): any
				return if n == "Humanoid" then hum elseif n == "Head" then head else nil
			end
			p.Character, p.hum = char, hum
			return p
		end
		local function setHum(hum: any, k: string, v: any)
			hum[k] = v
			local s = hum.sigs[k]
			if s then
				s:Fire()
			end
		end
		local function plainOf(s: any): string
			return if type(s) == "string" then (string.gsub(s, "<[^>]->", "")) else "?"
		end
		local me, other, lone = npc("Me"), npc("Rival"), npc("Lone")
		me:SetAttribute("CrewTag", "AAA")
		other:SetAttribute("CrewTag", "RWX")
		local fakePlayers: any = { LocalPlayer = me, PlayerAdded = signal(), PlayerRemoving = signal() }
		function fakePlayers:GetPlayers(): any
			return { me, other, lone }
		end
		local bound = nil
		local fakeRun = {
			BindToRenderStep = function(_, _, _, fn)
				bound = fn
			end,
		}
		local folder = Instance.new("Folder")
		folder.Name = "Nameplates"
		local cam: any = {
			CFrame = CFrame.new(0, 6, 20),
			WaitForChild = function()
				return folder
			end,
		}
		local okRun, errRun = pcall(function()
			local NC = load(SRC("src/StarterPlayer/StarterPlayerScripts/Controllers/CrewNametagController.lua"), envFor(token("CrewNametagController"), {
				Players = fakePlayers,
				RunService = fakeRun,
				ReplicatedStorage = token("ReplicatedStorage", nil, { Shared = token("Shared", nil, { CrewConfig = token("CrewConfig", CrewConfig) }) }),
			}, { workspace = { CurrentCamera = cam } }))
			NC:Init()
			NC:Start()
			check("nametag: drawn every frame after the camera", type(bound) == "function")
			NC.update()
			local st = NC.state()
			local blue = '<font color="' .. CrewConfig.TagBlue .. '">'
			check("nametag: none over yourself", st.Me == nil)
			check("nametag: a crew member's plate reads [RWX] Name, the brackets blue", st.Rival ~= nil and st.Rival.plate and plainOf(st.Rival.rich) == "[RWX] Rival_D"
				and string.find(st.Rival.rich, blue .. "[</font>", 1, true) ~= nil and string.find(st.Rival.rich, blue .. "]</font>", 1, true) ~= nil, st.Rival and st.Rival.rich)
			check("nametag: Roblox's own name hidden for them", other.hum.DisplayDistanceType == NONE)
			check("nametag: over the head, in sight", st.Rival.shown and st.Rival.at.Y > 5.5 and st.Rival.at.Y < 8, tostring(st.Rival.at))
			check("nametag: none without a crew, Roblox's name kept", st.Lone ~= nil and not st.Lone.plate and lone.hum.DisplayDistanceType == VIEWER)
			check("nametag: the plates in the camera's Nameplates folder (hidden with the car names in the lobby)", folder:FindFirstChild("CrewNametag_Rival") ~= nil)
			-- seated: out of sight (the car's nameplate carries the name); getting up, DriverPoseController gives Roblox's
			-- name back: hidden again
			other.hum.SeatPart = {}
			NC.update()
			check("nametag: seated, out of sight", not NC.state().Rival.shown)
			other.hum.SeatPart = nil
			setHum(other.hum, "DisplayDistanceType", VIEWER)
			NC.update()
			check("nametag: up again, ours back and Roblox's hidden again", other.hum.DisplayDistanceType == NONE and NC.state().Rival.shown)
			-- past the humanoid's name distance: out of sight; farther in reach: a bigger plate (the car nameplate's rule)
			cam.CFrame = CFrame.new(0, 6, 150)
			NC.update()
			check("nametag: past the name distance, out of sight", not NC.state().Rival.shown)
			cam.CFrame = CFrame.new(0, 6, 60)
			NC.update()
			local plate = folder:FindFirstChild("CrewNametag_Rival") :: any
			check("nametag: farther = bigger, so it reads the same on screen", NC.state().Rival.shown and plate.Size.X > 9, tostring(plate.Size))
			-- a new tag; then leaving the crew: the plate goes, Roblox's name comes back
			other:SetAttribute("CrewTag", "NEO")
			check("nametag: a new tag", plainOf(NC.state().Rival.rich) == "[NEO] Rival_D")
			other:SetAttribute("CrewTag", nil)
			NC.update()
			check("nametag: left the crew: no plate, Roblox's name back", not NC.state().Rival.plate and other.hum.DisplayDistanceType == VIEWER and folder:FindFirstChild("CrewNametag_Rival") == nil)
			-- left while seated: Roblox's name back once up
			other:SetAttribute("CrewTag", "RWX")
			other.hum.SeatPart = {}
			other:SetAttribute("CrewTag", nil)
			check("nametag: left while seated: Roblox's name waits", other.hum.DisplayDistanceType == NONE)
			other.hum.SeatPart = nil
			NC.update()
			check("nametag: ... and comes back once up", other.hum.DisplayDistanceType == VIEWER)
			-- a new character (a respawn) gets the plate again
			other:SetAttribute("CrewTag", "RWX")
			local fresh = npc("Fresh")
			other.CharacterAdded:Fire(fresh.Character)
			check("nametag: a new character gets its plate", NC.state().Rival.plate and fresh.hum.DisplayDistanceType == NONE)
			-- a player leaving takes the plate along
			fakePlayers.PlayerRemoving:Fire(other)
			check("nametag: a player leaving takes the plate along", NC.state().Rival == nil and folder:FindFirstChild("CrewNametag_Rival") == nil)
		end)
		folder:Destroy()
		check("nametag ran without an error", okRun, errRun)
	end
	if #warns > 0 then
		table.insert(lines, "warnings: " .. table.concat(warns, " | "))
	end
	table.insert(lines, 1, string.format("%s: %d checks, %d fails", part, #lines, fails))
	return table.concat(lines, "\n")
end
