-- Admin Abuse: the one-line hooks in existing scripts, applied with a plain find-and-replace that refuses anything unexpected.
-- PORT.md lists the same lines. Safe to run twice (a hook already in is left alone).
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")

local HOOKS = {
	{
		path = { "ReplicatedStorage", "Shared", "NetDefs" },
		find = "\t\tClaimDaily = { rate = 1, args = {} },\n",
		put = "\t\tClaimDaily = { rate = 1, args = {} },\n\t\tAdminAbuse = { rate = 8, args = { \"string\" } }, -- the admin panel's commands (AdminAbuseService: admins only, the rest logged)\n\t\tAdminCine = { rate = 3, args = { \"string\", \"string\" } }, -- my client about its own Admin Abuse film: \"freeze\" | \"skip\" | \"done\", film id\n",
		mark = "AdminCine = {",
	},
	{
		path = { "ReplicatedStorage", "Shared", "NetDefs" },
		find = "\t\t\"PedHitFx\", -- { victim, car?, traffic?, pos, speed } someone on foot was hit: thud there; the car's driver reacts\n",
		put = "\t\t\"PedHitFx\", -- { victim, car?, traffic?, pos, speed } someone on foot was hit: thud there; the car's driver reacts\n\t\t\"AdminAbuse\", -- (\"message\" | \"rsvp\", data): Admin Abuse one-shots (AdminAbuseController)\n",
		mark = "\"AdminAbuse\", --",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "Controllers", "MenuController" },
		find = "\t\tif inIntro then\n\t\t\treturn -- the premiere cinematic owns the camera and ClientMode \"Intro\"\n",
		put = "\t\tif inIntro or player:GetAttribute(\"AdminCine\") then\n\t\t\treturn -- the premiere cinematic (or Admin Abuse's) owns the camera and ClientMode\n",
		mark = "GetAttribute(\"AdminCine\")",
	},
	{
		path = { "ServerScriptService", "Services", "ChaseService" },
		find = "\treturn if type(m) == \"number\" and m == m and m >= 1 and m <= 10 then m else 1\n",
		put = "\treturn (if type(m) == \"number\" and m == m and m >= 1 and m <= 10 then m else 1) * AdminAbuseState.cashMulti() -- (x the Admin Abuse $ multiplier)\n",
		mark = "AdminAbuseState.cashMulti",
	},
	{
		path = { "ServerScriptService", "Services", "ChaseService" },
		find = "local SafeZone = require(Shared:WaitForChild(\"SafeZone\"))\n",
		-- (11-06 later, for the live port: x1 where the module isn't there, so the game's own checks on a stand-in Shared, build\tools\police_sim.lua,
		-- keep running; in the game it's always there)
		put = "local SafeZone = require(Shared:WaitForChild(\"SafeZone\"))\n"
			.. "local AdminAbuseState = (function() -- (Admin Abuse's $ multiplier; a plain x1 where the module isn't there, as on a check's stand-in Shared)\n"
			.. "\tlocal ok, m = pcall(function()\n"
			.. "\t\treturn require(Shared:WaitForChild(\"AdminAbuse\"):WaitForChild(\"State\"))\n"
			.. "\tend)\n"
			.. "\treturn if ok and type(m) == \"table\" then m else { cashMulti = function() return 1 end }\n"
			.. "end)()\n",
		mark = "local AdminAbuseState",
	},
	-- RUN FOR REWARDS (Lib/AdminRun): the run's cops by its stage and the car, at a chase's start and as the stage moves on
	{
		path = { "ServerScriptService", "Services", "ChaseService" },
		find = "\tst.d = CC.weakened(st.d, share)\n",
		put = "\tst.d = CC.weakened(st.d, share)\n\tif ChaseService.override then -- (Admin Abuse's run: its cops by its stage and the car, Lib/AdminRun)\n\t\tlocal od, oname = ChaseService.override(player)\n\t\tif od then\n\t\t\tst.d = od\n\t\t\tst.name = oname or st.name\n\t\tend\n\tend\n",
		mark = "Admin Abuse's run: its cops",
	},
	{
		path = { "ServerScriptService", "Services", "ChaseService" },
		find = "\t\tlocal level = CC.level(d, seconds - (st.levelBase or 0))\n",
		put = "\t\tif ChaseService.override then -- (Admin Abuse's run: the stage moves on as the run does, Lib/AdminRun)\n\t\t\tlocal od, oname = ChaseService.override(player)\n\t\t\tif od and od ~= st.d then\n\t\t\t\tst.d, d = od, od\n\t\t\t\tst.name = oname or st.name\n\t\t\tend\n\t\tend\n\t\tlocal level = CC.level(d, seconds - (st.levelBase or 0))\n",
		mark = "the stage moves on as the run does",
	},
	-- the run hides the HUD but what you drive with (AdminAbuseController sets the attribute on this client)
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "UI", "Hud" },
		find = "\t\t\tui:_put(g, \"Visible\", not hidden)\n",
		put = "\t\t\tui:_put(g, \"Visible\", not hidden and not (player and player:GetAttribute(\"AdminRunHud\") == true)) -- (Admin Abuse's run: nothing but driving)\n",
		mark = "AdminRunHud",
	},
	-- the run's prize: the exclusive paint, its rarity, and how the garage shows it (only to those who have it; locked, the event's name)
	{
		path = { "ReplicatedStorage", "Shared", "Config" },
		find = "\t\t{ id = \"Career\", name = \"Career Yellow\", color = { 255, 200, 20 }, accent = { 255, 210, 60 }, rarity = \"Career\", career = true },\n",
		put = "\t\t{ id = \"Career\", name = \"Career Yellow\", color = { 255, 200, 20 }, accent = { 255, 210, 60 }, rarity = \"Career\", career = true },\n\t\t-- Admin Blue (2026-11-05, Admin Abuse's run: \"30 minutes the player gets an exclusive car paint\"; blue since 11-06: \"blue paint special thats\n\t\t-- in admin abuse and add it to shop only for people that have it\"): no price, no crate, no pass; only the run's last mark gives it (Lib/AdminRun).\n\t\t-- `event` = the garage's words for how you get it; its card shows only to those who have it. (id \"Blaze\": it was an orange Admin Blaze.)\n\t\t-- A moving paint since 11-06 (\"that should be a moving rare texture ... have it have a cool blue color\"): Visuals GALAXY \"AdminBlue\"\n\t\t-- (shield badges with a lightning bolt over blue curtains since 11-06 later) drifting over this deep blue base, its shop bucket MenuKit.BucketGalaxy.AdminBlue.\n\t\t{ id = \"Blaze\", name = \"Admin Blue\", galaxy = \"AdminBlue\", color = { 8, 24, 78 }, accent = { 70, 225, 255 }, rarity = \"Event\", event = \"Admin Abuse event\" },\n",
		mark = "id = \"Blaze\"",
	},
	{
		path = { "ReplicatedStorage", "Shared", "ProgressConfig" },
		find = "\tCareer = { color = { 255, 196, 40 }, refund = 20000, gradient = { { 255, 226, 96 }, { 255, 170, 20 }, { 255, 238, 140 } } },\n",
		put = "\tCareer = { color = { 255, 196, 40 }, refund = 20000, gradient = { { 255, 226, 96 }, { 255, 170, 20 }, { 255, 238, 140 } } },\n\t-- Event (2026-11-05): Admin Abuse's run prize (Admin Blue), never in a crate or for sale; blue and cyan like the paint (11-06; was orange).\n\tEvent = { color = { 60, 150, 255 }, refund = 20000, gradient = { { 18, 70, 220 }, { 70, 225, 255 }, { 30, 110, 255 } } },\n",
		mark = "\tEvent = {",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "UI", "Garage" },
		find = "\telseif item.career then\n\t\t-- the career's last prize (Career Yellow): not for sale, not in a crate\n",
		put = "\telseif item.career or item.event then\n\t\t-- the career's last prize (Career Yellow), an event's (Admin Blaze): not for sale, not in a crate\n",
		mark = "item.career or item.event",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "UI", "Garage" },
		find = "\t\telseif item.career then \"Finish the career\"\n",
		put = "\t\telseif item.event then item.event\n\t\telseif item.career then \"Finish the career\"\n",
		mark = "elseif item.event then item.event",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "UI", "Garage" },
		find = "\tif item.career then\n\t\t-- unlocked only by the career's last quest",
		put = "\tif item.event then\n\t\t-- an event's prize (Admin Blaze): only that event gives it\n\t\tself.action = self:actionButton(card, y, {\n\t\t\tname = \"Action\", kind = \"secondary\", text = \"EVENT\", textColor = MP.white,\n\t\t\tdrawIcon = function(parent, size, color)\n\t\t\t\treturn ShopIcons.draw(\"lock\", parent, math.floor(size * 0.9), MP.white)\n\t\t\tend,\n\t\t\tonActivate = function() end,\n\t\t})\n\t\treturn\n\tend\n\tif item.career then\n\t\t-- unlocked only by the career's last quest",
		mark = "an event's prize (Admin Blaze): only that event",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "UI", "Garage" },
		find = "\tfor _, item in catalog do\n\t\tlocal btn = self:card(\"Swatch_\" .. item.id, function()\n",
		put = "\tfor _, item in catalog do\n\t\tif item.event and not isOwned(profile, cat, item) then\n\t\t\tcontinue -- an event's prize shows only to those who have it (11-06: \"add it to shop only for people that have it\")\n\t\tend\n\t\tlocal btn = self:card(\"Swatch_\" .. item.id, function()\n",
		mark = "an event's prize shows only to those who have it",
	},
	-- the run hides the x multiplier in the middle and the $ / x popups too (user: "the x multi make sure it doesnt show up same with the $ text notifications")
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "UI", "Hud" },
		find = "\tlocal air = m > 1.001 and driving\n",
		put = "\tlocal air = m > 1.001 and driving and not (pl and pl:GetAttribute(\"AdminRunHud\") == true) -- (Admin Abuse's run: no x multiplier)\n",
		mark = "Admin Abuse's run: no x multiplier",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "UI", "Hud" },
		find = "function Hud:popup(name: string?, amount: string?, color: Color3, mult: number?, amountColor: Color3?, bare: boolean?)\n\tlocal P = self.ui.phone\n",
		put = "function Hud:popup(name: string?, amount: string?, color: Color3, mult: number?, amountColor: Color3?, bare: boolean?)\n\tlocal P = self.ui.phone\n\tif self.ui.player and self.ui.player:GetAttribute(\"AdminRunHud\") == true and ((amount and (string.find(amount, \"$\", 1, true) or string.sub(amount, 1, 1) == \"x\")) or (type(mult) == \"number\" and mult > 1)) then\n\t\treturn -- (Admin Abuse's run: no $ or x popups)\n\tend\n",
		mark = "Admin Abuse's run: no $ or x popups",
	},
	-- THE INTRO'S PEOPLE AS R15 AVATARS (Shared/IntroCast, user 2026-11-05: "change intro animation so its r16 characters like in the animation for the admin abuse animation")
	{
		path = { "ReplicatedStorage", "Shared", "Cinematic" },
		find = "local Cinematic = {}\nCinematic.__index = Cinematic\n",
		put = "local Cinematic = {}\nCinematic.__index = Cinematic\n-- The premiere's people as dressed R15 avatars (Shared/IntroCast, 2026-11-05); without it the part people below stay.\nlocal IntroCast = nil\ndo\n\tlocal m = script.Parent:FindFirstChild(\"IntroCast\")\n\tif m then\n\t\tlocal ok, cast = pcall(require, m)\n\t\tIntroCast = if ok then cast else nil\n\tend\nend\n",
		mark = "local IntroCast = nil",
	},
	{
		path = { "ReplicatedStorage", "Shared", "Cinematic" },
		find = "function Cinematic:prepare()\n\tlocal player = Players.LocalPlayer\n",
		put = "function Cinematic:prepare()\n\tlocal player = Players.LocalPlayer\n\tif IntroCast and not self.castTried then pcall(IntroCast.warm) end -- (IntroCast: the R15 people start building now, once a premiere; attached at the end of prepare)\n",
		mark = "pcall(IntroCast.warm)",
	},
	{
		path = { "ReplicatedStorage", "Shared", "Cinematic" },
		find = "\tself.vmax = path.length/(self.getaway - BURN)\n\tself:_stageReset()\n",
		put = "\tself.vmax = path.length/(self.getaway - BURN)\n\tif IntroCast and not self.castTried then\n\t\t-- (IntroCast: waits for the R15 people, at most IntroCast.Config.Wait s from the start; then they stand in for the part people)\n\t\tself.castTried = true\n\t\tlocal okCast, castErr = pcall(IntroCast.attach, self.stage)\n\t\tif not okCast then warn(\"[Cinematic] intro cast: \"..tostring(castErr)) end\n\tend\n\tself:_stageReset()\n",
		mark = "pcall(IntroCast.attach",
	},
	{
		path = { "ReplicatedStorage", "Shared", "Cinematic" },
		find = "function Cinematic:_posePresenter(p)\n\tlocal st = self.stage\n\tlocal rig = st.presenter\n",
		put = "function Cinematic:_posePresenter(p)\n\tlocal st = self.stage\n\tlocal rig = st.presenter\n\tif rig.r15 then -- (IntroCast: the R15 presenter)\n\t\tself:_push(rig.r15.root, IntroCast.pose(rig.r15, p.root or st.presenterMark, p.pose or EMPTY))\n\t\tIntroCast.face(rig.r15, p.face or EMPTY)\n\t\treturn\n\tend\n",
		mark = "if rig.r15 then -- (IntroCast",
	},
	{
		path = { "ReplicatedStorage", "Shared", "Cinematic" },
		find = "\t\tpose.armL, pose.armR = armL, armR\n\t\tlocal out = rigPose(m.rig, m.base*CF(0, 0, 0.9*recoil), pose, self.poseScratch)\n",
		put = "\t\tpose.armL, pose.armR = armL, armR\n\t\tif m.r15 then -- (IntroCast: an R15 guest)\n\t\t\tself:_push(m.r15.root, IntroCast.pose(m.r15, m.base*CF(0, 0, 0.9*recoil), pose))\n\t\t\tIntroCast.guestFace(m.r15, t, cheer, recoil)\n\t\t\tcontinue\n\t\telseif m.hidden then\n\t\t\tcontinue\n\t\tend\n\t\tlocal out = rigPose(m.rig, m.base*CF(0, 0, 0.9*recoil), pose, self.poseScratch)\n",
		mark = "IntroCast.guestFace",
	},
	-- the intro's people start downloading on a first visit's title screen (the textures were still blank through the first premiere)
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "Controllers", "MenuController" },
		find = "\tprofile = data\n\tcall(UI, \"setProfile\", data)\n\trefreshShowroomCar()\nend\n",
		put = "\tprofile = data\n\tcall(UI, \"setProfile\", data)\n\trefreshShowroomCar()\n\t-- (IntroCast: a first visit on the intro arm starts building and downloading the premiere's R15 people on the title screen, long before\n\t-- PLAY: once the loading screen is done, so it never slows that down)\n\tif data.tutorialDone ~= true and not MenuController.introWarm then\n\t\tMenuController.introWarm = true\n\t\ttask.spawn(function()\n\t\t\tif introArm() == \"Direct\" then\n\t\t\t\treturn\n\t\t\tend\n\t\t\tlocal t = os.clock()\n\t\t\twhile player:GetAttribute(\"MenuReady\") ~= true and os.clock() - t < 60 do\n\t\t\t\ttask.wait(0.2)\n\t\t\tend\n\t\t\tif inMenu and not inIntro and profile.tutorialDone ~= true then\n\t\t\t\tlocal ok, IntroCast = pcall(require, Shared:FindFirstChild(\"IntroCast\") :: any)\n\t\t\t\tif ok and type(IntroCast) == \"table\" and IntroCast.warm then\n\t\t\t\t\tpcall(IntroCast.warm)\n\t\t\t\tend\n\t\t\tend\n\t\tend)\n\tend\nend\n",
		mark = "MenuController.introWarm = true",
	},
}

