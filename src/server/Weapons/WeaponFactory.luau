--[[
	WeaponFactory
	Creates gun Tools on the SERVER and remembers which player each one belongs to.
	A Tool a cheater creates on their own client never exists on the server, so the
	server will simply ignore it.

	Custom models: put a Tool named exactly like the weapon id (e.g. "Rifle") inside
	ServerStorage > WeaponModels. It must contain a part named "Handle". Optionally add an
	Attachment named "Muzzle" inside the Handle at the end of the barrel (used for tracers).
	If no model exists, a simple placeholder block is generated.
]]

local ServerStorage = game:GetService("ServerStorage")

local Weapons = require(game:GetService("ReplicatedStorage").Shared.Config.Weapons)

export type WeaponInfo = {
	owner: Player,
	weaponId: string,
}

local registry: { [Tool]: WeaponInfo } = {}

local WeaponFactory = {}

local function buildPlaceholder(def: Weapons.WeaponDef): Tool
	local tool = Instance.new("Tool")

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = def.handleSize
	handle.Color = def.handleColor
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.CanQuery = false -- bullets pass through held guns
	handle.Massless = true
	handle.Parent = tool

	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = Vector3.new(0, 0, -def.handleSize.Z / 2)
	muzzle.Parent = handle

	-- The hand holds the back part of the gun; the barrel (-Z) points forward.
	tool.Grip = CFrame.new(0, 0, def.handleSize.Z * 0.3)
	return tool
end

function WeaponFactory.create(weaponId: string, owner: Player): Tool
	local def = Weapons.get(weaponId)
	assert(def, "Unknown weapon id: " .. tostring(weaponId))

	local tool: Tool
	local models = ServerStorage:FindFirstChild("WeaponModels")
	local template = models and models:FindFirstChild(weaponId)
	if template and template:IsA("Tool") then
		tool = template:Clone()
	else
		tool = buildPlaceholder(def)
	end

	tool.Name = def.displayName
	tool.ToolTip = def.displayName
	tool.CanBeDropped = false
	tool.RequiresHandle = true

	-- Attributes are written by the server only; clients read them to draw the HUD.
	tool:SetAttribute("WeaponId", weaponId)
	tool:SetAttribute("Mag", def.magSize)
	tool:SetAttribute("Jammed", false)
	tool:SetAttribute("Action", "") -- "", "Reloading" or "Unjamming"

	registry[tool] = { owner = owner, weaponId = weaponId }
	tool.Destroying:Connect(function()
		registry[tool] = nil
	end)

	return tool
end

-- Returns info only for genuine server-created weapons.
function WeaponFactory.getInfo(tool: Instance?): WeaponInfo?
	if tool and tool:IsA("Tool") then
		return registry[tool]
	end
	return nil
end

return WeaponFactory
