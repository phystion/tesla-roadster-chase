-- a2_ui_check's stand-in for Shared/Net: what a client sends is recorded (M.sent), nothing reaches a server
local M = { sent = {}, listeners = {} }
function M.send(name, ...)
	table.insert(M.sent, { name, ... })
end
function M.listen(name, fn)
	M.listeners[name] = fn
	return { Disconnect = function() end }
end
function M.fire() end
return M
