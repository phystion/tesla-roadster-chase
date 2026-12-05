-- ap2_check's stand-in for Lib/EventTally: one count the check sets (t.n); nothing touches MemoryStore
local M = {}
function M.new(opts)
	local t = { n = 0, opts = opts }
	function t:start() end
	function t:total()
		return t.n
	end
	function t:add(k)
		t.n += k
	end
	function t:flushSoon() end
	function t:close() end
	return t
end
return M
