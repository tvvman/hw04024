--[[
	WeaponController
	Turns player input into REQUESTS for the server:
	  - trigger (mouse click / R2)       -> WeaponFire(origin, direction, claimedPart)
	  - R / X                            -> WeaponAction("Reload") or ("Unjam") if jammed
	Everything shown here (ammo count, tracers) is a prediction for responsiveness; the server's
	values (tool attributes) always win and overwrite our guesses.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Weapons = require(Shared.Config.Weapons)
local Remotes = require(Shared.Net.Remotes)

local CameraController = require(script.Parent.CameraController)
local WeaponHud = require(script.Parent.WeaponHud)
local WeaponFx = require(script.Parent.WeaponFx)

local player = Players.LocalPlayer

local fireRemote = Remotes.event("WeaponFire")
local actionRemote = Remotes.event("WeaponAction")

type Equipped = {
	tool: Tool,
	def: Weapons.WeaponDef,
	localMag: number,
	connections: { RBXScriptConnection },
}

local equipped: Equipped? = nil
local triggerHeld = false
local lastShot = 0
local rng = Random.new()

local WeaponController = {}

---------------------------------------------------------------------------------------------------
-- helpers
---------------------------------------------------------------------------------------------------

local function characterOf(part: Instance): Model?
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		if model:FindFirstChildOfClass("Humanoid") then
			return model
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

local function serverMag(tool: Tool): number
	return tool:GetAttribute("Mag") or 0
end

local function refreshHud()
	local e = equipped
	if not e then
		return
	end
	local reserve = player:GetAttribute("Ammo_" .. e.def.ammoType) or 0
	WeaponHud.setState(
		e.localMag,
		reserve,
		e.tool:GetAttribute("Jammed") == true,
		e.tool:GetAttribute("Action") or ""
	)
end

local function spreadDirection(direction: Vector3, halfAngleDegrees: number): Vector3
	local angle = math.rad(halfAngleDegrees) * math.sqrt(rng:NextNumber())
	local spin = rng:NextNumber() * math.pi * 2
	return (CFrame.lookAt(Vector3.zero, direction) * CFrame.Angles(0, 0, spin) * CFrame.Angles(angle, 0, 0)).LookVector
end

-- Where are we aiming? Ray from the screen center, then a line from the head to that point.
local function computeAim(def: Weapons.WeaponDef): (Vector3?, Vector3?, RaycastParams?)
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not (character and head) then
		return nil, nil, nil
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, WeaponFx.folder() }

	local camera = Workspace.CurrentCamera
	local viewport = camera.ViewportSize
	local ray = camera:ViewportPointToRay(viewport.X / 2, viewport.Y / 2)

	-- start the camera ray level with the head so things behind us (third person) are ignored
	local skip = math.max(0, (head.Position - ray.Origin):Dot(ray.Direction))
	local start = ray.Origin + ray.Direction * skip
	local reach = def.range + 50
	local camHit = Workspace:Raycast(start, ray.Direction * reach, params)
	local target = if camHit then camHit.Position else start + ray.Direction * reach

	local origin = head.Position
	local toTarget = target - origin
	if toTarget.Magnitude < 0.5 then
		toTarget = ray.Direction
	end
	return origin, toTarget.Unit, params
end

---------------------------------------------------------------------------------------------------
-- firing
---------------------------------------------------------------------------------------------------

local function tryFire()
	local e = equipped
	if not e then
		return
	end
	local def, tool = e.def, e.tool

	local now = os.clock()
	if now - lastShot < 60 / def.fireRate then
		return
	end
	if (tool:GetAttribute("Action") or "") ~= "" then
		return
	end
	if tool:GetAttribute("Jammed") then
		triggerHeld = false
		WeaponHud.notice("Weapon jammed")
		return
	end
	if e.localMag <= 0 then
		triggerHeld = false
		WeaponHud.notice("Empty")
		return
	end

	local origin, direction, params = computeAim(def)
	if not (origin and direction and params) then
		return
	end
	lastShot = now

	-- What is under our crosshair? Sent as a hint; the server re-checks it (walls, distance, lag cap).
	local probe = Workspace:Raycast(origin, direction * def.range, params)
	local claimedPart: BasePart? = nil
	if probe and characterOf(probe.Instance) then
		claimedPart = probe.Instance :: BasePart
	end

	e.localMag -= 1
	refreshHud()
	fireRemote:FireServer(origin, direction, claimedPart)

	-- local effects (instant feedback)
	local muzzle = WeaponFx.muzzlePosition(tool) or origin
	WeaponFx.muzzleFlash(tool)
	WeaponFx.playSound(def.fireSoundId, tool:FindFirstChild("Handle") or tool)

	local projectile = def.projectile
	if projectile then
		WeaponFx.projectile(
			muzzle,
			direction * projectile.speed,
			projectile.gravity,
			projectile.maxLifetime,
			{ player.Character :: Model }
		)
	elseif def.pellets > 1 then
		for _ = 1, def.pellets do
			local pellet = spreadDirection(direction, def.pelletSpread)
			local hit = Workspace:Raycast(origin, pellet * def.range, params)
			WeaponFx.tracer(muzzle, if hit then hit.Position else origin + pellet * def.range)
		end
	else
		WeaponFx.tracer(muzzle, if probe then probe.Position else origin + direction * def.range)
	end

	if def.fireMode == "Semi" then
		triggerHeld = false
	end
end

---------------------------------------------------------------------------------------------------
-- equip / unequip
---------------------------------------------------------------------------------------------------

local function onReloadInput(_, inputState: Enum.UserInputState)
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	local e = equipped
	if e then
		actionRemote:FireServer(if e.tool:GetAttribute("Jammed") then "Unjam" else "Reload")
	end
	return Enum.ContextActionResult.Sink
end

local function unequip()
	local e = equipped
	if not e then
		return
	end
	for _, connection in e.connections do
		connection:Disconnect()
	end
	equipped = nil
	triggerHeld = false
	ContextActionService:UnbindAction("HC_Reload")
	CameraController.setAiming(false)
	WeaponHud.hide()
end

local function equip(tool: Tool)
	local def = Weapons.get(tool:GetAttribute("WeaponId") or "")
	if not def then
		return
	end
	unequip()

	local e: Equipped = { tool = tool, def = def, localMag = serverMag(tool), connections = {} }
	equipped = e

	local function resync()
		e.localMag = serverMag(tool)
		refreshHud()
	end

	table.insert(
		e.connections,
		tool.Activated:Connect(function()
			triggerHeld = true
			tryFire()
		end)
	)
	table.insert(
		e.connections,
		tool.Deactivated:Connect(function()
			triggerHeld = false
		end)
	)
	table.insert(e.connections, tool:GetAttributeChangedSignal("Mag"):Connect(resync))
	table.insert(e.connections, tool:GetAttributeChangedSignal("Jammed"):Connect(resync))
	table.insert(e.connections, tool:GetAttributeChangedSignal("Action"):Connect(resync))
	table.insert(e.connections, player:GetAttributeChangedSignal("Ammo_" .. def.ammoType):Connect(refreshHud))

	ContextActionService:BindActionAtPriority(
		"HC_Reload",
		onReloadInput,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.R,
		Enum.KeyCode.ButtonX
	)
	CameraController.setAiming(true)
	WeaponHud.show(def.displayName, def.fireMode, Weapons.ammoName(def.ammoType))
	refreshHud()
end

local function watchCharacter(character: Model)
	unequip()
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") and child:GetAttribute("WeaponId") then
			equip(child)
		end
	end)
	character.ChildRemoved:Connect(function(child)
		if equipped and child == equipped.tool then
			unequip()
		end
	end)
	local current = character:FindFirstChildOfClass("Tool")
	if current and current:GetAttribute("WeaponId") then
		equip(current)
	end
