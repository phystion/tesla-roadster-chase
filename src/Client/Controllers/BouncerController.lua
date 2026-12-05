--!strict
-- BouncerController (V5 2026-11-28, design reports/V5_design.md B15, sounds reports/V5_sounds.md; job D): THE BOUNCY CASTLE
-- SEEN ON EVERY CLIENT. The castle (workspace.Map.MXLand.Skydive2.Bouncer: one textured mesh, its PrimaryPart) squashes and
-- booms when a car is kicked off it:
--   * the driver's own client at the kick (Controllers/RaceFeatureController calls BouncerController.kicked(zone));
--   * every other client when a car of workspace.Cars within SkydiveConfig.Bounce.SeeNear studs of the castle's front climbs
--     at SeeRise studs/s or more. Looked at SEE_EVERY s while a car is within NEAR studs of it; otherwise only which cars are
--     near is read, every FAR_EVERY s. Once per castle per Bounce.Again s.
--   * THE SQUASH is the film's own curve (Shared/SkydiveIntro.squashAt, the films' builder's), its press-in sped up: s' = 3 s up
--     to the film's deepest moment (SquashDeep), then s' = deep + (s - deep / 3); applied as the film does (the mesh's local
--     Size along its up axis x k, across x w, its bottom kept) and PUT BACK EXACTLY (the Size and CFrame read before) when it is
--     over. Never while this client's own film is up (Controllers/SkydiveIntroController.active() or the attribute SkyIntro):
--     the film poses the castle then; a squash under way is put back at once.
--   * Sounds (Shared/SkySfx; a row with id 0 plays nothing): castleBoing at the castle, castleAir PUFF_AFTER s later, whooshUp
--     at the car (for another player's car; the driver's own client plays its own at the kick).
-- Nothing is made per frame; nothing replicates; the castle stays solid (its collision parts are never touched).
-- API: BouncerController.kicked(zone: BasePart?)    (RaceFeatureController, the driver's own client)
--      BouncerController.debugState() -> { squashing, k, w, near }
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SkydiveConfig: any = require(Shared:WaitForChild("SkydiveConfig"))
local SkySfx = require(Shared:WaitForChild("SkySfx"))

local BouncerController = {}
local player = Players.LocalPlayer
local V3 = Vector3.new

local BC: any = SkydiveConfig.Bounce or {}
local FACE: Vector3 = if typeof(BC.Centre) == "Vector3" then BC.Centre else V3(2000, 425.4, 5361.2)
local SEE_NEAR = tonumber(BC.SeeNear) or 45
local SEE_RISE = tonumber(BC.SeeRise) or 150
local AGAIN = tonumber(BC.Again) or 1.5
local NEAR = 120 -- studs: within this of the castle's front a car is looked at SEE_EVERY s
local SEE_EVERY = 0.1
local FAR_EVERY = 0.5
local PUFF_AFTER = 0.35
local SPEED_UP = 3 -- the press-in's speed-up (design B15)
local DEEP_DEFAULT = 0.32 -- s: the film's deepest moment when SkydiveIntro has no N.SquashDeep to read
local LENGTH = 2.4 -- s of film curve after which the castle is put back (the curve is still by then)

local introMod: any = nil -- Shared/SkydiveIntro (squashAt)
local filmMod: any = nil -- Controllers/SkydiveIntroController (active)
local castle: { part: BasePart, size: Vector3, cf: CFrame, up: number }? = nil
local squashT0: number? = nil
local lastAt = -math.huge
local nearCars = false
local seeAt, farAt = 0, 0
local lastY: { [Model]: number } = {}
local warned: { [string]: boolean } = {}
local dbg = { squashing = false, k = 1, w = 1, near = false }

local function warnOnce(key: string, ...: any)
	if not warned[key] then
		warned[key] = true
		warn("[BouncerController]", ...)
	end
end

local function intro(): any
	if introMod == nil then
		local ok, m = pcall(function()
			return require(Shared:WaitForChild("SkydiveIntro", 5) :: any)
		end)
		introMod = if ok and type(m) == "table" then m else false
	end
	return introMod or nil
end

local function filmUp(): boolean
	if player:GetAttribute("SkyIntro") ~= nil then
		return true
	end
	if filmMod == nil then
		local m = script.Parent and script.Parent:FindFirstChild("SkydiveIntroController")
		local ok, mod = pcall(function(): any
			return if m then require(m :: any) else nil
		end)
		filmMod = if ok and type(mod) == "table" then mod else false
	end
	if filmMod and type(filmMod.active) == "function" then
		local ok, on = pcall(filmMod.active)
		return ok and on == true
	end
	return false
end

-- the castle's mesh (the map's own, Persistent); its rest Size / CFrame read only while it is NOT squashed by anyone
local function findCastle(): BasePart?
	local c = castle
	if c and c.part.Parent then
		return c.part
	end
	castle = nil
	local map = workspace:FindFirstChild("Map")
	local land = map and map:FindFirstChild("MXLand")
	local sky = land and land:FindFirstChild("Skydive2")
	local b = sky and sky:FindFirstChild("Bouncer")
	local mesh = b and b:IsA("Model") and b.PrimaryPart
	if not mesh then
		return nil
	end
	return mesh