-- (appended 11-06) the premiere drawn behind its black before it opens, so nothing comes in during it (IntroCast.settle)
table.insert(HOOKS, {
	path = { "ReplicatedStorage", "Shared", "Cinematic" },
	find = "\t\tself.folder.Parent = workspace\n\t\tself:_audio(\"start\", self)\n\t\tself:_frame(0, 0)\n\t\tself:_ui(\"fade\", 0, 0.7)\n",
	put = "\t\tself.folder.Parent = workspace\n"
		.. "\t\t-- (IntroCast: drawn behind the black first, at a few moments of the premiere, until what it shows has come in: user 11-06, \"initial animation ->\n"
		.. "\t\t-- the assets arent loading in like the crowd before it starts. You see them load in during the animation -> dont do that\")\n"
		.. "\t\tif IntroCast and IntroCast.settle then\n"
		.. "\t\t\tlocal settleTo = (if GETAWAY then RUN_AT else self.total) - 0.05\n"
		.. "\t\t\tlocal times = { 0 }\n"
		.. "\t\t\tfor i = 1, 5 do\n"
		.. "\t\t\t\ttable.insert(times, settleTo*i/5)\n"
		.. "\t\t\tend\n"
		.. "\t\t\tpcall(IntroCast.settle, function(at) self:_frame(at, 1/60, true) end, times)\n"
		.. "\t\t\tif self.token ~= token or not self.playing then return end\n"
		.. "\t\tend\n"
		.. "\t\tself:_audio(\"start\", self)\n\t\tself:_frame(0, 0)\n\t\tself:_ui(\"fade\", 0, 0.7)\n",
	mark = "IntroCast: drawn behind the black first",
})

