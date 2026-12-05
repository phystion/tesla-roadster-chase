-- upload_one.lua (2026-11-23, the coordinator): ONE mesh through kit_upload.lua's U.send, then its read-back (U.check), in the local
-- copy. Returns JSON: { key, sent = the record or the "STOP: ..." text, check = U.check's table }. The caller writes the record to
-- upload\records.json at once (tools\add_record.py) and STOPS on anything but verdict "ok": never a second send of the same mesh.
--   _G.UP_ONE = { car = "Nightfall2", role = "Trim" }   then run this file's source; poll _G.UP_RESULT if it answers "PENDING"
assert(game.PlaceId == 0, "local copy only")
assert(not game:GetService("RunService"):IsRunning(), "a test is running")
local HS = game:GetService("HttpService")
local a = _G.UP_ONE
assert(type(a) == "table" and type(a.car) == "string" and type(a.role) == "string", "set _G.UP_ONE = { car, role }")
_G.UP_ONE = nil -- (one use: a second run without setting it again does nothing)
local U = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/tools/kit_upload.lua?x=" .. os.clock(), true))()
_G.UP_RESULT = nil
task.spawn(function()
	local out = { key = a.car .. "/" .. a.role }
	local ok, r = pcall(U.send, a.car, a.role)
	out.sent = if ok then r else "STOP: send error: " .. tostring(r)
	if ok and type(r) == "table" then
		local okC, c = pcall(U.check, a.car, a.role)
		out.check = if okC then c else { verdict = "STOP: check error: " .. tostring(c) }
	end
	_G.UP_RESULT = HS:JSONEncode(out)
end)
local t0 = os.clock()
while _G.UP_RESULT == nil and os.clock() - t0 < 24 do
	task.wait(0.25)
end
return _G.UP_RESULT or "PENDING: poll _G.UP_RESULT; do NOT run again"
