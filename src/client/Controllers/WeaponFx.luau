--[[
	WeaponFx
	Purely cosmetic effects that only exist on this client: muzzle flash, tracers, bullet holes,
	dust, blood, and sounds. Nothing here affects damage; the server already decided that.

	Blood is only drawn where the SERVER reports a body hit (BloodFx), so a shot the server
	rejected never shows blood. Dust and holes on walls are drawn instantly from our own aim
	(they don't matter for gameplay, and waiting for the server would feel laggy).
]]

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Effects = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Effects)
local Settings = require(script.Parent.Parent.Settings)
local Viewmodel = require(script.Parent.Viewmodel)
local SoundLibrary = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Sound.SoundLibrary)

local WeaponFx = {}

local M = Enum.Material
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE_TEXTURE = "rbxasset://textures/particles/fire_main.dds"
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

local folder = Instance.new("Folder")
folder.Name = "ClientFx"
folder.Parent = Workspace

-- Invisible anchored part that holds attachments for effects placed in the world.
local anchor = Instance.new("Part")
anchor.Name = "FxAnchor"
anchor.Anchored = true
anchor.CanCollide = false
anchor.CanQuery = false
anchor.CanTouch = false
anchor.Transparency = 1
anchor.Size = Vector3.one
anchor.CFrame = CFrame.new()
anchor.Parent = folder

local bulletHoles: { BasePart } = {}

type SurfaceKind = "Soft" | "Snow" | "Hard" | "Metal" | "Wood" | "Water"

local SURFACES: { [Enum.Material]: SurfaceKind } = {
	[M.Grass] = "Soft",
	[M.LeafyGrass] = "Soft",
	[M.Ground] = "Soft",
	[M.Mud] = "Soft",
	[M.Sand] = "Soft",
	[M.Snow] = "Snow",
	[M.Glacier] = "Snow",
	[M.Fabric] = "Soft",
	[M.Metal] = "Metal",
	[M.CorrodedMetal] = "Metal",
	[M.DiamondPlate] = "Metal",
	[M.Foil] = "Metal",
	[M.Wood] = "Wood",
	[M.WoodPlanks] = "Wood",
	[M.Water] = "Water",
}

local DUST_COLORS: { [SurfaceKind]: Color3 } = {
	Soft = Color3.fromRGB(96, 84, 64),
	Snow = Color3.fromRGB(232, 235, 238),
	Hard = Color3.fromRGB(150, 146, 138),
	Metal = Color3.fromRGB(120, 120, 118),
	Wood = Color3.fromRGB(122, 96, 66),
	Water = Color3.fromRGB(200, 210, 215),
}

local IMPACT_SOUNDS: { [SurfaceKind]: string } = {
	Soft = Effects.Sounds.ImpactSoft,
	Snow = Effects.Sounds.ImpactSoft,
	Hard = Effects.Sounds.ImpactHard,
	Metal = Effects.Sounds.ImpactMetal,
	Wood = Effects.Sounds.ImpactWood,
	Water = Effects.Sounds.ImpactSoft,
}

---------------------------------------------------------------------------------------------------
-- helpers
---------------------------------------------------------------------------------------------------

-- Effects folder: exclude it from client raycasts so effects never block aim.
function WeaponFx.folder(): Folder
	return folder
end

function WeaponFx.muzzleOf(tool: Instance): Attachment?
	-- in first person the flash comes out of the gun you see (Viewmodel), not the hidden real one
	local viewMuzzle = Viewmodel.muzzleFor(tool)
	if viewMuzzle then
		return viewMuzzle
	end
	local muzzle = tool:FindFirstChild("Muzzle", true)
	if muzzle and muzzle:IsA("Attachment") then
		return muzzle
	end
	return nil
end

function WeaponFx.muzzlePosition(tool: Instance): Vector3?
	local muzzle = WeaponFx.muzzleOf(tool)
	if muzzle then
		return muzzle.WorldPosition
	end
	local handle = tool:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then
		return handle.Position
	end
	return nil
