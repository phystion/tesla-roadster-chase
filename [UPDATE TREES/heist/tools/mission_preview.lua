-- mission_preview: the REAL UI/MissionHud (from heist/src, with the real UIKit / ShopIcons / UISounds in this
-- Studio) drawn into CoreGui over the edit view, with a stub LocalPlayer / UIController / MissionController.
-- Nothing is saved (CoreGui). Run with "pc" | "phone" to show, "clear" to remove. Needs the HeistView lock.
local HS = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local SPS = game:GetService("StarterPlayer").StarterPlayerScripts
local URL = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/StarterPlayer/StarterPlayerScripts/UI/MissionHud.luau"

return function(mode: string): string
	assert(game.Name == "heist.rbxl" and game.PlaceId == 0, "heist only")
	for _, g in CoreGui:GetChildren() do
		if g.Name == "MissionHud" or g.Name == "MissionPreviewNote" then
			g:Destroy()
		end
	end
	if mode == "clear" then
		return "cleared"
	end
	local phone = mode == "phone"
	local vp = workspace.CurrentCamera.ViewportSize
	local design = if phone then Vector2.new(844, 390) else Vector2.new(1280, 720)
	local _ = design
	local scale = 1 -- a 1x sheet: the Studio viewport here is too narrow for a real 1280 x 720 layout
	local src = HS:GetAsync(URL, true)
	local made = {}
	local function one(state: any, banner: any, pos: UDim2?)
		local attrs = { ClientMode = "Driving", MissionEnds = state and state.ends, MissionId = state and state.active and state.active.id }
		local playerStub = {}
		function playerStub:GetAttribute(k) return attrs[k] end
		function playerStub:WaitForChild() return CoreGui end
		function playerStub:FindFirstChildOfClass() return nil end -- (no live HUD in the edit view: fallback slot)
		local UISTUB, MCSTUB = {}, {}
		local fakeUI = {
			WaitForChild = function(_, n) return SPS.UI:WaitForChild(n) end,
			FindFirstChild = function(_, n)
				if n == "UIController" then
					return UISTUB
				end
				return SPS.UI:FindFirstChild(n)
			end,
			Parent = { FindFirstChild = function(_, n) return if n == "Controllers" then { FindFirstChild = function() return MCSTUB end } else nil end },
		}
		local fn = assert(loadstring(src, "=MissionHud"))
		local env = setmetatable({
			script = { Parent = fakeUI, Name = "MissionHud" },
			game = setmetatable({ GetService = function(_, n)
				if n == "Players" then
					return { LocalPlayer = playerStub }
				end
				return game:GetService(n)
			end }, { __index = game }),
		}, { __index = getfenv(0) })
		env.require = function(tok)
			if tok == UISTUB then
				return { scale = scale, phone = phone }
			elseif tok == MCSTUB then
				return { state = function() return state end, changed = Instance.new("BindableEvent").Event }
			end
			return require(tok)
		end
		setfenv(fn, env)
		local MH = fn()
		MH:Start()
		local h = MH.debugHud()
		h.scale.Scale = scale
		h.root.Size = UDim2.fromOffset(vp.X / scale, vp.Y / scale)
		h.phone = phone
		h.card:FindFirstChild("Size").Scale = if phone then 0.82 else 1
		h.bannerTitle.TextSize = if phone then 24 else 34
		MH.preview(state, banner)
		if pos then
			h.card.Position = pos
		end
		h.banner.GroupTransparency = 0
		h.bannerScale.Scale = 1
		h.gui.Name = "MissionHud"
		table.insert(made, h)
		return h
	end
	local now = workspace:GetServerTimeNow()
	-- tokens with a timer (yard: 150 s, 52 left), at the PC slot under the chase panel (Hud: x 88, y 14 + 118 + 10)
	one({ active = { id = "yard", kind = "tokens", count = 3, goal = 8, ends = now + 52 }, ends = now + 52 }, nil,
		UDim2.fromOffset(20, 20))
	-- talk (delivery: find IRIS, 7 s left: red timer) below it
	one({ active = { id = "delivery", kind = "talk", count = 0, goal = 1, target = "iris", ends = now + 7 }, ends = now + 7 }, nil,
		UDim2.fromOffset(20, 90))
	-- untimed rings card + the COMPLETE banner
	one({ active = { id = "cloudring", kind = "rings", count = 6, goal = 10 } }, { kind = "complete", data = { id = "cloudring", reward = 3000, first = true } },
		UDim2.fromOffset(20, 160))
	made[#made].banner.Position = UDim2.fromScale(0.5, 0.45)
	-- TIME'S UP banner lower down (a second banner just for the shot)
	local t = one(nil, { kind = "fail", data = { id = "groceries", reason = "time" } })
	t.banner.Position = UDim2.fromScale(0.5, 0.72)
	return string.format("%s preview: scale %.2f, viewport %dx%d, %d guis", mode, scale, vp.X, vp.Y, #made)
end