-- (appended 11-06) the run's first minute on the game's own "first ever chase" rules (ChaseConfig.FirstChase: cops hold a gap behind you, never ram,
-- nothing in front, the caught bar slow and never full), at the run table's own gap: far for 30 s, then close (Config.Run.Opening, RunRules)
table.insert(HOOKS, {
	path = { "ServerScriptService", "Services", "ChaseService" },
	find = "\t\tlocal FC = CC.FirstChase\n\t\tif st.firstEver and FC and t < FC.Gentle then\n\t\t\tv.Gentle = true\n\t\tend\n\t\tst.stockVal = v\n",
	put = "\t\tlocal FC = CC.FirstChase\n\t\tif st.firstEver and FC and t < FC.Gentle then\n\t\t\tv.Gentle = true\n\t\tend\n"
		.. "\t\t-- (Admin Abuse's run, its first minute: the cops hold back like a first ever chase, at the run table's own gap; Lib/AdminRun, RunRules)\n"
		.. "\t\tlocal RG = st.d.RunGentle\n"
		.. "\t\tif type(RG) == \"table\" then\n"
		.. "\t\t\tv.Gentle = true\n"
		.. "\t\t\tv.GentleGap = RG.Gap\n"
		.. "\t\tend\n"
		.. "\t\tst.stockVal = v\n",
	mark = "Admin Abuse's run, its first minute: the cops hold back",
})
table.insert(HOOKS, {
	path = { "ServerScriptService", "Services", "PoliceService" },
	find = "\t\t\t\taim = tpos - h * FC.KeepGap + r * (if cop.flank > 0 then 0 else 6)\n"
		.. "\t\t\t\tif (pos - tpos):Dot(h) > -FC.KeepGap * 0.5 then\n"
		.. "\t\t\t\t\taim += r * side * 12 -- (beside or in front of them: round them, not through them)\n"
		.. "\t\t\t\tend\n"
		.. "\t\t\t\taimSpeed = math.clamp(tspeed + (dist - FC.KeepGap) * 0.8, 0, top)\n",
	put = "\t\t\t\tlocal gap = S.GentleGap or FC.KeepGap -- (Admin Abuse's run: its own gap, far then close; ChaseService:stock)\n"
		.. "\t\t\t\taim = tpos - h * gap + r * (if cop.flank > 0 then 0 else 6)\n"
		.. "\t\t\t\tif (pos - tpos):Dot(h) > -gap * 0.5 then\n"
		.. "\t\t\t\t\taim += r * side * 12 -- (beside or in front of them: round them, not through them)\n"
		.. "\t\t\t\tend\n"
		.. "\t\t\t\taimSpeed = math.clamp(tspeed + (dist - gap) * 0.8, 0, top)\n",
	mark = "S.GentleGap or FC.KeepGap",
})

