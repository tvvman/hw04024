--[[
	Island  (system #7, docs/13-ISLAND.md)
	The ONE description of the Hollow County island: coast, hills, lake, river, roads and named
	places. The terrain builder (Server/Dev/IslandBuilder) and the [M] map (MapController) both use
	it, so the map always matches the world. Our own layout and original names (CLAUDE.md).

	Coordinates: studs. The island fills -1280..1280 on X (west -> east) and Z (north -> south),
	shown on the map as an A-H x 1-8 grid (each square 320 studs). Sea level is y = 0.

	Island.sample(x, z) -> height, kind
	  kind: "sea" | "water" (lake / river) | "road" | "track" | "sand" | "rock" | "town" | "field"
	        | "forest" | "grass"
]]

local Island = {}

Island.Half = 1280
Island.Cell = 320 -- one map grid square
Island.SeaLevel = 0

export type Location = {
	id: string,
	name: string,
	x: number,
	z: number,
	radius: number, -- flattened area
	kind: string, -- "town" | "farm" | "prison" | "quarry" | "military" | "fort" | "coast" | "lake"
	buildings: { string },
	ring: number?, -- how far from the centre the buildings stand
	zone: string, -- "Green" (safe-ish, basic loot) | "Yellow" | "Red" (best loot, most + toughest zombies)
}

Island.Locations = {
	{
		id = "Ashford",
		zone = "Green",
		name = "Ashford",
		x = 0,
		z = -260,
		radius = 95,
		kind = "town",
		buildings = {
			"SheriffOutpost",
			"GasStation",
			"TwoStoryHouse",
			"TwoStoryHouse",
			"Farmhouse",
			"Clinic",
			"Garage",
		},
	},
	{
		id = "StAvery",
		zone = "Yellow",
		name = "St. Avery Medical Center",
		x = 650,
		z = 150,
		radius = 90,
		kind = "town",
		buildings = { "Clinic", "Clinic", "Clinic", "GasStation", "Farmhouse", "TwoStoryHouse" },
	},
	{
		id = "FortHaven",
		zone = "Red",
		name = "Fort Haven",
		x = 420,
		z = 700,
		radius = 110,
		kind = "fort",
		buildings = { "TwoStoryHouse", "TwoStoryHouse", "Farmhouse", "Garage", "Clinic", "GasStation" },
	},
	{
		id = "Greystone",
		zone = "Red",
		name = "Greystone Correctional",
		x = 720,
		z = -520,
		radius = 110,
		kind = "prison",
		buildings = { "CellBlock", "CellBlock", "SheriffOutpost", "MilitaryCheckpoint" },
		ring = 58,
	},
	{
		id = "Copperhead",
		zone = "Yellow",
		name = "Copperhead Quarry",
		x = 150,
		z = -820,
		radius = 0,
		kind = "quarry",
		buildings = { "Garage", "Garage", "MilitaryCheckpoint" },
		ring = 150,
	},
	{
		id = "Ridgeback",
		zone = "Red",
		name = "Ridgeback Radio Tower",
		x = -620,
		z = -640,
		radius = 70,
		kind = "military",
		buildings = { "MilitaryCheckpoint", "MilitaryCheckpoint", "MilitaryCheckpoint", "Garage" },
		ring = 40,
	},
	{
		id = "LuckyPines",
		zone = "Green",
		name = "Lucky Pines Motel",
		x = -800,
		z = -120,
		radius = 80,
		kind = "town",
		buildings = { "GasStation", "TwoStoryHouse", "Farmhouse", "Garage" },
	},
	{
		id = "Millbrook",
		zone = "Green",
		name = "Millbrook Farms",
		x = -700,
		z = 420,
		radius = 90,
		kind = "farm",
		buildings = { "TwoStoryHouse", "Farmhouse", "Farmhouse", "Garage", "Garage" },
	},
	{
		id = "CedarBend",
		zone = "Yellow",
		name = "Cedar Bend",
		x = -260,
		z = 470,
		radius = 75,
		kind = "town",
		buildings = { "Farmhouse", "Farmhouse", "TwoStoryHouse", "Garage", "GasStation" },
		ring = 48,
	},
	{
		id = "Saltmarsh",
		zone = "Green",
		name = "Saltmarsh Landing",
		x = -100,
		z = 860,
		radius = 70,
		kind = "coast",
		buildings = { "MilitaryCheckpoint", "Farmhouse", "Garage" },
		ring = 42,
	},
	{
		id = "Whitlow",
		zone = "Green",
		name = "Lake Whitlow",
		x = 110,
		z = 40,
		radius = 0,
		kind = "lake",
		buildings = {},
	},
} :: { Location }

Island.Lake = { x = 110, z = 40, radius = 120 }

-- river: from the lake to the south-west coast
Island.River = {
	width = 22,
	points = {
		Vector2.new(40, 120),
		Vector2.new(-120, 260),
		Vector2.new(-330, 330),
		Vector2.new(-520, 560),
		Vector2.new(-640, 780),
		Vector2.new(-780, 1060),
		Vector2.new(-900, 1260),
	},
}

local function p(id: string): Vector2
	for _, location in Island.Locations do
		if location.id == id then
			return Vector2.new(location.x, location.z)
		end
	end
	error("no location " .. id)
end

-- main roads (red on the map): one big loop through every big place
Island.MainRoads = {
	width = 8,
	lines = {
		{
			p("LuckyPines"),
			Vector2.new(-760, -380),
			p("Ridgeback"),
			Vector2.new(-260, -760),
			p("Copperhead"),
			Vector2.new(460, -720),
			p("Greystone"),
			Vector2.new(760, -180),
			p("StAvery"),
			Vector2.new(620, 460),
			p("FortHaven"),
			Vector2.new(160, 860),
			p("Saltmarsh"),
			Vector2.new(-420, 720),
			p("Millbrook"),
			Vector2.new(-860, 160),
			p("LuckyPines"),
		},
	},
}

-- side roads (yellow on the map): into Ashford and Cedar Bend, dead ends
Island.SideRoads = {
	width = 6,
	lines = {
		{ p("LuckyPines"), Vector2.new(-400, -220), p("Ashford") },
		{ p("Ashford"), Vector2.new(330, -120), p("StAvery") },
		{ p("Ashford"), Vector2.new(60, -560), p("Copperhead") },
		{ p("Ashford"), Vector2.new(-120, 40), Vector2.new(-230, 300), p("CedarBend") },
		{ p("CedarBend"), Vector2.new(-200, 680), p("Saltmarsh") },
		{ p("StAvery"), Vector2.new(980, 240) }, -- to the east cliffs
		{ p("Greystone"), Vector2.new(890, -640) }, -- behind the prison
	},
}

Island.Note = "Stay off the main roads at night. Trust nobody. - R."

---------------------------------------------------------------------------------------------------
-- the shape
---------------------------------------------------------------------------------------------------

local noise = math.noise

local function smoothstep(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function gauss(x: number, z: number, cx: number, cz: number, radius: number): number
	local dx, dz = (x - cx) / radius, (z - cz) / radius
	return math.exp(-(dx * dx + dz * dz))
end

-- distance from a point to a polyline
local function lineDistance(x: number, z: number, points: { Vector2 }): number
	local best = math.huge
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		local abx, abz = b.X - a.X, b.Y - a.Y
		local length2 = abx * abx + abz * abz
		local t = if length2 > 0 then math.clamp(((x - a.X) * abx + (z - a.Y) * abz) / length2, 0, 1) else 0
		local dx, dz = x - (a.X + abx * t), z - (a.Y + abz * t)
		local d = dx * dx + dz * dz
		if d < best then
			best = d
		end
	end
	return math.sqrt(best)
end

local function roadDistance(x: number, z: number, roads: any): number
	local best = math.huge
	for _, line in roads.lines do
		best = math.min(best, lineDistance(x, z, line))
	end
	return best
end

-- The island is several overlapping lobes (not one round blob): a long main body, a north-east
-- peninsula, a south-west peninsula, a western cape; a bay in the north and an inlet in the south.
local LOBES = {
	{ x = -40, z = 0, rx = 1080, rz = 820, turn = 0.35, weight = 1 }, -- main body, tilted
	{ x = 820, z = -720, rx = 380, rz = 260, turn = -0.6, weight = 1 }, -- NE peninsula (prison)
	{ x = -820, z = 760, rx = 360, rz = 300, turn = 0.5, weight = 1 }, -- SW peninsula (river mouth)
	{ x = -1020, z = -160, rx = 260, rz = 340, turn = 0, weight = 1 }, -- western cape
	{ x = 600, z = 760, rx = 420, rz = 300, turn = -0.3, weight = 1 }, -- SE hills (Fort Haven)
	{ x = 160, z = 840, rx = 300, rz = 200, turn = 0, weight = 1 }, -- land under the south road
	{ x = 430, z = -740, rx = 260, rz = 200, turn = 0, weight = 1 }, -- land under the north road
}
local CUTS = {
	{ x = -200, z = -1080, r = 360 }, -- the north bay
	{ x = 200, z = 1230, r = 280 }, -- the south inlet
	{ x = 1180, z = 120, r = 220 }, -- an east cove
}

local function lobeEdge(x: number, z: number): number
	local best = -math.huge
	for _, lobe in LOBES do
		local dx, dz = x - lobe.x, z - lobe.z
		local c, sn = math.cos(lobe.turn), math.sin(lobe.turn)
		local u, v = (dx * c - dz * sn) / lobe.rx, (dx * sn + dz * c) / lobe.rz
		best = math.max(best, 1 - math.sqrt(u * u + v * v))
	end
	for _, cut in CUTS do
		local d = math.sqrt((x - cut.x) ^ 2 + (z - cut.z) ^ 2) / cut.r
		best -= math.max(0, 1 - d) * 0.9
	end
	return best
end

-- the ground before towns, roads, lake and river are cut in
local function natural(x: number, z: number): (number, number)
	-- warp the coast so it has fjords and headlands, not smooth curves
	local wx = x + noise(x / 300, z / 300, 11.1) * 140
	local wz = z + noise(x / 300, z / 300, 12.7) * 140
	local edge = lobeEdge(wx, wz) + noise(x / 160, z / 160, 2.2) * 0.07 + noise(x / 70, z / 70, 3.9) * 0.025
	for _, location in Island.Locations do
		local d = math.sqrt((x - location.x) ^ 2 + (z - location.z) ^ 2)
		if d < location.radius + 120 then
			edge = math.max(edge, 0.09) -- every place is safely on land
		end
	end
	local land = smoothstep(edge / 0.07)

	local hills = noise(x / 300, z / 300, 0.37) * 18
		+ noise(x / 120, z / 120, 4.2) * 7
		+ noise(x / 45, z / 45, 9.1) * 1.8
	-- ridges: sharp crests across the island
	local ridge = 1 - math.abs(noise(x / 520, z / 520, 6.6))
	hills += ridge * ridge * 22 - 8
	local mountains = 64 * gauss(x, z, 760, -760, 300) -- behind the prison
		+ 48 * gauss(x, z, -620, -660, 230) -- the radio tower hill
		+ 30 * gauss(x, z, 150, -900, 260) -- around the quarry
		+ 40 * gauss(x, z, -980, 380, 220) -- the south-west range
	local inland = math.max(2, 4 + (hills + 16) * 0.6 + mountains)
	-- steep rock steps (cliffs) on high ground
	if inland > 36 then
		local step = 9
		local terraced = math.floor(inland / step) * step
		inland = lerp(inland, terraced + smoothstep((inland - terraced) / step) * step, 0.6)
	end
	return lerp(-16, inland, land), land
end

-- pads are flat at the height the ground had at their centre
local padHeight: { [string]: number } = {}
for _, location in Island.Locations do
	local height = natural(location.x, location.z)
	padHeight[location.id] = math.max(height, 3)
end

-- Returns the ground height and what is there.
function Island.sample(x: number, z: number): (number, string)
	local height, land = natural(x, z)
	local kind = "grass"
	local inPad = false

	-- lake bowl
	local lake = Island.Lake
	local lakeDistance = math.sqrt((x - lake.x) ^ 2 + (z - lake.z) ^ 2)
	if lakeDistance < lake.radius + 45 then
		height = lerp(height, -7, smoothstep((lake.radius + 45 - lakeDistance) / 45))
	end
	-- river bed
	local riverDistance = lineDistance(x, z, Island.River.points)
	local riverEdge = Island.River.width / 2 + 18
	if riverDistance < riverEdge then
		height = lerp(height, -5, smoothstep((riverEdge - riverDistance) / 18))
	end

	-- places
	for _, location in Island.Locations do
		local d = math.sqrt((x - location.x) ^ 2 + (z - location.z) ^ 2)
		if location.kind == "quarry" then
			if d < 120 then
				local t = smoothstep((120 - d) / 45)
				height = lerp(height, math.max(padHeight[location.id] - 24, 4), t) -- dry floor
				if t > 0.2 then
					kind = "rock"
				end
			end
		elseif location.radius > 0 and d < location.radius + 40 then
			local t = smoothstep((location.radius + 40 - d) / 40)
			height = lerp(height, padHeight[location.id], t)
			if t > 0.6 then
				inPad = true
				kind = if location.kind == "farm" then "field" else "town"
			end
		end
		-- fields around the farms
		if location.kind == "farm" and d < location.radius + 160 and d > location.radius then
			if noise(x / 90, z / 90, 7.7) > -0.2 then
				kind = "field"
			end
		end
	end

	-- roads (over the river they go on a bridge, see Island.bridges)
	local main = roadDistance(x, z, Island.MainRoads)
	local side = roadDistance(x, z, Island.SideRoads)
	if riverDistance < riverEdge + 4 and height < 3 then
		if height < Island.SeaLevel then
			kind = "water"
		end
	elseif main < Island.MainRoads.width / 2 then
		kind = "road"
		height = math.max(height, 1.5)
	elseif side < Island.SideRoads.width / 2 then
		kind = "track"
		height = math.max(height, 1.5)
	elseif height < Island.SeaLevel then
		kind = if land > 0.9 then "water" else "sea"
	elseif not inPad and kind ~= "rock" and kind ~= "field" then
		if land < 0.75 and height < 5 then
			kind = "sand"
		elseif height > 44 then
			kind = "rock"
		elseif noise(x / 160, z / 160, 3.3) > 0.18 and main > 14 and side > 12 then
			kind = "forest"
		end
	end
	return height, kind
end

-- Where roads cross the river: { position, direction (along the road), length, width }
function Island.bridges(): { { position: Vector2, direction: Vector2, length: number, width: number } }
	local list = {}
	local river = Island.River.points
	for _, roads in { Island.MainRoads, Island.SideRoads } do
		for _, points in roads.lines do
			for i = 1, #points - 1 do
				local a, b = points[i], points[i + 1]
				for j = 1, #river - 1 do
					local c, d = river[j], river[j + 1]
					local r, s = b - a, d - c
					local cross = r.X * s.Y - r.Y * s.X
					if math.abs(cross) > 1e-6 then
						local t = ((c.X - a.X) * s.Y - (c.Y - a.Y) * s.X) / cross
						local u = ((c.X - a.X) * r.Y - (c.Y - a.Y) * r.X) / cross
						if t >= 0 and t <= 1 and u >= 0 and u <= 1 then
							table.insert(list, {
								position = a + r * t,
								direction = r.Unit,
								length = Island.River.width + 60,
								width = roads.width + 2,
							})
						end
					end
				end
			end
		end
	end
	return list
end

-- How far the nearest road (main or side) is.
function Island.roadDistance(x: number, z: number): number
	return math.min(roadDistance(x, z, Island.MainRoads), roadDistance(x, z, Island.SideRoads))
end

-- "C4" for a position (columns A-H west -> east, rows 1-8 north -> south)
-- Which loot / danger zone a spot is in: the zone of the place you're in or near
-- (ZONE_REACH x its size around it), else "Green" (the open countryside).
local ZONE_REACH = 2.2
function Island.zoneAt(x: number, z: number): string
	local best, bestScore = "Green", math.huge
	for _, location in Island.Locations do
		local reach = math.max(location.radius, 80) * ZONE_REACH
		local distance = math.sqrt((x - location.x) ^ 2 + (z - location.z) ^ 2)
		if distance < reach and distance / reach < bestScore then
			best, bestScore = location.zone, distance / reach
		end
	end
	return best
end

Island.ZoneColors = {
	Green = Color3.fromRGB(70, 150, 70),
	Yellow = Color3.fromRGB(214, 180, 52),
	Red = Color3.fromRGB(170, 40, 36),
}

function Island.gridLabel(x: number, z: number): string
	local column = math.clamp(math.floor((x + Island.Half) / Island.Cell), 0, 7)
	local row = math.clamp(math.floor((z + Island.Half) / Island.Cell), 0, 7)
	return string.char(65 + column) .. tostring(row + 1)
end

-- Directions (radians) in which roads leave a place.
local function roadDirections(location: Location): { number }
	local directions = {}
	for _, roads in { Island.MainRoads, Island.SideRoads } do
		for _, line in roads.lines do
			for index, point in line do
				if math.abs(point.X - location.x) < 1 and math.abs(point.Y - location.z) < 1 then
					for _, neighbour in { line[index - 1], line[index + 1] } do
						if neighbour then
							table.insert(directions, math.atan2(neighbour.Y - point.Y, neighbour.X - point.X))
						end
					end
				end
			end
		end
	end
	return directions
end

-- Where each building of a place stands: in a ring around the centre, fronts facing the centre,
-- never on the roads that lead out of it.
function Island.buildingSpots(location: Location): { { type: string, x: number, z: number } }
	local roads = roadDirections(location)
	local free = {}
	for step = 0, 35 do
		local angle = step / 36 * math.pi * 2
		local clear = true
		for _, direction in roads do
			local diff = math.abs((angle - direction + math.pi) % (math.pi * 2) - math.pi)
			if diff < math.rad(32) then
				clear = false
			end
		end
		if clear then
			table.insert(free, angle)
		end
	end
	local spots = {}
	local count = #location.buildings
	-- x1.3: buildings are built 1.3x bigger (BuildingFactory BUILDING_SCALE), so they stand further apart
	local ring = (location.ring or math.max(45, location.radius - 35)) * 1.3
	for index, buildingType in location.buildings do
		local angle = free[math.floor((index - 1) * #free / count) + 1] or (index / count * math.pi * 2)
		table.insert(spots, {
			type = buildingType,
			x = location.x + math.cos(angle) * ring,
			z = location.z + math.sin(angle) * ring,
		})
	end
	return spots
end

return Island
