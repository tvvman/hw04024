--[[
	BuildingFactory
	Builds lootable buildings out of blocky parts (pixel style, docs/STYLE-GUIDE.md section 0).
	Every building is described in its own space: floor top at y = 0, front wall facing -Z.

	  Farmhouse          2 rooms + porch: kitchen cabinet, fridge, wardrobe, dresser   (Kitchen/Residential)
	  GasStation         shop with shelves + counter, canopy with 2 fuel pumps         (Store)
	  Clinic             medical cabinets, supply shelf, beds                          (Medical)
	  SheriffOutpost     office + armory: weapon lockers, evidence box                 (Police)
	  Garage             big open door, workbench, tool cabinet, drums                 (Garage)
	  MilitaryCheckpoint sandbag walls, tent, military crates                          (Military)
	  TwoStoryHouse      2 floors, stairs, living room, kitchen, 2 bedrooms, bathroom (Residential/Kitchen/Medical)
	  CellBlock          prison block: 10 barred cells, guard office, ARMORY gun rack   (Prison/Police/HighTier)

	The loot system does the rest: furniture is tagged "LootContainer" (with DisplayName, LootTable,
	Capacity, SearchTime), item spots on tables/shelves are tagged "LootSpawn", doors are tagged
	"Door" and pumps "FuelPump" (BuildingService makes those work).
	All names are original (CLAUDE.md).
]]

local CollectionService = game:GetService("CollectionService")

local BuildingFactory = {}

local M = Enum.Material
local rgb = Color3.fromRGB
local rad = math.rad
local T = 0.8 -- wall thickness
local BUILDING_SCALE = 1.3 -- see BuildingFactory.build

type Builder = { model: Model, origin: CFrame, rng: Random }

export type Opening = {
	at: number, -- centre along the wall
	width: number,
	bottom: number,
	top: number,
	kind: "door" | "window" | "gap" | "bars",
}

local function newBuilder(name: string, origin: CFrame, rng: Random): Builder
	local model = Instance.new("Model")
	model.Name = name
	return { model = model, origin = origin, rng = rng }
end

local function part(
	b: Builder,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	className: string?
): BasePart
	local p = Instance.new(className or "Part") :: BasePart
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = b.origin * cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = b.model
	return p
end

local function cylinder(
	b: Builder,
	name: string,
	height: number,
	radius: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material
)
	-- Roblox cylinders are round around X: stand it up
	local p = part(
		b,
		name,
		Vector3.new(height, radius * 2, radius * 2),
		cf * CFrame.Angles(0, 0, rad(90)),
		color,
		material
	) :: Part
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A searchable piece of furniture (LootService fills it).
local function container(
	b: Builder,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	lootTable: string,
	capacity: number,
	searchTime: number
): BasePart
	local p = part(b, name, size, cf, color, material)
	p:SetAttribute("DisplayName", name)
	p:SetAttribute("LootTable", lootTable)
	p:SetAttribute("Capacity", capacity)
	p:SetAttribute("SearchTime", searchTime)
	CollectionService:AddTag(p, "LootContainer")
	return p
end

-- An invisible spot where an item can lie (on a table, shelf, floor).
local function lootSpot(b: Builder, position: Vector3, lootTable: string)
	local marker =
		part(b, "LootSpot", Vector3.new(1, 0.2, 1), CFrame.new(position), rgb(0, 0, 0), M.SmoothPlastic)
	marker.Transparency = 1
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker:SetAttribute("LootTable", lootTable)
	CollectionService:AddTag(marker, "LootSpawn")
end