-- (appended 11-06) the HUD's caught bar (the cuffs) stacks under the run's bar at the top centre instead of under it (user: "place the arrest
-- notification not covered by the run from cia so make it a container system"): AdminRunBar sets the player attribute AdminRunBottom, its bottom
-- edge in screen px; the caught bar goes 8 px below that while it's set (back at its own place when it isn't)
table.insert(HOOKS, {
	path = { "StarterPlayer", "StarterPlayerScripts", "UI", "Hud" },
	find = "\tlocal showCaught = a.PullOver ~= nil or a.Arrest ~= nil\n\tui:_put(self.caught, \"Visible\", showCaught)\n",
	put = "\tlocal showCaught = a.PullOver ~= nil or a.Arrest ~= nil\n\tui:_put(self.caught, \"Visible\", showCaught)\n"
		.. "\t-- (Admin Abuse's run: its bar at the top centre; the caught bar goes below it, never behind it: AdminRunBar's AdminRunBottom, screen px)\n"
		.. "\tif showCaught and self.centreTop then\n"
		.. "\t\tlocal c = self.caught\n"
		.. "\t\tlocal y = self.centreTop\n"
		.. "\t\tlocal rb = game:GetService(\"Players\").LocalPlayer:GetAttribute(\"AdminRunBottom\")\n"
		.. "\t\tif type(rb) == \"number\" and c.Size.Y.Offset > 0 and c.Parent then\n"
		.. "\t\t\tlocal k = c.AbsoluteSize.Y / c.Size.Y.Offset\n"
		.. "\t\t\tif k > 0 then\n"
		.. "\t\t\t\ty = math.max(y, math.ceil((rb + 8 - (c.Parent :: any).AbsolutePosition.Y) / k))\n"
		.. "\t\t\tend\n"
		.. "\t\tend\n"
		.. "\t\tui:_put(c, \"Position\", UDim2.new(0.5, 0, 0, y))\n"
		.. "\tend\n",
	mark = "the caught bar goes below it, never behind it",
})