end

---------------------------------------------------------------------------------------------------
-- server messages (effects only)
---------------------------------------------------------------------------------------------------

local function listenToServer()
	Remotes.event("HitConfirm").OnClientEvent
		:Connect(function(_damage: number, headshot: boolean, killed: boolean)
			WeaponHud.hitmarker(headshot, killed)
		end)

	Remotes.event("WeaponNotice").OnClientEvent:Connect(function(notice: string)
		if notice == "Jammed" then
			triggerHeld = false
			WeaponHud.notice("Weapon jammed")
		elseif notice == "NoAmmo" then
			WeaponHud.notice("No ammo")
		end
	end)

	-- other players' shots
	Remotes.unreliable("ShotFx").OnClientEvent
		:Connect(function(_weaponId: string, origin: Vector3, endPoints: { Vector3 })
			for _, point in endPoints do
				WeaponFx.tracer(origin, point)
			end
		end)

	Remotes.unreliable("ProjectileFx").OnClientEvent
		:Connect(function(weaponId: string, origin: Vector3, velocity: Vector3)
			local def = Weapons.get(weaponId)
			local projectile = def and def.projectile
			if projectile then
				WeaponFx.projectile(origin, velocity, projectile.gravity, projectile.maxLifetime, {})
			end
		end)
end

---------------------------------------------------------------------------------------------------

function WeaponController.init()
	listenToServer()

	RunService.Heartbeat:Connect(function()
		local e = equipped
		if not e then
			return
		end
		if triggerHeld and e.def.fireMode == "Auto" then
			tryFire()
		end
		-- if the server rejected a shot our predicted count is off; resync once we stop shooting
		if os.clock() - lastShot > 0.6 and e.localMag ~= serverMag(e.tool) then
			e.localMag = serverMag(e.tool)
			refreshHud()
		end
	end)

	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
end

return WeaponController
