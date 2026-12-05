--!strict
-- SettingsController: applies the settings panel's values live (ProgressConfig.Settings; saved
-- in profile.settings by DataService through SettingSet).
--   radioVolume  music: the car radios (Sounds named "Music" in a car, or the in-car 2D copy
--                with attribute Radio) play through the local group "RoadsterRadio", which no
--                crash / intro duck touches (user: "dont make radio get quiet when hitting
--                another car"); the menu music through "RoadsterMusic". Set from the RADIO
--                popup's slider (user: "music adjustment should be a bar in the radio popup").
--   sfxVolume    every other sound in the world / UI goes through a local SFX SoundGroup. The SOUND row is
--                the master: music (radio and the title's menu music) goes down with it, silent at 0
--                (user 2026-11-03: "make it so settings sound turns off music too if its playing in
--                settings. Same with music in the title screen"); radioVolume is music's own level under it
--   hideHud      LocalPlayer attribute SettingHideHud (Hud hides itself, keeps a small eye
--                button to bring it back; touch keeps its driving controls)
--   dayCycle     LocalPlayer attribute SettingDayCycle (false = DayNightController holds this player's
--                world still at day or night instead of the cycle; local only, the lobby keeps its own look)
--   night        LocalPlayer attribute SettingNight (with the cycle off: night instead of day)
--   vibration    LocalPlayer attribute SettingVibration (false = PadRumbleController never rumbles;
--                the row shows only while a controller is connected, 2026-10-26)
-- 2026-10-21 (user: "in settings only have sound option"; "hints you can remove and buttons
-- you can remove"): the panel shows SOUND + HIDE HUD only. Hints are always on; touch control
-- size is fixed (phones 0.85: user "default the hud small on mobile").
--   camera       default 1st / 3rd person (DriveController reads profile.settings.camera)
--   fovThird / fovFirst  LocalPlayer attributes SettingFov / SettingFovFirst: the driving camera's
--                zoom (chase view FOV / cockpit FOV offset), set by CameraController's zoom (wheel,
--                pinch, R3), no row since 2026-10-27; on foot the camera keeps ON_FOOT_FOV
--   blur         LocalPlayer attribute SettingBlur (BlurController's distance blur); off by default on phones
--                until the player picks (blurPicked; user 2026-11-03: "default no blur on phones")
--   graphics     Lighting.GlobalShadows and light shadows (local), plus LocalPlayer attribute
--                SettingParticles (particle rate multiplier for effect controllers). Until the
--                player picks a level (graphicsPicked), a saved "High" is the device default
--                (ProgressConfig.GraphicsDefault: High everywhere since 2026-10-25); get()
--                reports the level in effect, so the panel shows it. A phone or tablet with no
--                picked level that can't keep up while driving goes to Low for this session
--                (ProgressConfig.AutoLow, never saved; a pick still wins).
--   hints        key / button glyphs on the HUD (UIKit.hints)
--   buttonSize   touch controls: the HUD's drive layer is scaled about the screen
-- API: SettingsController.get(key) -> value   SettingsController.set(key, value)
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ProgressConfig = require(Shared:WaitForChild("ProgressConfig"))

local player = Players.LocalPlayer

local SettingsController = {}

local values: { [string]: any } = {}
for key, def in ProgressConfig.Settings do
	values[key] = def.default
end
local musicGroup: SoundGroup? = nil
local sfxGroup: SoundGroup? = nil
local radioGroup: SoundGroup? = nil
local lightShadows: { [Light]: boolean } = {}
local appliedGraphics: string? = nil
local autoLow = false
local watch: { [string]: any } = { driven = 0, window = 0, frames = 0, freezes = 0, lastFps = 0, lastFreezes = 0 }
local UI: any = nil
local UIKit: any = nil
SettingsController.debugDevice = nil :: string? -- tests: "phone" | "tablet" | "other"
local ON_FOOT_FOV = 70 -- (Roblox's own default)

-- phone / tablet as UIController sizes the HUD (touch, short side under 520 GUI px = phone);
-- anything with a keyboard or no touch (PC, console, touch laptops) is "other"
local function deviceClass(): string
	if SettingsController.debugDevice then
		return SettingsController.debugDevice
	end
	if not UserInputService.TouchEnabled or UserInputService.KeyboardEnabled then
		return "other"
	end
	if UI and UI.tablet ~= nil then
		return if UI.tablet then "tablet" else "phone"
	end
	local cam = workspace.CurrentCamera
	local size = cam and cam.ViewportSize or Vector2.new(0, 0)
	return if math.min(size.X, size.Y) >= 520 then "tablet" else "phone"
end

-- the graphics level in effect: the player's pick, else the device default for the old "High"
local function graphicsLevel(): string
	if values.graphicsPicked == true or values.graphics ~= "High" then
		return values.graphics
	end
	if autoLow then
		return "Low"
	end
	return ProgressConfig.GraphicsDefault[deviceClass()] or "High"
end

-- blur in effect: off if the player turned it off, on if they picked it, else off on phones only
local function blurOn(): boolean
	if values.blur == false then
		return false
	end
	return values.blurPicked == true or deviceClass() ~= "phone"
end

local function groups()
	if not musicGroup then
		local m = Instance.new("SoundGroup")
		m.Name = "RoadsterMusic"
		m.Parent = SoundService
		musicGroup = m
		local s = Instance.new("SoundGroup")
		s.Name = "RoadsterSfx"
		s.Parent = SoundService
		sfxGroup = s
		local r = Instance.new("SoundGroup")
		r.Name = "RoadsterRadio"
		r.Parent = SoundService
		radioGroup = r
	end
end

-- A car radio: the chassis "Music" Sound or the in-car 2D copy (attribute Radio).
local function isRadio(d: Sound): boolean
	if d:GetAttribute("Radio") == true then
		return true
	end
	local cars = workspace:FindFirstChild("Cars")
	return d.Name == "Music" and cars ~= nil and d:IsDescendantOf(cars)
end

local function route(d: Instance)
	if not d:IsA("Sound") or d.SoundGroup ~= nil then
		return
	end
	groups()
	d.SoundGroup = if isRadio(d) then radioGroup elseif d.Name == "Music" then musicGroup else sfxGroup
end

local function trackLight(d: Instance)
	if d:IsA("Light") and lightShadows[d] == nil then
		lightShadows[d] = d.Shadows
		d.Destroying:Connect(function()
			lightShadows[d] = nil
		end)
		local g = ProgressConfig.Graphics[graphicsLevel()] or ProgressConfig.Graphics.High
		if not g.lightShadows then
			d.Shadows = false
		end
	end
end

local function applyGraphics()
	local level = graphicsLevel()
	local g = ProgressConfig.Graphics[level] or ProgressConfig.Graphics.High
	player:SetAttribute("SettingParticles", g.particles)
	if appliedGraphics == level then
		return
	end
	appliedGraphics = level
	pcall(function()
		Lighting.GlobalShadows = g.shadows
	end)
	for light, original in lightShadows do
		light.Shadows = original and g.lightShadows
	end
end

local function applyAll()
	groups()
	-- music setting 0..1 (default 0.5 since 2026-10-24, user: "put the radio in the middle"):
	-- the radio group plays at the setting itself, so the default is half the old full level.
	-- The lobby song keeps its old loudness at the default: x2, capped at 1 (a saved 1 stays 1).
	local music = values.radioVolume or ProgressConfig.Settings.radioVolume.default
	local sound = values.sfxVolume or 1 -- the SOUND row: everything, music too
	;(musicGroup :: SoundGroup).Volume = math.min(music * 2, 1) * sound
	;(radioGroup :: SoundGroup).Volume = if values.radioMuted == true then 0 else music * sound
	;(sfxGroup :: SoundGroup).Volume = sound
	player:SetAttribute("SettingHideHud", values.hideHud == true)
	player:SetAttribute("SettingDayCycle", values.dayCycle ~= false)
	player:SetAttribute("SettingNight", values.night == true)
	player:SetAttribute("SettingVibration", values.vibration ~= false)
	player:SetAttribute("FlyBoostTouch", SettingsController.touchDevice() and values.flyBoost ~= false)
	player:SetAttribute("TouchDevice", SettingsController.touchDevice()) -- (DriveController: which refill rules, DriveConfig RefillOnLanding)
	player:SetAttribute("SettingFov", values.fovThird)
	player:SetAttribute("SettingFovFirst", values.fovFirst)
	player:SetAttribute("SettingBlur", blurOn())
	player:SetAttribute("SettingBallCamKey", values.ballCamKey or ProgressConfig.Settings.ballCamKey.default) -- (SoccerController: its BALL CAM key)
	applyGraphics()
	values.hints = true -- no HINTS setting any more: key glyphs always show
	if UIKit and UIKit.hints ~= (values.hints ~= false) then
		UIKit.hints = values.hints ~= false
		if UI and UI._refreshGlyphs and UI.built then
			pcall(UI._refreshGlyphs, UI)
		end
	end
end

-- A phone or tablet: touch and no keyboard. Studio's device emulator reports a keyboard too, so there touch alone
-- (a touch laptop counts as a PC, as in deviceClass).
function SettingsController.touchDevice(): boolean
	if SettingsController.debugDevice then
		return SettingsController.debugDevice ~= "other"
	end
	return UserInputService.TouchEnabled and (not UserInputService.KeyboardEnabled or RunService:IsStudio())
end

function SettingsController.get(key: string): any
	if key == "graphics" then
		return graphicsLevel()
	end
	if key == "blur" then
		return blurOn()
	end
	return values[key]
end

-- Applies a value locally only (a slider while it is dragged); set() on release saves it.
function SettingsController.preview(key: string, value: any)
	local v = ProgressConfig.validSetting(key, value)
	if v == nil then
		return
	end
	values[key] = v
	applyAll()
end

function SettingsController.set(key: string, value: any)
	local v = ProgressConfig.validSetting(key, value)
	if v == nil then
		return
	end
	values[key] = v
	if UI and type(UI.profile) == "table" and type(UI.profile.settings) == "table" then
		UI.profile.settings[key] = v
	end
	applyAll()
	pcall(Net.send, "SettingSet", key, v)
	if key == "graphics" and values.graphicsPicked ~= true then
		SettingsController.set("graphicsPicked", true) -- an explicit pick beats the device default
	end
	if key == "blur" and values.blurPicked ~= true then
		SettingsController.set("blurPicked", true)
	end
end

local function fromProfile(p: any)
	if type(p) ~= "table" or type(p.settings) ~= "table" then
		return
	end
	for key in ProgressConfig.Settings do
		local v = ProgressConfig.validSetting(key, p.settings[key])
		if v ~= nil then
			values[key] = v
		end
	end
	applyAll()
end

-- Touch controls size: scale the HUD's drive layer about the screen (offsets grow with it).
local function applyButtonSize()
	local hud = UI and UI.hud
	local layer = hud and hud.driveLayer
	if not layer or not layer.Parent then
		return
	end
	local k = if UI.input ~= "Touch" then 1 elseif UI.phone then 0.85 else 1 -- phones: smaller by default (user)
	local sc = layer:FindFirstChild("SettingScale") :: UIScale?
	if not sc then
		local s = Instance.new("UIScale")
		s.Name = "SettingScale"
		s.Parent = layer
		sc = s
	end
	if (sc :: UIScale).Scale ~= k then
		(sc :: UIScale).Scale = k
		layer.Size = UDim2.fromScale(1 / k, 1 / k)
	end
end

-- Auto-Low: judged on straight driving only, so menus, loading and the app in the background never count.
local function watchFrames()
	local cfg = ProgressConfig.AutoLow
	local focused = true
	local function startOver()
		watch.window, watch.frames, watch.freezes = 0, 0, 0
	end
	UserInputService.WindowFocusReleased:Connect(function()
		focused = false
		startOver()
	end)
	UserInputService.WindowFocused:Connect(function()
		focused = true
		startOver()
	end)
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt: number)
		if
			not focused
			or dt > cfg.MaxGap
			or player:GetAttribute("ClientMode") ~= "Driving"
			or (UI and UI.modal)
			or GuiService.MenuIsOpen
		then
			startOver()
			return
		end
		if watch.driven < cfg.Skip then
			watch.driven += dt
			return
		end
		watch.window += dt
		watch.frames += 1
		if dt >= cfg.Freeze then
			watch.freezes += 1
		end
		if watch.window < cfg.Window then
			return
		end
		local fps = watch.frames / watch.window
		local freezes = watch.freezes
		watch.lastFps, watch.lastFreezes = fps, freezes
		startOver()
		if deviceClass() == "other" then
			return
		end
		print(("[AutoLow] %.1f fps, %d freezes"):format(fps, freezes)) -- the only reading from a real device (/console)
		if
			values.graphicsPicked ~= true
			and values.graphics == "High"
			and (fps < cfg.MinFps or (freezes >= cfg.Freezes and fps < cfg.FreezeFps))
		then
			autoLow = true
			conn:Disconnect()
			applyAll()
		end
	end)
end

-- tests: the running count, and whether it has gone to Low
function SettingsController.autoLowState(): { [string]: any }
	local state = table.clone(watch)
	state.auto = autoLow
	return state
end

function SettingsController:Init()
	Net.listen("Profile", fromProfile)
end

function SettingsController:Start()
	local uiFolder = script.Parent.Parent:WaitForChild("UI")
	local okUI, ui = pcall(require, uiFolder:WaitForChild("UIController"))
	UI = if okUI then ui else nil
	local okKit, kit = pcall(require, uiFolder:WaitForChild("UIKit"))
	UIKit = if okKit then kit else nil
	groups()
	for _, root in { workspace, SoundService, player:WaitForChild("PlayerGui") } do
		for _, d in root:GetDescendants() do
			route(d)
			trackLight(d)
		end
		root.DescendantAdded:Connect(function(d)
			route(d)
			trackLight(d)
		end)
	end
	if UI and type(UI.profile) == "table" then
		fromProfile(UI.profile)
	end
	applyAll()
	watchFrames()
	local cam = workspace.CurrentCamera
	while true do
		task.wait(0.25)
		pcall(applyButtonSize)
		pcall(applyGraphics) -- the device default settles once the HUD knows phone / tablet
		if player:GetAttribute("ClientMode") == "OnFoot" then
			-- (the zoom is the driving camera's: on foot the view stays at the default)
			cam = workspace.CurrentCamera
			if cam and math.abs(cam.FieldOfView - ON_FOOT_FOV) > 0.5 then
				cam.FieldOfView = ON_FOOT_FOV
			end
		end
	end
end

local _ = UserInputService
return SettingsController
