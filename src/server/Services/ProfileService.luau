--[[
	ProfileService
	Small per-player facts that aren't inventory: which faction you're in, how many lives you've had,
	your Settings screen choices.
	Saved in its own DataStore; changes are written right away with UpdateAsync (always on the newest
	data), so nothing gets overwritten by an old copy.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local PlayerSettings = require(game:GetService("ReplicatedStorage").Shared.Config.PlayerSettings)

export type Profile = {
	factionId: string?,
	lives: number,
	settings: { [string]: any },
	clothing: any,
	starterDone: boolean?, -- starter quests finished + reward given (once ever)
	zombieKills: number?, -- all-time, unlocks hair colours / gear looks
}

local ProfileService = {}

local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore("Profile_v1")
end)

local cache: { [Player]: Profile } = {}

local function key(userId: number): string
	return "user_" .. userId
end

-- Loads (once) and returns the player's profile.
function ProfileService.get(player: Player): Profile
	local cached = cache[player]
	if cached then
		return cached
	end
	local profile: Profile = { factionId = nil, lives = 0, settings = {}, clothing = nil }
	local dataStore = store
	if dataStore then
		local ok, data = pcall(function()
			return dataStore:GetAsync(key(player.UserId))
		end)
		if ok and type(data) == "table" then
			profile.factionId = if type(data.factionId) == "string" then data.factionId else nil
			profile.lives = if type(data.lives) == "number" then data.lives else 0
			profile.settings = PlayerSettings.clean(data.settings)
			profile.clothing = if type(data.clothing) == "table" then data.clothing else nil
			profile.starterDone = data.starterDone == true
			profile.zombieKills = if type(data.zombieKills) == "number" then data.zombieKills else 0
		elseif not ok then
			store = nil -- e.g. Studio without API access: keep profiles in memory only
		end
	end
	cache[player] = profile
	return profile
end

-- Changes a profile (also for players who are offline: pass their userId).
function ProfileService.update(userId: number, change: (Profile) -> ())
	local online = Players:GetPlayerByUserId(userId)
	if online and cache[online] then
		change(cache[online])
	end
	local dataStore = store
	if not dataStore then
		return
	end
	task.spawn(function()
		pcall(function()
			dataStore:UpdateAsync(key(userId), function(old)
				local profile: Profile = {
					factionId = if type(old) == "table" then old.factionId else nil,
					lives = if type(old) == "table" and type(old.lives) == "number" then old.lives else 0,
					settings = PlayerSettings.clean(if type(old) == "table" then old.settings else nil),
					clothing = if type(old) == "table" then old.clothing else nil,
					starterDone = type(old) == "table" and old.starterDone == true,
					zombieKills = if type(old) == "table" and type(old.zombieKills) == "number"
						then old.zombieKills
						else 0,
				}
				change(profile)
				return {
					factionId = profile.factionId,
					lives = profile.lives,
					settings = profile.settings,
					clothing = profile.clothing,
					zombieKills = profile.zombieKills,
					starterDone = profile.starterDone,
				}
			end)
		end)
	end)
end

Players.PlayerRemoving:Connect(function(player)
	cache[player] = nil
end)

return ProfileService
