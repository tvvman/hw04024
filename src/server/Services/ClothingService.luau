--[[
	ClothingService
	Dresses every character from the outfit its player chose on the Clothes tab (Shared/Config/Clothing).
	Nobody wears their Roblox avatar (StarterPlayer.LoadCharacterAppearance = false): the plain body is
	coloured part by part (skin, sleeves, pants, boots, gloves) and the rest (hair, hats, vests, packs,
	masks, hoods) are small parts welded to the body. Outfits are saved with the profile (every server).
	The client only sends "I want this outfit"; the server cleans every number before using it.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local Clothing = require(Shared.Config.Clothing)
local OutfitBuilder = require(Shared.World.OutfitBuilder)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)
local ProfileService = require(Server.Services.ProfileService)
local InventoryService = require(Server.Services.InventoryService)

local SAVE_DELAY = 4

local ClothingService = {}

local pending: { [Player]: boolean } = {}

local dress = OutfitBuilder.dress

local wornBy: { [Player]: { [string]: { number } } } = {}

local function outfitOf(player: Player): any
	return Clothing.compose(ProfileService.get(player).clothing, wornBy[player])
end

local function appearanceOf(player: Player): any
	return Clothing.clean(ProfileService.get(player).clothing)
end

local function onCharacter(player: Player, character: Model)
	character:WaitForChild("Humanoid", 10)
	character:WaitForChild("UpperTorso", 10)
	dress(character, outfitOf(player))
end

local function onChange(player: Player, outfit: any)
	local clean = Clothing.clean(outfit, (player:GetAttribute("ZombieKills") :: number?) or 0)
	local profile = ProfileService.get(player)
	profile.clothing = clean
	if player.Character then
		dress(player.Character, outfitOf(player))
	end
	if not pending[player] then
		pending[player] = true
		task.delay(SAVE_DELAY, function()
			pending[player] = nil
			local latest = ProfileService.get(player).clothing
			ProfileService.update(player.UserId, function(saved)
				saved.clothing = latest
			end)
		end)
	end
end

local function onPlayerAdded(player: Player)
	Remotes.event("MenuSync"):FireClient(player, "Clothing", appearanceOf(player))
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

function ClothingService.init()
	InventoryService.onWornChanged(function(player, worn)
		wornBy[player] = worn
		if player.Character and player.Character:FindFirstChild("UpperTorso") then
			dress(player.Character, outfitOf(player))
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		wornBy[player] = nil
	end)
	Guard.connect(Remotes.event("ClothingChange"), {
		name = "ClothingChange",
		rate = 2,
		burst = 6,
		args = {
			function(value)
				return type(value) == "table"
			end,
		},
	}, onChange)
end

function ClothingService.start()
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
end

return ClothingService
