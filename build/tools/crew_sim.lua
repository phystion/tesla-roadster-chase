-- MAIN'S COPY (2026-11-07, the crew members session): `[UPDATE TREES\cops-reward-timer\tools\crew_sim.lua` plus
-- CrewView (a crew opened from the LEADERBOARD: server part "view", and the UI part's VIEW checks). Run it on main's
-- files with at = "main"; root = another base URL for main's src (a staged copy: "<ROOT>backups/<dir>/stage/").
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/crew_sim.lua", true))()({ part = "view", at = "main" })
-- Crews + reward codes check (cops reward timer + community + crew local copy, 2026-11-06). Loads this folder's REAL
-- modules from disk (CrewConfig, CrewStore in memory, CrewService, CodeConfig, RewardCodes, CodeService; and for "ui"
-- the real UIKit, ShopIcons, TextField, Slider, CrewPanel, SettingsPanel) on fake players, a fake DataService, a fake
-- Net and a fake clock, in edit mode. Nothing in the place is changed: the UI is built in a disabled ScreenGui in
-- CoreGui and removed. No play test.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/cops-reward-timer/tools/crew_sim.lua", true))()({ part = "server" })
-- part = "server" (crews: rules, create / join / leave / owner / best chase / stale / the LEADERBOARD) | "view" | "picture"
-- (the crew picture, 11-07: ids, CrewImage, the caches) | "colour" (the crew colour, 11-07) | "setup" (CREATE's colour + picture, 11-07) | "plate" (the car's
-- floating name: crew colour, Aurora) | "codes" | "ui" | "nametag"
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
		return (if opts.at == "stage" then HERE .. "port/stage/" else (opts.root or ROOT)) .. rel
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
	-- Shared/Roles (2026-11-09, testers), where the root has it; opts.testers = UserIds patched into its (empty) list
	local Roles: any = nil
	do
		local okR, rsrc = pcall(fetch, SRC("src/ReplicatedStorage/Shared/Roles.lua"))
		if okR then
			if opts.testers then
				local ids = {}
				for _, id in opts.testers do
					table.insert(ids, string.format("%d", id))
				end
				local n
				rsrc, n = string.gsub(rsrc, "Roles%.Testers = {} :: { number }", "Roles.Testers = { " .. table.concat(ids, ", ") .. " } :: { number }", 1)
				assert(n == 1, "sim: Roles.Testers not found")
			end
			local rfn = assert(loadstring(rsrc, "=Roles.lua"))
			setfenv(rfn, envFor(token("Roles"), {}))
			Roles = rfn()
		end
	end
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
		-- (2026-11-12: CrewService's kick / make leader look the member up in this server)
		function Players:GetPlayerByUserId(id: number): any
			for _, p in players do
				if p.UserId == id then
					return p
				end
			end
			return nil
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
		-- (2026-11-12, the leader's options: CrewService tells a kicked member / a new leader through Lib/Notices; W.told = "Name key")
		W.told = {}
		add(lib, token("Notices", {
			tell = function(p: any, key: string)
				table.insert(W.told, tostring(p and p.Name) .. " " .. tostring(key))
			end,
		}))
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
	elseif part == "view" then
		-- CrewView: one crew's public members by id, cached for every player, reads throttled per player
		local W = server()
		W.CrewService.debug.filter = function()
			return true
		end
		local V = CrewConfig.View
		check("config: View.Life / ReadGap", type(V) == "table" and V.Life > 0 and V.ReadGap > 0, V and (V.Life .. " / " .. V.ReadGap))
		local reads = 0
		local realGet = W.CrewStore.get
		local yieldGet = false
		W.CrewStore.get = function(key: string): (boolean, any)
			if string.sub(key, 1, 2) == "c_" then
				reads += 1
			end
			if yieldGet then
				coroutine.yield()
			end
			return realGet(key)
		end
		-- (a call on its own coroutine, so the server's task.wait can park it; resumed by hand)
		local function start(p: any, id: any): any
			local box: any = {}
			local co = coroutine.create(function()
				box.res = W.net.CrewView(p, id)
			end)
			mineCo[co] = true
			box.co = co
			local ok, err = coroutine.resume(co)
			if not ok then
				table.insert(warns, "view call: " .. tostring(err))
			end
			return box
		end
		local function resume(box: any)
			if coroutine.status(box.co) == "suspended" then
				local ok, err = coroutine.resume(box.co)
				if not ok then
					table.insert(warns, "view call: " .. tostring(err))
				end
			end
		end
		local A, B, C, D, E = fakePlayer(601, "VA"), fakePlayer(602, "VB"), fakePlayer(603, "VC"), fakePlayer(604, "VD"), fakePlayer(605, "VE")
		W.join(A, 1000)
		W.join(B, 2500)
		W.join(C, 300)
		W.join(D, 0)
		W.join(E, 0)
		local ca = W.call("CrewCreate", A, "Night Owls", "NOW").crew
		W.call("CrewJoin", B, ca.code)
		local cc = W.call("CrewCreate", C, "Desert Kings", "DK").crew
		clock += 1000
		reads = 0
		local r = W.call("CrewView", D, ca.id)
		check("view: a crew of the board", r and r.ok and r.crew and r.crew.name == "Night Owls" and r.crew.tag == "NOW", r and r.why)
		check("view: members best first, owner marked", r.crew.count == 2 and r.crew.members[1].id == 602 and r.crew.members[1].best == 2500
			and r.crew.members[2].owner == true and r.crew.members[1].owner == false, r.crew.count)
		check("view: total, max", r.crew.total == 3500 and r.crew.max == CrewConfig.MaxMembers, r.crew.total)
		local keys = {}
		for k in r.crew do
			table.insert(keys, k)
		end
		table.sort(keys)
		check("view: public fields only (no invite code, no owner id)", r.crew.code == nil and r.crew.owner == nil, table.concat(keys, ","))
		local mk = {}
		for k in r.crew.members[1] do
			table.insert(mk, k)
		end
		table.sort(mk)
		check("view: a member = id, name, display, best, owner", table.concat(mk, ",") == "best,display,id,name,owner", table.concat(mk, ","))
		check("view: read once", reads == 1, reads)
		check("view: cached for the next player", W.call("CrewView", E, ca.id).crew == r.crew and reads == 1, reads)
		check("view: cached for the same player", W.call("CrewView", D, ca.id).ok and reads == 1, reads)
		-- made-up / bad ids: never read
		check("view: unknown id = gone, no read", W.call("CrewView", D, "0123456789abcdef").why == "gone" and reads == 1, reads)
		check("view: bad ids = gone", W.call("CrewView", D, "a b").why == "gone" and W.call("CrewView", D, "").why == "gone"
			and W.call("CrewView", D, string.rep("a", 65)).why == "gone" and W.call("CrewView", D, 5).why == "gone" and reads == 1)
		-- a change made on this server shows at once (no read)
		W.call("CrewJoin", E, ca.code)
		r = W.call("CrewView", D, ca.id)
		check("view: a join here shows at once", r.ok and r.crew.count == 3 and reads == 1, r.crew.count)
		-- past Life: read again; this player's next read waits ReadGap
		clock += V.Life + 1
		r = W.call("CrewView", D, ca.id)
		check("view: past Life read again", r.ok and reads == 2, reads)
		local box = start(D, cc.id) -- (cc cached at its create: expired too)
		check("view: the next read waits ReadGap", box.res == nil and coroutine.status(box.co) == "suspended" and reads == 2, reads)
		local busy = W.call("CrewView", D, cc.id)
		check("view: one at a time per player", busy and busy.why == "busy", busy and busy.why)
		check("view: another player isn't held", W.call("CrewView", E, ca.id).ok and reads == 2)
		clock += V.ReadGap
		resume(box)
		check("view: ... then reads", box.res and box.res.ok and box.res.crew.name == "Desert Kings" and reads == 3, reads)
		-- two players asking while a read is under way: one read
		clock += V.Life + 1
		yieldGet = true
		local b1 = start(A, cc.id)
		local b2 = start(B, cc.id)
		check("view: a read under way, the other waits", b1.res == nil and b2.res == nil and reads == 4, reads)
		yieldGet = false
		resume(b1)
		clock += 0.2
		resume(b2)
		check("view: both answered by one read", b1.res and b1.res.ok and b2.res and b2.res.ok and reads == 4, reads)
		-- the store failing: the last copy answers
		clock += V.Life + 1
		W.CrewStore.get = function(key: string): (boolean, any)
			reads += 1
			return false, nil
		end
		r = W.call("CrewView", A, ca.id)
		check("view: store down, the old copy", r and r.ok and r.crew.name == "Night Owls", r and r.why)
		-- a crew gone behind this server's back: gone, then cached as gone
		W.CrewStore.get = function(key: string): (boolean, any)
			reads += 1
			return realGet(key)
		end
		W.CrewStore.remove("c_" .. cc.id)
		clock += V.Life + 1
		local n0 = reads
		r = W.call("CrewView", B, cc.id)
		check("view: a gone crew", r and r.why == "gone" and reads == n0 + 1, r and r.why)
		check("view: gone is cached", W.call("CrewView", E, cc.id).why == "gone" and reads == n0 + 1)
		-- the last one out here: gone at once
		local cx = W.call("CrewCreate", D, "Lone Wolf", "LW").crew
		check("view: a new crew", W.call("CrewView", E, cx.id).ok)
		W.call("CrewLeave", D)
		check("view: the last one out = gone", W.call("CrewView", E, cx.id).why == "gone")
		-- no busy flag left behind
		check("view: no player left busy", W.call("CrewView", D, ca.id).why ~= "busy")
	elseif part == "picture" then
		-- the crew's picture (11-07): CrewConfig's id rules, the server's CrewImage (owner only, Image / Decal only, the
		-- lookup and its cache, the record, the caches the board / CrewView / CrewInfo answer from, removal)
		local W = server()
		W.CrewService.debug.filter = function()
			return true
		end
		local PC = CrewConfig.Picture
		check("config: Picture { Types 1 / 13, MaxId, Thumb, InfoLife, LoadWait }", type(PC) == "table" and PC.Types[1] == "Image" and PC.Types[13] == "Decal"
			and PC.Types[10] == nil and PC.MaxId == 2 ^ 53 - 1 and PC.Thumb == 150 and PC.InfoLife > 0 and PC.LoadWait > 0)
		-- ids out of what is typed or pasted
		local ID = CrewConfig.pictureId
		local cases = {
			{ "6529144540", 6529144540 }, { "  6529144540 ", 6529144540 }, { "rbxassetid://6529144534", 6529144534 },
			{ "https://create.roblox.com/store/asset/6529144540/da-baby-car-2", 6529144540 },
			{ "https://www.roblox.com/library/6529144540/Da-Baby-Car", 6529144540 },
			{ "http://www.roblox.com/asset/?id=95862427", 95862427 }, { "https://www.roblox.com/asset/?id=95862427", 95862427 },
			{ "rbxthumb://type=Asset&id=6529144540&w=150&h=150", 6529144540 },
			{ "https://www.roblox.com/catalog/123456/Thing-2", 123456 },
			{ "https://create.roblox.com/dashboard/creations/store/140418666909755/configure", 140418666909755 },
			{ "https://create.roblox.com/store/asset/140418666909755", 140418666909755 },
			{ "https://assetdelivery.roblox.com/v1/asset?assetId=777&x=1", 777 },
			{ "", nil }, { "abc", nil }, { "0", nil }, { "-5", 5 }, { "99999999999999999", nil }, { string.rep("1", 40), nil },
			{ 6529144540, 6529144540 }, { 1.5, nil }, { 0, nil }, { -3, nil }, { 2 ^ 60, nil }, { 0 / 0, nil }, { true, nil },
		}
		local bad = {}
		for _, c in cases do
			local got = ID(c[1])
			if got ~= c[2] then
				table.insert(bad, tostring(c[1]) .. " -> " .. tostring(got))
			end
		end
		check("pictureId: numbers, rbxassetid, store / library / asset / rbxthumb links; junk = nil", #bad == 0, table.concat(bad, " | "))
		check("pictureTyping: a pasted link becomes its number", CrewConfig.pictureTyping("https://create.roblox.com/store/asset/6529144540/da-baby-car-2") == "6529144540"
			and CrewConfig.pictureTyping("12a") == "12" and CrewConfig.pictureTyping("abc") == "" and CrewConfig.pictureTyping("140418666909755") == "140418666909755")
		check("pictureUri: an Image by its texture (its thumbnail second), a Decal by its thumbnail", CrewConfig.pictureUri(6529144534, 1) == "rbxassetid://6529144534"
			and CrewConfig.pictureUri(6529144534, 1, true) == "rbxthumb://type=Asset&id=6529144534&w=150&h=150"
			and CrewConfig.pictureUri(6529144540, 13) == "rbxthumb://type=Asset&id=6529144540&w=150&h=150"
			and CrewConfig.pictureUri(140418666909755, 13) == "rbxthumb://type=Asset&id=140418666909755&w=150&h=150",
			CrewConfig.pictureUri(140418666909755, 13))
		check("pictureUri: nothing for another type, no id, a bad id", CrewConfig.pictureUri(5, 10) == nil and CrewConfig.pictureUri(nil, 1) == nil
			and CrewConfig.pictureUri("x", 13) == nil and CrewConfig.pictureUri(1.5, 1) == nil)
		-- the server: a fake GetProductInfo
		local TYPES = { [111] = 1, [222] = 13, [333] = 10, [140418666909755] = 1, [6529144540] = 13 }
		local lookups = 0
		W.CrewService.debug.productInfo = function(id: number): any
			lookups += 1
			if id == 404404 then
				error("MarketplaceService:getProductInfo() failed because HTTP 404")
			elseif id == 500500 then
				error("MarketplaceService:getProductInfo() failed because HTTP 500")
			elseif id == 600600 then
				return { Name = "odd" } -- (no AssetTypeId)
			end
			local t = TYPES[id]
			if not t then
				error("MarketplaceService:getProductInfo() failed because HTTP 404")
			end
			return { AssetTypeId = t, Name = "asset" .. id }
		end
		local O, M, X, S = fakePlayer(801, "PicOwner"), fakePlayer(802, "PicMember"), fakePlayer(803, "PicNoCrew"), fakePlayer(804, "PicSpectator")
		W.join(O, 500)
		W.join(M, 9000)
		W.join(X, 0)
		W.join(S, 0)
		local c0 = W.call("CrewCreate", O, "Shutter Bugs", "SB").crew
		W.call("CrewJoin", M, c0.code)
		local other = fakePlayer(805, "PicOther")
		W.join(other, 100)
		W.call("CrewCreate", other, "Plain Crew", "PC")
		check("a new crew has no picture", c0.pic == nil and c0.picType == nil)
		-- the board and a CrewView read before any picture (so the caches hold the old answer)
		clock += CrewConfig.Top.Refresh + 1
		local top0 = W.call("CrewTop", S)
		local v0 = W.call("CrewView", S, c0.id)
		check("board + view before: no picture", top0.ok and #top0.rows == 2 and v0.ok and v0.crew.pic == nil)
		local function rec(): any
			return W.data().crews["c_" .. c0.id]
		end
		local function stored(): any
			local s = rec()
			return if s then HS:JSONDecode(s) else nil
		end
		-- refusals
		local r = W.call("CrewImage", X, 111)
		check("not in a crew: nocrew", r.ok == false and r.why == "nocrew" and lookups == 0, r.why)
		local ND = load(SRC("src/ReplicatedStorage/Shared/NetDefs.lua"), envFor(token("NetDefs"), {}))
		local nd = ND.Functions.CrewImage
		check("the remote: a Net function, rate limited, one number", W.net.CrewImage ~= nil and nd ~= nil and nd.rate > 0 and nd.rate <= ND.Functions.CrewView.rate
			and #nd.args == 1 and nd.args[1] == "number", nd and nd.rate)
		r = W.call("CrewImage", M, 111)
		check("a member who isn't the owner (this server's copy old): owner, by the write", r.ok == false and r.why == "owner" and stored().pic == nil, r.why)
		W.call("CrewInfo", M) -- (a fresh copy)
		local n0 = lookups
		r = W.call("CrewImage", M, 111)
		check("a member who isn't the owner (a fresh copy): owner, no lookup", r.ok == false and r.why == "owner" and lookups == n0, r.why)
		check("... the record unchanged", stored().pic == nil)
		r = W.call("CrewImage", M, 0)
		check("a member can't remove it either", r.ok == false and r.why == "owner", r.why)
		local badIds = { -1, 1.5, 2 ^ 60, 0 / 0, math.huge, "111", true }
		local allPicid = true
		for _, b in badIds do
			local rr = W.call("CrewImage", O, b)
			allPicid = allPicid and rr.ok == false and rr.why == "picid"
		end
		check("bad ids (negative, fraction, too big, NaN, inf, a string, a bool): picid, no lookup", allPicid and lookups == n0)
		r = W.call("CrewImage", O, 333)
		check("a model: pictype", r.ok == false and r.why == "pictype", r.why)
		r = W.call("CrewImage", O, 404404)
		check("an id Roblox doesn't have (404): picnone", r.ok == false and r.why == "picnone", r.why)
		r = W.call("CrewImage", O, 500500)
		check("a failed lookup: try", r.ok == false and r.why == "try", r.why)
		r = W.call("CrewImage", O, 600600)
		check("an answer without a type: try", r.ok == false and r.why == "try", r.why)
		check("... none of them written", stored().pic == nil and stored().picType == nil)
		-- an Image
		n0 = lookups
		r = W.call("CrewImage", O, 111)
		check("an Image: set (its type cached from the refused try above: no second lookup)", r.ok and r.crew.pic == 111 and r.crew.picType == 1 and lookups == n0, r.why)
		check("... on the record (pic, picType), the rest kept", stored().pic == 111 and stored().picType == 1 and stored().name == "Shutter Bugs"
			and stored().tag == "SB" and stored().code == c0.code and stored().owner == 801)
		-- the caches at once: the board's rows, CrewView, a member's CrewInfo
		local top1 = W.call("CrewTop", S)
		local row1
		for _, rr in top1.rows do
			if rr.id == c0.id then
				row1 = rr
			end
		end
		check("the board's row has it at once (no board read)", row1 and row1.pic == 111 and row1.picType == 1, row1 and row1.pic)
		local reads = 0
		local realGet = W.CrewStore.get
		W.CrewStore.get = function(key: string): (boolean, any)
			reads += 1
			return realGet(key)
		end
		local v1 = W.call("CrewView", S, c0.id)
		check("CrewView has it at once (no store read)", v1.ok and v1.crew.pic == 111 and v1.crew.picType == 1 and reads == 0, reads)
		local i1 = W.call("CrewInfo", M)
		check("a member's CrewInfo has it", i1.ok and i1.crew and i1.crew.pic == 111, i1.crew and i1.crew.pic)
		local plainRow
		for _, rr in top1.rows do
			if rr.id ~= c0.id then
				plainRow = rr
			end
		end
		check("another crew's row: no picture", plainRow and plainRow.pic == nil)
		-- the same id again: no lookup (cached), nothing written
		local writes = 0
		local realUpdate = W.CrewStore.update
		W.CrewStore.update = function(key: string, fn: any): (boolean, any)
			local okU, v = realUpdate(key, fn)
			if v ~= nil then
				writes += 1
			end
			return okU, v
		end
		n0 = lookups
		r = W.call("CrewImage", O, 111)
		check("the same id again: ok, no lookup, no write", r.ok and r.crew.pic == 111 and lookups == n0 and writes == 0, lookups - n0 .. " / " .. writes)
		-- a Decal (by a pasted link)
		local fromUrl = CrewConfig.pictureId("https://create.roblox.com/store/asset/6529144540/da-baby-car-2")
		r = W.call("CrewImage", O, fromUrl)
		check("a Decal (from a pasted link): set", r.ok and r.crew.pic == 6529144540 and r.crew.picType == 13 and writes == 1, r.why)
		check("... the board and CrewView follow", W.call("CrewTop", S).rows[1].pic ~= nil and W.call("CrewView", S, c0.id).crew.picType == 13)
		-- a big id survives the store's JSON exactly
		r = W.call("CrewImage", O, 140418666909755)
		check("a 15-digit id stored exactly", r.ok and stored().pic == 140418666909755 and stored().picType == 1, stored().pic)
		-- the lookup cache expires
		n0 = lookups
		clock += PC.InfoLife + 1
		W.call("CrewImage", O, 111)
		check("past InfoLife: looked up again", lookups == n0 + 1)
		-- a record with a junk picture (hand-edited / an old server) shows none
		W.CrewStore.update("c_" .. c0.id, function(old)
			old.pic, old.picType = "nope", 7
			return old
		end)
		clock += 30
		local i2 = W.call("CrewInfo", O)
		check("a junk picture on the record shows as none", i2.ok and i2.crew and i2.crew.pic == nil and i2.crew.picType == nil)
		W.call("CrewImage", O, 111)
		-- removal
		r = W.call("CrewImage", O, 0)
		check("0 removes it", r.ok and r.crew.pic == nil and r.crew.picType == nil and stored().pic == nil and stored().picType == nil, r.why)
		local row2
		for _, rr in W.call("CrewTop", S).rows do
			if rr.id == c0.id then
				row2 = rr
			end
		end
		check("... the board and CrewView at once", row2 and row2.pic == nil and W.call("CrewView", S, c0.id).crew.pic == nil)
		r = W.call("CrewImage", O, 0)
		check("removing nothing: ok", r.ok and r.crew.pic == nil)
		-- a record whose owner changed on another server: refused by the write, and this server's copy corrected
		W.call("CrewImage", O, 111)
		W.CrewStore.update("c_" .. c0.id, function(old)
			old.owner = 802
			return old
		end)
		r = W.call("CrewImage", O, 222)
		check("owner changed elsewhere: owner (the write checks)", r.ok == false and r.why == "owner" and stored().pic == 111, r.why)
		r = W.call("CrewImage", M, 222)
		check("... the new owner may (the server's copy caught up)", r.ok and r.crew.pic == 222 and r.crew.picType == 13, r.why)
		-- the owner leaves: the picture stays with the crew, the next owner sets it
		W.call("CrewLeave", M)
		check("the owner leaves: the picture stays", stored().pic == 222 and stored().owner == 801)
		r = W.call("CrewImage", O, 111)
		check("... the next owner sets it", r.ok and r.crew.pic == 111, r.why)
		-- the crew gone behind this server's back: nocrew
		W.CrewStore.remove("c_" .. c0.id)
		r = W.call("CrewImage", O, 222)
		check("the crew gone: nocrew, the profile cleared", r.ok == false and r.why == "nocrew" and W.profiles[O].crew == nil, r.why)
		check("no player left busy", W.call("CrewImage", O, 111).why ~= "busy")
		W.CrewStore.get, W.CrewStore.update = realGet, realUpdate
	elseif part == "colour" then
		-- the crew's colour (11-07): CrewConfig's palette, the server's CrewColor (owner only, palette ids only), the
		-- record, the caches, the members' CrewColor attribute (here at once, other servers by the recheck)
		local W = server()
		W.CrewService.debug.filter = function()
			return true
		end
		local CL = CrewConfig.Colors
		local ids, hexOk, seen = {}, true, {}
		for _, c in CL do
			table.insert(ids, c.id)
			hexOk = hexOk and type(c.hex) == "string" and string.match(c.hex, "^#%x%x%x%x%x%x$") ~= nil and not seen[c.id]
			seen[c.id] = true
		end
		check("palette: 10-12 colours, unique ids, #rrggbb", #CL >= 10 and #CL <= 12 and hexOk, table.concat(ids, ","))
		check("palette: Default = cyan = the old tag blue", CrewConfig.Color.Default == "cyan" and CrewConfig.colorHex(nil) == CrewConfig.TagBlue
			and CrewConfig.colorHex("nope") == CrewConfig.TagBlue and CrewConfig.Color.Recheck > 0)
		-- each colour reads against the night sky, the roads and the panel (luminance well clear of them) and apart from
		-- the others
		local function lum(c: Color3): number
			local function ch(v: number): number
				return if v <= 0.03928 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
			end
			return 0.2126 * ch(c.R) + 0.7152 * ch(c.G) + 0.0722 * ch(c.B)
		end
		local dark = lum(Color3.fromRGB(28, 32, 38)) -- (the panel; the names' edge is darker still)
		local worst, worstId = math.huge, ""
		for _, c in CL do
			local l = lum(Color3.fromHex(c.hex))
			local ratio = (l + 0.05) / (dark + 0.05)
			if ratio < worst then
				worst, worstId = ratio, c.id
			end
		end
		check("palette: every colour 4.5:1 or more against the panel", worst >= 4.5, string.format("lowest %s %.1f:1", worstId, worst))
		local minD, pair = math.huge, ""
		for i = 1, #CL do
			for j = i + 1, #CL do
				local a, b = Color3.fromHex(CL[i].hex), Color3.fromHex(CL[j].hex)
				local dd = math.sqrt((a.R - b.R) ^ 2 + (a.G - b.G) ^ 2 + (a.B - b.B) ^ 2) * 255
				if dd < minD then
					minD, pair = dd, CL[i].id .. "/" .. CL[j].id
				end
			end
		end
		check("palette: no two alike (RGB distance 60+)", minD >= 60, string.format("closest %s %.0f", pair, minD))
		check("validColor / colorId", CrewConfig.validColor("red") == "red" and CrewConfig.validColor("Red") == nil and CrewConfig.validColor("#FF0000") == nil
			and CrewConfig.validColor(5) == nil and CrewConfig.colorId(nil) == "cyan" and CrewConfig.colorId("gold") == "gold")
		local red = CrewConfig.colorHex("red")
		local rr = CrewConfig.tagRich("ABC", nil, "red")
		check("tagRich: brackets and letters in the colour", (string.gsub(rr, "<[^>]->", "")) == "[ABC]" and select(2, string.gsub(rr, '<font color="' .. red .. '">', "")) == 3, rr)
		local rd = CrewConfig.tagRich("ABC")
		check("tagRich: the Default = the blue brackets (old checks hold), letters blue too", string.find(rd, '<font color="' .. CrewConfig.TagBlue .. '">[</font>', 1, true) ~= nil
			and string.find(rd, '<font color="' .. CrewConfig.TagBlue .. '">ABC</font>', 1, true) ~= nil, rd)
		local rp = CrewConfig.tagRich("---", "#545A63")
		check("tagRich: the empty [---] keeps its dim letters", string.find(rp, '<font color="#545A63">---</font>', 1, true) ~= nil, rp)
		check("tagPlain", CrewConfig.tagPlain("RWX") == "[RWX]" and CrewConfig.tagPlain(nil) == "" and CrewConfig.tagPlain("") == "")
		-- the remote
		local ND = load(SRC("src/ReplicatedStorage/Shared/NetDefs.lua"), envFor(token("NetDefs"), {}))
		local nd = ND.Functions.CrewColor
		check("the remote: a Net function, rate limited, one string", W.net.CrewColor ~= nil and nd ~= nil and nd.rate > 0 and #nd.args == 1 and nd.args[1] == "string")
		local O, M, X, S = fakePlayer(901, "ColOwner"), fakePlayer(902, "ColMember"), fakePlayer(903, "ColNoCrew"), fakePlayer(904, "ColSpectator")
		W.join(O, 500)
		W.join(M, 9000)
		W.join(X, 0)
		W.join(S, 0)
		local c0 = W.call("CrewCreate", O, "Paint Shop", "PS").crew
		W.call("CrewJoin", M, c0.code)
		local other = fakePlayer(905, "ColOther")
		W.join(other, 100)
		W.call("CrewCreate", other, "Plain Crew", "PC")
		check("a new crew: the Default, no field written", c0.color == "cyan" and HS:JSONDecode(W.data().crews["c_" .. c0.id]).color == nil)
		check("members' CrewColor attribute = the Default", O:GetAttribute("CrewColor") == "cyan" and M:GetAttribute("CrewColor") == "cyan" and X:GetAttribute("CrewColor") == nil)
		clock += CrewConfig.Top.Refresh + 1
		W.call("CrewTop", S)
		W.call("CrewView", S, c0.id)
		local function stored(): any
			local s = W.data().crews["c_" .. c0.id]
			return if s then HS:JSONDecode(s) else nil
		end
		check("not in a crew: nocrew", W.call("CrewColor", X, "red").why == "nocrew")
		local r = W.call("CrewColor", M, "red")
		check("a member who isn't the owner: owner (the write checks)", r.ok == false and r.why == "owner" and stored().color == nil, r.why)
		W.call("CrewInfo", M)
		check("... with a fresh copy, refused before the write", W.call("CrewColor", M, "red").why == "owner")
		local allBad = true
		for _, b in { "Red", "#FF0000", "", "rainbow", 5, true, string.rep("r", 300) } do
			local rr2 = W.call("CrewColor", O, b)
			allBad = allBad and rr2.ok == false and rr2.why == "color"
		end
		check("not a palette id (case, hex, empty, unknown, a number, a bool, long): color", allBad and stored().color == nil)
		r = W.call("CrewColor", O, "red")
		check("the owner sets red", r.ok and r.crew.color == "red" and stored().color == "red" and stored().name == "Paint Shop" and stored().code == c0.code, r.why)
		check("... every member here gets CrewColor at once", O:GetAttribute("CrewColor") == "red" and M:GetAttribute("CrewColor") == "red"
			and other:GetAttribute("CrewColor") == "cyan", tostring(M:GetAttribute("CrewColor")))
		local reads = 0
		local realGet = W.CrewStore.get
		W.CrewStore.get = function(key: string): (boolean, any)
			reads += 1
			return realGet(key)
		end
		local row
		for _, x in W.call("CrewTop", S).rows do
			if x.id == c0.id then
				row = x
			end
		end
		check("the board's row has it at once", row and row.color == "red", row and row.color)
		local v = W.call("CrewView", S, c0.id)
		check("CrewView has it at once (no read)", v.ok and v.crew.color == "red" and reads == 0, reads)
		check("a member's CrewInfo has it", W.call("CrewInfo", M).crew.color == "red")
		local writes = 0
		local realUpdate = W.CrewStore.update
		W.CrewStore.update = function(key: string, fn: any): (boolean, any)
			local okU, val = realUpdate(key, fn)
			if val ~= nil then
				writes += 1
			end
			return okU, val
		end
		r = W.call("CrewColor", O, "red")
		check("the same colour again: ok, no write", r.ok and writes == 0)
		r = W.call("CrewColor", O, "cyan")
		check("back to the Default: the field cleared", r.ok and r.crew.color == "cyan" and stored().color == nil and M:GetAttribute("CrewColor") == "cyan")
		-- another server changes it: the recheck brings it here
		W.call("CrewColor", O, "gold")
		W.tick(CrewConfig.SyncDelay + 1) -- (the joins' Best Chase syncs done first: a sync re-reads the crew too)
		realUpdate("c_" .. c0.id, function(old)
			old.color = "green"
			return old
		end)
		reads = 0
		W.tick(1)
		check("before Recheck: nothing read", reads == 0 and M:GetAttribute("CrewColor") == "gold")
		W.tick(CrewConfig.Color.Recheck)
		check("past Recheck: one read for the crew, its members here get the new colour", M:GetAttribute("CrewColor") == "green"
			and O:GetAttribute("CrewColor") == "green" and reads == 2, reads) -- (two crews here: Paint Shop and Plain Crew)
		local row2
		for _, x in W.call("CrewTop", S).rows do
			if x.id == c0.id then
				row2 = x
			end
		end
		check("... and the board's row", row2 and row2.color == "green")
		-- a junk colour on the record shows the Default
		realUpdate("c_" .. c0.id, function(old)
			old.color = "chartreuse"
			return old
		end)
		W.tick(CrewConfig.Color.Recheck)
		check("a junk colour on the record = the Default", M:GetAttribute("CrewColor") == "cyan")
		-- leaving: the attribute goes; the owner leaving passes the colour pick on
		W.call("CrewColor", O, "pink")
		W.call("CrewLeave", O)
		check("the owner leaves: no CrewColor on them, the crew keeps pink", O:GetAttribute("CrewColor") == nil and stored().color == "pink" and stored().owner == 902)
		r = W.call("CrewColor", M, "lime")
		check("... the new owner picks", r.ok and r.crew.color == "lime" and M:GetAttribute("CrewColor") == "lime", r.why)
		-- the crew gone behind this server's back: nocrew
		W.CrewStore.remove("c_" .. c0.id)
		r = W.call("CrewColor", M, "red")
		check("the crew gone: nocrew", r.ok == false and r.why == "nocrew" and M:GetAttribute("CrewColor") == nil, r.why)
		check("no player left busy", W.call("CrewColor", M, "red").why ~= "busy")
		W.CrewStore.get, W.CrewStore.update = realGet, realUpdate
	elseif part == "plate" then
		-- The car's floating name (CarVisualController's PLATE_VIP .. makePlate, cut from its real source) built on a
		-- fake owner and car: plain, a crew tag in its colour, Aurora (no "[Aurora]" any more, the gradient on the name
		-- only), crew + Aurora, VIP, the widest names; the words measured with TextService at the sizes it set.
		local src = fetch(SRC("src/StarterPlayer/StarterPlayerScripts/Controllers/CarVisualController.lua"))
		local a = string.find(src, "local PLATE_VIP", 1, true)
		local endMark = "\tpart.Parent = plateFolder\n\trec.plate = part\nend\n"
		local b = string.find(src, endMark, 1, true)
		check("plate: the code found in CarVisualController, no \"[Aurora] \" text left in it", a ~= nil and b ~= nil and string.find(src, '"[Aurora] "', 1, true) == nil
			and string.find(src, "AURORA_TAG", 1, true) == nil)
		local chunk = "local TextService = game:GetService(\"TextService\")\nlocal CrewConfig, Roles = ...\nlocal plateFolder = nil\n"
			.. string.sub(src, a, b + #endMark - 1) .. "\nreturn { makePlate = makePlate, auroraSeq = auroraSeq }\n"
		local fn, err = loadstring(chunk, "=CarVisualController(plate)")
		assert(fn, err)
		local CV = fn(CrewConfig, Roles)
		local TS = game:GetService("TextService")
		local function fakeObj(attrs: any): any
			local o: any = { attrs = attrs or {}, attrSig = {} }
			function o:GetAttribute(k: string): any
				return self.attrs[k]
			end
			function o:SetAttribute(k: string, v: any)
				if self.attrs[k] ~= v then
					self.attrs[k] = v
					local s = self.attrSig[k]
					if s then
						s:Fire()
					end
				end
			end
			function o:GetAttributeChangedSignal(k: string): any
				self.attrSig[k] = self.attrSig[k] or signal()
				return self.attrSig[k]
			end
			return o
		end
		local function build(display: string, attrs: any, paint: string?): any
			local owner = fakeObj(attrs)
			owner.DisplayName = display
			local car = fakeObj({ Paint = paint })
			local rec: any = { car = car, conns = {} }
			CV.makePlate(rec, owner)
			local gui = rec.plate:FindFirstChildOfClass("SurfaceGui")
			local row = gui.Row
			return { owner = owner, car = car, rec = rec, part = rec.plate, row = row, name = row.PlayerName, tag = row.CrewTag, badge = row.VipBadge }
		end
		local function width(l: TextLabel, s: string?): number
			return TS:GetTextSize(s or l.Text, l.TextSize, l.Font, Vector2.new(4000, 200)).X
		end
		-- the row's whole width as the UIListLayout lays it (shown items + its padding)
		local function rowW(p: any): number
			local lay = p.row:FindFirstChildOfClass("UIListLayout")
			local w, n = 0, 0
			for _, c in { p.badge, p.tag, p.name } do
				if c.Visible then
					w += c.Size.X.Offset
					n += 1
				end
			end
			return w + math.max(0, n - 1) * lay.Padding.Offset
		end
		local function fits(p: any): (boolean, string)
			local nameOk = width(p.name) <= p.name.Size.X.Offset - 4
			local tagOk = not p.tag.Visible or width(p.tag) <= p.tag.Size.X.Offset - 4
			local total = rowW(p)
			return nameOk and tagOk and total <= 500, string.format("size %d, tag %s %d/%d, name %d/%d, row %d of 500", p.name.TextSize,
				p.tag.Visible and p.tag.Text or "-", p.tag.Visible and width(p.tag) or 0, p.tag.Size.X.Offset, width(p.name), p.name.Size.X.Offset, total)
		end
		local function gradOnlyOnName(p: any): boolean
			local g = p.name:FindFirstChildOfClass("UIGradient")
			return g ~= nil and p.tag:FindFirstChildWhichIsA("UIGradient", true) == nil and p.badge:FindFirstChildWhichIsA("UIGradient", true) == nil
				and g == p.rec.auroraGrad
		end
		local okRun, errRun = pcall(function()
			-- plain
			local p = build("Cedar_RB", {})
			local f, info = fits(p)
			check("plate plain: the name only, white, no tag, no gradient", p.name.Text == "Cedar_RB" and not p.tag.Visible and not p.badge.Visible
				and p.name.TextColor3 == Color3.fromRGB(230, 233, 237) and not p.rec.auroraGrad.Enabled and p.name.RichText == false)
			check("plate plain: fits, at full size", f and p.name.TextSize == 62, info)
			-- a crew
			p = build("Cedar_RB", { CrewTag = "RWX", CrewColor = "red" })
			f, info = fits(p)
			check("plate crew: [RWX] in red before the name, the name white", p.tag.Visible and p.tag.Text == "[RWX]" and p.tag.TextColor3 == CrewConfig.color3("red")
				and p.name.Text == "Cedar_RB" and p.name.TextColor3 == Color3.fromRGB(230, 233, 237) and p.tag.LayoutOrder < p.name.LayoutOrder)
			check("plate crew: both the same size, the dark edge on both", p.tag.TextSize == p.name.TextSize and p.tag.TextStrokeTransparency == p.name.TextStrokeTransparency
				and p.tag.TextStrokeColor3 == p.name.TextStrokeColor3)
			check("plate crew: fits", f, info)
			p.owner:SetAttribute("CrewColor", "gold")
			check("plate crew: the colour follows CrewColor live", p.tag.TextColor3 == CrewConfig.color3("gold"))
			p.owner:SetAttribute("CrewColor", nil)
			check("plate crew: no colour = the Default blue", p.tag.TextColor3 == Color3.fromHex(CrewConfig.TagBlue))
			p.owner:SetAttribute("CrewTag", "NEO")
			check("plate crew: a new tag", p.tag.Text == "[NEO]")
			p.owner:SetAttribute("CrewTag", nil)
			check("plate crew: left the crew: the tag goes", not p.tag.Visible and p.name.Text == "Cedar_RB")
			-- Aurora
			p = build("Cedar_RB", {}, "Aurora")
			f, info = fits(p)
			check("plate Aurora: no [Aurora], the name flows (the gradient on, white under it)", p.name.Text == "Cedar_RB" and p.rec.auroraGrad.Enabled
				and p.name.TextColor3 == Color3.new(1, 1, 1) and gradOnlyOnName(p) and not p.tag.Visible)
			check("plate Aurora: fits, at full size", f and p.name.TextSize == 62, info)
			check("plate Aurora: the flowing colours still slide", typeof(CV.auroraSeq(0.1)) == "ColorSequence" and CV.auroraSeq(0.1) ~= CV.auroraSeq(0.4))
			p.car:SetAttribute("Paint", "Gold")
			check("plate Aurora: off again with another paint", not p.rec.auroraGrad.Enabled and p.name.TextColor3 == Color3.fromRGB(230, 233, 237))
			-- crew + Aurora
			p = build("Cedar_RB", { CrewTag = "RWX", CrewColor = "pink" }, "Aurora")
			f, info = fits(p)
			check("plate crew + Aurora: the tag pink and still, only the name flows", p.tag.Visible and p.tag.TextColor3 == CrewConfig.color3("pink")
				and p.rec.auroraGrad.Enabled and gradOnlyOnName(p) and p.name.Text == "Cedar_RB")
			check("plate crew + Aurora: fits", f, info)
			-- VIP
			p = build("Cedar_RB", { VIP = true, CrewTag = "RWX", CrewColor = "teal" }, "Aurora")
			f, info = fits(p)
			check("plate VIP + crew + Aurora: badge, tag, name in that order", p.badge.Visible and p.badge.LayoutOrder < p.tag.LayoutOrder and p.tag.LayoutOrder < p.name.LayoutOrder
				and gradOnlyOnName(p))
			check("plate VIP + crew + Aurora: fits", f, info)
			-- the widest: a 20-letter display name of W's (Roblox's longest), VIP and a 3-letter tag
			p = build(string.rep("W", 20), { VIP = true, CrewTag = "WWW", CrewColor = "green" }, "Aurora")
			f, info = fits(p)
			table.insert(lines, "note plate widest (VIP, [WWW], 20 W's; the old plate cut it too): " .. (if f then "fits" else "cut at the 24 floor") .. "  [" .. info .. "]")
			p = build("Friend_With_A_Long_N", { VIP = true, CrewTag = "LNG", CrewColor = "orange" }, "Aurora")
			f, info = fits(p)
			check("plate VIP + tag + a 20-letter name + Aurora: fits", f, info)
			p = build("Friend_With_A_Long_N", { CrewTag = "LNG" })
			f, info = fits(p)
			check("plate a long name + tag: fits", f, info)
			p.part:Destroy()
		end)
		check("plate ran without an error", okRun, errRun)
	elseif part == "setup" then
		-- CREATE asks the colour and the picture once (11-07): CrewCreate(name, tag, color?, pic?) checks both before
		-- anything is written; the default pictures need no lookup
		local W = server()
		W.CrewService.debug.filter = function()
			return true
		end
		local TYPES = { [111] = 1, [222] = 13, [333] = 10 }
		local lookups = 0
		W.CrewService.debug.productInfo = function(id: number): any
			lookups += 1
			if id == 500500 then
				error("MarketplaceService:getProductInfo() failed because HTTP 500")
			end
			local t = TYPES[id]
			if not t then
				error("MarketplaceService:getProductInfo() failed because HTTP 404")
			end
			return { AssetTypeId = t }
		end
		local D = CrewConfig.Picture.Defaults
		check("defaults: 3-8 whole ids, none repeated", type(D) == "table" and #D >= 3 and #D <= 8 and (function()
			local seen = {}
			for _, id in D do
				if CrewConfig.pictureId(id) ~= id or seen[id] then
					return false
				end
				seen[id] = true
			end
			return true
		end)(), #D)
		local function stored(id: string): any
			local s = W.data().crews["c_" .. id]
			return if s then HS:JSONDecode(s) else nil
		end
		local function names(): number
			local n = 0
			for k, v in W.data().crews do
				if string.sub(k, 1, 5) == "name_" and v ~= '""' then
					n += 1
				end
			end
			return n
		end
		local ps = {}
		for i = 1, 10 do
			ps[i] = fakePlayer(950 + i, "Setup" .. i)
			W.join(ps[i], 100 * i)
		end
		-- the old two-argument call (an old client) still makes a crew: the Default, no picture
		local r = W.call("CrewCreate", ps[1], "Old Client", "OC")
		check("name + tag only: made, the Default colour, no picture", r.ok and r.crew.color == "cyan" and r.crew.pic == nil and stored(r.crew.id).color == nil)
		-- a colour and a Decal
		r = W.call("CrewCreate", ps[2], "Red Decal", "RD", "red", 222)
		check("colour + a Decal: stored on the record, in the snapshot", r.ok and r.crew.color == "red" and r.crew.pic == 222 and r.crew.picType == 13
			and stored(r.crew.id).color == "red" and stored(r.crew.id).pic == 222 and stored(r.crew.id).picType == 13, r.why)
		check("... the owner's CrewColor attribute", ps[2]:GetAttribute("CrewColor") == "red")
		-- a default picture: no lookup
		local n0 = lookups
		r = W.call("CrewCreate", ps[3], "Helmets", "HLM", "gold", D[2])
		check("a default picture: an Image, no lookup", r.ok and r.crew.pic == D[2] and r.crew.picType == 1 and lookups == n0 and r.crew.color == "gold", r.why)
		-- the Default colour isn't written; 0 = no picture
		r = W.call("CrewCreate", ps[4], "Plain Cyan", "PCY", "cyan", 0)
		check("the Default colour and 0: nothing extra written", r.ok and stored(r.crew.id).color == nil and stored(r.crew.id).pic == nil)
		-- refusals: nothing written, the name still free
		local before = names()
		local function refused(p: any, why: string, ...): boolean
			local rr = W.call("CrewCreate", p, ...)
			return rr.ok == false and rr.why == why and p:GetAttribute("CrewId") == nil and names() == before
		end
		check("a colour off the palette: color", refused(ps[5], "color", "Bad Colour", "BC", "Red", 0) and refused(ps[5], "color", "Bad Colour", "BC", "#FF0000", 0)
			and refused(ps[5], "color", "Bad Colour", "BC", 5, 0))
		check("a model: pictype", refused(ps[5], "pictype", "Bad Pic", "BP", "red", 333))
		check("no such asset: picnone", refused(ps[5], "picnone", "Bad Pic", "BP", "red", 404404))
		check("a failed lookup: try", refused(ps[5], "try", "Bad Pic", "BP", "red", 500500))
		check("not an id (fraction, negative, too big, NaN, a string): picid", refused(ps[5], "picid", "Bad Pic", "BP", "red", 1.5)
			and refused(ps[5], "picid", "Bad Pic", "BP", "red", -4) and refused(ps[5], "picid", "Bad Pic", "BP", "red", 2 ^ 60)
			and refused(ps[5], "picid", "Bad Pic", "BP", "red", 0 / 0) and refused(ps[5], "picid", "Bad Pic", "BP", "red", "222"))
		r = W.call("CrewCreate", ps[5], "Bad Pic", "BP", "red", 111)
		check("... then an Image: made with the same name", r.ok and r.crew.pic == 111 and r.crew.picType == 1 and r.crew.color == "red", r.why)
		-- a taken name with a fine picture: taken, nothing written
		local nb = names()
		check("a taken name with a picture: taken, nothing written", W.call("CrewCreate", ps[6], "Red Decal", "XX", "red", 222).why == "taken"
			and ps[6]:GetAttribute("CrewId") == nil and names() == nb)
		-- the board / CrewView carry them
		clock += CrewConfig.Top.Refresh + 1
		local top = W.call("CrewTop", ps[7])
		local row
		for _, x in top.rows do
			if x.name == "Red Decal" then
				row = x
			end
		end
		check("the board's row: colour + picture", row and row.color == "red" and row.pic == 222 and row.picType == 13)
		check("no player left busy", W.call("CrewCreate", ps[8], "Last One", "LO", "teal", D[1]).ok)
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
		-- the crew picture's lookup (11-07): 111 an Image, 222 a Decal, 333 a Model
		local PIC_TYPES = { [111] = 1, [222] = 13, [333] = 10 }
		W.CrewService.debug.productInfo = function(id: number): any
			local t = PIC_TYPES[id]
			if not t then
				error("MarketplaceService:getProductInfo() failed because HTTP 404")
			end
			return { AssetTypeId = t }
		end
		-- other crews for the LEADERBOARD (and "Desert Kings" for the taken-name check; it has a Decal picture)
		local others = {}
		for i, def in { { "Desert Kings", "DK", 9000 }, { "Neon Riders", "NEO", 4000 }, { "Midnight Highway", "LNG", 2500 } } do
			local p = fakePlayer(300 + i, "Other" .. i)
			W.join(p, def[3])
			table.insert(others, W.call("CrewCreate", p, def[1], def[2]).crew)
			if i == 1 and opts.at then
				W.call("CrewImage", p, 222)
				W.call("CrewColor", p, "gold")
			end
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
		overrides.Roles = Roles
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
			click = function(btn: any)
				local k = btn and btn:GetAttribute("Sfx")
				if k ~= "none" then
					table.insert(sounds, if type(k) == "string" then k else "click")
				end
			end,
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
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- (as the game's own panel gui)
		gui.Enabled = opts.show == true
		gui.Parent = game:GetService("CoreGui")
		-- opts.stopAt = "<phone|pc>:<start|step1|step2|taken|mine|top|settings>": the run stops there and leaves that panel on
		-- screen (the ScreenGui shown, its device root scaled to fit the view) for a picture of the Studio window
		-- (PrintWindow: capture_screenshot doesn't show CoreGui); part = "clear" removes it afterwards
		local STOP = {}
		local stoppedAt = nil
		local okRun, errRun = pcall(function()
			for _, dev in { { "phone", true, 900, 420, 40 }, { "pc", false, 1500, 860, 0 }, { "ipad", false, 1280, 960, 55 } } do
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
						UIKit.sound("click", b)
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
				local function colourTag(l: any, color: any): boolean
					local b = '<font color="' .. CrewConfig.colorHex(color) .. '">'
					return l ~= nil and l.RichText == true and string.find(l.Text, b .. "[</font>", 1, true) ~= nil and string.find(l.Text, b .. "]</font>", 1, true) ~= nil
						and string.find(l.Text, b .. (string.gsub(string.gsub(l.Text, "<[^>]->", ""), "[%[%]]", "")) .. "</font>", 1, true) ~= nil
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
					and find(pr, "Create_Tag") == nil and find(pr, "Join_Code") == nil and find(pr, "StepTitle").Text == "NAME YOUR CREW" and find(pr, "Count").Text == (if opts.at then "1/4" else "1/2"))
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
				check(tag .. " step 2, the tag", cp.step == 2 and find(pr, "Create_Tag") ~= nil and find(pr, "Create_Name") == nil and find(pr, "StepTitle").Text == "PICK A TAG" and find(pr, "Count").Text == "2/4")
				check(tag .. " NEXT dim until the tag passes", find(pr, "Create_Next"):GetAttribute("Disabled") == true and find(pr, "Create_Go") == nil)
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
				check(tag .. " NEXT lit", find(pr, "Create_Next"):GetAttribute("Disabled") == false)
				stopHere("step2")
				layout(cp, "CREATE 2/4")
				-- BACK keeps what was typed; a name the server refuses sends you back to step 1
				press(pr, "Create_Back")
				check(tag .. " BACK: step 1, the name kept", cp.step == 1 and find(pr, "Create_Name"):FindFirstChild("Box").Text == "Road Wolves")
				find(pr, "Create_Name"):FindFirstChild("Box").Text = "Desert Kings"
				press(pr, "Create_Next")
				check(tag .. " NEXT: the tag kept", cp.step == 2 and find(pr, "Create_Tag"):FindFirstChild("Box").Text == "RWX")
				press(pr, "Create_Next")
				press(pr, "Create_Next")
				check(tag .. " NEXT, NEXT: the picture step (4/4)", cp.step == 4 and find(pr, "Create_Go") ~= nil)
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
				press(pr, "Create_Next")
				-- 3/4 the colour (11-07: asked once, here)
				local swatches, ringed = {}, {}
				for _, c in CrewConfig.Colors do
					local b = find(pr, "Colour_" .. c.id)
					table.insert(swatches, b)
					if b and b:FindFirstChild("Ring") and b.Ring.Visible then
						table.insert(ringed, c.id)
					end
				end
				check(tag .. " 3/4 the colour: a round swatch per colour, the Default ringed, NEXT lit", cp.step == 3 and find(pr, "StepTitle").Text == "PICK A COLOR"
					and find(pr, "Count").Text == "3/4" and #swatches == #CrewConfig.Colors and #ringed == 1 and ringed[1] == "cyan"
					and find(pr, "Create_Next"):GetAttribute("Disabled") == false and find(pr, "PicWell") ~= nil, table.concat(ringed, ","))
				local edges, round, apart, inside = true, true, true, true
				local sc = find(pr, "StepCard")
				for i, b in swatches do
					local fill, ed = b.BackgroundColor3, b:FindFirstChild("Edge")
					edges = edges and ed ~= nil and (ed.Color.R + ed.Color.G + ed.Color.B) < (fill.R + fill.G + fill.B) - 0.2 and fill == Color3.fromHex(CrewConfig.Colors[i].hex)
					round = round and b.AbsoluteSize.X == b.AbsoluteSize.Y and b:FindFirstChildOfClass("UICorner").CornerRadius == UDim.new(1, 0)
					inside = inside and b.AbsolutePosition.X >= sc.AbsolutePosition.X + 4 and b.AbsolutePosition.X + b.AbsoluteSize.X <= sc.AbsolutePosition.X + sc.AbsoluteSize.X - 4
						and b.AbsolutePosition.Y > find(pr, "StepTitle").AbsolutePosition.Y + find(pr, "StepTitle").AbsoluteSize.Y
						and b.AbsolutePosition.Y + b.AbsoluteSize.Y < find(pr, "Answer").AbsolutePosition.Y
					for j = i + 1, #swatches do
						local o = swatches[j]
						if b.AbsolutePosition.X < o.AbsolutePosition.X + o.AbsoluteSize.X and o.AbsolutePosition.X < b.AbsolutePosition.X + b.AbsoluteSize.X
							and b.AbsolutePosition.Y < o.AbsolutePosition.Y + o.AbsoluteSize.Y and o.AbsolutePosition.Y < b.AbsolutePosition.Y + b.AbsoluteSize.Y then
							apart = false
						end
					end
				end
				check(tag .. " 3/4: swatches round, outlined darker, inside the card between title and red line, none overlapping", edges and round and inside and apart,
					string.format("swatch %d, card %d tall", swatches[1].AbsoluteSize.X, sc.AbsoluteSize.Y))
				table.clear(sounds)
				press(pr, "Colour_red")
				check(tag .. " 3/4: a swatch plays its own sound (swatch), nothing else", #sounds == 1 and sounds[1] == "swatch", table.concat(sounds, ","))
				check(tag .. " 3/4: red ringed, the preview's tag red", find(pr, "Colour_red").Ring.Visible and not find(pr, "Colour_cyan").Ring.Visible
					and colourTag(find(pr, "TagLine"), "red")
					and string.find(find(pr, "OverName").Text, '<font color="' .. CrewConfig.colorHex("red") .. '">RWX</font>', 1, true) ~= nil)
				stopHere("step3")
				layout(cp, "CREATE 3/4")
				press(pr, "Create_Back")
				press(pr, "Create_Next")
				check(tag .. " BACK and NEXT: the colour kept", cp.step == 3 and find(pr, "Colour_red").Ring.Visible)
				-- 4/4 the picture: the defaults, DECAL ID, CREATE
				press(pr, "Create_Next")
				local defs = CrewConfig.Picture.Defaults
				local tilesOk = cp.step == 4 and find(pr, "StepTitle").Text == "CREW PICTURE" and find(pr, "Count").Text == "4/4"
				for i, id in defs do
					local t = find(pr, "PicDefault_" .. i)
					tilesOk = tilesOk and t ~= nil and t.Image.Image == "rbxassetid://" .. string.format("%d", id) and not t.Ring.Visible
				end
				local pbox = find(pr, "Create_Pic"):FindFirstChild("Box")
				check(tag .. " 4/4 the picture: the game's emblems to pick (none picked), a DECAL ID box, CREATE lit", tilesOk and pbox.PlaceholderText == "DECAL ID"
					and pbox.Text == "" and find(pr, "Create_Go"):GetAttribute("Disabled") == false)
				local function wellImg(): any
					local pw = find(pr, "PicWell")
					local t = pw and pw:FindFirstChild("Pic")
					return t and t:FindFirstChild("Image"), t
				end
				local wi, wt = wellImg()
				check(tag .. " 4/4: nothing picked = the tag's letters on the tile", wi == nil and wt ~= nil and wt:FindFirstChild("Letters") ~= nil and wt.Letters.Text == "RWX")
				press(pr, "PicDefault_2")
				wi = wellImg()
				check(tag .. " 4/4: a pick ringed, shown on the tile", find(pr, "PicDefault_2").Ring.Visible and wi ~= nil and wi.Image == "rbxassetid://" .. string.format("%d", defs[2]))
				press(pr, "PicDefault_2")
				check(tag .. " 4/4: pressed again, taken off", not find(pr, "PicDefault_2").Ring.Visible and wellImg() == nil)
				press(pr, "PicDefault_3")
				pbox.Text = "https://create.roblox.com/store/asset/222/a-decal"
				wi = wellImg()
				check(tag .. " 4/4: a pasted link = its number, the pick let go, the tile its thumbnail", pbox.Text == "222" and not find(pr, "PicDefault_3").Ring.Visible
					and wi ~= nil and wi.Image == "rbxthumb://type=Asset&id=222&w=150&h=150")
				local db, cw = find(pr, "Create_Pic"), find(pr, "StepCard")
				check(tag .. " 4/4: the box's placeholder fits, the tiles in a row inside the card", (function()
					local okT, v = pcall(function()
						return game:GetService("TextService"):GetTextSize("DECAL ID", pbox.TextSize, pbox.Font, Vector2.new(4000, 100)).X
					end)
					local last = find(pr, "PicDefault_" .. #defs)
					return okT and v <= pbox.AbsoluteSize.X and find(pr, "PicDefault_1").AbsolutePosition.X >= cw.AbsolutePosition.X + 4
						and last.AbsolutePosition.X + last.AbsoluteSize.X <= cw.AbsolutePosition.X + cw.AbsoluteSize.X - 4
						and db.AbsolutePosition.Y >= last.AbsolutePosition.Y + last.AbsoluteSize.Y and db.AbsolutePosition.Y + db.AbsoluteSize.Y <= find(pr, "Answer").AbsolutePosition.Y
				end)(), string.format("tiles %d, box %d wide", find(pr, "PicDefault_1").AbsoluteSize.X, db.AbsoluteSize.X))
				stopHere("step4")
				layout(cp, "CREATE 4/4")
				pbox.Text = "333"
				press(pr, "Create_Go")
				task.wait()
				check(tag .. " 4/4: a model refused: still 4/4, its red line, nothing made", cp.step == 4 and cp.crew == nil and find(pr, "Answer").Text == "IMAGE OR DECAL IDS ONLY",
					find(pr, "Answer").Text)
				press(pr, "PicDefault_1")
				check(tag .. " 4/4: a pick empties the box", find(pr, "Create_Pic"):FindFirstChild("Box").Text == "" and find(pr, "Answer").Text == "")
				table.clear(sounds)
				press(pr, "Create_Go")
				task.wait()
				check(tag .. " made: no confirm, only CREATE's own click", table.find(sounds, "confirm") == nil and sounds[1] == "click", table.concat(sounds, ","))
				check(tag .. " created: MY CREW", cp.tab == "mine" and cp.step == nil and cp.crew and cp.crew.name == myName and cp.crew.tag == "RWX", cp.tab)
				check(tag .. " the tag over my character", me.hum.DisplayName == "[RWX] " .. me.DisplayName, me.hum.DisplayName)
				check(tag .. " MY CREW + LEADERBOARD tabs", find(pr, "Tab_mine") and tabWord("Tab_top") == "LEADERBOARD" and not find(pr, "Tab_join"))
				check(tag .. " the invite code shown", find(pr, "Code").Text == cp.crew.code)
				check(tag .. " MY CREW: [TAG] in the colour picked (red)", plain(find(find(pr, "Header"), "Tag")) == "[RWX]" and colourTag(find(find(pr, "Header"), "Tag"), "red"))
				local myPic = CrewConfig.Picture.Defaults[1]
				local hpic = find(find(pr, "Header"), "Pic")
				check(tag .. " made with the colour and the picture picked", cp.crew.color == "red" and cp.crew.pic == myPic and cp.crew.picType == 1
					and me:GetAttribute("CrewColor") == "red" and hpic ~= nil and hpic:FindFirstChild("Image") ~= nil
					and hpic.Image.Image == "rbxassetid://" .. string.format("%d", myPic), tostring(cp.crew.color) .. " " .. tostring(cp.crew.pic))
				check(tag .. " MY CREW asks nothing: no PICTURE or COLOUR card, no picture box, no swatches", find(pr, "Picture") == nil and find(pr, "Colour") == nil
					and find(pr, "Pic_Id") == nil and find(pr, "Colour_red") == nil and find(pr, "PicDefault_1") == nil)
				layout(cp, "MY CREW (owner)")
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
				-- the leader's options (2026-11-12; 2026-11-14: a crown for the star, the discs the same share of the row on every device,
				-- a question over the panel in place of the press-twice line): a crown (make leader) and an X (kick) on every other member
				do
					local o3 = fakePlayer(520 + (if P then 0 else 10), "Kickme")
					W.join(o3, 5)
					W.call("CrewJoin", o3, cp.crew.code)
					clock += 30
					cp:fetchInfo()
					task.wait()
					check(tag .. " leader: a crown and an X on each other member, none on me", find(pr, "Lead_" .. o1.UserId) ~= nil and find(pr, "Kick_" .. o1.UserId) ~= nil
						and find(pr, "Lead_" .. o3.UserId) ~= nil and find(pr, "Kick_" .. o3.UserId) ~= nil and find(pr, "Lead_400") == nil and find(pr, "Kick_400") == nil)
					task.wait()
					task.wait()
					-- the crown: no star left anywhere, one beside my name (the leader), one in each make-leader disc, drawn about its middle
					local function inkBox(holder: any): (number, number, number, number)
						local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
						for _, f in (holder:FindFirstChild("Drawn") or holder):GetChildren() do
							if f:IsA("GuiObject") then
								-- (a square on its corner covers its diagonal; AbsoluteSize is the unturned square's)
								local k = if f.Rotation ~= 0 then 1.4142 else 1
								local c = f.AbsolutePosition + f.AbsoluteSize / 2
								local hw, hh = f.AbsoluteSize.X * k / 2, f.AbsoluteSize.Y * k / 2
								x0, y0, x1, y1 = math.min(x0, c.X - hw), math.min(y0, c.Y - hh), math.max(x1, c.X + hw), math.max(y1, c.Y + hh)
							end
						end
						return x0, y0, x1, y1
					end
					local leadBtn, kickBtn = find(pr, "Lead_" .. o1.UserId), find(pr, "Kick_" .. o1.UserId)
					local crown = leadBtn:FindFirstChild("CrownIcon")
					local mine = find(pr, "Member_400")
					check(tag .. " crown: no star in the panel, a crown by the leader's name and in the make-leader disc", find(pr, "StarIcon") == nil and crown ~= nil
						and mine:FindFirstChild("Names"):FindFirstChild("CrownIcon") ~= nil and find(pr, "Member_" .. o1.UserId):FindFirstChild("Names"):FindFirstChild("CrownIcon") == nil)
					if crown then
						local x0, y0, x1, y1 = inkBox(crown)
						local bc = leadBtn.AbsolutePosition + leadBtn.AbsoluteSize / 2
						local dx, dy = (x0 + x1) / 2 - bc.X, (y0 + y1) / 2 - bc.Y
						check(tag .. " crown: centred in its disc (its ink's middle within 0.6 px of the disc's)", math.abs(dx) <= 0.6 and math.abs(dy) <= 0.6,
							string.format("dx %.2f dy %.2f, ink %.1f x %.1f in a %d disc", dx, dy, x1 - x0, y1 - y0, leadBtn.AbsoluteSize.X))
						check(tag .. " crown: inside its disc, gold", x0 >= leadBtn.AbsolutePosition.X + 2 and x1 <= leadBtn.AbsolutePosition.X + leadBtn.AbsoluteSize.X - 2
							and y0 >= leadBtn.AbsolutePosition.Y + 2 and y1 <= leadBtn.AbsolutePosition.Y + leadBtn.AbsoluteSize.Y - 2
							and (crown.Drawn:FindFirstChildWhichIsA("Frame") :: any).BackgroundColor3.R > 0.9)
						-- the image over the drawing: the uploaded crown, gold, the holder's size about its middle, the drawing up until it loads
						local art = crown:FindFirstChild("Art")
						local ac = art and art.AbsolutePosition + art.AbsoluteSize / 2
						check(tag .. " crown: the uploaded image over the drawing, tinted gold, centred in the disc", art ~= nil and string.match(art.Image, "^rbxassetid://%d+$") ~= nil
							and art.ImageColor3.R > 0.9 and art.ImageColor3.B < 0.5 and (ac - bc).Magnitude <= 0.6 and art.AbsoluteSize.X == art.AbsoluteSize.Y
							and crown.Drawn.Visible == not art.IsLoaded, art and (art.Image .. " loaded " .. tostring(art.IsLoaded)))
						local cx = kickBtn:FindFirstChild("Cross")
						local kc = kickBtn.AbsolutePosition + kickBtn.AbsoluteSize / 2
						local xc = cx.AbsolutePosition + cx.AbsoluteSize / 2
						check(tag .. " X: centred in its disc", (xc - kc).Magnitude <= 0.6, string.format("%.2f", (xc - kc).Magnitude))
					end
					-- the discs: round, the same size, the same share of the row on every device; on touch a press area of the touch floor
					do
						local row = find(pr, "Member_" .. o1.UserId)
						local ls, ks = leadBtn.AbsoluteSize, kickBtn.AbsoluteSize
						local share = ls.Y / row.AbsoluteSize.Y
						G.CREW_SIM_SHARE = G.CREW_SIM_SHARE or {}
						G.CREW_SIM_SHARE[tag] = share
						check(tag .. " discs: round, equal, 60-70 % of the row's height", ls.X == ls.Y and ks == ls and share >= 0.6 and share <= 0.7,
							string.format("%dx%d in a %d row = %.2f", ls.X, ls.Y, row.AbsoluteSize.Y, share))
						check(tag .. " discs: the row is no taller than a row without them", row.AbsoluteSize.Y == (if P then 42 else 50), row.AbsoluteSize.Y)
						local lh, kh = leadBtn:FindFirstChild("Hit"), kickBtn:FindFirstChild("Hit")
						if ui.minT > ls.X then
							local okHit = lh ~= nil and kh ~= nil and lh.AbsoluteSize.X >= ui.minT and kh.AbsoluteSize.X >= ui.minT
								and lh.AbsoluteSize.Y >= math.min(ui.minT, row.AbsoluteSize.Y)
							-- the two areas don't meet, stay on the card's width, and don't reach the next row's
							local apart = okHit and lh.AbsolutePosition.X + lh.AbsoluteSize.X <= kh.AbsolutePosition.X + 0.5
							local inRow = okHit and kh.AbsolutePosition.X + kh.AbsoluteSize.X <= row.AbsolutePosition.X + row.AbsoluteSize.X + 0.5
							local nextRow = find(pr, "Member_" .. o2.UserId)
							local nh = nextRow and find(nextRow, "Hit")
							local clear = true
							if okHit and nh and nextRow.AbsolutePosition.Y > row.AbsolutePosition.Y then
								clear = lh.AbsolutePosition.Y + lh.AbsoluteSize.Y <= nh.AbsolutePosition.Y + 0.5
							end
							check(tag .. " discs: a touch-sized press area each, side by side, on the row, clear of the next row's", okHit and apart and inRow and clear,
								if lh then string.format("%dx%d floor %d apart %s inRow %s clear %s", lh.AbsoluteSize.X, lh.AbsoluteSize.Y, ui.minT, tostring(apart), tostring(inRow), tostring(clear)) else "no Hit")
						else
							check(tag .. " discs: no extra press area without touch", lh == nil and kh == nil)
						end
						-- the money column stands clear of the discs
						local money = nil
						for _, o in row:GetChildren() do
							if o:IsA("GuiObject") and o.AnchorPoint.X == 1 and o ~= leadBtn and o ~= kickBtn then
								money = o
							end
						end
						local leftMost = if lh then math.min(lh.AbsolutePosition.X, leadBtn.AbsolutePosition.X) else leadBtn.AbsolutePosition.X
						check(tag .. " discs: the money stands left of them", money ~= nil and money.AbsolutePosition.X + money.AbsoluteSize.X <= leftMost + 0.5,
							if money then string.format("%d vs %d", money.AbsolutePosition.X + money.AbsoluteSize.X, leftMost) else "no money")
					end
					-- the question
					local function inside(o: any, of: any): boolean
						return o.AbsolutePosition.X >= of.AbsolutePosition.X - 0.5 and o.AbsolutePosition.Y >= of.AbsolutePosition.Y - 0.5
							and o.AbsolutePosition.X + o.AbsoluteSize.X <= of.AbsolutePosition.X + of.AbsoluteSize.X + 0.5
							and o.AbsolutePosition.Y + o.AbsoluteSize.Y <= of.AbsolutePosition.Y + of.AbsoluteSize.Y + 0.5
					end
					press(pr, "Lead_" .. o1.UserId)
					task.wait()
					task.wait()
					local box = find(pr, "Confirm")
					local line = box and box:FindFirstChild("Line")
					check(tag .. " question: the crown's press asks, nothing done yet", find(pr, "ConfirmDim") ~= nil and line ~= nil
						and line.Text == "MAKE " .. string.upper(find(pr, "Member_" .. o1.UserId).Names.Display.Text) .. " LEADER?" and box:FindFirstChild("Ask").Text == "ARE YOU SURE YOU WANT TO"
						and cp.crew.owner == 400 and find(pr, "Answer").Text == "", line and line.Text)
					if box then
						local no, yes = find(pr, "ConfirmNo"), find(pr, "ConfirmYes")
						local centre = box.AbsolutePosition + box.AbsoluteSize / 2
						local pc = pr.AbsolutePosition + pr.AbsoluteSize / 2
						check(tag .. " question: its card in the panel's middle, inside the panel", (centre - pc).Magnitude <= 3 and inside(box, pr), tostring(centre - pc))
						check(tag .. " question: CANCEL and MAKE LEADER side by side inside the card, touch sized, the words whole", no ~= nil and yes ~= nil and inside(no, box) and inside(yes, box)
							and no.AbsolutePosition.X + no.AbsoluteSize.X <= yes.AbsolutePosition.X and no.AbsoluteSize.Y >= ui.minT
							and no.Label.Text == "CANCEL" and yes.Label.Text == "MAKE LEADER" and no.Label.TextFits and yes.Label.TextFits and yes:GetAttribute("Style") == "crewLeadGo")
						check(tag .. " question: the long name's line is whole on one line, the member's picture with a crown on it", line.TextFits and line.TextBounds.Y <= line.TextSize * 1.5 and box:FindFirstChild("Ask").TextFits
							and box:FindFirstChild("Head") ~= nil and string.find(box.Head.Image, tostring(o1.UserId), 1, true) ~= nil
							and box.Head:FindFirstChild("Badge") ~= nil and box.Head.Badge:FindFirstChild("CrownIcon") ~= nil and inside(box.Head.Badge, box),
							string.format("fits %s size %d", tostring(line.TextFits), line.TextSize))
						local dim = find(pr, "ConfirmDim")
						check(tag .. " question: the dim covers the whole panel and takes presses", dim.Active and dim.AbsoluteSize == pr.AbsoluteSize and dim.AbsolutePosition == pr.AbsolutePosition and dim.ZIndex > 1)
					end
					if opts.crownSheet then
						-- (a picture aid: the crown at many sizes along the panel's foot, each also in a disc as the make-leader button)
						local sheet = UIKit.frame(pr, { Name = "CrownSheet", BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(24, 26, 30), Size = UDim2.new(1, 0, 0, 170), Position = UDim2.new(0, 0, 1, -170), ZIndex = 50 })
						local x = 16
						for _, n in { 14, 16, 18, 21, 28, 40, 64, 120 } do
							UIKit.crownIcon(sheet, n, Color3.fromRGB(255, 205, 80), UDim2.fromOffset(x + n / 2, 70))
							if n <= 28 then
								local d = math.floor(n / 0.66 + 0.5)
								local disc = UIKit.circle(sheet, d, { BackgroundTransparency = 0.15, BackgroundColor3 = Color3.fromRGB(30, 33, 38), Position = UDim2.fromOffset(x + n / 2, 135) })
								UIKit.stroke(disc, Color3.fromRGB(255, 205, 80), 1, 0.1)
								UIKit.crownIcon(disc, n, Color3.fromRGB(255, 205, 80))
							end
							x += math.max(n, 30) + 22
						end
					end
					stopHere("confirm")
					-- a redraw (a fetch) keeps the question while its member is still there
					clock += 30
					cp:fetchInfo()
					task.wait()
					check(tag .. " question: stays over a redrawn page", find(pr, "ConfirmDim") ~= nil and find(pr, "Member_" .. o1.UserId) ~= nil)
					press(pr, "ConfirmNo")
					task.wait()
					check(tag .. " question: CANCEL closes it, nothing changed", find(pr, "ConfirmDim") == nil and cp.crew.owner == 400 and cp.crew.count == 4)
					-- B on a pad = CANCEL, and the tabs wait while it is up
					press(pr, "Kick_" .. o3.UserId)
					task.wait()
					local tabBefore = cp.tab
					cp:onKey(Enum.KeyCode.ButtonR1)
					check(tag .. " question: the pad's tab keys wait while it is up", cp.tab == tabBefore and find(pr, "ConfirmDim") ~= nil)
					cp:onKey(Enum.KeyCode.ButtonB)
					check(tag .. " question: B closes it, the panel stays", find(pr, "ConfirmDim") == nil and cp.crew.count == 4 and pr.Parent ~= nil)
					-- kick
					press(pr, "Kick_" .. o3.UserId)
					task.wait()
					task.wait()
					box = find(pr, "Confirm")
					check(tag .. " question: the X's press asks KICK NAME?, red KICK, an X on the picture", box ~= nil and box.Line.Text == "KICK " .. string.upper(find(pr, "Member_" .. o3.UserId).Names.Display.Text) .. "?"
						and find(pr, "ConfirmYes").Label.Text == "KICK" and find(pr, "ConfirmYes"):GetAttribute("Style") == "crewKickGo"
						and box.Head.Badge:FindFirstChild("Cross") ~= nil and cp.crew.count == 4, box and box.Line.Text)
					table.clear(W.told)
					press(pr, "ConfirmYes")
					task.wait()
					check(tag .. " leader: KICK kicks, the question gone", cp.crew.count == 3 and find(pr, "Member_" .. o3.UserId) == nil and find(pr, "Answer").Text == ""
						and find(pr, "ConfirmDim") == nil and o3:GetAttribute("CrewId") == nil and table.find(W.told, "Kickme crewOut") ~= nil, tostring(cp.crew.count) .. " " .. table.concat(W.told, ","))
					local back = W.call("CrewJoin", o3, cp.crew.code)
					check(tag .. " leader: the kicked member's code is refused", back.ok == false and back.why == "kicked", tostring(back.why))
					check(tag .. " leader: still the leader, the others still there", cp.crew.owner == 400 and find(pr, "Member_" .. o1.UserId) ~= nil and find(pr, "Member_" .. o2.UserId) ~= nil)
					layout(cp, "MY CREW (after a kick)")
				end
				-- testers (2026-11-09; opts.testers): "[TESTER]" after a tester's name, in the greens, between the name and the
				-- star, inside the names' room (clear of the money), its words whole; nobody else has one
				if opts.testers and Roles then
					task.wait()
					for _, m in cp.crew.members do
						local row = find(pr, "Member_" .. tostring(m.id))
						local names = row and row:FindFirstChild("Names")
						local t = names and names:FindFirstChild("Tester")
						local want = table.find(opts.testers, m.id) ~= nil
						if not want then
							check(tag .. " TESTER: none for " .. tostring(m.id), names ~= nil and t == nil)
						else
							local disp = names and names:FindFirstChild("Display")
							local star = names and names:FindFirstChild("Star")
							if not star and names then
								for _, c in names:GetChildren() do
									if c:IsA("GuiObject") and c.LayoutOrder == 3 then
										star = c
									end
								end
							end
							local money = nil
							for _, c in row:GetChildren() do
								if c:IsA("GuiObject") and c.AnchorPoint.X == 1 then
									money = c
								end
							end
							local g = t and t:FindFirstChildOfClass("UIGradient")
							local tl, tr = t and t.AbsolutePosition.X or 0, t and (t.AbsolutePosition.X + t.AbsoluteSize.X) or 0
							local dr = disp and (disp.AbsolutePosition.X + disp.AbsoluteSize.X) or 1e9
							local nr = names and (names.AbsolutePosition.X + names.AbsoluteSize.X) or 0
							local sl = if m.owner and star then star.AbsolutePosition.X else 1e9
							local sr = if m.owner and star then star.AbsolutePosition.X + star.AbsoluteSize.X else tr
							local ml = if money then money.AbsolutePosition.X else 1e9
							local fits = t ~= nil and t.TextBounds.X <= t.AbsoluteSize.X + 0.5 and t.AbsoluteSize.X > 0
							local cy = t and (t.AbsolutePosition.Y + t.AbsoluteSize.Y / 2) or 0
							local ry = row.AbsolutePosition.Y + row.AbsoluteSize.Y / 2
							check(tag .. " TESTER: [TESTER] after " .. tostring(m.display or m.id) .. (if m.owner then " (owner)" else ""),
								t ~= nil and t.Text == "[TESTER]" and g ~= nil and t.TextColor3 == Color3.new(1, 1, 1) and fits
								and tl >= dr - 0.5 and sl >= tr - 0.5 and sr <= nr + 0.5 and sr <= ml - 4 and math.abs(cy - ry) < 1
								and t.TextSize == disp.TextSize,
								string.format("name ..%d tester %d..%d star ..%d room ..%d money %d.. size %s/%s text %s", dr, tl, tr, sr, nr, ml,
									tostring(t and t.TextSize), tostring(disp and disp.TextSize), tostring(disp and disp.ContentText)))
						end
					end
				end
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
				local byMoney = true
				for i, r in cp.topRows or {} do
					local nxt = (cp.topRows :: any)[i + 1]
					byMoney = byMoney and (nxt == nil or (tonumber(r.total) or 0) >= (tonumber(nxt.total) or 0))
				end
				check(tag .. " LEADERBOARD: ordered by $ (the members' Best Chase)", byMoney)
				if opts.at then
					-- 11-07: "#1", the picture, the name with [TAG] under it
					local named, ranks, tiles, order, pics = true, true, true, true, true
					local info = ""
					for _, r in cp.topRows or {} do
						local row = find(pr, "Gang_" .. r.rank)
						local nm, tg, rk, pic, right = row:FindFirstChild("Name"), row:FindFirstChild("Tag"), row:FindFirstChild("Rank"), row:FindFirstChild("Pic"), row:FindFirstChild("Right")
						named = named and nm ~= nil and nm.Text == r.name and tg ~= nil and plain(tg) == "[" .. r.tag .. "]" and colourTag(tg, r.color)
							and tg.AbsolutePosition.Y >= nm.AbsolutePosition.Y + nm.AbsoluteSize.Y - 1
						ranks = ranks and rk ~= nil and rk.Text == "#" .. r.rank and row:FindFirstChild("Place") == nil and rk.TextFits
						tiles = tiles and pic ~= nil and pic.AbsoluteSize.X == pic.AbsoluteSize.Y and pic.AbsolutePosition.Y >= row.AbsolutePosition.Y + 2
							and pic.AbsolutePosition.Y + pic.AbsoluteSize.Y <= row.AbsolutePosition.Y + row.AbsoluteSize.Y - 2
						order = order and rk ~= nil and pic ~= nil and nm ~= nil and right ~= nil
							and rk.AbsolutePosition.X + (rk.AbsoluteSize.X + rk.TextBounds.X) / 2 <= pic.AbsolutePosition.X
							and pic.AbsolutePosition.X + pic.AbsoluteSize.X < nm.AbsolutePosition.X
							and nm.AbsolutePosition.X + nm.AbsoluteSize.X <= right.AbsolutePosition.X
							and tg.AbsolutePosition.X + tg.TextBounds.X <= right.AbsolutePosition.X
						local img = pic and pic:FindFirstChild("Image")
						local want = CrewConfig.pictureUri(r.pic, r.picType)
						pics = pics and ((want == nil and img == nil) or (img ~= nil and img.Image == want))
						if r.rank == 1 then
							info = string.format("row %dx%d, #1 %d wide, picture %d, name x %d..%d, tag %d px, right part from %d", row.AbsoluteSize.X, row.AbsoluteSize.Y,
								rk.AbsoluteSize.X, pic.AbsoluteSize.X, nm.AbsolutePosition.X - row.AbsolutePosition.X, nm.AbsolutePosition.X + nm.AbsoluteSize.X - row.AbsolutePosition.X,
								tg.TextSize, right.AbsolutePosition.X - row.AbsolutePosition.X)
						end
					end
					check(tag .. " LEADERBOARD: the name, [TAG] under it (the crew's colour, brackets and letters)", named)
					local dkTag, mineTag
					for _, r in cp.topRows or {} do
						if r.name == "Desert Kings" then
							dkTag = find(pr, "Gang_" .. r.rank):FindFirstChild("Tag")
						elseif r.id == cp.crew.id then
							mineTag = find(pr, "Gang_" .. r.rank):FindFirstChild("Tag")
						end
					end
					check(tag .. " LEADERBOARD: Desert Kings gold, mine red, the rest the Default", colourTag(dkTag, "gold") and colourTag(mineTag, "red"))
					check(tag .. " LEADERBOARD: #1, #2 ... (no plate), each fits", ranks)
					check(tag .. " LEADERBOARD: a square picture tile inside each row", tiles, info)
					check(tag .. " LEADERBOARD: # | picture | name | members, $, chevron: no overlaps", order)
					check(tag .. " LEADERBOARD: the pictures (Desert Kings' Decal, my Image, the rest the tag's letters)", pics)
					local dkRow
					for _, r in cp.topRows or {} do
						if r.name == "Desert Kings" then
							dkRow = find(pr, "Gang_" .. r.rank)
						end
					end
					local dkImg = dkRow and dkRow.Pic:FindFirstChild("Image")
					check(tag .. " LEADERBOARD: a Decal by its thumbnail", dkImg ~= nil and dkImg.Image == "rbxthumb://type=Asset&id=222&w=150&h=150", dkImg and dkImg.Image)
				end
				stopHere("top")
				layout(cp, "LEADERBOARD")
				-- a crew opened from the LEADERBOARD (CrewView)
				local rowsOk, chevrons, links = true, true, true
				for i, r in cp.topRows or {} do
					local row = find(pr, "Gang_" .. r.rank)
					local ob = row and row:FindFirstChild("Open_" .. r.rank)
					rowsOk = rowsOk and ob ~= nil and ob:IsA("TextButton") and ob.Selectable and ob.AbsoluteSize == row.AbsoluteSize
					chevrons = chevrons and row ~= nil and row:FindFirstChild("Right") ~= nil and row.Right:FindFirstChild("Chevron") ~= nil
					local nextRow = (cp.topRows :: any)[i + 1]
					if nextRow and ob then
						links = links and ob.NextSelectionDown == find(pr, "Open_" .. nextRow.rank)
					end
				end
				check(tag .. " LEADERBOARD: each row a button (the whole row), a chevron", rowsOk and chevrons)
				check(tag .. " LEADERBOARD: rows link down on a pad", links)
				local myRow = find(pr, "Gang_" .. mineRow.rank)
				check(tag .. " LEADERBOARD: my stripe over the row's button", myRow.Stripe.ZIndex > myRow["Open_" .. mineRow.rank].ZIndex)
				local dk
				for _, r in cp.topRows or {} do
					if r.name == "Desert Kings" then
						dk = r
					end
				end
				local body = cp.shell.body
				body.CanvasPosition = Vector2.new(0, 30)
				task.wait()
				local scrolled = body.CanvasPosition.Y
				clock += CrewConfig.View.ReadGap + 1
				press(pr, "Open_" .. dk.rank)
				task.wait()
				local head = find(pr, "Header")
				check(tag .. " VIEW: opens in the LEADERBOARD tab", cp.view ~= nil and cp.view.id == dk.id and cp.tab == "top" and find(pr, "Tab_top"):GetAttribute("Style") == "tabOn")
				check(tag .. " VIEW: the header [TAG] name, members, total, plate", head ~= nil and plain(find(head, "Tag")) == "[DK]"
					and (if opts.at then colourTag(find(head, "Tag"), "gold") else blueBrackets(find(head, "Tag")))
					and find(head, "CrewName").Text == "Desert Kings" and find(head, "Place") ~= nil and find(head, "Rank").Text == "P" .. dk.rank,
					head and find(head, "CrewName") and find(head, "CrewName").Text)
				check(tag .. " VIEW: a back chevron in the header", find(head, "View_Back") ~= nil and find(find(head, "View_Back"), "Chevron") ~= nil)
				if opts.at then
					local hp = head:FindFirstChild("Pic")
					local vb, l1, l2 = find(head, "View_Back"), head:FindFirstChild("Line1"), head:FindFirstChild("Line2")
					check(tag .. " VIEW: the crew's picture in the header (its Decal)", hp ~= nil and hp:FindFirstChild("Image") ~= nil
						and hp.Image.Image == "rbxthumb://type=Asset&id=222&w=150&h=150" and hp.AbsoluteSize.X == hp.AbsoluteSize.Y)
					check(tag .. " VIEW: back | picture | the words, no overlaps", hp ~= nil and vb.AbsolutePosition.X + vb.AbsoluteSize.X < hp.AbsolutePosition.X
						and hp.AbsolutePosition.X + hp.AbsoluteSize.X < l1.AbsolutePosition.X and hp.AbsolutePosition.X + hp.AbsoluteSize.X < l2.AbsolutePosition.X
						and hp.AbsolutePosition.Y >= head.AbsolutePosition.Y and hp.AbsolutePosition.Y + hp.AbsoluteSize.Y <= head.AbsolutePosition.Y + head.AbsoluteSize.Y,
						string.format("picture %d at x %d..%d, words from %d / %d, header %d tall", hp.AbsoluteSize.X, hp.AbsolutePosition.X - head.AbsolutePosition.X,
							hp.AbsolutePosition.X + hp.AbsoluteSize.X - head.AbsolutePosition.X, l1.AbsolutePosition.X - head.AbsolutePosition.X,
							l2.AbsolutePosition.X - head.AbsolutePosition.X, head.AbsoluteSize.Y))
				end
				check(tag .. " VIEW: the members (owner starred)", find(pr, "Member_301") ~= nil and find(find(pr, "Member_301"), "Display").Text == "Other1_D", cp.view.crew and cp.view.crew.count)
				check(tag .. " VIEW: no invite code, no LEAVE", find(pr, "Code") == nil and find(pr, "Leave") == nil and find(pr, "Invite") == nil)
				check(tag .. " VIEW: scrolled to the top", body.CanvasPosition.Y == 0, body.CanvasPosition.Y)
				check(tag .. " VIEW: pad: back first, then the members", find(head, "View_Back").NextSelectionDown == find(pr, "Member_301") and find(pr, "Member_301").Selectable == true)
				stopHere("view")
				layout(cp, "VIEW")
				press(pr, "View_Back")
				task.wait()
				check(tag .. " VIEW: back to the list, scrolled where it was", cp.view == nil and find(pr, "Gang_1") ~= nil and math.abs(body.CanvasPosition.Y - scrolled) < 1,
					string.format("%s at %d (was %d)", tostring(cp.view), body.CanvasPosition.Y, scrolled))
				-- my own crew: me striped
				clock += CrewConfig.View.ReadGap + 1
				press(pr, "Open_" .. mineRow.rank)
				task.wait()
				check(tag .. " VIEW: my crew, me striped", cp.view ~= nil and find(pr, "Member_400") ~= nil and find(pr, "Member_400"):FindFirstChild("Stripe") ~= nil
					and find(pr, "Member_" .. o1.UserId):FindFirstChild("Stripe") == nil)
				layout(cp, "VIEW (mine)")
				local closed1 = closed
				cp:onKey(Enum.KeyCode.ButtonB)
				check(tag .. " VIEW: a pad's B = back, not close", cp.view == nil and closed == closed1 and find(pr, "Gang_1") ~= nil)
				press(pr, "Open_" .. dk.rank)
				press(pr, "Tab_top")
				check(tag .. " VIEW: the LEADERBOARD tab = back", cp.view == nil and find(pr, "Gang_1") ~= nil)
				-- a crew gone since the board was read (a throwaway crew, its record removed behind the server's back)
				local gp = fakePlayer(700 + (if P then 0 else 1), "Gone" .. tag)
				W.join(gp, 5)
				local gc = W.call("CrewCreate", gp, "Gone " .. tag, "GN").crew
				W.CrewStore.remove("c_" .. gc.id)
				clock += CrewConfig.View.Life + 1
				cp:openCrew({ rank = 9, id = gc.id, name = gc.name, tag = gc.tag, n = 1, total = 5 })
				task.wait()
				check(tag .. " VIEW: a gone crew: CREW NOT FOUND", cp.view ~= nil and find(pr, "Answer") ~= nil and find(pr, "Answer").Text == "CREW NOT FOUND", find(pr, "Answer") and find(pr, "Answer").Text)
				if opts.at then
					-- the widest name a crew can have: the header's words move right of the picture, still inside the card
					press(pr, "View_Back")
					cp:openCrew({ rank = 9, id = gc.id, name = "WWWWWWWWWWWWWWWW", tag = "WWW", n = 1, total = 5 })
					task.wait()
					task.wait()
					local wh = find(pr, "Header")
					local whp, wl1, wl2 = wh:FindFirstChild("Pic"), wh:FindFirstChild("Line1"), wh:FindFirstChild("Line2")
					local hr = wh.AbsolutePosition.X + wh.AbsoluteSize.X
					check(tag .. " VIEW: the widest name clears the picture, inside the card", whp.AbsolutePosition.X + whp.AbsoluteSize.X < wl1.AbsolutePosition.X
						and wl1.AbsolutePosition.X + wl1.AbsoluteSize.X <= hr - 4 and whp.AbsolutePosition.X + whp.AbsoluteSize.X < wl2.AbsolutePosition.X,
						string.format("picture ends %d, line1 %d..%d, card ends %d", whp.AbsolutePosition.X + whp.AbsoluteSize.X - wh.AbsolutePosition.X,
							wl1.AbsolutePosition.X - wh.AbsolutePosition.X, wl1.AbsolutePosition.X + wl1.AbsoluteSize.X - wh.AbsolutePosition.X, wh.AbsoluteSize.X))
				end
				press(pr, "View_Back")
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
				if opts.at then
					local hp = find(pr, "Header"):FindFirstChild("Pic")
					check(tag .. " not the owner now: no COLOUR card, the tag still red", find(pr, "Colour") == nil and colourTag(find(find(pr, "Header"), "Tag"), "red"))
					check(tag .. " not the owner now: no PICTURE card, the picture still shown", cp.crew.owner ~= me.UserId and find(pr, "Picture") == nil
						and find(pr, "Pic_Id") == nil and hp ~= nil and hp:FindFirstChild("Image") ~= nil and hp.Image.Image == "rbxassetid://" .. string.format("%d", CrewConfig.Picture.Defaults[1]), cp.crew.owner)
					layout(cp, "MY CREW (member)")
				end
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
					-- (main's version) the Discord icon only where Roblox's policy allows it; in Studio always (11-07, the
					-- stuck-car session: Studio's policy lists no external links, so no test ever showed it)
					check(tag .. " Discord icon shown in Studio", dc ~= nil and dc.Visible == true, tostring(dc and dc.Visible))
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
				ReplicatedStorage = token("ReplicatedStorage", nil, { Shared = token("Shared", nil, { CrewConfig = token("CrewConfig", CrewConfig), Roles = Roles and token("Roles", Roles) }) }),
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
			if opts.at then
				local function countPlain(s: string, sub: string): number
					local n, i = 0, 1
					while true do
						local f = string.find(s, sub, i, true)
						if not f then
							return n
						end
						n += 1
						i = f + #sub
					end
				end
				other:SetAttribute("CrewColor", "red")
				local rich = NC.state().Rival.rich
				check("nametag: the crew's colour: brackets and letters red, the name white", plainOf(rich) == "[NEO] Rival_D"
					and countPlain(rich, '<font color="' .. CrewConfig.colorHex("red") .. '">') == 3 and string.sub(rich, -8) == " Rival_D", rich)
				other:SetAttribute("CrewColor", nil)
				check("nametag: no colour = the Default blue, letters too", string.find(NC.state().Rival.rich, blue .. "NEO</font>", 1, true) ~= nil)
			end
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
