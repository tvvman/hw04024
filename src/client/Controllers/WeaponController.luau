--[[
	WeaponController
	Turns player input into REQUESTS for the server:
	  - aim (right mouse / L2) + trigger (left mouse / R2)  -> WeaponFire(origin, direction, claimedPart)
	    You must aim to shoot ("RMB+LMB = Fight", docs/STYLE-GUIDE.md section 4).
	  - R / X                            -> WeaponAction("Reload") or ("Unjam") if jammed
	Everything shown here (ammo count, tracers, recoil) is a prediction for responsiveness; the
	server's values (tool attributes) always win and overwrite our guesses.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Weapons = require(Shared.Config.Weapons)
local Effects = require(Shared.Config.Effects)
local Remotes = require(Shared.Net.Remotes)

local CameraController = require(script.Parent.CameraController)
local WeaponHud = require(script.Parent.WeaponHud)
local WeaponFx = require(script.Parent.WeaponFx)
local WeaponAnimator = require(script.Parent.WeaponAnimator)
local Viewmodel = require(script.Parent.Viewmodel)
local PoseAnimator = require(script.Parent.PoseAnimator)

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
local lastShotAt = 0 -- for recoil climb in bursts
local streak = 0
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
		Weapons.ammoName(e.def.ammoType),
		e.tool:GetAttribute("Jammed") == true,
		e.tool:GetAttribute("Action") or "",
		e.tool:GetAttribute("Condition") -- set by the item system later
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

-- Tracer + (for walls/ground) dust and a bullet hole. Body hits get blood from the server.
local function drawShot(
	muzzle: Vector3,
	origin: Vector3,
	direction: Vector3,
	range: number,
	params: RaycastParams
): RaycastResult?
	local result = Workspace:Raycast(origin, direction * range, params)
	WeaponFx.tracer(muzzle, if result then result.Position else origin + direction * range)
	if result and not characterOf(result.Instance) then
		WeaponFx.impact(result)
	end
	return result
end

local function dryFire(e: Equipped, message: string)
	triggerHeld = false
	WeaponHud.notice(message)
	WeaponFx.playSound(e.def.sounds.empty, e.tool:FindFirstChild("Handle") or e.tool, 0.6)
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

	if CameraController.isUiOpen() or not CameraController.isAiming() then
		return -- hold right mouse / L2 to aim first; keep the trigger state so auto fire starts on aim
	end
	local now = os.clock()
	if now - lastShot < 60 / def.fireRate then
		return
	end
	if (tool:GetAttribute("Action") or "") ~= "" then
		return
	end
	if tool:GetAttribute("Jammed") then
		dryFire(e, "Weapon jammed")
		return
	end
	if e.localMag <= 0 then
		dryFire(e, "Empty")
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

	-- local feedback (instant, cosmetic)
	local muzzle = WeaponFx.muzzlePosition(tool) or origin
	WeaponFx.muzzleFlash(tool)
	WeaponFx.playSound(def.sounds.fire, tool:FindFirstChild("Handle") or tool, 1, 0.04)
	-- each gun has its own recoil; full-auto bursts climb a little more with every shot
	streak = if now - lastShotAt < 60 / def.fireRate * 1.8 then streak + 1 else 0
	lastShotAt = now
	local climb = (1 + math.min(streak, 12) * (def.recoil.climb or 0))
		* ((tool:GetAttribute("RecoilMult") :: number?) or 1)
	CameraController.recoil(def.recoil.kick * climb, def.recoil.shake, def.recoil.side)
	Viewmodel.kick(def.recoil.kick)
	PoseAnimator.kick(def.recoil.kick)
	WeaponAnimator.fire(math.clamp(def.recoil.kick / 2, 0.4, 1.2))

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
			drawShot(muzzle, origin, spreadDirection(direction, def.pelletSpread), def.range, params)
		end
	else
		drawShot(muzzle, origin, direction, def.range, params)
	end

	if def.fireMode == "Semi" then
		triggerHeld = false
	end
end

---------------------------------------------------------------------------------------------------
-- input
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

local function onAimInput(_, inputState: Enum.UserInputState)
	local aiming = inputState == Enum.UserInputState.Begin
	if inputState ~= Enum.UserInputState.Begin and inputState ~= Enum.UserInputState.End then
		aiming = false
	end
	CameraController.setAiming(aiming)
	WeaponAnimator.setAiming(aiming)
	return Enum.ContextActionResult.Sink
end

---------------------------------------------------------------------------------------------------
-- equip / unequip
---------------------------------------------------------------------------------------------------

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
	ContextActionService:UnbindAction("HC_Aim")
	CameraController.setGunEquipped(false)
	WeaponAnimator.unequip()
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

	local function onActionChanged()
		local action = tool:GetAttribute("Action") or ""
		if action == "Reloading" then
			WeaponAnimator.playReload(def.reloadTime)
		elseif action == "Unjamming" then
			WeaponAnimator.playReload(def.unjamTime)
		else
			WeaponAnimator.stopReload()
		end
		resync()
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
	table.insert(e.connections, tool:GetAttributeChangedSignal("Action"):Connect(onActionChanged))
	table.insert(e.connections, player:GetAttributeChangedSignal("Ammo_" .. def.ammoType):Connect(refreshHud))

	ContextActionService:BindActionAtPriority(
		"HC_Reload",
		onReloadInput,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.R,
		Enum.KeyCode.ButtonX
	)
	ContextActionService:BindActionAtPriority(
		"HC_Aim",
		onAimInput,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.UserInputType.MouseButton2,
		Enum.KeyCode.ButtonL2
	)
	CameraController.setGunEquipped(true)
	WeaponAnimator.equip(tool, def)
	WeaponHud.show(def.displayName, def.fireMode, (tool:GetAttribute("MagSize") :: number?) or def.magSize)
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

local function equippedToolOf(shooter: Player?): Tool?
	local character = shooter and shooter.Character
	return character and character:FindFirstChildOfClass("Tool")
end

local function listenToServer()
	Remotes.event("HitConfirm").OnClientEvent
		:Connect(function(_damage: number, headshot: boolean, killed: boolean)
			WeaponHud.hitmarker(headshot, killed)
			local sounds = Effects.Sounds
			local soundId = if killed and sounds.Kill ~= ""
				then sounds.Kill
				elseif headshot and sounds.Headshot ~= "" then sounds.Headshot
				else sounds.Hitmarker
			WeaponFx.playSound(soundId, Workspace.CurrentCamera, 0.5, 0)
		end)

	Remotes.event("WeaponNotice").OnClientEvent:Connect(function(notice: string)
		local e = equipped
		if notice == "Jammed" and e then
			dryFire(e, "Weapon jammed")
		elseif notice == "NoAmmo" then
			WeaponHud.notice("No ammo")
		end
	end)

	-- where the server says bullets hit a body
	Remotes.unreliable("BloodFx").OnClientEvent:Connect(function(positions: { Vector3 })
		for _, position in positions do
			WeaponFx.blood(position)
		end
	end)

	-- other players' shots
	Remotes.unreliable("ShotFx").OnClientEvent
		:Connect(function(shooter: Player?, weaponId: string, origin: Vector3, endPoints: { Vector3 })
			local def = Weapons.get(weaponId)
			local tool = equippedToolOf(shooter)
			local muzzle = if tool then WeaponFx.muzzlePosition(tool) or origin else origin
			if tool and def then
				WeaponFx.muzzleFlash(tool)
				WeaponFx.playSound(def.sounds.fire, tool:FindFirstChild("Handle") or tool, 1, 0.04)
			end

			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			local ignore: { Instance } = { WeaponFx.folder() }
			if shooter and shooter.Character then
				table.insert(ignore, shooter.Character)
			end
			params.FilterDescendantsInstances = ignore

			for _, point in endPoints do
				local toPoint = point - origin
				if toPoint.Magnitude > 0.1 then
					-- re-find the surface just past the end point to draw the right dust / hole
					drawShot(muzzle, origin, toPoint.Unit, toPoint.Magnitude + 1, params)
				end
			end
		end)

	Remotes.unreliable("ProjectileFx").OnClientEvent
		:Connect(function(shooter: Player?, weaponId: string, origin: Vector3, velocity: Vector3)
			local def = Weapons.get(weaponId)
			local projectile = def and def.projectile
			if not (def and projectile) then
				return
			end
			local tool = equippedToolOf(shooter)
			if tool then
				WeaponFx.playSound(def.sounds.fire, tool:FindFirstChild("Handle") or tool, 1, 0.04)
			end
			local ignore: { Instance } = {}
			if shooter and shooter.Character then
				table.insert(ignore, shooter.Character)
			end
			WeaponFx.projectile(origin, velocity, projectile.gravity, projectile.maxLifetime, ignore)
		end)
end

---------------------------------------------------------------------------------------------------

function WeaponController.init()
	WeaponAnimator.init()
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
