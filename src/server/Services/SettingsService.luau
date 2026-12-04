--[[
	SettingsService
	Saves each player's Settings screen choices with their profile (ProfileService) and sends them
	back when they join. Also sends the small "Your survivor" facts for the main menu.
	Changes are checked against Shared/Config/PlayerSettings and written at most every few seconds.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local PlayerSettings = require(Shared.Config.PlayerSettings)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)
local ProfileService = require(Server.Services.ProfileService)

local SAVE_DELAY = 5 -- seconds: many slider moves = one save

local SettingsService = {}

local pending: { [Player]: { [string]: any } } = {}
local syncRemote: RemoteEvent

local function flush(player: Player)
	local changes = pending[player]
	pending[player] = nil
	if not changes then
		return
	end
	ProfileService.update(player.UserId, function(profile)
		for key, value in changes do
			profile.settings[key] = value
		end
	end)
end

local function onChange(player: Player, key: string, value: any)
	if not PlayerSettings.isValid(key, value) then
		return
	end
	-- the in-memory profile changes now, the DataStore a few seconds later
	local profile = ProfileService.get(player)
	profile.settings[key] = value
	local changes = pending[player]
	if not changes then
		changes = {}
		pending[player] = changes
		task.delay(SAVE_DELAY, flush, player)
	end
	changes[key] = value
end

local function onPlayerAdded(player: Player)
	local profile = ProfileService.get(player)
	syncRemote:FireClient(player, "Settings", profile.settings)
	syncRemote:FireClient(player, "Profile", { lives = profile.lives })
end

function SettingsService.init()
	syncRemote = Remotes.event("MenuSync")
	Guard.connect(Remotes.event("SettingChange"), {
		name = "SettingChange",
		rate = 4,
		burst = 12,
		args = {
			Guard.Check.string(32),
			function(value)
				return type(value) == "boolean" or (type(value) == "number" and value == value)
			end,
		},
	}, onChange)
end

function SettingsService.start()
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(flush)
end

return SettingsService
