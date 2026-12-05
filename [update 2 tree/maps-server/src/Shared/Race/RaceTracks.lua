--!strict
-- Race/RaceTracks (sky agent, races local copy 2026-11-06): every race track, from the ModuleScripts under
-- Race/Tracks (sky tracks "Sky*", ground tracks "City*"; a new track = a new module there, nothing else).
--   RaceTracks.all() -> { track }   sorted by `order` (1..15 with gaps: since 2026-11-07 INDUSTRY 10 and STUNT PARK 12 are gone;
--                                     the rotation goes through the list, the track shots by order)
--   RaceTracks.get(id) -> track?
-- A module that fails to load, or returns no id, is skipped with a warning (one broken track never takes the
-- others down). Tracks are plain data (SPEC 4.1); TrackKit.resolve / build turn them into a route and parts.

local RaceTracks = {}

local list: { any }? = nil
local byId: { [string]: any } = {}

local function load(): { any }
	if list then
		return list
	end
	local out = {}
	local folder = script.Parent:WaitForChild("Tracks", 10)
	if folder then
		for _, m in folder:GetChildren() do
			if m:IsA("ModuleScript") then
				local ok, t = pcall(require, m)
				if ok and type(t) == "table" and type(t.id) == "string" then
					if byId[t.id] then
						warn("[RaceTracks] two tracks use the id " .. t.id .. " (" .. m.Name .. ")")
					else
						byId[t.id] = t
						table.insert(out, t)
					end
				else
					warn("[RaceTracks] " .. m.Name .. " did not load: " .. tostring(t))
				end
			end
		end
	end
	table.sort(out, function(a, b)
		local oa, ob = a.order or 99, b.order or 99
		if oa ~= ob then
			return oa < ob
		end
		return a.id < b.id
	end)
	list = out
	return out
end

function RaceTracks.all(): { any }
	return load()
end

function RaceTracks.get(id: string): any?
	load()
	return byId[id]
end

-- (tools) forget the list so the next call reads Race/Tracks again
function RaceTracks.reload()
	list = nil
	table.clear(byId)
end

return RaceTracks
