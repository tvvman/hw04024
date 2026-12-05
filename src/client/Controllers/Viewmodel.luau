--[[
	Viewmodel  (first person gun view)
	In first person Roblox hides your body, so the gun in your hand ends up off screen. While you hold
	a gun in first person this shows a local copy of it (+ your hands and sleeves) in front of the
	camera: low on the right at the hip, centred along the sights when you aim (right mouse / L2).
	It sways when you turn, bobs when you walk and kicks back on every shot (Viewmodel.kick).
	Visual only: the real gun (used by the server for hits) stays in your hand, hidden on your screen.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraController = require(script.Parent.CameraController)

local player = Players.LocalPlayer

local HIP = CFrame.new(0.9, -0.9, -2.1)

local Viewmodel = {}

type Built = {
	tool: Tool,
	model: Model,
	parts: { { part: BasePart, offset: CFrame } },
	real: { BasePart },
	aim: CFrame,
	muzzle: Attachment?,
}

local current: Built? = nil
local kickBack = 0
local aimBlend = 0
local swayX, swayY = 0, 0
local bobTime = 0
local lastLook: Vector3? = nil

-- The muzzle of the gun you see in first person (nil when not in first person with this tool).
function Viewmodel.muzzleFor(tool: Instance): Attachment?
	local built = current
	return if built and built.tool == tool then built.muzzle else nil
end

-- Called for every shot (amount = the gun's recoil kick).
function Viewmodel.kick(amount: number)
	kickBack = math.min(kickBack + amount * 0.09, 0.7)
end

local function noPhysics(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

local function destroy()
	local built = current
	if not built then
		return
	end
	current = nil
	built.model:Destroy()
	for _, part in built.real do
		part.LocalTransparencyModifier = 0
	end
end

local function build(tool: Tool, handle: BasePart, character: Model): Built
	local model = Instance.new("Model")
	model.Name = "Viewmodel"
	local parts = {}
	local real = {}
	local viewMuzzle: Attachment? = nil
	for _, item in tool:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(real, item)
			local copy = item:Clone()
			for _, child in copy:GetChildren() do
				if
					not (
						child:IsA("SpecialMesh")
						or child:IsA("SurfaceAppearance")
						or child:IsA("Decal")
						or child:IsA("Texture")
					)
				then
					child:Destroy()
				end
			end
			noPhysics(copy)
			if item == handle then
				local original = handle:FindFirstChild("Muzzle")
				if original and original:IsA("Attachment") then
					local attachment = Instance.new("Attachment")
					attachment.Name = "Muzzle"
					attachment.CFrame = original.CFrame
					attachment.Parent = copy
					viewMuzzle = attachment
				end
			end
			copy.Parent = model
			table.insert(parts, { part = copy, offset = handle.CFrame:ToObjectSpace(item.CFrame) })
		end
	end

	-- hands and sleeves (in your outfit's colours)
	local function colorOf(name: string, fallback: Color3): Color3
		local p = character:FindFirstChild(name)
		return if p and p:IsA("BasePart") then p.Color else fallback
	end
	local sleeve = colorOf("RightLowerArm", Color3.fromRGB(80, 80, 80))
	local skin = colorOf("RightHand", Color3.fromRGB(200, 160, 130))
	local grip = tool.Grip.Position
	local muzzleAttachment = handle:FindFirstChild("Muzzle")
	local muzzle = if muzzleAttachment and muzzleAttachment:IsA("Attachment")
		then muzzleAttachment.Position
		else Vector3.new(0, 0, -2)
	local function limb(size: Vector3, offset: CFrame, color: Color3)
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.Fabric
		noPhysics(p)
		p.Parent = model
		table.insert(parts, { part = p, offset = offset })
	end
	limb(Vector3.new(0.34, 0.34, 0.34), CFrame.new(grip), skin) -- right hand
	limb(
		Vector3.new(0.32, 0.32, 1.8),
		CFrame.new(grip + Vector3.new(0.25, -0.35, 0.95)) * CFrame.Angles(math.rad(18), math.rad(10), 0),
		sleeve
	)
	local long = math.abs(muzzle.Z) > 1.5
	local leftHand = if long
		then Vector3.new(0, -0.2, muzzle.Z * 0.55)
		else grip + Vector3.new(-0.18, -0.05, 0.05)
	limb(Vector3.new(0.32, 0.32, 0.32), CFrame.new(leftHand), skin) -- left hand
	limb(
		Vector3.new(0.32, 0.32, 1.8),
		CFrame.new(leftHand + Vector3.new(-0.45, -0.4, 0.8)) * CFrame.Angles(math.rad(18), math.rad(-25), 0),
		sleeve
	)

	model.Parent = Workspace.CurrentCamera
	-- aiming: the barrel line goes through the middle of the screen
	local aim = CFrame.new(0, -muzzle.Y - 0.18, -1.45 + muzzle.Z * 0.15)
	return { tool = tool, model = model, parts = parts, real = real, aim = aim, muzzle = viewMuzzle }
end

local function update(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = character and character:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local active = CameraController.isFirstPerson()
		and humanoid ~= nil
		and humanoid.Health > 0
		and tool ~= nil
		and handle ~= nil
		and handle:IsA("BasePart")
		and tool:GetAttribute("WeaponId") ~= nil
	if not active then
		destroy()
		lastLook = nil
		return
	end
	local built = current
	if not built or built.tool ~= tool then
		destroy()
		built = build(tool :: Tool, handle :: BasePart, character :: Model)
		current = built
	end
	assert(built, "viewmodel not built")
	for _, part in built.real do
		part.LocalTransparencyModifier = 1
	end

	local camera = Workspace.CurrentCamera
	local look = camera.CFrame.LookVector
	if lastLook then
		local turn = camera.CFrame:VectorToObjectSpace(lastLook)
		swayX += (math.clamp(turn.X * 6, -0.25, 0.25) - swayX) * math.min(1, dt * 10)
		swayY += (math.clamp(turn.Y * 6, -0.2, 0.2) - swayY) * math.min(1, dt * 10)
	end
	lastLook = look
	aimBlend += ((if CameraController.isAiming() then 1 else 0) - aimBlend) * math.min(1, dt * 14)
	kickBack -= kickBack * math.min(1, dt * 11)

	local bob = CFrame.identity
	if (humanoid :: Humanoid).MoveDirection.Magnitude > 0.1 then
		bobTime += dt * 9
		local strength = 1 - aimBlend * 0.8
		bob = CFrame.new(
			math.cos(bobTime / 2) * 0.04 * strength,
			math.abs(math.sin(bobTime)) * 0.05 * strength,
			0
		)
	end

	local base = camera.CFrame
		* HIP:Lerp(built.aim, aimBlend)
		* bob
		* CFrame.new(swayX * (1 - aimBlend * 0.7), swayY * (1 - aimBlend * 0.7), kickBack)
		* CFrame.Angles(kickBack * 0.35, 0, 0)
	-- looking through a scope (ScopeOverlay): the gun is hidden behind the black ring
	local scoped = Workspace.CurrentCamera:GetAttribute("Scoped") == true
	for _, entry in built.parts do
		entry.part.CFrame = base * entry.offset
		entry.part.LocalTransparencyModifier = if scoped then 1 else 0
	end
end

function Viewmodel.init()
	RunService:BindToRenderStep("HC_Viewmodel", Enum.RenderPriority.Camera.Value + 5, update)
end

return Viewmodel
