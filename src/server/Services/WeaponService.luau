--[[
	WeaponService  (System #1: server-authoritative guns)

	The client only ever says "I pulled the trigger from HERE in THIS direction (and I think I hit
	THAT part)". Everything else is decided here:

	  1. Is the player alive and actually holding a real, server-created gun?
	  2. Is the gun ready (not reloading / unjamming / jammed) with a round in the magazine?
	  3. Fire rate: may this player fire again yet? (token bucket per player, exact long-run rate)
	  4. Origin: is the shot coming from the player's head as the server sees it (with a small,
	     capped lag allowance)? And is there no wall between the head and the origin?
	  5. Jamming: roll the jam chance. A jammed gun does not fire until cleared.
	  6. Hit: the server raycasts itself (walls block bullets). Shotgun pellet spread is rolled here.
	  7. Damage: falloff by distance, headshot bonus, PvP rules -> Damage.apply.

	Ammo in the magazine is tracked HERE (a server table). Tool attributes are only a mirror for
	the HUD; changing them on a client changes nothing.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local Weapons = require(Shared.Config.Weapons)
local Items = require(Shared.Config.Items)
local Attachments = require(Shared.Config.Attachments)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)
local FlagLog = require(Server.Security.FlagLog)
local AmmoBank = require(Server.Inventory.AmmoBank)
local WeaponFactory = require(Server.Weapons.WeaponFactory)
local AttachmentVisuals = require(Server.Weapons.AttachmentVisuals)
local HitResolver = require(Server.Weapons.HitResolver)
local Damage = require(Server.Weapons.Damage)
local Projectiles = require(Server.Weapons.Projectiles)
local NoiseService = require(Server.Services.NoiseService)
local InventoryService = require(Server.Services.InventoryService)

local Check = Guard.Check
local AC = GameConfig.AntiCheat

type ToolState = {
	mag: number,
	jammed: boolean,
	busy: boolean, -- reloading or unjamming
	actionToken: number, -- bumps to cancel a pending reload/unjam
	magSize: number?, -- with an Extended Mag this is bigger than the gun's normal size
}

type PlayerState = {
	shotCredits: number,
	lastCreditTime: number,
}

local toolStates: { [Tool]: ToolState } = {}
local playerStates: { [Player]: PlayerState } = {}
local rng = Random.new()

local hitConfirm = Remotes.event("HitConfirm")
local weaponNotice = Remotes.event("WeaponNotice")
local shotFx = Remotes.unreliable("ShotFx")
local projectileFx = Remotes.unreliable("ProjectileFx")
local bloodFx = Remotes.unreliable("BloodFx")

local WeaponService = {}

---------------------------------------------------------------------------------------------------
-- helpers
---------------------------------------------------------------------------------------------------

local function setAction(tool: Tool, state: ToolState, action: string)
	state.busy = action ~= ""
	tool:SetAttribute("Action", action)
end

local function setMag(tool: Tool, state: ToolState, mag: number)
	state.mag = mag
	tool:SetAttribute("Mag", mag)
end

local function setJammed(tool: Tool, state: ToolState, jammed: boolean)
	state.jammed = jammed
	tool:SetAttribute("Jammed", jammed)
end

