--[[
	ReportService  (TAB: Report Player)
	A player reports someone on this server with a reason and a short text. The server:
	  - allows one report a minute per player, and the same person only once per 10 minutes
	  - runs the text through Roblox's text filter
	  - adds the reported player's anti-cheat flag counts (FlagLog) so admins see both together
	  - saves it in the "Reports_v1" DataStore under the day's date (the admin panel will read it)
	It never punishes anyone by itself: admins decide.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameInfo = require(Shared.Config.GameInfo)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)
local FlagLog = require(Server.Security.FlagLog)

local REASONS = GameInfo.ReportReasons
local COOLDOWN = 60
local SAME_TARGET_COOLDOWN = 600
local MAX_PER_DAY_KEY = 500

local ReportService = {}

local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore("Reports_v1")
end)

local lastReport: { [Player]: number } = {}
local lastTarget: { [Player]: { [number]: number } } = {}
local syncRemote: RemoteEvent

local function notice(player: Player, text: string)
	syncRemote:FireClient(player, "Notice", text)
end

local function filter(text: string, fromUserId: number): string
	if text == "" then
		return ""
	end
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, fromUserId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok then result else "[text could not be filtered]"
end

local function onReport(player: Player, userId: number, reason: string, details: string)
	local now = os.clock()
	if now - (lastReport[player] or -math.huge) < COOLDOWN then
		notice(player, "Please wait a minute before sending another report")
		return
	end
	local target = Players:GetPlayerByUserId(userId)
	if not target or target == player then
		notice(player, "That player isn't on this server")
		return
	end
	local targets = lastTarget[player] or {}
	lastTarget[player] = targets
	if now - (targets[userId] or -math.huge) < SAME_TARGET_COOLDOWN then
		notice(player, "You already reported this player")
		return
	end
	lastReport[player] = now
	targets[userId] = now

	local flags = FlagLog.countsFor(target)
	local record = {
		time = os.time(),
		reporter = player.UserId,
		reporterName = player.Name,
		target = target.UserId,
		targetName = target.Name,
		reason = reason,
		details = filter(details, player.UserId),
		jobId = game.JobId,
		flags = flags,
	}
	warn(string.format("[REPORT] %s reported %s: %s", player.Name, target.Name, reason))
	notice(player, "Report sent. Thank you!")

	local dataStore = store
	if not dataStore then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			dataStore:UpdateAsync("reports_" .. os.date("!%Y-%m-%d"), function(old)
				local list = if type(old) == "table" then old else {}
				table.insert(list, record)
				while #list > MAX_PER_DAY_KEY do
					table.remove(list, 1)
				end
				return list
			end)
		end)
		if not ok then
			warn("[REPORT] could not save: " .. tostring(err))
		end
	end)
end

function ReportService.init()
	syncRemote = Remotes.event("MenuSync")
	Guard.connect(Remotes.event("ReportPlayer"), {
		name = "ReportPlayer",
		rate = 0.2,
		burst = 3,
		args = {
			Guard.Check.integer(1, 2 ^ 53),
			Guard.Check.enum(REASONS),
			Guard.Check.string(300),
		},
	}, onReport)
end

function ReportService.start()
	Players.PlayerRemoving:Connect(function(player)
		lastReport[player] = nil
		lastTarget[player] = nil
	end)
end

return ReportService
