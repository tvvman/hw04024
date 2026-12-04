--[[
	TerrainBuilder  (run ONCE in Studio edit mode, NOT during play)

	Replaces the flat Baseplate with rolling WINTER terrain (docs/STYLE-GUIDE.md section 3):
	snow-covered ground, patches of frosted tall grass and bare frozen grass, mud in the low spots,
	a dark asphalt road with muddy, slushy edges, and a flat area around the spawn and the range.
	It also tints the terrain materials to a cold, washed-out palette and adds grey overcast clouds.

	How to run (Studio, NOT playing):
	  1. Connect Rojo so this module exists in ServerScriptService > Server > Dev.
	  2. View > Command Bar, paste and press Enter:
	       require(game.ServerScriptService.Server.Dev.TerrainBuilder).build()
	  3. Wait a few seconds (Studio may freeze briefly), then File > Save.
	Running it again rebuilds the terrain from scratch (Ctrl+Z undoes it).

	The real island map (system #7) will be sculpted by hand; this is the test ground until then.
]]

local Workspace = game:GetService("Workspace")

local Terrain = Workspace.Terrain
local M = Enum.Material

local RESOLUTION = 4 -- studs per voxel (fixed by Roblox)
local HALF_SIZE = 512 -- the terrain covers -512..512 studs on X and Z (1024 x 1024)
local BOTTOM, TOP = -32, 48 -- vertical slab we write (studs)
local CHUNK = 128 -- studs written per WriteVoxels call

-- Flat zone: spawn + shooting range (matches Dev/ShootingRange layout)
local FLAT_MIN_X, FLAT_MAX_X = -55, 55
local FLAT_MIN_Z, FLAT_MAX_Z = -295, 30
local FLAT_BLEND = 45 -- studs to fade from flat to hills

local function smoothstep(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- distance (studs) from the flat rectangle; 0 inside it
local function distanceToFlatZone(x: number, z: number): number
	local dx = math.max(FLAT_MIN_X - x, 0, x - FLAT_MAX_X)
	local dz = math.max(FLAT_MIN_Z - z, 0, z - FLAT_MAX_Z)
	return math.sqrt(dx * dx + dz * dz)
end

-- the dirt road winds north from the spawn
local function roadCenterX(z: number): number
	return 24 * math.sin(z / 90) + 10 * math.sin(z / 37)
end

-- Returns the ground height (studs) and the surface material for a column.
local function sample(x: number, z: number): (number, Enum.Material)
	local hills = math.noise(x / 260, z / 260, 0.37) * 18
		+ math.noise(x / 110, z / 110, 4.2) * 7
		+ math.noise(x / 40, z / 40, 9.1) * 1.6
	local flatness = smoothstep(distanceToFlatZone(x, z) / FLAT_BLEND)
	local height = hills * flatness

	-- road: flattened; asphalt in the middle, mud and slush along the edges
	local fromRoad = math.huge
	if z > FLAT_MAX_Z - 10 then
		fromRoad = math.abs(x - roadCenterX(z))
		if fromRoad < 10 then
			height = height * 0.6 - 0.4
		end
	end

	local patches = math.noise(x / 55, z / 55, 2.7)
	local detail = math.noise(x / 13, z / 13, 6.3)
	local material: Enum.Material

	if fromRoad < 6.5 then
		material = M.Asphalt
	elseif fromRoad < 10 then
		material = if detail > 0 then M.Mud else M.Ground -- slush and gravel on the shoulders
	elseif flatness < 0.05 and math.abs(x) < 18 and z < FLAT_MAX_Z then
		-- trampled, muddy lane down the middle of the range
		material = if detail > 0.2 then M.Mud else M.Ground
	elseif height < -5 and patches > -0.15 then
		material = M.Mud -- wet low ground
	elseif patches < -0.3 then
		material = M.LeafyGrass -- tall frosted weeds (white-tipped with Decoration on)
	elseif patches > 0.32 and detail > -0.1 then
		material = M.Grass -- frozen grass poking through thin snow
	else
		material = M.Snow
	end

	return height, material
end

local function writeChunk(minX: number, minZ: number)
	local cellsXZ = CHUNK // RESOLUTION
	local cellsY = (TOP - BOTTOM) // RESOLUTION
	local materials, occupancies = {}, {}

	for ix = 1, cellsXZ do
		local materialX, occupancyX = {}, {}
		materials[ix], occupancies[ix] = materialX, occupancyX
		for iy = 1, cellsY do
			materialX[iy], occupancyX[iy] = {}, {}
		end

		for iz = 1, cellsXZ do
			local worldX = minX + (ix - 0.5) * RESOLUTION
			local worldZ = minZ + (iz - 0.5) * RESOLUTION
			local height, surface = sample(worldX, worldZ)

			for iy = 1, cellsY do
				local cellBottom = BOTTOM + (iy - 1) * RESOLUTION
				local fill = math.clamp((height - cellBottom) / RESOLUTION, 0, 1)
				occupancyX[iy][iz] = fill
				if fill <= 0 then
					materialX[iy][iz] = M.Air
				elseif height - cellBottom > 2 * RESOLUTION then
					materialX[iy][iz] = M.Ground -- soil under the surface
				else
					materialX[iy][iz] = surface
				end
			end
		end
	end

	local region = Region3.new(Vector3.new(minX, BOTTOM, minZ), Vector3.new(minX + CHUNK, TOP, minZ + CHUNK))
	Terrain:WriteVoxels(region, RESOLUTION, materials, occupancies)
end

local TerrainBuilder = {}

function TerrainBuilder.build()
	local started = os.clock()
	Terrain:Clear()

	for minX = -HALF_SIZE, HALF_SIZE - CHUNK, CHUNK do
		for minZ = -HALF_SIZE, HALF_SIZE - CHUNK, CHUNK do
			writeChunk(minX, minZ)
		end
	end

	-- cold, washed-out colours (frost on the grass, grey-blue snow, dark wet mud)
	Terrain:SetMaterialColor(M.Snow, Color3.fromRGB(214, 219, 224))
	Terrain:SetMaterialColor(M.Grass, Color3.fromRGB(118, 124, 104))
	Terrain:SetMaterialColor(M.LeafyGrass, Color3.fromRGB(160, 162, 146))
	Terrain:SetMaterialColor(M.Ground, Color3.fromRGB(94, 88, 80))
	Terrain:SetMaterialColor(M.Mud, Color3.fromRGB(56, 51, 46))
	Terrain:SetMaterialColor(M.Asphalt, Color3.fromRGB(50, 51, 54))

	-- animated grass blades on Grass material (if Studio allows setting it from here)
	local ok = pcall(function()
		(Terrain :: any).Decoration = true
	end)
	if not ok then
		print(
			"[TerrainBuilder] Tip: select Workspace > Terrain and tick 'Decoration' in Properties for grass blades"
		)
	end

	local clouds = Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.88
	clouds.Density = 0.65
	clouds.Color = Color3.fromRGB(175, 178, 182)
	clouds.Parent = Terrain

	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
		print("[TerrainBuilder] removed Baseplate")
	end

	local spawn = Workspace:FindFirstChildOfClass("SpawnLocation")
	if spawn then
		spawn.Position = Vector3.new(0, 0.5, 0)
		spawn.Transparency = 1
		spawn.CanCollide = false
		local decal = spawn:FindFirstChildOfClass("Decal")
		if decal then
			decal:Destroy()
		end
	end

	pcall(function()
		game:GetService("ChangeHistoryService"):SetWaypoint("Hollow County terrain")
	end)
	print(string.format("[TerrainBuilder] done in %.1f s, now File > Save", os.clock() - started))
end

return TerrainBuilder
