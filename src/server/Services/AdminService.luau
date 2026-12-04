--[[
	AdminService  (core rule: admin tools)
	Admins = the game's owner (or the owner of its group), GameConfig.Admin.UserIds, and everybody in
	Studio playtests (GameConfig.Admin.EveryoneInStudio). Every action is checked here; the client's
	panel (AdminController, F2) only asks.

	  Kick       removes the player (with a reason)
	  Ban        Roblox Ban API: hours (or -1 = forever), in every server of the game
	  Unban      by user id
	  TpTo / Bring / Heal / Kill
	  Spectate   (client side: your camera follows them)
	  SupplyDrop drops a crate now
	  Noclip     you are not checked by the movement anti-cheat (to fly around with Studio tools)
	  Refresh    sends players + their flag counts, the flag log and today's reports
	New flags are pushed to every admin live.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)
local FlagLog = require(Server.Security.FlagLog)

local AdminService = {}

local admins: { [Player]: boolean } = {}
local syncRemote: RemoteEvent

local function computeAdmin(player: Player): boolean
	if RunService:IsStudio() and GameConfig.Admin.EveryoneInStudio then
		return true
	end
	if table.find(GameConfig.Admin.UserIds, player.UserId) then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	local ok, rank = pcall(player.GetRankInGroup, player, game.CreatorId)
	return ok and rank >= 255
end

function AdminService.isAdmin(player: Player): boolean
	return admins[player] == true
end

local function notice(player: Player, text: string)
	syncRemote:FireClient(player, "Notice", text)
end

local function playerList()
	local list = {}
	for _, other in Players:GetPlayers() do
		table.insert(list, {
			userId = other.UserId,
			name = other.Name,
			displayName = other.DisplayName,
			flags = FlagLog.countsFor(other),
			admin = admins[other] == true,
		})
	end
	return list
end

local function todaysReports(): { any }
	local ok, data = pcall(function()
		return DataStoreService:GetDataStore("Reports_v1"):GetAsync("reports_" .. os.date("!%Y-%m-%d"))
	end)
	if ok and type(data) == "table" then
		local newest = {}
		for index = #data, math.max(1, #data - 49), -1 do
			table.insert(newest, data[index])
		end
		return newest
	end
	return {}
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function moveTo(player: Player, cframe: CFrame)
	local character = player.Character
	if not character then
		return
	end
	require(Server.Services.MovementAntiCheatService).allow(player, 3)
	character:PivotTo(cframe)
end

local function onAction(admin: Player, action: string, userId: number?, value: any)
	if not admins[admin] then
		FlagLog.strike(admin, "FakeAdmin", "tried admin action " .. action)
		return
	end
	local target = userId and Players:GetPlayerByUserId(userId)

	if action == "Refresh" then
		syncRemote:FireClient(admin, "Players", playerList())
		syncRemote:FireClient(admin, "Flags", FlagLog.recent(60))
		task.spawn(function()
			syncRemote:FireClient(admin, "Reports", todaysReports())
		end)
	elseif action == "Kick" and target then
		target:Kick(
			"Kicked by an admin" .. (if type(value) == "string" and value ~= "" then ": " .. value else "")
		)
		notice(admin, "Kicked " .. target.Name)
	elseif action == "Ban" and userId then
		local hours = tonumber(value) or 24
		local ok, err = pcall(function()
			Players:BanAsync({
				UserIds = { userId },
				ApplyToUniverse = true,
				Duration = if hours < 0 then -1 else math.floor(hours * 3600),
				DisplayReason = "Banned for breaking the rules",
				PrivateReason = "Banned by admin " .. admin.Name .. " (" .. admin.UserId .. ")",
				ExcludeAltAccounts = false,
			})
		end)
		notice(admin, if ok then "Banned " .. tostring(userId) else "Ban failed: " .. tostring(err))
	elseif action == "Unban" and userId then
		local ok, err = pcall(function()
			Players:UnbanAsync({ UserIds = { userId }, ApplyToUniverse = true })
		end)
		notice(admin, if ok then "Unbanned " .. tostring(userId) else "Unban failed: " .. tostring(err))
	elseif action == "TpTo" and target then
		local root = rootOf(target)
		if root then
			moveTo(admin, root.CFrame * CFrame.new(0, 0, 4))
		end
	elseif action == "Bring" and target then
		local root = rootOf(admin)
		if root then
			moveTo(target, root.CFrame * CFrame.new(0, 0, -4))
		end
	elseif action == "Heal" and target then
		local humanoid = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Health = humanoid.MaxHealth
		end
	elseif action == "Kill" and target then
		local humanoid = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:SetAttribute("LastDamageCause", "Admin")
			humanoid.Health = 0
		end
	elseif action == "SupplyDrop" then
		task.spawn(require(Server.Services.SupplyDropService).dropNow)
		notice(admin, "Supply drop on its way")
	elseif action == "Noclip" then
		local character = admin.Character
		if character then
			local on = not character:GetAttribute("AdminNoclip")
			character:SetAttribute("AdminNoclip", on)
			notice(admin, if on then "Anti-cheat ignores you now" else "Anti-cheat checks you again")
		end
	end
end

function AdminService.init()
	syncRemote = Remotes.event("AdminSync")
	Guard.connect(Remotes.event("AdminAction"), {
		name = "AdminAction",
		rate = 3,
		burst = 10,
		args = {
			Guard.Check.enum({
				"Refresh",
				"Kick",
				"Ban",
				"Unban",
				"TpTo",
				"Bring",
				"Heal",
				"Kill",
				"SupplyDrop",
				"Noclip",
			}),
			Guard.Check.optional(Guard.Check.integer(1, 2 ^ 53)),
			Guard.Check.optional(function(value)
				return (type(value) == "string" and #value <= 200) or type(value) == "number"
			end),
		},
	}, onAction)
end

function AdminService.start()
	local function add(player: Player)
		admins[player] = computeAdmin(player)
		player:SetAttribute("IsAdmin", admins[player])
	end
	for _, player in Players:GetPlayers() do
		task.spawn(add, player)
	end
	Players.PlayerAdded:Connect(add)
	Players.PlayerRemoving:Connect(function(player)
		admins[player] = nil
	end)
	-- live flags to every admin
	FlagLog.onFlag(function(entry)
		for player, isAdmin in admins do
			if isAdmin then
				syncRemote:FireClient(player, "Flag", entry)
			end
		end
	end)
end

return AdminService
