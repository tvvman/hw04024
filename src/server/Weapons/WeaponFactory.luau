--[[
	WeaponFactory
	Creates gun Tools on the SERVER and remembers which player each one belongs to.
	A Tool a cheater creates on their own client never exists on the server, so the
	server will simply ignore it.

	Custom models: put a Tool named exactly like the weapon id (e.g. "Rifle") inside
	ServerStorage > WeaponModels. It must contain a part named "Handle". Optionally add an
	Attachment named "Muzzle" at the end of the barrel (used for tracers and muzzle flash).
	If no model exists, a part-built placeholder from PlaceholderModels is used.

	Safety: every model is cleaned before use. All scripts inside are deleted, all parts are
	unanchored, non-colliding, massless and welded to the Handle. So a Creator Store model can't
	run hidden code and doesn't need its own weld script.
]]

local ServerStorage = game:GetService("ServerStorage")

local Weapons = require(game:GetService("ReplicatedStorage").Shared.Config.Weapons)
local PlaceholderModels = require(script.Parent.PlaceholderModels)

export type WeaponInfo = {
	owner: Player,
	weaponId: string,
}

local registry: { [Tool]: WeaponInfo } = {}
local warnedAbout: { [string]: boolean } = {}

local WeaponFactory = {}

local function prepareCustomModel(tool: Tool, weaponId: string): boolean
	local handle = tool:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		if not warnedAbout[weaponId] then
			warnedAbout[weaponId] = true
			warn(`[WeaponFactory] WeaponModels.{weaponId} has no part named "Handle"; using the placeholder`)
		end
		return false
	end

	for _, descendant in tool:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			-- Never run code that came with a model.
			if not warnedAbout[weaponId .. "script"] then
				warnedAbout[weaponId .. "script"] = true
				warn(`[WeaponFactory] removed script {descendant:GetFullName()} from model {weaponId}`)
			end
			descendant:Destroy()
		end
	end

	-- no "Muzzle" attachment: put one at the front tip of the model (flashes + tracers start there)
	local muzzle = handle:FindFirstChild("Muzzle")
	if not (muzzle and muzzle:IsA("Attachment")) then
		local front = 0
		for _, part in tool:GetDescendants() do
			if part:IsA("BasePart") then
				local p = handle.CFrame:PointToObjectSpace(part.Position)
				front = math.min(front, p.Z - part.Size.Z / 2)
			end
		end
		local attachment = Instance.new("Attachment")
		attachment.Name = "Muzzle"
		attachment.Position = Vector3.new(0, 0, front)
		attachment.Parent = handle
	end

	-- Throw away the model's own joints and weld every part straight to the Handle, keeping
	-- each part exactly where it is. Works no matter how (or whether) the model was welded.
	for _, descendant in tool:GetDescendants() do
		if descendant:IsA("JointInstance") or descendant:IsA("WeldConstraint") then
			descendant:Destroy()
		end
	end
	for _, descendant in tool:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = false
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.Massless = true
			if descendant ~= handle then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = handle
				weld.Part1 = descendant
				weld.Parent = descendant
			end
		end
	end
	return true
end

function WeaponFactory.create(weaponId: string, owner: Player): Tool
	local def = Weapons.get(weaponId)
	assert(def, "Unknown weapon id: " .. tostring(weaponId))

	local tool: Tool? = nil
	-- realistic models: ReplicatedStorage > WeaponModels (also used for icons), or the old ServerStorage spot
	local shared = game:GetService("ReplicatedStorage"):FindFirstChild("WeaponModels")
	local models = ServerStorage:FindFirstChild("WeaponModels")
	local template = (shared and shared:FindFirstChild(weaponId))
		or (models and models:FindFirstChild(weaponId))
	if template and template:IsA("Tool") then
		local clone = template:Clone()
		if prepareCustomModel(clone, weaponId) then
			tool = clone
		else
			clone:Destroy()
		end
	end
	if not tool then
		tool = PlaceholderModels.build(weaponId)
	end
	assert(tool, "failed to build weapon " .. weaponId)

	tool.Name = def.displayName
	tool.ToolTip = def.displayName
	tool.CanBeDropped = false
	tool.RequiresHandle = true

	-- Attributes are written by the server only; clients read them to draw the HUD.
	tool:SetAttribute("WeaponId", weaponId)
	if def.scopeFov then
		tool:SetAttribute("AimFov", def.scopeFov) -- built-in scope (ScopeOverlay)
	end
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