end

local function attachmentAt(position: Vector3, lifetime: number): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Parent = anchor
	attachment.WorldPosition = position
	Debris:AddItem(attachment, lifetime)
	return attachment
end

local function effectPart(size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Color = color
	part.Size = size
	part.CFrame = cframe
	part.Parent = folder
	return part
end

local function burst(parent: Attachment, props: { [string]: any }, count: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	for key, value in props do
		(emitter :: any)[key] = value
	end
	emitter.Parent = parent
	emitter:Emit(count)
end

-- Fades a part out over `duration` seconds, then destroys it.
local function fadeOut(part: BasePart, delay: number, duration: number)
	task.delay(delay, function()
		local start = os.clock()
		local from = part.Transparency
		while part.Parent and os.clock() - start < duration do
			part.Transparency = from + (1 - from) * ((os.clock() - start) / duration)
			RunService.Heartbeat:Wait()
		end
		part:Destroy()
	end)
end

---------------------------------------------------------------------------------------------------
-- sounds
---------------------------------------------------------------------------------------------------

-- Plays a sound inside an instance (follows it, e.g. a gun) or at a world position.
function WeaponFx.playSound(
	soundId: string,
	where: Instance | Vector3,
	volume: number?,
	pitchVariation: number?
)
	local slot = soundId
	soundId = SoundLibrary.id(soundId) -- slot names come from SoundService > HollowSounds
	if soundId == "" then
		return
	end
	local parent: Instance = if typeof(where) == "Vector3" then attachmentAt(where, 6) else where
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = (volume or 0.8) * SoundLibrary.volume(slot)
	sound.RollOffMinDistance = 8
	sound.RollOffMaxDistance = 700
	sound.PlaybackSpeed = 1 + (math.random() * 2 - 1) * (pitchVariation or 0.05)
	sound.Parent = parent
	sound:Play()
	Debris:AddItem(sound, 6)
end

-- the gunshot: quieter and lower with a suppressor on
function WeaponFx.fireSound(soundId: string, tool: Instance)
	local quiet = tool:GetAttribute("Att_Muzzle") == "Suppressor"
	local where = tool:FindFirstChild("Handle") or tool
	WeaponFx.playSound(soundId, where, if quiet then 0.3 else 1, 0.04)
end

---------------------------------------------------------------------------------------------------
-- muzzle flash + tracer
---------------------------------------------------------------------------------------------------

function WeaponFx.muzzleFlash(tool: Instance)
	local muzzle = WeaponFx.muzzleOf(tool)
	local handle = tool:FindFirstChild("Handle")
	local parent: Instance? = muzzle or handle
	if not parent then
		return
	end

	-- a big, bright white-yellow flash that lights up a dark room for a moment
	-- (with a suppressor: only a faint glow and no fireball)
	local quiet = tool:GetAttribute("Att_Muzzle") == "Suppressor"
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 226, 180)
	light.Range = if quiet then 6 else 22
	light.Brightness = if quiet then 2 else 9
	light.Shadows = true
	light.Parent = parent
	Debris:AddItem(light, 0.07)

	if muzzle and not quiet then
		-- soft glare around the muzzle (the "lens flare")
		burst(muzzle, {
			Texture = SMOKE_TEXTURE,
			LightEmission = 1,
			LightInfluence = 0,
			Color = ColorSequence.new(Color3.fromRGB(255, 240, 205)),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 2.6),
				NumberSequenceKeypoint.new(1, 3.4),
			}),
			Transparency = NumberSequence.new(0.35, 1),
			Lifetime = NumberRange.new(0.05, 0.06),
			Speed = NumberRange.new(0, 0),
			LockedToPart = true,
			ZOffset = 1,
		}, 1)
		burst(muzzle, {
			Texture = FIRE_TEXTURE,
			LightEmission = 1,
			Color = ColorSequence.new(Color3.fromRGB(255, 240, 200), Color3.fromRGB(255, 150, 60)),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.3),
				NumberSequenceKeypoint.new(1, 0.2),
			}),
			Transparency = NumberSequence.new(0.1, 1),
			Lifetime = NumberRange.new(0.04, 0.07),
			Speed = NumberRange.new(4, 8),
			SpreadAngle = Vector2.new(12, 12),
			EmissionDirection = Enum.NormalId.Front,
			LockedToPart = true,
			Rotation = NumberRange.new(0, 360),
		}, 4)
		burst(muzzle, {
			Texture = SMOKE_TEXTURE,
			Color = ColorSequence.new(Color3.fromRGB(150, 148, 142)),
			Size = NumberSequence.new(0.3, 1.4),
			Transparency = NumberSequence.new(0.6, 1),
			Lifetime = NumberRange.new(0.4, 0.8),
			Speed = NumberRange.new(1, 3),
			SpreadAngle = Vector2.new(25, 25),
			EmissionDirection = Enum.NormalId.Front,
			Drag = 4,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-40, 40),
		}, 2)
	end
