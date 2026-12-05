--!strict
-- RoadButton: TELEPORT TO ROAD (2026-10-31, user: "if players car gets stuck for 5+ s between a building or
-- between two objects (obviously not cops) add a button in similar style that appears which says Teleport
-- to Road"; in a chase: "Yes, if no cop is near").
--   Stuck: driving my own car with the engine pushing it (the drive's throttle over PEDAL: the gas in a forward
--   gear, or the brake once it has put the stopped car in reverse, AChassis' "Old" automatic) within the last
--   INPUT_WINDOW s, yet the car moves under STILL_SPEED studs/s for STUCK_AFTER s in all, and under STILL_STEP
--   studs in the last second when it shows (letting go of the pedals pauses the count, IDLE_RESET s without pushing or
--   the car getting RESET_DIST studs from where it stuck starts it over). (2026-11-07, user: "it keeps teleporting me
--   back to road for some reason when im just sitting still": the brake pressed counted as trying to move, and the count
--   ran on 2 s after any pedal and added up over every nudge, so stopping by a person and nudging the car showed the
--   button, and it took T, the talk key, and hid the talk prompt: a T to talk sent the car to the road. Now braking never
--   counts, only the engine pushing does, nudges don't add up, and the button has its own key.)
--   Never with a police car within COP_NEAR studs (cops boxing you in is the arrest, not a
--   stuck car), while pulled over / under arrest / cuffed, while talking to someone, while flying, or while the server moves the car.
--   Then a RoundButton "TELEPORT / TO ROAD" (the GAS / BRAKE jump-button look) appears at the bottom centre:
--   touch, just above the speed pill's top, 1.2x the BOOST / FLY ring; PC / console, with a key pill under it
--   (G / gamepad Y, bound only while it shows; T is the talk key). A press sends ToRoad: VehicleService:toRoad checks the same
--   rules on the server and puts the car on the nearest road (returnToRoad). It goes away when the car
--   moves off (HIDE_DIST studs / HIDE_SPEED studs/s), a cop comes near, an arrest starts or you get out.
--   In the water (2026-11-04, user: "if you fall in water add the teleport to street button too"): WATER_AFTER s with the chassis under water
--   (CarPhysics.inWater) it shows, whatever the pedals, the speed, FLY or a cop are doing, and stays until the car is out or an arrest starts. Near the
--   surface the server puts a car back by itself after 1.5 s (VehicleService sanity), so it shows for one that has sunk further than that check sees.
-- Mounts itself on the live HUD's drive layer (UIController.hud) and re-mounts on HUD rebuilds (like
-- DailyButton): Hud.lua needs no hook. Studio: RoadButton.state() -> { stuckFor, shown, why },
-- RoadButton.debugShow = true shows it at once.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local RoundButton = require(script.Parent:WaitForChild("RoundButton"))
local Net = require(UIKit.Shared:WaitForChild("Net"))
local CopView = require(UIKit.Shared:WaitForChild("CopView"))
local CarPhysics = require(UIKit.Shared:WaitForChild("CarPhysics"))
local C = UIKit.C
local frame, corner, pad, list = UIKit.frame, UIKit.corner, UIKit.pad, UIKit.list
local X = UIKit.X

local RoadButton = {}

local STUCK_AFTER = 3 -- s (user: "stuck for 5+ s", then "make teleport to road pop up after 3 s not 5")
local INPUT_WINDOW = 0.35 -- s: the engine pushing this recently counts as trying to move (was 2: it counted on after a tap)
local IDLE_RESET = 2 -- s without the engine pushing: the count starts over (nudges by someone never add up)
local STILL_SPEED = 3 -- studs/s
local STILL_STEP = 3 -- studs moved in the last second
local RESET_DIST = 6 -- studs from where it stuck: free again, the count starts over
local HIDE_DIST, HIDE_SPEED = 8, 10 -- shown: gone once the car moves this far / this fast
local COP_NEAR = 45 -- studs: no button with a police car this close (VehicleService.ToRoad.CopNear)
local COOLDOWN = 6 -- s after a press
local WATER_AFTER = 2 -- s under water before it shows (a car near the surface is put back by the server before this)
local PEDAL = 0.3 -- the drive's throttle share that counts as pushing
local KEY = Enum.KeyCode.G -- (2026-11-07: was T, which is the talk key)
local TICK = 0.1
local SIZE_K = 1.2 -- touch: x the BOOST / FLY ring
local PC_D, PC_ROW, PC_WORD = 84, 24, 10
local ACTION = "RoadsterToRoad"

local player = Players.LocalPlayer
local UI: any = nil
local cur: any = nil -- { hud, key, holder, rb }
local st = { stuckFor = 0, anchor = nil :: Vector3?, lastInput = -math.huge, shown = false, why = "", cooldown = 0, hist = {} :: { { t: number, p: Vector3 } }, wetFor = 0, water = false }
RoadButton.debugShow = false

local function flat(v: Vector3): number
	return Vector3.new(v.X, 0, v.Z).Magnitude
end

local function bindKeys(on: boolean)
	if on then
		ContextActionService:BindActionAtPriority(ACTION, function(_, state)
			if state == Enum.UserInputState.Begin then
				RoadButton.press()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 50, KEY, Enum.KeyCode.ButtonY)
	else
		ContextActionService:UnbindAction(ACTION)
	end
end

-- shown / hidden at its full size, no scaling (user: "dont make teleport back button scale up and down";
-- it popped in from 0.55x and breathed 1 <-> 1.06x for ~20 min)
local function show(on: boolean)
	if on == st.shown then
		return
	end
	st.shown = on
	if not cur then
		return
	end
	bindKeys(on)
	cur.holder.Visible = on
end

function RoadButton.press()
	if not st.shown then
		return
	end
	UIKit.sound("click")
	-- in a race (races local copy 2026-11-06): back to the last checkpoint instead of the nearest road (RaceRespawn)
	local rs = player:GetAttribute("RaceState")
	if rs == "Racing" or rs == "Grid" then
		pcall(Net.send, "RaceRespawn")
	else
		pcall(Net.send, "ToRoad")
	end
	st.cooldown = os.clock() + COOLDOWN
	st.stuckFor, st.anchor = 0, nil
	table.clear(st.hist)
	show(false)
end

local function layoutKey(hud: any): string?
	local ui = hud.ui
	if not hud.driveLayer then
		return nil
	end
	if ui.input == "Touch" then
		local g = hud.gauges and hud.gauges.boost
		local sp = hud.speedPill
		if not (g and g.width) then
			return nil
		end
		return string.format("t/%.1f/%s/%s", g.width, tostring(sp and sp.AnchorPoint.X), tostring(sp and sp.Position.Y.Offset))
	end
	return string.format("k/%.1f", hud.m or 20)
end

local function unmount()
	if cur then
		if st.shown then
			bindKeys(false)
		end
		st.shown = false
		cur.holder:Destroy()
		cur = nil
	end
end

local function mount(hud: any, key: string)
	local ui = hud.ui
	local holder, rb
	if ui.input == "Touch" then
		local ring = hud.gauges.boost.width
		local d = math.floor(ring * SIZE_K)
		local T = ui.tabletK or 1
		-- just above the speed pill's top (phones: the pill is in the bottom centre; tablets: it ends left of
		-- DRIFT, under the screen's middle too)
		local sp = hud.speedPill
		local bottom = hud.m
		if sp then
			bottom = math.max(bottom, -sp.Position.Y.Offset + sp.Size.Y.Offset)
		end
		bottom += math.floor(12 * T)
		holder = frame(hud.driveLayer, {
			Name = "ToRoad", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(d, d),
			Position = UDim2.new(0.5, 0, 1, -bottom), Visible = false, ZIndex = 5,
		})
		rb = RoundButton.new(holder, { name = "ToRoadButton", d = d, words = { "TELEPORT", "TO ROAD" }, wordSize = RoundButton.wordSize(ring), zindex = 5 })
	else
		local w = PC_D + 24
		holder = frame(hud.driveLayer, {
			Name = "ToRoad", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(w, PC_D + 6 + PC_ROW),
			Position = UDim2.new(0.5, 0, 1, -(hud.m or 20)), Visible = false, ZIndex = 5,
		})
		rb = RoundButton.new(holder, {
			name = "ToRoadButton", d = PC_D, words = { "TELEPORT", "TO ROAD" }, wordSize = PC_WORD,
			anchor = Vector2.new(0.5, 0), pos = UDim2.fromScale(0.5, 0), zindex = 5,
		})
		local pill = frame(holder, {
			Name = "Key", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), AutomaticSize = X,
			Size = UDim2.fromOffset(0, PC_ROW), BackgroundTransparency = 0.3, BackgroundColor3 = C.charcoal, ZIndex = 5,
		})
		corner(pill, "full")
		pad(pill, 4, 10)
		list(pill, "x", 6)
		pill:SetAttribute("AllowKeyChips", true) -- (the HUD hides keyboard keys except in these pills)
		ui:_glyphSlot(pill, "toRoad", PC_ROW - 6, { LayoutOrder = 1 })
	end
	cur = { hud = hud, key = key, holder = holder, rb = rb }
	RoundButton.hold(rb.button, function(down: boolean)
		rb:setDown(down)
	end)
	RoundButton.tap(rb.button, RoadButton.press)
	local was = st.shown
	st.shown = false
	show(was)
end

-- the nearest police car I can see (mine or a patrol; CopView), as a distance
local function copDistance(pos: Vector3): number
	local cars = workspace:FindFirstChild("Cars")
	local best = math.huge
	if not cars then
		return best
	end
	for _, m in cars:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Police") == true then
			local p = m.PrimaryPart
			if p and CopView.shows(m) then
				local dd = (p.Position - pos).Magnitude
				if dd < best then
					best = dd
				end
			end
		end
	end
	return best
end

-- why not (a word, for tests), or nil when the car may count as stuck
local function blocked(sim: any, wet: boolean): string?
	if player:GetAttribute("ClientMode") ~= "Driving" then
		return "notDriving"
	end
	if type(sim) ~= "table" or not sim.chassis or not sim.chassis.Parent then
		return "noCar"
	end
	if sim.chassis.Anchored then
		return "serverMove"
	end
	if player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil or (tonumber(player:GetAttribute("PullOver")) or 0) > 0 then
		return "arrest"
	end
	if player:GetAttribute("TalkActive") == true then
		return "talk" -- (2026-11-07: never up, bound or pressable while you talk to someone)
	end
	local a = sim.arcade
	-- (in the water FLY and cops don't count: no cop boxes you in down there, and VehicleService:toRoad agrees)
	if not wet and a and (a.flying or a.flipping) then
		return "flying"
	end
	if not wet and copDistance(sim.chassis.Position) < COP_NEAR then
		return "cop"
	end
	return nil
end

local function step(dt: number)
	local now = os.clock()
	local sim = UI and UI:_drive("sim")
	local body = type(sim) == "table" and sim.chassis
	local wet = body and body.Parent ~= nil and CarPhysics.inWater(body.Position) or false
	st.wetFor = if wet then st.wetFor + dt else 0
	local why = blocked(sim, wet)
	if RoadButton.debugShow and RunService:IsStudio() then
		why = nil
	end
	if why then
		st.why = why
		st.stuckFor, st.anchor, st.water = 0, nil, false
		table.clear(st.hist)
		show(false)
		return
	end
	local ch = sim.chassis
	local pos = ch.Position
	local d = sim.drive
	-- the engine pushing the car (AChassis' throttle: the gas in a forward gear, or the brake pedal once it has put the
	-- stopped car in reverse); braking, rolling and sitting still with no pedal never count
	if d and (tonumber(d.throttle) or 0) > PEDAL then
		st.lastInput = now
	end
	-- moved in the last second
	local hist = st.hist
	table.insert(hist, { t = now, p = pos })
	while #hist > 1 and now - hist[1].t > 1.05 do
		table.remove(hist, 1)
	end
	local moved = if now - hist[1].t >= 0.9 then flat(pos - hist[1].p) else 0
	local speed = flat(ch.AssemblyLinearVelocity)
	if st.wetFor >= WATER_AFTER and now >= st.cooldown then
		st.water = true
		st.stuckFor, st.anchor = 0, nil
		st.why = "water"
		show(true)
		return
	elseif st.water then
		-- out of the water, or just pressed
		st.water = false
		show(false)
	end
	if st.shown then
		local away = if st.anchor then flat(pos - st.anchor) else 0
		if not RoadButton.debugShow and (away > HIDE_DIST or speed > HIDE_SPEED) then
			st.why = "moved"
			st.stuckFor, st.anchor = 0, nil
			show(false)
		end
		return
	end
	if st.anchor and flat(pos - st.anchor) > RESET_DIST then
		st.stuckFor, st.anchor = 0, nil -- free again
	end
	-- the count runs from the moment the car stops (under STILL_SPEED), so it shows STUCK_AFTER s after it got
	-- stuck; the last second's travel (under STILL_STEP) only has to hold when it shows (it lagged the count by
	-- ~0.8 s when it gated the counting too)
	local slow = speed < STILL_SPEED
	local still = slow and moved < STILL_STEP
	if slow then
		st.anchor = st.anchor or pos
		if now - st.lastInput <= INPUT_WINDOW then
			st.stuckFor += dt
		end
	end
	if now - st.lastInput > IDLE_RESET then
		st.stuckFor = 0 -- (sitting without pushing: an earlier nudge doesn't add up with the next)
	end
	st.why = if still then "still" elseif slow then "slow" else "moving"
	if (st.stuckFor >= STUCK_AFTER and still and now >= st.cooldown) or RoadButton.debugShow then
		st.anchor = st.anchor or pos
		st.why = "stuck"
		show(true)
	end
end

local function tick()
	local hud = UI and UI.hud
	if cur and (cur.hud ~= hud or not cur.holder.Parent) then
		unmount()
	end
	if not hud or not hud.root or not hud.root.Parent then
		return
	end
	local key = layoutKey(hud)
	if cur and cur.key ~= key then
		unmount()
	end
	if not cur and key then
		mount(hud, key)
	end
end

function RoadButton.state(): any
	local b = cur and cur.rb.button
	return {
		stuckFor = st.stuckFor, shown = st.shown, why = st.why, mounted = cur ~= nil, wetFor = st.wetFor,
		pos = b and b.AbsolutePosition, size = b and b.AbsoluteSize,
	}
end

function RoadButton:Start()
	local ok, mod = pcall(require, script.Parent:WaitForChild("UIController"))
	if not ok then
		warn("[RoadButton] UIController missing:", mod)
		return
	end
	UI = mod
	local acc, mountAcc = 0, 1
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		mountAcc += dt
		if mountAcc >= 0.25 then
			mountAcc = 0
			local okM, err = pcall(tick)
			if not okM then
				warn("[RoadButton]", err)
			end
		end
		if acc >= TICK then
			local okS, err = pcall(step, acc)
			acc = 0
			if not okS then
				warn("[RoadButton]", err)
			end
		end
	end)
end

return RoadButton
