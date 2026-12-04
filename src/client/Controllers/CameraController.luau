--[[
	CameraController  (docs/STYLE-GUIDE.md section 4)

	  Default      first person (realistic style); V switches to third person behind and above
	  Z            shift-lock on/off: mouse locked to the screen centre, character turns with the
	               camera and is offset slightly to the side (for strafing / aiming)
	  V            first person / third person ("Perspective")
	  Right mouse  aim (only with a gun): camera moves in close over the shoulder, field of view
	  / L2         narrows, the small crosshair circle appears. Shooting needs aim (RMB + LMB).

	Also "game feel" that only exists on your screen: recoil kick that springs back, camera shake.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Effects = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Effects)
local Settings = require(script.Parent.Parent.Settings)

local player = Players.LocalPlayer

local DEFAULT_DISTANCE = 16 -- studs behind the character at spawn / after aiming
local AIM_DISTANCE = 8 -- studs while aiming (over the shoulder)
local SHIFTLOCK_OFFSET = Vector3.new(1.75, 0.3, 0)
local AIM_OFFSET = Vector3.new(2.1, 0.45, 0)
local NORMAL_FOV = 70

local CameraController = {}

local firstPerson = true -- realistic style: first person by default, V for third person
local shiftLock = false
local gunEquipped = false
local aiming = false
local uiOpen = false -- a full-screen menu (inventory) is open: free mouse, no aiming
local wasLocked = false
local defaultMaxZoom = 32
local savedZoom = DEFAULT_DISTANCE
local changedCallbacks: { () -> () } = {}

-- recoil spring (degrees) and shake
local kickPitch, kickYaw = 0, 0
local appliedPitch, appliedYaw = 0, 0
local shake = 0

-- movement feel (style guide section 0): head bob, sprint FOV, slide tilt
local SPRINT_FOV_BONUS = 5
local SLIDE_TILT = 8 -- degrees the view tips back while sliding
local BOB_VERTICAL, BOB_SIDE = 0.05, 0.02 -- studs at walking speed
local bobTime = 0
local slidePitch = 0

local function getHumanoidAndRoot(): (Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	return character:FindFirstChildOfClass("Humanoid"),
		character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function currentZoom(): number
	local camera = Workspace.CurrentCamera
	return (camera.CFrame.Position - camera.Focus.Position).Magnitude
end

-- Forces the Roblox camera to a distance, then lets the player scroll freely again.
local function setZoom(distance: number)
	player.CameraMaxZoomDistance = math.max(defaultMaxZoom, distance)
	player.CameraMinZoomDistance = distance
	task.delay(0.15, function()
		if not firstPerson and not aiming then
			player.CameraMinZoomDistance = 0.5
		end
	end)
end

local function notify()
	for _, callback in changedCallbacks do
		task.spawn(callback)
	end
end

local function applyPerspective()
	if firstPerson then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
		setZoom(DEFAULT_DISTANCE)
	end
end

local function onPerspective(_, state: Enum.UserInputState)
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	firstPerson = not firstPerson
	applyPerspective()
	notify()
	return Enum.ContextActionResult.Sink
end

local function onShiftLock(_, state: Enum.UserInputState)
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	shiftLock = not shiftLock
	notify()
	return Enum.ContextActionResult.Sink
end

local function updateCharacter(dt: number)
	local humanoid, root = getHumanoidAndRoot()
	if not humanoid or not root then
		wasLocked = false
		UserInputService.MouseIconEnabled = true
		return
	end

	local usable = humanoid.Health > 0 and not humanoid.Sit and not firstPerson and not uiOpen
	local aimLock = usable and aiming
	local locked = usable and (shiftLock or aiming)
	-- the mouse pointer is only shown when you can actually click things (menus); never while the
	-- mouse is locked to the middle (first person, aiming, shift-lock): the crosshair shows instead
	local alive = humanoid.Health > 0
	UserInputService.MouseIconEnabled = uiOpen or not alive or not (locked or firstPerson or aiming)
	local targetOffset = if aimLock then AIM_OFFSET elseif locked then SHIFTLOCK_OFFSET else Vector3.zero
	humanoid.CameraOffset = humanoid.CameraOffset:Lerp(targetOffset, math.min(1, dt * 12))

	if locked then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		humanoid.AutoRotate = false
		local look = Workspace.CurrentCamera.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.01 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
		end
	elseif wasLocked then
		humanoid.AutoRotate = true
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	wasLocked = locked
end

local function updateFeel(dt: number)
	local camera = Workspace.CurrentCamera

	local normalFov = Settings.get("FieldOfView") or NORMAL_FOV
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local stance = character and character:GetAttribute("Stance")
	local moving = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1 and humanoid.Health > 0
	local heldTool = character and character:FindFirstChildOfClass("Tool")
	local opticFov = heldTool and heldTool:GetAttribute("AimFov") :: number?
	local targetFov = if aiming
		then (opticFov or Effects.AimFieldOfView) * normalFov / NORMAL_FOV
		else normalFov
	if not aiming and stance == "Sprint" and moving then
		targetFov += SPRINT_FOV_BONUS
	end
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

	slidePitch += ((if stance == "Slide" then SLIDE_TILT else 0) - slidePitch) * math.min(1, dt * 10)
	local targetPitch, targetYaw = kickPitch + jitterPitch + slidePitch, kickYaw + jitterYaw
	local deltaPitch, deltaYaw = targetPitch - appliedPitch, targetYaw - appliedYaw
	appliedPitch, appliedYaw = targetPitch, targetYaw

	-- head bob in first person (position is rebuilt by Roblox every frame, so it never adds up)
	local bob = CFrame.identity
	if firstPerson and moving and humanoid and not humanoid.Sit and stance ~= "Slide" then
		local speedScale = math.clamp(humanoid.WalkSpeed / 16, 0.4, 1.6)
		bobTime += dt * 8 * speedScale
		bob = CFrame.new(
			math.cos(bobTime / 2) * BOB_SIDE * speedScale,
			math.abs(math.sin(bobTime)) * BOB_VERTICAL * speedScale,
			0
		)
	end

	if deltaPitch ~= 0 or deltaYaw ~= 0 or roll ~= 0 or bob ~= CFrame.identity then
		camera.CFrame = camera.CFrame
			* CFrame.Angles(math.rad(deltaPitch), math.rad(deltaYaw), math.rad(roll))
			* bob
	end
end

---------------------------------------------------------------------------------------------------
-- API for other controllers
---------------------------------------------------------------------------------------------------

-- WeaponController: a gun was taken out / put away.
function CameraController.setGunEquipped(value: boolean)
	gunEquipped = value
	if not value then
		CameraController.setAiming(false)
	end
end

-- WeaponController: right mouse / L2 pressed or released (ignored without a gun).
function CameraController.setAiming(value: boolean)
	value = value and gunEquipped and not uiOpen
	if value == aiming then
		return
	end
	aiming = value
	if not firstPerson then
		if value then
			savedZoom = currentZoom()
			player.CameraMaxZoomDistance = AIM_DISTANCE
		else
			setZoom(math.max(savedZoom, 4))
		end
	end
	notify()
end

-- InventoryController: a full-screen menu opened / closed (frees the mouse, stops aiming).
function CameraController.setUiOpen(value: boolean)
	uiOpen = value
	if value then
		CameraController.setAiming(false)
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		if firstPerson then
			player.CameraMode = Enum.CameraMode.Classic -- first person would keep the mouse locked
		end
	elseif firstPerson then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	end
end

function CameraController.isUiOpen(): boolean
	return uiOpen
end

function CameraController.isAiming(): boolean
	return aiming
end

function CameraController.isFirstPerson(): boolean
	return firstPerson
end

function CameraController.isShiftLocked(): boolean
	return shiftLock
end

-- Called whenever perspective / shift-lock / aim changes (the HUD uses this).
function CameraController.onChanged(callback: () -> ())
	table.insert(changedCallbacks, callback)
end

-- One shot of recoil: `kick` degrees up, `side` how much it wobbles sideways (per gun, Weapons.luau),
-- `shakeAmount` 0..1 (only with Camera shake on in Settings; the kick itself always happens).
-- Gamepads get softer recoil (aiming with a stick is harder than with a mouse).
function CameraController.recoil(kick: number, shakeAmount: number, side: number?)
	local scale = if aiming then 0.6 else 1
	if UserInputService:GetLastInputType().Name:find("Gamepad") then
		scale *= 0.7
	end
	kickPitch += kick * scale
	kickYaw += (math.random() * 2 - 1) * kick * (side or 0.35) * scale
	if Effects.CameraShake and Settings.get("CameraShake") then
		shake = math.min(1.5, shake + shakeAmount)
	end
end

function CameraController.init()
	defaultMaxZoom = player.CameraMaxZoomDistance

	ContextActionService:BindActionAtPriority(
		"HC_Perspective",
		onPerspective,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.V,
		Enum.KeyCode.ButtonR3
	)
	ContextActionService:BindActionAtPriority(
		"HC_ShiftLock",
		onShiftLock,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.Z
	)
	RunService:BindToRenderStep("HC_CameraCharacter", Enum.RenderPriority.Camera.Value + 1, updateCharacter)
	RunService:BindToRenderStep("HC_CameraFeel", Enum.RenderPriority.Camera.Value + 2, updateFeel)

	player.CharacterAdded:Connect(function()
		wasLocked = false
		aiming = false
		applyPerspective()
	end)
	if player.Character then
		applyPerspective()
	end
end

return CameraController
