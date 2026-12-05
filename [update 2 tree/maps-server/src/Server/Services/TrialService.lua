--!strict
-- TrialService: the free Aurora test drive (2026-10-24, user: "the free test drive with the
-- Aurora offer"). Once per server session per player, the player's own Roadster wears the whole
-- ROADSTER AURORA set (ProgressConfig.Passes.Premium: paint, rims, underglow, trail, jets, tint,
-- cabin) for SECONDS, then goes back to exactly their own look and the client shows the offer.
-- NOTHING is saved: the trial lives in server memory only and never touches the profile
-- (user: "do not touch anyones data"). VehicleService:applyLook asks `overlay` for the
-- equipped table, so every look refresh (DataService:push) keeps the set on while it runs.
-- Starts (remote AuroraTrial):
--   "auto"  the client asks after a stretch of free driving (no tutorial, menu, cutscene,
--           arrest); the server re-checks: driving its own car, not TutorialActive, not cuffed /
--           arrested.
--   "try"   the TRY chip on the shop's Aurora card; needs the car in the world.
--   "dev"   Studio only: resets this session's use and runs a DEV_SECONDS trial, owners too.
-- Never for owners of the pass. Ends: the time is up ("time" -> offer), the car is removed /
-- respawned or recalled (CallCar; "car" -> offer), anything equipped or bought (the profile's
-- equipped table changes; no offer), the pass bought (no offer), the player leaves (memory only).
-- Player attributes (server-owned): AuroraTrial = "ready" | "on" | "used" (nil for owners /
-- before the profile loads), AuroraTrialUntil = server time the trial ends (nil when off).
-- Event { type = "AuroraTrialEnd", offer = bool } tells the client to show the offer card.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local AnalyticsService = game:GetService("AnalyticsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ProgressConfig = require(Shared.ProgressConfig)
local Net = require(Shared.Net)
local DataService = require(script.Parent.DataService)

local TrialService = {}

local KEY = "Premium"
local SECONDS = 60
local DEV_SECONDS = 20

type Trial = { untilT: number, snap: { [string]: any }, conns: { RBXScriptConnection }, dev: boolean }
-- OFF since 2026-10-25 (user: "why did you give a button and people to buy the aurora, dont do that
-- i see why session time is tanking"): no "ready" attribute is ever set, so the client never auto
-- starts, shows the ring / offer card or the shop's TRY chip; trial requests are ignored.
local ENABLED = false
local trials: { [Player]: Trial } = {}
local used: { [Player]: boolean } = {}
local VehicleService: any = nil

local function vs(): any
	if not VehicleService then
		local ok, m = pcall(require, script.Parent:FindFirstChild("VehicleService") :: any)
		VehicleService = if ok then m else nil
	end
	return VehicleService
end

local function setItems(): { { slot: string, item: any } }
	return ProgressConfig.passItems(KEY, Config)
end

-- Owner = the pass is on record, or every item of the set is owned (bought elsewhere / old grant).
local function owns(profile: any): boolean
	if type(profile) ~= "table" then
		return false
	end
	if type(profile.passes) == "table" and profile.passes[KEY] == true then
		return true
	end
	local items = setItems()
	if #items == 0 then
		return false
	end
	for _, e in items do
		local o = type(profile.owned) == "table" and profile.owned[e.slot]
		if type(o) ~= "table" or not o[e.item.id] then
			return false
		end
	end
	return true
end

local function snapshot(equipped: any): { [string]: any }
	local s = {}
	for _, slot in Config.SlotOrder do
		s[slot] = type(equipped) == "table" and equipped[slot] or nil
	end
	return s
end

local function sameAs(snap: { [string]: any }, equipped: any): boolean
	for _, slot in Config.SlotOrder do
		if snap[slot] ~= (type(equipped) == "table" and equipped[slot] or nil) then
			return false
		end
	end
	return true
end

local function log(player: Player, name: string)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, name)
	end)
end

-- The attribute the client reads for the TRY chip and the auto start.
local function refresh(player: Player)
	local profile = DataService:get(player)
	local state: string? = nil
	if profile and not owns(profile) then
		state = if trials[player] then "on" elseif used[player] then "used" else "ready"
	elseif profile and trials[player] and trials[player].dev then
		state = "on"
	end
	if player:GetAttribute("AuroraTrial") ~= state then
		player:SetAttribute("AuroraTrial", state)
	end
end

-- reason: "time" | "car" | "equip" | "owned" | "left"; reapply = put the own look back now
-- (false when called from inside applyLook, which is applying it already).
local function finish(player: Player, reason: string, reapply: boolean)
	local t = trials[player]
	if not t then
		return
	end
	trials[player] = nil
	for _, c in t.conns do
		c:Disconnect()
	end
	if player.Parent ~= Players then
		return
	end
	player:SetAttribute("AuroraTrialUntil", nil)
	refresh(player)
	if reapply then
		local V = vs()
		if V and V.applyLook then
			pcall(V.applyLook, V, player)
		end
	end
	if reason == "owned" then
		log(player, "AuroraTrialBought")
	end
	Net.fire(player, "Event", { type = "AuroraTrialEnd", offer = reason == "time" or reason == "car" })
end

-- Called by VehicleService:applyLook: the equipped table to draw (the set on top while a trial
-- runs). Ends the trial when the player's own equipped changed (equip / buy) or they own the pass.
function TrialService:overlay(player: Player, equipped: any): any
	local t = trials[player]
	if not t then
		return equipped
	end
	-- this very apply draws the player's own equipped look, so finish without re-applying
	if not t.dev and owns(DataService:get(player)) then
		finish(player, "owned", false)
		return equipped
	end
	if not sameAs(t.snap, equipped) then
		finish(player, "equip", false)
		return equipped
	end
	local out = table.clone(type(equipped) == "table" and equipped or {})
	for _, e in setItems() do
		out[e.slot] = e.item.id
	end
	return out
end

function TrialService:isOn(player: Player): boolean
	return trials[player] ~= nil
end

function TrialService:start(player: Player, source: string): boolean
	if require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MapsServer")).Enabled then
		return false -- ([MAPS] Testing Server: no Robux offers)
	end
	if trials[player] then
		return false
	end
	local dev = source == "dev" and RunService:IsStudio()
	if dev then
		used[player] = nil
	end
	if used[player] then
		return false
	end
	local profile = DataService:get(player)
	if not profile or (owns(profile) and not dev) then
		return false
	end
	if player:GetAttribute("TutorialActive") == true and not dev then
		return false
	end
	if player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil then
		return false
	end
	local V = vs()
	local car = V and V.getCar and V:getCar(player)
	if not car then
		return false
	end
	if source == "auto" and car:GetAttribute("Driver") ~= player.UserId then
		return false
	end
	used[player] = true
	local secs = if dev then DEV_SECONDS else SECONDS
	local t: Trial = {
		untilT = workspace:GetServerTimeNow() + secs,
		snap = snapshot(profile.equipped),
		conns = {},
		dev = dev,
	}
	trials[player] = t
	-- recalled (CallCar sets a new cooldown): end it, the offer follows
	table.insert(t.conns, player:GetAttributeChangedSignal("CallCarReadyAt"):Connect(function()
		finish(player, "car", true)
	end))
	player:SetAttribute("AuroraTrialUntil", t.untilT)
	refresh(player)
	pcall(V.applyLook, V, player)
	log(player, if source == "try" then "AuroraTrialTry" else "AuroraTrialAuto")
	task.delay(secs, function()
		if trials[player] == t then
			finish(player, "time", true)
		end
	end)
	return true
end

function TrialService:Init()
	Net.on("AuroraTrial", function(player, source)
		if ENABLED and (source == "auto" or source == "try" or source == "dev") then
			TrialService:start(player, source)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local t = trials[player]
		if t then
			for _, c in t.conns do
				c:Disconnect()
			end
		end
		trials[player] = nil
		used[player] = nil
	end)
end

function TrialService:Start()
	if not ENABLED then
		return
	end
	local V = vs()
	if V and V.CarRemoved then
		V.CarRemoved:Connect(function(player: Player)
			if trials[player] then
				finish(player, "car", false) -- no car to draw on; a new car spawns in the own look
			end
		end)
	end
	-- the TRY chip / auto start follow ownership (passes sync on join, purchases) every 2 s
	task.spawn(function()
		while true do
			for _, p in Players:GetPlayers() do
				pcall(refresh, p)
			end
			task.wait(2)
		end
	end)
end

return TrialService