end

-- A short glowing streak that flies from the gun to the hit point.
function WeaponFx.tracer(from: Vector3, to: Vector3)
	local distance = (to - from).Magnitude
	if distance < 1 then
		return
	end
	local direction = (to - from).Unit
	local length = math.min(6, distance)
	local streak =
		effectPart(Vector3.new(0.05, 0.05, length), CFrame.lookAt(from, to), Effects.TracerColor, M.Neon)
	streak.Transparency = 0.45 -- a faint streak, not a laser

	local travelled = 0
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		travelled += Effects.TracerSpeed * dt
		if travelled >= distance or not streak.Parent then
			connection:Disconnect()
			streak:Destroy()
			return
		end
		local head = from + direction * travelled
		local tailDistance = math.max(0, travelled - length)
		local tail = from + direction * tailDistance
		local currentLength = (head - tail).Magnitude
		streak.Size = Vector3.new(0.05, 0.05, math.max(currentLength, 0.1))
		streak.CFrame = CFrame.lookAt(tail, head) * CFrame.new(0, 0, -currentLength / 2)
	end)
end

---------------------------------------------------------------------------------------------------
-- impacts
---------------------------------------------------------------------------------------------------

local function surfaceOf(material: Enum.Material): SurfaceKind
	return SURFACES[material] or "Hard"
end

local function addBulletHole(position: Vector3, normal: Vector3, kind: SurfaceKind)
	local size = if kind == "Wood" then 0.22 else 0.18
	local hole = effectPart(
		Vector3.new(0.02, size, size),
		CFrame.lookAt(position + normal * 0.01, position + normal * 2) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(18, 16, 14),
		M.SmoothPlastic
	)
	hole.Shape = Enum.PartType.Cylinder
	hole.Transparency = 0.05
	-- a lighter ring of chipped material around the hole
	local chip = effectPart(
		Vector3.new(0.015, size * 2.2, size * 2.2),
		hole.CFrame * CFrame.new(-0.003, 0, 0),
		DUST_COLORS[kind]:Lerp(Color3.new(0, 0, 0), 0.25),
		M.SmoothPlastic
	)
	chip.Shape = Enum.PartType.Cylinder
	chip.Transparency = 0.5

	table.insert(bulletHoles, hole)
	table.insert(bulletHoles, chip)
	while #bulletHoles > Effects.MaxBulletHoles * 2 do
		local oldest = table.remove(bulletHoles, 1)
		if oldest then
			oldest:Destroy()
		end
	end
	fadeOut(hole, Effects.BulletHoleLifetime, 2)
	fadeOut(chip, Effects.BulletHoleLifetime, 2)
end

