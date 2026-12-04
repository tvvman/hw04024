--[[
	TallGrassController
	Waist-high grass tufts that grow around you on grass terrain: thick on LeafyGrass patches,
	scattered on normal Grass, none on dirt, mud, roads or inside buildings.
	Colour, height and amount follow the season (Shared/Config/Seasons.luau).

	Only exists on your screen, like the snow: each player sees grass around themselves, so a big map
	costs nothing. Bullets and players pass through it (no collision, no hit-blocking).
	Settings: Effects.TallGrass, Effects.TallGrassRadius.

	Want nicer grass? Put a Model named "GrassTuft" in ReplicatedStorage (e.g. a grass mesh from the
	Creator Store, scripts removed!); it will be used instead of the generated blades and only
	recoloured if it has no SurfaceAppearance.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Effects = require(Shared.Config.Effects)
local Settings = require(script.Parent.Parent.Settings)
local Seasons = require(Shared.Config.Seasons)
local SeasonController = require(script.Parent.SeasonController)
local WeaponFx = require(script.Parent.WeaponFx)

local CELL = 4 -- studs; at most one tuft per cell
local BLADES = 6 -- blades per generated tuft
local UPDATE_INTERVAL = 0.2
local MAX_NEW_PER_UPDATE = 140 -- raycasts per update, so filling the area never causes a hitch

local TallGrassController = {}

local folder = Instance.new("Folder")
folder.Name = "ClientGrass"
folder.Parent = Workspace

local season: Seasons.Season = SeasonController.current()
local active: { [number]: Model | false } = {}
local pool: { Model } = {}
local offsets: { Vector2 } = {} -- cell offsets inside the radius, nearest first
local radiusCells = 0
local rng = Random.new()

local function cellKey(cx: number, cz: number): number
	return (cx + 32768) * 65536 + (cz + 32768)
end

local function cellFromKey(key: number): (number, number)
	return key // 65536 - 32768, key % 65536 - 32768
end

-- deterministic 0..1 per cell, so the same spot always has (or lacks) grass
local function hash01(x: number, z: number, salt: number): number
	local n = math.sin(x * 12.9898 + z * 78.233 + salt * 37.719) * 43758.5453
	return n - math.floor(n)
end

local function noPhysics(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

local function buildTuft(): Model
	local template = ReplicatedStorage:FindFirstChild("GrassTuft")
	if template and template:IsA("Model") then
		local tuft = template:Clone()
		for _, item in tuft:GetDescendants() do
			if item:IsA("LuaSourceContainer") then
				item:Destroy()
			elseif item:IsA("BasePart") then
				noPhysics(item)
				if not item:FindFirstChildOfClass("SurfaceAppearance") then
					item.Color = season.grass.colors[rng:NextInteger(1, #season.grass.colors)]
				end
			end
		end
		return tuft
	end

	local style = season.grass
	local tuft = Instance.new("Model")
	tuft.Name = "Tuft"
	for _ = 1, BLADES do
		local height = style.minHeight + rng:NextNumber() * (style.maxHeight - style.minHeight)
		local blade = Instance.new("Part")
		blade.Size = Vector3.new(0.16 + rng:NextNumber() * 0.1, height, 0.04)
		blade.Material = Enum.Material.Grass
		blade.Color = style.colors[rng:NextInteger(1, #style.colors)]
		noPhysics(blade)
		local angle = rng:NextNumber() * math.pi * 2
		local spread = rng:NextNumber() * 0.9
		blade.CFrame = CFrame.new(math.cos(angle) * spread, 0, math.sin(angle) * spread)
			* CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0)
			* CFrame.Angles(math.rad(rng:NextNumber(4, 20)), 0, math.rad(rng:NextNumber(-8, 8)))
			* CFrame.new(0, height / 2, 0)
		blade.Parent = tuft
	end
	tuft.WorldPivot = CFrame.new()
	return tuft
end

local function acquire(): Model
	return table.remove(pool) or buildTuft()
end

local function release(tuft: Model)
	tuft.Parent = nil
	table.insert(pool, tuft)
end

local function clearAll()
	for key, tuft in active do
		if tuft then
			tuft:Destroy()
		end
		active[key] = nil
	end
	for _, tuft in pool do
		tuft:Destroy()
	end
	table.clear(pool)
end

local function grow(cx: number, cz: number, cameraY: number, params: RaycastParams): Model | false
	-- a random spot inside the cell
	local x = (cx + hash01(cx, cz, 2)) * CELL
	local z = (cz + hash01(cx, cz, 3)) * CELL
	local result = Workspace:Raycast(Vector3.new(x, cameraY + 60, z), Vector3.new(0, -220, 0), params)
	if not result or result.Instance ~= Workspace.Terrain then
		return false -- no ground, or a floor / roof / object is in the way
	end

	local chance
	if result.Material == Enum.Material.LeafyGrass then
		chance = math.min(1, season.grass.density + 0.45) -- thick patches
	elseif result.Material == Enum.Material.Grass then
		chance = season.grass.density * 0.6
	else
		return false
	end
	if hash01(cx, cz, 1) > chance then
		return false
	end

	local tuft = acquire()
	tuft:PivotTo(CFrame.new(result.Position) * CFrame.Angles(0, hash01(cx, cz, 4) * math.pi * 2, 0))
	tuft.Parent = folder
	return tuft
end

local function update(params: RaycastParams)
	local position = Workspace.CurrentCamera.CFrame.Position
	local centerX, centerZ = math.floor(position.X / CELL), math.floor(position.Z / CELL)

	-- remove tufts that are now too far away
	local keep = (radiusCells + 1) ^ 2
	for key, tuft in active do
		local cx, cz = cellFromKey(key)
		if (cx - centerX) ^ 2 + (cz - centerZ) ^ 2 > keep then
			if tuft then
				release(tuft)
			end
			active[key] = nil
		end
	end

	-- grow new ones, nearest first, a limited number per update
	local budget = MAX_NEW_PER_UPDATE
	for _, offset in offsets do
		local cx, cz = centerX + offset.X, centerZ + offset.Y
		local key = cellKey(cx, cz)
		if active[key] == nil then
			active[key] = grow(cx, cz, position.Y, params)
			budget -= 1
			if budget <= 0 then
				break
			end
		end
	end
end

function TallGrassController.init()
	if not Effects.TallGrass then
		return
	end

	radiusCells = math.ceil(Effects.TallGrassRadius / CELL)
	for dx = -radiusCells, radiusCells do
		for dz = -radiusCells, radiusCells do
			if dx * dx + dz * dz <= radiusCells * radiusCells then
				table.insert(offsets, Vector2.new(dx, dz))
			end
		end
	end
	table.sort(offsets, function(a, b)
		return a.Magnitude < b.Magnitude
	end)

	SeasonController.observe(function(newSeason)
		season = newSeason
		clearAll() -- regrow with the new colours / heights
	end)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude

	Settings.onChanged("TallGrass", function(on)
		if not on then
			clearAll() -- the Settings screen turned grass off
		end
	end)

	local elapsed = UPDATE_INTERVAL
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < UPDATE_INTERVAL or not Settings.get("TallGrass") then
			return
		end
		elapsed = 0

		-- ignore grass, effects and all characters when looking for the ground
		local ignore: { Instance } = { folder, WeaponFx.folder() }
		for _, player in Players:GetPlayers() do
			if player.Character then
				table.insert(ignore, player.Character)
			end
		end
		params.FilterDescendantsInstances = ignore
		update(params)
	end)
end

return TallGrassController
