--!strict
--[[
	BankHeistService: the server's side of the bank job (2026-11-20, user: "bank also needs a system where players have to go
	through a lazer obvstical course, take a diamond , escape the building and escape police for x amount of time", "5k every
	15 min"). Every number and the course are Shared/BankHeist's.

	The laser course itself is judged by each player's own client (Controllers/BankHeistController: a touched beam puts them
	back at the lobby door); nothing is paid for it, so the server does not re-check it. What the server decides:
	  * taking the diamond (remote BankDiamond): on foot, alive, within Diamond.serverReach of the podium, at least MinRun s
	    after they last stood in the lobby (a walk through the hall takes longer), not in the tutorial or a race, and the job
	    ready (MissionService.cooldownLeft: never cleared, or Cooldown s since the last clear, saved in the profile). Then the
	    player attribute BankDiamond = true: they carry it (their client hides the gem and switches its beams off).
	  * the getaway: carrying it, their body leaves the building (BankHeist.Bounds) -> MissionService.startDirect(bankjob):
	    the chase quest (ESCAPE Escape s, the bar across the top, MISSION COMPLETE + Reward, or MISSION FAILED when caught).
	    Refused (a race lobby they walked into, cuffs): the diamond is lost, nothing else.
	  * the diamond is lost, with no cooldown, when they die or leave before getting out.
	Player attributes (read by the client): BankDiamond (true while carried inside), BankReadyAt (server unix time the job is
	ready again for this player; nil = ready now).
	API (tests): BankHeistService.debug(player) -> { holding, lobbyAt, readyAt }.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local BankHeist = require(Shared:WaitForChild("BankHeist"))

local BankHeistService = {}

type Rec = { holding: boolean, lobbyAt: number?, readyAt: number? }
local recs: { [Player]: Rec } = {}

local function svc(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

local function recOf(player: Player): Rec
	local r = recs[player]
	if not r then
		r = { holding = false, lobbyAt = nil, readyAt = nil }
		recs[player] = r
	end
	return r
end

-- The player's root on foot: alive, not in a seat. nil otherwise.
local function onFoot(player: Player): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 or hum.SeatPart then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function setHolding(player: Player, r: Rec, on: boolean)
	if r.holding ~= on then
		r.holding = on
		player:SetAttribute("BankDiamond", if on then true else nil)
	end
end

local function onDiamond(player: Player)
	local r = recOf(player)
	local origin = BankHeist.origin()
	local root = onFoot(player)
	if r.holding or not origin or not root then
		return
	end
	if player:GetAttribute("TutorialActive") or player:GetAttribute("RaceState") ~= nil then
		return
	end
	if player:GetAttribute("MissionId") == BankHeist.MissionId then
		return -- (the getaway is already on)
	end
	local D = BankHeist.Diamond
	if (root.Position - BankHeist.toWorld(origin, D.u, D.y, D.d)).Magnitude > D.serverReach then
		return
	end
	if not r.lobbyAt or os.clock() - r.lobbyAt < BankHeist.MinRun then
		return -- (never seen in the lobby, or from the lobby to the vault faster than anyone can walk it)
	end
	local MS = svc("MissionService")
	local left = MS and MS.cooldownLeft and MS.cooldownLeft(player, BankHeist.MissionId)
	if left ~= 0 then
		return -- (on its cooldown, or the profile not loaded)
	end
	setHolding(player, r, true)
end

local acc, slow = 0, 0
local function step(dt: number)
	acc += dt
	if acc < 0.2 then
		return
	end
	acc = 0
	slow += 1
	local origin = BankHeist.origin()
	if not origin then
		return
	end
	local MS = svc("MissionService")
	local hall = BankHeist.Hall
	for _, player in Players:GetPlayers() do
		local r = recOf(player)
		local root = onFoot(player)
		if root then
			-- in the lobby (south of the hall, inside): the walk to the vault starts here
			local u, _, d = BankHeist.toLocal(origin, root.Position)
			if d < hall.d0 - 1 and BankHeist.inside(origin, root.Position) then
				r.lobbyAt = os.clock()
			end
		end
		if r.holding then
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local body = char and char:FindFirstChild("HumanoidRootPart")
			if not hum or hum.Health <= 0 or not body or not body:IsA("BasePart") then
				setHolding(player, r, false) -- (died or gone: the diamond is lost, no cooldown)
			elseif not BankHeist.inside(origin, body.Position) then
				setHolding(player, r, false)
				r.lobbyAt = nil
				if MS and MS.startDirect then
					local ok, started, why = pcall(MS.startDirect, player, BankHeist.MissionId)
					if not ok then
						warn("[BankHeistService] startDirect", started)
					elseif not started then
						warn("[BankHeistService] getaway refused:", why)
					end
				end
			end
		end
		-- when the job is ready again for this player (once a second)
		if slow % 5 == 0 and MS and MS.cooldownLeft then
			local ok, left = pcall(MS.cooldownLeft, player, BankHeist.MissionId)
			local at: number? = nil
			if ok and type(left) == "number" and left > 0 then
				at = os.time() + left
			end
			if at ~= r.readyAt and not (at and r.readyAt and math.abs(at - r.readyAt) <= 1) then
				r.readyAt = at
				player:SetAttribute("BankReadyAt", at)
			end
		end
	end
end

function BankHeistService.debug(player: Player): any
	local r = recs[player]
	return if r then { holding = r.holding, lobbyAt = r.lobbyAt, readyAt = r.readyAt } else nil
end

function BankHeistService:Init()
	Net.on("BankDiamond", onDiamond)
end

function BankHeistService:Start()
	Players.PlayerRemoving:Connect(function(player)
		recs[player] = nil
	end)
	RunService.Heartbeat:Connect(step)
end

return BankHeistService
