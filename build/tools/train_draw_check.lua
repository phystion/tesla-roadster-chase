-- train_draw_check.lua (agent B, 2026-11-21): the freight train's drawing, gates and lamps checked by code in Studio's
-- EDIT DataModel (command context). Contract: backups\2026-11-21-train\SPEC.md, sections 4 and 5.
-- TrainController, Train and TrainConfig come from disk through the relay (http://127.0.0.1:58761/ = the project root,
-- under opts.root, default "backups/2026-11-21-train/stage/"), loaded with loadstring and a fake `script` / `require` /
-- `game` / `workspace`. Every other module (Traffic, RoadNetwork, ChaseConfig, ViewCull, PropConfig, PedConfig, ...) is
-- loaded from the .Source of Studio's own ModuleScript in ReplicatedStorage.Shared, never by a plain `require` (in edit
-- mode that can return a result cached from before the last push). A real Traffic.build + inflate is cached in
-- _G.TrainDrawCheck (opts.fresh = true builds it again; opts.plan = false uses Train.new(nil)).
-- Everything the controller makes goes under CoreGui.TrainDrawCheck (TrainController.debugParent / debugLampRoot): no
-- part of the place is read for lamps or written; the tree is destroyed at the end of every call. Sound volumes are set
-- to 0 in the check's copy of TrainConfig, so nothing is heard.
-- Parts (opts.parts, default all): model, draw, gates.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/backups/2026-11-21-train/tools/train_draw_check.lua?x=" .. os.clock(), true))()({ parts = { "model" } })
-- Returns a report string; lines starting "FAIL" are failures.
local HttpService = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/"
local T0 = 1795000000.37 -- the simulated server clock's start
local DT = 1 / 60
local EPS_POS = 1e-3 -- studs (SPEC)
local EPS_ROT = 1e-4
local YIELD_EVERY = 300 -- steps between frames handed back

local function get(path)
	return (HttpService:GetAsync(BASE .. path .. "?x=" .. tostring(os.clock()), true):gsub("\r", ""))
end

