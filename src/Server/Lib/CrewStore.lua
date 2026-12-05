--!strict
-- CrewStore: where crews are kept (CrewService; rules in Shared/CrewConfig). One DataStore with three kinds of key:
--   "c_<id>"        the crew: { v = 1, id, name, tag, code, owner = UserId, created, total,
--                   members = { ["<UserId>"] = { n = name, d = display name, b = their Best Chase, j = joined } },
--                   pic = the crew's picture (an Image or Decal asset id; nil = none), picType = 1 Image | 13 Decal }
--                   (pic / picType added 2026-11-07: older records simply have none)
--   "code_<CODE>"   -> id   (its invite code; one crew per code)
--   "name_<lower>"  -> id   (crew names are unique, any case; "" = free again)
-- and one OrderedDataStore: key id -> the crew's total (the TOP GANGS board).
-- Live servers use CrewConfig.Stores. Studio never does: with DataService's TestStore attribute set (a name with
-- TEST in it) it uses "<TestStore>_Crews" / "<TestStore>_CrewChase"; otherwise an in-memory store that keeps JSON
-- like a DataStore, so what the server writes is checked the same way.
-- Every call is retried (Tries) and returns ok first: (ok, value).
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrewConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CrewConfig"))

local CrewStore = {}

local TRIES = 3
local BUDGET_WAIT = 6 -- s a call may wait for DataStore budget before it gives up (live / test)

local function mockStore()
	local data: { [string]: string } = {}
	local function decode(s: string?): any
		return if s then HttpService:JSONDecode(s) else nil
	end
	return {
		UpdateAsync = function(_, key: string, fn: (any) -> any): any
			local new = fn(decode(data[key]))
			if new == nil then
				return nil
			end
			data[key] = HttpService:JSONEncode(new)
			return decode(data[key])
		end,
		GetAsync = function(_, key: string): any
			return decode(data[key])
		end,
		RemoveAsync = function(_, key: string): any
			local old = data[key]
			data[key] = nil
			return decode(old)
		end,
		_data = data,
	}
end

local function mockBoard()
	local data: { [string]: number } = {}
	return {
		SetAsync = function(_, key: string, v: number)
			data[key] = v
		end,
		RemoveAsync = function(_, key: string)
			data[key] = nil
		end,
		GetSortedAsync = function(_, ascending: boolean, size: number): any
			local list = {}
			for k, v in data do
				table.insert(list, { key = k, value = v })
			end
			table.sort(list, function(a, b)
				if a.value ~= b.value then
					return if ascending then a.value < b.value else a.value > b.value
				end
				return a.key < b.key
			end)
			local page = {}
			for i = 1, math.min(size, #list) do
				page[i] = list[i]
			end
			return {
				IsFinished = true,
				GetCurrentPage = function()
					return page
				end,
			}
		end,
		_data = data,
	}
end

local store: any, board: any = nil, nil
CrewStore.mode = "mock" -- live | test | mock
if not RunService:IsStudio() then
	store = DataStoreService:GetDataStore(CrewConfig.Stores.Crews)
	board = DataStoreService:GetOrderedDataStore(CrewConfig.Stores.Board)
	CrewStore.mode = "live"
else
	local services = script.Parent.Parent:FindFirstChild("Services")
	local ds = services and services:FindFirstChild("DataService")
	local test = ds and ds:GetAttribute("TestStore")
	if type(test) == "string" and string.find(string.upper(test), "TEST", 1, true) then
		store = DataStoreService:GetDataStore(test .. "_Crews")
		board = DataStoreService:GetOrderedDataStore(test .. "_CrewChase")
		CrewStore.mode = "test"
	else
		store, board = mockStore(), mockBoard()
	end
end

local function budget(kind: Enum.DataStoreRequestType)
	if CrewStore.mode == "mock" then
		return
	end
	local deadline = os.clock() + BUDGET_WAIT
	while DataStoreService:GetRequestBudgetForRequestType(kind) <= 0 and os.clock() < deadline do
		task.wait(0.5)
	end
end

local function try<T>(kind: Enum.DataStoreRequestType, fn: () -> T): (boolean, T?)
	for i = 1, TRIES do
		budget(kind)
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn("[CrewStore]", result)
		if i < TRIES then
			task.wait(i)
		end
	end
	return false, nil
end

-- fn(old) -> new (nil = don't write). Returns (ok, the value stored after it: nil when nothing was written).
-- fn must not yield and may run more than once (a live DataStore retries it on conflicts).
function CrewStore.update(key: string, fn: (any) -> any): (boolean, any)
	return try(Enum.DataStoreRequestType.UpdateAsync, function()
		return store:UpdateAsync(key, fn)
	end)
end

function CrewStore.get(key: string): (boolean, any)
	return try(Enum.DataStoreRequestType.GetAsync, function()
		return store:GetAsync(key)
	end)
end

function CrewStore.remove(key: string): boolean
	local ok = try(Enum.DataStoreRequestType.SetIncrementAsync, function()
		return store:RemoveAsync(key)
	end)
	return ok
end

function CrewStore.setScore(id: string, total: number): boolean
	local ok = try(Enum.DataStoreRequestType.SetIncrementSortedAsync, function()
		board:SetAsync(id, math.max(0, math.floor(total)))
		return true
	end)
	return ok
end

function CrewStore.removeScore(id: string): boolean
	local ok = try(Enum.DataStoreRequestType.SetIncrementSortedAsync, function()
		board:RemoveAsync(id)
		return true
	end)
	return ok
end

-- The best `n` crews: (ok, { { key = id, value = total } }), highest first.
function CrewStore.top(n: number): (boolean, { any })
	local ok, list = try(Enum.DataStoreRequestType.GetSortedAsync, function()
		local pages = board:GetSortedAsync(false, math.clamp(n, 1, 100))
		return pages:GetCurrentPage()
	end)
	return ok, list or {}
end

-- Studio checks: the in-memory tables (nil on a real store).
function CrewStore.debugData(): any
	if CrewStore.mode ~= "mock" then
		return nil
	end
	return { crews = store._data, board = board._data }
end

return CrewStore
