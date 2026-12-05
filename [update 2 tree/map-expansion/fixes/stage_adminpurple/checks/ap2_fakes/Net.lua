-- ap2_check's stand-in for Shared/Net (a2_ui_check's, + `on` for a server module): what is sent / fired is recorded, nothing travels
local M = { sent = {}, fired = {}, listeners = {}, handlers = {} }
function M.send(name, ...)
	table.insert(M.sent, { name, ... })
end
function M.listen(name, fn)
	M.listeners[name] = fn
	return { Disconnect = function() end }
end
function M.on(name, fn)
	M.handlers[name] = fn
	return { Disconnect = function() end }
end
function M.fire(player, name, ...)
	table.insert(M.fired, { player, name, ... })
end
return M