-- Something non-living was hit: dust (+ sparks on metal) and a bullet hole on hard surfaces.
function WeaponFx.impact(result: RaycastResult)
	local kind = surfaceOf(result.Material)
	local position, normal = result.Position, result.Normal
	local attachment = attachmentAt(position + normal * 0.05, 3)
	-- turn the attachment so its X axis (EmissionDirection Right) points out of the surface
	attachment.CFrame = CFrame.lookAt(attachment.Position, attachment.Position + normal)
		* CFrame.Angles(0, math.rad(90), 0)

	local dustColor = DUST_COLORS[kind]
	burst(attachment, {
		Texture = SMOKE_TEXTURE,
		Color = ColorSequence.new(dustColor),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.3),
			NumberSequenceKeypoint.new(1, if kind == "Soft" or kind == "Snow" then 2.2 else 1.5),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.5, 1.1),
		Speed = NumberRange.new(3, 8),
		SpreadAngle = Vector2.new(35, 35),
		EmissionDirection = Enum.NormalId.Right, -- along attachment.Axis = surface normal
		Acceleration = Vector3.new(0, -6, 0),
		Drag = 5,
		Rotation = NumberRange.new(0, 360),
	}, if kind == "Soft" or kind == "Snow" then 8 else 5)

	-- small chunks of debris
	burst(attachment, {
		Texture = SPARK_TEXTURE,
		Color = ColorSequence.new(dustColor:Lerp(Color3.new(0, 0, 0), 0.3)),
		Size = NumberSequence.new(0.08),
		Lifetime = NumberRange.new(0.3, 0.6),
		Speed = NumberRange.new(10, 18),
		SpreadAngle = Vector2.new(40, 40),
		EmissionDirection = Enum.NormalId.Right,
		Acceleration = Vector3.new(0, -60, 0),
	}, 6)

	if kind == "Metal" then
		burst(attachment, {
			Texture = SPARK_TEXTURE,
			LightEmission = 1,
			Color = ColorSequence.new(Color3.fromRGB(255, 200, 120)),
			Size = NumberSequence.new(0.12, 0),
			Lifetime = NumberRange.new(0.15, 0.35),
			Speed = NumberRange.new(18, 30),
			SpreadAngle = Vector2.new(50, 50),
			EmissionDirection = Enum.NormalId.Right,
			Acceleration = Vector3.new(0, -50, 0),
		}, 8)
	end

	-- Holes only on solid things that won't move away (not on grass/dirt, not on loose parts)
	local hitPart = result.Instance
	local isStatic = hitPart:IsA("Terrain") or (hitPart:IsA("BasePart") and hitPart.Anchored)
	if kind ~= "Soft" and kind ~= "Snow" and kind ~= "Water" and isStatic then
		addBulletHole(position, normal, kind)
	end

	WeaponFx.playSound(IMPACT_SOUNDS[kind], position, 0.6, 0.12)
end

