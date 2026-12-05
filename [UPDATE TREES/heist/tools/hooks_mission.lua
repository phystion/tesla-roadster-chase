-- MISSION agent's hooks into existing game scripts (heist copy only; run through tools/hook.lua).
-- NetDefs: the mission remotes (DESIGN.md "Server <-> client"). DataService: the `missions` profile field's owner row.
-- AChassis.Arcade: the FLY floor (MissionService's FlyFloor attribute) in the hover rule.
-- ChaseService / Hud / BustedScreen: chase quests (Missions.ChaseRules: the quest's own cops; no $ HUD while one runs).
return {
	{
		path = "ReplicatedStorage.Shared.NetDefs",
		find = "ClaimDaily = { rate = 1, args = {} },",
		mode = "after",
		text = "\n\t\t-- missions (heist; MissionService): accept the offer a talk just made (mission id; the server re-checks range,"
			.. "\n\t\t-- prerequisite, cooldown) / quit the active mission (the HUD's X)"
			.. "\n\t\tMissionAccept = { rate = 2, args = { \"string\" } },"
			.. "\n\t\tMissionQuit = { rate = 1, args = {} },",
		marker = "MissionAccept = {",
	},
	{
		path = "ReplicatedStorage.Shared.NetDefs",
		find = "\"PedHitFx\",",
		mode = "before",
		text = "\"Mission\", -- (kind, data) missions (heist; MissionService): start / got / ring / complete / fail / quit / state\n\t\t",
		marker = "\"Mission\", --",
	},
	{
		path = "ReplicatedStorage.Shared.NetDefs",
		find = "ClaimFreeReward = { rate = 1, args = {} },",
		mode = "after",
		text = "\n\t\t-- missions (heist; MissionService): talk to a person (npc id) -> { ok, npc, convo, offer?, reward?, time?, ... }"
			.. "\n\t\t-- or { ok = false, reason = \"far\" | \"chase\" | \"busy\" | \"tutorial\" }"
			.. "\n\t\tMissionTalk = { rate = 2, args = { \"string\" } },",
		marker = "MissionTalk = {",
	},
	{
		path = "ServerScriptService.Services.DataService",
		find = "tutorial = \"TutorialService\",",
		mode = "after",
		text = "\n\tmissions = \"MissionService\", -- (heist) { done, last, best } per mission id",
		marker = "missions = \"MissionService\"",
	},
	-- Arcade (FLY over a sky run's gaps, 2026-11-06 round 4): MissionService's player attribute FlyFloor (a world Y, the
	-- checkpoint pad's top) cached on this client; while it is a number the hover rule measures the height from it too
	{
		path = "ReplicatedStorage.Shared.AChassis.Arcade",
		find = "local Arcade = {}",
		mode = "after",
		text = "\n\n-- heist (MISSION): MissionService's player attribute FlyFloor (a world Y: the checkpoint pad's top on a sky run"
			.. "\n-- with pads). While it is a number, FLY's hover rule measures the height above it too, so the jets climb over the"
			.. "\n-- gap to the next pad; nil = the old rule. Cached: read only when the attribute changes."
			.. "\nlocal heistFlyFloor: number? = nil"
			.. "\ndo"
			.. "\n\tlocal lp = Players.LocalPlayer"
			.. "\n\tif lp then"
			.. "\n\t\tlocal function readFloor()"
			.. "\n\t\t\tlocal v = lp:GetAttribute(\"FlyFloor\")"
			.. "\n\t\t\theistFlyFloor = if type(v) == \"number\" then v else nil"
			.. "\n\t\tend"
			.. "\n\t\treadFloor()"
			.. "\n\t\tlp:GetAttributeChangedSignal(\"FlyFloor\"):Connect(readFloor)"
			.. "\n\tend"
			.. "\nend",
		marker = "local heistFlyFloor",
	},
	{
		path = "ReplicatedStorage.Shared.AChassis.Arcade",
		find = "if a.height > F.MaxHeight or cf.Position.Y > top then",
		mode = "replace",
		text = "local hoverH = if heistFlyFloor"
			.. "\n\t\t\tthen math.min(a.height, math.max(0, cf.Position.Y - (a.tune.Rig.ChassisY or 2) - heistFlyFloor))"
			.. "\n\t\t\telse a.height -- (heist: the FLY floor)"
			.. "\n\t\tif hoverH > F.MaxHeight or cf.Position.Y > top then",
		marker = "local hoverH = if heistFlyFloor",
	},
	-- CHASE QUESTS (2026-11-06; Missions.ChaseRules, MissionService.chaseOverride): ChaseService.override gives a
	-- chase quest's chase its own cops, at the chase's start and as its stage moves on (Admin Abuse's two anchors)
	{
		path = "ServerScriptService.Services.ChaseService",
		find = "\tst.d = CC.weakened(st.d, share)\n",
		mode = "after",
		text = "\tif ChaseService.override then -- (heist MISSION: a chase quest's own cops, MissionService.chaseOverride / Missions.ChaseRules)"
			.. "\n\t\tlocal od, oname = ChaseService.override(player)"
			.. "\n\t\tif od then"
			.. "\n\t\t\tst.d = od"
			.. "\n\t\t\tst.name = oname or st.name"
			.. "\n\t\t\tname = st.name"
			.. "\n\t\t\tst.firstChase = od.First == true"
			.. "\n\t\t\tst.ease = nil"
			.. "\n\t\tend"
			.. "\n\tend\n",
		marker = "a chase quest's own cops, MissionService.chaseOverride",
	},
	{
		path = "ServerScriptService.Services.ChaseService",
		find = "\t\tlocal level = CC.level(d, seconds - (st.levelBase or 0))\n",
		mode = "before",
		text = "\t\tif ChaseService.override then -- (heist MISSION: a chase quest's stage moves on, MissionService.chaseOverride)"
			.. "\n\t\t\tlocal od, oname = ChaseService.override(player)"
			.. "\n\t\t\tif od and od ~= st.d then"
			.. "\n\t\t\t\tst.d, d = od, od"
			.. "\n\t\t\t\tst.name = oname or st.name"
			.. "\n\t\t\tend"
			.. "\n\t\tend\n",
		marker = "a chase quest's stage moves on",
	},
	-- the POLICE picker during a chase quest: another mode changes nothing, NO POLICE ends the quest's chase (MissionService
	-- then quits the quest). MissionService's own calls (fromProfile = true) go through as before.
	{
		path = "ServerScriptService.Services.ChaseService",
		find = "\tlocal st = stateOf(player)\n\tif st.mode == mode and not fromProfile then\n",
		mode = "before",
		text = "\tif ChaseService.override and not fromProfile then -- (heist MISSION: a chase quest's chase holds its own rules)"
			.. "\n\t\tlocal od = ChaseService.override(player)"
			.. "\n\t\tif od then"
			.. "\n\t\t\tlocal st0 = states[player]"
			.. "\n\t\t\tif mode == \"None\" and st0 and st0.heat > 0 then"
			.. "\n\t\t\t\tendChase(player, st0) -- (no fine; MissionService sees it end and quits the quest)"
			.. "\n\t\t\tend"
			.. "\n\t\t\treturn"
			.. "\n\t\tend"
			.. "\n\tend\n",
		marker = "a chase quest's chase holds its own rules",
	},
	{
		path = "ServerScriptService.Services.ChaseService",
		find = "Net.fire(player, \"Event\", { type = \"Busted\", earned = earned, fined = fined, net = earned - fined, difficulty = name, time = math.floor(seconds) })",
		mode = "replace",
		text = "Net.fire(player, \"Event\", { type = \"Busted\", earned = earned, fined = fined, net = earned - fined, difficulty = name, time = math.floor(seconds), mission = d.MissionChase }) -- (heist MISSION: mission = a chase quest's)",
		marker = "mission = d.MissionChase",
	},
	-- BustedScreen: a chase quest's catch has no money lines (no pot, no fine)
	{
		path = "StarterPlayer.StarterPlayerScripts.UI.BustedScreen",
		find = "\tmoneyLine(1, \"+\" .. UIKit.commas(math.floor(num(evt.earned) + 0.5)) .. \"  EARNED\", Color3.new(1, 1, 1), \"cash\")\n\tmoneyLine(2, \"-\" .. UIKit.commas(math.floor(num(evt.fined) + 0.5)) .. \"  FINE\", RED, \"cash\")\n",
		mode = "replace",
		text = "\tif not evt.mission then -- (heist MISSION: a chase quest's catch shows no money lines: no pot, no fine)"
			.. "\n\t\tmoneyLine(1, \"+\" .. UIKit.commas(math.floor(num(evt.earned) + 0.5)) .. \"  EARNED\", Color3.new(1, 1, 1), \"cash\")"
			.. "\n\t\tmoneyLine(2, \"-\" .. UIKit.commas(math.floor(num(evt.fined) + 0.5)) .. \"  FINE\", RED, \"cash\")"
			.. "\n\tend\n",
		marker = "a chase quest's catch shows no money lines",
	},
	-- Hud, while the player attribute MissionChase is set (a chase quest; user: "during this chase dont have a +$ hud"):
	-- no centre x multiplier, no $ / x popups (word-only ones stay), no pops over EARNED, no EARNED row
	{
		path = "StarterPlayer.StarterPlayerScripts.UI.Hud",
		find = "\tlocal air = m > 1.001 and driving\n",
		mode = "replace",
		text = "\tlocal air = m > 1.001 and driving and not (pl and pl:GetAttribute(\"MissionChase\") == true) -- (heist MISSION: a chase quest shows no x multiplier)\n",
		marker = "a chase quest shows no x multiplier",
	},
	{
		path = "StarterPlayer.StarterPlayerScripts.UI.Hud",
		find = "function Hud:popup(name: string?, amount: string?, color: Color3, mult: number?, amountColor: Color3?, bare: boolean?)\n\tlocal P = self.ui.phone\n",
		mode = "after",
		text = "\tif self.ui.player and self.ui.player:GetAttribute(\"MissionChase\") == true and ((amount and (string.find(amount, \"$\", 1, true) or string.sub(amount, 1, 1) == \"x\")) or (type(mult) == \"number\" and mult > 1)) then"
			.. "\n\t\treturn -- (heist MISSION: a chase quest has no $ or x popups; word-only ones stay)"
			.. "\n\tend\n",
		marker = "a chase quest has no $ or x popups",
	},
	{
		path = "StarterPlayer.StarterPlayerScripts.UI.Hud",
		find = "\telseif kind == \"Income\" and evt.chase then\n",
		mode = "replace",
		text = "\telseif kind == \"Income\" and evt.chase and not (self.ui.player and self.ui.player:GetAttribute(\"MissionChase\") == true) then -- (heist MISSION: no pops over EARNED in a chase quest)\n",
		marker = "no pops over EARNED in a chase quest",
	},
	{
		path = "StarterPlayer.StarterPlayerScripts.UI.Hud",
		find = "\tui:_put(self.earnRow, \"Visible\", chase)\n",
		mode = "replace",
		text = "\tui:_put(self.earnRow, \"Visible\", chase and not (player and player:GetAttribute(\"MissionChase\") == true)) -- (heist MISSION: a chase quest has no EARNED)\n",
		marker = "a chase quest has no EARNED",
	},
	{
		path = "StarterPlayer.StarterPlayerScripts.UI.Hud",
		find = "\tui:_put(self.fineRow, \"Visible\", chase)\n",
		mode = "replace",
		text = "\tui:_put(self.fineRow, \"Visible\", chase and not (player and player:GetAttribute(\"MissionChase\") == true)) -- (heist MISSION: a chase quest has no FINE either)\n",
		marker = "a chase quest has no FINE either",
	},
	-- the caught bar (the cuffs) 8 px under the chase bar, never behind it (MissionChaseBar's MissionBarBottom, screen px);
	-- back at its own place when that isn't set
	{
		path = "StarterPlayer.StarterPlayerScripts.UI.Hud",
		find = "\tlocal showCaught = a.PullOver ~= nil or a.Arrest ~= nil\n\tui:_put(self.caught, \"Visible\", showCaught)\n",
		mode = "after",
		text = "\t-- (heist MISSION: a chase quest's bar at the top centre; the caught bar goes 8 px below it: MissionBarBottom, screen px)"
			.. "\n\tif showCaught and self.centreTop then"
			.. "\n\t\tlocal c = self.caught"
			.. "\n\t\tlocal y = self.centreTop"
			.. "\n\t\tlocal rb = player and player:GetAttribute(\"MissionBarBottom\")"
			.. "\n\t\tif type(rb) == \"number\" and c.Size.Y.Offset > 0 and c.Parent then"
			.. "\n\t\t\tlocal k = c.AbsoluteSize.Y / c.Size.Y.Offset"
			.. "\n\t\t\tif k > 0 then"
			.. "\n\t\t\t\ty = math.max(y, math.ceil((rb + 8 - (c.Parent :: any).AbsolutePosition.Y) / k))"
			.. "\n\t\t\tend"
			.. "\n\t\tend"
			.. "\n\t\tui:_put(c, \"Position\", UDim2.new(0.5, 0, 0, y))"
			.. "\n\tend\n",
		marker = "the caught bar goes 8 px below it: MissionBarBottom",
	},
	-- phones, a chase quest (user: "the police during this time will be under the right side map for mobile since thats
	-- the only one being moved"): the POLICE button (and its picker) under the minimap, right-aligned with it; back after
	{
		path = "StarterPlayer.StarterPlayerScripts.UI.Hud",
		find = "function Hud:step(t: number, dt: number): boolean\n",
		mode = "before",
		text = "-- (heist MISSION) phones, a chase quest: POLICE and its picker move under the minimap, right-aligned with it (below the DAILY"
			.. "\n-- cell / day-night badge when those show there), so the chase bar has the top centre; on = false puts them back"
			.. "\nfunction Hud:missionPolice(on: boolean)"
			.. "\n\tlocal mp = self.missionPoliceHolder"
			.. "\n\tif on == (mp ~= nil) then"
			.. "\n\t\tif mp then"
			.. "\n\t\t\tlocal mm = self.minimap and self.minimap.root"
			.. "\n\t\t\tlocal y = self.topR or self.top"
			.. "\n\t\t\tif mm then"
			.. "\n\t\t\t\ty = mm.Position.Y.Offset + mm.Size.Y.Offset"
			.. "\n\t\t\t\tfor _, n in { \"DayNight\", \"DailyCell\" } do"
			.. "\n\t\t\t\t\tlocal g = mm.Parent and mm.Parent:FindFirstChild(n)"
			.. "\n\t\t\t\t\tif g and g:IsA(\"GuiObject\") and g.Visible then"
			.. "\n\t\t\t\t\t\ty = math.max(y, g.Position.Y.Offset + g.Size.Y.Offset)"
			.. "\n\t\t\t\t\tend"
			.. "\n\t\t\t\tend"
			.. "\n\t\t\tend"
			.. "\n\t\t\tlocal want = UDim2.new(1, -self.mR, 0, y + 8)"
			.. "\n\t\t\tif mp.Position ~= want then"
			.. "\n\t\t\t\tmp.Position = want"
			.. "\n\t\t\tend"
			.. "\n\t\tend"
			.. "\n\t\treturn"
			.. "\n\tend"
			.. "\n\tif on then"
			.. "\n\t\tlocal holder = frame(self.root, { Name = \"MissionPolice\", AnchorPoint = Vector2.new(1, 0), AutomaticSize = XY, Size = UDim2.fromOffset(0, 0), ZIndex = 3 })"
			.. "\n\t\tlist(holder, \"y\", if self.ui.phone then 6 else 8, Enum.HorizontalAlignment.Right)"
			.. "\n\t\tself.missionPoliceWas = { heat = self.heatButton.Parent, heatOrder = self.heatButton.LayoutOrder, picker = self.picker.Parent, pickerOrder = self.picker.LayoutOrder }"
			.. "\n\t\tself.missionPoliceHolder = holder"
			.. "\n\t\tself.heatButton.LayoutOrder = 1"
			.. "\n\t\tself.heatButton.Parent = holder"
			.. "\n\t\tself.picker.LayoutOrder = 2"
			.. "\n\t\tself.picker.Parent = holder"
			.. "\n\t\tself:missionPolice(true) -- (placed)"
			.. "\n\telse"
			.. "\n\t\tlocal was = self.missionPoliceWas"
			.. "\n\t\tif was then"
			.. "\n\t\t\tself.heatButton.Parent = was.heat"
			.. "\n\t\t\tself.heatButton.LayoutOrder = was.heatOrder"
			.. "\n\t\t\tself.picker.Parent = was.picker"
			.. "\n\t\t\tself.picker.LayoutOrder = was.pickerOrder"
			.. "\n\t\tend"
			.. "\n\t\tif mp then"
			.. "\n\t\t\tmp:Destroy()"
			.. "\n\t\tend"
			.. "\n\t\tself.missionPoliceHolder, self.missionPoliceWas = nil, nil"
			.. "\n\tend"
			.. "\nend"
			.. "\n\n",
		marker = "function Hud:missionPolice(on: boolean)",
	},
	{
		path = "StarterPlayer.StarterPlayerScripts.UI.Hud",
		find = "\tif self.topRight then\n\t\tlocal x = self:topRightX(self:coreListOn())\n",
		mode = "before",
		text = "\tself:missionPolice(ui.phone == true and player ~= nil and player:GetAttribute(\"MissionChase\") == true and not hidden) -- (heist MISSION: phones, a chase quest)\n",
		marker = "self:missionPolice(ui.phone == true",
	},
}
