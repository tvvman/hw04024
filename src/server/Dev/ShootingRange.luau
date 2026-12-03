--[[
	ShootingRange  (Studio playtests only)
	Builds a small test area in front of the spawn so you can try every gun right away:

	  - dummies at 25, 60, 120 and 250 studs (damage falloff, range limit)
	  - a concrete wall with a dummy hidden behind it (bullets must NOT go through)
	  - a dummy that walks back and forth (tests lag compensation on moving targets)

	Dummies respawn 3 seconds after dying. Delete or disable this once you build the real map.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local HitResolver = require(script.Parent.Parent.Weapons.HitResolver)

local ShootingRange = {}

local folder: Folder

local function makePart(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = folder
	return part
end

local function spawnDummy(label: string, position: Vector3, patrolTo: Vector3?)
	local ok, dummy = pcall(function()
		return Players:CreateHumanoidModelFromDescription(
			Instance.new("HumanoidDescription"),
			Enum.HumanoidRigType.R15
		)
	end)
	if not ok or not dummy then
		warn("[ShootingRange] could not create dummy:", dummy)
		return
	end

	dummy.Name = label
	local humanoid = dummy:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = label
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer

	-- face the spawn
	local facing = Vector3.new(0, position.Y, 0)
	dummy:PivotTo(CFrame.lookAt(position + Vector3.new(0, 3, 0), facing + Vector3.new(0, 3, 0)))
	HitResolver.prepareCharacter(dummy)
	dummy.Parent = folder

	local root = dummy:FindFirstChild("HumanoidRootPart") :: BasePart
	root:SetNetworkOwner(nil) -- the server moves dummies, not a client

	humanoid.Died:Connect(function()
		task.delay(3, function()
			dummy:Destroy()
			spawnDummy(label, position, patrolTo)
		end)
	end)

	if patrolTo then
		task.spawn(function()
			local goals = { patrolTo, position }
			local index = 1
			while humanoid.Health > 0 and dummy.Parent do
				humanoid:MoveTo(goals[index])
				humanoid.MoveToFinished:Wait()
				index = index % 2 + 1
			end
		end)
	end
end

function ShootingRange.build()
	local existing = Workspace:FindFirstChild("ShootingRange")
	if existing then
		existing:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "ShootingRange"
	folder.Parent = Workspace

	local concrete = Color3.fromRGB(110, 108, 102)
	local dark = Color3.fromRGB(45, 45, 45)

	-- a floor so it works even without a Baseplate (top sits just above the default Baseplate)
	makePart(
		"Floor",
		Vector3.new(120, 1, 300),
		CFrame.new(0, -0.45, -140),
		Color3.fromRGB(64, 66, 58),
		Enum.Material.Asphalt
	)

	-- distance markers
	for _, distance in { 25, 60, 120, 250 } do
		makePart(
			"Marker" .. distance,
			Vector3.new(30, 0.1, 0.4),
			CFrame.new(0, 0.1, -distance),
			dark,
			Enum.Material.SmoothPlastic
		)
	end

	-- wall test: the dummy behind this wall must never take damage
	makePart("ConcreteWall", Vector3.new(14, 12, 2), CFrame.new(22, 6, -40), concrete, Enum.Material.Concrete)

	spawnDummy("Dummy 25", Vector3.new(-8, 0, -25))
	spawnDummy("Dummy 60", Vector3.new(0, 0, -60))
	spawnDummy("Dummy 120", Vector3.new(8, 0, -120))
	spawnDummy("Dummy 250", Vector3.new(0, 0, -250))
	spawnDummy("Behind Wall", Vector3.new(22, 0, -46))
	spawnDummy("Runner", Vector3.new(-30, 0, -50), Vector3.new(-30, 0, -95))
end

return ShootingRange
