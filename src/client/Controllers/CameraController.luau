--[[
	CameraController
	Two camera modes, switched with V (keyboard) or R3 (gamepad):
	  THIRD PERSON - normal Roblox camera; while holding a gun it becomes an over-the-shoulder
	                 camera: the character turns with the camera and the mouse is locked to the
	                 crosshair in the middle of the screen.
	  FIRST PERSON - camera inside the head.
	Either way you always aim at the exact center of the screen.

	Also handles "game feel" that only exists on your screen:
	  - aim zoom (right mouse / L2) narrows the field of view
	  - recoil kick: the view jumps up a little on each shot and springs back
	  - camera shake
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Effects = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Effects)

local player = Players.LocalPlayer

local SHOULDER_OFFSET = Vector3.new(1.8, 0.4, 0)
local THIRD_PERSON_DISTANCE = 10
local NORMAL_FOV = 70

local CameraController = {}

local firstPerson = false
local aiming = false
local wasShoulder = false
local aimingDownSights = false

-- recoil spring (degrees) and shake
local kickPitch, kickYaw = 0, 0 -- where the spring wants the offset to be
local appliedPitch, appliedYaw = 0, 0 -- what we already added to the camera
local shake = 0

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

local function updateFeel(dt: number)
	local camera = Workspace.CurrentCamera

	-- field of view: zoom while aiming
	local targetFov = if aimingDownSights and aiming then Effects.AimFieldOfView else NORMAL_FOV
	camera.FieldOfView += (targetFov - camera.FieldOfView) * math.min(1, dt * 14)

	-- recoil: the camera modules read the current camera angle each frame, so we only add the
	-- CHANGE of our offset; when the spring returns to 0 the view returns to where it was.
	local recover = math.min(1, dt * 9)
	kickPitch -= kickPitch * recover
	kickYaw -= kickYaw * recover

	shake = math.max(0, shake - dt * 4)
	local jitterPitch = if shake > 0 then (math.random() * 2 - 1) * shake * 0.25 else 0
	local jitterYaw = if shake > 0 then (math.random() * 2 - 1) * shake * 0.25 else 0
	-- roll is not kept by the camera modules, so it is applied fresh every frame
	local roll = if shake > 0 then (math.random() * 2 - 1) * shake * 0.6 else 0

	local targetPitch, targetYaw = kickPitch + jitterPitch, kickYaw + jitterYaw
	local deltaPitch, deltaYaw = targetPitch - appliedPitch, targetYaw - appliedYaw
	appliedPitch, appliedYaw = targetPitch, targetYaw

	if deltaPitch ~= 0 or deltaYaw ~= 0 or roll ~= 0 then
		camera.CFrame = camera.CFrame
			* CFrame.Angles(math.rad(deltaPitch), math.rad(deltaYaw), math.rad(roll))
	end
end

-- Called by WeaponController when a gun is equipped / put away.
function CameraController.setAiming(value: boolean)
	aiming = value
	if not value then
		aimingDownSights = false
	end
end

-- Right mouse / L2 held.
function CameraController.setAimingDownSights(value: boolean)
	aimingDownSights = value
end

-- One shot of recoil: `kick` degrees up (+ a little random sideways), `shakeAmount` 0..1.
function CameraController.recoil(kick: number, shakeAmount: number)
	if not Effects.CameraShake then
		return
	end
	local scale = if aimingDownSights then 0.6 else 1
	kickPitch += kick * scale
	kickYaw += (math.random() * 2 - 1) * kick * 0.35 * scale
	shake = math.min(1.5, shake + shakeAmount)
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
	RunService:BindToRenderStep("HC_CameraFeel", Enum.RenderPriority.Camera.Value + 2, updateFeel)
	player.CharacterAdded:Connect(function()
		wasShoulder = false
		applyMode()
	end)
end

return CameraController
