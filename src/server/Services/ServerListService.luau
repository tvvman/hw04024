--[[
	ServerListService  (main menu: SERVERS tab, TAB: Friends)
	Every running server writes a short "I'm here" note to a shared Roblox MemoryStore every 30 s:
	name, PvP, when it started, season, players, version. The server browser reads that list.
	Joining another server = a Roblox teleport, which the SERVER does after checking:
	  - the server exists in the list and isn't full
	  - you are not in combat (hurt / hurt someone in the last GameInfo.ServerBrowser.CombatSeconds),
	    so nobody can escape a fight by switching servers
	Joining a friend: the server checks you are friends and asks Roblox which server they are in.
	Teleports and MemoryStores only work in the published game; in Studio you only see this server.
]]

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local GameInfo = require(Shared.Config.GameInfo)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)

local Config = GameInfo.ServerBrowser
local MAP_NAME = "HollowCounty_Servers_v1"

export type ServerInfo = {
	jobId: string,
	name: string,
	pvp: boolean,
	started: number, -- os.time()
	season: string,
	players: number,
	maxPlayers: number,
	version: string,
}

local ServerListService = {}

local startedAt = os.time()
local map: MemoryStoreSortedMap? = nil
local cachedList: { ServerInfo } = {}
local cachedAt = -math.huge
local refreshing = false
local syncRemote: RemoteEvent

local function isListed(): boolean
	-- private / reserved servers are not shown to everyone
	return game.PrivateServerId == "" and game.JobId ~= ""
end

local function myInfo(): ServerInfo
	return {
		jobId = game.JobId,
		name = GameInfo.serverName(game.JobId),
		pvp = GameConfig.PvPEnabled,
		started = startedAt,
		season = (Workspace:GetAttribute("Season") :: string?) or "Summer",
		players = #Players:GetPlayers(),
		maxPlayers = Players.MaxPlayers,
		version = GameInfo.Version,
	}
end

local function publish()
	if not map or not isListed() then
		return
	end
	local info = myInfo()
	local ok, err = pcall(function()
		(map :: MemoryStoreSortedMap):SetAsync(game.JobId, HttpService:JSONEncode(info), Config.ExpireSeconds)
	end)
	if not ok then
		warn("[ServerList] could not publish this server: " .. tostring(err))
	end
end

local function unpublish()
	if map and isListed() then
		pcall(function()
			(map :: MemoryStoreSortedMap):RemoveAsync(game.JobId)
		end)
	end
end

local function decode(raw: any): ServerInfo?
	if type(raw) ~= "string" then
		return nil
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(data) ~= "table" or type(data.jobId) ~= "string" then
		return nil
	end
	return {
		jobId = data.jobId,
		name = tostring(data.name),
		pvp = data.pvp == true,
		started = tonumber(data.started) or os.time(),
		season = tostring(data.season),
		players = tonumber(data.players) or 0,
		maxPlayers = tonumber(data.maxPlayers) or 0,
		version = tostring(data.version),
	}
end

-- The current list (this server always first, with live numbers).
local function getList(): { ServerInfo }
	local now = os.clock()
	if map and not refreshing and now - cachedAt >= Config.ListCacheSeconds then
		refreshing = true
		local ok, items = pcall(function()
			return (map :: MemoryStoreSortedMap):GetRangeAsync(Enum.SortDirection.Ascending, 200)
		end)
		refreshing = false
		if ok and type(items) == "table" then
			cachedAt = now
			cachedList = {}
			for _, item in items do
				local info = decode(item.value)
				if info and info.jobId ~= game.JobId then
					table.insert(cachedList, info)
				end
			end
		end
	end

	local list = { myInfo() }
	for _, info in cachedList do
		table.insert(list, info)
	end
	return list
end

local function notice(player: Player, text: string)
	syncRemote:FireClient(player, "Notice", text)
end

local function inCombat(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false -- in the menu or dead: free to go
	end
	local at = humanoid:GetAttribute("CombatAt") :: number?
	return at ~= nil and os.clock() - at < Config.CombatSeconds
end

local function teleport(player: Player, jobId: string)
	if RunService:IsStudio() then
		notice(player, "Joining other servers only works in the published game")
		return
	end
	if inCombat(player) then
		notice(player, string.format("You were just in a fight. Wait %d seconds.", Config.CombatSeconds))
		return
	end
	local options = Instance.new("TeleportOptions")
	options.ServerInstanceId = jobId
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player }, options)
	end)
	if not ok then
		warn("[ServerList] teleport failed: " .. tostring(err))
		notice(player, "Could not join that server. Try another one.")
	else
		notice(player, "Joining...")
	end
end

local function onAction(player: Player, action: string, value: any)
	if action == "List" then
		syncRemote:FireClient(player, "Servers", getList(), os.time())
	elseif action == "Join" then
		local jobId = value :: string
		if jobId == game.JobId then
			return -- already here
		end
		for _, info in getList() do
			if info.jobId == jobId then
				if info.players >= info.maxPlayers then
					notice(player, "That server is full")
					return
				end
				teleport(player, jobId)
				return
			end
		end
		notice(player, "That server is gone. Refresh the list.")
	elseif action == "JoinFriend" then
		local userId = tonumber(value)
		if not userId then
			return
		end
		local okFriend, isFriend = pcall(player.IsFriendsWith, player, userId)
		if not (okFriend and isFriend) then
			return
		end
		local ok, _, _, placeId, jobId =
			pcall(TeleportService.GetPlayerPlaceInstanceAsync, TeleportService, userId)
		if not ok or placeId ~= game.PlaceId or type(jobId) ~= "string" then
			notice(player, "Your friend isn't in a Hollow County server right now")
		elseif jobId == game.JobId then
			notice(player, "Your friend is on this server")
		else
			teleport(player, jobId)
		end
	end
end

function ServerListService.init()
	syncRemote = Remotes.event("MenuSync")
	pcall(function()
		map = MemoryStoreService:GetSortedMap(MAP_NAME)
	end)
	Guard.connect(Remotes.event("ServerAction"), {
		name = "ServerAction",
		rate = 1,
		burst = 4,
		args = {
			Guard.Check.enum({ "List", "Join", "JoinFriend" }),
			Guard.Check.optional(function(value)
				return (type(value) == "string" and #value <= 64)
					or (type(value) == "number" and value == value)
			end),
		},
	}, onAction)
end

function ServerListService.start()
	task.spawn(function()
		while true do
			publish()
			task.wait(Config.PublishSeconds)
		end
	end)
	-- player counts change: publish a bit sooner (but not on every join)
	local pending = false
	local function soon()
		if pending then
			return
		end
		pending = true
		task.delay(5, function()
			pending = false
			publish()
		end)
	end
	Players.PlayerAdded:Connect(soon)
	Players.PlayerRemoving:Connect(soon)
	game:BindToClose(unpublish)
end

return ServerListService
