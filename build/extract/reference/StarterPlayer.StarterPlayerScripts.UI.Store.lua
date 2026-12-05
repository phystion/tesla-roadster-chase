--!strict
-- Store: the client's shared state. Controllers write what the server tells us
-- (profile, crew, lobby, ride, show); screens observe the keys they draw.
--
--   Store.set("crew", snapshot)      Store.get("crew")
--   local stop = Store.observe("crew", function(new, old) ... end)  -- runs now + on change

local Store = {}

local state: { [string]: any } = {}
local observers: { [string]: { (any, any) -> () } } = {}

function Store.get(key: string): any
	return state[key]
end

function Store.set(key: string, value: any)
	local old = state[key]
	if old == value and type(value) ~= "table" then
		return
	end
	state[key] = value
	local list = observers[key]
	if list then
		for _, fn in table.clone(list) do
			task.spawn(fn, value, old)
		end
	end
end

function Store.observe(key: string, fn: (any, any) -> ()): () -> ()
	local list = observers[key]
	if not list then
		list = {}
		observers[key] = list
	end
	table.insert(list, fn)
	task.spawn(fn, state[key], nil)
	return function()
		local l = observers[key]
		local i = l and table.find(l, fn)
		if l and i then
			table.remove(l, i)
		end
	end
end

return Store
