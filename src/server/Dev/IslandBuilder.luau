--[[
	IslandBuilder  (system #7, run ONCE in Studio edit mode, NOT during play)

	Builds the Hollow County island from Shared/World/Island (docs/13-ISLAND.md):
	  - terrain: coast and sea, beaches, hills, mountains, Lake Whitlow, the river, flat town pads,
	    the Copperhead Quarry pit, fields, asphalt main roads and dirt side roads
	  - markers the game uses when it runs: BuildingSpawn (BuildingService builds the buildings),
	    VehicleSpawn (parked cars and bikes along the roads), RandomSpawn (where fresh players appear),
	    MenuCamera (the main menu's view)
	  - props: the prison wall with guard towers, the Fort Haven palisade, the radio mast, the
	    Saltmarsh pier, boulders in the quarry, blocky pine forests

	How to run (Studio, NOT playing):
	  1. Connect Rojo so this module exists in ServerScriptService > Server > Dev.
	  2. View > Command Bar, paste and press Enter:
	       require(game.ServerScriptService.Server.Dev.IslandBuilder).build()
	  3. Wait (Studio freezes for up to a minute or two), then File > Save.
	Running it again rebuilds everything (Ctrl+Z undoes it). Once the island exists, the Studio test
	range, test town and test vehicles are no longer created (Workspace attribute "IslandMap").
]]

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Seasons = require(Shared.Config.Seasons)
local Island = require(Shared.World.Island)

local Terrain = Workspace.Terrain
local M = Enum.Material
local rgb = Color3.fromRGB

local RESOLUTION = 4
local HALF = 1408 -- a little sea beyond the island
local BOTTOM, TOP = -24, 128
local CHUNK = 128

local SURFACE: { [string]: Enum.Material } = {
	sea = M.Sand,
	water = M.Mud,
	road = M.Asphalt,
	track = M.Ground,
	sand = M.Sand,
	rock = M.Rock,
	town = M.Ground,
	forest = M.LeafyGrass,
	grass = M.Grass,
}

local IslandBuilder = {}

local function surfaceFor(kind: string, x: number, z: number): Enum.Material
	if kind == "field" then
		return if math.floor(x / 8) % 2 == 0 then M.Ground else M.LeafyGrass -- ploughed rows
	elseif kind == "town" then
		return if math.noise(x / 14, z / 14, 5.5) > 0.25 then M.Mud else M.Ground
	end
	return SURFACE[kind] or M.Grass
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
			local x = minX + (ix - 0.5) * RESOLUTION
			local z = minZ + (iz - 0.5) * RESOLUTION
			local height, kind = Island.sample(x, z)
			local surface = surfaceFor(kind, x, z)
			for iy = 1, cellsY do
				local cellBottom = BOTTOM + (iy - 1) * RESOLUTION
				local fill = math.clamp((height - cellBottom) / RESOLUTION, 0, 1)
				if fill > 0 then
					occupancyX[iy][iz] = fill
					materialX[iy][iz] = if height - cellBottom > 2 * RESOLUTION then M.Ground else surface
				elseif cellBottom < Island.SeaLevel then
					occupancyX[iy][iz] = 1
					materialX[iy][iz] = M.Water
				else
					occupancyX[iy][iz] = 0
					materialX[iy][iz] = M.Air
				end
			end
		end
	end
	local region = Region3.new(Vector3.new(minX, BOTTOM, minZ), Vector3.new(minX + CHUNK, TOP, minZ + CHUNK))
	Terrain:WriteVoxels(region, RESOLUTION, materials, occupancies)
end

---------------------------------------------------------------------------------------------------
-- parts
---------------------------------------------------------------------------------------------------

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function marker(parent: Instance, name: string, tag: string, cf: CFrame): Part
	local p = part(parent, name, Vector3.new(4, 1, 4), cf, rgb(255, 0, 255), M.SmoothPlastic)
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	CollectionService:AddTag(p, tag)
	return p
end

local function groundY(x: number, z: number): number
	return (Island.sample(x, z))
end

-- a wall of pieces around a closed path, with gaps where roads go through
local function wallAround(
	parent: Instance,
	points: { Vector2 },
	height: number,
	thickness: number,
	color: Color3,
	material: Enum.Material,
	spacing: number
)
	for index = 1, #points do
		local a, b = points[index], points[index % #points + 1]
		local length = (b - a).Magnitude
		local count = math.max(1, math.floor(length / spacing))
		for step = 0, count - 1 do
			local t = (step + 0.5) / count
			local at = a + (b - a) * t
			if Island.roadDistance(at.X, at.Y) > 10 then
				local y = groundY(at.X, at.Y)
				local look = Vector3.new(b.X - a.X, 0, b.Y - a.Y)
				local center = Vector3.new(at.X, y + height / 2 - 1, at.Y)
				part(
					parent,
					"Wall",
					Vector3.new(thickness, height + 2, length / count + 0.1),
					CFrame.lookAt(center, center + look),
					color,
					material
				)
			end
		end
	end
end

local function guardTower(parent: Instance, x: number, z: number)
	local y = groundY(x, z)
	local metal = rgb(70, 72, 70)
	for _, dx in { -2.5, 2.5 } do
		for _, dz in { -2.5, 2.5 } do
			part(
				parent,
				"TowerLeg",
				Vector3.new(0.8, 22, 0.8),
				CFrame.new(x + dx, y + 11, z + dz),
				metal,
				M.Metal
			)
		end
	end
	part(
		parent,
		"TowerFloor",
		Vector3.new(8, 0.6, 8),
		CFrame.new(x, y + 22, z),
		rgb(110, 96, 74),
		M.WoodPlanks
	)
	for _, side in { { 0, -3.8, 8, 0.4 }, { 0, 3.8, 8, 0.4 }, { -3.8, 0, 0.4, 8 }, { 3.8, 0, 0.4, 8 } } do
		part(
			parent,
			"TowerRail",
			Vector3.new(side[3], 3, side[4]),
			CFrame.new(x + side[1], y + 23.8, z + side[2]),
			metal,
			M.Metal
		)
	end
	part(
		parent,
		"TowerRoof",
		Vector3.new(9, 0.6, 9),
		CFrame.new(x, y + 29, z),
		rgb(60, 60, 62),
		M.CorrodedMetal
	)
	for _, dx in { -3.8, 3.8 } do
		for _, dz in { -3.8, 3.8 } do
			part(
				parent,
				"TowerPost",
				Vector3.new(0.4, 6.4, 0.4),
				CFrame.new(x + dx, y + 25.6, z + dz),
				metal,
				M.Metal
			)
		end
	end
	local lamp = part(
		parent,
		"Searchlight",
		Vector3.new(1.2, 1, 1.6),
		CFrame.new(x, y + 25.4, z - 3.6),
		rgb(210, 206, 180),
		M.SmoothPlastic
	)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Range = 60
	light.Angle = 40
	light.Brightness = 2
	light.Parent = lamp
end

local function radioMast(parent: Instance, x: number, z: number)
	local y = groundY(x, z)
	local metal = rgb(150, 40, 34)
	local height = 90
	for _, dx in { -2, 2 } do
		for _, dz in { -2, 2 } do
			part(
				parent,
				"MastLeg",
				Vector3.new(0.6, height, 0.6),
				CFrame.new(x + dx, y + height / 2, z + dz),
				metal,
				M.Metal
			)
		end
	end
	for level = 8, height - 4, 10 do
		for _, side in { { 0, -2, 4.6, 0.3 }, { 0, 2, 4.6, 0.3 }, { -2, 0, 0.3, 4.6 }, { 2, 0, 0.3, 4.6 } } do
			part(
				parent,
				"MastBrace",
				Vector3.new(side[3], 0.3, side[4]),
				CFrame.new(x + side[1], y + level, z + side[2]),
				rgb(200, 196, 188),
				M.Metal
			)
		end
	end
	local beacon = part(
		parent,
		"Beacon",
		Vector3.new(1.4, 1.4, 1.4),
		CFrame.new(x, y + height + 0.7, z),
		rgb(255, 40, 30),
		M.Neon
	)
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 40, 30)
	light.Range = 24
	light.Parent = beacon
end

local function pineTree(parent: Instance, rng: Random, x: number, z: number)
	-- a tall, slightly leaning trunk with drooping branch "fans": each layer is three crossed slabs
	-- tilted down, getting smaller towards the top (reads as a real conifer from afar)
	local y = groundY(x, z)
	local scale = rng:NextNumber(0.85, 1.5)
	local tree = Instance.new("Model")
	tree.Name = "Pine"
	local green = rgb(38, 62, 42):Lerp(rgb(66, 86, 52), rng:NextNumber())
	local height = 22 * scale
	local lean = CFrame.Angles(math.rad(rng:NextNumber(-3, 3)), 0, math.rad(rng:NextNumber(-3, 3)))
	local base = CFrame.new(x, y - 0.5, z) * lean
	local trunk = part(
		tree,
		"Trunk",
		Vector3.new(height, 1.1 * scale, 1.1 * scale),
		base * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		rgb(78, 58, 42),
		M.Wood
	)
	trunk.Shape = Enum.PartType.Cylinder
	local layers = 5 -- ~22 parts a tree: thousands of trees still stream fine
	for i = 1, layers do
		local t = (i - 1) / (layers - 1)
		local width = (9 - 7 * t) * scale
		local yAt = (5 + t * (height - 6)) * 1
		local spin = rng:NextNumber(0, math.pi)
		for k = 0, 2 do
			part(
				tree,
				"Branches",
				Vector3.new(width, 0.9 * scale, width * 0.42),
				base
					* CFrame.new(0, yAt, 0)
					* CFrame.Angles(0, spin + k * math.pi / 3, 0)
					* CFrame.Angles(0, 0, math.rad(rng:NextNumber(-4, 4))),
				green:Lerp(rgb(30, 46, 34), t * 0.3),
				M.Grass
			).CanCollide =
				false
		end
		-- the droop: a lower, wider and darker skirt under each layer
		part(
			tree,
			"Skirt",
			Vector3.new(width * 0.75, 1.4 * scale, width * 0.75),
			base * CFrame.new(0, yAt - 0.9 * scale, 0) * CFrame.Angles(0, spin + 0.5, 0),
			green:Lerp(rgb(20, 30, 22), 0.35),
			M.Grass
		).CanCollide =
			false
	end
	part(tree, "Tip", Vector3.new(0.9, 3 * scale, 0.9), base * CFrame.new(0, height + 1, 0), green, M.Grass).CanCollide =
		false
	tree.Parent = parent
end

-- a bare winter tree: trunk + forked branches (the reference has many of these between the pines)
local function bareTree(parent: Instance, rng: Random, x: number, z: number)
	local y = groundY(x, z)
	local scale = rng:NextNumber(0.8, 1.3)
	local tree = Instance.new("Model")
	tree.Name = "BareTree"
	local bark = rgb(70, 60, 52)
	local function limb(from: CFrame, length: number, thick: number, depth: number)
		local p = part(
			tree,
			"Branch",
			Vector3.new(length, thick, thick),
			from * CFrame.new(0, length / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
			bark,
			M.Wood
		)
		p.Shape = Enum.PartType.Cylinder
		if depth > 0 then
			local tip = from * CFrame.new(0, length, 0)
			for _ = 1, 2 + (if depth > 1 then 1 else 0) do
				local turn = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
					* CFrame.Angles(math.rad(rng:NextNumber(25, 45)), 0, 0)
				limb(tip * turn, length * rng:NextNumber(0.55, 0.7), thick * 0.6, depth - 1)
			end
		end
	end
	limb(CFrame.new(x, y - 0.5, z), 9 * scale, 1.0 * scale, 2)
	tree.Parent = parent
end

---------------------------------------------------------------------------------------------------

function IslandBuilder.build()
	local started = os.clock()

	-- terrain
	Terrain:Clear()
	for minX = -HALF, HALF - CHUNK, CHUNK do
		for minZ = -HALF, HALF - CHUNK, CHUNK do
			writeChunk(minX, minZ)
		end
		task.wait() -- let Studio breathe between columns
	end
	for material, color in Seasons.get(GameConfig.Season.Start).terrain do
		Terrain:SetMaterialColor(material, color)
	end
	Terrain.WaterColor = rgb(38, 62, 70)
	Terrain.WaterTransparency = 0.6
	Terrain.WaterWaveSize = 0.08
	pcall(function()
		(Terrain :: any).Decoration = true
	end)
	print(string.format("[IslandBuilder] terrain done (%.0f s), placing the rest...", os.clock() - started))

	-- folders
	local old = Workspace:FindFirstChild("Island")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "Island"
	root.Parent = Workspace
	local markers = Instance.new("Folder")
	markers.Name = "Markers"
	markers.Parent = root
	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = root
	local trees = Instance.new("Folder")
	trees.Name = "Trees"
	trees.Parent = root
	local rng = Random.new(1607)

	-- buildings (BuildingService builds them when the game runs)
	for _, location in Island.Locations do
		for _, spot in Island.buildingSpots(location) do
			local y = groundY(spot.x, spot.z)
			local at = Vector3.new(spot.x, y + 2, spot.z)
			local center = Vector3.new(location.x, y + 2, location.z)
			local m = marker(
				markers,
				spot.type .. " (" .. location.name .. ")",
				"BuildingSpawn",
				CFrame.lookAt(at, center)
			)
			m:SetAttribute("BuildingType", spot.type)
		end
	end

	-- wooden power poles with sagging wires along every road (one side), like the owner's reference
	local poles = Instance.new("Folder")
	poles.Name = "PowerLines"
	poles.Parent = props
	local POLE_GAP, POLE_HEIGHT = 70, 24
	local wood, wire = Color3.fromRGB(84, 64, 46), Color3.fromRGB(24, 24, 24)
	local function wireBetween(from: Vector3, to: Vector3)
		-- three straight pieces that dip in the middle (a sag)
		local mid = (from + to) / 2 - Vector3.new(0, 2.2, 0)
		for _, pair in
			{
				{ from, (from + mid) / 2 - Vector3.new(0, 0.6, 0) },
				{ (from + mid) / 2 - Vector3.new(0, 0.6, 0), (mid + to) / 2 - Vector3.new(0, 0.6, 0) },
				{ (mid + to) / 2 - Vector3.new(0, 0.6, 0), to },
			}
		do
			local a, b = pair[1], pair[2]
			local w = part(
				poles,
				"Wire",
				Vector3.new(0.08, 0.08, (b - a).Magnitude),
				CFrame.lookAt((a + b) / 2, b),
				wire,
				Enum.Material.SmoothPlastic
			)
			w.CanCollide = false
			w.CastShadow = false
		end
	end
	for _, roads in { Island.MainRoads, Island.SideRoads } do
		for _, line in roads.lines do
			local previous: { Vector3 }? = nil
			for index = 1, #line - 1 do
				local a, b = line[index], line[index + 1]
				local length = (b - a).Magnitude
				local direction = (b - a).Unit
				local side = Vector2.new(-direction.Y, direction.X) * (roads.width / 2 + 7)
				for along = 0, length - 1, POLE_GAP do
					local spot = a + (b - a) * (along / length) - side
					local y = groundY(spot.X, spot.Y)
					if y <= 1 then
						previous = nil -- no poles in the water (bridges)
						continue
					end
					local base = Vector3.new(spot.X, y, spot.Y)
					local facing = CFrame.lookAt(base, base + Vector3.new(direction.X, 0, direction.Y))
					part(
						poles,
						"PowerPole",
						Vector3.new(0.9, POLE_HEIGHT + 3, 0.9),
						facing * CFrame.new(0, (POLE_HEIGHT - 3) / 2, 0),
						wood,
						Enum.Material.Wood
					)
					part(
						poles,
						"CrossArm",
						Vector3.new(6, 0.5, 0.5),
						facing * CFrame.new(0, POLE_HEIGHT - 1.5, 0),
						wood,
						Enum.Material.Wood
					)
					part(
						poles,
						"Insulator",
						Vector3.new(0.35, 0.6, 0.35),
						facing * CFrame.new(-2.6, POLE_HEIGHT - 0.95, 0),
						Color3.fromRGB(70, 90, 80),
						Enum.Material.Glass
					)
					part(
						poles,
						"Insulator",
						Vector3.new(0.35, 0.6, 0.35),
						facing * CFrame.new(2.6, POLE_HEIGHT - 0.95, 0),
						Color3.fromRGB(70, 90, 80),
						Enum.Material.Glass
					)
					if along % (POLE_GAP * 4) == 0 then
						part(
							poles,
							"Transformer",
							Vector3.new(1.6, 2.4, 1.6),
							facing * CFrame.new(0, POLE_HEIGHT - 5, -0.9),
							Color3.fromRGB(96, 98, 96),
							Enum.Material.Metal
						)
					end
					local tops = {
						(facing * CFrame.new(-2.6, POLE_HEIGHT - 0.6, 0)).Position,
						(facing * CFrame.new(2.6, POLE_HEIGHT - 0.6, 0)).Position,
					}
					if previous and (previous[1] - tops[1]).Magnitude < POLE_GAP * 1.6 then
						wireBetween(previous[1], tops[1])
						wireBetween(previous[2], tops[2])
					end
					previous = tops
				end
			end
		end
	end

	-- parked vehicles along the main roads (not inside towns)
	local vehicleIndex = 0
	for _, line in Island.MainRoads.lines do
		for index = 1, #line - 1 do
			local a, b = line[index], line[index + 1]
			local length = (b - a).Magnitude
			for along = 120, length - 120, 260 do
				local t = along / length
				local at = a + (b - a) * t
				local direction = (b - a).Unit
				local side = Vector2.new(-direction.Y, direction.X) * (Island.MainRoads.width / 2 + 4)
				local spot = at + side
				local inTown = false
				for _, location in Island.Locations do
					if (Vector2.new(location.x, location.z) - spot).Magnitude < location.radius + 30 then
						inTown = true
					end
				end
				local y = groundY(spot.X, spot.Y)
				if not inTown and y > 1 then
					vehicleIndex += 1
					local position = Vector3.new(spot.X, y + 3, spot.Y)
					local m = marker(
						markers,
						"VehicleSpawn",
						"VehicleSpawn",
						CFrame.lookAt(position, position + Vector3.new(direction.X, 0, direction.Y))
							* CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0)
					)
					m:SetAttribute(
						"VehicleType",
						if vehicleIndex % 3 == 0
							then "Motorcycle"
							elseif vehicleIndex % 3 == 1 then "Pickup"
							else "Sedan"
					)
				end
			end
		end
	end

	-- where fresh players appear: open countryside away from towns
	local spawns = 0
	for _ = 1, 400 do
		if spawns >= 36 then
			break
		end
		local x, z = rng:NextNumber(-1100, 1100), rng:NextNumber(-1100, 1100)
		local y, kind = Island.sample(x, z)
		local nearPlace = false
		for _, location in Island.Locations do
			if
				math.sqrt((x - location.x) ^ 2 + (z - location.z) ^ 2)
				< math.max(location.radius, 120) + 60
			then
				nearPlace = true
			end
		end
		if
			not nearPlace
			and y > 2
			and y < 40
			and (kind == "grass" or kind == "forest" or kind == "field")
		then
			spawns += 1
			marker(markers, "RandomSpawn", "RandomSpawn", CFrame.new(x, y + 1, z))
		end
	end

	-- the main menu looks at Ashford from a hill
	do
		local ashford = Island.Locations[1]
		local y = groundY(ashford.x, ashford.z)
		local eye = Vector3.new(ashford.x + 150, y + 55, ashford.z + 190)
		marker(
			markers,
			"MenuCamera",
			"MenuCamera",
			CFrame.lookAt(eye, Vector3.new(ashford.x, y + 6, ashford.z))
		)
	end

	-- props
	for _, location in Island.Locations do
		local x, z = location.x, location.z
		if location.kind == "prison" then
			local w, d = 110, 95
			wallAround(props, {
				Vector2.new(x - w, z - d),
				Vector2.new(x + w, z - d),
				Vector2.new(x + w, z + d),
				Vector2.new(x - w, z + d),
			}, 16, 2, rgb(150, 148, 140), M.Concrete, 8)
			for _, corner in { { -w, -d }, { w, -d }, { w, d }, { -w, d } } do
				guardTower(props, x + corner[1], z + corner[2])
			end
		elseif location.kind == "fort" then
			local points = {}
			local radius = location.radius + 15
			for step = 0, 63 do
				local angle = step / 64 * math.pi * 2
				table.insert(points, Vector2.new(x + math.cos(angle) * radius, z + math.sin(angle) * radius))
			end
			wallAround(props, points, 14, 1.6, rgb(104, 80, 56), M.WoodPlanks, 3.2)
		elseif location.kind == "military" then
			radioMast(props, x, z)
		elseif location.kind == "quarry" then
			for _ = 1, 14 do
				local angle, distance = rng:NextNumber(0, math.pi * 2), rng:NextNumber(10, 90)
				local bx, bz = x + math.cos(angle) * distance, z + math.sin(angle) * distance
				local size = rng:NextNumber(4, 10)
				part(
					props,
					"Boulder",
					Vector3.new(size, size * 0.8, size * 1.1),
					CFrame.new(bx, groundY(bx, bz) + size * 0.3, bz)
						* CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 3), 0),
					rgb(120, 112, 100),
					M.Slate
				)
			end
		elseif location.kind == "coast" then
			-- a wooden pier into the sea, south of the landing
			local startZ = z
			for _ = 1, 60 do
				local _, kind = Island.sample(x, startZ)
				if kind == "sea" then
					break
				end
				startZ += 8
			end
			part(
				props,
				"Pier",
				Vector3.new(6, 0.8, 60),
				CFrame.new(x, 2, startZ + 22),
				rgb(110, 86, 62),
				M.WoodPlanks
			)
			for along = -6, 50, 8 do
				for _, dx in { -2.6, 2.6 } do
					part(
						props,
						"PierPost",
						Vector3.new(0.8, 10, 0.8),
						CFrame.new(x + dx, -3, startZ + along),
						rgb(80, 62, 46),
						M.Wood
					)
				end
			end
		end
	end

	-- bridges where roads cross the river
	local bridgeCount = 0
	for _, bridge in Island.bridges() do
		bridgeCount += 1
		local half = bridge.length / 2
		local a = bridge.position - bridge.direction * half
		local b = bridge.position + bridge.direction * half
		local deckY = math.max(groundY(a.X, a.Y), groundY(b.X, b.Y), 4) + 0.6
		local center = Vector3.new(bridge.position.X, deckY, bridge.position.Y)
		local along = Vector3.new(bridge.direction.X, 0, bridge.direction.Y)
		local frame = CFrame.lookAt(center, center + along)
		local concrete = rgb(140, 138, 130)
		part(
			props,
			"BridgeDeck",
			Vector3.new(bridge.width, 1.2, bridge.length),
			frame,
			rgb(58, 58, 60),
			M.Asphalt
		)
		for _, sx in { -1, 1 } do
			local x = sx * (bridge.width / 2 + 0.3)
			part(
				props,
				"BridgeRail",
				Vector3.new(0.6, 0.5, bridge.length),
				frame * CFrame.new(x, 3, 0),
				concrete,
				M.Concrete
			)
			for along2 = -half + 2, half - 2, 8 do
				part(
					props,
					"BridgePost",
					Vector3.new(0.6, 2.6, 0.6),
					frame * CFrame.new(x, 1.6, along2),
					concrete,
					M.Concrete
				)
			end
		end
		-- pillars down into the river
		for _, along2 in { -half / 3, half / 3 } do
			for _, sx in { -1, 1 } do
				local base = frame * CFrame.new(sx * (bridge.width / 2 - 1.2), 0, along2)
				local height = deckY + 8
				part(
					props,
					"BridgePillar",
					Vector3.new(1.6, height, 1.6),
					base * CFrame.new(0, -height / 2, 0),
					concrete,
					M.Concrete
				)
			end
		end
		-- ramps onto the deck from both banks
		for _, sx in { -1, 1 } do
			local endPoint = bridge.position + bridge.direction * (half + 6) * sx
			local groundEnd = groundY(endPoint.X, endPoint.Y)
			local rise = deckY - groundEnd
			if rise > 0.5 then
				local rampCenter = Vector3.new(endPoint.X, groundEnd + rise / 2, endPoint.Y)
				local wedge = Instance.new("WedgePart")
				wedge.Name = "BridgeRamp"
				wedge.Anchored = true
				wedge.Size = Vector3.new(bridge.width, rise, 12)
				-- a WedgePart is tall at its back (+Z): back towards the deck
				wedge.CFrame = CFrame.lookAt(rampCenter, rampCenter + along * sx)
				wedge.Color = rgb(58, 58, 60)
				wedge.Material = M.Asphalt
				wedge.Parent = props
			end
		end
	end

	-- forests: pines mixed with bare winter trees
	local treeCount = 0
	for x = -1200, 1200, 30 do
		for z = -1200, 1200, 30 do
			local tx, tz = x + rng:NextNumber(-12, 12), z + rng:NextNumber(-12, 12)
			local y, kind = Island.sample(tx, tz)
			local chance = if kind == "forest" then 0.6 elseif kind == "grass" then 0.025 else 0
			if y > 1.5 and rng:NextNumber() < chance then
				if rng:NextNumber() < (if kind == "forest" then 0.2 else 0.5) then
					bareTree(trees, rng, tx, tz)
				else
					pineTree(trees, rng, tx, tz)
				end
				treeCount += 1
			end
		end
	end

	-- the old test ground
	for _, name in { "Baseplate" } do
		local found = Workspace:FindFirstChild(name)
		if found then
			found:Destroy()
		end
	end
	Workspace:SetAttribute("IslandMap", true)

	pcall(function()
		game:GetService("ChangeHistoryService"):SetWaypoint("Hollow County island")
	end)
	print(
		string.format(
			"[IslandBuilder] done in %.0f s: %d bridges, %d vehicle spots, %d spawn points, %d trees. Now File > Save.",
			os.clock() - started,
			bridgeCount,
			vehicleIndex,
			spawns,
			treeCount
		)
	)
end

return IslandBuilder
