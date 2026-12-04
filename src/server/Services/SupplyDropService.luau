--[[
	SupplyDropService
	Every GameConfig.SupplyDrop.MinutesBetween minutes a plane crosses the island and drops a crate on
	a parachute. Everyone is told the map square ("A supply drop is falling near E4"); a red flare and
	smoke mark it, and it shows on the [M] map and the compass (Workspace attribute "SupplyDrop").
	The crate is a normal loot container with the "HighTier" table (rifles, lots of ammo, first aid)
	and takes 3 s to search. Its landing is loud: zombies nearby come too. It vanishes after a while.
	Only the server decides where and what; clients only see it.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Island = require(Shared.World.Island)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local NoiseService = require(Server.Services.NoiseService)
local WorldSound = require(Server.Util.WorldSound)

local Config = GameConfig.SupplyDrop
local PLANE_HEIGHT = 260
local LANDING_NOISE = 120

local SupplyDropService = {}

local rng = Random.new()
local folder: Folder

local function groundAt(x: number, z: number): (Vector3?, Enum.Material?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	local result = Workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -1200, 0), params)
	if result then
		return result.Position, result.Material
	end
	return nil, nil
end

-- open land on the island (or near a player on the old test ground)
local function pickSpot(): Vector3?
	for _ = 1, 60 do
		local x, z
		if Workspace:GetAttribute("IslandMap") then
			x, z = rng:NextNumber(-1000, 1000), rng:NextNumber(-1000, 1000)
			local height, kind = Island.sample(x, z)
			if height < 2 or kind == "sea" or kind == "water" or kind == "rock" then
				continue
			end
		else
			local players = Players:GetPlayers()
			local root = players[1]
				and players[1].Character
				and players[1].Character:FindFirstChild("HumanoidRootPart")
			if not root then
				return nil
			end
			local angle = rng:NextNumber(0, math.pi * 2)
			x = (root :: BasePart).Position.X + math.cos(angle) * 120
			z = (root :: BasePart).Position.Z + math.sin(angle) * 120
		end
		local ground, material = groundAt(x, z)
		if ground and material ~= Enum.Material.Water then
			return ground
		end
	end
	return nil
end

local function part(
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

local function flyPlane(target: Vector3)
	local angle = rng:NextNumber(0, math.pi * 2)
	local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local from = target - direction * 1400 + Vector3.new(0, PLANE_HEIGHT, 0)
	local to = target + direction * 1400 + Vector3.new(0, PLANE_HEIGHT, 0)
	local plane = Instance.new("Model")
	plane.Name = "SupplyPlane"
	local olive = Color3.fromRGB(70, 78, 60)
	local body =
		part("Body", Vector3.new(6, 6, 40), CFrame.lookAt(from, to), olive, Enum.Material.Metal, plane)
	part(
		"Wings",
		Vector3.new(54, 1, 8),
		body.CFrame * CFrame.new(0, 1, -2),
		olive,
		Enum.Material.Metal,
		plane
	)
	part("Tail", Vector3.new(16, 1, 5), body.CFrame * CFrame.new(0, 1, 18), olive, Enum.Material.Metal, plane)
	part("Fin", Vector3.new(1, 7, 5), body.CFrame * CFrame.new(0, 5, 18), olive, Enum.Material.Metal, plane)
	for _, x in { -12, 12 } do
		part(
			"Engine",
			Vector3.new(3, 3, 6),
			body.CFrame * CFrame.new(x, 0, -3),
			Color3.fromRGB(50, 50, 52),
			Enum.Material.Metal,
			plane
		)
	end
	plane.PrimaryPart = body
	plane.Parent = folder
	WorldSound.loop("Plane_Flyby", body, 1, 900)
	local seconds = 28
	local start = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local t = (os.clock() - start) / seconds
		if t >= 1 then
			connection:Disconnect()
			plane:Destroy()
			return
		end
		plane:PivotTo(CFrame.lookAt(from:Lerp(to, t), to))
	end)
	task.wait(seconds / 2) -- over the target
end

local function dropCrate(ground: Vector3)
	local top = ground + Vector3.new(0, PLANE_HEIGHT - 10, 0)
	local crate = part(
		"Supply Crate",
		Vector3.new(4, 3, 4),
		CFrame.new(top),
		Color3.fromRGB(58, 72, 52),
		Enum.Material.Metal,
		folder
	)
	crate.CanCollide = true
	part(
		"CrateBand",
		Vector3.new(4.1, 0.5, 4.1),
		crate.CFrame,
		Color3.fromRGB(200, 180, 60),
		Enum.Material.SmoothPlastic,
		crate
	)
	local chute = part(
		"Parachute",
		Vector3.new(12, 2, 12),
		crate.CFrame * CFrame.new(0, 12, 0),
		Color3.fromRGB(200, 196, 180),
		Enum.Material.Fabric,
		crate
	)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = crate, chute
	weld.Parent = crate
	for _, child in crate:GetChildren() do
		if child:IsA("BasePart") then
			child.Anchored = false
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = crate, child
			w.Parent = child
		end
	end

	local landed = CFrame.new(ground + Vector3.new(0, 1.5, 0))
	local tween = TweenService:Create(
		crate,
		TweenInfo.new(Config.FallSeconds, Enum.EasingStyle.Linear),
		{ CFrame = landed }
	)
	tween:Play()
	tween.Completed:Wait()
	if not crate.Parent then
		return
	end
	chute:Destroy()
	NoiseService.emit(ground, LANDING_NOISE, "SupplyDrop")
	WorldSound.play("Supply_Land", crate, 1, 200)

	-- red flare + smoke so you can find it
	local flare = Instance.new("Attachment")
	flare.Position = Vector3.new(0, 2, 0)
	flare.Parent = crate
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 50, 40)
	light.Range = 30
	light.Brightness = 3
	light.Parent = flare
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(200, 60, 50))
	smoke.Size = NumberSequence.new(2, 9)
	smoke.Transparency = NumberSequence.new(0.3, 1)
	smoke.Lifetime = NumberRange.new(5, 8)
	smoke.Speed = NumberRange.new(8, 12)
	smoke.SpreadAngle = Vector2.new(8, 8)
	smoke.Acceleration = Vector3.new(1, 2, 0)
	smoke.Rate = 12
	smoke.Parent = flare

	-- now it's a loot container (LootService fills it)
	crate:SetAttribute("DisplayName", "Supply Crate")
	crate:SetAttribute("LootTable", "HighTier")
	crate:SetAttribute("Capacity", 30)
	crate:SetAttribute("SearchTime", 3)
	CollectionService:AddTag(crate, "LootContainer")

	task.delay(Config.CrateMinutes * 60, function()
		if crate.Parent then
			crate:Destroy()
		end
		if Workspace:GetAttribute("SupplyDrop") == ground then
			Workspace:SetAttribute("SupplyDrop", nil)
		end
	end)
end

function SupplyDropService.dropNow()
	local ground = pickSpot()
	if not ground then
		return
	end
	Workspace:SetAttribute("SupplyDrop", ground)
	Remotes.event("MenuSync")
		:FireAllClients(
			"Notice",
			"A supply drop is falling near " .. Island.gridLabel(ground.X, ground.Z) .. "!"
		)
	flyPlane(ground)
	dropCrate(ground)
end

function SupplyDropService.init()
	folder = Instance.new("Folder")
	folder.Name = "SupplyDrops"
	folder.Parent = Workspace
end

function SupplyDropService.start()
	if not Config.Enabled then
		return
	end
	local minutes = if RunService:IsStudio() then 3 else Config.MinutesBetween
	task.spawn(function()
		while true do
			task.wait(minutes * 60)
			if #Players:GetPlayers() >= Config.MinPlayers then
				local ok, err = pcall(SupplyDropService.dropNow)
				if not ok then
					warn("[SupplyDrop] " .. tostring(err))
				end
			end
		end
	end)
end

return SupplyDropService
