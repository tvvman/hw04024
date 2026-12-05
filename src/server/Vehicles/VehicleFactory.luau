--[[
	VehicleFactory
	Builds vehicles from blocky parts (pixel style, docs/STYLE-GUIDE.md section 0):
	  Sedan       old 4-door car, faded paint, 4 seats, headlights
	  Motorcycle  dirt bike, 1 seat, headlight
	The invisible "Chassis" carries the physics; every visible part is welded to it.
	Wheels are only visual: the driver's client simulates suspension with raycasts (VehicleController).
]]

local ServerStorage = game:GetService("ServerStorage")

local Vehicles = require(game:GetService("ReplicatedStorage").Shared.Config.Vehicles)

local VehicleFactory = {}

local rng = Random.new()
local M = Enum.Material
local rgb = Color3.fromRGB

local PAINTS = {
	rgb(96, 98, 92),
	rgb(104, 46, 40),
	rgb(54, 66, 58),
	rgb(74, 78, 90),
	rgb(120, 112, 92),
	rgb(40, 40, 42),
}

type Builder = {
	model: Model,
	chassis: Part,
	part: (
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material,
		className: string?
	) -> BasePart,
}

local function newBuilder(name: string, chassisSize: Vector3): Builder
	local model = Instance.new("Model")
	model.Name = name
	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = chassisSize
	chassis.Transparency = 1
	chassis.CanCollide = true
	chassis.CustomPhysicalProperties = PhysicalProperties.new(2, 0.3, 0.1)
	chassis.Parent = model
	model.PrimaryPart = chassis

	local builder = { model = model, chassis = chassis }
	function builder.part(
		partName: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material,
		className: string?
	): BasePart
		local p = Instance.new(className or "Part") :: BasePart
		p.Name = partName
		p.Size = size
		p.CFrame = chassis.CFrame * offset
		p.Color = color
		p.Material = material
		p.Massless = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = chassis
		weld.Part1 = p
		weld.Parent = p
		p.Parent = model
		return p
	end
	return builder
end

local function wheel(b: Builder, index: number, position: Vector3, radius: number, width: number)
	local w = b.part(
		"Wheel" .. index,
		Vector3.new(width, radius * 2, radius * 2),
		CFrame.new(position),
		rgb(22, 22, 22),
		M.Rubber
	) :: Part
	w.Shape = Enum.PartType.Cylinder -- round around X = the axle
	w.CanCollide = false -- only collides while parked (VehicleService)
	-- round rim, a darker centre cap, five lug nuts and tyre tread rings
	local rim = b.part(
		"Hub" .. index,
		Vector3.new(width + 0.04, radius * 1.15, radius * 1.15),
		CFrame.new(position),
		rgb(120, 122, 126),
		M.Metal
	) :: Part
	rim.Shape = Enum.PartType.Cylinder
	rim.CanCollide = false
	local cap = b.part(
		"HubCap",
		Vector3.new(width + 0.1, radius * 0.35, radius * 0.35),
		CFrame.new(position),
		rgb(50, 50, 52),
		M.Metal
	) :: Part
	cap.Shape = Enum.PartType.Cylinder
	cap.CanCollide = false
	for k = 0, 4 do
		local a = k * math.pi * 2 / 5
		local nut = b.part(
			"LugNut",
			Vector3.new(width + 0.12, 0.12, 0.12),
			CFrame.new(position + Vector3.new(0, math.cos(a) * radius * 0.32, math.sin(a) * radius * 0.32)),
			rgb(40, 40, 40),
			M.Metal
		)
		nut.CanCollide = false
	end
	for _, dx in { -width * 0.3, 0, width * 0.3 } do
		local groove = b.part(
			"Tread",
			Vector3.new(0.05, radius * 2 + 0.03, radius * 2 + 0.03),
			CFrame.new(position + Vector3.new(dx, 0, 0)),
			rgb(12, 12, 12),
			M.Rubber
		) :: Part
		groove.Shape = Enum.PartType.Cylinder
		groove.CanCollide = false
	end
end

