--[[
	PlaceholderModels
	Simple "low-poly" guns built from parts, used until you add real models in
	ServerStorage > WeaponModels (see docs/04-CREATOR-STORE-MODELS.md).

	Coordinates are in the Handle's space:  -Z = barrel direction,  +Y = up.
	`grip` is the spot (in Handle space) where the right hand holds the gun.
	`muzzle` is the barrel tip (tracers and muzzle flash start there).
]]

type PartSpec = {
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	cylinder: boolean?, -- a round barrel (cylinder along the gun's length)
}

type ModelSpec = {
	handle: { size: Vector3, color: Color3, material: Enum.Material },
	grip: Vector3,
	muzzle: Vector3,
	parts: { PartSpec },
}

local STEEL = Color3.fromRGB(36, 37, 40)
local POLYMER = Color3.fromRGB(26, 26, 28)
local OLIVE = Color3.fromRGB(64, 68, 52)
local WOOD = Color3.fromRGB(88, 58, 36)
local DARK_WOOD = Color3.fromRGB(62, 42, 28)

local METAL = Enum.Material.Metal
local PLASTIC = Enum.Material.Plastic
local WOODMAT = Enum.Material.Wood

-- position + tilt. pitch > 0 lifts the front (-Z) end and swings the bottom forward;
-- yaw > 0 swings the left (-X) end backward.
local function at(x: number, y: number, z: number, pitchDegrees: number?, yawDegrees: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(pitchDegrees or 0), math.rad(yawDegrees or 0), 0)
end

local SPECS: { [string]: ModelSpec } = {
	Pistol = {
		handle = { size = Vector3.new(0.26, 0.3, 1.2), color = STEEL, material = METAL }, -- slide
		grip = Vector3.new(0, -0.42, 0.32),
		muzzle = Vector3.new(0, 0.02, -0.62),
		parts = {
			{
				name = "Frame",
				size = Vector3.new(0.24, 0.16, 1.05),
				offset = at(0, -0.2, 0.05),
				color = POLYMER,
				material = PLASTIC,
			},
			{
				name = "Grip",
				size = Vector3.new(0.24, 0.62, 0.34),
				offset = at(0, -0.5, 0.36, -12),
				color = POLYMER,
				material = PLASTIC,
			},
			{
				name = "TriggerGuard",
				size = Vector3.new(0.06, 0.14, 0.32),
				offset = at(0, -0.34, 0.02),
				color = POLYMER,
				material = PLASTIC,
			},
			{
				name = "Sight",
				size = Vector3.new(0.08, 0.06, 0.08),
				offset = at(0, 0.18, -0.5),
				color = STEEL,
				material = METAL,
			},
		},
	},

	Rifle = {
		handle = { size = Vector3.new(0.28, 0.42, 1.3), color = OLIVE, material = PLASTIC }, -- receiver
		grip = Vector3.new(0, -0.42, 0.42),
		muzzle = Vector3.new(0, 0.04, -2.35),
		parts = {
			{
				name = "Handguard",
				size = Vector3.new(0.3, 0.34, 0.95),
				offset = at(0, 0.02, -1.1),
				color = POLYMER,
				material = PLASTIC,
			},
			{
				name = "Barrel",
				size = Vector3.new(0.12, 0.12, 0.7),
				offset = at(0, 0.04, -1.95),
				color = STEEL,
				material = METAL,
				cylinder = true,
			},
			{
				name = "Magazine",
				size = Vector3.new(0.2, 0.7, 0.34),
				offset = at(0, -0.52, -0.25, 12),
				color = POLYMER,
				material = PLASTIC,
			},
			{
				name = "PistolGrip",
				size = Vector3.new(0.22, 0.5, 0.26),
				offset = at(0, -0.42, 0.45, -18),
				color = POLYMER,
				material = PLASTIC,
			},
			{
				name = "Stock",
				size = Vector3.new(0.24, 0.44, 0.95),
				offset = at(0, -0.1, 1.12),
				color = POLYMER,
				material = PLASTIC,
			},
			{
				name = "Optic",
				size = Vector3.new(0.16, 0.18, 0.42),
				offset = at(0, 0.32, -0.1),
				color = STEEL,
				material = METAL,
			},
			{
				name = "CarryRail",
				size = Vector3.new(0.12, 0.06, 1.1),
				offset = at(0, 0.23, -0.35),
				color = STEEL,
				material = METAL,
			},
		},
	},

	Shotgun = {
		handle = { size = Vector3.new(0.28, 0.38, 1.0), color = STEEL, material = METAL }, -- receiver
		grip = Vector3.new(0, -0.32, 0.62),
		muzzle = Vector3.new(0, 0.08, -2.45),
		parts = {
			{
				name = "Barrel",
				size = Vector3.new(0.15, 0.15, 1.95),
				offset = at(0, 0.08, -1.47),
				color = STEEL,
				material = METAL,
				cylinder = true,
			},
			{
				name = "TubeMag",
				size = Vector3.new(0.13, 0.13, 1.5),
				offset = at(0, -0.1, -1.25),
				color = STEEL,
				material = METAL,
				cylinder = true,
			},
			{
				name = "Pump",
				size = Vector3.new(0.26, 0.24, 0.72),
				offset = at(0, -0.1, -1.12),
				color = WOOD,
				material = WOODMAT,
			},
			{
				name = "Stock",
				size = Vector3.new(0.26, 0.46, 1.35),
				offset = at(0, -0.2, 1.1, 8),
				color = WOOD,
				material = WOODMAT,
			},
			{
				name = "TriggerGuard",
				size = Vector3.new(0.06, 0.14, 0.3),
				offset = at(0, -0.26, 0.2),
				color = STEEL,
				material = METAL,
			},
		},
	},

	Crossbow = {
		handle = { size = Vector3.new(0.2, 0.26, 2.0), color = DARK_WOOD, material = WOODMAT }, -- stock / rail
		grip = Vector3.new(0, -0.36, 0.45),
		muzzle = Vector3.new(0, 0.18, -1.0),
		parts = {
			{
				name = "LimbLeft",
				size = Vector3.new(0.85, 0.08, 0.14),
				offset = at(-0.42, 0.04, -0.85, 0, 18),
				color = POLYMER,
				material = PLASTIC,
			},
			{
				name = "LimbRight",
				size = Vector3.new(0.85, 0.08, 0.14),
				offset = at(0.42, 0.04, -0.85, 0, -18),
				color = POLYMER,
				material = PLASTIC,
			},
			{
				name = "String",
				size = Vector3.new(1.62, 0.025, 0.025),
				offset = at(0, 0.06, -0.71),
				color = Color3.fromRGB(200, 196, 180),
				material = PLASTIC,
			},
			{
				name = "Bolt",
				size = Vector3.new(0.04, 0.04, 1.1),
				offset = at(0, 0.17, -0.45),
				color = Color3.fromRGB(70, 70, 72),
				material = METAL,
			},
			{
				name = "Grip",
				size = Vector3.new(0.2, 0.46, 0.26),
				offset = at(0, -0.32, 0.45, -15),
				color = POLYMER,
				material = PLASTIC,
			},
			{
				name = "Scope",
				size = Vector3.new(0.13, 0.13, 0.62),
				offset = at(0, 0.3, 0.05),
				color = STEEL,
				material = METAL,
				cylinder = true,
			},
		},
	},
}

local function noPhysics(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false -- bullets pass through held guns
	part.CanTouch = false
	part.Massless = true
	part.Anchored = false
	part.CastShadow = true
end

local ItemModelBuilder = require(game:GetService("ReplicatedStorage").Shared.World.ItemModelBuilder)

local PlaceholderModels = {}

-- new guns borrow the closest stand-in until their Forma model is imported
local LOOKALIKE = {
	M1911 = "Pistol",
	HandCannon = "Pistol",
	Revolver = "Pistol",
	SMG = "Rifle",
	AssaultRifle = "Rifle",
	BattleRifle = "Rifle",
	HuntingRifle = "Rifle",
	AntiMateriel = "Rifle",
	CombatShotgun = "Shotgun",
	DoubleBarrel = "Shotgun",
	BullpupRifle = "Rifle",
	BullpupCarbine = "Rifle",
	Rifle20mm = "Rifle",
}

-- The detailed part-built model from Config/ItemModels (every gun has one), as a Tool.
local function fromItemModel(weaponId: string): Tool?
	local data = ItemModelBuilder.data(weaponId)
	local model = ItemModelBuilder.build(weaponId)
	if not (data and model) then
		return nil
	end
	local tool = Instance.new("Tool")
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			noPhysics(part)
			part.Parent = tool
		end
	end
	model:Destroy()
	local handle = tool:FindFirstChild("Handle") :: BasePart
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = Vector3.new(data.muzzle[1], data.muzzle[2], data.muzzle[3])
	muzzle.Parent = handle
	tool.Grip = CFrame.new(data.grip[1], data.grip[2], data.grip[3])
	return tool
end

function PlaceholderModels.build(weaponId: string): Tool
	local detailed = fromItemModel(weaponId)
	if detailed then
		return detailed
	end
	local spec = SPECS[weaponId] or SPECS[LOOKALIKE[weaponId] or ""]
	assert(spec, "No placeholder model for " .. weaponId)

	local tool = Instance.new("Tool")

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = spec.handle.size
	handle.Color = spec.handle.color
	handle.Material = spec.handle.material
	noPhysics(handle)
	handle.Parent = tool

	for _, partSpec in spec.parts do
		local part = Instance.new("Part")
		part.Name = partSpec.name
		part.Color = partSpec.color
		part.Material = partSpec.material
		if partSpec.cylinder then
			-- Roblox cylinders are round around their X axis; turn it so it runs along the barrel (Z)
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(partSpec.size.Z, partSpec.size.Y, partSpec.size.X)
			part.CFrame = handle.CFrame * partSpec.offset * CFrame.Angles(0, math.rad(90), 0)
		else
			part.Size = partSpec.size
			part.CFrame = handle.CFrame * partSpec.offset
		end
		noPhysics(part)

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = part
		part.Parent = tool
	end

	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = spec.muzzle
	muzzle.Parent = handle

	-- The hand holds the grip; the barrel (-Z) points forward.
	tool.Grip = CFrame.new(spec.grip)
	return tool
end

return PlaceholderModels
