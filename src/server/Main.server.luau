--[[
	Server entry point. Loads every server system (one ModuleScript each), calls init() on all
	of them first (connect remotes, set up state), then start() (begin running).
	To add a system: create Services/MyService.luau with init/start and add it to the list below.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local Server = script.Parent

local services = {
	require(Server.Services.WeaponService),
	require(Server.Services.LightingService),
	require(Server.Services.SeasonService),
	require(Server.Services.ThrowableService),
	require(Server.Services.ZombieService),
	require(Server.Services.LootService),
	require(Server.Services.InventoryService),
	require(Server.Services.BannerService),
	require(Server.Services.FactionService),
	require(Server.Services.SpawnService),
	require(Server.Services.PingService),
	require(Server.Services.VehicleService),
	require(Server.Services.MovementService),
	require(Server.Services.MovementAntiCheatService),
	require(Server.Services.SettingsService),
	require(Server.Services.ClothingService),
	require(Server.Services.ServerListService),
	require(Server.Services.ReportService),
	require(Server.Services.BuildingService),
	require(Server.Services.SupplyDropService),
	require(Server.Services.AdminService),
	require(Server.Services.QuestService),
	require(Server.Services.SurvivalService),
	require(Server.Services.RadioService),
	require(Server.Services.MeleeService),
	require(Server.Services.EmoteService),
}

for _, service in services do
	if service.init then
		service.init()
	end
end

for _, service in services do
	if service.start then
		task.spawn(service.start)
	end
end

-- the test range only on the old test ground, not on the island (Dev/IslandBuilder)
if
	RunService:IsStudio()
	and GameConfig.Dev.SpawnShootingRangeInStudio
	and not game:GetService("Workspace"):GetAttribute("IslandMap")
then
	require(Server.Dev.ShootingRange).build()
end

print("[Hollow County] server ready")
