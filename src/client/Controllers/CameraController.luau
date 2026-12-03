--[[
	CameraController
	Two camera modes, switched with V (keyboard) or R3 (gamepad):
	  THIRD PERSON - normal Roblox camera; while holding a gun it becomes an over-the-shoulder
	                 camera: the character turns with the camera and the mouse is locked to the
	                 crosshair in the middle of the screen.
	  FIRST PERSON - camera inside the head.
	Either way you always aim at the exact center of the screen.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer

local SHOULDER_OFFSET = Vector3.new(1.8, 0.4, 0)
local THIRD_PERSON_DISTANCE = 10

local CameraController = {}

local firstPerson = false
local aiming = false
local wasShoulder = false

local function getHumanoidAndRoot(): (Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	return character:FindFirstChildOfClass("Humanoid"),
		character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function applyMode()
	if firstPerson then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
		-- push the camera back out of the head, then allow zooming again
		player.CameraMinZoomDistance = THIRD_PERSON_DISTANCE
		task.delay(0.15, function()
			if not firstPerson then
				player.CameraMinZoomDistance = 0.5
			end
		end)
	end
end

local function onToggle(_, inputState: Enum.UserInputState)
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	firstPerson = not firstPerson
	applyMode()
	return Enum.ContextActionResult.Sink
end

local function update(dt: number)
	local humanoid, root = getHumanoidAndRoot()
	if not humanoid or not root then
		wasShoulder = false
		return
	end

	local shoulder = aiming and not firstPerson and humanoid.Health > 0 and not humanoid.Sit
	local targetOffset = if shoulder then SHOULDER_OFFSET else Vector3.zero
	humanoid.CameraOffset = humanoid.CameraOffset:Lerp(targetOffset, math.min(1, dt * 12))

	if shoulder then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		humanoid.AutoRotate = false
		local look = Workspace.CurrentCamera.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.01 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
		end
	elseif wasShoulder then
		humanoid.AutoRotate = true
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	wasShoulder = shoulder
end

-- Called by WeaponController when a gun is equipped / put away.
function CameraController.setAiming(value: boolean)
	aiming = value
end

function CameraController.isFirstPerson(): boolean
	return firstPerson
end

function CameraController.init()
	ContextActionService:BindActionAtPriority(
		"HC_ToggleCamera",
		onToggle,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.V,
		Enum.KeyCode.ButtonR3
	)
	RunService:BindToRenderStep("HC_ShoulderCamera", Enum.RenderPriority.Camera.Value + 1, update)
	player.CharacterAdded:Connect(function()
		wasShoulder = false
		applyMode()
	end)
end

return CameraController
