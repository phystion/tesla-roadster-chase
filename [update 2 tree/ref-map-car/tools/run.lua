-- ref-map-car/tools/run.lua: the runner every tool goes through (execute_luau's waiter times out near 30 s).
--   local R = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/ref-map-car/tools/run.lua", true))()
--   return R.start("tools/measure.lua", { mode = "extent" }, 20)   -- runs the tool in its own thread, waits up to 20 s
--   return R.poll(20)                                              -- its result, if it took longer
-- The result (a string) is kept in _G.RMC_JOB; a long one is also posted to tools/recv/<key>_job.txt.
local HttpService = game:GetService("HttpService")
local R = {}
local BASE = "http://127.0.0.1:58761/%5Bupdate%202%20tree/ref-map-car/"

local function guard()
	return loadstring(HttpService:GetAsync(BASE .. "tools/guard.lua", true))()
end

local function answer(wait)
	local t = os.clock()
	while _G.RMC_JOB and not _G.RMC_JOB.done and os.clock() - t < (wait or 20) do
		task.wait(0.2)
	end
	local j = _G.RMC_JOB
	if not j then
		return "no job"
	end
	if not j.done then
		return "pending (" .. math.floor(os.clock() - j.at) .. " s): " .. j.path
	end
	local res = tostring(j.res)
	if #res > 12000 then
		pcall(function()
			j.G.post(j.G.key .. "_job.txt", res)
		end)
		return (if j.ok then "ok" else "ERROR") .. " (" .. #res .. " chars, posted to tools/recv/" .. j.G.key .. "_job.txt)\n" .. string.sub(res, 1, 6000)
	end
	return (if j.ok then "" else "ERROR: ") .. res
end

function R.start(path, opts, wait)
	if _G.RMC_JOB and not _G.RMC_JOB.done and os.clock() - _G.RMC_JOB.at < 600 then
		return "a job is still running: " .. _G.RMC_JOB.path
	end
	local G = guard()
	local job = { path = path, at = os.clock(), done = false, G = G }
	_G.RMC_JOB = job
	task.spawn(function()
		local ok, res = xpcall(function()
			return G.load(path, G, opts)
		end, function(e)
			return tostring(e) .. "\n" .. debug.traceback()
		end)
		job.ok, job.res, job.done = ok, res, true
	end)
	return answer(wait)
end

function R.poll(wait)
	return answer(wait)
end

return R
