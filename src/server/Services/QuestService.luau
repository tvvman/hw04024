--[[
	QuestService  (starter quests, top right of the screen)
	Four first steps for new players:
	  FoodWater  eat or drink something        Explore   walk into a named place on the map
	  Zombie     kill a zombie                  Backpack  find a backpack
	Progress is shown with player attributes "Quest_<id>" = true. When all four are done you get the
	starter pack (GameConfig.Quests.Reward), once ever: the profile remembers it ("starterDone"),
	and then the attribute "StarterDone" hides the panel.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Items = require(Shared.Config.Items)
local Island = require(Shared.World.Island)

local Server = script.Parent.Parent
local InventoryService = require(Server.Services.InventoryService)
local ProfileService = require(Server.Services.ProfileService)
local ZombieService = require(Server.Services.ZombieService)
local Container = require(Server.Inventory.Container)

local QUESTS = { "FoodWater", "Explore", "Zombie", "Backpack" }

local QuestService = {}

local function finishIfDone(player: Player)
	if player:GetAttribute("StarterDone") then
		return
	end
	for _, id in QUESTS do
		if not player:GetAttribute("Quest_" .. id) then
			return
		end
	end
	player:SetAttribute("StarterDone", true)
	ProfileService.update(player.UserId, function(profile)
		profile.starterDone = true
	end)
	for _, entry in GameConfig.Quests.Reward do
		InventoryService.give(player, Container.newItem(entry.id, entry.count))
	end
	InventoryService.sync(player)
end

function QuestService.complete(player: Player, id: string)
	if player:GetAttribute("StarterDone") or player:GetAttribute("Quest_" .. id) then
		return
	end
	player:SetAttribute("Quest_" .. id, true)
	finishIfDone(player)
end

local function check(player: Player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		for _, location in Island.Locations do
			local dx, dz = root.Position.X - location.x, root.Position.Z - location.z
			if dx * dx + dz * dz < location.radius * location.radius then
				QuestService.complete(player, "Explore")
				break
			end
		end
	end
	for _, item in InventoryService.items(player) do
		local def = Items.get(item.id)
		if def and def.category == "Backpack" then
			QuestService.complete(player, "Backpack")
			break
		end
	end
end

function QuestService.start()
	local saveQueued: { [Player]: boolean } = {}
	ZombieService.onKilled(function(player)
		QuestService.complete(player, "Zombie")
		-- all-time zombie kills (unlock looks on the Character screen), saved a few seconds later
		local kills = ((player:GetAttribute("ZombieKills") :: number?) or 0) + 1
		player:SetAttribute("ZombieKills", kills)
		if not saveQueued[player] then
			saveQueued[player] = true
			task.delay(10, function()
				saveQueued[player] = nil
				local latest = player:GetAttribute("ZombieKills")
				ProfileService.update(player.UserId, function(profile)
					profile.zombieKills = math.max(profile.zombieKills or 0, latest or 0)
				end)
			end)
		end
	end)
	local function onPlayer(player: Player)
		task.spawn(function()
			local profile = ProfileService.get(player)
			if profile.starterDone then
				player:SetAttribute("StarterDone", true)
			end
			player:SetAttribute("ZombieKills", profile.zombieKills or 0)
		end)
	end
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	task.spawn(function()
		while true do
			task.wait(2)
			for _, player in Players:GetPlayers() do
				if not player:GetAttribute("StarterDone") then
					pcall(check, player)
				end
			end
		end
	end)
end

return QuestService