local function seat(b: Builder, name: string, offset: CFrame, isDriver: boolean, size: Vector3): Seat
	local s = Instance.new(if isDriver then "VehicleSeat" else "Seat") :: any
	s.Name = name
	s.Size = size
	s.CFrame = b.chassis.CFrame * offset
	s.Color = rgb(30, 28, 26)
	s.Material = M.Fabric
	s.Massless = true
	s.CanTouch = false -- only the [F] prompt seats you, not bumping into it
	if isDriver then
		s.HeadsUpDisplay = false
		s.MaxSpeed = 0 -- Roblox's own motor logic unused; VehicleController drives
		s.Torque = 0
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = b.chassis
	weld.Part1 = s
	weld.Parent = s
	s.Parent = b.model
	return s
end

local function headlight(b: Builder, offset: CFrame, size: Vector3)
	local lamp = b.part("Headlight", size, offset, rgb(210, 206, 180), M.SmoothPlastic)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Range = 60
	light.Angle = 70
	light.Brightness = 3
	light.Color = rgb(255, 240, 210)
	light.Shadows = true
	light.Enabled = false -- only with the engine on
	light.Parent = lamp
end

local function buildSedan(def: Vehicles.VehicleDef): Model
	local b = newBuilder("Sedan", Vector3.new(5.6, 1, 10.6))
	local paint = PAINTS[rng:NextInteger(1, #PAINTS)]
	local roof = paint:Lerp(rgb(30, 30, 30), 0.15)
	local dark = rgb(26, 26, 27)
	local glass = rgb(60, 70, 74)

	-- low body between the wheels, cabin tall enough for a seated character's head
	b.part("Body", Vector3.new(5.8, 1.3, 11.2), CFrame.new(0, -0.45, 0), paint, M.Metal)
	b.part("Cabin", Vector3.new(5.0, 2.8, 4.4), CFrame.new(0, 1.6, 0.9), roof, M.Metal)
	-- sloped windscreens: a WedgePart is tall at its back (+Z) and slopes down towards its front
	local windshield = b.part(
		"Windshield",
		Vector3.new(4.8, 2.4, 1.6),
		CFrame.new(0, 1.4, -2.1),
		glass,
		M.Glass,
		"WedgePart"
	)
	windshield.Transparency = 0.35
	local rearWindow = b.part(
		"RearWindow",
		Vector3.new(4.8, 2.2, 1.2),
		CFrame.new(0, 1.3, 3.7) * CFrame.Angles(0, math.rad(180), 0),
		glass,
		M.Glass,
		"WedgePart"
	)
	rearWindow.Transparency = 0.35
	for _, x in { -2.52, 2.52 } do
		b.part("SideWindow", Vector3.new(0.12, 1.4, 1.8), CFrame.new(x, 1.75, -0.2), glass, M.Glass).Transparency =
			0.35
		b.part("SideWindow", Vector3.new(0.12, 1.4, 1.7), CFrame.new(x, 1.75, 2.0), glass, M.Glass).Transparency =
			0.35
	end
	b.part("BumperFront", Vector3.new(6.0, 0.5, 0.4), CFrame.new(0, -1.0, -5.75), dark, M.Metal)
	b.part("BumperRear", Vector3.new(6.0, 0.5, 0.4), CFrame.new(0, -1.0, 5.75), dark, M.Metal)
	b.part("Grille", Vector3.new(2.4, 0.45, 0.12), CFrame.new(0, -0.35, -5.62), dark, M.Metal)
	headlight(b, CFrame.new(-2.05, -0.35, -5.62), Vector3.new(0.9, 0.4, 0.14))
	headlight(b, CFrame.new(2.05, -0.35, -5.62), Vector3.new(0.9, 0.4, 0.14))
	for _, x in { -2.15, 2.15 } do
		b.part(
			"Taillight",
			Vector3.new(0.8, 0.35, 0.14),
			CFrame.new(x, -0.35, 5.62),
			rgb(110, 20, 18),
			M.SmoothPlastic
		)
	end
	-- body details: door seams + handles, mirrors, wheel arches, plates, exhaust, wipers, interior
	for _, x in { -2.91, 2.91 } do
		for _, z in { -1.2, 1.05, 3.1 } do
			b.part("DoorSeam", Vector3.new(0.04, 1.2, 0.06), CFrame.new(x, -0.45, z), dark, M.Metal).CanCollide =
				false
		end
		for _, z in { -0.2, 2.0 } do
			b.part(
				"DoorHandle",
				Vector3.new(0.08, 0.12, 0.5),
				CFrame.new(x + (if x < 0 then -0.04 else 0.04), -0.05, z),
				rgb(150, 150, 150),
				M.Metal
			).CanCollide =
				false
		end
		b.part(
			"Mirror",
			Vector3.new(0.5, 0.35, 0.25),
			CFrame.new(x + (if x < 0 then -0.3 else 0.3), 0.75, -1.3),
			roof,
			M.Metal
		).CanCollide =
			false
		for _, z in { -3.6, 3.6 } do
			b.part(
				"WheelArch",
				Vector3.new(0.1, 0.3, 2.4),
				CFrame.new(x + (if x < 0 then -0.03 else 0.03), 0.1, z),
				dark,
				M.Metal
			).CanCollide =
				false
		end
		b.part(
			"SideTrim",
			Vector3.new(0.06, 0.12, 9.6),
			CFrame.new(x + (if x < 0 then -0.02 else 0.02), -0.7, 0),
			dark,
			M.Metal
		).CanCollide =
			false
	end
	b.part("HoodLine", Vector3.new(4.6, 0.04, 0.06), CFrame.new(0, 0.21, -1.6), dark, M.Metal).CanCollide =
		false
	b.part("HoodCrease", Vector3.new(0.06, 0.04, 3.8), CFrame.new(0, 0.21, -3.6), dark, M.Metal).CanCollide =
		false
	b.part("TrunkLine", Vector3.new(4.6, 0.04, 0.06), CFrame.new(0, 0.21, 4.0), dark, M.Metal).CanCollide =
		false
	for _, z in { -5.8, 5.8 } do
		b.part(
			"Plate",
			Vector3.new(1.4, 0.5, 0.06),
			CFrame.new(0, -0.95, z + (if z < 0 then -0.02 else 0.02)),
			rgb(210, 206, 190),
			M.SmoothPlastic
		).CanCollide =
			false
	end
	local pipe = b.part(
		"Exhaust",
		Vector3.new(0.6, 0.22, 0.22),
		CFrame.new(1.6, -1.15, 5.7) * CFrame.Angles(0, math.rad(90), 0),
		rgb(70, 70, 72),
		M.Metal
	) :: Part
	pipe.Shape = Enum.PartType.Cylinder
	pipe.CanCollide = false
	for _, x in { -1.1, 0.9 } do
		b.part(
			"Wiper",
			Vector3.new(1.6, 0.06, 0.08),
			CFrame.new(x, 0.3, -2.75) * CFrame.Angles(0, 0, math.rad(10)),
			dark,
			M.Metal
		).CanCollide =
			false
	end
	b.part(
		"Dashboard",
		Vector3.new(4.6, 0.6, 0.8),
		CFrame.new(0, 0.6, -1.1),
		rgb(30, 30, 32),
		M.SmoothPlastic
	).CanCollide =
		false
	local steering = b.part(
		"SteeringWheel",
		Vector3.new(0.12, 0.9, 0.9),
		CFrame.new(-1.25, 0.75, -0.6) * CFrame.Angles(math.rad(-25), math.rad(90), 0),
		dark,
		M.SmoothPlastic
	) :: Part
	steering.Shape = Enum.PartType.Cylinder
	steering.CanCollide = false
	for _, z in { 0.6, 2.8 } do
		b.part("SeatBack", Vector3.new(4.4, 1.6, 0.35), CFrame.new(0, 0.35, z), rgb(52, 46, 40), M.Fabric).CanCollide =
			false
	end
	b.part(
		"Rust",
		Vector3.new(1.6, 0.6, 0.06),
		CFrame.new(-2.92, -0.5, 2.2) * CFrame.Angles(0, math.rad(90), 0),
		rgb(90, 52, 30),
		M.CorrodedMetal
	)

	-- wheels stick out of the body a little (only visual: the suspension uses def.wheels)
	for index, position in def.wheels do
		local x = if position.X < 0 then -2.65 else 2.65
		wheel(b, index, Vector3.new(x, position.Y - def.suspension * 0.5, position.Z), def.wheelRadius, 0.9)
	end

	seat(b, "DriverSeat", CFrame.new(-1.25, -0.45, 0.1), true, Vector3.new(1.8, 0.3, 1.8))
	seat(b, "Passenger1", CFrame.new(1.25, -0.45, 0.1), false, Vector3.new(1.8, 0.3, 1.8))
	seat(b, "Passenger2", CFrame.new(-1.25, -0.45, 2.3), false, Vector3.new(1.8, 0.3, 1.8))
	seat(b, "Passenger3", CFrame.new(1.25, -0.45, 2.3), false, Vector3.new(1.8, 0.3, 1.8))
	return b.model
end

-- Pickup: high cab in front, open bed behind with side walls and a tailgate; 2 seats in the cab,
-- 2 riders in the bed
local function buildPickup(def: Vehicles.VehicleDef): Model
	local b = newBuilder("Pickup", Vector3.new(6, 1, 12.4))
	local paint = PAINTS[rng:NextInteger(1, #PAINTS)]
	local dark = rgb(26, 26, 27)
	local glass = rgb(60, 70, 74)
	b.part("Body", Vector3.new(6.2, 1.5, 13), CFrame.new(0, -0.3, 0), paint, M.Metal)
	b.part("Hood", Vector3.new(6.0, 0.6, 3.6), CFrame.new(0, 0.75, -4.6), paint, M.Metal)
	b.part(
		"Cab",
		Vector3.new(5.8, 3.0, 4.2),
		CFrame.new(0, 1.95, -0.9),
		paint:Lerp(rgb(30, 30, 30), 0.1),
		M.Metal
	)
	local windshield = b.part(
		"Windshield",
		Vector3.new(5.4, 2.2, 0.2),
		CFrame.new(0, 2.0, -3.02) * CFrame.Angles(math.rad(-12), 0, 0),
		glass,
		M.Glass
	)
	windshield.Transparency = 0.35
	local back = b.part("BackWindow", Vector3.new(4.6, 1.3, 0.12), CFrame.new(0, 2.4, 1.22), glass, M.Glass)
	back.Transparency = 0.35
	for _, x in { -2.92, 2.92 } do
		b.part("SideWindow", Vector3.new(0.12, 1.4, 3.2), CFrame.new(x, 2.3, -0.9), glass, M.Glass).Transparency =
			0.35
		b.part(
			"BedWall",
			Vector3.new(0.3, 1.4, 5.6),
			CFrame.new(x - (if x < 0 then -0.15 else 0.15), 1.15, 3.9),
			paint,
			M.Metal
		)
		b.part(
			"Mirror",
			Vector3.new(0.5, 0.4, 0.3),
			CFrame.new(x + (if x < 0 then -0.35 else 0.35), 1.9, -2.6),
			dark,
			M.Metal
		).CanCollide =
			false
		b.part(
			"DoorHandle",
			Vector3.new(0.08, 0.12, 0.5),
			CFrame.new(x + (if x < 0 then -0.06 else 0.06), 1.0, -0.3),
			rgb(150, 150, 150),
			M.Metal
		).CanCollide =
			false
		for _, z in { -4.2, 4.1 } do
			b.part(
				"Fender",
				Vector3.new(0.4, 0.4, 3.0),
				CFrame.new(x + (if x < 0 then -0.1 else 0.1), 0.45, z),
				dark,
				M.Metal
			).CanCollide =
				false
		end
	end
	b.part("BedFloor", Vector3.new(5.6, 0.2, 5.6), CFrame.new(0, 0.55, 3.9), rgb(40, 40, 40), M.DiamondPlate)
	b.part("Tailgate", Vector3.new(5.8, 1.4, 0.3), CFrame.new(0, 1.15, 6.6), paint, M.Metal)
	b.part("RollBar", Vector3.new(5.6, 0.25, 0.25), CFrame.new(0, 3.5, 1.4), dark, M.Metal).CanCollide = false
	b.part("Grille", Vector3.new(4.4, 1.0, 0.15), CFrame.new(0, 0.35, -6.45), dark, M.Metal)
	b.part("BumperFront", Vector3.new(6.4, 0.6, 0.5), CFrame.new(0, -0.65, -6.6), rgb(120, 120, 124), M.Metal)
	b.part("BumperRear", Vector3.new(6.4, 0.5, 0.4), CFrame.new(0, -0.7, 6.75), dark, M.Metal)
	headlight(b, CFrame.new(-2.3, 0.4, -6.5), Vector3.new(0.9, 0.6, 0.14))
	headlight(b, CFrame.new(2.3, 0.4, -6.5), Vector3.new(0.9, 0.6, 0.14))
	for _, x in { -2.6, 2.6 } do
		b.part(
			"Taillight",
			Vector3.new(0.4, 0.8, 0.14),
			CFrame.new(x, 1.2, 6.78),
			rgb(110, 20, 18),
			M.SmoothPlastic
		)
	end
	b.part("Rust", Vector3.new(0.06, 0.8, 1.8), CFrame.new(3.12, -0.2, 2.5), rgb(90, 52, 30), M.CorrodedMetal).CanCollide =
		false
	for index, position in def.wheels do
		local x = if position.X < 0 then -2.85 else 2.85
		wheel(b, index, Vector3.new(x, position.Y - def.suspension * 0.5, position.Z), def.wheelRadius, 1.0)
	end
	seat(b, "DriverSeat", CFrame.new(-1.3, 0.1, -0.6), true, Vector3.new(1.8, 0.3, 1.8))
	seat(b, "Passenger1", CFrame.new(1.3, 0.1, -0.6), false, Vector3.new(1.8, 0.3, 1.8))
	seat(b, "Passenger2", CFrame.new(-1.3, 0.75, 3.6), false, Vector3.new(1.8, 0.3, 1.8))
	seat(b, "Passenger3", CFrame.new(1.3, 0.75, 3.6), false, Vector3.new(1.8, 0.3, 1.8))
	return b.model
end

local function buildMotorcycle(def: Vehicles.VehicleDef): Model
	local b = newBuilder("Motorcycle", Vector3.new(0.9, 0.6, 3.8))
	local paint = PAINTS[rng:NextInteger(1, #PAINTS)]
	local metal = rgb(40, 40, 42)
	local rad = math.rad

	-- wheel visuals sit in the middle (the 4 suspension rays are spread a little for stability)
	local front = (def.wheels[1] + def.wheels[2]) / 2 - Vector3.new(0, def.suspension * 0.5, 0)
	local back = (def.wheels[3] + def.wheels[4]) / 2 - Vector3.new(0, def.suspension * 0.5, 0)
	wheel(b, 1, front, def.wheelRadius, 0.35)
	wheel(b, 2, back, def.wheelRadius, 0.4)

	-- frame: backbone under the tank/seat, a down tube to the engine, swingarm to the rear axle
	b.part("Frame", Vector3.new(0.4, 0.4, 2.9), CFrame.new(0, 0.75, -0.1), metal, M.Metal)
	b.part(
		"DownTube",
		Vector3.new(0.3, 0.3, 1.5),
		CFrame.new(0, 0.55, -0.93) * CFrame.Angles(rad(38), 0, 0),
		metal,
		M.Metal
	)
	b.part("Engine", Vector3.new(0.8, 0.7, 0.9), CFrame.new(0, 0.1, 0.1), rgb(56, 56, 58), M.Metal)
	for _, x in { -0.24, 0.24 } do
		b.part(
			"Swingarm",
			Vector3.new(0.12, 0.16, 1.75),
			CFrame.new(x, -0.275, 1.35) * CFrame.Angles(rad(41), 0, 0),
			metal,
			M.Metal
		)
	end
	-- front fork: from the front axle up to the handlebar
	for _, x in { -0.22, 0.22 } do
		b.part(
			"Fork",
			Vector3.new(0.14, 2.5, 0.14),
			CFrame.new(x, 0.35, -1.8) * CFrame.Angles(rad(14), 0, 0),
			metal,
			M.Metal
		)
	end
	b.part("Handlebar", Vector3.new(1.6, 0.12, 0.12), CFrame.new(0, 1.55, -1.5), metal, M.Metal)
	for _, x in { -0.75, 0.75 } do
		b.part("HandGrip", Vector3.new(0.3, 0.16, 0.16), CFrame.new(x, 1.55, -1.5), rgb(18, 18, 18), M.Rubber)
	end
	headlight(b, CFrame.new(0, 1.2, -1.78), Vector3.new(0.45, 0.4, 0.2))

	b.part("Tank", Vector3.new(0.85, 0.6, 1.0), CFrame.new(0, 1.15, -0.55), paint, M.Metal)
	b.part("Tail", Vector3.new(0.5, 0.25, 0.9), CFrame.new(0, 1.0, 1.65), paint, M.Plastic)
	b.part(
		"FenderFront",
		Vector3.new(0.4, 0.12, 1.1),
		CFrame.new(0, front.Y + def.wheelRadius + 0.15, front.Z),
		paint,
		M.Plastic
	)
	b.part(
		"FenderRear",
		Vector3.new(0.4, 0.12, 1.0),
		CFrame.new(0, back.Y + def.wheelRadius + 0.2, back.Z - 0.1),
		paint,
		M.Plastic
	)
	b.part(
		"Exhaust",
		Vector3.new(0.2, 0.2, 1.7),
		CFrame.new(0.42, 0.35, 0.95) * CFrame.Angles(rad(-18), 0, 0),
		rgb(70, 66, 60),
		M.CorrodedMetal
	)

	seat(b, "DriverSeat", CFrame.new(0, 1.05, 0.55), true, Vector3.new(0.8, 0.3, 1.4))
	return b.model
end

-- the parts of the imported model that get this vehicle's random paint colour
local PAINTED = { body = true, roof = true, pillars = true, tank = true, fenders = true }

-- If ServerStorage.VehicleModels has the real (Forma) model, put it on and hide the blocky parts.
-- The blocky parts stay as invisible collision, so the physics don't change.
local function dressWithModel(model: Model, vehicleId: string)
	local folder = ServerStorage:FindFirstChild("VehicleModels")
	local template = folder and folder:FindFirstChild(vehicleId)
	if not (template and template:IsA("Model") and template.PrimaryPart) then
		return
	end
	local chassis = model.PrimaryPart :: BasePart
	local paint = PAINTS[rng:NextInteger(1, #PAINTS)]
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.Transparency = 1 -- lights inside headlights still shine; seats still work
		end
	end
	local look = template:Clone()
	look:PivotTo(chassis.CFrame)
	for _, part in look:GetChildren() do
		if part:IsA("BasePart") then
			if part.Name == "Root" then
				part:Destroy()
				continue
			end
			if PAINTED[part.Name] then
				part.Color = paint
			end
			part.Anchored = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = chassis
			weld.Part1 = part
			weld.Parent = part
			part.Parent = model
		end
	end
	look:Destroy()
end

-- Builds a vehicle standing on the ground at `groundCFrame` (position = ground under its centre).
function VehicleFactory.build(vehicleId: string, groundCFrame: CFrame): Model
	local def = Vehicles.get(vehicleId)
	assert(def, "Unknown vehicle " .. vehicleId)
	local model = if vehicleId == "Motorcycle"
		then buildMotorcycle(def)
		elseif vehicleId == "Pickup" then buildPickup(def)
		else buildSedan(def)
	model:SetAttribute("VehicleType", vehicleId)
	dressWithModel(model, vehicleId)

	-- the chassis rides at: ground + wheel radius + half the suspension + chassis half height
	local chassis = model.PrimaryPart :: BasePart
	local height = def.wheelRadius + def.suspension * 0.5 - def.wheels[1].Y
	model:PivotTo(groundCFrame * CFrame.new(0, height, 0))

	-- keeps the vehicle upright / aligned to the ground (the driver's client updates the target)
	local attachment = Instance.new("Attachment")
	attachment.Name = "Upright"
	attachment.Axis = Vector3.new(0, 1, 0)
	attachment.SecondaryAxis = Vector3.new(0, 0, -1)
	attachment.Parent = chassis
	local align = Instance.new("AlignOrientation")
	align.Name = "Upright"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.AlignType = Enum.AlignType.PrimaryAxisParallel
	align.PrimaryAxis = Vector3.yAxis
	align.Attachment0 = attachment
	align.MaxTorque = 1e7
	align.Responsiveness = 12
	align.Parent = chassis
	return model
end

return VehicleFactory
