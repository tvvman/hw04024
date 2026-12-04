--[[
	DataService
	Saves and loads player data with a Roblox DataStore.

	Session locking: when a server loads your data it writes a "lock" with its id. Another server
	refuses to load it while the lock is fresh, so the same account can't be loaded twice at once
	(the classic way to duplicate items). The lock is released when you leave.

	In Studio, saving only works if "Enable Studio Access to API Services" is on
	(Home > Game Settings > Security). Without it you play with a fresh, unsaved inventory.
]]

local DataStoreService = game:GetService("DataStoreService")

local STORE_NAME = "PlayerData_v1"
local LOCK_TIMEOUT = 180 -- seconds; a lock older than this is considered abandoned (server crashed)
local RETRIES = 3

export type LoadStatus = "ok" | "locked" | "unavailable"

local DataService = {}

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[DataService] DataStore unavailable, progress will NOT be saved:", result)
	end
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function retry<T>(callback: () -> T): (boolean, T | string)
	local ok, result
	for attempt = 1, RETRIES do
		ok, result = pcall(callback)
		if ok then
			return true, result
		end
		if string.find(tostring(result), "Studio") or string.find(tostring(result), "API") then
			-- Studio without API access: retrying won't help, stop saving for this session
			warn("[DataService] DataStore blocked (turn on Studio Access to API Services). Not saving.")
			store = nil
			break
		end
		task.wait(attempt)
	end
	return false, tostring(result)
end

-- Loads (and locks) a player's data. Returns the saved table (empty table for new players).
function DataService.load(player: Player): (any, LoadStatus)
	local dataStore = store
	if not dataStore then
		return {}, "unavailable"
	end
	for _ = 1, 4 do
		local locked = false
		local ok, result = retry(function()
			return dataStore:UpdateAsync(keyFor(player), function(old)
				old = old or {}
				local lock = old.lock
				if lock and lock.jobId ~= game.JobId and os.time() - lock.time < LOCK_TIMEOUT then
					locked = true
					return nil -- cancel: another server still owns this data
				end
				old.lock = { jobId = game.JobId, time = os.time() }
				return old
			end)
		end)
		if not ok then
			warn("[DataService] could not load", player.Name, result)
			return {}, "unavailable"
		end
		if not locked then
			return result or {}, "ok"
		end
		task.wait(6) -- maybe the other server is just finishing its save
	end
	return nil, "locked"
end

-- Saves a player's data. `release` = also remove the lock (player is leaving).
function DataService.save(player: Player, data: { [string]: any }, release: boolean): boolean
	local dataStore = store
	if not dataStore then
		return false
	end
	local ok, result = retry(function()
		return dataStore:UpdateAsync(keyFor(player), function(old)
			old = old or {}
			if old.lock and old.lock.jobId ~= game.JobId then
				return nil -- another server took over; never overwrite its newer data
			end
			local new = table.clone(data)
			new.lock = if release then nil else { jobId = game.JobId, time = os.time() }
			return new
		end)
	end)
	if not ok then
		warn("[DataService] save failed for", player.Name, result)
	end
	return ok
end

function DataService.available(): boolean
	return store ~= nil
end

return DataService
