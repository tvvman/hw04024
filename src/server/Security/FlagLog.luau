--[[
	FlagLog
	Records suspicious behaviour ("flags"). Right now flags are printed to the Output window and kept
	in memory; the admin system will show them in a panel, save them, and auto-kick/ban.

	FlagLog.add(player, category, details)      -> write a flag right away
	FlagLog.strike(player, category, details)   -> count a "strike"; only writes a flag after
	                                                StrikeThreshold strikes inside StrikeWindow seconds.
	                                                Use this for things lag can cause once in a while.
]]

local Players = game:GetService("Players")

local GameConfig = require(game:GetService("ReplicatedStorage").Shared.Config.GameConfig)

export type Flag = {
	time: number,
	userId: number,
	name: string,
	category: string,
	details: string,
}

local MAX_ENTRIES = 500

local entries: { Flag } = {}
local counts: { [number]: { [string]: number } } = {}
local strikes: { [Player]: { [string]: { number } } } = {}
local strikeCooldowns: { [Player]: { [string]: number } } = {}
local listeners: { (Flag) -> () } = {}

local FlagLog = {}

function FlagLog.add(player: Player, category: string, details: string?)
	local entry: Flag = {
		time = os.time(),
		userId = player.UserId,
		name = player.Name,
		category = category,
		details = details or "",
	}
	table.insert(entries, entry)
	if #entries > MAX_ENTRIES then
		table.remove(entries, 1)
	end

	local userCounts = counts[player.UserId]
	if not userCounts then
		userCounts = {}
		counts[player.UserId] = userCounts
	end
	userCounts[category] = (userCounts[category] or 0) + 1

	warn(string.format("[FLAG] %s (%d) %s: %s", entry.name, entry.userId, category, entry.details))

	for _, listener in listeners do
		task.spawn(listener, entry)
	end
end

function FlagLog.strike(player: Player, category: string, details: string?)
	local byCategory = strikes[player]
	if not byCategory then
		byCategory = {}
		strikes[player] = byCategory
	end
	local times = byCategory[category]
	if not times then
		times = {}
		byCategory[category] = times
	end

	local now = os.clock()
	table.insert(times, now)
	-- forget strikes older than the window
	while times[1] and now - times[1] > GameConfig.AntiCheat.StrikeWindow do
		table.remove(times, 1)
	end

	if #times >= GameConfig.AntiCheat.StrikeThreshold then
		table.clear(times)
		-- write at most one flag per category per window, so a spammer can't flood the log
		local cooldowns = strikeCooldowns[player]
		if not cooldowns then
			cooldowns = {}
			strikeCooldowns[player] = cooldowns
		end
		if now >= (cooldowns[category] or 0) then
			cooldowns[category] = now + GameConfig.AntiCheat.StrikeWindow
			FlagLog.add(player, category, details)
		end
	end
end

-- How many flags of this category the player has (whole server session).
function FlagLog.count(player: Player, category: string): number
	local userCounts = counts[player.UserId]
	return userCounts and userCounts[category] or 0
end

-- The newest `amount` flags, newest last.
-- Every category this player has been flagged for, with counts (copy).
function FlagLog.countsFor(player: Player): { [string]: number }
	return table.clone(counts[player.UserId] or {})
end

function FlagLog.recent(amount: number): { Flag }
	local result = {}
	for i = math.max(1, #entries - amount + 1), #entries do
		table.insert(result, entries[i])
	end
	return result
end

-- Call `callback(flag)` every time a flag is written (the admin system will use this).
function FlagLog.onFlag(callback: (Flag) -> ())
	table.insert(listeners, callback)
end

Players.PlayerRemoving:Connect(function(player)
	strikes[player] = nil
	strikeCooldowns[player] = nil
end)

return FlagLog
