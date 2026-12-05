--!strict
-- MenuController: the client app flow. 2026-10-21 (user: "lets actually have a menu for this
-- game and clean loading screens"; reverses 10-20's "no menu anymore"): the join goes
-- loading screen (ReplicatedFirst/LoadingScreen) -> main menu (PLAY / GARAGE / SHOP /
-- SETTINGS) over the lobby scene, ONE line in Shared/ShowcaseConfig (LobbyScene): "Showcase"
-- (2026-10-23, user: "make it so the tesla roadster with the wing is in a parking lot with it
-- being bright and add camera cuts like referenced video"): Shared/LobbyShowcase, your Roadster
-- parked in a lot under DayNightController's bright "Lobby" override, hard cuts about every 2 s;
-- or "Chase" (user, 10-23: "we may eventually change back to what we have now"): a looping
-- chase, your Roadster with your avatar at the wheel fleeing the AI
-- police on the ring highway (Cinematic.MenuChase; user: "instead of being in a garage have
-- animation of player model in a car the tesla roadster running from the police"; the
-- showroom is the fallback when the map is missing) -> PLAY fades into the world, where the server already put your
-- character next to your car at the Home lot. The HUD's MENU button / M returns here (not in
-- a NORMAL / HARD chase: the chase would have to end, and leaving never skips the fine).
-- GARAGE / SHOP from the menu open the shop panel over the showroom; their BACK returns to
-- the menu. While the menu is up the character's controls are off and the camera is the
-- showroom's. Shared/Cinematic stays dormant.
-- It publishes the LocalPlayer attribute "ClientMode" so the cameras, input and HUD know who
-- is in charge:
--   "Driving"  my character sits in my own car's DriverSeat (DriveController / CameraController)
--   "OnFoot"   anywhere else in the world: walking, a passenger, cuffed, jailed (the normal
--              Roblox character controls and camera; OnFootController)
--   "Garage"   the upgrade-shop screen (this controller owns the camera)
--   "Menu"     the main menu (this controller owns the camera); LocalPlayer attribute
--              MenuReady = true once the first screen (the menu, or the world for the Direct arm
--              below) is up and loaded (the loading screen fades out then; firstScreen)
-- Upgrade shops: driving onto a GarageZone pad with no wanted level opens the garage; its
-- BACK puts the car back on the pad with the driver in it.
-- Join-flow A/B test (2026-10-28, Shared/IntroTest, a Creator Hub Experiment): a player in the "Direct"
-- arm gets the loading screen straight into the world (no menu, no premiere); "Intro" keeps the flow above.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Visuals = require(Shared.Visuals)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local MenuController = {}

local UI: any = nil
local Showroom: any = nil
local showroom: any = nil
local profile: any = Config.newProfile()
local inGarage = false
local garageView = "Exterior"
local preview: { category: string, id: string, pass: string? }? = nil
local waitingSpawn = 0
local clock = 0
local camCF: CFrame? = nil
local camFov = 50
local shopArmed = false -- re-armed once the car has left every GarageZone
local shopNoticeAt = 0
local enterAt = 0
local inMenu = false
local chase: any = nil -- the lobby scene: LobbyShowcase or Cinematic.MenuChase (ShowcaseConfig.LobbyScene)
local chaseKind: string? = nil -- "Showcase" | "Chase": which one `chase` is
local chaseOk = false
local menuToken = 0 -- bumps on every screen change: a menu still building after PLAY is dropped
local inIntro = false -- the first PLAY's premiere cinematic (Shared/Cinematic) owns the camera
local garageFrom = "zone" -- "zone" (a GarageZone pad: BACK respawns on the pad) | "menu"

local function call(target: any, name: string, ...: any): any
	if type(target) ~= "table" or type(target[name]) ~= "function" then
		return nil
	end
	local ok, result = pcall(target[name], ...)
	if not ok then
		warn("[MenuController]", name, result)
		return nil
	end
	return result
end

local function method(target: any, name: string, ...: any): any
	return call(target, name, target, ...)
end

local function myCar(): Model?
	local cars = workspace:FindFirstChild("Cars")
	local car = cars and cars:FindFirstChild("Roadster_" .. player.UserId)
	return if car and car:IsA("Model") then car else nil
end

-- Am I sitting in my own car's driver seat?
local function driving(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not seat or seat.Name ~= "DriverSeat" then
		return false
	end
	local car = myCar()
	return car ~= nil and seat:IsDescendantOf(car)
end

local function worldMode(): string
	return if driving() then "Driving" else "OnFoot"
end

local function setMode(newMode: string)
	if player:GetAttribute("ClientMode") ~= newMode then
		player:SetAttribute("ClientMode", newMode)
	end
end

local function equippedWithPreview()
	local equipped = table.clone(profile.equipped or {})
	if preview then
		equipped[preview.category] = preview.id
		-- a picked game pass (Garage:pick's third value): the turntable car wears its whole set
		-- (ROADSTER AURORA: paint, rims, tint, glow, jets, trail, cabin; 2026-10-24)
		if preview.pass then
			for _, row in Config.SlotOrder do
				for _, it in Config.Cosmetics[row] or {} do
					if it.pass == preview.pass then
						equipped[row] = it.id
					end
				end
			end
		end
	end
	return equipped
end

-- The JETS view's turntable car flies with the world's FLY jets (2026-10-27, user: "if you update
-- anything make sure you update shop and garage too"): ExhaustFxController.display draws them on
-- it while the view is open (the showroom lifts the car, setExternalJets).
local exhaustFx: any = nil
local showroomJet: string? = nil
local jetsCar: Model? = nil
local jetsId: string? = nil
local function showroomJets(on: boolean)
	local car = if on and showroom then method(showroom, "car") else nil
	if car == jetsCar and (car == nil or showroomJet == jetsId) then
		return
	end
	jetsCar, jetsId = car, showroomJet
	call(exhaustFx, "display", car, showroomJet)
end

local function refreshShowroomCar()
	-- COPS RP (local copy only): a cop's turntable car is the police car they drive (Showroom:setCop)
	method(showroom, "setCop", player:GetAttribute("Role") == "Cop")
	-- Config.lookAttributes: Wing becomes its shape ("Track"), the other shop slots
	-- (rims, tint, glow, trail, wing finish) go to CosmeticFxController
	local attrs = Config.lookAttributes(equippedWithPreview())
	method(showroom, "applyLook", attrs)
	showroomJet = attrs.BoostColor
	local fx = script.Parent:FindFirstChild("CosmeticFxController")
	local car = showroom and method(showroom, "car")
	if fx and car then
		local ok, mod = pcall(require, fx :: any)
		if ok and type(mod) == "table" and mod.applyTo then
			pcall(mod.applyTo, car, attrs)
		end
	end
	-- display loops only for the item PICKED in the menu (`preview`), never for what is merely
	-- equipped (user 2026-10-24: "wing should only go up and down if selected in the menu. not if
	-- equipped", "butterfly doors need to go up when selected in menu"): a picked Doors item
	-- (Butterfly or Gull-Wing) opens and closes its doors in a loop on the turntable, a picked Wing
	-- item pops the wing in and out; another pick, a tab change or leaving the garage stops them
	local doors = if preview ~= nil and preview.category == "Doors" then preview.id else nil
	method(showroom, "setDoorLoop", doors)
	method(showroom, "setWingLoop", preview ~= nil and preview.category == "Wing" and preview.id ~= "None")
	-- (the engine sound is no longer a state of the pick: a click on an engine card revs it once,
	-- Garage "engineRev" -> Showroom:revEngine; 2026-10-31)
end

-- tells the shop's 2D views (UI/ItemVisual) which item is picked, so their door loops follow too
local itemVisual: any = nil
local function setPicked(category: string?, id: string?)
	if itemVisual == nil then
		local ui = script.Parent.Parent:FindFirstChild("UI")
		local m = ui and ui:FindFirstChild("ItemVisual")
		local ok, mod = pcall(function()
			return require(m :: any)
		end)
		itemVisual = if ok and type(mod) == "table" then mod else false
	end
	if itemVisual and itemVisual.setPicked then
		itemVisual.setPicked(category, id)
	end
end

local stopChase: () -> () -- defined with the menu chase below (showWorld uses it)

-- Garage turntable (user: "should be able to click and spin car in garage", then "in lobby
-- just move car not all of the camera"): dragging on the 3D area (mouse or touch; presses on
-- the panel belong to the GUI) or the gamepad's right stick turns the CAR on the showroom's
-- turntable; the camera never moves. Letting go keeps the spin (the turntable's own velocity
-- eases back to its slow idle turn); framed views (wing, jets, cabin) spring back to their
-- angle as before.
local spin = { dragging = nil :: InputObject?, last = nil :: Vector2?, stick = 0, tilt = 0, stickY = 0 }
local SPIN = { RadPerPixel = 0.0085, StickSpeed = 2.2 }
-- Camera tilt (user: "in garage when spinning car make it so you can move camera up and down a
-- little", then "overall make the camera angle a little more top down"): every garage view is
-- orbited about the point it frames, pitched Base down (the new default), and the drag's vertical
-- part / the right stick's Y add a tilt clamped to +-Max around it. Kept while in the garage,
-- reset on entering it; the eye never goes below Floor studs over the showroom floor.
-- ShiftX (user: "in garage move the car display a little more right too"): every view turned
-- so what it frames sits this fraction of the screen width further right (any aspect / FOV)
local TILT = { Base = math.rad(7), Max = math.rad(11), RadPerPixel = 0.0032, StickSpeed = 0.7, Floor = 1.2, ShiftX = 0.065 }

local function spinReset()
	spin.dragging, spin.last, spin.stick = nil, nil, 0
	spin.tilt, spin.stickY = 0, 0
end
-- tests: MenuController.garageTilt (the numbers; Base = 0 shows the old default) / .garageSpin
MenuController.garageTilt = TILT
MenuController.garageSpin = spin

local function bindSpinInput()
	local UIS = game:GetService("UserInputService")
	UIS.InputBegan:Connect(function(input, processed)
		if not inGarage or processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			spin.dragging = input
			spin.last = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UIS.InputChanged:Connect(function(input)
		if not inGarage or not showroom then
			return
		end
		local d = spin.dragging
		if d and (input == d or (input.UserInputType == Enum.UserInputType.MouseMovement and d.UserInputType == Enum.UserInputType.MouseButton1)) then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			local delta = p - (spin.last or p)
			local dx = delta.X
			spin.last = p
			showroom.tableAngle += dx*SPIN.RadPerPixel
			showroom.tableVel = dx*SPIN.RadPerPixel*60 -- the release keeps this spin, easing out
			-- the vertical part tilts the camera a little (drag down = look more from above)
			spin.tilt = math.clamp(spin.tilt + delta.Y*TILT.RadPerPixel, -TILT.Max, TILT.Max)
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			spin.stick = if math.abs(input.Position.X) > 0.15 then input.Position.X else 0
			spin.stickY = if math.abs(input.Position.Y) > 0.15 then input.Position.Y else 0
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if input == spin.dragging or (spin.dragging and input.UserInputType == Enum.UserInputType.MouseButton1 and spin.dragging.UserInputType == Enum.UserInputType.MouseButton1) then
			spin.dragging = nil
		end
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			spin.stick, spin.stickY = 0, 0
		end
	end)
end

-- Per frame: the gamepad stick turns the table (the drag is applied as the mouse moves).
local function spinStep(dt: number)
	if inGarage and showroom and spin.stick ~= 0 then
		showroom.tableAngle += spin.stick*SPIN.StickSpeed*dt
		showroom.tableVel = spin.stick*SPIN.StickSpeed
	end
	if inGarage and spin.stickY ~= 0 then
		-- stick up = camera up (more from above)
		spin.tilt = math.clamp(spin.tilt + spin.stickY*TILT.StickSpeed*dt, -TILT.Max, TILT.Max)
	end
end

-- The garage view orbited about the point it frames (on the view axis at the car's depth), so
-- whatever the view frames (car, rims, doors, wing) stays where it is on screen.
local function tiltView(target: CFrame, fov: number?): CFrame
	if not showroom then
		return target
	end
	local car = showroom.carModel
	if not car then
		return target
	end
	local centre = car:GetPivot().Position + Vector3.new(0, 1.6, 0)
	local eye = target.Position
	local look = target.LookVector
	local depth = math.max(2, (centre - eye):Dot(look))
	local pivot = eye + look*depth
	local floorY = (if showroom.origin then showroom.origin.Position.Y else centre.Y - 1.6) + TILT.Floor
	local function at(pitch: number): CFrame
		-- a negative turn about the camera's right axis lifts the eye (looks more from above)
		local r = CFrame.fromAxisAngle(target.RightVector, -pitch)
		return CFrame.new(pivot)*r*CFrame.new(-pivot)*target
	end
	local pitch = TILT.Base + spin.tilt
	local cf = at(pitch)
	if cf.Position.Y < floorY then
		-- never under the floor / turntable: lift the pitch until the eye clears it
		for _ = 1, 12 do
			pitch += math.rad(2)
			cf = at(pitch)
			if cf.Position.Y >= floorY then
				break
			end
		end
	end
	-- turn the view a little left about the eye so the framed subject moves ShiftX right
	if TILT.ShiftX ~= 0 then
		local vp = camera.ViewportSize
		local aspect = if vp.Y > 0 then vp.X/vp.Y else 16/9
		local halfH = math.atan(math.tan(math.rad((fov or 50)/2))*aspect)
		local yaw = math.atan(2*TILT.ShiftX*math.tan(halfH))
		cf = CFrame.new(cf.Position)*CFrame.fromAxisAngle(Vector3.yAxis, yaw)*cf.Rotation
	end
	return cf
end

-- Calm menu music (ProgressConfig.MenuAudio.music): named "Music", so SettingsController puts
-- it on the music volume; it plays in the menu and the menu's garage, never in the world.
local menuMusic: Sound? = nil
local function setMenuMusic(on: boolean)
	if on and not menuMusic then
		local ok, PC = pcall(require, Shared:WaitForChild("ProgressConfig") :: any)
		local m = ok and PC.MenuAudio and PC.MenuAudio.music
		if m and m.id ~= "" then
			local snd = Instance.new("Sound")
			snd.Name = "Music"
			snd.SoundId = m.id
			snd.Looped = true
			snd.Volume = m.volume or 0.35
			snd.Parent = game:GetService("SoundService")
			menuMusic = snd
		end
	end
	if menuMusic then
		if on and not menuMusic.IsPlaying then
			menuMusic:Play()
		elseif not on then
			menuMusic:Stop()
		end
	end
end

-- The character's own controls (PlayerModule): off while a menu owns the screen.
local function controls(on: boolean)
	local ok, pm = pcall(function()
		return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule") :: any)
	end)
	if ok and pm and pm.GetControls then
		pcall(function()
			local c = pm:GetControls()
			if on then
				c:Enable()
			else
				c:Disable()
			end
		end)
	end
end

local function showWorld()
	menuToken += 1
	stopChase()
	setMenuMusic(false)
	inGarage = false
	inMenu = false
	waitingSpawn = 0
	method(showroom, "hide")
	camera.CameraType = Enum.CameraType.Custom
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		camera.CameraSubject = hum
	end
	setMode(worldMode())
	call(UI, "showHUD")
	controls(true)
end

-- The lobby showcase's bright look: DayNightController's override (nil = the world's own look,
-- written on the same frame, lamps included).
local dayNight: any = nil
local function lobbyLook(name: string?)
	if dayNight == nil then
		local m = script.Parent:FindFirstChild("DayNightController")
		local ok, mod = false, nil
		if m then
			ok, mod = pcall(require, m :: any)
		end
		dayNight = if ok and type(mod) == "table" then mod else false
	end
	if dayNight and dayNight.setOverride then
		pcall(dayNight.setOverride, name)
	end
end

-- CosmeticFxController's slots (rims, tint, wing finish, glow, trail) on a lobby scene's car.
local function applyFx(car: Model?, attrs: any)
	local fx = script.Parent:FindFirstChild("CosmeticFxController")
	if fx and car then
		local okFx, mod = pcall(require, fx :: any)
		if okFx and type(mod) == "table" and mod.applyTo then
			pcall(mod.applyTo, car, attrs)
		end
	end
end

-- Which lobby scene the menu opens on: Shared/ShowcaseConfig.LobbyScene, read on every open.
local function lobbyScene(): string
	local ok, cfg = pcall(function()
		return require(Shared:FindFirstChild("ShowcaseConfig") :: any)
	end)
	local scene = if ok and type(cfg) == "table" then cfg.LobbyScene else nil
	return if scene == "Showcase" then "Showcase" else "Chase"
end

stopChase = function()
	if chase then
		pcall(chase.stop, chase)
	end
	chaseOk = false
	lobbyLook(nil) -- the world's own look comes back on this very frame
end

-- The menu background: the lobby scene (ShowcaseConfig.LobbyScene), the showroom when it can't
-- build. "Chase" runs exactly as it did before the showcase (2026-10-21 menu chase).
local function startChase()
	local kind = lobbyScene()
	if chase and chaseKind ~= kind then
		-- the scene was switched in the config: the other one goes, with its look (the chase
		-- runs in the world's own look, as before)
		local old = chase
		chase, chaseKind = nil, nil
		chaseOk = false
		lobbyLook(nil)
		pcall(function()
			if old.destroy then
				old:destroy()
			else
				old:stop()
			end
		end)
	end
	if not chase and kind == "Showcase" then
		local ok, LobbyShowcase = pcall(require, Shared:FindFirstChild("LobbyShowcase") :: any)
		if ok and type(LobbyShowcase) == "table" then
			-- music: the lobby song drives the showcase's clock (its cuts land on the song's bars)
			local made, sc = pcall(LobbyShowcase.new, {
				visuals = Visuals, config = Config, camera = camera, look = Config.lookAttributes(profile.equipped), fx = applyFx,
				music = function()
					return menuMusic
				end,
			})
			if made then
				chase, chaseKind = sc, "Showcase"
			else
				warn("[MenuController] showcase:", sc)
			end
		end
	end
	if not chase then
		local ok, Cinematic = pcall(require, Shared:WaitForChild("Cinematic", 5) :: any)
		if ok and Cinematic and Cinematic.MenuChase then
			chase = Cinematic.MenuChase.new({ visuals = Visuals, config = Config, camera = camera, look = Config.lookAttributes(profile.equipped) })
			chaseKind = "Chase"
		end
	end
	chaseOk = false
	local token = menuToken
	if chase then
		if chase.lobbyLook then
			-- the showcase: the garage's lighting goes first (its hide puts the world's look back),
			-- then the bright lobby look, before the car is built (its lamps read the clock); the
			-- car wears what is equipped now (items bought in the garage included)
			method(showroom, "hide")
			lobbyLook(chase.lobbyLook)
			pcall(chase.setLook, chase, Config.lookAttributes(profile.equipped))
		end
		local ok, started = pcall(chase.start, chase)
		chaseOk = ok and started == true
		if not ok then
			warn("[MenuController] menu chase:", started)
		end
	end
	if token ~= menuToken or not inMenu then
		-- PLAY (or the garage) came while the chase was still streaming in: never let it
		-- take the camera afterwards
		if chase then
			pcall(chase.stop, chase)
		end
		chaseOk = false
		return
	end
	if chaseOk then
		if chaseKind == "Chase" then
			method(showroom, "hide")
			applyFx(chase.car, Config.lookAttributes(profile.equipped))
		end
	else
		lobbyLook(nil) -- a failed showcase leaves no lobby look under the showroom
		method(showroom, "show")
		refreshShowroomCar()
	end
end

-- COPS RP (local copy only): the cop / thief pick (UI/RolePick), or nil without it.
local rolePickMod: any = nil
local function rolePick(): any
	if rolePickMod == nil then
		local folder = script.Parent.Parent:FindFirstChild("UI")
		local m = folder and folder:FindFirstChild("RolePick")
		local ok, RP = false, nil
		if m then
			ok, RP = pcall(require, m :: any)
		end
		rolePickMod = if ok and type(RP) == "table" then RP else false
	end
	return rolePickMod or nil
end

local function showMenu()
	menuToken += 1
	inMenu = true
	inGarage = false
	preview = nil
	setMode("Menu")
	garageView = "Exterior"
	call(UI, "showTitle")
	camCF = nil
	controls(false)
	-- the showcase's cuts follow the song: a song that is not already playing starts with the
	-- showcase's first frame (bar 0 = the reveal); the chase keeps the old order
	local songAfter = lobbyScene() == "Showcase" and not (menuMusic and menuMusic.IsPlaying)
	if not songAfter then
		setMenuMusic(true)
	end
	local token = menuToken
	startChase()
	-- (the showcase may have yielded while it built: PLAY / the intro / the garage in the meantime
	-- must not get the song started after them)
	if songAfter and inMenu and token == menuToken then
		setMenuMusic(true)
	end
	-- COPS RP: the pick screen's cars built in the background, so PLAY opens it quickly
	local RP = rolePick()
	if RP and RP.prepare and inMenu then
		RP.prepare()
	end
	-- (MenuReady: Start sets it once the first screen has loaded, firstScreen)
end

-- A short black fade around a screen change (0.28 s out, the change, 0.4 s in).
local function transition(fn: () -> ())
	call(UI, "fade", 1, 0.28)
	task.delay(0.3, function()
		fn()
		call(UI, "fade", 0, 0.4)
	end)
end

local function showGarage(from: string?)
	spinReset()
	menuToken += 1
	stopChase()
	garageFrom = from or "zone"
	inMenu = false
	inGarage = true
	setMode("Garage")
	garageView = "Exterior"
	method(showroom, "show")
	refreshShowroomCar()
	call(UI, "showGarage")
	camCF = nil
end

-- Same test as VehicleService.garageZoneAt (the server re-checks).
local function inGarageZone(pos: Vector3): boolean
	for _, z in CollectionService:GetTagged("GarageZone") do
		if z:IsA("BasePart") then
			local lp = z.CFrame:PointToObjectSpace(pos)
			local half = z.Size / 2
			if math.abs(lp.X) <= half.X and math.abs(lp.Z) <= half.Z and math.abs(lp.Y) <= half.Y + 6 then
				return true
			end
		end
	end
	return false
end

local function checkShop()
	if inGarage or inMenu or waitingSpawn > 0 or not driving() then
		return
	end
	local car = myCar()
	local ch = car and car.PrimaryPart
	if not ch then
		return
	end
	if not inGarageZone(ch.Position) then
		shopArmed = true
		return
	end
	if not shopArmed then
		return
	end
	if (player:GetAttribute("Heat") or 0) > 0 then
		if os.clock() - shopNoticeAt > 4 then
			shopNoticeAt = os.clock()
			call(UI, "notify", "LOSE THE COPS FIRST")
		end
		return
	end
	shopArmed = false
	enterAt = os.clock()
	call(UI, "fade", 1, 0.25)
	Net.send("EnterGarage")
	-- the server said no (it re-checks the pad and the wanted level): fade back in
	task.delay(3, function()
		if not inGarage and os.clock() - enterAt >= 2.9 then
			call(UI, "fade", 0, 0.3)
		end
	end)
end

-- Garage BACK: the car comes back onto the shop's pad with me in it.
local function leaveGarage()
	if not inGarage or waitingSpawn > 0 then
		return
	end
	if garageFrom == "menu" then
		preview = nil
		transition(showMenu)
		return
	end
	shopArmed = false -- spawning on the pad must not reopen the shop
	preview = nil
	call(UI, "fade", 1, 0.25)
	waitingSpawn = os.clock()
	task.delay(0.27, function()
		Net.send("Spawn")
	end)
	task.delay(8, function()
		if inGarage and waitingSpawn > 0 and os.clock() - waitingSpawn >= 7.9 then
			call(UI, "notify", "COULDN'T SPAWN THE CAR")
			showWorld()
			call(UI, "fade", 0, 0.3)
		end
	end)
end

-- This player's arm of the join-flow A/B test (Shared/IntroTest; LocalPlayer attribute IntroArm, set by
-- IntroTestService from the experience config as you join): "Intro" = the menu and the first PLAY's
-- premiere, "Direct" = straight into the world. Waits up to 10 s (behind the loading screen), then the menu.
local function introArm(): string
	local ok, IntroTest = pcall(require, Shared:WaitForChild("IntroTest", 5) :: any)
	if not ok or type(IntroTest) ~= "table" then
		return "Intro"
	end
	return IntroTest.waitArm(nil, 10)
end

-- The profile, from GetProfile (Start) or the server's Profile push: the menu's car and the HUD follow it.
local gotProfile = false
local function adoptProfile(data: any)
	if type(data) ~= "table" then
		return
	end
	gotProfile = true
	if chase and inMenu then
		-- the menu's car was built before the profile came
		pcall(chase.setLook, chase, Config.lookAttributes(data.equipped))
	end
	profile = data
	call(UI, "setProfile", data)
	refreshShowroomCar()
end

-- The first screen, loaded behind the loading screen (Start; 2026-10-28, user: "make it so the loading
-- screen properly loads everything, that includes game or title screen if player has it"): my car with
-- me beside it (the server puts every joining character by its car), the world around it streamed in
-- (the Direct arm's first view; the menu's showcase is parked in the same Home lot), and what the screen
-- will show downloaded BEFORE it opens (so the lobby song and the showcase's cuts start with the screen,
-- not under the loading screen): my car's meshes / textures / sounds (the showcase car is built from the
-- same meshes), the parts round it, and for the Intro arm the menu's art and song. Then the screen opens
-- (the world / the menu) and whatever its GUI and the camera's view still miss is fetched (mostly cached
-- by then). Each wait is bounded; MenuController.loadReport says what happened (tests).
local PROFILE_WAIT = 10 -- s for the profile, counted from Start (it overlaps the arm's wait)
local CAR_WAIT = 8 -- s for my car with me beside it
local STREAM_WAIT = 5 -- s for the world round my car to stream in
local PRELOAD_WAIT = 8 -- s for the downloads before the screen opens
local POST_WAIT = 3 -- s for what the open screen still misses
local PRELOAD_RADIUS = 220 -- studs round the first view
local CONTENT: { [string]: { string } } = {
	ImageLabel = { "Image" }, ImageButton = { "Image" }, Decal = { "Texture" }, Texture = { "Texture" },
	MeshPart = { "MeshId", "TextureID" }, SpecialMesh = { "MeshId", "TextureId" }, Sound = { "SoundId" },
	ParticleEmitter = { "Texture" }, Beam = { "Texture" }, Trail = { "Texture" },
}
MenuController.loadReport = nil :: any

-- The list holds INSTANCES (one per new content id): PreloadAsync takes a bare id string for an image,
-- so mesh / sound ids passed as strings fail ("Asset type does not match requested type"); an instance
-- tells it what each id is.
local function addContent(o: Instance, ids: { any }, seen: { [string]: boolean })
	local props = CONTENT[o.ClassName]
	if not props then
		return
	end
	local new = false
	for _, prop in props do
		local ok, v = pcall(function()
			return (o :: any)[prop]
		end)
		if ok and type(v) == "string" and v ~= "" and not seen[v] then
			seen[v] = true
			new = true
		end
	end
	if new then
		table.insert(ids, o)
	end
end

local function addTree(root: Instance, ids: { any }, seen: { [string]: boolean })
	addContent(root, ids, seen)
	for _, d in root:GetDescendants() do
		addContent(d, ids, seen)
	end
end

-- every part (and its decals, meshes, particles) within PRELOAD_RADIUS of pos; a plain scan, since
-- GetPartBoundsInRadius skips the many decor parts with CanQuery off
local function addAround(pos: Vector3, ids: { any }, seen: { [string]: boolean })
	local r2 = PRELOAD_RADIUS * PRELOAD_RADIUS
	for _, d in workspace:GetDescendants() do
		if CONTENT[d.ClassName] then
			local p = if d:IsA("BasePart") then d else d:FindFirstAncestorWhichIsA("BasePart")
			if p then
				local off = p.Position - pos
				if off:Dot(off) <= r2 then
					addContent(d, ids, seen)
				end
			end
		end
	end
end

-- the menu's art (MenuKit: logo, buttons, icons: image ids, fine as strings) and its song (through a
-- Sound that is never parented: setMenuMusic makes the real one)
local function addMenuArt(ids: { any }, seen: { [string]: boolean })
	local function walk(t: any, depth: number)
		for _, v in t do
			if type(v) == "string" and string.find(v, "^rbxasset") and not seen[v] then
				seen[v] = true
				table.insert(ids, v)
			elseif type(v) == "table" and depth < 3 then
				walk(v, depth + 1)
			end
		end
	end
	local ok, MenuKit = pcall(function()
		return require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("MenuKit") :: any)
	end)
	if ok and type(MenuKit) == "table" and type(MenuKit.Art) == "table" then
		walk(MenuKit.Art, 0)
	end
	local okPC, PC = pcall(require, Shared:WaitForChild("ProgressConfig") :: any)
	local m = okPC and type(PC) == "table" and PC.MenuAudio and PC.MenuAudio.music
	if m and type(m.id) == "string" and m.id ~= "" and not seen[m.id] then
		seen[m.id] = true
		local snd = Instance.new("Sound")
		snd.SoundId = m.id
		table.insert(ids, snd)
	end
end

-- the HUD's and the panels' pictures, both arms (2026-10-29, user: "everything needs to load when the
-- loading screen is done. that includes daily reward too"): every ProgressConfig icon (SHOP / QUESTS /
-- SETTINGS / DAILY and the DAILY panel's cash / crate / check, the lock, the CALL CAR car ...), the
-- branding, the cash pack and pass pictures and the shop's card art (CardArt). All image ids, fine as
-- strings; the panels are only built when they open, so the open screen's GUI scan never saw them.
local function addUiArt(ids: { any }, seen: { [string]: boolean })
	local function add(v: any)
		if type(v) == "string" and string.find(v, "^rbxasset") and not seen[v] then
			seen[v] = true
			table.insert(ids, v)
		end
	end
	local okPC, PC = pcall(require, Shared:WaitForChild("ProgressConfig") :: any)
	if okPC and type(PC) == "table" then
		for _, v in PC.Icons or {} do
			add(v)
		end
		for _, v in PC.Branding or {} do
			add(v)
		end
		for _, t in { PC.Products or {}, PC.Passes or {} } do
			for _, p in t do
				if type(p) == "table" then
					add(p.icon)
				end
			end
		end
	end
	local okCA, CardArt = pcall(function()
		return require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("CardArt") :: any)
	end)
	if okCA and type(CardArt) == "table" and type(CardArt.Ids) == "table" then
		for _, v in CardArt.Ids do
			add(v)
		end
	end
end

-- PreloadAsync within `wait` s, the loading bar (MenuLoad) moving from `from` to `to`; true if it finished
local function preload(ids: { any }, wait: number, from: number, to: number): boolean
	if #ids == 0 then
		return true
	end
	local done, finished = 0, false
	task.spawn(function()
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(ids, function()
				done += 1
			end)
		end)
		finished = true
	end)
	local t0 = os.clock()
	while not finished and os.clock() - t0 < wait do
		player:SetAttribute("MenuLoad", from + (to - from) * math.min(1, done / #ids))
		task.wait(0.1)
	end
	player:SetAttribute("MenuLoad", to)
	return finished
end

local function firstScreen(arm: string)
	local report: any = { arm = arm, profile = gotProfile }
	MenuController.loadReport = report
	local t0 = os.clock()
	local car: Model? = nil
	local root: BasePart? = nil
	while os.clock() - t0 < CAR_WAIT do
		car = myCar()
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		root = if r and r:IsA("BasePart") then r else nil
		if car and car.PrimaryPart and root and (root.Position - car:GetPivot().Position).Magnitude < 40 then
			break
		end
		task.wait(0.1)
	end
	report.car, report.carWait = car ~= nil, os.clock() - t0
	player:SetAttribute("MenuLoad", 0.3)
	local ids, seen = {}, {}
	if car then
		addTree(car, ids, seen)
	end
	-- the world round my car: the Direct arm's first view, and the menu's too (the showcase is parked in
	-- the Home lot, where every joining player's car stands: ShowcaseConfig.Spot)
	local at = if car then car:GetPivot().Position elseif root then root.Position else nil
	if at then
		if workspace.StreamingEnabled then
			pcall(player.RequestStreamAroundAsync, player, at, STREAM_WAIT)
		end
		addAround(at, ids, seen)
	end
	if arm ~= "Direct" then
		addMenuArt(ids, seen)
	end
	addUiArt(ids, seen)
	report.pre = #ids
	report.preDone = preload(ids, PRELOAD_WAIT, 0.4, 0.85)
	-- the screen: the join-flow A/B test's Direct arm (Shared/IntroTest) goes straight into the world by
	-- your car (no menu, no premiere); the Intro arm gets the menu
	if arm == "Direct" then
		showWorld()
	else
		showMenu()
	end
	report.shown = true
	local post = {}
	local pg = player:FindFirstChildOfClass("PlayerGui")
	for _, g in (if pg then pg:GetChildren() else {}) do
		if g:IsA("ScreenGui") and g.Name ~= "RoadsterLoading" then
			addTree(g, post, seen)
		end
	end
	if arm ~= "Direct" then
		local cf = camera.CFrame
		addAround(cf.Position + cf.LookVector * 60, post, seen)
	end
	report.post = #post
	report.postDone = preload(post, POST_WAIT, 0.85, 1)
	report.seconds = os.clock() - t0
end

local installTestHook: () -> ()

-- PLAY: leave the menu into the world (the server already put your character by your car).
-- Works from the menu, a garage opened from the menu, or a stuck state; the fade always clears
-- and the camera always goes back to the character. Other agents' tests can call
-- MenuController.play(true) (instant) or LocalPlayer.RoadsterMenuTest:Invoke("play").
local playing = false

-- The first PLAY of a profile (user: "pressing play for first time plays animation right?"):
-- the world-premiere cinematic (Shared/Cinematic: the Roadster stolen off the stage) with its
-- SKIP, then into the game as usual (your character is already by your car at the Home lot).
-- profile.tutorialDone is the seen-flag (TutorialStep "done", saved by DataService). A
-- timeout makes sure nothing can strand you in it.
local function runIntro()
	playing = true
	inIntro = true
	menuToken += 1
	-- the showcase keeps the picture (and its bright look) under the fade to black and stops once
	-- the screen is black, so the world's look never pops in on screen; the chase stops at once as
	-- before
	local deferStop = chase ~= nil and chase.lobbyLook ~= nil and chaseOk
	if not deferStop then
		stopChase()
	end
	setMenuMusic(false)
	inMenu = false
	setMode("Intro")
	call(UI, "fade", 1, 0.3)
	task.delay(0.32, function()
		if deferStop then
			stopChase()
		end
		local finished = false
		local director: any = nil
		local skipConn: any = nil
		local function done()
			if finished then
				return
			end
			finished = true
			if skipConn then
				pcall(function()
					skipConn.Disconnect()
				end)
			end
			pcall(Net.send, "TutorialStep", "done")
			profile.tutorialDone = true
			call(UI, "fade", 1, 0.25)
			task.delay(0.28, function()
				if director then
					pcall(director.cancel, director)
				end
				inIntro = false
				showWorld()
				call(UI, "fade", 0, 0.45)
				playing = false
			end)
		end
		local ok, Cinematic = pcall(require, Shared:WaitForChild("Cinematic", 5) :: any)
		if ok and Cinematic then
			local made, d = pcall(Cinematic.new, { ui = UI, camera = camera, config = Config, visuals = Visuals, showroom = showroom })
			director = if made then d else nil
		end
		if not director or not pcall(director.prepare, director) then
			done()
			return
		end
		call(UI, "showIntro")
		skipConn = call(UI, "on", "skip", function()
			pcall(director.skip, director)
		end)
		call(UI, "fade", 0, 0.4)
		local played = pcall(director.play, director, function()
			done()
		end)
		if not played then
			done()
			return
		end
		local total = (pcall(director.duration, director) and director:duration()) or 20
		task.delay(total + 12, done)
	end)
end

function MenuController.play(instant: boolean?)
	if playing then
		return
	end
	if inGarage and garageFrom == "zone" then
		leaveGarage() -- the in-world garage's own way out (respawns on the pad)
		return
	end
	if not instant and inMenu and profile.tutorialDone ~= true then
		runIntro()
		return
	end
	if instant then
		showWorld()
		call(UI, "fade", 0, 0)
		return
	end
	playing = true
	call(UI, "fade", 1, 0.28)
	task.delay(0.3, function()
		local ok, err = pcall(showWorld)
		if not ok then
			warn("[MenuController] play:", err)
		end
		call(UI, "fade", 0, 0.4)
		playing = false
	end)
	-- belt and braces: nothing may leave the screen black
	task.delay(2, function()
		if not inMenu then
			call(UI, "fade", 0, 0.2)
		end
	end)
end

function MenuController.toMenu()
	if inMenu or (player:GetAttribute("Heat") or 0) > 0 or player:GetAttribute("Cuffed") ~= nil then
		return
	end
	transition(showMenu)
end

function MenuController.chase(): any
	return chase
end

function MenuController.state(): any
	return { mode = player:GetAttribute("ClientMode"), menu = inMenu, garage = inGarage, chase = chaseOk, scene = chaseKind }
end

function MenuController:Init()
	setMode("OnFoot")
	if RunService:IsStudio() then
		installTestHook()
	end
end

function MenuController:Start()
	local uiModule = script.Parent.Parent:WaitForChild("UI"):FindFirstChild("UIController")
	if uiModule then
		local ok, result = pcall(require, uiModule)
		UI = if ok then result else nil
	end
	local ok1, showroomModule = pcall(require, Shared:WaitForChild("Showroom", 10) :: any)
	Showroom = if ok1 then showroomModule else nil
	if Showroom then
		local ok, created = pcall(Showroom.new, Visuals, Config)
		showroom = if ok then created else nil
		if not ok then
			warn("[MenuController] showroom failed:", created)
		end
		method(showroom, "hide")
		-- the JETS view's jets come from ExhaustFxController (showroomJets)
		local fx = script.Parent:FindFirstChild("ExhaustFxController")
		local okFx, mod = pcall(require, fx :: any)
		exhaustFx = if okFx and type(mod) == "table" and mod.display then mod else nil
		method(showroom, "setExternalJets", exhaustFx ~= nil)
	end

	call(UI, "on", "back", leaveGarage)
	call(UI, "on", "play", function()
		-- COPS RP (local copy only, 2026-11-06; user: "after pressing play it gives you an option to be a cop or be a Theif. with the
		-- roadster"): the role pick (UI/RolePick) first, then PLAY as before (the premiere on the first PLAY, else into the world).
		-- Second version (user: "after pressing play cop and thief need to be in a new background -> no music"): behind a black fade
		-- the lobby song and its showcase stop and the pick's own night scene comes up (Shared/RoleScene); BACK brings the menu back.
		local RP = rolePick()
		if not (RP and RP.ask) then
			MenuController.play()
			return
		end
		if (RP.isOpen and RP.isOpen()) or playing then
			return
		end
		call(UI, "fade", 1, 0.28)
		task.delay(0.3, function()
			if not inMenu then
				call(UI, "fade", 0, 0.2)
				return
			end
			menuToken += 1 -- (a showcase still building must not take the camera back afterwards)
			stopChase()
			setMenuMusic(false)
			RP.ask(function()
				MenuController.play()
			end, function()
				showMenu()
				call(UI, "fade", 0, 0.4)
			end)
		end)
	end)
	call(UI, "on", "garage", function()
		if inMenu then
			transition(function()
				showGarage("menu")
			end)
		end
	end)
	call(UI, "on", "shop", function()
		if inMenu then
			if UI then
				UI.garageTab = "Crates"
			end
			transition(function()
				showGarage("menu")
			end)
		end
	end)
	call(UI, "on", "menu", function()
		-- not in a chase (it would have to end; leaving never skips the fine) or while cuffed
		if inMenu or inGarage or (player:GetAttribute("Heat") or 0) > 0 or player:GetAttribute("Cuffed") ~= nil then
			return
		end
		transition(showMenu)
	end)
	-- (no garage MENU / "home" button any more: user "Keep only BACK"; BACK from the lobby's
	-- garage returns to the menu, from the pad to the game)
	call(UI, "on", "garageView", function(view: string)
		garageView = view
	end)
	call(UI, "on", "preview", function(category: string?, id: string?, pass: string?)
		preview = if category and id then { category = category, id = id, pass = pass } else nil
		setPicked(category, id)
		refreshShowroomCar()
	end)
	-- a click on an engine card (or the Roadster Aurora set): one rev from the turntable, nothing
	-- on hover or equipping (2026-10-31, user: "Play the sound just once when clicking on card")
	call(UI, "on", "engineRev", function(engine: string?)
		if engine then
			method(showroom, "revEngine", engine)
		end
	end)

	Net.listen("Profile", adoptProfile)
	Net.listen("Event", function(event)
		if type(event) ~= "table" then
			return
		end
		if event.type == "Spawned" and inGarage and waitingSpawn > 0 then
			showWorld()
			call(UI, "fade", 0, 0.35)
		elseif event.type == "Garage" and not inGarage then
			showGarage("zone")
			call(UI, "fade", 0, 0.35)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			checkShop()
		end
	end)

	for _, coreType in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu } do
		pcall(function()
			StarterGui:SetCoreGuiEnabled(coreType, false)
		end)
	end
	-- PlayerList (2026-10-28, user: "its not a manually constructed leaderboard its the classic roblox api
	-- leaderboard. They just changed it so you can add the things i asked for"): Roblox's own leaderboard
	-- (Rank | People | Best Chase, HERE / FRIENDS / GLOBAL tabs; LeaderboardService) on PC and tablets;
	-- phones hide it (user: "there needs to be no leaderboard on mobile", "only should show up on
	-- pc/ipad"). Phone = a touch screen with a short side under 520 px (UIController's phone rule);
	-- re-checked when the screen size changes. On from the start, the tutorial included (2026-10-29,
	-- user: "make it so the leaderboard popout is instant on load not after tutorial is done"; it was off
	-- while TutorialActive since 2026-10-28, when SKIP TUTORIAL sat under the minimap: on PC / tablets it
	-- is up in the top-bar band now, above where the list starts). While it is on, Hud keeps the
	-- top-right button row clear of it. (Before this it was off everywhere for a custom panel, and
	-- before that off on every touch screen without a keyboard, iPads included.)
	local UIS = game:GetService("UserInputService")
	local function playerList()
		local v = camera.ViewportSize
		local phone = UIS.TouchEnabled and v.X > 10 and math.min(v.X, v.Y) < 520
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not phone)
		end)
	end
	playerList()
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(playerList)
	-- touch devices (user: "mobile should auto sidelock, there needs to be no leaderboard on mobile"):
	-- landscape only (both sideways orientations, auto-flip)
	if UIS.TouchEnabled and not UIS.KeyboardEnabled then
		pcall(function()
			local pg = player:WaitForChild("PlayerGui", 10) :: PlayerGui?
			if pg then
				pg.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
			end
		end)
	end

	RunService.RenderStepped:Connect(function(dt)
		clock += dt
		showroomJets(inGarage and garageView == "Rockets")
		if inIntro then
			return -- the premiere cinematic owns the camera and ClientMode "Intro"
		end
		if not inGarage and not inMenu then
			setMode(worldMode())
			if menuMusic and menuMusic.IsPlaying then
				setMenuMusic(false) -- the lobby song never plays in the world
			end
			return
		end
		if inMenu and chaseOk then
			return -- the menu chase owns the camera
		end
		camera.CameraType = Enum.CameraType.Scriptable
		spinStep(dt)
		method(showroom, "update", dt)
		local target, fov = method(showroom, "garageCamera", garageView, clock)
		if typeof(target) == "CFrame" then
			target = tiltView(target, fov)
			camCF = if camCF then camCF:Lerp(target, 1 - math.exp(-4 * dt)) else target
			camFov += ((fov or 50) - camFov) * (1 - math.exp(-6 * dt))
			camera.CFrame = camCF :: CFrame
			camera.FieldOfView = camFov
		end
	end)

	bindSpinInput()
	-- The first screen opens complete (2026-10-28, user: "make it so the loading screen properly loads
	-- everything, that includes game or title screen if player has it"), all behind the loading screen:
	-- the profile (so the menu's car and the HUD open in the player's own look and numbers; it arrives
	-- by GetProfile or the server's Profile push, whichever is first), the arm, the downloads
	-- (firstScreen), then the menu or the world, and MenuReady last. LocalPlayer attribute MenuLoad
	-- (0..1) moves the loading bar meanwhile. Every wait is bounded.
	local t0 = os.clock()
	player:SetAttribute("MenuLoad", 0)
	task.spawn(function()
		local okP, data = pcall(Net.invoke, "GetProfile")
		if okP and type(data) == "table" and not gotProfile then
			adoptProfile(data)
		end
	end)
	local arm = introArm()
	while not gotProfile and os.clock() - t0 < PROFILE_WAIT do
		task.wait(0.05)
	end
	player:SetAttribute("MenuLoad", 0.15)
	local okF, err = pcall(firstScreen, arm)
	if not okF then
		warn("[MenuController] first screen:", err)
		local r = MenuController.loadReport
		if not (r and r.shown) then
			if arm == "Direct" then
				showWorld()
			else
				showMenu()
			end
		end
	end
	player:SetAttribute("MenuLoad", 1)
	player:SetAttribute("MenuReady", true)
end

-- Studio test hook: drive the flow from play tests without clicking.
installTestHook = function()
	local hook = Instance.new("BindableFunction")
	hook.Name = "RoadsterMenuTest"
	hook.OnInvoke = function(action: string, ...: any)
		if action == "state" then
			return { mode = player:GetAttribute("ClientMode"), garage = inGarage, menu = inMenu, garageFrom = garageFrom, waiting = waitingSpawn > 0, garageView = garageView, driving = driving() }
		elseif action == "garage" then
			showGarage("zone")
		elseif action == "menu" then
			showMenu()
		elseif action == "play" then
			MenuController.play(true)
		elseif action == "chase" then
			return chase
		elseif action == "back" then
			leaveGarage()
		elseif action == "world" then
			showWorld()
		elseif action == "arm" then
			return introArm()
		elseif action == "load" then
			return MenuController.loadReport -- firstScreen: what the first screen waited for and fetched
		elseif action == "intro" then
			-- replay the premiere intro (audio / cinematic tests); same path as the first PLAY
			if not playing then
				task.spawn(runIntro)
			end
		end
		return true
	end
	hook.Parent = player
end

return MenuController
