--!strict
-- Roles (2026-11-09; user: "make a roblox id specific role given to people (no one yet), this is a gradient moving
-- green [TESTER] Role above a players name for players assigned to this. Also in Crews, a player that is a tester it
-- stats [TESTER] also next to their name"): roles given by Roblox UserId. The lists live here and nowhere else.
--   The server decides (Services/RoleService): as a player joins it sets the player attribute Tester = true for a
--   UserId in Roles.Testers, nothing for anyone else; clients only read it.
--   Shown: a "[TESTER]" line over the name above the character (CrewNametagController) and above the name over their
--   car (CarVisualController), and "[TESTER]" after the name in the CREW panel's member lists (CrewPanel), in flowing
--   greens (white text under a UIGradient whose colours slide, like the Aurora name; Roles.animate).
local RunService = game:GetService("RunService")

local Roles = {}

-- TESTERS: Roblox UserIds (the number in a profile link, roblox.com/users/<UserId>/profile). To add one: its UserId on a
-- line here, the name beside it. A player gets the role when they next join a server running this list.
-- 2026-11-18 (user: "give the tester role to roblox users \"OfficialZylex,0xxHOME_LANDERXX0,vMixah,7kegg,justnoint,
-- plsnobanmerbx,FrandThePro3,DesireCreative\""): the ids looked up by name in Studio (Players:GetUserIdFromNameAsync)
-- and each read back to the same name.
Roles.Testers = {
	3318048700, -- OfficialZylex
	7705430632, -- 0xxHOME_LANDERXX0
	1505219040, -- vMixah
	4119550985, -- 7kegg
	473200172, -- justnoint
	9507951447, -- plsnobanmerbx
	2227696771, -- FrandThePro3
	2409048465, -- DesireCreative
} :: { number }

Roles.Tester = {
	Attr = "Tester", -- the player attribute the server sets (true) for a tester
	Text = "[TESTER]",
	-- the flowing greens (white text under them shows these colours)
	Palette = {
		Color3.fromRGB(60, 255, 130), Color3.fromRGB(0, 196, 96), Color3.fromRGB(175, 255, 120),
		Color3.fromRGB(30, 230, 180), Color3.fromRGB(110, 240, 50),
	},
	Speed = 0.18, -- palette turns per second (the Aurora name's pace)
	Rate = 1 / 20, -- s between colour steps (the Aurora name's ~20 Hz)
	-- Studio only (RoleService, never in a live server): a Workspace attribute with UserIds ("79943553" or
	-- "1,2,3") made testers while it is set, to look at the role in a play test without listing anyone
	StudioAttr = "StudioTesters",
}

local set: { [number]: boolean } = {}
for _, id in Roles.Testers do
	set[id] = true
end

-- Is this UserId in the list?
function Roles.isTesterId(userId: any): boolean
	return set[tonumber(userId) or 0] == true
end

-- Does this player show as a tester (the server's attribute)?
function Roles.isTester(p: any): boolean
	return p ~= nil and p:GetAttribute(Roles.Tester.Attr) == true
end

-- A member listed by UserId (the CREW panel; members may be on another server or offline): the attribute while they
-- are in this server, else the list.
function Roles.testerShown(userId: any): boolean
	local id = tonumber(userId)
	if not id then
		return false
	end
	local p = game:GetService("Players"):GetPlayerByUserId(id)
	if p then
		return Roles.isTester(p)
	end
	return set[id] == true
end

-- The greens at this moment (phase in palette turns): 7 keypoints showing 0.6 of the palette across the words.
function Roles.testerSeq(phase: number): ColorSequence
	local pal = Roles.Tester.Palette
	local kps, n = {}, #pal
	for i = 0, 6 do
		local u = ((i / 6 * 0.6 + phase) % 1) * n
		local k = math.floor(u)
		table.insert(kps, ColorSequenceKeypoint.new(i / 6, pal[k % n + 1]:Lerp(pal[(k + 1) % n + 1], u - k)))
	end
	return ColorSequence.new(kps)
end

-- Client: keep a gradient flowing. One Heartbeat for all of them (a step every Tester.Rate s), connected only while
-- there are any; a gradient whose label is gone (Parent nil, e.g. destroyed) is dropped. Disabled ones are skipped.
local live: { UIGradient } = {}
local beat: RBXScriptConnection? = nil
local acc = 0
function Roles.animate(g: UIGradient)
	if table.find(live, g) then
		return
	end
	table.insert(live, g)
	g.Color = Roles.testerSeq(os.clock() * Roles.Tester.Speed)
	if beat or not RunService:IsClient() then
		return
	end
	beat = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < Roles.Tester.Rate then
			return
		end
		acc = 0
		local seq: ColorSequence? = nil
		for i = #live, 1, -1 do
			local gg = live[i]
			if gg.Parent == nil then
				table.remove(live, i)
			elseif gg.Enabled then
				seq = seq or Roles.testerSeq(os.clock() * Roles.Tester.Speed)
				gg.Color = seq :: ColorSequence
			end
		end
		if #live == 0 and beat then
			beat:Disconnect()
			beat = nil
		end
	end)
end

-- (checks) how many gradients are flowing, and whether the Heartbeat is on
function Roles.debugLive(): (number, boolean)
	return #live, beat ~= nil
end

-- Make a label read "[TESTER]" in the flowing greens: white words under a UIGradient that Roles.animate keeps moving.
function Roles.flow(l: TextLabel): TextLabel
	l.Text = Roles.Tester.Text
	l.RichText = false
	l.TextColor3 = Color3.new(1, 1, 1)
	local g = l:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
	g.Parent = l
	Roles.animate(g :: UIGradient)
	return l
end

-- A "[TESTER]" label for the names in the world (the nameplates' dark edge). props = TextLabel properties.
function Roles.testerLabel(parent: Instance?, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = "Tester"
	l.BackgroundTransparency = 1
	l.TextStrokeColor3 = Color3.fromRGB(14, 15, 18)
	l.TextStrokeTransparency = 0.35
	for k, v in props or {} do
		(l :: any)[k] = v
	end
	Roles.flow(l)
	l.Parent = parent
	return l
end

return Roles