-- A wall along X (at z = line) or along Z (at x = line), from `from` to `to`, with openings.
local function wall(
	b: Builder,
	axis: "X" | "Z",
	from: number,
	to: number,
	line: number,
	height: number,
	openings: { Opening },
	color: Color3,
	material: Enum.Material,
	base: number?
)
	local y0 = base or 0
	local function slab(
		name: string,
		a1: number,
		a2: number,
		y1: number,
		y2: number,
		thickness: number,
		c: Color3,
		m: Enum.Material
	): BasePart?
		if a2 - a1 < 0.05 or y2 - y1 < 0.05 then
			return nil
		end
		local mid, my = (a1 + a2) / 2, (y1 + y2) / 2 + y0
		if axis == "X" then
			return part(b, name, Vector3.new(a2 - a1, y2 - y1, thickness), CFrame.new(mid, my, line), c, m)
		end
		return part(b, name, Vector3.new(thickness, y2 - y1, a2 - a1), CFrame.new(line, my, mid), c, m)
	end

	table.sort(openings, function(x, y)
		return x.at < y.at
	end)
	local cursor = from
	for _, o in openings do
		local a1, a2 = o.at - o.width / 2, o.at + o.width / 2
		slab("Wall", cursor, a1, 0, height, T, color, material)
		slab("Wall", a1, a2, 0, o.bottom, T, color, material)
		slab("Wall", a1, a2, o.top, height, T, color, material)
		if o.kind == "window" or o.kind == "bars" then
			-- frame + sill around the opening (both sides of the wall)
			local trim = Color3.fromRGB(196, 190, 176)
			slab("WindowFrame", a1 - 0.18, a1, o.bottom, o.top, T + 0.24, trim, M.Wood)
			slab("WindowFrame", a2, a2 + 0.18, o.bottom, o.top, T + 0.24, trim, M.Wood)
			slab("WindowFrame", a1 - 0.18, a2 + 0.18, o.top, o.top + 0.18, T + 0.24, trim, M.Wood)
			slab("Sill", a1 - 0.3, a2 + 0.3, o.bottom - 0.16, o.bottom, T + 0.5, trim, M.Wood)
		end
		if o.kind == "window" then
			local roll = b.rng:NextNumber()
			if roll < 0.4 then
				local glass = slab("Window", a1, a2, o.bottom, o.top, 0.2, rgb(70, 84, 90), M.Glass)
				if glass then
					glass.Transparency = 0.5
				end
				-- white crossbars (muntins): one across, one up the middle
				local trim = rgb(214, 210, 200)
				local midY = (o.bottom + o.top) / 2
				slab("Muntin", a1, a2, midY - 0.08, midY + 0.08, 0.3, trim, M.Wood)
				slab("Muntin", o.at - 0.08, o.at + 0.08, o.bottom, o.top, 0.3, trim, M.Wood)
			elseif roll < 0.6 then
				-- a plywood sheet nailed over it (outside), slightly crooked
				local sheet = slab(
					"Plywood",
					a1 - 0.25,
					a2 + 0.25,
					o.bottom - 0.2,
					o.top + 0.2,
					T + 0.2,
					rgb(170, 132, 84),
					M.Wood
				)
				if sheet then
					sheet.CFrame *= CFrame.Angles(0, 0, math.rad(b.rng:NextNumber(-3, 3)))
				end
			elseif roll < 0.75 then
				-- boarded up
				for index = 1, 3 do
					local y = o.bottom + (o.top - o.bottom) * index / 4
					slab(
						"Board",
						a1 - 0.3,
						a2 + 0.3,
						y - 0.3,
						y + 0.3,
						T + 0.3,
						rgb(104, 80, 56),
						M.WoodPlanks
					)
				end
			end -- else: broken, just an empty hole
		elseif o.kind == "bars" then
			local count = math.floor(o.width / 0.8)
			for index = 1, count - 1 do
				local a = a1 + o.width * index / count
				slab("Bars", a - 0.08, a + 0.08, o.bottom, o.top, 0.16, rgb(52, 52, 54), M.Metal)
			end
		elseif o.kind == "door" then
			local door =
				slab("Door", a1 + 0.08, a2 - 0.08, 0.05, o.top - 0.05, 0.3, rgb(92, 68, 48), M.WoodPlanks)
			if door then
				door:SetAttribute("StartOpen", b.rng:NextNumber() < 0.5)
				CollectionService:AddTag(door, "Door")
				-- details welded to the door so they swing with it: a knob on both sides and,
				-- on about half the doors, a 4-pane glass window in the upper half (owner's reference)
				local function onDoor(
					name: string,
					size: Vector3,
					offset: CFrame,
					c: Color3,
					mat: Enum.Material
				)
					local p = Instance.new("Part")
					p.Name = name
					p.Size = size
					p.CFrame = door.CFrame * offset
					p.Color = c
					p.Material = mat
					p.Anchored = false
					p.Massless = true
					p.CanCollide = false
					p.CanQuery = false
					p.CanTouch = false
					local weld = Instance.new("WeldConstraint")
					weld.Part0 = door
					weld.Part1 = p
					weld.Parent = p
					p.Parent = door
					return p
				end
				local ds = door.Size
				local wide = if axis == "X" then ds.X else ds.Z
				local function along(
					u: number,
					v: number,
					w: number
				): CFrame -- u along the door, v up, w through
					return if axis == "X" then CFrame.new(u, v, w) else CFrame.new(w, v, u)
				end
				local function sized(u: number, v: number, w: number): Vector3
					return if axis == "X" then Vector3.new(u, v, w) else Vector3.new(w, v, u)
				end
				for _, side in { -1, 1 } do
					onDoor(
						"Knob",
						Vector3.new(0.25, 0.25, 0.25),
						along(wide / 2 - 0.45, -0.2, side * 0.25),
						rgb(170, 150, 90),
						M.Metal
					).Shape =
						Enum.PartType.Ball
				end
				if b.rng:NextNumber() < 0.5 then
					local paneW, paneH = wide * 0.6, ds.Y * 0.32
					local centreY = ds.Y * 0.22
					onDoor(
						"DoorGlass",
						sized(paneW, paneH, 0.34),
						along(0, centreY, 0),
						rgb(70, 84, 90),
						M.Glass
					).Transparency =
						0.45
					local trim = rgb(214, 210, 200)
					onDoor("DoorMuntin", sized(paneW, 0.1, 0.38), along(0, centreY, 0), trim, M.Wood)
					onDoor("DoorMuntin", sized(0.1, paneH, 0.38), along(0, centreY, 0), trim, M.Wood)
					for _, v in { -1, 1 } do
						onDoor(
							"DoorFrame",
							sized(paneW + 0.2, 0.12, 0.4),
							along(0, centreY + v * paneH / 2, 0),
							trim,
							M.Wood
						)
						onDoor(
							"DoorFrame",
							sized(0.12, paneH, 0.4),
							along(v * paneW / 2, centreY, 0),
							trim,
							M.Wood
						)
					end
				else
					-- solid doors get two raised panels instead
					for _, v in { -0.22, 0.2 } do
						onDoor(
							"DoorPanel",
							sized(wide * 0.6, ds.Y * 0.3, 0.38),
							along(0, ds.Y * v, 0),
							door.Color:Lerp(Color3.new(0, 0, 0), 0.15),
							M.WoodPlanks
						)
					end
				end
			end
		end
		cursor = a2
	end
	slab("Wall", cursor, to, 0, height, T, color, material)
end

-- Floor (top at y = 0) on a brick foundation that reaches into the ground (a brick band shows
-- under the siding, like the owner's reference).
local function floor(b: Builder, length: number, width: number, color: Color3, material: Enum.Material)
	part(
		b,
		"Foundation",
		Vector3.new(length + 0.4, 6, width + 0.4),
		CFrame.new(0, -3.2, 0),
		rgb(118, 56, 42),
		M.Brick
	)
	part(b, "Floor", Vector3.new(length, 0.2, width), CFrame.new(0, -0.1, 0), color, material)
end

-- Pitched roof with the ridge along X, plus the triangle walls at both ends.
local function gableRoof(
	b: Builder,
	length: number,
	width: number,
	height: number,
	rise: number,
	color: Color3,
	material: Enum.Material,
	wallColor: Color3,
	wallMaterial: Enum.Material
)
	local over = 1
	local half = width / 2 + over
	-- a WedgePart is tall at its back (+Z) and slopes down to its front: back = the ridge
	part(
		b,
		"Roof",
		Vector3.new(length + over * 2, rise, half),
		CFrame.new(0, height + rise / 2, -half / 2),
		color,
		material,
		"WedgePart"
	)
	part(
		b,
		"Roof",
		Vector3.new(length + over * 2, rise, half),
		CFrame.new(0, height + rise / 2, half / 2) * CFrame.Angles(0, rad(180), 0),
		color,
		material,
		"WedgePart"
	)
	for _, x in { -length / 2 + T / 2, length / 2 - T / 2 } do
		local inner = width / 2
		part(
			b,
			"Gable",
			Vector3.new(T, rise - 0.4, inner),
			CFrame.new(x, height + (rise - 0.4) / 2, -inner / 2),
			wallColor,
			wallMaterial,
			"WedgePart"
		)
		part(
			b,
			"Gable",
			Vector3.new(T, rise - 0.4, inner),
			CFrame.new(x, height + (rise - 0.4) / 2, inner / 2) * CFrame.Angles(0, rad(180), 0),
			wallColor,
			wallMaterial,
			"WedgePart"
		)
	end
end

local function flatRoof(b: Builder, length: number, width: number, height: number, color: Color3)
	part(
		b,
		"Roof",
		Vector3.new(length + 1.2, 0.8, width + 1.2),
		CFrame.new(0, height + 0.4, 0),
		color,
		M.Concrete
	)
	-- low wall around the roof edge
	for _, z in { -width / 2 - 0.4, width / 2 + 0.4 } do
		part(
			b,
			"Parapet",
			Vector3.new(length + 1.2, 0.8, 0.4),
			CFrame.new(0, height + 1.2, z),
			color,
			M.Concrete
		)
	end
	for _, x in { -length / 2 - 0.4, length / 2 + 0.4 } do
		part(
			b,
			"Parapet",
			Vector3.new(0.4, 0.8, width + 0.4),
			CFrame.new(x, height + 1.2, 0),
			color,
			M.Concrete
		)
	end
end

-- A board with pixel-font text on its front (-Z) side.
local function sign(b: Builder, text: string, size: Vector3, cf: CFrame, board: Color3, textColor: Color3)
	local p = part(b, "Sign", size, cf, board, M.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 1
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.FontFace = Font.fromEnum(Enum.Font.RobotoMono)
	label.TextColor3 = textColor
	label.Parent = gui
end

local function table_(b: Builder, size: Vector3, position: Vector3, color: Color3)
	part(
		b,
		"Table",
		Vector3.new(size.X, 0.3, size.Z),
		CFrame.new(position.X, size.Y - 0.15, position.Z),
		color,
		M.Wood
	)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(
				b,
				"TableLeg",
				Vector3.new(0.3, size.Y - 0.3, 0.3),
				CFrame.new(
					position.X + sx * (size.X / 2 - 0.3),
					(size.Y - 0.3) / 2,
					position.Z + sz * (size.Z / 2 - 0.3)
				),
				color,
				M.Wood
			)
		end
	end
end

local function bed(b: Builder, position: Vector3, rotated: boolean)
	local size = if rotated then Vector3.new(7, 1.4, 4) else Vector3.new(4, 1.4, 7)
	part(b, "Bed", size, CFrame.new(position.X, 0.7, position.Z), rgb(80, 64, 50), M.Wood)
	part(
		b,
		"Mattress",
		size - Vector3.new(0.4, 0.8, 0.4),
		CFrame.new(position.X, 1.7, position.Z),
		rgb(150, 146, 132),
		M.Fabric
	)
end

---------------------------------------------------------------------------------------------------
-- buildings
---------------------------------------------------------------------------------------------------

local BUILDERS: { [string]: (Builder) -> () } = {}

-- 26 x 18, two rooms, pitched roof, porch
BUILDERS.Farmhouse = function(b)
	local L, W, H = 26, 18, 11
	local wallColor = ({ rgb(176, 164, 138), rgb(150, 160, 150), rgb(168, 150, 120) })[b.rng:NextInteger(1, 3)]
	local wood = M.WoodPlanks
	floor(b, L, W, rgb(120, 92, 66), M.WoodPlanks)
	wall(b, "X", -L / 2, L / 2, -W / 2 + T / 2, H, {
		{ at = -4, width = 5, bottom = 0, top = 8, kind = "door" },
		{ at = -10, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = 6, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = 10.5, width = 3, bottom = 3.5, top = 7.5, kind = "window" },
	}, wallColor, wood)
	wall(b, "X", -L / 2, L / 2, W / 2 - T / 2, H, {
		{ at = -8, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = 10, width = 4, bottom = 0, top = 8, kind = "door" },
	}, wallColor, wood)
	wall(b, "Z", -W / 2 + T, W / 2 - T, -L / 2 + T / 2, H, {
		{ at = 0, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
	}, wallColor, wood)
	wall(b, "Z", -W / 2 + T, W / 2 - T, L / 2 - T / 2, H, {
		{ at = -3, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
	}, wallColor, wood)
	-- inner wall: living room + kitchen | bedroom
	wall(b, "Z", -W / 2 + T, W / 2 - T, 2, H, {
		{ at = 3, width = 4.5, bottom = 0, top = 8, kind = "door" },
	}, wallColor:Lerp(rgb(255, 255, 255), 0.1), wood)
	gableRoof(b, L, W, H, 6, rgb(86, 52, 44), M.Slate, wallColor, wood)

	-- porch
	part(
		b,
		"Porch",
		Vector3.new(14, 0.4, 4),
		CFrame.new(-4, -0.2, -W / 2 - 2),
		rgb(110, 86, 62),
		M.WoodPlanks
	)
	part(
		b,
		"Step",
		Vector3.new(5, 0.4, 1.2),
		CFrame.new(-4, -0.7, -W / 2 - 4.6),
		rgb(110, 86, 62),
		M.WoodPlanks
	)
	for _, x in { -10.6, 2.6 } do
		part(
			b,
			"PorchPost",
			Vector3.new(0.5, 8, 0.5),
			CFrame.new(x, 4, -W / 2 - 3.6),
			rgb(150, 136, 110),
			M.Wood
		)
	end
	part(b, "PorchRoof", Vector3.new(15, 0.4, 4.6), CFrame.new(-4, 8.2, -W / 2 - 2), rgb(86, 52, 44), M.Slate)

	-- kitchen / living room (left)
	container(
		b,
		"Kitchen Cabinet",
		Vector3.new(6, 3.4, 2),
		CFrame.new(-9, 1.7, W / 2 - T - 1),
		rgb(140, 120, 96),
		M.Wood,
		"Kitchen",
		8,
		0.8
	)
	container(
		b,
		"Fridge",
		Vector3.new(3, 6.5, 2.6),
		CFrame.new(-3.6, 3.25, W / 2 - T - 1.3),
		rgb(196, 194, 184),
		M.SmoothPlastic,
		"Kitchen",
		8,
		0.8
	)
	table_(b, Vector3.new(5, 3, 3), Vector3.new(-7.5, 0, 1.5), rgb(116, 88, 62))
	lootSpot(b, Vector3.new(-7.5, 3.1, 1.5), "Residential")
	part(
		b,
		"Sofa",
		Vector3.new(6, 2.2, 2.4),
		CFrame.new(-9, 1.1, -W / 2 + T + 1.6),
		rgb(84, 70, 60),
		M.Fabric
	)
	part(
		b,
		"SofaBack",
		Vector3.new(6, 1.8, 0.6),
		CFrame.new(-9, 2.9, -W / 2 + T + 0.6),
		rgb(84, 70, 60),
		M.Fabric
	)

	-- bedroom (right)
	bed(b, Vector3.new(9.5, 0, -1), false)
	container(
		b,
		"Wardrobe",
		Vector3.new(4.5, 7.5, 2),
		CFrame.new(5, 3.75, W / 2 - T - 1),
		rgb(98, 74, 54),
		M.Wood,
		"Residential",
		12,
		1.2
	)
	container(
		b,
		"Dresser",
		Vector3.new(4, 3, 1.8),
		CFrame.new(9.5, 1.5, -W / 2 + T + 1),
		rgb(112, 86, 62),
		M.Wood,
		"Residential",
		8,
		0.8
	)
	lootSpot(b, Vector3.new(9.5, 3.1, -W / 2 + T + 1), "Residential")
end

-- shop 22 x 14 with a fuel canopy in front
BUILDERS.GasStation = function(b)
	local L, W, H = 22, 14, 10
	local wallColor = rgb(196, 192, 182)
	floor(b, L, W, rgb(150, 150, 146), M.Concrete)
	wall(b, "X", -L / 2, L / 2, -W / 2 + T / 2, H, {
		{ at = -5, width = 8, bottom = 2.5, top = 8, kind = "window" },
		{ at = 3, width = 5, bottom = 0, top = 8, kind = "door" },
		{ at = 8.5, width = 3, bottom = 2.5, top = 8, kind = "window" },
	}, wallColor, M.Concrete)
	wall(b, "X", -L / 2, L / 2, W / 2 - T / 2, H, {
		{ at = 6, width = 4.5, bottom = 0, top = 8, kind = "door" },
	}, wallColor, M.Concrete)
	wall(b, "Z", -W / 2 + T, W / 2 - T, -L / 2 + T / 2, H, {
		{ at = 0, width = 4, bottom = 3.5, top = 7, kind = "window" },
	}, wallColor, M.Concrete)
	wall(b, "Z", -W / 2 + T, W / 2 - T, L / 2 - T / 2, H, {}, wallColor, M.Concrete)
	flatRoof(b, L, W, H, rgb(120, 118, 112))
	part(
		b,
		"Stripe",
		Vector3.new(L + 0.2, 1, T + 0.2),
		CFrame.new(0, H - 0.8, -W / 2 + T / 2),
		rgb(150, 34, 30),
		M.SmoothPlastic
	)

	-- inside
	for index, z in { -1.5, 3 } do
		container(
			b,
			"Shelf",
			Vector3.new(8, 5.5, 2),
			CFrame.new(-4.5, 2.75, z),
			rgb(130, 130, 128),
			M.Metal,
			"Store",
			12,
			1
		)
		if index == 1 then
			lootSpot(b, Vector3.new(-2, 5.6, z), "Store")
		end
	end
	container(
		b,
		"Back Shelf",
		Vector3.new(9, 6, 1.6),
		CFrame.new(-4.5, 3, W / 2 - T - 0.8),
		rgb(120, 120, 118),
		M.Metal,
		"Store",
		12,
		1
	)
	part(b, "Counter", Vector3.new(6, 3.5, 2.4), CFrame.new(6, 1.75, -1.5), rgb(110, 84, 60), M.Wood)
	lootSpot(b, Vector3.new(6, 3.6, -1.5), "Store")
	container(
		b,
		"Storage Crate",
		Vector3.new(3, 2.4, 3),
		CFrame.new(8.8, 1.2, 1.5),
		rgb(120, 92, 60),
		M.WoodPlanks,
		"Garage",
		12,
		1.5
	)

	-- forecourt + canopy + pumps
	part(
		b,
		"Forecourt",
		Vector3.new(26, 0.4, 16),
		CFrame.new(0, -0.2, -W / 2 - 8),
		rgb(92, 92, 92),
		M.Concrete
	)
	part(b, "Canopy", Vector3.new(20, 0.8, 10), CFrame.new(0, 12, -W / 2 - 8), rgb(196, 192, 182), M.Concrete)
	part(
		b,
		"CanopyStripe",
		Vector3.new(20.2, 0.6, 10.2),
		CFrame.new(0, 11.4, -W / 2 - 8),
		rgb(150, 34, 30),
		M.SmoothPlastic
	)
	for _, x in { -8, 8 } do
		for _, z in { -W / 2 - 4, -W / 2 - 12 } do
			part(
				b,
				"CanopyPillar",
				Vector3.new(0.8, 11.6, 0.8),
				CFrame.new(x, 5.8, z),
				rgb(160, 158, 150),
				M.Concrete
			)
		end
	end
	for _, x in { -4, 4 } do
		part(
			b,
			"PumpIsland",
			Vector3.new(2.6, 0.5, 4),
			CFrame.new(x, 0.25, -W / 2 - 8),
			rgb(160, 158, 150),
			M.Concrete
		)
		local pump = part(
			b,
			"Fuel Pump",
			Vector3.new(1.8, 4.5, 1.2),
			CFrame.new(x, 2.75, -W / 2 - 8),
			rgb(160, 40, 34),
			M.SmoothPlastic
		)
		part(
			b,
			"PumpTop",
			Vector3.new(2, 0.6, 1.4),
			CFrame.new(x, 5.3, -W / 2 - 8),
			rgb(220, 218, 210),
			M.SmoothPlastic
		)
		part(
			b,
			"PumpScreen",
			Vector3.new(1.2, 0.8, 0.1),
			CFrame.new(x, 3.8, -W / 2 - 8.65),
			rgb(30, 40, 34),
			M.Glass
		)
		CollectionService:AddTag(pump, "FuelPump")
	end
	-- sign on a pole
	part(
		b,
		"SignPole",
		Vector3.new(0.6, 14, 0.6),
		CFrame.new(L / 2 + 2, 7, -W / 2 - 14),
		rgb(80, 80, 82),
		M.Metal
	)
	sign(
		b,
		"FUEL",
		Vector3.new(6, 3, 0.4),
		CFrame.new(L / 2 + 2, 14, -W / 2 - 14),
		rgb(150, 34, 30),
		rgb(240, 236, 226)
	)
end

-- 20 x 16, white, red cross
BUILDERS.Clinic = function(b)
	local L, W, H = 20, 16, 10
	local wallColor = rgb(210, 208, 200)
	floor(b, L, W, rgb(170, 172, 168), M.SmoothPlastic)
	wall(b, "X", -L / 2, L / 2, -W / 2 + T / 2, H, {
		{ at = 0, width = 5, bottom = 0, top = 8, kind = "door" },
		{ at = -6, width = 4, bottom = 3, top = 7, kind = "window" },
		{ at = 6, width = 4, bottom = 3, top = 7, kind = "window" },
	}, wallColor, M.Concrete)
	wall(b, "X", -L / 2, L / 2, W / 2 - T / 2, H, {
		{ at = 4, width = 4, bottom = 3, top = 7, kind = "window" },
	}, wallColor, M.Concrete)
	wall(b, "Z", -W / 2 + T, W / 2 - T, -L / 2 + T / 2, H, {
		{ at = 0, width = 4, bottom = 3, top = 7, kind = "window" },
	}, wallColor, M.Concrete)
	wall(b, "Z", -W / 2 + T, W / 2 - T, L / 2 - T / 2, H, {
		{ at = 2, width = 4.5, bottom = 0, top = 8, kind = "door" },
	}, wallColor, M.Concrete)
	flatRoof(b, L, W, H, rgb(150, 150, 146))
	-- red cross over the door
	part(
		b,
		"Cross",
		Vector3.new(2.6, 0.8, 0.3),
		CFrame.new(0, 9.2, -W / 2 - 0.1),
		rgb(170, 30, 30),
		M.SmoothPlastic
	)
	part(
		b,
		"Cross",
		Vector3.new(0.8, 2.6, 0.3),
		CFrame.new(0, 9.2, -W / 2 - 0.1),
		rgb(170, 30, 30),
		M.SmoothPlastic
	)

	for _, x in { -7, -3.6 } do
		container(
			b,
			"Medical Cabinet",
			Vector3.new(3, 6, 1.4),
			CFrame.new(x, 3, W / 2 - T - 0.7),
			rgb(200, 200, 196),
			M.Metal,
			"Medical",
			8,
			1
		)
	end
	container(
		b,
		"Supply Shelf",
		Vector3.new(5, 6, 1.6),
		CFrame.new(-L / 2 + T + 0.8, 3, -2) * CFrame.Angles(0, rad(90), 0),
		rgb(150, 150, 148),
		M.Metal,
		"Medical",
		12,
		1.2
	)
	for _, z in { -3, 3 } do
		bed(b, Vector3.new(4.5, 0, z), true)
	end
	table_(b, Vector3.new(4, 3, 2.4), Vector3.new(-4, 0, -4), rgb(150, 150, 146))
	lootSpot(b, Vector3.new(-4, 3.1, -4), "Medical")
end

-- 22 x 16, brick, office | armory
BUILDERS.SheriffOutpost = function(b)
	local L, W, H = 22, 16, 10
	local wallColor = rgb(124, 84, 70)
	floor(b, L, W, rgb(110, 108, 104), M.Concrete)
	wall(b, "X", -L / 2, L / 2, -W / 2 + T / 2, H, {
		{ at = -5, width = 5, bottom = 0, top = 8, kind = "door" },
		{ at = -9.5, width = 2.4, bottom = 3.5, top = 7, kind = "bars" },
		{ at = 1.5, width = 3, bottom = 3.5, top = 7, kind = "bars" },
		{ at = 7.5, width = 3, bottom = 3.5, top = 7, kind = "bars" },
	}, wallColor, M.Brick)
	wall(b, "X", -L / 2, L / 2, W / 2 - T / 2, H, {
		{ at = -6, width = 3, bottom = 3.5, top = 7, kind = "bars" },
	}, wallColor, M.Brick)
	wall(b, "Z", -W / 2 + T, W / 2 - T, -L / 2 + T / 2, H, {}, wallColor, M.Brick)
	wall(b, "Z", -W / 2 + T, W / 2 - T, L / 2 - T / 2, H, {
		{ at = 2, width = 2.4, bottom = 3.5, top = 7, kind = "bars" },
	}, wallColor, M.Brick)
	-- inner wall: office | armory
	wall(b, "Z", -W / 2 + T, W / 2 - T, 3, H, {
		{ at = -3.5, width = 4.5, bottom = 0, top = 8, kind = "door" },
	}, rgb(150, 146, 136), M.Concrete)
	flatRoof(b, L, W, H, rgb(96, 94, 90))
	sign(
		b,
		"SHERIFF",
		Vector3.new(9, 1.8, 0.4),
		CFrame.new(-5, 9, -W / 2 - 0.25),
		rgb(30, 34, 46),
		rgb(226, 196, 84)
	)

	-- office
	for _, x in { -7, -1.5 } do
		table_(b, Vector3.new(4.5, 3, 2.6), Vector3.new(x, 0, 3.5), rgb(96, 74, 54))
		lootSpot(b, Vector3.new(x, 3.1, 3.5), "Police")
	end
	container(
		b,
		"Filing Cabinet",
		Vector3.new(2, 4.5, 2),
		CFrame.new(-L / 2 + T + 1, 2.25, W / 2 - T - 1),
		rgb(84, 90, 84),
		M.Metal,
		"Police",
		8,
		1
	)
	-- armory
	for _, x in { 5.5, 8.5 } do
		container(
			b,
			"Weapon Locker",
			Vector3.new(2.6, 7, 1.6),
			CFrame.new(x, 3.5, W / 2 - T - 0.8),
			rgb(70, 76, 70),
			M.Metal,
			"Police",
			16,
			2
		)
	end
	container(
		b,
		"Evidence Box",
		Vector3.new(3, 2.4, 3),
		CFrame.new(8, 1.2, -4),
		rgb(110, 96, 70),
		M.Cardboard,
		"Police",
		10,
		1.5
	)
end

-- 20 x 16 metal shed with a big open door
BUILDERS.Garage = function(b)
	local L, W, H = 20, 16, 11
	local wallColor = rgb(118, 116, 108)
	floor(b, L, W, rgb(100, 98, 94), M.Concrete)
	wall(b, "X", -L / 2, L / 2, -W / 2 + T / 2, H, {
		{ at = -3, width = 10, bottom = 0, top = 9, kind = "gap" },
		{ at = 6.5, width = 4, bottom = 0, top = 8, kind = "door" },
	}, wallColor, M.DiamondPlate)
	wall(b, "X", -L / 2, L / 2, W / 2 - T / 2, H, {
		{ at = 0, width = 6, bottom = 4, top = 7, kind = "window" },
	}, wallColor, M.DiamondPlate)
	wall(b, "Z", -W / 2 + T, W / 2 - T, -L / 2 + T / 2, H, {}, wallColor, M.DiamondPlate)
	wall(b, "Z", -W / 2 + T, W / 2 - T, L / 2 - T / 2, H, {}, wallColor, M.DiamondPlate)
	gableRoof(b, L, W, H, 4, rgb(110, 70, 50), M.CorrodedMetal, wallColor, M.DiamondPlate)

	container(
		b,
		"Workbench",
		Vector3.new(8, 3.6, 2.6),
		CFrame.new(-4, 1.8, W / 2 - T - 1.3),
		rgb(110, 84, 56),
		M.WoodPlanks,
		"Garage",
		12,
		1.5
	)
	lootSpot(b, Vector3.new(-1.5, 3.7, W / 2 - T - 1.3), "Garage")
	container(
		b,
		"Tool Cabinet",
		Vector3.new(3, 6, 1.6),
		CFrame.new(L / 2 - T - 0.8, 3, 3) * CFrame.Angles(0, rad(90), 0),
		rgb(150, 40, 34),
		M.Metal,
		"Garage",
		10,
		1.2
	)
	for index, position in { Vector3.new(-8, 0, -3), Vector3.new(-7.6, 0, -0.6), Vector3.new(7, 0, -4.5) } do
		cylinder(
			b,
			"Drum",
			3,
			1,
			CFrame.new(position.X, 1.5, position.Z),
			if index == 3 then rgb(40, 70, 110) else rgb(120, 60, 40),
			M.CorrodedMetal
		)
	end
	lootSpot(b, Vector3.new(0, 0.1, 0), "Garage")
end

-- 30 x 22 two-storey house: living room + kitchen downstairs, stairs, 2 bedrooms + bathroom upstairs
BUILDERS.TwoStoryHouse = function(b)
	floor(b, 30, 22, rgb(124, 96, 70), M.WoodPlanks)
	wall(b, "X", -15.0, 15.0, -10.6, 12, {
		{ at = 2, width = 5, bottom = 0, top = 8, kind = "door" },
		{ at = -12.5, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = -5, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = 8, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = 12, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
	}, rgb(170, 160, 140), M.WoodPlanks)
	wall(b, "X", -15.0, 15.0, 10.6, 12, {
		{ at = -12.5, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = -3, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = 7, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = 12, width = 4, bottom = 0, top = 8, kind = "door" },
	}, rgb(170, 160, 140), M.WoodPlanks)
	wall(b, "Z", -10.2, 10.2, -14.6, 12, {
		{ at = -6, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = 5, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
	}, rgb(170, 160, 140), M.WoodPlanks)
	wall(b, "Z", -10.2, 10.2, 14.6, 12, {
		{ at = -5, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = 5, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
	}, rgb(170, 160, 140), M.WoodPlanks)
	wall(
		b,
		"X",
		-10,
		14.2,
		1,
		12,
		{ { at = 3, width = 5, bottom = 0, top = 8, kind = "door" } },
		rgb(186, 178, 160),
		M.WoodPlanks
	)
	part(b, "Stair", Vector3.new(3.6, 1.0, 1.4), CFrame.new(-12.4, 0.5, -8.3), rgb(118, 90, 64), M.WoodPlanks)
	part(b, "Stair", Vector3.new(3.6, 2.0, 1.4), CFrame.new(-12.4, 1.0, -6.9), rgb(118, 90, 64), M.WoodPlanks)
	part(b, "Stair", Vector3.new(3.6, 3.0, 1.4), CFrame.new(-12.4, 1.5, -5.5), rgb(118, 90, 64), M.WoodPlanks)
	part(b, "Stair", Vector3.new(3.6, 4.0, 1.4), CFrame.new(-12.4, 2.0, -4.1), rgb(118, 90, 64), M.WoodPlanks)
	part(b, "Stair", Vector3.new(3.6, 5.0, 1.4), CFrame.new(-12.4, 2.5, -2.7), rgb(118, 90, 64), M.WoodPlanks)
	part(b, "Stair", Vector3.new(3.6, 6.0, 1.4), CFrame.new(-12.4, 3.0, -1.3), rgb(118, 90, 64), M.WoodPlanks)
	part(b, "Stair", Vector3.new(3.6, 7.0, 1.4), CFrame.new(-12.4, 3.5, 0.1), rgb(118, 90, 64), M.WoodPlanks)
	part(b, "Stair", Vector3.new(3.6, 8.0, 1.4), CFrame.new(-12.4, 4.0, 1.5), rgb(118, 90, 64), M.WoodPlanks)
	part(b, "Stair", Vector3.new(3.6, 9.0, 1.4), CFrame.new(-12.4, 4.5, 2.9), rgb(118, 90, 64), M.WoodPlanks)
	part(b, "Stair", Vector3.new(3.6, 10.0, 1.4), CFrame.new(-12.4, 5.0, 4.3), rgb(118, 90, 64), M.WoodPlanks)
	part(b, "Stair", Vector3.new(3.6, 11.0, 1.4), CFrame.new(-12.4, 5.5, 5.7), rgb(118, 90, 64), M.WoodPlanks)
	part(b, "Stair", Vector3.new(3.6, 12.0, 1.4), CFrame.new(-12.4, 6.0, 7.1), rgb(118, 90, 64), M.WoodPlanks)
	part(b, "Floor2", Vector3.new(25.4, 0.6, 22), CFrame.new(2.3, 12, 0), rgb(124, 96, 70), M.WoodPlanks)
	part(b, "Floor2", Vector3.new(4.4, 0.6, 6), CFrame.new(-12.8, 12, -8), rgb(124, 96, 70), M.WoodPlanks)
	part(b, "Floor2", Vector3.new(4.4, 0.6, 2.8), CFrame.new(-12.8, 12, 9.6), rgb(124, 96, 70), M.WoodPlanks)
	part(b, "Railing", Vector3.new(0.25, 3, 13.2), CFrame.new(-10.5, 13.8, 1.6), rgb(118, 90, 64), M.Wood)
	part(b, "Railing", Vector3.new(4.4, 3, 0.25), CFrame.new(-12.8, 13.8, -5), rgb(118, 90, 64), M.Wood)
	wall(b, "X", -15.0, 15.0, -10.6, 11, {
		{ at = -12.5, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = -4, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = 4, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = 11, width = 3, bottom = 4.5, top = 7.5, kind = "window" },
	}, rgb(170, 160, 140), M.WoodPlanks, 12.3)
	wall(b, "X", -15.0, 15.0, 10.6, 11, {
		{ at = -6, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = 9, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
	}, rgb(170, 160, 140), M.WoodPlanks, 12.3)
	wall(
		b,
		"Z",
		-10.2,
		10.2,
		-14.6,
		11,
		{ { at = 0, width = 4, bottom = 3.5, top = 7.5, kind = "window" } },
		rgb(170, 160, 140),
		M.WoodPlanks,
		12.3
	)
	wall(b, "Z", -10.2, 10.2, 14.6, 11, {
		{ at = -5, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
		{ at = 6, width = 4, bottom = 3.5, top = 7.5, kind = "window" },
	}, rgb(170, 160, 140), M.WoodPlanks, 12.3)
	wall(b, "X", -10, 14.2, 1, 11, {
		{ at = -4, width = 4.5, bottom = 0, top = 8, kind = "door" },
		{ at = 9, width = 3.5, bottom = 0, top = 8, kind = "door" },
	}, rgb(200, 194, 180), M.WoodPlanks, 12.3)
	wall(b, "Z", -10.2, 1, 7, 11, {}, rgb(200, 194, 180), M.WoodPlanks, 12.3)
	wall(
		b,
		"Z",
		1,
		10.2,
		4,
		11,
		{ { at = 5, width = 4.5, bottom = 0, top = 8, kind = "door" } },
		rgb(200, 194, 180),
		M.WoodPlanks,
		12.3
	)
	gableRoof(b, 30, 22, 23.3, 7, rgb(70, 56, 50), M.Slate, rgb(170, 160, 140), M.WoodPlanks)
	part(b, "Chimney", Vector3.new(2.6, 33, 2.6), CFrame.new(16.3, 16.5, 3), rgb(118, 70, 56), M.Brick)
	part(b, "ChimneyTop", Vector3.new(3.0, 0.6, 3.0), CFrame.new(16.3, 33.3, 3), rgb(90, 60, 50), M.Brick)
	part(b, "Gutter", Vector3.new(32, 0.35, 0.35), CFrame.new(0, 23.2, -11.9), rgb(120, 120, 116), M.Metal)
	part(b, "Gutter", Vector3.new(32, 0.35, 0.35), CFrame.new(0, 23.2, 11.9), rgb(120, 120, 116), M.Metal)
	part(
		b,
		"Downspout",
		Vector3.new(0.3, 23.3, 0.3),
		CFrame.new(15.6, 11.65, -11.9),
		rgb(120, 120, 116),
		M.Metal
	)
	part(b, "Porch", Vector3.new(16, 0.5, 5), CFrame.new(2, -0.25, -13.5), rgb(112, 88, 64), M.WoodPlanks)
	part(b, "Step", Vector3.new(6, 0.5, 1), CFrame.new(2, -0.75, -16.6), rgb(112, 88, 64), M.WoodPlanks)
	part(b, "Step", Vector3.new(6, 0.5, 1), CFrame.new(2, -1.25, -17.6), rgb(112, 88, 64), M.WoodPlanks)
	part(b, "PorchPost", Vector3.new(0.5, 9, 0.5), CFrame.new(-5.6, 4.5, -15.6), rgb(196, 190, 176), M.Wood)
	part(b, "PorchPost", Vector3.new(0.5, 9, 0.5), CFrame.new(9.6, 4.5, -15.6), rgb(196, 190, 176), M.Wood)
	part(b, "PorchRoof", Vector3.new(17, 0.4, 5.6), CFrame.new(2, 9.2, -13.6), rgb(70, 56, 50), M.Slate)
	part(b, "PorchRail", Vector3.new(5, 0.25, 0.25), CFrame.new(-3.5, 2.6, -15.8), rgb(196, 190, 176), M.Wood)
	part(
		b,
		"Baluster",
		Vector3.new(0.18, 2.4, 0.18),
		CFrame.new(-6.0, 1.3, -15.8),
		rgb(196, 190, 176),
		M.Wood
	)
	part(
		b,
		"Baluster",
		Vector3.new(0.18, 2.4, 0.18),
		CFrame.new(-5.0, 1.3, -15.8),
		rgb(196, 190, 176),
		M.Wood
	)
	part(
		b,
		"Baluster",
		Vector3.new(0.18, 2.4, 0.18),
		CFrame.new(-4.0, 1.3, -15.8),
		rgb(196, 190, 176),
		M.Wood
	)
	part(
		b,
		"Baluster",
		Vector3.new(0.18, 2.4, 0.18),
		CFrame.new(-3.0, 1.3, -15.8),
		rgb(196, 190, 176),
		M.Wood
	)
	part(
		b,
		"Baluster",
		Vector3.new(0.18, 2.4, 0.18),
		CFrame.new(-2.0, 1.3, -15.8),
		rgb(196, 190, 176),
		M.Wood
	)
	part(
		b,
		"Baluster",
		Vector3.new(0.18, 2.4, 0.18),
		CFrame.new(-1.0, 1.3, -15.8),
		rgb(196, 190, 176),
		M.Wood
	)
	part(b, "PorchRail", Vector3.new(5, 0.25, 0.25), CFrame.new(7.5, 2.6, -15.8), rgb(196, 190, 176), M.Wood)
	part(b, "Baluster", Vector3.new(0.18, 2.4, 0.18), CFrame.new(5.0, 1.3, -15.8), rgb(196, 190, 176), M.Wood)
	part(b, "Baluster", Vector3.new(0.18, 2.4, 0.18), CFrame.new(6.0, 1.3, -15.8), rgb(196, 190, 176), M.Wood)
	part(b, "Baluster", Vector3.new(0.18, 2.4, 0.18), CFrame.new(7.0, 1.3, -15.8), rgb(196, 190, 176), M.Wood)
	part(b, "Baluster", Vector3.new(0.18, 2.4, 0.18), CFrame.new(8.0, 1.3, -15.8), rgb(196, 190, 176), M.Wood)
	part(b, "Baluster", Vector3.new(0.18, 2.4, 0.18), CFrame.new(9.0, 1.3, -15.8), rgb(196, 190, 176), M.Wood)
	part(
		b,
		"Baluster",
		Vector3.new(0.18, 2.4, 0.18),
		CFrame.new(10.0, 1.3, -15.8),
		rgb(196, 190, 176),
		M.Wood
	)
	part(b, "Rug", Vector3.new(9, 0.06, 6), CFrame.new(2, 0.03, -5.5), rgb(110, 50, 40), M.Fabric)
	part(b, "Sofa", Vector3.new(7, 2.2, 2.6), CFrame.new(2, 1.1, -1.2), rgb(78, 70, 60), M.Fabric)
	part(b, "SofaBack", Vector3.new(7, 1.8, 0.7), CFrame.new(2, 2.9, -0.2), rgb(78, 70, 60), M.Fabric)
	part(b, "Armchair", Vector3.new(2.8, 2.2, 2.6), CFrame.new(-6, 1.1, -5), rgb(96, 74, 56), M.Fabric)
	part(b, "CoffeeTable", Vector3.new(4, 1.4, 2), CFrame.new(2, 0.7, -5.2), rgb(96, 72, 52), M.Wood)
	lootSpot(b, Vector3.new(2, 1.5, -5.2), "Residential")
	part(b, "TVStand", Vector3.new(5, 2, 1.6), CFrame.new(2, 1, -9.3), rgb(70, 54, 40), M.Wood)
	part(b, "TV", Vector3.new(4, 2.4, 0.3), CFrame.new(2, 3.3, -9.3), rgb(20, 20, 22), M.SmoothPlastic)
	container(
		b,
		"Bookshelf",
		Vector3.new(4, 7, 1.4),
		CFrame.new(12.5, 3.5, -3),
		rgb(96, 72, 52),
		M.Wood,
		"Residential",
		10,
		1.0
	)
	part(b, "FloorLamp", Vector3.new(0.6, 6, 0.6), CFrame.new(-8.5, 3, -9), rgb(60, 60, 60), M.Metal)
	part(b, "LampShade", Vector3.new(1.6, 1.2, 1.6), CFrame.new(-8.5, 6.4, -9), rgb(210, 200, 170), M.Fabric)
	part(b, "Counter", Vector3.new(8, 3.4, 2.4), CFrame.new(0, 1.7, 9.0), rgb(186, 180, 166), M.SmoothPlastic)
	part(b, "Countertop", Vector3.new(8.2, 0.2, 2.6), CFrame.new(0, 3.5, 9.0), rgb(60, 56, 52), M.Slate)
	part(b, "Sink", Vector3.new(2, 0.3, 1.4), CFrame.new(1, 3.5, 9.0), rgb(150, 150, 150), M.Metal)
	part(b, "Stove", Vector3.new(2.6, 3.6, 2.4), CFrame.new(5.6, 1.8, 9.0), rgb(40, 40, 42), M.Metal)
	container(
		b,
		"Kitchen Cabinet",
		Vector3.new(5, 2.4, 1.2),
		CFrame.new(0, 7, 9.6),
		rgb(150, 128, 100),
		M.Wood,
		"Kitchen",
		8,
		0.8
	)
	container(
		b,
		"Fridge",
		Vector3.new(3, 7, 2.6),
		CFrame.new(-8.2, 3.5, 8.9),
		rgb(200, 198, 190),
		M.SmoothPlastic,
		"Kitchen",
		8,
		0.8
	)
	table_(b, Vector3.new(6, 3, 3.5), Vector3.new(4, 0, 5), rgb(116, 88, 62))
	part(b, "Chair", Vector3.new(1.6, 1.6, 1.6), CFrame.new(0.4, 0.8, 5), rgb(90, 66, 46), M.Wood)
	part(b, "ChairBack", Vector3.new(0.25, 2.2, 1.6), CFrame.new(-0.3, 2.7, 5), rgb(90, 66, 46), M.Wood)
	part(b, "Chair", Vector3.new(1.6, 1.6, 1.6), CFrame.new(7.6, 0.8, 5), rgb(90, 66, 46), M.Wood)
	part(b, "ChairBack", Vector3.new(0.25, 2.2, 1.6), CFrame.new(8.3, 2.7, 5), rgb(90, 66, 46), M.Wood)
	part(b, "Chair", Vector3.new(1.6, 1.6, 1.6), CFrame.new(3, 0.8, 7.5), rgb(90, 66, 46), M.Wood)
	part(b, "ChairBack", Vector3.new(1.6, 2.2, 0.25), CFrame.new(3, 2.7, 8.2), rgb(90, 66, 46), M.Wood)
	part(b, "Chair", Vector3.new(1.6, 1.6, 1.6), CFrame.new(5, 0.8, 2.5), rgb(90, 66, 46), M.Wood)
	part(b, "ChairBack", Vector3.new(1.6, 2.2, 0.25), CFrame.new(5, 2.7, 1.8), rgb(90, 66, 46), M.Wood)
	lootSpot(b, Vector3.new(4, 3.1, 5), "Kitchen")
	part(b, "Bed", Vector3.new(6, 1.4, 7.5), CFrame.new(-2, 13.0, -6.6), rgb(80, 64, 50), M.Wood)
	part(b, "Mattress", Vector3.new(5.6, 0.7, 7.1), CFrame.new(-2, 14.05, -6.6), rgb(170, 164, 150), M.Fabric)
	part(b, "Pillow", Vector3.new(4.6, 0.5, 1.2), CFrame.new(-2, 14.6, -9.4), rgb(220, 216, 206), M.Fabric)
	part(b, "Headboard", Vector3.new(6, 3.5, 0.4), CFrame.new(-2, 14.05, -10.2), rgb(80, 64, 50), M.Wood)
	part(b, "Nightstand", Vector3.new(1.8, 2, 1.8), CFrame.new(2.2, 13.3, -9.4), rgb(96, 72, 52), M.Wood)
	lootSpot(b, Vector3.new(2.2, 14.4, -9.4), "Residential")
	container(
		b,
		"Wardrobe",
		Vector3.new(4.5, 7.5, 2),
		CFrame.new(-7, 16.05, -1),
		rgb(98, 74, 54),
		M.Wood,
		"Residential",
		12,
		1.2
	)
	container(
		b,
		"Dresser",
		Vector3.new(4, 3, 1.8),
		CFrame.new(4.5, 13.8, -1),
		rgb(112, 86, 62),
		M.Wood,
		"Residential",
		8,
		0.8
	)
	part(b, "Bathtub", Vector3.new(3, 2, 6), CFrame.new(13, 13.3, -7.1), rgb(220, 220, 216), M.SmoothPlastic)
	part(
		b,
		"Toilet",
		Vector3.new(1.4, 1.8, 2),
		CFrame.new(9, 13.2, -9.6),
		rgb(220, 220, 216),
		M.SmoothPlastic
	)
	container(
		b,
		"Bathroom Cabinet",
		Vector3.new(2.6, 3, 1),
		CFrame.new(11, 17.3, -9.7),
		rgb(210, 206, 196),
		M.SmoothPlastic,
		"Medical",
		6,
		0.8
	)
	part(b, "Bed", Vector3.new(4, 1.4, 7), CFrame.new(9.5, 13.0, 6.6), rgb(80, 64, 50), M.Wood)
	part(b, "Mattress", Vector3.new(3.6, 0.7, 6.6), CFrame.new(9.5, 14.05, 6.6), rgb(140, 150, 170), M.Fabric)
	part(b, "Desk", Vector3.new(3, 3, 2.2), CFrame.new(5.8, 13.8, 9.0), rgb(96, 72, 52), M.Wood)
	lootSpot(b, Vector3.new(5.8, 15.4, 9.0), "Residential")
	container(
		b,
		"Closet",
		Vector3.new(4, 7.5, 2),
		CFrame.new(13.2, 16.05, 3.4) * CFrame.Angles(rad(0), rad(90), rad(0)),
		rgb(98, 74, 54),
		M.Wood,
		"Residential",
		12,
		1.2
	)
	container(
		b,
		"Hall Bookshelf",
		Vector3.new(1.4, 7, 4),
		CFrame.new(3, 15.8, 6),
		rgb(96, 72, 52),
		M.Wood,
		"Residential",
		8,
		1.0
	)
	part(b, "HallRug", Vector3.new(6, 0.06, 3), CFrame.new(-4, 12.33, 5), rgb(90, 60, 50), M.Fabric)
end

-- 44 x 30 prison block: guard office + armory | hall with 10 barred cells
BUILDERS.CellBlock = function(b)
	local L, W, H = 44, 30, 12
	local concrete = rgb(150, 148, 140)
	local inner = rgb(176, 172, 160)
	floor(b, L, W, rgb(118, 116, 110), M.Concrete)
	-- outer walls: only small barred windows up high
	local high = function(at: number): Opening
		return { at = at, width = 3, bottom = 8, top = 10.5, kind = "bars" }
	end
	wall(b, "X", -L / 2, L / 2, -W / 2 + T / 2, H, {
		{ at = -16, width = 5, bottom = 0, top = 8, kind = "door" },
		high(-1),
		high(11),
	}, concrete, M.Concrete)
	wall(b, "X", -L / 2, L / 2, W / 2 - T / 2, H, { high(-16), high(-1), high(11) }, concrete, M.Concrete)
	wall(b, "Z", -W / 2 + T, W / 2 - T, -L / 2 + T / 2, H, {}, concrete, M.Concrete)
	wall(b, "Z", -W / 2 + T, W / 2 - T, L / 2 - T / 2, H, {
		{ at = 0, width = 5, bottom = 0, top = 8, kind = "door" }, -- yard door
	}, concrete, M.Concrete)
	flatRoof(b, L, W, H, rgb(110, 108, 102))

	-- office (front) | armory (back), then the cell hall
	wall(b, "Z", -W / 2 + T, W / 2 - T, -10, H, {
		{ at = -4, width = 4.5, bottom = 0, top = 8, kind = "door" },
	}, inner, M.Concrete)
	wall(b, "X", -L / 2 + T, -10, 0, H, {
		{ at = -16, width = 3, bottom = 0, top = 8, kind = "bars" },
		{ at = -12.5, width = 2.6, bottom = 0, top = 8, kind = "door" },
	}, inner, M.Concrete)
	table_(b, Vector3.new(4.5, 3, 2.4), Vector3.new(-17, 0, -7), rgb(96, 74, 54))
	lootSpot(b, Vector3.new(-17, 3.1, -7), "Police")
	container(
		b,
		"Guard Locker",
		Vector3.new(2.4, 7, 1.6),
		CFrame.new(-21 + T, 3.5, -11) * CFrame.Angles(0, rad(90), 0),
		rgb(70, 76, 70),
		M.Metal,
		"Police",
		12,
		1.5
	)
	-- the armory: the best loot in the county
	container(
		b,
		"Armory Gun Rack",
		Vector3.new(6, 6, 1.4),
		CFrame.new(-16, 3, W / 2 - T - 0.7),
		rgb(52, 56, 52),
		M.Metal,
		"HighTier",
		30,
		3
	)
	container(
		b,
		"Ammo Crate",
		Vector3.new(3, 2, 2.4),
		CFrame.new(-19.5, 1, 4),
		rgb(64, 70, 52),
		M.Metal,
		"HighTier",
		20,
		2
	)
	container(
		b,
		"Weapon Locker",
		Vector3.new(2.6, 7, 1.6),
		CFrame.new(-12.4, 3.5, W / 2 - T - 0.8),
		rgb(70, 76, 70),
		M.Metal,
		"Police",
		16,
		2
	)

	-- cells: 5 along the back, 5 along the front, a corridor between
	for _, side in { 1, -1 } do
		local front = side * 9 -- the barred cell fronts
		local back = side * (W / 2 - T)
		local openings: { Opening } = {}
		for cell = 0, 4 do
			local center = -7 + cell * 6
			table.insert(openings, { at = center - 1, width = 3.4, bottom = 0, top = 8, kind = "bars" })
			table.insert(openings, { at = center + 2, width = 2, bottom = 0, top = 8, kind = "gap" })
			-- a bunk with something hidden in it
			local bunkZ = (front + back) / 2 + side * 1.2
			container(
				b,
				"Bunk",
				Vector3.new(4.4, 1.6, 2.4),
				CFrame.new(center, 0.8, bunkZ),
				rgb(80, 82, 78),
				M.Metal,
				"Prison",
				6,
				1.2
			)
			part(
				b,
				"Mattress",
				Vector3.new(4.2, 0.4, 2.2),
				CFrame.new(center, 1.8, bunkZ),
				rgb(140, 130, 110),
				M.Fabric
			)
		end
		wall(b, "X", -10, L / 2 - T, front, 9, openings, rgb(60, 62, 60), M.Metal)
		for cell = 0, 5 do
			local x = -10 + cell * 6
			if cell > 0 then
				wall(b, "Z", math.min(front, back), math.max(front, back), x, 9, {}, inner, M.Concrete)
			end
		end
	end
	lootSpot(b, Vector3.new(6, 0.1, 0), "Prison")
end

-- sandbags, a tent and crates on a concrete pad
BUILDERS.MilitaryCheckpoint = function(b)
	local L, W = 24, 20
	part(b, "Pad", Vector3.new(L, 0.4, W), CFrame.new(0, -0.2, 0), rgb(110, 108, 100), M.Concrete)
	part(b, "Foundation", Vector3.new(L, 5, W), CFrame.new(0, -2.9, 0), rgb(96, 94, 90), M.Concrete)
	local sand = rgb(150, 136, 100)
	local function sandbags(from: Vector3, to: Vector3, rows: number)
		local direction = (to - from)
		local length = direction.Magnitude
		local count = math.max(1, math.floor(length / 2))
		for row = 0, rows - 1 do
			for index = 0, count - 1 do
				local shift = if row % 2 == 1 then 0.5 else 0
				local t = math.clamp((index + 0.5 + shift) / count, 0, 1)
				local position = from + direction * t
				part(
					b,
					"Sandbag",
					Vector3.new(1.9, 0.9, 1.1),
					CFrame.lookAt(position, position + direction)
						* CFrame.new(0, 0.45 + row * 0.9, 0)
						* CFrame.Angles(0, rad(90), 0),
					sand,
					M.Fabric
				)
			end
		end
	end
	sandbags(Vector3.new(-11, 0, -9), Vector3.new(-3, 0, -9), 3)
	sandbags(Vector3.new(3, 0, -9), Vector3.new(11, 0, -9), 3)
	sandbags(Vector3.new(-11, 0, -8), Vector3.new(-11, 0, 4), 3)
	sandbags(Vector3.new(11, 0, -8), Vector3.new(11, 0, 4), 3)

	-- barrier arm across the gap
	part(b, "BarrierPost", Vector3.new(0.8, 3.4, 0.8), CFrame.new(-2.6, 1.7, -9), rgb(80, 80, 82), M.Metal)
	part(
		b,
		"BarrierArm",
		Vector3.new(6, 0.4, 0.4),
		CFrame.new(0.4, 3.2, -9),
		rgb(210, 200, 60),
		M.SmoothPlastic
	)

	-- tent: two wedges like a roof, open at the front
	local olive = rgb(84, 92, 62)
	part(b, "Tent", Vector3.new(8, 5, 3.5), CFrame.new(-4, 2.5, 6 - 1.75), olive, M.Fabric, "WedgePart")
	part(
		b,
		"Tent",
		Vector3.new(8, 5, 3.5),
		CFrame.new(-4, 2.5, 6 + 1.75) * CFrame.Angles(0, rad(180), 0),
		olive,
		M.Fabric,
		"WedgePart"
	)
	-- the wedges are solid: hollow inside would need more parts, so the crates sit beside the tent
	container(
		b,
		"Military Crate",
		Vector3.new(4, 2, 2.4),
		CFrame.new(5, 1, 6),
		rgb(64, 70, 52),
		M.Metal,
		"Military",
		20,
		1.5
	)
	container(
		b,
		"Military Crate",
		Vector3.new(4, 2, 2.4),
		CFrame.new(5.4, 3, 6) * CFrame.Angles(0, rad(8), 0),
		rgb(64, 70, 52),
		M.Metal,
		"Military",
		20,
		1.5
	)
	container(
		b,
		"Ammo Box",
		Vector3.new(1.6, 1.2, 1),
		CFrame.new(8.5, 0.6, 3),
		rgb(70, 76, 54),
		M.Metal,
		"Military",
		6,
		0.8
	)
	table_(b, Vector3.new(4, 3, 2.4), Vector3.new(-7, 0, -3), rgb(90, 84, 66))
	lootSpot(b, Vector3.new(-7, 3.1, -3), "Military")

	-- floodlight pole
	part(b, "LightPole", Vector3.new(0.5, 10, 0.5), CFrame.new(9, 5, 8), rgb(70, 70, 72), M.Metal)
	part(b, "Floodlight", Vector3.new(1.6, 1, 1), CFrame.new(9, 10, 7.6), rgb(210, 206, 180), M.SmoothPlastic)
end

-- How much flat ground each building needs (for placing + clearing terrain).
BuildingFactory.Footprints = {
	Farmhouse = Vector2.new(28, 26),
	GasStation = Vector2.new(30, 38),
	Clinic = Vector2.new(22, 18),
	SheriffOutpost = Vector2.new(24, 18),
	Garage = Vector2.new(22, 18),
	MilitaryCheckpoint = Vector2.new(24, 20),
	CellBlock = Vector2.new(46, 32),
	TwoStoryHouse = Vector2.new(34, 36),
}
-- The gas station's forecourt sticks out in front: its footprint centre is shifted.
BuildingFactory.FootprintOffset = {
	GasStation = Vector3.new(0, 0, -8),
	TwoStoryHouse = Vector3.new(0, 0, -3),
}

function BuildingFactory.types(): { string }
	local list = {}
	for name in BUILDERS do
		table.insert(list, name)
	end
	table.sort(list)
	return list
end

-- Builds `buildingType` with its floor centre at `origin` (front facing origin's -Z).
-- Detail pass over the finished building (owner's reference: real-looking kitchens and shelves):
-- stoves get burners + oven window + knobs, fridges a handle and freezer line, counters doors and
-- handles, sinks a tap, every bookshelf rows of books, one microwave per kitchen counter top.
local BOOK_COLORS = {
	rgb(120, 40, 34),
	rgb(40, 60, 100),
	rgb(60, 90, 60),
	rgb(150, 120, 70),
	rgb(70, 50, 40),
	rgb(170, 160, 140),
}
local function decorate(b: Builder)
	local function add(
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		material: Enum.Material
	): BasePart
		local p = part(b, name, size, cf, color, material)
		p.CanCollide = false
		return p
	end
	local microwaveDone = false
	for _, item in b.model:GetDescendants() do
		if not item:IsA("BasePart") then
			continue
		end
		-- in the building's own space (part() puts things relative to the building's origin)
		local cf, size = b.origin:Inverse() * item.CFrame, item.Size
		local name = item.Name
		-- the long horizontal axis of the piece (X or Z in its own space)
		local alongX = size.X >= size.Z
		local function across(offset: number): CFrame -- a point on the front / back face
			return if alongX then cf * CFrame.new(0, 0, offset) else cf * CFrame.new(offset, 0, 0)
		end
		local function leg(x: number, z: number, height: number, thick: number, color: Color3)
			add(
				"Leg",
				Vector3.new(thick, height, thick),
				cf * CFrame.new(x, -size.Y / 2 + height / 2, z),
				color,
				M.Wood
			)
		end
		local darker = item.Color:Lerp(Color3.new(0, 0, 0), 0.2)
		if name == "Chair" then
			-- the block becomes a seat on four legs
			local seatY = size.Y / 2 - 0.12
			item.Size = Vector3.new(size.X, 0.24, size.Z)
			item.CFrame = b.origin * cf * CFrame.new(0, seatY, 0)
			for _, o in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				leg(o[1] * (size.X / 2 - 0.12), o[2] * (size.Z / 2 - 0.12), size.Y - 0.24, 0.18, darker)
			end
		elseif name == "Sofa" or name == "Armchair" then
			-- seat cushions + arm rests
			local long = if alongX then size.X else size.Z
			local cushions = if name == "Sofa" then 3 else 1
			for i = 1, cushions do
				local at = -long / 2 + 0.4 + (long - 0.8) * (i - 0.5) / cushions
				local offset = if alongX
					then CFrame.new(at, size.Y / 2 + 0.15, 0)
					else CFrame.new(0, size.Y / 2 + 0.15, at)
				add(
					"Cushion",
					if alongX
						then Vector3.new((long - 0.8) / cushions - 0.08, 0.3, size.Z * 0.9)
						else Vector3.new(size.X * 0.9, 0.3, (long - 0.8) / cushions - 0.08),
					cf * offset,
					item.Color:Lerp(Color3.new(1, 1, 1), 0.06),
					M.Fabric
				)
			end
			for _, sideSign in { -1, 1 } do
				local offset = if alongX
					then CFrame.new(sideSign * (long / 2 - 0.2), size.Y / 2 + 0.45, 0)
					else CFrame.new(0, size.Y / 2 + 0.45, sideSign * (long / 2 - 0.2))
				add(
					"ArmRest",
					if alongX then Vector3.new(0.4, 0.9, size.Z) else Vector3.new(size.X, 0.9, 0.4),
					cf * offset,
					darker,
					M.Fabric
				)
			end
		elseif name == "Mattress" then
			-- blanket over most of it + a pillow at one end
			local long = if alongX then size.X else size.Z
			add(
				"Blanket",
				if alongX
					then Vector3.new(long * 0.68, 0.12, size.Z + 0.1)
					else Vector3.new(size.X + 0.1, 0.12, long * 0.68),
				cf
					* (
						if alongX
							then CFrame.new(long * 0.16, size.Y / 2, 0)
							else CFrame.new(0, size.Y / 2, long * 0.16)
					),
				Color3.fromRGB(70, 84, 110):Lerp(Color3.fromRGB(110, 60, 50), b.rng:NextNumber()),
				M.Fabric
			)
			add(
				"Pillow",
				if alongX then Vector3.new(1.0, 0.35, size.Z * 0.7) else Vector3.new(size.X * 0.7, 0.35, 1.0),
				cf
					* (
						if alongX
							then CFrame.new(-long / 2 + 0.7, size.Y / 2 + 0.15, 0)
							else CFrame.new(0, size.Y / 2 + 0.15, -long / 2 + 0.7)
					),
				Color3.fromRGB(226, 222, 210),
				M.Fabric
			)
		elseif name == "TV" then
			for _, sideSign in { -1, 1 } do
				local face = if alongX then size.Z / 2 else size.X / 2
				add(
					"Screen",
					if alongX
						then Vector3.new(size.X - 0.3, size.Y - 0.3, 0.04)
						else Vector3.new(0.04, size.Y - 0.3, size.Z - 0.3),
					across(sideSign * (face + 0.01)),
					Color3.fromRGB(8, 10, 14),
					M.Glass
				)
			end
		elseif
			string.find(name, "Dresser")
			or name == "Nightstand"
			or string.find(name, "Filing")
			or name == "Desk"
		then
			-- drawers with handles on both faces
			local rows = if name == "Desk" then 2 else 3
			local long = if alongX then size.X else size.Z
			for sideSign = -1, 1, 2 do
				local face = if alongX then size.Z / 2 else size.X / 2
				for row = 1, rows do
					local y = -size.Y / 2 + size.Y * (row - 0.5) / rows
					local spot = across(sideSign * (face + 0.03)) * CFrame.new(0, y, 0)
					add(
						"Drawer",
						if alongX
							then Vector3.new(long - 0.25, size.Y / rows - 0.14, 0.05)
							else Vector3.new(0.05, size.Y / rows - 0.14, long - 0.25),
						spot,
						item.Color:Lerp(Color3.new(1, 1, 1), 0.1),
						item.Material
					)
					add(
						"Pull",
						if alongX then Vector3.new(0.5, 0.1, 0.1) else Vector3.new(0.1, 0.1, 0.5),
						spot
							* (
								if alongX
									then CFrame.new(0, 0, sideSign * 0.06)
									else CFrame.new(sideSign * 0.06, 0, 0)
							),
						Color3.fromRGB(170, 160, 130),
						M.Metal
					)
				end
			end
		elseif string.find(name, "Crate") then
			-- wooden / military crate: frame boards around every face + stencil band
			for _, dy in { -1, 1 } do
				add(
					"CrateBand",
					Vector3.new(size.X + 0.08, 0.22, size.Z + 0.08),
					cf * CFrame.new(0, dy * (size.Y / 2 - 0.15), 0),
					darker,
					item.Material
				)
			end
			for _, o in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				add(
					"CratePost",
					Vector3.new(0.22, size.Y, 0.22),
					cf * CFrame.new(o[1] * (size.X / 2 - 0.07), 0, o[2] * (size.Z / 2 - 0.07)),
					darker,
					item.Material
				)
			end
			add(
				"Stencil",
				Vector3.new(size.X * 0.5, size.Y * 0.18, size.Z + 0.1),
				cf,
				Color3.fromRGB(200, 196, 170),
				M.SmoothPlastic
			)
		elseif string.find(name, "Locker") then
			-- metal locker: vents at the top, a handle, door seam
			for sideSign = -1, 1, 2 do
				local face = if alongX then size.Z / 2 else size.X / 2
				for v = 1, 3 do
					add(
						"Vent",
						if alongX
							then Vector3.new(size.X * 0.6, 0.06, 0.04)
							else Vector3.new(0.04, 0.06, size.Z * 0.6),
						across(sideSign * (face + 0.01)) * CFrame.new(0, size.Y / 2 - 0.4 - v * 0.2, 0),
						Color3.fromRGB(20, 20, 20),
						M.Metal
					)
				end
				add(
					"LockerHandle",
					Vector3.new(0.12, 0.5, 0.12),
					across(sideSign * (face + 0.07))
						* (if alongX then CFrame.new(size.X * 0.3, 0, 0) else CFrame.new(0, 0, size.Z * 0.3)),
					Color3.fromRGB(150, 150, 150),
					M.Metal
				)
			end
		elseif name == "Bathtub" then
			add(
				"TubWater",
				Vector3.new(size.X - 0.5, 0.05, size.Z - 0.5),
				cf * CFrame.new(0, size.Y / 2 + 0.01, 0),
				Color3.fromRGB(236, 236, 232),
				M.SmoothPlastic
			)
			add(
				"TubTap",
				Vector3.new(0.15, 0.5, 0.15),
				cf
					* (
						if alongX
							then CFrame.new(size.X / 2 - 0.3, size.Y / 2 + 0.25, 0)
							else CFrame.new(0, size.Y / 2 + 0.25, size.Z / 2 - 0.3)
					),
				Color3.fromRGB(170, 170, 174),
				M.Metal
			)
		end
		if name == "Stove" then
			for _, o in { { -0.55, -0.5 }, { 0.55, -0.5 }, { -0.55, 0.5 }, { 0.55, 0.5 } } do
				local burner = add(
					"Burner",
					Vector3.new(0.08, 0.7, 0.7),
					cf
						* CFrame.new(o[1] * size.X / 2, size.Y / 2 + 0.03, o[2] * size.Z / 2)
						* CFrame.Angles(0, 0, math.rad(90)),
					rgb(20, 20, 20),
					M.Metal
				)
				burner.Shape = Enum.PartType.Cylinder
			end
			for _, sideSign in { -1, 1 } do
				local face = if alongX then size.Z / 2 else size.X / 2
				add(
					"OvenWindow",
					if alongX
						then Vector3.new(size.X * 0.6, size.Y * 0.3, 0.05)
						else Vector3.new(0.05, size.Y * 0.3, size.Z * 0.6),
					across(sideSign * (face + 0.02)) * CFrame.new(0, -size.Y * 0.1, 0),
					rgb(10, 10, 12),
					M.Glass
				)
				add(
					"OvenHandle",
					if alongX
						then Vector3.new(size.X * 0.7, 0.12, 0.12)
						else Vector3.new(0.12, 0.12, size.Z * 0.7),
					across(sideSign * (face + 0.1)) * CFrame.new(0, size.Y * 0.12, 0),
					rgb(170, 170, 170),
					M.Metal
				)
			end
		elseif name == "Fridge" then
			for _, sideSign in { -1, 1 } do
				local face = if alongX then size.Z / 2 else size.X / 2
				add(
					"FreezerLine",
					if alongX then Vector3.new(size.X, 0.06, 0.04) else Vector3.new(0.04, 0.06, size.Z),
					across(sideSign * (face + 0.01)) * CFrame.new(0, size.Y * 0.2, 0),
					rgb(120, 120, 116),
					M.SmoothPlastic
				)
				add(
					"FridgeHandle",
					Vector3.new(0.12, size.Y * 0.35, 0.12),
					across(sideSign * (face + 0.1))
						* (
							if alongX
								then CFrame.new(size.X * 0.38, -size.Y * 0.1, 0)
								else CFrame.new(0, -size.Y * 0.1, size.Z * 0.38)
						),
					rgb(150, 150, 150),
					M.Metal
				)
			end
		elseif name == "Counter" or name == "Kitchen Cabinet" then
			local long = if alongX then size.X else size.Z
			local doors = math.max(1, math.floor(long / 2))
			for sideSign = -1, 1, 2 do
				local face = if alongX then size.Z / 2 else size.X / 2
				for i = 1, doors do
					local at = -long / 2 + long * (i - 0.5) / doors
					local spot = across(sideSign * (face + 0.03))
						* (if alongX then CFrame.new(at, 0, 0) else CFrame.new(0, 0, at))
					add(
						"CabinetDoor",
						if alongX
							then Vector3.new(long / doors - 0.2, size.Y * 0.8, 0.06)
							else Vector3.new(0.06, size.Y * 0.8, long / doors - 0.2),
						spot,
						item.Color:Lerp(Color3.new(1, 1, 1), 0.12),
						item.Material
					)
					add(
						"Knob",
						Vector3.new(0.14, 0.14, 0.14),
						spot
							* CFrame.new(0, size.Y * 0.25, 0)
							* (
								if alongX
									then CFrame.new(0, 0, sideSign * 0.08)
									else CFrame.new(sideSign * 0.08, 0, 0)
							),
						rgb(160, 160, 160),
						M.Metal
					)
				end
			end
		elseif name == "Sink" then
			add("Tap", Vector3.new(0.12, 0.9, 0.12), cf * CFrame.new(0, 0.45, 0), rgb(170, 170, 174), M.Metal)
			add(
				"Spout",
				Vector3.new(0.12, 0.12, 0.6),
				cf * CFrame.new(0, 0.85, -0.25),
				rgb(170, 170, 174),
				M.Metal
			)
		end
		if name == "Countertop" or (name == "Kitchen Cabinet" and size.Y > 3) then
			-- tiled kitchen floor in front of the counter: a checkerboard of light / dark tiles
			local long = if alongX then size.X else size.Z
			local tile = 1.5
			local tileCount = math.floor(long / tile)
			-- only on the room side (towards the middle of the building), never through the wall
			local towardCentre = cf:VectorToObjectSpace(-Vector3.new(cf.Position.X, 0, cf.Position.Z))
			local roomSide = if (if alongX then towardCentre.Z else towardCentre.X) >= 0 then 1 else -1
			for i = 0, tileCount - 1 do
				for j = 1, 4 do
					for _, sideSign in { roomSide } do
						local u = -long / 2 + (i + 0.5) * tile
						local v = sideSign * ((if alongX then size.Z else size.X) / 2 + (j - 0.5) * tile)
						local offset = if alongX then Vector3.new(u, 0, v) else Vector3.new(v, 0, u)
						local floorAt = Vector3.new(cf.Position.X, 0.02, cf.Position.Z)
							+ cf:VectorToWorldSpace(offset)
						local light = (i + j) % 2 == 0
						add(
							"FloorTile",
							Vector3.new(tile - 0.04, 0.04, tile - 0.04),
							CFrame.new(floorAt) * (cf - cf.Position),
							if light then rgb(206, 202, 192) else rgb(70, 70, 72),
							M.Marble
						)
					end
				end
			end
		end
		if name == "Countertop" and not microwaveDone then
			microwaveDone = true
			local long = if alongX then size.X else size.Z
			local spot = cf
				* (
					if alongX
						then CFrame.new(-long / 2 + 1.2, 0.8, 0)
						else CFrame.new(0, 0.8, -long / 2 + 1.2)
				)
			add("Microwave", Vector3.new(1.8, 1.2, 1.3), spot, rgb(210, 208, 202), M.SmoothPlastic)
			add(
				"MicrowaveDoor",
				Vector3.new(1.1, 0.9, 1.34),
				spot * CFrame.new(-0.25, 0, 0),
				rgb(16, 16, 18),
				M.Glass
			)
		elseif string.find(name, "Bookshelf") or name == "Shelf" or name == "Back Shelf" then
			-- 4 shelves of books on both faces
			local long = if alongX then size.X else size.Z
			local depth = if alongX then size.Z else size.X
			for row = 1, 4 do
				local y = -size.Y / 2 + size.Y * (row - 0.5) / 4.2
				add(
					"ShelfBoard",
					if alongX
						then Vector3.new(size.X, 0.12, size.Z + 0.1)
						else Vector3.new(size.X + 0.1, 0.12, size.Z),
					cf * CFrame.new(0, y - 0.6, 0),
					item.Color:Lerp(Color3.new(0, 0, 0), 0.15),
					M.Wood
				)
				local x = -long / 2 + 0.2
				while x < long / 2 - 0.3 do
					local w = b.rng:NextNumber(0.18, 0.34)
					local h = b.rng:NextNumber(0.8, 1.15)
					local color = BOOK_COLORS[b.rng:NextInteger(1, #BOOK_COLORS)]
					local offset = if alongX
						then CFrame.new(x + w / 2, y - 0.54 + h / 2, 0)
						else CFrame.new(0, y - 0.54 + h / 2, x + w / 2)
					add(
						"Book",
						if alongX then Vector3.new(w, h, depth + 0.12) else Vector3.new(depth + 0.12, h, w),
						cf * offset,
						color,
						M.SmoothPlastic
					)
					x += w + 0.02
				end
			end
		end
	end
end

function BuildingFactory.build(buildingType: string, origin: CFrame, seed: number?): Model?
	local builder = BUILDERS[buildingType]
	if not builder then
		return nil
	end
	local b = newBuilder(buildingType, origin, Random.new(seed or os.clock() * 1000))
	builder(b)
	decorate(b)
	b.model:SetAttribute("BuildingType", buildingType)
	-- everything above is drawn at a small scale; real houses tower over a survivor (owner's
	-- reference screenshot: walls ~2.5x your height), so the finished building is scaled up
	-- around its floor centre
	b.model.WorldPivot = origin
	b.model:ScaleTo(BUILDING_SCALE)
	return b.model
end

return BuildingFactory
