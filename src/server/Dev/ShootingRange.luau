--[[
	ShootingRange  (Studio playtests only)
	Builds a small test area in front of the spawn so you can try every gun right away:

	  - dummies at 25, 60, 120 and 250 studs (damage falloff, range limit)
	  - a concrete wall with a dummy hidden behind it (bullets must NOT go through)
	  - a dummy that walks back and forth (tests lag compensation on moving targets)

	Dummies respawn 3 seconds after dying. Delete or disable this once you build the real map.
]]

local CollectionService = game:GetService("CollectionService")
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
	local wood = Color3.fromRGB(96, 74, 52)

	-- Only lay a floor if there is no ground (TerrainBuilder not run and no Baseplate).
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	if not Workspace:Raycast(Vector3.new(0, 40, -140), Vector3.new(0, -80, 0), params) then
		makePart(
			"Floor",
			Vector3.new(120, 1, 300),
			CFrame.new(0, -0.5, -140),
			Color3.fromRGB(64, 66, 58),
			Enum.Material.Asphalt
		)
	end

	-- distance signs (wooden posts with a painted board)
	for _, distance in { 25, 60, 120, 250 } do
		local x = -18
		makePart(
			"Post" .. distance,
			Vector3.new(0.4, 4, 0.4),
			CFrame.new(x, 2, -distance),
			wood,
			Enum.Material.Wood
		)
		local board = makePart(
			"Sign" .. distance,
			Vector3.new(3, 1.4, 0.2),
			CFrame.new(x, 3.6, -distance + 0.3),
			wood,
			Enum.Material.WoodPlanks
		)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back -- faces the spawn
		gui.PixelsPerStud = 60
		gui.Parent = board
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = distance .. " M"
		label.TextScaled = true
		label.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
		label.TextColor3 = Color3.fromRGB(225, 220, 205)
		label.Parent = gui
	end

	-- props to test bullet holes / dust on different materials
	makePart("WoodFence", Vector3.new(10, 5, 0.5), CFrame.new(-24, 2.5, -34), wood, Enum.Material.WoodPlanks)
	makePart(
		"MetalSheet",
		Vector3.new(6, 6, 0.3),
		CFrame.new(38, 3, -30),
		Color3.fromRGB(92, 88, 80),
		Enum.Material.CorrodedMetal
	)
	for i, x in { 30, 32.6 } do
		local barrel = makePart(
			"Barrel" .. i,
			Vector3.new(3.6, 2.4, 2.4),
			CFrame.new(x, 1.8, -42) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(70, 74, 60),
			Enum.Material.Metal
		)
		barrel.Shape = Enum.PartType.Cylinder
	end

	-- wall test: the dummy behind this wall must never take damage
	makePart("ConcreteWall", Vector3.new(14, 12, 2), CFrame.new(22, 6, -40), concrete, Enum.Material.Concrete)

	-- loot to test the inventory (refills 1 minute after looting in Studio)
	local function lootBox(
		name: string,
		size: Vector3,
		position: Vector3,
		color: Color3,
		material: Enum.Material,
		lootTable: string,
		capacity: number
	)
		local box =
			makePart(name, size, CFrame.new(position + Vector3.new(0, size.Y / 2, 0)), color, material)
		box:SetAttribute("DisplayName", name)
		box:SetAttribute("LootTable", lootTable)
		box:SetAttribute("Capacity", capacity)
		CollectionService:AddTag(box, "LootContainer")
	end
	lootBox(
		"Wooden Crate",
		Vector3.new(3, 2.4, 3),
		Vector3.new(-12, 0, 8),
		wood,
		Enum.Material.WoodPlanks,
		"Residential",
		12
	)
	lootBox(
		"Military Crate",
		Vector3.new(4, 2, 2.4),
		Vector3.new(-12, 0, 14),
		Color3.fromRGB(64, 70, 52),
		Enum.Material.Metal,
		"Military",
		20
	)
	lootBox(
		"Medical Cabinet",
		Vector3.new(2.6, 5, 1.4),
		Vector3.new(12, 0, 10),
		Color3.fromRGB(196, 194, 188),
		Enum.Material.Metal,
		"Medical",
		8
	)
	for i, position in { Vector3.new(6, 0.2, 16), Vector3.new(-4, 0.2, 18), Vector3.new(16, 0.2, 18) } do
		local marker =
			makePart("LootSpawn" .. i, Vector3.new(1, 0.2, 1), CFrame.new(position), wood, Enum.Material.Wood)
		marker:SetAttribute("LootTable", "Residential")
		CollectionService:AddTag(marker, "LootSpawn")
	end

	spawnDummy("Dummy 25", Vector3.new(-8, 0, -25))
	spawnDummy("Dummy 60", Vector3.new(0, 0, -60))
	spawnDummy("Dummy 120", Vector3.new(8, 0, -120))
	spawnDummy("Dummy 250", Vector3.new(0, 0, -250))
	spawnDummy("Behind Wall", Vector3.new(22, 0, -46))
	spawnDummy("Runner", Vector3.new(-30, 0, -50), Vector3.new(-30, 0, -95))
end

return ShootingRange
