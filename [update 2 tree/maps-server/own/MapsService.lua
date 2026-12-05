--!strict
-- MapsService ([MAPS] Testing Server only; user: "make it so it also can change the map", "yes its one place per map", then of
-- map buttons that stood locked until I was given place ids: "dont make any thing locked", "ok first unlock all places").
-- THE MAPS ARE WHATEVER PLACES THE EXPERIENCE HAS: asked from Roblox as the server starts and again every Refresh s
-- (AssetService:GetGamePlacesAsync), so a map published into the experience as a new place shows up by itself, with no id
-- to type anywhere. The list goes to every client as the ReplicatedStorage attribute `MapsPlaces` (JSON: [{ id, name }], the
-- place's own name); the bar at the top of the screen (Controllers/MapsBarController) and the SETTINGS rows draw one button a
-- place. A button fires the RemoteEvent MapsGo (the PlaceId): this teleports that player there. Only a place of the list
-- that isn't this one; one try per Gap s. In Studio TeleportAsync can't run (it warns).
local AssetService = game:GetService("AssetService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local MapsService = {}
local GAP = 3
local REFRESH = 60
local last: { [Player]: number } = {}
local places: { { id: number, name: string } } = {}
MapsService.sent = {} :: { string } -- (checks: "Name id" of every teleport asked for)

function MapsService.places(): { { id: number, name: string } }
	return places
end

-- (checks) put a list in place of Roblox's
function MapsService.set(list: { { id: number, name: string } })
	places = list
	ReplicatedStorage:SetAttribute("MapsPlaces", HttpService:JSONEncode(list))
end

local function refresh(): boolean
	local ok, list = pcall(function()
		local out = {}
		local pages = AssetService:GetGamePlacesAsync()
		while true do
			for _, p in pages:GetCurrentPage() do
				if type(p.PlaceId) == "number" then
					table.insert(out, { id = p.PlaceId, name = tostring(p.Name or "") })
				end
			end
			if pages.IsFinished then
				break
			end
			pages:AdvanceToNextPageAsync()
		end
		return out
	end)
	if not ok or type(list) ~= "table" or #list == 0 then
		if #places == 0 and game.PlaceId ~= 0 then
			-- (Roblox didn't answer: at least the place we are in)
			MapsService.set({ { id = game.PlaceId, name = game.Name } })
		end
		return false
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	MapsService.set(list)
	return true
end

function MapsService.go(player: Player, id: any): string
	if type(id) ~= "number" or id ~= id then
		return "bad"
	end
	local now = os.clock()
	if now - (last[player] or -math.huge) < GAP then
		return "wait"
	end
	if id == game.PlaceId then
		return "here"
	end
	for _, p in places do
		if p.id == id then
			last[player] = now
			table.insert(MapsService.sent, player.Name .. " " .. tostring(id))
			task.spawn(function()
				local ok, err = pcall(function()
					TeleportService:TeleportAsync(id, { player })
				end)
				if not ok then
					warn("[MapsService] teleport to " .. p.name .. " failed: " .. tostring(err))
				end
			end)
			return "ok"
		end
	end
	return "unknown"
end

function MapsService:Init()
	local ev = ReplicatedStorage:FindFirstChild("MapsGo")
	if not ev then
		ev = Instance.new("RemoteEvent")
		ev.Name = "MapsGo"
		ev.Parent = ReplicatedStorage
	end
	(ev :: RemoteEvent).OnServerEvent:Connect(function(player, id)
		MapsService.go(player, id)
	end)
	Players.PlayerRemoving:Connect(function(p)
		last[p] = nil
	end)
end

function MapsService:Start()
	task.spawn(function()
		while true do
			refresh()
			task.wait(REFRESH)
		end
	end)
end

return MapsService
