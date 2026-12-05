-- tools/z5_sync_poles.lua (contract Z5, phase 2, 2026-11-24): THE POLE SYNC as a file (the coordinator's _G.MXSYNCPOLES
-- went with the place's reconnect on 11-23). A junction's place in RoadNetwork.Signals sets its lights' timing for AI
-- cars, police and pedestrians (RoadNetwork.signalOffset); every traffic-light pole carries its own copy (attribute
-- SignalOffset). After ANY 60_world "net" (or a text step on RoadNetwork) run this, so each pole shows what the cars obey.
--   _G.Z5_SYNC_MODE = "check"  (the default) counts only: poles, the same, to change, with no listed junction within 60
--                     "apply"  every TrafficSignal pole's SignalOffset set from RoadNetwork.signalOffset of the NEAREST
--                              junction of RoadNetwork.Signals within 60 studs (flat) of the pole; the old value kept in
--                              SignalOffsetWas (only where it changes); one undo waypoint
-- Run in Studio's edit mode (the command bar or the MCP's script runner) with this file's text. Reads the road data from
-- a clone of ReplicatedStorage.Shared.RoadNetwork (the source as it stands now, not a cached require).
local CS = game:GetService("CollectionService")
local CHS = game:GetService("ChangeHistoryService")
local MODE = _G.Z5_SYNC_MODE or "check"
_G.Z5_SYNC_MODE = nil
assert(MODE == "check" or MODE == "apply", "_G.Z5_SYNC_MODE: check | apply")
local RN = require(game.ReplicatedStorage.Shared.RoadNetwork:Clone())
assert(RN.Signals and RN.signalOffset and RN.Nodes, "RoadNetwork without Signals / signalOffset / Nodes")
local REACH = 60
local lit = {}
for _, name in RN.Signals do
	local p = RN.Nodes[name]
	if p then table.insert(lit, { name = name, x = p.X, z = p.Z }) end
end
-- every traffic-light pole: a Model named TrafficSignal (or tagged so) anywhere under workspace.Map
local poles = {}
local seen = {}
local map = workspace:FindFirstChild("Map")
for _, d in (if map then map:GetDescendants() else {}) do
	if d:IsA("Model") and d.Name == "TrafficSignal" and not seen[d] then
		seen[d] = true
		table.insert(poles, d)
	end
end
for _, d in CS:GetTagged("TrafficSignal") do
	if d:IsA("Model") and not seen[d] and map and d:IsDescendantOf(map) then
		seen[d] = true
		table.insert(poles, d)
	end
end
local function baseOf(m: Model): Vector3
	local b = m:GetAttribute("Base")
	if typeof(b) == "Vector3" then return b end
	return m:GetPivot().Position
end
local same, changed, none, byJunction = 0, 0, 0, {}
local todo = {}
for _, m in poles do
	local p = baseOf(m)
	local best, bd = nil, REACH
	for _, j in lit do
		local d = math.sqrt((j.x - p.X) ^ 2 + (j.z - p.Z) ^ 2)
		if d <= bd then best, bd = j, d end
	end
	if not best then
		none += 1
		continue
	end
	byJunction[best.name] = (byJunction[best.name] or 0) + 1
	local want = RN.signalOffset(best.name)
	local have = m:GetAttribute("SignalOffset")
	if typeof(have) == "number" and math.abs(have - want) < 1e-6 then
		same += 1
	else
		changed += 1
		table.insert(todo, { m = m, want = want, have = have })
	end
end
local nJ = 0
for _ in byJunction do nJ += 1 end
if MODE == "apply" and #todo > 0 then
	CHS:SetWaypoint("Before signal offsets synced (Z5)")
	for _, t in todo do
		t.m:SetAttribute("SignalOffsetWas", t.have)
		t.m:SetAttribute("SignalOffset", t.want)
	end
	CHS:SetWaypoint("Signal offsets synced (Z5)")
end
return string.format("%s: %d traffic-light poles at %d listed junctions (of %d in RoadNetwork.Signals); %d the same, %d %s, %d with no listed junction within %d",
	MODE, #poles, nJ, #lit, same, changed, if MODE == "apply" then "set (old value in SignalOffsetWas)" else "to set", none, REACH)
