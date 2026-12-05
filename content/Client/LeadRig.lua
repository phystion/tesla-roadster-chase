--!nonstrict
-- LeadRig (content bot, CONTENT PLACE ONLY): the lead car (user: "add another car in front that we can
-- follow"). A second Roadster, the real A-Chassis rig (AChassis/Build) made on THIS client only:
-- it is never sent to the server, so no server system (police, traffic hits, props, radio) ever sees
-- it, and this client simulates it. In workspace.Cars with a number Owner that is nobody, so the
-- game's own client controllers dress it like another player's car: body and wheels
-- (CarVisualController, no name plate), jets (ExhaustFxController reads BoostActive / Flying), tyre
-- smoke, engine sound, rims / tint (CosmeticFxController). Driven like DriveController drives your
-- car: AChassis/Drive (motor, brakes, steering) + AChassis/Arcade (BOOST, downforce, flips), stepped
-- every PreSimulation with the bot's inputs. (Takes' car in front, LeadDrive, and PLAY never step it:
-- they put it where it drives every step.)
-- API: LeadRig.new(cf, vel, attrs) -> rig ; rig:setInput({ axis, steer, boost }) ; rig:step(dt)
--      rig.model / rig.chassis / rig.drive / rig.arcade ; rig:destroy()
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DriveConfig = require(Shared:WaitForChild("DriveConfig"))
local AC = Shared:WaitForChild("AChassis")
local Build = require(AC:WaitForChild("Build"))
local Tune = require(AC:WaitForChild("Tune"))
local Drive = require(AC:WaitForChild("Drive"))
local Arcade = require(AC:WaitForChild("Arcade"))

local JETS = DriveConfig.AChassis

local LeadRig = {}
LeadRig.__index = LeadRig

-- tyre friction from the tune (DriveController.applyFriction)
local function applyFriction(model: Model, t)
	local wf = model:FindFirstChild("Wheels")
	for _, n in { "FL", "FR", "RL", "RR" } do
		local w = wf and wf:FindFirstChild(n)
		if w and w:IsA("BasePart") then
			local cpp = w.CurrentPhysicalProperties
			local fr = if string.find(n, "F") then t.FTireFriction else t.RTireFriction
			w.CustomPhysicalProperties = PhysicalProperties.new(cpp.Density, math.clamp(fr, 0, 2), cpp.Elasticity, t.TireFrictionWeight, cpp.ElasticityWeight)
		end
	end
end

-- cf = chassis CFrame (ground + ride height), vel = its starting velocity
function LeadRig.new(cf: CFrame, vel: Vector3, attrs: { [string]: any })
	local model = Build.create("ContentLead", cf, { collisionGroup = "PlayerCars" })
	for k, v in attrs do
		model:SetAttribute(k, v)
	end
	model:SetAttribute("BoostActive", false)
	model:SetAttribute("Flying", false)
	model:SetAttribute("SpikedUntil", 0)
	model:SetAttribute("TeleportSeq", 0)
	-- someone at the wheel (its Owner number): EngineSoundController keeps a car with Driver 0 (parked)
	-- silent, and that was all 0 did here
	model:SetAttribute("Driver", attrs.Owner or -1)
	model:SetAttribute("ContentLead", true)
	local cars = workspace:WaitForChild("Cars")
	model.Parent = cars
	local r = model:GetAttribute("RideHeight") or 1.85
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and not p.Anchored then
			p.AssemblyLinearVelocity = vel
		end
	end
	-- the wheels roll at the car's speed from the start (no skid)
	local wf = model:FindFirstChild("Wheels")
	if wf then
		local right = cf.RightVector
		for _, w in wf:GetChildren() do
			if w:IsA("BasePart") then
				local rad = w.Size.Y / 2
				w.AssemblyAngularVelocity = right * (-vel.Magnitude / math.max(rad, 0.5))
			end
		end
	end
	local tune = Tune.forCar(model)
	local self = setmetatable({
		model = model,
		chassis = model.PrimaryPart,
		tune = tune,
		drive = Drive.new(model, tune),
		arcade = Arcade.new(model, tune),
		input = { axis = 0, steer = 0, boost = false },
		boost = { value = 1, active = false, lastActive = -math.huge },
		ride = r,
		filterAt = 0,
	}, LeadRig)
	applyFriction(model, tune)
	return self
end

function LeadRig.setInput(self, input)
	self.input = input
end

function LeadRig.step(self, dt: number)
	local model, ch = self.model, self.chassis
	if not model.Parent or not ch or not ch.Parent or ch.Anchored then
		return
	end
	local top = model:GetAttribute("TopSpeed") or Tune.DefaultTopSpeed
	local now = os.clock()
	if now - self.filterAt > 2 then
		self.filterAt = now
		Arcade.refreshFilter(self.arcade)
	end
	local inp = self.input
	local axis = math.clamp(inp.axis or 0, -1, 1)
	local steer = math.clamp(inp.steer or 0, -1, 1)
	-- BOOST meter (DriveController.stepMeters, the car's own BoostSeconds / JetRecharge)
	local m, cfg = self.boost, JETS.Boost
	local want = inp.boost == true and now >= (self.arcade.boostCutUntil or 0)
	if want and not m.active and m.value >= cfg.MinStart then
		m.active = true
	elseif m.active and (not want or m.value <= 0) then
		m.active = false
		m.lastActive = now
	end
	if m.active then
		m.value = math.max(0, m.value - dt / (model:GetAttribute("BoostSeconds") or cfg.Seconds))
		m.lastActive = now
	elseif now - m.lastActive > cfg.RechargeDelay then
		m.value = math.min(1, m.value + dt / (cfg.Recharge * (model:GetAttribute("JetRecharge") or 1)))
	end
	if model:GetAttribute("BoostActive") ~= m.active then
		model:SetAttribute("BoostActive", m.active)
	end
	Arcade.setBoost(self.arcade, m.active)
	Arcade.setFly(self.arcade, false)
	Drive.step(self.drive, dt, {
		throttle = math.max(axis, 0),
		brake = math.max(-axis, 0),
		steer = steer,
		handbrake = false,
		gamepad = false,
	})
	Arcade.step(self.arcade, dt, self.drive.speed or 0, top, { steer = steer, pitch = 0, gas = axis, gear = self.drive.gear })
end

-- put the car back at a ground CFrame (stuck), standing
function LeadRig.place(self, ground: CFrame)
	Build.place(self.model, ground + Vector3.new(0, self.ride + 0.4, 0))
	Arcade.reset(self.arcade)
	self.drive = Drive.new(self.model, self.tune)
end

function LeadRig.boostMeter(self): number
	return self.boost.value
end

function LeadRig.destroy(self)
	pcall(Arcade.destroy, self.arcade)
	if self.model then
		self.model:Destroy()
	end
end

return LeadRig
