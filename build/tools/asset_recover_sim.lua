-- build/tools/asset_recover_sim.lua: the REAL TrafficController and EngineSoundController, read from disk, with a fake ContentProvider (each content
-- string's fetch status set by the test), a fake clock and stub services, in edit mode in a spare Studio. Checks that a failed traffic atlas moves on
-- to the thumbnail tries with fallback colours and comes back, that a failed mesh is set again once it comes, that a pooled car is brought up to
-- date, and that a crash picks only sounds whose kept copy has loaded. Builds unparented parts only; nothing is left in the place.
-- return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/asset_recover_sim.lua?x=" .. os.clock(), true))()()
return function()
	local HS = game:GetService("HttpService")
	local BASE = "http://127.0.0.1:58761/"
	local function fetch(path)
		return (string.gsub(HS:GetAsync(BASE .. path .. "?x=" .. os.clock(), true), "\r", ""))
	end
	local rows, fails = {}, 0
	local function check(name, ok, detail)
		if not ok then
			fails += 1
		end
		table.insert(rows, (if ok then "ok   " else "FAIL ") .. name .. (if detail ~= nil then " | " .. tostring(detail) else ""))
	end

	-- modules from disk, required by name through a fake Shared folder
	local SRC = {
		Config = "src/Shared/Config.lua",
		ChaseConfig = "src/Shared/ChaseConfig.lua",
		Traffic = "src/Shared/Traffic.lua",
		TrafficCars = "src/Shared/TrafficCars.lua",
		TrafficLowPoly = "src/Shared/TrafficLowPoly.lua",
		TrafficAtlases = "src/Shared/TrafficAtlases.lua",
		CarFeelConfig = "src/Shared/CarFeelConfig.lua",
		DriveConfig = "src/Shared/DriveConfig.lua",
		EngineVoice = "src/Shared/EngineVoice.lua",
	}
	local clock = 1000
	local status: { [string]: any } = {} -- content string -> Enum.AssetFetchStatus (default Success)
	local asked: { string } = {}
	local CP = {
		GetAssetFetchStatus = function(_, s)
			return status[s] or Enum.AssetFetchStatus.Success
		end,
		PreloadAsync = function(_, list)
			for _, s in list do
				table.insert(asked, s)
			end
		end,
	}
	local any = setmetatable({}, { __index = function() return function() end end })
	local stubs = {
		Net = setmetatable({ listen = function() end, send = function() end }, { __index = function() return function() end end }),
		ViewCull = { MARGIN = 0, frame = function() return nil end },
		CopView = any,
		["AChassis"] = { WaitForChild = function(_, n) return { Name = n, stub = { forCar = function() return {} end } } end },
	}
	local cache = {}
	local Shared: any = {}
	local function handle(name)
		return { Name = name, Parent = Shared }
	end
	function Shared:WaitForChild(n)
		return if n == "AChassis" then stubs.AChassis else handle(n)
	end
	function Shared:FindFirstChild(n)
		return handle(n)
	end
	local fakeGame
	local fakeRequire
	local function envFor(h)
		return setmetatable({
			game = fakeGame,
			script = h,
			require = fakeRequire,
			os = { clock = function() return clock end, time = os.time },
			task = { spawn = function(f, ...) f(...) end, wait = function() end, delay = function() end },
		}, { __index = getfenv() })
	end
	function fakeRequire(h)
		if h.stub then
			return h.stub
		end
		local name = h.Name
		if stubs[name] then
			return stubs[name]
		end
		if cache[name] then
			return cache[name]
		end
		local path = assert(SRC[name], "no source for " .. tostring(name))
		local fn = assert(loadstring(fetch(path), "=" .. name))
		setfenv(fn, envFor(h))
		cache[name] = fn()
		return cache[name]
	end
	local SoundService = game:GetService("SoundService") -- (the kept copies go here for real, removed at the end)
	local services = {
		Players = { LocalPlayer = { UserId = 1, GetAttribute = function() return nil end, GetAttributeChangedSignal = function() return { Connect = function() end } end } },
		RunService = { BindToRenderStep = function() end, Heartbeat = { Connect = function() end }, IsStudio = function() return true end, IsClient = function() return true end },
		ReplicatedStorage = { WaitForChild = function(_, n) return if n == "Shared" then Shared else handle(n) end },
		ContentProvider = CP,
		SoundService = SoundService,
		Debris = any,
		UserInputService = { TouchEnabled = false, KeyboardEnabled = true },
	}
	fakeGame = { GetService = function(_, n) return services[n] or any end }

	-- TrafficController -------------------------------------------------------------------------------------------------------------------
	local tcH = { Name = "TrafficController", Parent = { FindFirstChild = function() return nil end } }
	local tcFn = assert(loadstring(fetch("src/Client/Controllers/TrafficController.lua"), "=TrafficController"))
	setfenv(tcFn, envFor(tcH))
	local TCm = tcFn()
	local A = TCm.debugAssets
	local Traffic = cache.Traffic
	local LAV, KOR = "Laventador", "Korolla"
	local lavAtlas = Traffic.Models[LAV].atlas
	local plain = string.format(A.tries[1], lavAtlas)
	local thumb = string.format(A.tries[2], lavAtlas)
	local small = string.format(A.tries[3], lavAtlas)
	local function texOf(model)
		local p = model:FindFirstChild("Body1")
		local m = p and p:FindFirstChildOfClass("SpecialMesh")
		return m and m.TextureId, p and p.Color
	end
	local function colours(model)
		local seen = {}
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") then
				seen[tostring(p.Color)] = true
			end
		end
		local list = {}
		for c in seen do
			table.insert(list, c)
		end
		return table.concat(list, " / ")
	end
	local white = Color3.new(1, 1, 1)

	-- (two cars on screen: the frame loop keeps the shown ones in `active`)
	local car = A.acquire({ model = LAV, set = 1 }, 10)
	local kor = A.acquire({ model = KOR, set = 1 }, 10)
	A.active[1], A.active[2] = car, kor
	A.check()
	check("all loaded: nothing changes", A.texBad[LAV] == nil and (A.texTry[LAV] or 1) == 1 and texOf(car.model) == plain, texOf(car.model))

	-- the atlas fails
	status[plain] = Enum.AssetFetchStatus.Failure
	clock += 12
	A.check()
	local tex, col = texOf(car.model)
	check("atlas failed: the car moves on to the 420 thumbnail", tex == thumb and A.texTry[LAV] == 2 and table.find(asked, thumb) ~= nil, tex)
	check("...and wears the fallback colour, not white", A.texBad[LAV] == true and col == A.fallback(LAV), colours(car.model))
	check("...its template too", texOf(A.templates[LAV .. "|1"]) == thumb)
	local ktex, kcol = texOf(kor.model)
	check("another model untouched", ktex == string.format(A.tries[1], Traffic.Models[KOR].atlas) and kcol == white, ktex)

	-- the thumbnail fails too: the next try only after 24 s
	status[thumb] = Enum.AssetFetchStatus.Failure
	clock += 12
	A.check()
	check("thumbnail failed 12 s later: waits (back-off)", A.texTry[LAV] == 2 and A.texTried[LAV] == 2, A.texTry[LAV])
	clock += 12
	A.check()
	check("24 s after the last move: the 150 thumbnail", A.texTry[LAV] == 3 and texOf(car.model) == small and table.find(asked, small) ~= nil, texOf(car.model))

	-- the 420 one comes after all (asked again): the best that reads loaded
	status[thumb] = Enum.AssetFetchStatus.Success
	clock += 12
	A.check()
	tex, col = texOf(car.model)
	check("the 420 one loads: the car wears it, its colour back to white", tex == thumb and A.texBad[LAV] == nil and col == white, colours(car.model))

	-- the full atlas comes back: back to it
	status[plain] = Enum.AssetFetchStatus.Success
	clock += 12
	A.check()
	check("the full atlas loads: back to it", texOf(car.model) == plain and A.texTry[LAV] == 1, texOf(car.model))

	-- a pooled car is brought up to date when taken
	A.active[1] = nil
	A.release(car)
	status[plain] = Enum.AssetFetchStatus.Failure
	clock += 12
	A.check()
	local again = A.acquire({ model = LAV, set = 1 }, 10)
	check("a pooled car taken after a change wears the entry in use", again == car and texOf(again.model) == thumb, texOf(again.model))
	A.active[1] = again

	-- a mesh fails, then comes: set again on the cars
	local meshId = Traffic.Models[KOR].raw.parts[1][1]
	local meshStr = "rbxassetid://" .. tostring(meshId)
	local part = kor.model:FindFirstChild("Body1")
	local sets = 0
	local conn = part:FindFirstChildOfClass("SpecialMesh"):GetPropertyChangedSignal("MeshId"):Connect(function()
		sets += 1
	end)
	status[meshStr] = Enum.AssetFetchStatus.Failure
	clock += 61
	A.check()
	check("a failed mesh is noted and asked for again", A.meshBad[meshId] == true and table.find(asked, meshStr) ~= nil)
	status[meshStr] = Enum.AssetFetchStatus.Success
	clock += 12
	A.check()
	task.wait() -- (property signals)
	check("...and set again on its car once it loads", A.meshBad[meshId] == nil and sets >= 2 and part:FindFirstChildOfClass("SpecialMesh").MeshId == meshStr, sets)
	conn:Disconnect()
	for _, inst in { car, kor } do
		inst.model:Destroy()
	end
	for _, tpl in A.templates do
		tpl:Destroy()
	end

	-- EngineSoundController: the kept copies and the crash pick ---------------------------------------------------------------------------
	local esH = { Name = "EngineSoundController", Parent = { WaitForChild = function(_, n) return { Name = n, stub = {} } end, FindFirstChild = function() return nil end } }
	local esFn = assert(loadstring(fetch("src/Client/Controllers/EngineSoundController.lua"), "=EngineSoundController"))
	setfenv(esFn, envFor(esH))
	local ok, ES = pcall(esFn)
	check("EngineSoundController loads", ok, if ok then nil else ES)
	if ok then
		local K = ES.debugKept
		local list = K.list()
		check("kept: the crash set, the ignite and the blow-off", #list >= 5 and table.find(list, "rbxassetid://7340406427") and table.find(list, "rbxassetid://112954561712691") and table.find(list, "rbxassetid://18609462234"), table.concat(list, ", "))
		-- the pick: only loaded ones
		local crashSet = { "rbxassetid://7340406427", "rbxassetid://7340406517", "rbxassetid://7340406603" }
		local function fake(loaded)
			for i, id in crashSet do
				K.kept[id] = { sound = { IsLoaded = loaded[i], Parent = true }, at = clock, tries = 1 }
			end
		end
		fake({ false, true, false })
		local picks = {}
		for _ = 1, 20 do
			picks[K.pick()] = true
		end
		check("only #2 loaded: every crash picks #2", picks[2] and not picks[1] and not picks[3])
		fake({ true, true, true })
		local last, same = nil, false
		for _ = 1, 40 do
			local p = K.pick()
			same = same or p == last
			last = p
		end
		check("all loaded: never the same twice in a row", not same)
		fake({ false, false, false })
		local p = K.pick()
		check("none loaded: still picks one", p >= 1 and p <= 3, p)
		-- keep(): a real Sound in SoundService.RoadsterPreload, made again only after KEEP_RETRY while not loaded
		table.clear(K.kept)
		K.keep("rbxassetid://7340406427")
		local first = K.kept["rbxassetid://7340406427"]
		local folder = SoundService:FindFirstChild("RoadsterPreload")
		check("keep: a silent copy in SoundService.RoadsterPreload", first ~= nil and folder ~= nil and first.sound.Parent == folder and first.sound.Volume == 0)
		K.keep("rbxassetid://7340406427")
		check("asked again at once: the same copy", K.kept["rbxassetid://7340406427"] == first)
		if not first.sound.IsLoaded then
			clock += 11
			K.keep("rbxassetid://7340406427")
			check("not loaded 11 s later: made again", K.kept["rbxassetid://7340406427"] ~= first and K.kept["rbxassetid://7340406427"].tries == 2)
		else
			table.insert(rows, "(the copy had loaded already: the remake case wasn't reached)")
		end
		if folder then
			folder:Destroy()
		end
	end
	return { fails = fails, rows = rows }
end