-- The gun the player is holding right now (must be a real server-created gun they own).
local function getEquipped(player: Player): (Tool?, Weapons.WeaponDef?, ToolState?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	local tool = character:FindFirstChildOfClass("Tool")
	local info = WeaponFactory.getInfo(tool)
	if not tool or not info or info.owner ~= player then
		return nil, nil, nil
	end
	return tool, Weapons.get(info.weaponId), toolStates[tool]
end

local function isAlive(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- How much "lag slack" this player gets, in seconds (capped so cheaters can't fake huge ping).
local function lagWindow(player: Player): number
	return math.min(player:GetNetworkPing() + 0.1, AC.MaxLagCompensation)
end

-- Token bucket: refills one credit per fire interval, holds a couple extra for jitter.
local function consumeShotCredit(player: Player, interval: number): boolean
	local state = playerStates[player]
	if not state then
		state = { shotCredits = 1 + AC.FireRateBurstAllowance, lastCreditTime = os.clock() }
		playerStates[player] = state
	end
	local now = os.clock()
	local maxCredits = 1 + AC.FireRateBurstAllowance
	state.shotCredits = math.min(maxCredits, state.shotCredits + (now - state.lastCreditTime) / interval)
	state.lastCreditTime = now
	if state.shotCredits >= 1 then
		state.shotCredits -= 1
		return true
	end
	return false
end

local function randomDirectionInCone(direction: Vector3, halfAngleDegrees: number): Vector3
	if halfAngleDegrees <= 0 then
		return direction
	end
	local angle = math.rad(halfAngleDegrees) * math.sqrt(rng:NextNumber())
	local spin = rng:NextNumber() * math.pi * 2
	local frame = CFrame.lookAt(Vector3.zero, direction)
	return (frame * CFrame.Angles(0, 0, spin) * CFrame.Angles(angle, 0, 0)).LookVector
end

local function sendToOthers(remote: UnreliableRemoteEvent, shooter: Player, ...)
	for _, other in Players:GetPlayers() do
		if other ~= shooter then
			remote:FireClient(other, ...)
		end
	end
end

---------------------------------------------------------------------------------------------------
-- firing
---------------------------------------------------------------------------------------------------

local function fireHitscan(
	player: Player,
	character: Model,
	def: Weapons.WeaponDef,
	origin: Vector3,
	direction: Vector3,
	claimedPart: BasePart?
)
	local params = HitResolver.newParams({ character })
	local window = lagWindow(player)

	local damageByHumanoid: { [Humanoid]: number } = {}
	local headshot = false
	local endPoints = {}
	local bodyHits = {}

	for _ = 1, def.pellets do
		local pelletDirection = randomDirectionInCone(direction, def.pelletSpread)
		local hit = HitResolver.hitscan(
			origin,
			pelletDirection,
			def.range,
			params,
			character,
			claimedPart,
			window,
			AC.ClaimedHitTolerance
		)
		table.insert(endPoints, hit.position)

		if hit.humanoid and hit.model and Damage.canDamage(player, hit.model) then
			local amount = Weapons.damageAtDistance(def, hit.distance)
			if hit.isHead then
				amount *= def.headshotMultiplier
				headshot = true
			end
			damageByHumanoid[hit.humanoid] = (damageByHumanoid[hit.humanoid] or 0) + amount
			table.insert(bodyHits, hit.position)
		end
	end

	local totalDealt, killedAny = 0, false
	for humanoid, amount in damageByHumanoid do
		local dealt, killed = Damage.apply(player, humanoid, amount, def.id, headshot)
		totalDealt += dealt
		killedAny = killedAny or killed
	end

	if totalDealt > 0 then
		hitConfirm:FireClient(player, math.floor(totalDealt + 0.5), headshot, killedAny)
	end
	sendToOthers(shotFx, player, player, def.id, origin, endPoints)
	if #bodyHits > 0 then
		bloodFx:FireAllClients(bodyHits)
	end
end

local function fireProjectile(
	player: Player,
	character: Model,
	def: Weapons.WeaponDef,
	origin: Vector3,
	direction: Vector3
)
	local projectile = def.projectile :: Weapons.ProjectileDef
	local velocity = direction * projectile.speed

	Projectiles.launch({
		origin = origin,
		velocity = velocity,
		gravity = projectile.gravity,
		maxLifetime = projectile.maxLifetime,
		maxDistance = def.range,
		params = HitResolver.newParams({ character }),
		onHit = function(result: RaycastResult)
			local part = result.Instance :: BasePart
			local model, humanoid = HitResolver.getCharacter(part)
			if not (model and humanoid) or not Damage.canDamage(player, model) then
				return
			end
			local isHead = HitResolver.isHead(part)
			local amount = def.damage * (if isHead then def.headshotMultiplier else 1)
			local dealt, killed = Damage.apply(player, humanoid, amount, def.id, isHead)
			if dealt > 0 then
				bloodFx:FireAllClients({ result.Position })
			end
			if dealt > 0 and Guard.isConnected(player) then
				hitConfirm:FireClient(player, math.floor(dealt + 0.5), isHead, killed)
			end
		end,
	})

	sendToOthers(projectileFx, player, player, def.id, origin, velocity)
end

local function onFire(player: Player, origin: Vector3, direction: Vector3, claimedPart: BasePart?)
	if not isAlive(player) then
		return
	end
	local tool, def, state = getEquipped(player)
	if not (tool and def and state) then
		return -- not holding a real gun (or a fake one only the cheater can see)
	end
	if state.busy or state.jammed or state.mag <= 0 then
		return -- normal when packets cross a reload; not suspicious
	end

	-- Shot origin must match the head the server sees (+ lag allowance for moving players).
	local character = player.Character :: Model
	local head = character:FindFirstChild("Head") :: BasePart?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (head and root) then
		return
	end
	local allowed = AC.MaxOriginOffset + root.AssemblyLinearVelocity.Magnitude * lagWindow(player)
	local offset = (origin - head.Position).Magnitude
	if offset > allowed then
		FlagLog.strike(
			player,
			"ShotOrigin",
			string.format("origin %.1f studs from head (allowed %.1f)", offset, allowed)
		)
		return
	end
	-- No shooting from inside / through a wall next to you.
	if offset > 0.05 then
		local blocked =
			workspace:Raycast(head.Position, origin - head.Position, HitResolver.newParams({ character }))
		if blocked then
			FlagLog.strike(player, "ShotThroughWall", "origin behind " .. blocked.Instance:GetFullName())
			return
		end
	end

	if not consumeShotCredit(player, 60 / def.fireRate) then
		FlagLog.strike(player, "FireRate", string.format("%s faster than %d rpm", def.id, def.fireRate))
		return
	end

	-- Jam check happens when the trigger is pulled.
	-- worse condition = more jams (Pristine x1, Worn x2, Damaged x4, Broken x10)
	local jamChance = def.jamChance * Items.jamMultiplier(tool:GetAttribute("Condition"))
	if jamChance > 0 and rng:NextNumber() < jamChance then
		setJammed(tool, state, true)
		weaponNotice:FireClient(player, "Jammed")
		return
	end

	setMag(tool, state, state.mag - 1)
	-- shooting ends your spawn protection
	local shooterHumanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if shooterHumanoid then
		shooterHumanoid:SetAttribute("ProtectedUntil", nil)
	end
	-- zombies hear it (a suppressor makes it much quieter)
	local muzzleId = tool:GetAttribute("Att_Muzzle")
	local muzzleDef = type(muzzleId) == "string" and Attachments.get(muzzleId)
	NoiseService.emit(
		origin,
		def.noiseRadius * (if muzzleDef and muzzleDef.noise then muzzleDef.noise else 1),
		"Gunshot"
	)

	if def.projectile then
		fireProjectile(player, character, def, origin, direction)
	else
		fireHitscan(player, character, def, origin, direction, claimedPart)
	end
end

---------------------------------------------------------------------------------------------------
-- reload / unjam
---------------------------------------------------------------------------------------------------

-- Runs `finish` after `duration` unless the gun was unequipped / another action replaced it.
local function startTimedAction(
	player: Player,
	tool: Tool,
	state: ToolState,
	action: string,
	duration: number,
	finish: () -> ()
)
	state.actionToken += 1
	local token = state.actionToken
	setAction(tool, state, action)

	task.delay(duration, function()
		if state.actionToken ~= token then
			return
		end
		setAction(tool, state, "")
		if tool.Parent ~= player.Character or not isAlive(player) then
			return
		end
		finish()
	end)
end

local function onAction(player: Player, action: string)
	if not isAlive(player) then
		return
	end
	local tool, def, state = getEquipped(player)
	if not (tool and def and state) or state.busy then
		return
	end

	if state.jammed or action == "Unjam" then
		if not state.jammed then
			return
		end
		startTimedAction(player, tool, state, "Unjamming", def.unjamTime, function()
			setJammed(tool, state, false)
			-- clearing a jam ejects the stuck round
			setMag(tool, state, math.max(0, state.mag - 1))
		end)
		return
	end

	-- Reload
	local magSize = state.magSize or def.magSize
	if state.mag >= magSize then
		return
	end
	if AmmoBank.get(player, def.ammoType) <= 0 then
		weaponNotice:FireClient(player, "NoAmmo")
		return
	end
	startTimedAction(player, tool, state, "Reloading", def.reloadTime, function()
		local taken = AmmoBank.take(player, def.ammoType, magSize - state.mag)
		setMag(tool, state, state.mag + taken)
	end)
end

---------------------------------------------------------------------------------------------------
-- public API
---------------------------------------------------------------------------------------------------

-- Builds the Tool for a weapon item (InventoryService puts it in the Backpack).
-- `mag` = rounds already loaded, `condition` = Pristine / Worn / Damaged / Broken (more jams).
function WeaponService.makeTool(
	player: Player,
	weaponId: string,
	mag: number?,
	condition: string?,
	attachments: { [string]: string }?,
	skin: string?
): Tool
	local def = Weapons.get(weaponId)
	assert(def, "Unknown weapon " .. weaponId)

	local tool = WeaponFactory.create(weaponId, player)
	local magSize = Attachments.magSize(def.magSize, attachments)
	local state: ToolState = { mag = 0, jammed = false, busy = false, actionToken = 0, magSize = magSize }
	toolStates[tool] = state
	tool:SetAttribute("MagSize", magSize)
	AttachmentVisuals.paint(tool, skin) -- paint first, so attachments keep their own colour
	AttachmentVisuals.apply(tool, attachments)
	setMag(tool, state, math.clamp(mag or magSize, 0, magSize))
	tool:SetAttribute("Condition", condition)

	-- Unequipping cancels a reload/unjam in progress.
	tool.AncestryChanged:Connect(function()
		if state.busy and tool.Parent ~= player.Character then
			state.actionToken += 1
			setAction(tool, state, "")
		end
	end)
	tool.Destroying:Connect(function()
		toolStates[tool] = nil
	end)
	return tool
end

-- Rounds currently in this gun's magazine (saved back into the item).
function WeaponService.getMag(tool: Tool): number?
	local state = toolStates[tool]
	return state and state.mag
end

function WeaponService.init()
	Guard.connect(Remotes.event("WeaponFire"), {
		name = "WeaponFire",
		rate = 20,
		burst = 25,
		args = { Check.vector3(), Check.unitVector(), Check.optional(Check.instanceOf("BasePart")) },
	}, onFire)

	Guard.connect(Remotes.event("WeaponAction"), {
		name = "WeaponAction",
		rate = 4,
		burst = 6,
		args = { Check.enum({ "Reload", "Unjam" }) },
	}, onAction)
end

function WeaponService.start()
	-- guns are inventory items: tell InventoryService how to turn one into a Tool and back
	InventoryService.registerToolKind("Weapon", {
		make = function(player, item)
			local def = Items.get(item.id)
			return if def and def.weaponId
				then WeaponService.makeTool(
					player,
					def.weaponId,
					item.mag,
					item.condition,
					item.attachments,
					item.skin
				)
				else nil
		end,
		save = function(tool, item)
			item.mag = WeaponService.getMag(tool) or item.mag
		end,
	})

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(HitResolver.prepareCharacter)
		if player.Character then
			HitResolver.prepareCharacter(player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		playerStates[player] = nil
	end)
end

return WeaponService
