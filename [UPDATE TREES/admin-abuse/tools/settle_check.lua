-- The premiere's wait for its people (Shared/IntroCast.settle, 11-07: "make sure the crowd assets are fully loaded before playing"), by code: the REAL
-- IntroCast from disk on a fake clock and a fake download queue (ContentProvider.RequestQueueSize). Says how long the black holds, how many moments
-- are drawn, and what it prints, for: nothing to fetch, a burst that ends, a queue that never empties. Also the budget against MenuController's own
-- limit (the intro's length + 12 s from PLAY). Edit mode, any Studio, nothing in the place touched. Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/settle_check.lua", true))()()
local HS = game:GetService("HttpService")
local SRC = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/src/ReplicatedStorage/Shared/IntroCast.luau"
local CINE = "http://127.0.0.1:58761/src/Shared/Cinematic.lua"

return function()
	local fails, oks, notes = {}, 0, {}
	local current = ""
	local function ok(cond, label, detail)
		if cond then
			oks += 1
		else
			table.insert(fails, current .. ": " .. label .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
		end
	end
	local text = (string.gsub(HS:GetAsync(SRC, true), "\r", ""))

	-- one run of settle: queueAt(t) = the queue's size t s after it started
	local function run(queueAt: (number) -> number)
		local clock = 0
		local CP = {}
		setmetatable(CP, { __index = function(_, k)
			if k == "RequestQueueSize" then
				return queueAt(clock)
			end
			return nil
		end })
		local printed = {}
		local fakeGame = {
			GetService = function(_, n)
				if n == "ContentProvider" then
					return CP
				end
				return { FindFirstChild = function() return nil end }
			end,
		}
		local env = setmetatable({
			game = fakeGame,
			os = { clock = function() return clock end, time = os.time },
			task = {
				wait = function(s)
					clock += math.max(s or 0, 1 / 60)
					return s
				end,
			},
			print = function(...)
				table.insert(printed, table.concat(table.pack(tostring((...))), " "))
			end,
		}, { __index = getfenv(0) })
		local chunk = assert(loadstring(text, "=IntroCast"))
		setfenv(chunk, env)
		local IntroCast = chunk()
		local frames = {}
		local times = { 0 }
		for i = 1, 5 do
			table.insert(times, 13.8 * i / 5)
		end
		IntroCast.settle(function(at)
			table.insert(frames, { t = at, at = clock })
		end, times)
		return { seconds = clock, frames = frames, printed = printed, state = IntroCast.state(), C = IntroCast.Config }
	end

	current = "nothing to fetch"
	do
		local r = run(function() return 0 end)
		local C = r.C
		ok(#r.frames == 7 and r.frames[7].t == 0, "6 moments drawn, then back to the first", #r.frames)
		local want = 6 * (C.SettleHold + C.SettleQuiet) + C.EndQuiet
		ok(math.abs(r.seconds - want) < 0.15, "each moment its hold and a quiet queue, then the end's quiet", r.seconds)
		ok(r.printed[1] and string.find(r.printed[1], "all in", 1, true) ~= nil, "one line in the log: all in", r.printed[1])
		table.insert(notes, string.format("a warm cache: %.2f s behind the black", r.seconds))
	end
	current = "a burst of downloads"
	do
		-- 40 files from the third moment for 2.2 s (a first visit: the faces and clothes the renderer asks for there)
		local third = nil
		local r = run(function(t)
			if not third and t > 1.0 then
				third = t
			end
			return if third and t < third + 2.2 then 40 else 0
		end)
		local gaps = {}
		for i = 2, #r.frames do
			table.insert(gaps, r.frames[i].at - r.frames[i - 1].at)
		end
		local longest = 0
		for _, g in gaps do
			longest = math.max(longest, g)
		end
		ok(longest <= r.C.SettleFrame + 0.1, "no moment held past SettleFrame", longest)
		ok(r.state.queuePeak == 40, "the queue seen", r.state.queuePeak)
		ok(r.printed[1] and string.find(r.printed[1], "all in", 1, true) ~= nil, "it drains before the picture: all in", r.printed[1])
		ok(r.seconds < r.C.SettleMax, "under the limit", r.seconds)
		table.insert(notes, string.format("a 2.2 s burst: %.2f s behind the black", r.seconds))
	end
	current = "a queue that never empties"
	do
		local r = run(function() return 3 end)
		ok(math.abs(r.seconds - r.C.SettleMax) < 0.2, "held only to SettleMax", r.seconds)
		ok(r.printed[1] and string.find(r.printed[1], "still downloading at the limit", 1, true) ~= nil, "and says so", r.printed[1])
		ok(#r.frames >= 2 and r.frames[#r.frames].t == 0, "the first moment drawn again at the end", #r.frames)
	end
	current = "the budget"
	do
		-- MenuController ends the intro by itself at its length + 12 s from PLAY; the black (at most SettleMax) and the premiere's real length fit under it
		local cine = HS:GetAsync(CINE, true)
		local rate = tonumber(string.match(cine, "Cinematic%.Rate = ([%d%.]+)")) or 1
		-- (Cinematic: total = COPS_AT + COPS_LEN = 9.8 + LATER + 3.8, LATER = LINE_AT + 2.98 + 0.12 - 6.4)
		local lineAt = tonumber(string.match(cine, "local LINE_AT = ([%d%.]+)")) or 3.45
		local total = 9.8 + 3.8 + (lineAt + 2.98 + 0.12 - 6.4)
		local r = run(function() return 3 end)
		ok(r.C.SettleMax + total / rate < total + 12, "the black at its most + the premiere's real length under MenuController's limit", r.C.SettleMax + total / rate)
		table.insert(notes, string.format("premiere %.2f s of picture, %.2f real s at Rate %.2f; limit %.2f s, the most it can take %.2f s", total, total / rate, rate, total + 12, r.C.SettleMax + total / rate))
	end
	return { passed = oks, failed = #fails, fails = fails, notes = notes }
end