end

local function capture(mesh: BasePart)
	local cf = mesh.CFrame
	local axes = { cf.XVector, cf.YVector, cf.ZVector }
	local upAxis, best = 2, -1
	for i, a in axes do
		if math.abs(a.Y) > best then
			upAxis, best = i, math.abs(a.Y)
		end
	end
	castle = { part = mesh, size = mesh.Size, cf = cf, up = upAxis }
end

local function putBack()
	local c = castle
	if c and squashT0 ~= nil and c.part.Parent then
		c.part.Size = c.size
		c.part.CFrame = c.cf
	end
	squashT0 = nil
	dbg.squashing, dbg.k, dbg.w = false, 1, 1
end

-- the film's curve at s seconds since the contact, its press-in sped up
local function curve(s: number): (number, number)
	local I = intro()
	if not I or type(I.squashAt) ~= "function" then
		warnOnce("curve", "Shared/SkydiveIntro.squashAt is missing: the castle does not squash")
		return 1, 1
	end
	local N = I.N
	local deep = (type(N) == "table" and tonumber(N.SquashDeep)) or DEEP_DEFAULT
	local s2 = if s < deep / SPEED_UP then s * SPEED_UP else deep + (s - deep / SPEED_UP)
	local ok, k, w = pcall(I.squashAt, s2)
	if not ok or type(k) ~= "number" or type(w) ~= "number" then
		return 1, 1
	end
	return k, w
end

-- a bounce seen: the squash and the sounds (once per castle per AGAIN s)
local function bounce(car: BasePart?)
	local now = os.clock()
	if now - lastAt < AGAIN then
		return
	end
	lastAt = now
	local mesh = findCastle()
	local at: any = if mesh then mesh else FACE
	SkySfx.play("castleBoing", at)
	task.delay(PUFF_AFTER, function()
		SkySfx.play("castleAir", at)
	end)
	if car and car.Parent then
		SkySfx.play("whooshUp", car)
	end
	if not mesh or filmUp() then
		return
	end
	if squashT0 == nil then
		capture(mesh)
	end
	squashT0 = now
end

function BouncerController.kicked(_zone: BasePart?)
	bounce(nil) -- (the driver's own whooshUp is RaceFeatureController's)
end

local function frame()
	local t0 = squashT0
	if t0 == nil then
		return
	end
	local c = castle
	if not c or not c.part.Parent then
		squashT0 = nil
		castle = nil
		return
	end
	if filmUp() then
		putBack()
		return
	end
	local s = os.clock() - t0
	local k, w = curve(s)
	if s > LENGTH or (s > 0.5 and k == 1 and w == 1) then
		putBack()
		return
	end
	local sz = c.size
	local x, y, z = sz.X * w, sz.Y * w, sz.Z * w
	local base = if c.up == 1 then sz.X elseif c.up == 2 then sz.Y else sz.Z
	if c.up == 1 then
		x = base * k
	elseif c.up == 2 then
		y = base * k
	else
		z = base * k
	end
	c.part.Size = V3(x, y, z)
	-- the bottom stays: the centre down by what the height lost, along the world's up
	c.part.CFrame = c.cf - V3(0, (1 - k) * base / 2, 0)
	dbg.squashing, dbg.k, dbg.w = true, k, w
end

-- other players' cars: which are near (every FAR_EVERY s), and the near ones' climb (every SEE_EVERY s)
local function watch()
	local now = os.clock()
	local cars = workspace:FindFirstChild("Cars")
	if not cars then
		return
	end
	if not nearCars then
		if now < farAt then
			return
		end
		farAt = now + FAR_EVERY
	elseif now < seeAt then
		return
	end
	seeAt = now + SEE_EVERY
	local any = false
	for _, m in cars:GetChildren() do
		local ch = m:IsA("Model") and m.PrimaryPart
		if ch then
			local p = ch.Position
			local d = (p - FACE).Magnitude
			if d <= NEAR then
				any = true
				local was = lastY[m]
				lastY[m] = p.Y
				local rise = ch.AssemblyLinearVelocity.Y
				-- (a measured climb too: a far client's car may report no velocity)
				if was then
					rise = math.max(rise, (p.Y - was) / SEE_EVERY)
				end
				if d <= SEE_NEAR + 30 and rise >= SEE_RISE and (V3(p.X, FACE.Y, p.Z) - FACE).Magnitude <= SEE_NEAR + 20 then
					bounce(ch)
				end
			elseif lastY[m] then
				lastY[m] = nil
			end
		end
	end
	if not any and next(lastY) ~= nil then
		table.clear(lastY)
	end
	nearCars = any
	dbg.near = any
end

function BouncerController.debugState(): any
	return dbg
end

-- (code checks) the squash's curve and the watch step by hand
BouncerController._test = { curve = curve, frame = frame, watch = watch, bounce = bounce, putBack = putBack }

function BouncerController:Init() end

function BouncerController:Start()
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(frame)
		if not ok then
			warnOnce("frame", err)
			pcall(putBack)
		end
		local ok2, err2 = pcall(watch)
		if not ok2 then
			warnOnce("watch", err2)
		end
	end)
end

return BouncerController