-- (appended 11-06) the run's prize moves: Admin Blue is a galaxy-style paint (user: "for the end paint 50k paint that should be a moving rare texture
-- ... and have it have a cool blue color"). Its drifting tile NC_TRL_Galaxy_AdminBlue (tools\blue_paint.py: the Aurora paint's curtains in blues) in
-- Visuals' GALAXY table, and its shop bucket's paint layer NC_TRC_Icon_PaintBucket_GalaxyAdminBlue in MenuKit's; the row itself is the Config hook above.
table.insert(HOOKS, {
	path = { "ReplicatedStorage", "Shared", "Visuals" },
	find = "Aurora = \"rbxassetid://133284443316870\" },\n",
	put = "Aurora = \"rbxassetid://133284443316870\", AdminBlue = \"rbxassetid://97179163496937\" }, -- (AdminBlue: Admin Abuse's run prize, 11-06)\n",
	mark = "AdminBlue = \"rbxassetid://97179163496937\"",
})
table.insert(HOOKS, {
	path = { "StarterPlayer", "StarterPlayerScripts", "UI", "MenuKit" },
	find = "\tAurora = \"rbxassetid://126706855258223\", -- NC_TRC_Icon_PaintBucket_Aurora (economy agent, 2026-10-23, user-checked): the ROADSTER AURORA paint\n",
	put = "\tAurora = \"rbxassetid://126706855258223\", -- NC_TRC_Icon_PaintBucket_Aurora (economy agent, 2026-10-23, user-checked): the ROADSTER AURORA paint\n"
		.. "\tAdminBlue = \"rbxassetid://102917906623004\", -- NC_TRC_Icon_PaintBucket_GalaxyAdminBlue (Admin Abuse 11-06): the run's moving Admin Blue paint\n",
	mark = "AdminBlue = \"rbxassetid://102917906623004\"",
})

