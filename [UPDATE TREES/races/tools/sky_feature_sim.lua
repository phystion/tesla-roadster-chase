-- tools/sky_feature_sim.lua (sky agent): code check of Controllers/RaceFeatureController on a fake car and a fake
-- clock in EDIT mode (no play test). The real module (src, through the harness, with a fake os.clock) drives a
-- stand-in car (a Model with Chassis + #Weight + ArcadeAttach) whose motion is integrated here from the
-- controller's own VectorForce. Real feature pieces (TrackKit/Pieces) are built in workspace.RacePreview_sky and
-- deleted afterwards (undo waypoints round it).
--   loadstring(HS:GetAsync(BASE .. "tools/sky_feature_sim.lua", true))()()
local HS = game:GetService("HttpService")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"
local Y = Vector3.yAxis

return function()
	local H = loadstring(HS:GetAsync(BASE .. "tools/sky_harness.lua", true))()
	local T = 0
	local fakeOs = setmetatable({ clock = function()
		return T
	end }, { __index = os })
	-- the controller reaches FeatureConfig through ReplicatedStorage.Shared.Race (not `script`): hand it a game whose
	-- Shared.Race is the src folder (an edit-mode require of the place's own FeatureConfig is the copy cached before a push)
	local realRS = game:GetService("ReplicatedStorage")
	local function proxy(real: Instance, child: (string) -> any?): any
		return setmetatable({}, { __index = function(_, k)
			if k == "WaitForChild" or k == "FindFirstChild" then
				return function(_, name: string)
					return child(name) or real:FindFirstChild(name)
				end
			end
			return (real :: any)[k]
		end })
	end
	local sharedProxy = proxy(realRS:WaitForChild("Shared"), function(name: string)
		return if name == "Race" then H.node("ReplicatedStorage/Shared/Race") else nil
	end)
	local rsProxy = proxy(realRS, function(name: string)
		return if name == "Shared" then sharedProxy else nil
	end)
	local gameProxy = setmetatable({}, { __index = function(_, k)
		if k == "GetService" then
			return function(_, name: string)
				return if name == "ReplicatedStorage" then rsProxy else game:GetService(name)
			end
		end
		return (game :: any)[k]
	end })
	local C = H.load("StarterPlayer/StarterPlayerScripts/Controllers/RaceFeatureController", { os = fakeOs, game = gameProxy })
	local Pieces = H.load("ReplicatedStorage/Shared/Race/TrackKit/Pieces")
	local FC = H.load("ReplicatedStorage/Shared/Race/FeatureConfig")
	local out = {}
	CHS:SetWaypoint("Before sky feature sim")
	local root = workspace:FindFirstChild("RacePreview_sky") or Instance.new("Folder")
	root.Name = "RacePreview_sky"
	root.Parent = workspace
	local ok, err = pcall(function()
		local base = Vector3.new(0, 700, 0)
		-- features: a hoop at x = 0, a boost pad at x = 400, a float zone x 800..950, a lifting one x 1200..1400
		local feats = Instance.new("Folder")
		feats.Name = "SimFeatures"
		feats.Parent = root
		local east = Vector3.xAxis
		Pieces.hoop(feats, { cf = CFrame.lookAt(base + Y * 2, base + Y * 2 + east), r = 14 })
		Pieces.boost(feats, { cf = CFrame.lookAt(base + east * 400 - Y * 2, base + east * 401 - Y * 2) })
		Pieces.float(feats, { cf = CFrame.lookAt(base + east * 875, base + east * 876), size = Vector3.new(60, 80, 150), lift = 0 })
		Pieces.float(feats, { cf = CFrame.lookAt(base + east * 1300, base + east * 1301), size = Vector3.new(60, 160, 200), lift = 40 })
		-- the stand-in car
		local car = Instance.new("Model")
		car.Name = "SimCar"
		local ch = Instance.new("Part")
		ch.Name = "Chassis"
		ch.Size = Vector3.new(7, 1.6, 14.6)
		ch.CanCollide, ch.CanQuery, ch.CanTouch = false, false, false
		ch.Parent = car
		local wt = Instance.new("Part")
		wt.Name = "#Weight"
		wt.Size = Vector3.one
		wt.CanCollide, wt.CanQuery, wt.CanTouch = false, false, false
		wt.Parent = car
		local att = Instance.new("Attachment")
		att.Name = "ArcadeAttach"
		att.Parent = wt
		car.PrimaryPart = ch
		car.Parent = root
		local M, g = 77, FC.Gravity
		C._test.setDrive({ getCar = function()
			return car
		end, sim = function()
			return { arcade = { mass = M, g = g } }
		end })
		C._test.watch()

		local function run(name: string, top: number, x0: number, speed: number, y0: number, gravity: boolean, seconds: number, frozen: boolean?)
			C._test.reset()
			T += 5 -- every ring / pad cooldown long over
			car:SetAttribute("TopSpeed", top)
			car:SetAttribute("Frozen", frozen == true)
			local pos = base + east * x0 + Y * y0
			local vel = east * speed
			local dt = 1 / 60
			local maxDv, maxSpeed, minVy, maxVy = 0, 0, math.huge, -math.huge
			local v0 = speed
			local limit = FC.sanityLimit(top)
			local overLimit = false
			for _ = 1, math.floor(seconds / dt) do
				T += dt
				ch.CFrame = CFrame.lookAt(pos, pos + east)
				wt.CFrame = ch.CFrame
				ch.AssemblyLinearVelocity = vel
				C._test.step(dt)
				local f = wt:FindFirstChild("#RaceForce")
				local acc = if f then f.Force / M else Vector3.zero
				local nv = vel + acc * dt - (if gravity then Y * (g * dt) else Vector3.zero)
				maxDv = math.max(maxDv, (nv - vel).Magnitude - (if gravity then g * dt else 0))
				vel = nv
				pos += vel * dt
				maxSpeed = math.max(maxSpeed, Vector3.new(vel.X, 0, vel.Z).Magnitude)
				minVy, maxVy = math.min(minVy, vel.Y), math.max(maxVy, vel.Y)
				if Vector3.new(vel.X, 0, vel.Z).Magnitude > limit then
					overLimit = true
				end
			end
			local d = C.debug
			table.insert(out, string.format("%-12s top %3d  v %5.1f -> %5.1f (max %5.1f, cap %5.1f, sanity %5.1f%s)  vy %6.1f..%6.1f  max dv/frame %.2f  hoops %d boosts %d",
				name, top, v0, Vector3.new(vel.X, 0, vel.Z).Magnitude, maxSpeed, FC.cap(top, FC.Hoop.CapBonus), limit, if overLimit then " OVER" else "",
				minVy, maxVy, maxDv, d.hoopHits, d.boostHits))
		end
		-- (hoop and pad counters accumulate across runs)
		run("hoop", 120, -30, 120, 0, false, 1.2)
		run("hoop fast", 120, -30, 170, 0, false, 1.2)
		run("hoop maxed", 180, -30, 240, 0, false, 1.2)
		run("boost", 120, 370, 100, 0, false, 1.2)
		run("boost maxed", 180, 370, 243, 0, false, 1.0)
		run("frozen", 120, -30, 120, 0, false, 1.2, true)
		run("no float", 120, 1550, 100, 0, true, 1.4)
		run("float", 120, 790, 100, 30, true, 1.4)
		run("float lift40", 120, 1190, 100, 0, true, 2.0)
	end)
	CHS:SetWaypoint("Before sky feature sim cleanup")
	root:Destroy()
	CHS:SetWaypoint("Sky feature sim cleaned up")
	if not ok then
		table.insert(out, "ERROR " .. tostring(err))
	end
	return table.concat(out, "\n")
end
