--!strict
-- MapsBarController ([MAPS] Testing Server only; user: "make it so it also can change the map", "wheres the maps button and ui to
-- chabgnemaps", then of buttons that stood locked: "dont make any thing locked", "ok first unlock all places"). A bar of buttons
-- at the top centre of the screen, one per PLACE THE EXPERIENCE HAS (Services/MapsService asks Roblox and keeps the
-- ReplicatedStorage attribute MapsPlaces, JSON [{ id, name }]): the place you are in is lit and does nothing, every other one
-- sends you there (RemoteEvent MapsGo, the PlaceId). Nothing is ever locked: a map that isn't a place of the experience yet
-- simply has no button, and gets one by itself once it is published into the experience. Shared/MapsServer.label gives a
-- place its word. Shown in the world only: not on the title screen, in the garage, a film, a police chase, a talk or the free
-- cam. Sized like the game's UI (the same design sizes and touch floor as UI/UIController). In Studio a teleport can't run.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local Maps = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapsServer")) :: any
local UIFolder = script.Parent.Parent:WaitForChild("UI")
local UIKit = require(UIFolder:WaitForChild("UIKit")) :: any

local F = UIKit.F
local player = Players.LocalPlayer

local MapsBarController = {}

local HIDE_MODES = { Menu = true, Title = true, Garage = true, Intro = true, AdminCine = true, Showroom = true }
local TOP = 6 -- units from the top of the safe area
local GAP = 6

local gui: ScreenGui? = nil
local bar: Frame? = nil
local scale: UIScale? = nil
local builtFor = ""

-- the experience's places, as the server last heard them: { { id, name } } (the place we are in, if nothing came yet)
function MapsBarController.places(): { any }
	local raw = ReplicatedStorage:GetAttribute("MapsPlaces")
	local ok, list = pcall(function(): any
		return if type(raw) == "string" then HttpService:JSONDecode(raw) else nil
	end)
	if ok and type(list) == "table" and #list > 0 then
		return list
	end
	return { { id = game.PlaceId, name = game.Name } }
end

local function visible(): boolean
	local mode = player:GetAttribute("ClientMode")
	if type(mode) ~= "string" or HIDE_MODES[mode] then
		return false
	end
	local heat = player:GetAttribute("Heat")
	if type(heat) == "number" and heat > 0 then
		return false
	end
	return player:GetAttribute("TalkActive") ~= true and player:GetAttribute("FreeCam") ~= true
end

local function build()
	local g = gui :: ScreenGui
	local abs = g.AbsoluteSize
	if abs.X < 10 or abs.Y < 10 then
		return
	end
	local phone = math.min(abs.X, abs.Y) < 520
	local design = if phone then Vector2.new(844, 390) else Vector2.new(1280, 720)
	local s = math.clamp(math.min(abs.X / design.X, abs.Y / design.Y), 0.5, 3.2)
	local minT = if UserInputService.TouchEnabled then math.ceil(44 / s) else 0
	local list = MapsBarController.places()
	local ids = {}
	for _, p in list do
		table.insert(ids, tostring(p.id) .. "=" .. tostring(p.name))
	end
	local key = tostring(phone) .. ":" .. tostring(minT) .. ":" .. string.format("%.3f", s) .. ":" .. table.concat(ids, ",")
	if key == builtFor then
		return
	end
	builtFor = key;
	(scale :: UIScale).Scale = s
	local b = bar :: Frame
	for _, c in b:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local h = math.max(if phone then 28 else 32, minT)
	local size = if phone then 10 else 12
	local x = 0
	for _, p in list do
		local id = tonumber(p.id) or 0
		local here = id == game.PlaceId
		local word = Maps.label(id, tostring(p.name))
		local okW, tw = pcall(function()
			return TextService:GetTextSize(word, math.floor(size * UIKit.textK + 0.5), F.display, Vector2.new(1000, 100)).X
		end)
		local w = math.ceil(if okW then tw else #word * size * 0.7) + 22
		UIKit.button(b, {
			name = "Map_" .. tostring(id), text = word, style = if here then "on" else "secondary", font = F.display,
			textSize = size, size = UDim2.fromOffset(w, h), pos = UDim2.fromOffset(x, 0), radius = 8, selectable = false,
			onActivate = function()
				if here then
					return
				end
				local remote = ReplicatedStorage:FindFirstChild("MapsGo")
				if remote and remote:IsA("RemoteEvent") then
					remote:FireServer(id)
				end
			end,
		})
		x += w + GAP
	end
	b.Size = UDim2.fromOffset(math.max(0, x - GAP), h)
end

local function refresh()
	if bar then
		bar.Visible = visible()
	end
end

function MapsBarController:Start()
	if not Maps.Enabled or gui then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name = "MapsBar"
	g.ResetOnSpawn = false
	g.DisplayOrder = 49
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui = g
	local holder = Instance.new("Frame")
	holder.Name = "Root"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = g
	local sc = Instance.new("UIScale")
	sc.Parent = holder
	scale = sc
	local b = Instance.new("Frame")
	b.Name = "Bar"
	b.BackgroundTransparency = 1
	b.AnchorPoint = Vector2.new(0.5, 0)
	b.Position = UDim2.new(0.5, 0, 0, TOP)
	b.Parent = holder
	bar = b
	g.Parent = player:WaitForChild("PlayerGui")
	-- (the holder is scaled, so its own size is the screen's divided by the scale: the bar's 0.5 stays the screen's middle)
	local function fit()
		build()
		local s = sc.Scale
		holder.Size = UDim2.fromOffset(g.AbsoluteSize.X / s, g.AbsoluteSize.Y / s)
	end
	fit()
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	ReplicatedStorage:GetAttributeChangedSignal("MapsPlaces"):Connect(fit) -- (a place added to the experience: its button)
	for _, a in { "ClientMode", "Heat", "TalkActive", "FreeCam" } do
		player:GetAttributeChangedSignal(a):Connect(refresh)
	end
	refresh()
end

return MapsBarController
