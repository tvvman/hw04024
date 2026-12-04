--[[
	Client entry point. Loads every client controller (one ModuleScript each) and calls init().
	Controllers only handle input, UI and effects. All game rules live on the server.
]]

local Controllers = script.Parent:WaitForChild("Controllers")

local controllers = {
	require(Controllers.CameraController),
	require(Controllers.WeaponHud),
	require(Controllers.WeaponController),
	require(Controllers.WeaponWatcher),
}

for _, controller in controllers do
	controller.init()
end