return function(opts)
	opts = opts or {}
	local ROOT = opts.root or "backups/2026-11-21-train/stage/"
	local want = {}
	for _, p in opts.parts or { "model", "draw", "gates" } do
		want[p] = true
	end
	local out, pass, fail = {}, 0, 0
	local part = "?"
	local function check(name, ok, detail)
		if ok then
			pass += 1
		else
			fail += 1
			table.insert(out, ("FAIL [%s] %s%s"):format(part, name, if detail ~= nil then " :: " .. tostring(detail) else ""))
		end
	end
	local function note(s)
		table.insert(out, "  [" .. part .. "] " .. s)
	end
	-- many frames, one line: counts violations, keeps the first one's detail
	local function tally()
		local t = { n = 0, bad = 0, first = nil }
		function t.add(ok, detail)
			t.n += 1
			if not ok then
				t.bad += 1
				if t.first == nil then
					t.first = detail
				end
			end
		end
		function t.report(name)
			check(("%s (%d frames, %d bad)"):format(name, t.n, t.bad), t.bad == 0, t.first)
		end
		return t
	end

	local RS = game:GetService("ReplicatedStorage")
	local CoreGui = game:GetService("CoreGui")
	local realWS = workspace

	-- TrainConfig from disk (the check's own copy)
	local cfgSrc = get(ROOT .. "src/Shared/TrainConfig.lua")
	local cfgFn, cfgErr = loadstring(cfgSrc, "TrainConfig")
	part = "compile"
	check("TrainConfig compiles", cfgFn ~= nil, cfgErr)
	if not cfgFn then
		return "train_draw_check: " .. pass .. " passed, " .. fail .. " failed\n" .. table.concat(out, "\n")
	end

	---------------------------------------------------------------------------------------------------------------
	-- model: the stored FreightTrain
	---------------------------------------------------------------------------------------------------------------
	if want.model then
		part = "model"
		local Cfg = cfgFn()
		local assets = RS:FindFirstChild("RoadsterAssets")
		local m = assets and assets:FindFirstChild("FreightTrain")
		check("ReplicatedStorage.RoadsterAssets.FreightTrain exists (a Model)", m ~= nil and m:IsA("Model"))
		if m and m:IsA("Model") then
			local parts, bad, shadowBad, extra, textures = 0, {}, {}, {}, {}
			local lo, hi = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					parts += 1
					if not d.Anchored or d.CanCollide or d.CanTouch or d.CanQuery then
						table.insert(bad, d:GetFullName())
					end
					if d.CastShadow and d.Name ~= "Body" then
						table.insert(shadowBad, d:GetFullName())
					end
					if not (d.Parent and d.Parent:IsA("Model") and d.Parent.Parent == m) then
						table.insert(extra, "not straight under a vehicle: " .. d:GetFullName())
					end
					if d:IsA("MeshPart") then
						textures[d.TextureID] = true
					end
					local cf, h = d.CFrame, d.Size / 2
					for _, sx in { -1, 1 } do
						for _, sy in { -1, 1 } do
							for _, sz in { -1, 1 } do
								local p = cf * Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)
								lo = lo:Min(p)
								hi = hi:Max(p)
							end
						end
					end
				elseif d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") or d:IsA("NoCollisionConstraint") then
					table.insert(extra, d.ClassName .. " " .. d:GetFullName())
				end
			end
			check("50 parts", parts == 50, parts)
			check("all Anchored, CanCollide / CanTouch / CanQuery false", #bad == 0, table.concat(bad, ", "))
			check("only Body parts cast shadows", #shadowBad == 0, table.concat(shadowBad, ", "))
			check("no scripts / joints / welds / constraints; every part straight under a vehicle", #extra == 0, table.concat(extra, "; "))
			local nTex = 0
			for _ in textures do
				nTex += 1
			end
			note(("textures used: %d"):format(nTex))
			for _, key in { "Length", "HalfWidth", "Height" } do
				local a = m:GetAttribute(key)
				check(("attribute %s = TrainConfig %s within 0.05"):format(key, tostring(Cfg[key])), typeof(a) == "number" and math.abs(a - Cfg[key]) <= 0.05, a)
			end
			-- the reference frame: x = 0 the centre, y = 0 the rail top, z = 0 the south end, back to -Length
			note(("extent: x %.3f..%.3f, y %.3f..%.3f, z %.3f..%.3f"):format(lo.X, hi.X, lo.Y, hi.Y, lo.Z, hi.Z))
			check("reference frame: south end at z 0", math.abs(hi.Z) <= 0.05, hi.Z)
			check("reference frame: north end at z -Length", math.abs(lo.Z + Cfg.Length) <= 0.05, lo.Z)
			check("reference frame: lowest point at y 0", math.abs(lo.Y) <= 0.05, lo.Y)
			check("reference frame: width within +-HalfWidth", math.max(-lo.X, hi.X) <= Cfg.HalfWidth + 0.05, math.max(-lo.X, hi.X))
			check("reference frame: height within Height", hi.Y <= Cfg.Height + 0.05, hi.Y)
			local vs = {}
			for _, v in m:GetChildren() do
				if v:IsA("Model") then
					table.insert(vs, v)
				end
			end
			check("6 vehicles", #vs == 6, #vs)
			for i = 1, 6 do
				local v = m:FindFirstChild("V" .. i)
				local zMin, zMax = v and v:GetAttribute("ZMin"), v and v:GetAttribute("ZMax")
				check("V" .. i .. " with ZMin / ZMax", v ~= nil and typeof(zMin) == "number" and typeof(zMax) == "number" and zMin < zMax, v and (tostring(zMin) .. " / " .. tostring(zMax)))
				if v then
					local n = 0
					for _, p in v:GetChildren() do
						if p:IsA("BasePart") then
							n += 1
						end
					end
					note(("V%d: %d parts, z %s .. %s"):format(i, n, tostring(zMin), tostring(zMax)))
				end
			end
			local v1, v6 = m:FindFirstChild("V1"), m:FindFirstChild("V6")
			if v1 and v6 then
				check("V1 at the south end (ZMax ~ 0)", math.abs((v1:GetAttribute("ZMax") or 99)) <= 0.05, v1:GetAttribute("ZMax"))
				check("V6 at the north end (ZMin ~ -Length)", math.abs((v6:GetAttribute("ZMin") or 99) + Cfg.Length) <= 0.05, v6:GetAttribute("ZMin"))
			end
		end
	end

	if not (want.draw or want.gates) then
		table.insert(out, 1, ("train_draw_check: %d passed, %d failed"):format(pass, fail))
		return table.concat(out, "\n")
	end

	---------------------------------------------------------------------------------------------------------------
	-- the fake tree: modules loaded by source with a fake script / require / game / workspace
	---------------------------------------------------------------------------------------------------------------
	local DISK = { TrainConfig = "src/Shared/TrainConfig.lua", Train = "src/Shared/Train.lua" }
	local CTRL_PATH = "Controllers/TrainController"
	local CTRL_FILE = "src/Client/Controllers/TrainController.lua"
	local bulkCalls = 0
	local warnings = {}
	local wsProxy = setmetatable({
		BulkMoveTo = function(_, parts, cfs, mode)
			bulkCalls += 1
			return realWS:BulkMoveTo(parts, cfs, mode)
		end,
	}, {
		__index = function(_, k)
			local v = realWS[k]
			if type(v) == "function" then
				return function(_, ...)
					return v(realWS, ...)
				end
			end
			return v
		end,
	})
	local handles, loaded = {}, {}
	local H, loadPath
	local function studioAt(path)
		local inst = RS
		for seg in string.gmatch(string.sub(path, 4), "[^/]+") do
			inst = inst and inst:FindFirstChild(seg)
		end
		return inst
	end
	local function exists(path)
		local rel = string.match(path, "^RS/Shared/(.+)$")
		if rel and DISK[rel] then
			return true
		end
		if string.sub(path, 1, 3) == "RS/" then
			return studioAt(path) ~= nil
		end
		return false -- (Controllers/*: no DriveController / TrafficController in the check)
	end
	H = function(path)
		local h = handles[path]
		if h then
			return h
		end
		h = { Name = string.match(path, "([^/]+)$"), __path = path }
		h.WaitForChild = function(_, name)
			return H(path .. "/" .. name)
		end
		h.FindFirstChild = function(_, name)
			local p = path .. "/" .. name
			return if exists(p) then H(p) else nil
		end
		setmetatable(h, {
			__index = function(_, key)
				if key == "Parent" then
					local p = string.match(path, "^(.+)/[^/]+$")
					return if p then H(p) else nil
				end
				return H(path .. "/" .. key)
			end,
		})
		handles[path] = h
		return h
	end
	local fakePlayers = {} -- (no LocalPlayer in edit mode)
	local fakeGame = setmetatable({
		GetService = function(_, name)
			if name == "ReplicatedStorage" then
				return H("RS")
			elseif name == "Players" then
				return fakePlayers
			elseif name == "Workspace" then
				return wsProxy
			end
			return game:GetService(name)
		end,
	}, {
		__index = function(_, k)
			if k == "ReplicatedStorage" then
				return H("RS")
			elseif k == "Workspace" then
				return wsProxy
			end
			local v = game[k]
			if type(v) == "function" then
				return function(_, ...)
					return v(game, ...)
				end
			end
			return v
		end,
	})
	local function fakeRequire(m)
		if type(m) == "table" and rawget(m, "__path") then
			return loadPath(rawget(m, "__path"))
		end
		error("check: require of " .. (if typeof(m) == "Instance" then m:GetFullName() else tostring(m)) .. " outside the fake tree")
	end
	local function captureWarn(...)
		local t = table.pack(...)
		for i = 1, t.n do
			t[i] = tostring(t[i])
		end
		table.insert(warnings, table.concat(t, " ", 1, t.n))
	end
	loadPath = function(path)
		if loaded[path] ~= nil then
			return loaded[path]
		end
		local name = string.match(path, "([^/]+)$")
		local rel = string.match(path, "^RS/Shared/(.+)$")
		local src
		if path == CTRL_PATH then
			src = get(ROOT .. CTRL_FILE)
		elseif rel and DISK[rel] then
			src = get(ROOT .. DISK[rel])
		else
			local inst = studioAt(path)
			assert(inst and inst:IsA("ModuleScript"), "check: no module at " .. path)
			src = (inst.Source:gsub("\r", ""))
		end
		local fn, err = loadstring(src, name)
		assert(fn, name .. ": " .. tostring(err))
		setfenv(fn, setmetatable({ script = H(path), require = fakeRequire, game = fakeGame, workspace = wsProxy, warn = captureWarn }, { __index = getfenv() }))
		local r = fn()
		loaded[path] = r
		return r
	end

	part = "compile"
	for _, f in { CTRL_FILE, DISK.Train } do
		local fn, err = loadstring(get(ROOT .. f), f)
		check(f .. " compiles", fn ~= nil, err)
	end

	local old = CoreGui:FindFirstChild("TrainDrawCheck")
	if old then
		old:Destroy()
	end
	local temp = Instance.new("Folder")
	temp.Name = "TrainDrawCheck"
	temp.Parent = CoreGui

	local ok, err = pcall(function()
		-- the check's TrainConfig: silent
		local Cfg = loadPath("RS/Shared/TrainConfig")
		for _, key in { "Rumble", "Horn", "Bell" } do
			Cfg.Sound[key].volume = 0
		end
		local Train = loadPath("RS/Shared/Train")
		local X, RAIL_Y, LEN, HEIGHT = Cfg.Track.X, Cfg.Track.RailY, Cfg.Length, Cfg.Height
		local G = Cfg.Gates
		local P = Cfg.Period

		-- the timetable on a real traffic plan (cached)
		local tplan = nil
		if opts.plan ~= false then
			local cache = _G.TrainDrawCheck
			if opts.fresh or not cache or not cache.plan then
				local RN = loadPath("RS/Shared/RoadNetwork")
				local Traffic = loadPath("RS/Shared/Traffic")
				local c0 = os.clock()
				local wire = Traffic.build(RN)
				cache = { plan = Traffic.inflate(RN, wire) }
				_G.TrainDrawCheck = cache
				note(("traffic plan built: %d cars, %.2f s"):format(#cache.plan.cars, os.clock() - c0))
			end
			tplan = cache.plan
		end
		local c0 = os.clock()
		local tt = Train.new(tplan)
		note(("Train.new: %.2f s wall (%s)"):format(os.clock() - c0, if tplan then "real traffic plan" else "no plan"))

		-- the stored model, or a one-part stand-in for the gates when it is missing
		local assets = RS:FindFirstChild("RoadsterAssets")
		local template = assets and assets:FindFirstChild("FreightTrain")
		local standIn = false
		if not template then
			standIn = true
			template = Instance.new("Model")
			template.Name = "FreightTrain"
			local v = Instance.new("Model")
			v.Name = "V1"
			v:SetAttribute("ZMin", -LEN)
			v:SetAttribute("ZMax", 0)
			local p = Instance.new("Part")
			p.Name = "Body"
			p.Anchored = true
			p.Size = Vector3.new(2 * Cfg.HalfWidth, HEIGHT, LEN)
			p.CFrame = CFrame.new(0, HEIGHT / 2, -LEN / 2)
			p.Parent = v
			v.Parent = template
			for _, key in { "Length", "HalfWidth", "Height" } do
				template:SetAttribute(key, Cfg[key])
			end
		end
		-- reference CFrames from the stored model, vehicle by vehicle, in child order
		local refNames, refCFs = {}, {}
		for _, v in template:GetChildren() do
			if v:IsA("Model") then
				for _, p in v:GetChildren() do
					if p:IsA("BasePart") then
						table.insert(refNames, v.Name .. "/" .. p.Name .. "/" .. tostring(p.Size))
						table.insert(refCFs, p.CFrame)
					end
				end
			end
		end

		-- a fresh controller (its own module state) built into its own folder
		local nFresh = 0
		local function fresh()
			nFresh += 1
			loaded[CTRL_PATH] = nil
			local sub = Instance.new("Folder")
			sub.Name = "Run" .. nFresh
			sub.Parent = temp
			local TCo = loadPath(CTRL_PATH)
			TCo.debugParent = sub
			return TCo, sub
		end
		-- the clone's parts in the reference order (the controller's folder must be in the world when asked)
		local function clonedParts(sub)
			local f = sub:FindFirstChild(Cfg.Render.Folder)
			local clone = f and f:FindFirstChildOfClass("Model")
			if not clone then
				return nil, "no clone"
			end
			local list, names = {}, {}
			for _, v in clone:GetChildren() do
				if v:IsA("Model") then
					for _, p in v:GetChildren() do
						if p:IsA("BasePart") then
							table.insert(list, p)
							table.insert(names, v.Name .. "/" .. p.Name .. "/" .. tostring(p.Size))
						end
					end
				end
			end
			if #list ~= #refCFs then
				return nil, #list .. " parts in the clone, " .. #refCFs .. " in the model"
			end
			for i, nm in names do
				if nm ~= refNames[i] then
					return nil, "order differs at " .. i .. ": " .. nm .. " / " .. refNames[i]
				end
			end
			return list
		end
		local function worst(list, z)
			local off = Vector3.new(X, RAIL_Y, z)
			local wp, wr = 0, 0
			for i, p in list do
				local e = refCFs[i] + off
				local a = p.CFrame
				wp = math.max(wp, (a.Position - e.Position).Magnitude)
				wr = math.max(wr, (a.XVector - e.XVector).Magnitude, (a.YVector - e.YVector).Magnitude)
			end
			return wp, wr
		end
		local function nearestDist(p, z)
			local dx = p.X - X
			local dy = p.Y - math.clamp(p.Y, RAIL_Y, RAIL_Y + HEIGHT)
			local dz = p.Z - math.clamp(p.Z, z - LEN, z)
			return math.sqrt(dx * dx + dy * dy + dz * dz)
		end
		local function makeView(cf, fov, aspect)
			local tanV = math.tan(math.rad(fov) / 2)
			local tanH = tanV * aspect
			return { cf = cf, pos = cf.Position, tanH = tanH, tanV = tanV, secH = math.sqrt(1 + tanH * tanH), secV = math.sqrt(1 + tanV * tanV) }
		end
		-- the first southbound trip (even k) from T0
		local k0 = math.ceil((T0 - Cfg.Phase) / P)
		if k0 % 2 ~= 0 then
			k0 += 1
		end

		-----------------------------------------------------------------------------------------------------------
		if want.draw then
			part = "draw"
			if standIn then
				note("no FreightTrain in ReplicatedStorage.RoadsterAssets: drawn with a one-part stand-in")
			end
			local TCo, sub = fresh()
			TCo._build(template)
			TCo._setTimetable(tt)
			local F_NEAR = Vector3.new(X + 80, RAIL_Y + 5, -200)
			local F_FAR = Vector3.new(X + 2000, RAIL_Y + 5, -200)
			local list = nil
			local exact, bulkOne, drawnRight, standStill, folderOut = tally(), tally(), tally(), tally(), tally()
			local prevZ, prevDrawn = nil, false
			local standBulk, nStand, nDrawn = 0, 0, 0
			local tStart = Cfg.Phase + k0 * P
			local frames = math.floor(3 * P / DT)
			for i = 0, frames do
				local now = tStart + i * DT
				local b0 = bulkCalls
				TCo._step(now, F_NEAR, nil)
				local st = TCo.state()
				local z, v = Train.at(tt, now)
				bulkOne.add(bulkCalls - b0 <= 1, ("t+%.3f: %d BulkMoveTo calls"):format(now - tStart, bulkCalls - b0))
				local dist = nearestDist(F_NEAR, z)
				if math.abs(dist - Cfg.Render.Radius) > 1e-6 then
					drawnRight.add(st.drawn == (dist <= Cfg.Render.Radius), ("t+%.3f: drawn %s at %.2f studs"):format(now - tStart, tostring(st.drawn), dist))
				end
				local f = sub:FindFirstChild(Cfg.Render.Folder)
				folderOut.add((f ~= nil) == st.drawn, ("t+%.3f: folder in the world %s, drawn %s"):format(now - tStart, tostring(f ~= nil), tostring(st.drawn)))
				if st.drawn then
					nDrawn += 1
					if not list then
						local l, why = clonedParts(sub)
						check("the clone's parts match the stored model's, in order", l ~= nil, why)
						list = l
					end
					if list then
						local wp, wr = worst(list, z)
						exact.add(wp <= EPS_POS and wr <= EPS_ROT, ("t+%.3f: off by %.5f studs, %.6f rotation"):format(now - tStart, wp, wr))
					end
					if v == 0 and prevZ == z and prevDrawn then
						nStand += 1
						standStill.add(st.moved == 0, ("t+%.3f: %d parts written while standing"):format(now - tStart, st.moved))
						if bulkCalls - b0 > 0 then
							standBulk += 1
						end
					end
				end
				prevZ, prevDrawn = z, st.drawn
				if i % YIELD_EVERY == 0 then
					task.wait()
				end
			end
			exact.report("every part = reference + (X, RailY, z) within 1e-3 on every drawn frame")
			bulkOne.report("at most one BulkMoveTo per frame")
			drawnRight.report("drawn exactly while the nearest point is within Render.Radius")
			folderOut.report("the folder is in the world exactly while drawn")
			standStill.report("0 parts written while it stands in place")
			note(("3 trips: %d frames, %d drawn, %d standing in place (BulkMoveTo on %d of them: gate arms / sound emitters)"):format(frames + 1, nDrawn, nStand, standBulk))
			check("some frames drawn and some standing", nDrawn > 0 and nStand > 0, nDrawn .. " / " .. nStand)

			-- far: nothing written, the folder out of the world
			local far = tally()
			local tf = Cfg.Phase + (k0 + 4) * P + 10
			TCo._step(tf, F_FAR, nil) -- (the frame that takes it out)
			for i = 1, 600 do
				local now = tf + i * DT
				local b0, w0 = bulkCalls, TCo.state().writes
				TCo._step(now, F_FAR, nil)
				local st = TCo.state()
				far.add(bulkCalls == b0 and st.writes == w0 and st.moved == 0 and not st.drawn and sub:FindFirstChild(Cfg.Render.Folder) == nil, ("frame %d: bulk %d, writes %d, moved %d, drawn %s"):format(i, bulkCalls - b0, st.writes - w0, st.moved, tostring(st.drawn)))
			end
			far.report("focus 2,000 studs away: nothing written, folder out of the world")

			-- back near (moving): every vehicle placed on that frame
			local tb = Cfg.Phase + (k0 + 4) * P
			local dep = Train.trip(tt, k0 + 4)
			tb = dep + 20
			local zb = Train.at(tt, tb)
			TCo._step(tb, Vector3.new(X + 80, RAIL_Y + 5, zb - LEN / 2), nil)
			local st = TCo.state()
			check("back near: drawn", st.drawn)
			check("back near: every part written on that frame", st.moved == #refCFs, st.moved)
			if list then
				local wp, wr = worst(list, zb)
				check("back near: every part exact", wp <= EPS_POS and wr <= EPS_ROT, ("%.5f / %.6f"):format(wp, wr))
			end

			-- culling: looking away, nothing moves; looking back, every vehicle is placed that frame
			local dep2, arr2 = Train.trip(tt, k0 + 6)
			local tm, best = dep2, math.huge
			for t = dep2, arr2, 0.05 do
				local z, v = Train.at(tt, t)
				local e = math.abs(z - LEN / 2 + 200)
				if v ~= 0 and e < best then
					tm, best = t, e
				end
			end
			local C = Vector3.new(X + 300, 10, -200)
			local viewAway = makeView(CFrame.lookAt(C, C + Vector3.xAxis), 70, 16 / 9)
			local viewAt = makeView(CFrame.lookAt(C, Vector3.new(X, 8, -200)), 70, 16 / 9)
			TCo._step(tm - 2, C, viewAt)
			local culled = tally()
			for t = tm - 2 + DT, tm - DT, DT do
				TCo._step(t, C, viewAway)
				culled.add(TCo.state().moved == 0, ("t %.3f: %d parts written while out of view"):format(t - tm, TCo.state().moved))
			end
			culled.report("looking away from the train: no part written")
			TCo._step(tm, C, viewAt)
			st = TCo.state()
			check("looking back: every vehicle placed on that frame", st.moved == #refCFs, st.moved)
			if list then
				local wp, wr = worst(list, (Train.at(tt, tm)))
				check("looking back: every part exact", wp <= EPS_POS and wr <= EPS_ROT, ("%.5f / %.6f"):format(wp, wr))
			end

			-- debugDisplace while standing near: the next frame puts every part back
			local _, arrS = Train.trip(tt, k0 + 8)
			local ts = arrS + 2 -- (standing at the south stop)
			local zs, vs = Train.at(tt, ts)
			check("standing at the south stop for the displace test", vs == 0, vs)
			TCo._step(ts, F_NEAR, nil)
			TCo._step(ts + DT, F_NEAR, nil)
			TCo.debugDisplace()
			if list then
				local wp = worst(list, zs)
				check("debugDisplace moved the parts", wp > 0.1, wp)
				TCo._step(ts + 2 * DT, F_NEAR, nil)
				local wp2, wr2 = worst(list, zs)
				check("one step after debugDisplace: every part exact again", wp2 <= EPS_POS and wr2 <= EPS_ROT, ("%.5f / %.6f"):format(wp2, wr2))
			end

			-- Lua time per step
			local function pct(a, q)
				table.sort(a)
				return a[math.max(1, math.ceil(#a * q))] or 0
			end
			local times = {}
			local k = k0 + 10
			local steps = 0
			while #times < 2000 and k < k0 + 16 do
				local d0, a0 = Train.trip(tt, k)
				local t = d0
				while t <= a0 and #times < 2000 do
					local z, v = Train.at(tt, t)
					local camAt = F_NEAR + Vector3.new(0, 5, 0)
					local view = makeView(CFrame.lookAt(camAt, Vector3.new(X, 8, F_NEAR.Z)), 70, 16 / 9)
					local c = os.clock()
					TCo._step(t, F_NEAR, view)
					local dt = os.clock() - c
					if v ~= 0 and TCo.state().drawn then
						table.insert(times, dt)
					end
					t += DT
					steps += 1
					if steps % YIELD_EVERY == 0 then
						task.wait()
					end
				end
				k += 1
			end
			local sum = 0
			for _, x in times do
				sum += x
			end
			note(("Lua time per step, near and moving: %d frames, mean %.4f ms, p99 %.4f ms"):format(#times, 1000 * sum / math.max(1, #times), 1000 * pct(times, 0.99)))
			check("2,000 moving frames near measured", #times >= 2000, #times)
			local ftimes = {}
			for i = 1, 2000 do
				local t = tf + 20 + i * DT
				local c = os.clock()
				TCo._step(t, F_FAR, nil)
				table.insert(ftimes, os.clock() - c)
			end
			sum = 0
			for _, x in ftimes do
				sum += x
			end
			note(("Lua time per step, far: 2000 frames, mean %.4f ms, p99 %.4f ms"):format(1000 * sum / 2000, 1000 * pct(ftimes, 0.99)))
		end

		-----------------------------------------------------------------------------------------------------------
		if want.gates then
			part = "gates"
			local TCo, sub = fresh()
			-- the map's posts and lamps as escapes.lua lays them, each lamp with its own look
			local lampsF = Instance.new("Folder")
			lampsF.Name = "RailCrossings"
			lampsF.Parent = sub
			local lamps = {} -- { part, site, s, pair, color, material }
			for si, c in G.Sites do
				for _, s in { -1, 1 } do
					local px, pz = X + s * G.PostOut, c.z + s * (c.w / 2 + G.PostBack)
					local post = Instance.new("Part")
					post.Name = "Post"
					post.Anchored = true
					post.Size = Vector3.new(1.2, 10, 1.2)
					post.CFrame = CFrame.new(px, 5, pz)
					post.Parent = lampsF
					for pair, dx in { -1.4, 1.4 } do
						local l = Instance.new("Part")
						l.Name = "Lamp"
						l.Shape = Enum.PartType.Ball
						l.Anchored = true
						l.Size = Vector3.new(1.4, 1.4, 1.4)
						l.CFrame = CFrame.new(px + dx, G.LampY, pz)
						l.Color = Color3.fromRGB(150 + si * 20, 20 + pair * 10, 10 + (s + 1) * 20)
						l.Material = if pair == 1 then Enum.Material.Neon else Enum.Material.Glass
						l.Parent = lampsF
						table.insert(lamps, { part = l, site = si, s = s, pair = pair, color = l.Color, material = l.Material })
					end
				end
			end
			TCo.debugLampRoot = lampsF
			TCo._build(template)
			TCo._setTimetable(tt)
			local gf = sub:FindFirstChild("LocalTrainGates")
			check("LocalTrainGates folder made", gf ~= nil)
			local arms = {}
			if gf then
				for _, a in gf:GetChildren() do
					if a:IsA("BasePart") and a:GetAttribute("Site") ~= nil then
						table.insert(arms, a)
					end
				end
			end
			-- what a frame changed, read from the parts themselves (property signals are deferred in this Studio: they
			-- would only fire at the next yield, so values are compared instead)
			local function snap()
				local s = {}
				for i, a in arms do
					s["c" .. i] = a.CFrame
					s["t" .. i] = a.Transparency
				end
				for i, l in lamps do
					s["l" .. i] = l.part
					s["k" .. i] = l.part.Color
					s["m" .. i] = l.part.Material
				end
				return s
			end
			local function changed(a, b)
				for key, v in a do
					if b[key] ~= v then
						return key
					end
				end
				return nil
			end
			check("six arms", #arms == 6, #arms)
			local propsOk = true
			for _, a in arms do
				if not a.Anchored or a.CanCollide or a.CanTouch or a.CanQuery or a.CastShadow or a.Material ~= Enum.Material.SmoothPlastic then
					propsOk = false
				end
			end
			check("arms: Anchored, no collision / touch / query, no shadow, SmoothPlastic", propsOk)
			local function siteOf(z)
				for i, c in G.Sites do
					if c.z == z then
						return i, c
					end
				end
				return nil
			end
			-- an arm's pose against its own geometry (computed here, not by the controller)
			local function armErr(a, arm)
				local si, c = siteOf(a:GetAttribute("Site"))
				local s = a:GetAttribute("Side")
				if not si then
					return math.huge
				end
				local hinge = Vector3.new(X + s * G.PostOut, G.ArmY, c.z + s * (c.w / 2 + G.PostBack))
				local L = c.w / 2 + G.ArmOver
				local th = math.rad(G.UpAngle) * (1 - arm)
				local u = Vector3.new(0, math.sin(th), -s * math.cos(th))
				local centre = hinge + u * (L / 2)
				local e = (a.Position - centre).Magnitude
				local par = 1 - math.abs(a.CFrame.LookVector:Dot(u))
				local size = (a.Size - Vector3.new(G.ArmSize[1], G.ArmSize[2], L)).Magnitude
				-- down: the tip toward the road's centre line; never below the hinge
				local tip = hinge + u * L
				local side = if arm >= 1 then (tip.Z - hinge.Z) * s < 0 else true
				return math.max(e, par * 1000, size) + (if side and tip.Y >= G.ArmY - 1e-6 then 0 else 1000)
			end
			local function armsOf(si)
				local list = {}
				for _, a in arms do
					if a:GetAttribute("Site") == G.Sites[si].z then
						table.insert(list, a)
					end
				end
				return list
			end
			local FG = Vector3.new(X + 60, RAIL_Y + 5, 15) -- (125 from both crossings on the run; the Desert road's out of range)
			local SITE = siteOf(-110)
			check("crossing z -110 among Gates.Sites", SITE ~= nil)
			local k = k0 + 2
			local dep, arr, dir = Train.trip(tt, k)
			check("trip " .. k .. " runs south", dir == 1, dir)
			local tIn, tOut = Train.window(tt, k, -110, 36)
			note(("trip %d: departs t0+%.2f, arrives +%.2f; crossing -110: tIn +%.2f, tOut +%.2f"):format(k, dep - T0, arr - T0, tIn - T0, tOut - T0))

			-- idle: standing at the north stop, 10 s: arms up, lamps as they were, nothing written
			local idleArms, idleLamps, quiet = tally(), tally(), tally()
			local t = dep - 12
			TCo._step(t, FG, nil)
			for i = 1, 600 do
				t = dep - 12 + i * DT
				local b0, w0, s0 = bulkCalls, TCo.state().writes, snap()
				TCo._step(t, FG, nil)
				local st = TCo.state()
				for si in G.Sites do
					if st.arms[si] ~= 0 or st.warning[si] then
						idleArms.add(false, ("site %d: arm %s warning %s"):format(si, tostring(st.arms[si]), tostring(st.warning[si])))
					end
				end
				local worstArm = 0
				for _, a in arms do
					worstArm = math.max(worstArm, armErr(a, 0))
				end
				idleArms.add(worstArm <= EPS_POS, ("arm pose off by %.5f"):format(worstArm))
				local lampBad = nil
				for _, l in lamps do
					if l.part.Color ~= l.color or l.part.Material ~= l.material then
						lampBad = l.part:GetFullName()
					end
				end
				idleLamps.add(lampBad == nil, lampBad)
				local ch = changed(s0, snap())
				quiet.add(bulkCalls == b0 and st.writes == w0 and ch == nil, ("frame %d: bulk %d, writes %d, changed %s"):format(i, bulkCalls - b0, st.writes - w0, tostring(ch)))
				if i % YIELD_EVERY == 0 then
					task.wait()
				end
			end
			idleArms.report("idle: every arm up (UpAngle, about the X axis, tip over its own side)")
			idleLamps.report("idle: every lamp as it was")
			quiet.report("idle: no write, no BulkMoveTo, no arm / lamp property changed on frames where nothing changed")

			-- the pass over crossing -110
			local gateRight, downAll, flash, quiet2 = tally(), tally(), tally(), tally()
			local tA, tB = tIn - G.Warn - 2, tOut + G.ClearAfter + G.ArmTime + 2
			local prev = nil -- { z, gates per in-range site, phase }
			local nQuiet = 0
			local streamed = false
			local held = nil -- a lamp taken out of the world during the warning, brought back after it
			local i = 0
			t = tA
			while t <= tB do
				-- streaming: one lamp re-created mid-warning, another out of the world until the warning is over
				if not streamed and t >= tIn - 1 then
					streamed = true
					for _, l in lamps do
						if l.site == SITE and l.s == -1 and l.pair == 1 then
							l.part:Destroy()
							local n = Instance.new("Part")
							n.Name = "Lamp"
							n.Shape = Enum.PartType.Ball
							n.Anchored = true
							n.Size = Vector3.new(1.4, 1.4, 1.4)
							n.CFrame = CFrame.new(X - G.PostOut - 1.4, G.LampY, -110 - (36 / 2 + G.PostBack))
							n.Color = l.color
							n.Material = l.material
							n.Parent = lampsF
							l.part = n
						elseif l.site == SITE and l.s == 1 and l.pair == 2 then
							held = l
							l.part.Parent = nil
						end
					end
					task.wait() -- (DescendantAdded is deferred: let the controller's handler run, as a live frame would)
					prev = nil -- (this frame is not a quiet one: lamps came and went)
				end
				local b0, w0, s0 = bulkCalls, TCo.state().writes, snap()
				TCo._step(t, FG, nil)
				local st = TCo.state()
				local warn1, arm1 = Train.gate(tt, t, -110, 36)
				gateRight.add(st.warning[SITE] == warn1 and st.arms[SITE] == arm1, ("t-tIn %.3f: state %s / %s, Train.gate %s / %s"):format(t - tIn, tostring(st.warning[SITE]), tostring(st.arms[SITE]), tostring(warn1), tostring(arm1)))
				if t >= tIn and t <= tOut then
					local e = 0
					for _, a in armsOf(SITE) do
						e = math.max(e, armErr(a, 1))
					end
					downAll.add(st.arms[SITE] == 1 and e <= EPS_POS, ("t-tIn %.3f: arm %s, pose off %.5f"):format(t - tIn, tostring(st.arms[SITE]), e))
				end
				if warn1 then
					local ph = math.floor(t / G.Flash) % 2
					local bad = nil
					for _, l in lamps do
						if l.site == SITE and l.part.Parent then
							local lit = (l.pair == 1) == (ph == 0)
							local wantColor = Color3.fromRGB(table.unpack(if lit then G.LampLit else G.LampDark))
							local wantMat = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
							if l.part.Color ~= wantColor or l.part.Material ~= wantMat then
								bad = ("pair %d side %d: %s %s"):format(l.pair, l.s, tostring(l.part.Color), tostring(l.part.Material))
							end
						end
					end
					flash.add(bad == nil, ("t-tIn %.3f: %s"):format(t - tIn, tostring(bad)))
				end
				-- nothing changed since the last frame: no write
				local z = Train.at(tt, t)
				local cur = { z = z, ph = math.floor(t / G.Flash) % 2 }
				for si, c in G.Sites do
					local dx, dz = FG.X - X, FG.Z - c.z
					if dx * dx + dz * dz <= G.Range * G.Range then
						local w, a = false, 0
						if c.z - c.w / 2 - G.Edge < Cfg.Track.SouthStop and c.z + c.w / 2 + G.Edge > Cfg.Track.NorthStop then
							w, a = Train.gate(tt, t, c.z, c.w)
						end
						cur[si] = { w, a }
					end
				end
				if prev and prev.z == cur.z then
					local same = true
					for si in G.Sites do
						local p, q = prev[si], cur[si]
						if (p == nil) ~= (q == nil) or (p and (p[1] ~= q[1] or p[2] ~= q[2] or (q[1] and prev.ph ~= cur.ph))) then
							same = false
						end
					end
					if same then
						nQuiet += 1
						local ch = changed(s0, snap())
						quiet2.add(bulkCalls == b0 and st.writes == w0 and ch == nil, ("t-tIn %.3f: bulk %d, writes %d, changed %s"):format(t - tIn, bulkCalls - b0, st.writes - w0, tostring(ch)))
					end
				end
				prev = cur
				i += 1
				if i % YIELD_EVERY == 0 then
					task.wait()
				end
				t = tA + i * DT
			end
			gateRight.report("the state follows Train.gate for crossing -110")
			downAll.report("both arms down (level along Z toward the centre line) for the whole time the train is over the road")
			flash.report("while warning: the two lamps of each post alternate every Flash s, LampLit + Neon / LampDark + SmoothPlastic")
			quiet2.report(("during the pass, on frames where nothing changed (%d)"):format(nQuiet))
			-- the held lamp comes back after the warning (as streaming would bring the same instance back)
			if held then
				held.part.Parent = lampsF
				task.wait() -- (the deferred DescendantAdded: the controller puts its look back)
			end
			TCo._step(t + DT, FG, nil)
			local st = TCo.state()
			check("after the pass: not warning", st.warning[SITE] == false)
			check("after the pass: arm 0", st.arms[SITE] == 0, st.arms[SITE])
			local e = 0
			for _, a in armsOf(SITE) do
				e = math.max(e, armErr(a, 0))
			end
			check("after the pass: both arms up", e <= EPS_POS, e)
			local restored, bad = 0, {}
			for _, l in lamps do
				if l.part.Color == l.color and l.part.Material == l.material then
					restored += 1
				else
					table.insert(bad, ("site %d side %d pair %d: %s %s, was %s %s"):format(l.site, l.s, l.pair, tostring(l.part.Color), tostring(l.part.Material), tostring(l.color), tostring(l.material)))
				end
			end
			check(("every lamp back to its exact Color / Material (%d / %d; one re-created mid-warning, one out of the world until after)"):format(restored, #lamps), #bad == 0, table.concat(bad, "; "))
			-- the Desert road's arms never come down
			local desert = nil
			for si, c in G.Sites do
				if c.z == 800 then
					desert = si
				end
			end
			if desert then
				local e2 = 0
				for _, a in armsOf(desert) do
					e2 = math.max(e2, armErr(a, 0))
				end
				check("the Desert road's arms are up", e2 <= EPS_POS, e2)
			end
		end
	end)
	part = "cleanup"
	if not ok then
		check("the run finished without an error", false, err)
	end
	temp:Destroy()
	local strays = {}
	for _, name in { cfgFn().Render.Folder, "LocalTrainGates", "TrainDrawCheck" } do
		if realWS:FindFirstChild(name) then
			table.insert(strays, "workspace." .. name)
		end
	end
	if CoreGui:FindFirstChild("TrainDrawCheck") then
		table.insert(strays, "CoreGui.TrainDrawCheck")
	end
	check("cleaned up: CoreGui.TrainDrawCheck destroyed, nothing in the workspace", #strays == 0, table.concat(strays, ", "))
	note("cleaned up: everything the check made was under CoreGui.TrainDrawCheck and is destroyed (the traffic plan stays cached in _G.TrainDrawCheck)")
	for _, w in warnings do
		note("warn: " .. w)
	end
	table.insert(out, 1, ("train_draw_check: %d passed, %d failed"):format(pass, fail))
	return table.concat(out, "\n")
end
