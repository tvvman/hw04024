--[[
	SurvivalService  (hunger + thirst)
	Every player has two numbers (0-100) as player attributes "Hunger" and "Thirst" (100 = full).
	They go down while you're alive (faster when sprinting); at 0 you slowly lose health.
	Food & water items (category "Food" in Items.luau) fill them: right-click -> Eat / Drink.
	Both reset to full when you spawn. The HUD (bottom left) shows them.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Items = require(Shared.Config.Items)

local Server = script.Parent.Parent
local InventoryService = require(Server.Services.InventoryService)
local MovementService = require(Server.Services.MovementService)
local QuestService = require(Server.Services.QuestService)

local Config = GameConfig.Survival
local TICK = 2

local SurvivalService = {}

local function add(player: Player, name: string, amount: number)
	local value = (player:GetAttribute(name) :: number?) or 100
	player:SetAttribute(name, math.clamp(value + amount, 0, 100))
end

local function eat(player: Player, item: any): boolean
	local def = Items.get(item.id)
	if not def or item.count <= 0 then
		return false
	end
	add(player, "Hunger", def.hunger or 0)
	add(player, "Thirst", def.thirst or 0)
	item.count -= 1
	QuestService.complete(player, "FoodWater")
	return true
end

local function tick()
	for _, player in Players:GetPlayers() do
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			local fast = if MovementService.stance(player) == "Sprint" then Config.SprintMultiplier else 1
			add(player, "Hunger", -100 / Config.HungerMinutes / 60 * TICK * fast)
			add(player, "Thirst", -100 / Config.ThirstMinutes / 60 * TICK * fast)
			local starving = (player:GetAttribute("Hunger") :: number) <= 0
			local dry = (player:GetAttribute("Thirst") :: number) <= 0
			if starving or dry then
				humanoid:TakeDamage(Config.EmptyDamage * TICK)
			end
		end
	end
end

function SurvivalService.init()
	InventoryService.registerUseHandler("Food", eat)
end

function SurvivalService.start()
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function()
			player:SetAttribute("Hunger", 100)
			player:SetAttribute("Thirst", 100)
		end)
		player:SetAttribute("Hunger", 100)
		player:SetAttribute("Thirst", 100)
	end
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	task.spawn(function()
		while true do
			task.wait(TICK)
			tick()
		end
	end)
end

return SurvivalService
