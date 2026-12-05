--!strict
-- MakeupService: the looks. Glam artists stream their look while they paint
-- (forwarded to the friend driving, so the driver can peek at the head on the
-- dash) and send the finished look when the ride ends. AI friends' looks are
-- painted here along HeadData's paths in the ride theme's colours.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local LookCodec = require(Shared.LookCodec)
local MakeupData = require(Shared.MakeupData)
local HeadData = require(Shared.HeadData)

local Services = script.Parent
local CarService = require(Services.CarService)

local MakeupService = {}

type Saved = { buf: buffer, final: boolean, at: number, strokes: number }
local looks: { [Player]: Saved } = {}
local finalWaiters: { [Player]: { thread } } = {}

-- What each AI artist reaches for, per theme: indices into Config theme colours.
local RECIPES = {
	pastel = { lid = 2, lips = 4, blush = 1, extra = "shimmer", sticker = 2 },
	beach = { lid = 2, lips = 1, blush = 4, extra = "freckle", sticker = 5 },
	galaxy = { lid = 1, lips = 3, blush = 3, extra = "glitter", sticker = 7 },
	candy = { lid = 2, lips = 4, blush = 1, extra = "glitter", sticker = 2 },
	fairy = { lid = 1, lips = 2, blush = 2, extra = "shimmer", sticker = 4 },
	sunset = { lid = 2, lips = 3, blush = 1, extra = "shimmer", sticker = 1 },
}

local function strokesOf(path: { { number } }?, item: number, color: Color3, size: number, strength: number, softness: number, param: number?)
	local list = {}
	for _, pts in path or {} do
		table.insert(list, {
			item = item,
			param = param or 0,
			color = color,
			size = size,
			strength = strength,
			softness = softness,
			mirror = false,
			points = table.clone(pts),
		})
	end
	return list
end

-- An AI friend's look for `themeId`. `skill` 0..1 = how complete/tidy it is.
function MakeupService:AiLook(themeId: string, seed: number, skill: number): buffer
	local rng = Random.new(seed)
	local theme = Config.themeById(themeId) or Config.Themes[1]
	local recipe = RECIPES[theme.id] or RECIPES.pastel
	local head = HeadData.get()
	local paths = head.paths
	local cols = theme.colors
	local function pick(i: number): Color3
		local c = cols[i] or cols[1]
		-- a little personal variation
		local h, s, v = c:ToHSV()
		return Color3.fromHSV((h + rng:NextNumber(-0.02, 0.02)) % 1, math.clamp(s * rng:NextNumber(0.9, 1.1), 0, 1), math.clamp(v * rng:NextNumber(0.92, 1.05), 0, 1))
	end
	local strokes = {}
	local function add(list)
		for _, s in list do
			table.insert(strokes, s)
		end
	end
	local lid = pick(recipe.lid)
	local lips = pick(recipe.lips)
	local blush = pick(recipe.blush)
	add(strokesOf(paths.lidL, 8, lid, 0.22, 0.5, 0.9))
	add(strokesOf(paths.lidR, 8, lid, 0.22, 0.5, 0.9))
	add(strokesOf(paths.cheekLine_L, 5, blush, 0.44, 0.3, 1))
	add(strokesOf(paths.cheekLine_R, 5, blush, 0.44, 0.3, 1))
	add(strokesOf(paths.lipTop, 12, lips, 0.13, 0.8, 0.35))
	add(strokesOf(paths.lipMid, 12, lips, 0.13, 0.8, 0.35))
	add(strokesOf(paths.lipLow, 12, lips, 0.13, 0.8, 0.35))
	if skill > 0.35 then
		local liner = Color3.fromRGB(32, 22, 28)
		add(strokesOf(paths.lashL, 9, liner, 0.045, 0.95, 0.1))
		add(strokesOf(paths.lashR, 9, liner, 0.045, 0.95, 0.1))
	end
	if skill > 0.55 then
		local kind = recipe.extra
		if kind == "glitter" then
			add(strokesOf(paths.lidL, 10, pick(recipe.lid), 0.18, 0.8, 0))
			add(strokesOf(paths.lidR, 10, pick(recipe.lid), 0.18, 0.8, 0))
		elseif kind == "freckle" then
			add(strokesOf(paths.cheekLine_L, 7, Color3.fromRGB(150, 98, 70), 0.2, 0.55, 0.2))
			add(strokesOf(paths.cheekLine_R, 7, Color3.fromRGB(150, 98, 70), 0.2, 0.55, 0.2))
		else
			add(strokesOf(paths.lipMid, 13, Color3.fromRGB(255, 240, 245), 0.1, 0.4, 0.8))
		end
	end
	if skill > 0.7 then
		-- one sticker near the outer corner of an eye, on the cheekbone
		local uv = head.uv.cheekR
		if uv then
			table.insert(strokes, {
				item = 16,
				param = recipe.sticker,
				color = pick(recipe.lips),
				size = 0.18,
				strength = 1,
				softness = 0,
				mirror = false,
				points = { uv[1], uv[2] - 0.012 },
			})
		end
	end
	-- a lazier artist skips some strokes
	if skill < 0.5 then
		for i = #strokes, 1, -1 do
			if rng:NextNumber() > 0.4 + skill then
				table.remove(strokes, i)
			end
		end
	end
	local accessories = {}
	if rng:NextNumber() < 0.6 then
		local acc = MakeupData.Accessories[rng:NextInteger(1, 3)]
		table.insert(accessories, acc.id)
	end
	local look = {
		skin = MakeupData.DefaultLook.skin,
		eyes = MakeupData.DefaultLook.eyes,
		hairStyle = 0,
		hairColor = MakeupData.DefaultLook.hairColor,
		accessories = accessories,
		strokes = strokes,
	}
	return LookCodec.encode(look)
