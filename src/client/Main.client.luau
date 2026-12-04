--[[
	Client entry point. Loads every client controller (one ModuleScript each) and calls init().
	Controllers only handle input, camera, UI, effects and sounds. All game rules live on the server.
]]

local Controllers = script.Parent:WaitForChild("Controllers")

local controllers = {
	require(Controllers.CameraController),
	require(Controllers.HudController),
	require(Controllers.Hotbar),
	require(Controllers.WeaponHud),
	require(Controllers.SeasonController),
	require(Controllers.SnowController),
	require(Controllers.TallGrassController),
	require(Controllers.WeaponController),
	require(Controllers.WeaponWatcher),
	require(Controllers.ThrowController),
	require(Controllers.PromptController),
	require(Controllers.InventoryController),
	require(Controllers.FactionController),
	require(Controllers.FactionVisualsController),
	require(Controllers.DeathController),
	require(Controllers.PingController),
	require(Controllers.VehicleController),
}

for _, controller in controllers do
	controller.init()
end
