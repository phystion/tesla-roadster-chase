-- round 6: what the shop would do with the real remodelled bodies, read by code in the LOCAL COPY cars2's edit mode (read-only for the
-- place: everything it builds lives in a sandbox folder ServerStorage._R6Shop that is destroyed at the end).
--   1. Config: the Body row (name, rarity, price, card, colour), Config.stats(levels, { Body = id }) returns finite numbers (vs the Roadster)
--   2. BodyKits: the Body row's id resolves its BodyKits row (KitCar), its template stands in RoadsterAssets.<folder>
--   3. The garage / shop dress-up car the way ItemVisual's master() makes it: Visuals.createRoadster(nil, look) + setWing + applyCustomization
--      + the real CosmeticFxController.applyTo, with the shop's wing item and RIMS / underglow items
--   4. The real UI/ItemVisual.show on a frame for the BODY card (cat "Body"), from a sandbox copy of the client UI whose sources read the
--      sandbox's copy of Shared (in edit mode there is no player: if it cannot run, that is said)
-- _G.R6_SHOP_BODIES = { "Orbit", "Nightfall", "Solara" } (round 7b: Solara's real template; nil = all three); runs in a thread: poll
-- _G.R6_SHOP (nil = running).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local SP = game:GetService("StarterPlayer")
local bodies = _G.R6_SHOP_BODIES or { "Orbit", "Nightfall", "Solara" }
_G.R6_SHOP = nil

local out, fails, passes = {}, 0, 0
local function check(ok, msg)
	if ok then passes += 1 else fails += 1 end
	out[#out + 1] = (if ok then "ok   " else "FAIL ") .. msg
end
local function note(msg)
	out[#out + 1] = "     " .. msg
end
local function finite(x)
	return type(x) == "number" and x == x and x > -math.huge and x < math.huge
end

local SUB = 'game:GetService("ServerStorage"):WaitForChild("_R6Shop"):WaitForChild("Shared")'
local function rewrite(m)
	local s = m.Source
	s = string.gsub(s, 'ReplicatedStorage:WaitForChild%("Shared"%)', SUB)
	s = string.gsub(s, 'ReplicatedStorage%.Shared', SUB)
	m.Source = s
end

task.spawn(function()
	local old = SS:FindFirstChild("_R6Shop")
	if old then old:Destroy() end
	local box = Instance.new("Folder")
	box.Name = "_R6Shop"
	box.Parent = SS
	local ok, err = pcall(function()
		local sh = RS.Shared:Clone()
		sh.Parent = box
		local Config = require(sh.Config)
		local BodyKits = require(sh.BodyKits)
		local Visuals = require(sh.Visuals)
		-- the real client controller, reading the sandbox's Shared
		local ctl = Instance.new("Folder")
		ctl.Name = "Controllers"
		ctl.Parent = box
		local fxm = SP.StarterPlayerScripts.Controllers.CosmeticFxController:Clone()
		rewrite(fxm)
		fxm.Parent = ctl
		local okFx, Fx = pcall(require, fxm)
		check(okFx, "CosmeticFxController (the place's) loads in the sandbox" .. (if okFx then "" else ": " .. tostring(Fx)))

		local road = Config.stats({}, Config.lookAttributes({}))
		for _, id in bodies do
			-- 1. Config
			local item = Config.findCosmetic("Body", id)
			check(item ~= nil, string.format("%s: Config.Cosmetics.Body row %s (name %s, rarity %s, cost %s, card %s, color %s)", id, tostring(item ~= nil),
				item and tostring(item.name) or "-", item and tostring(item.rarity) or "-", item and tostring(item.cost) or "-", item and tostring(item.card) or "-",
				item and item.color and table.concat(item.color, ",") or "-"))
			local look = Config.lookAttributes({ Body = id })
			local st = Config.stats({}, look)
			local good = type(st) == "table" and finite(st.topSpeed) and finite(st.accel) and st.topSpeed > 0 and st.accel > 0
			check(good, string.format("%s: Config.stats -> topSpeed %.2f (Roadster %.2f), accel %.2f (Roadster %.2f), kw %s", id, st.topSpeed or -1, road.topSpeed,
				st.accel or -1, road.accel, tostring(st.kw)))
			for k, v in st do
				if type(v) == "number" and not finite(v) then check(false, id .. ": Config.stats." .. k .. " is not a finite number") end
			end
			-- 2. BodyKits
			local row = BodyKits.Rows[id]
			local tf = row and RS.RoadsterAssets:FindFirstChild(row.folder or "Bodies")
			local tpl = tf and tf:FindFirstChild(row.template)
			check(row ~= nil and BodyKits.get(id) == row and row.module == "KitCar" and tpl ~= nil,
				string.format("%s: BodyKits row (KitCar), template %s", id, if tpl then tpl:GetFullName() else "MISSING"))
			-- 3. the dress-up car as ItemVisual's master() makes it, with a wing item, rims and underglow
			for _, extra in { {}, { Wing = "Track" }, { Wing = "Track", Rims = "Cyber", Underglow = "Cyan" } } do
				local eq = table.clone(extra)
				eq.Body = id
				local attrs = Config.lookAttributes(eq)
				local okB, car = pcall(function()
					local c = Visuals.createRoadster(nil, attrs, Config)
					if attrs.Wing ~= nil and attrs.Wing ~= "None" and Visuals.setWing then
						Visuals.setWing(c, true, true)
					end
					c.Parent = box
					Visuals.applyCustomization(c, attrs, Config)
					if okFx and Fx.applyTo then Fx.applyTo(c, attrs) end
					return c
				end)
				local parts = 0
				if okB then
					for _, d in car:GetDescendants() do
						if d:IsA("BasePart") then parts += 1 end
					end
				end
				check(okB and car:GetAttribute("BodyMode") == "Kit", string.format("%s: the shop's dress-up car with %s builds (BodyMode %s, %d parts, Wing %s)%s", id,
					next(extra) and table.concat((function() local t = {} for k, v in extra do t[#t + 1] = k .. "=" .. v end table.sort(t) return t end)(), " ") or "the plain look",
					okB and tostring(car:GetAttribute("BodyMode")) or "-", parts, okB and tostring(car:GetAttribute("Wing")) or "-", if okB then "" else ": " .. tostring(car)))
				if okB then car:Destroy() end
			end
			-- prefetch (the shop opening calls it for every Body row)
			local okP, eP = pcall(Visuals.prefetch, id)
			check(okP, id .. ": Visuals.prefetch runs" .. (if okP then "" else ": " .. tostring(eP)))
		end

		-- 4. the real ItemVisual.show, from a sandbox copy of the client UI
		local ui = SP.StarterPlayerScripts.UI:Clone()
		for _, d in ui:GetDescendants() do
			if d:IsA("ModuleScript") then rewrite(d) end
		end
		ui.Parent = box
		local done, okI, IV = false, false, nil
		task.spawn(function()
			okI, IV = pcall(require, ui.ItemVisual)
			done = true
		end)
		local t0 = os.clock()
		while not done and os.clock() - t0 < 8 do task.wait(0.1) end
		if not done then
			note("UI/ItemVisual could not be loaded in edit mode within 8 s (it waits on something only a running client has): NOT RUN")
		elseif not okI then
			note("UI/ItemVisual cannot be loaded in edit mode: " .. tostring(IV) .. ": NOT RUN")
		else
			for _, id in bodies do
				local gui = Instance.new("ScreenGui")
				gui.Parent = box
				local frame = Instance.new("Frame")
				frame.Size = UDim2.fromOffset(300, 200)
				frame.Parent = gui
				local item = Config.findCosmetic("Body", id)
				local fin, okS, handle = false, false, nil
				task.spawn(function()
					okS, handle = pcall(IV.show, frame, { cat = "Body", item = item, equipped = {} })
					fin = true
				end)
				local t1 = os.clock()
				while not fin and os.clock() - t1 < 8 do task.wait(0.1) end
				local carIn = nil
				for _, d in gui:GetDescendants() do
					if d:IsA("Model") and d:GetAttribute("Body") == id then carIn = d end
				end
				if not fin then
					note(id .. ": ItemVisual.show did not return within 8 s in edit mode: NOT RUN to the end")
				else
					check(okS and carIn ~= nil, string.format("%s: ItemVisual.show (the BODY card's 3D car) %s, car in its viewport %s%s", id, tostring(okS),
						if carIn then carIn.Name .. " (Body " .. tostring(carIn:GetAttribute("Body")) .. ")" else "none", if okS then "" else ": " .. tostring(handle)))
				end
				if fin and okS and type(handle) == "table" and handle.destroy then pcall(handle.destroy) end
				gui:Destroy()
			end
		end
	end)
	if not ok then
		fails += 1
		out[#out + 1] = "ERROR " .. tostring(err)
	end
	box:Destroy()
	_G.R6_SHOP = string.format("%d passed, %d failed\n", passes, fails) .. table.concat(out, "\n")
end)
return "started"