end

-- A bare face: what an artist who painted nothing presents.
function MakeupService:EmptyLook(): buffer
	return LookCodec.encode({
		skin = MakeupData.DefaultLook.skin,
		eyes = MakeupData.DefaultLook.eyes,
		hairStyle = 0,
		hairColor = MakeupData.DefaultLook.hairColor,
		accessories = {},
		strokes = {},
	})
end

-- The latest look `player` sent (final or live), or nil.
function MakeupService:GetLook(player: Player): buffer?
	local s = looks[player]
	return s and s.buf
end

function MakeupService:IsFinal(player: Player): boolean
	local s = looks[player]
	return s ~= nil and s.final
end

function MakeupService:StrokeCount(player: Player): number
	local s = looks[player]
	return s and s.strokes or 0
end

function MakeupService:Clear(player: Player)
	looks[player] = nil
end

-- Yields until `player` has sent a final look or `timeout` passes.
function MakeupService:AwaitFinal(player: Player, timeout: number): buffer?
	if self:IsFinal(player) then
		return self:GetLook(player)
	end
	local list = finalWaiters[player] or {}
	finalWaiters[player] = list
	local thread = coroutine.running()
	table.insert(list, thread)
	task.delay(timeout, function()
		local l = finalWaiters[player]
		local i = l and table.find(l, thread)
		if l and i then
			table.remove(l, i)
			task.spawn(thread)
		end
	end)
	coroutine.yield()
	return self:GetLook(player)
end

local listeners: { (Player, number, boolean) -> () } = {}
-- fn(player, strokeCount, final) whenever an artist sends a look
function MakeupService:OnLook(fn: (Player, number, boolean) -> ())
	table.insert(listeners, fn)
end

local function store(player: Player, buf: buffer, final: boolean): boolean
	local look = LookCodec.decode(buf)
	if not look then
		return false
	end
	local n = #look.strokes
	looks[player] = { buf = buf, final = final, at = os.clock(), strokes = n }
	for _, fn in listeners do
		task.spawn(fn, player, n, final)
	end
	if final then
		local list = finalWaiters[player]
		finalWaiters[player] = nil
		if list then
			for _, t in list do
				task.spawn(t)
			end
		end
	end
	return true
end

-- Sends the artist's look to whoever drives their car (a player, not an AI).
local function forward(player: Player, buf: buffer)
	local car = CarService:CarOfPlayer(player)
	if not car or CarService:RoleOf(player) ~= "Artist" then
		return
	end
	local driverId = car:GetAttribute("DriverUserId")
	local driver = if type(driverId) == "number" and driverId > 0 then Players:GetPlayerByUserId(driverId) else nil
	if driver then
		Net.fire(driver, "LookUpdate", player.UserId, buf)
	end
end

function MakeupService:Init()
	Net.on("MakeupLive", function(player, buf)
		if store(player, buf, false) then
			forward(player, buf)
		end
	end)
	Net.on("MakeupSave", function(player, buf, final)
		if store(player, buf, final) then
			forward(player, buf)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		looks[p] = nil
		local list = finalWaiters[p]
		finalWaiters[p] = nil
		if list then
			for _, t in list do
				task.spawn(t)
			end
		end
	end)
end

function MakeupService:Start() end

return MakeupService