-- Blood: called only for positions the server confirmed as body hits.
function WeaponFx.blood(position: Vector3)
	WeaponFx.playSound(Effects.Sounds.ImpactFlesh, position, 0.7, 0.1)
	if not Effects.Blood or not Settings.get("Blood") then
		return
	end

	local attachment = attachmentAt(position, 2)
	burst(attachment, {
		Texture = SMOKE_TEXTURE,
		Color = ColorSequence.new(Color3.fromRGB(110, 8, 8), Color3.fromRGB(70, 4, 4)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.9) }),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.25, 0.45),
		Speed = NumberRange.new(3, 7),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -30, 0),
		Drag = 3,
		Rotation = NumberRange.new(0, 360),
	}, 6)

	-- a wound mark stuck to the body part that was hit (local only, disappears after a while)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	local closest: BasePart? = nil
	local closestDistance = math.huge
	for _, part in Workspace:GetPartBoundsInRadius(position, 1.2, params) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and model:FindFirstChildOfClass("Humanoid") then
			local distance = (part.Position - position).Magnitude
			if distance < closestDistance then
				closest, closestDistance = part, distance
			end
		end
	end
	if closest then
		local outward = (position - closest.Position)
		outward = if outward.Magnitude > 0.01 then outward.Unit else Vector3.yAxis
		local wound = Instance.new("Part")
		wound.Name = "Wound"
		wound.Shape = Enum.PartType.Cylinder
		wound.Size = Vector3.new(0.03, 0.35 + math.random() * 0.25, 0.35 + math.random() * 0.25)
		wound.CFrame = CFrame.lookAt(position, position + outward) * CFrame.Angles(0, math.rad(90), 0)
		wound.Color = Color3.fromRGB(80, 6, 6)
		wound.Material = M.SmoothPlastic
		wound.CanCollide = false
		wound.CanQuery = false
		wound.CanTouch = false
		wound.Massless = true
		wound.CastShadow = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = closest
		weld.Part1 = wound
		weld.Parent = wound
		wound.Parent = folder
		fadeOut(wound, 12, 3)
	end

	-- a splat on the ground below
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { folder }
	if closest then
		local model = closest:FindFirstAncestorOfClass("Model")
		if model then
			table.insert(ignore, model)
		end
	end
	rayParams.FilterDescendantsInstances = ignore
	local ground = Workspace:Raycast(position, Vector3.new(0, -8, 0), rayParams)
	if ground then
		local size = 0.8 + math.random() * 0.9
		local splat = effectPart(
			Vector3.new(0.02, size, size * (0.7 + math.random() * 0.5)),
			CFrame.lookAt(ground.Position + ground.Normal * 0.02, ground.Position + ground.Normal * 2)
				* CFrame.Angles(0, math.rad(90), 0)
				* CFrame.Angles(math.rad(math.random(0, 360)), 0, 0), -- spin around its own axis
			Color3.fromRGB(62, 4, 4),
			M.SmoothPlastic
		)
		splat.Shape = Enum.PartType.Cylinder
		splat.Transparency = 0.15
		fadeOut(splat, 20, 4)
	end
end

---------------------------------------------------------------------------------------------------
-- crossbow bolt
---------------------------------------------------------------------------------------------------

-- A visible bolt that follows the same physics as the server's bolt.
function WeaponFx.projectile(
	origin: Vector3,
	velocity: Vector3,
	gravity: number,
	lifetime: number,
	ignore: { Instance }
)
	local bolt = effectPart(
		Vector3.new(0.08, 0.08, 1.3),
		CFrame.lookAt(origin, origin + velocity),
		Color3.fromRGB(60, 58, 54),
		M.Metal
	)
	local fletching = effectPart(
		Vector3.new(0.22, 0.22, 0.25),
		bolt.CFrame * CFrame.new(0, 0, 0.55),
		Color3.fromRGB(150, 30, 26),
		M.SmoothPlastic
	)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = bolt
	weld.Part1 = fletching
	weld.Parent = bolt
	fletching.Anchored = false

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local filter = table.clone(ignore)
	table.insert(filter, folder)
	params.FilterDescendantsInstances = filter

	local position, currentVelocity, age = origin, velocity, 0
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		local step = currentVelocity * dt
		local result = Workspace:Raycast(position, step, params)
		if result then
			connection:Disconnect()
			bolt.CFrame = CFrame.lookAt(result.Position - step.Unit * 0.5, result.Position)
			local model = result.Instance:FindFirstAncestorOfClass("Model")
			if not (model and model:FindFirstChildOfClass("Humanoid")) then
				WeaponFx.impact(result) -- body hits get blood from the server instead
			end
			fadeOut(bolt, 8, 1)
			fadeOut(fletching, 8, 1)
			return
		end
		position += step
		currentVelocity += Vector3.new(0, -gravity * dt, 0)
		age += dt
		if step.Magnitude > 0 then
			bolt.CFrame = CFrame.lookAt(position, position + step)
		end
		if age > lifetime then
			connection:Disconnect()
			bolt:Destroy()
			fletching:Destroy()
		end
	end)
end

return WeaponFx