-- (appended 11-06 later) Admin Blue's tile is shield badges with a lightning bolt now (user: "for the admin blue make it a different moving decal like
-- if you can make it admin related", picked "Shields + bolts"; tools\admin_paints.py: NC_TRL_Galaxy_AdminShield, its bucket
-- NC_TRC_Icon_PaintBucket_GalaxyAdminShield), and the career's last paint is Career Gold, gold glitter (user: "for the Career yellow make it shiny
-- like have sparkles like gold. Name it career Gold": NC_TRL_Galaxy_CareerGold, NC_TRC_Icon_PaintBucket_GalaxyCareerGold). These three come after
-- the hooks above: they replace what those put (or, for the Career row, what the Blaze hook keeps), so they fit a game that had them and one that didn't.
table.insert(HOOKS, {
	path = { "ReplicatedStorage", "Shared", "Visuals" },
	find = "AdminBlue = \"rbxassetid://97179163496937\" }, -- (AdminBlue: Admin Abuse's run prize, 11-06)\n",
	put = "AdminBlue = \"rbxassetid://82812060106352\", CareerGold = \"rbxassetid://90026938274196\" }, -- (AdminBlue: Admin Abuse's run prize, shield badges; CareerGold: the career's last prize, gold glitter; 11-06)\n",
	mark = "CareerGold = \"rbxassetid://90026938274196\"",
})
table.insert(HOOKS, {
	path = { "StarterPlayer", "StarterPlayerScripts", "UI", "MenuKit" },
	find = "\tAdminBlue = \"rbxassetid://102917906623004\", -- NC_TRC_Icon_PaintBucket_GalaxyAdminBlue (Admin Abuse 11-06): the run's moving Admin Blue paint\n",
	put = "\tAdminBlue = \"rbxassetid://108374893012702\", -- NC_TRC_Icon_PaintBucket_GalaxyAdminShield (Admin Abuse 11-06): the run's moving Admin Blue paint, shield badges\n"
		.. "\tCareerGold = \"rbxassetid://72402674409856\", -- NC_TRC_Icon_PaintBucket_GalaxyCareerGold (11-06): Career Gold, the career's last prize, gold glitter\n",
	mark = "CareerGold = \"rbxassetid://72402674409856\"",
})
table.insert(HOOKS, {
	path = { "ReplicatedStorage", "Shared", "Config" },
	find = "\t\t{ id = \"Career\", name = \"Career Yellow\", color = { 255, 200, 20 }, accent = { 255, 210, 60 }, rarity = \"Career\", career = true },\n",
	put = "\t\t-- Career Gold since 11-06 (user: \"for the Career yellow make it shiny like have sparkles like gold. Name it career Gold\"): a moving paint, Visuals\n"
		.. "\t\t-- GALAXY \"CareerGold\" (gold glitter: fine flakes, a soft sheen, star glints) drifting over a deeper gold; the id stays \"Career\", so owners keep it.\n"
		.. "\t\t{ id = \"Career\", name = \"Career Gold\", galaxy = \"CareerGold\", color = { 232, 174, 36 }, accent = { 255, 214, 90 }, rarity = \"Career\", career = true },\n",
	mark = "name = \"Career Gold\"",
})

-- only: optional { [script name] = true }, to apply just those scripts' hooks (the rest are left as they are)
return function(only)
	CHS:SetWaypoint("Before Admin Abuse hooks")
	local out = {}
	for _, h in HOOKS do
		if only and not only[h.path[#h.path]] then
			continue
		end
		local cur = game:GetService(h.path[1])
		for i = 2, #h.path do
			cur = cur and cur:FindFirstChild(h.path[i])
		end
		local name = table.concat(h.path, ".")
		if not cur then
			table.insert(out, "MISSING " .. name)
		else
			SES:UpdateSourceAsync(cur, function(old)
				if string.find(old, h.mark, 1, true) then
					table.insert(out, "already " .. name .. " " .. h.mark)
					return old
				end
				local a, b = string.find(old, h.find, 1, true)
				if not a then
					table.insert(out, "NOT FOUND " .. name .. ": " .. string.sub(h.find, 1, 50))
					return old
				end
				table.insert(out, "hooked " .. name)
				return string.sub(old, 1, a - 1) .. h.put .. string.sub(old, b + 1)
			end)
		end
	end
	CHS:SetWaypoint("Admin Abuse hooks")
	return table.concat(out, "\n")
end
