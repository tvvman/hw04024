--[[
	VehicleFactory
	Builds vehicles from blocky parts (pixel style, docs/STYLE-GUIDE.md section 0):
	  Sedan       old 4-door car, faded paint, 4 seats, headlights
	  Motorcycle  dirt bike, 1 seat, headlight
	The invisible "Chassis" carries the physics; every visible part is welded to it.
	Wheels are only visual: the driver's client simulates suspension with raycasts (VehicleController).
]]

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
	part: (name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material) -> Part,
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
		material: Enum.Material
	): Part
		local p = Instance.new("Part")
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
	)
	w.Shape = Enum.PartType.Cylinder -- round around X = the axle
	w.CanCollide = false -- only collides while parked (VehicleService)
	b.part(
		"Hub" .. index,
		Vector3.new(width + 0.04, radius * 0.9, radius * 0.9),
		CFrame.new(position),
		rgb(80, 80, 80),
		M.Metal
	).CanCollide =
		false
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

	b.part("Body", Vector3.new(6, 1.7, 11.4), CFrame.new(0, 0.6, 0), paint, M.Metal)
	b.part("Cabin", Vector3.new(5.4, 2.5, 5.4), CFrame.new(0, 2.7, 0.7), roof, M.Metal)
	local windows = {
		{ "Windshield", Vector3.new(4.9, 1.7, 0.2), CFrame.new(0, 2.95, -2.05) },
		{ "RearWindow", Vector3.new(4.9, 1.6, 0.2), CFrame.new(0, 2.95, 3.45) },
		{ "WindowL1", Vector3.new(0.2, 1.5, 2.2), CFrame.new(-2.72, 2.95, -0.55) },
		{ "WindowL2", Vector3.new(0.2, 1.5, 2.0), CFrame.new(-2.72, 2.95, 1.95) },
		{ "WindowR1", Vector3.new(0.2, 1.5, 2.2), CFrame.new(2.72, 2.95, -0.55) },
		{ "WindowR2", Vector3.new(0.2, 1.5, 2.0), CFrame.new(2.72, 2.95, 1.95) },
	}
	for _, window in windows do
		local w = b.part(window[1], window[2], window[3], glass, M.Glass)
		w.Transparency = 0.35
	end
	b.part("BumperFront", Vector3.new(6.1, 0.6, 0.4), CFrame.new(0, 0.05, -5.85), dark, M.Metal)
	b.part("BumperRear", Vector3.new(6.1, 0.6, 0.4), CFrame.new(0, 0.05, 5.85), dark, M.Metal)
	b.part("Grille", Vector3.new(2.6, 0.6, 0.12), CFrame.new(0, 0.95, -5.76), dark, M.Metal)
	headlight(b, CFrame.new(-2.1, 0.95, -5.75), Vector3.new(0.9, 0.45, 0.14))
	headlight(b, CFrame.new(2.1, 0.95, -5.75), Vector3.new(0.9, 0.45, 0.14))
	for _, x in { -2.2, 2.2 } do
		b.part(
			"Taillight",
			Vector3.new(0.8, 0.4, 0.14),
			CFrame.new(x, 0.95, 5.75),
			rgb(110, 20, 18),
			M.SmoothPlastic
		)
	end
	b.part(
		"Rust",
		Vector3.new(1.6, 0.6, 0.06),
		CFrame.new(-3.0, 0.5, 2.2) * CFrame.Angles(0, math.rad(90), 0),
		rgb(90, 52, 30),
		M.CorrodedMetal
	)

	for index, position in def.wheels do
		wheel(b, index, position - Vector3.new(0, def.suspension * 0.5, 0), def.wheelRadius, 0.8)
	end

	seat(b, "DriverSeat", CFrame.new(-1.3, 0.65, 0.1), true, Vector3.new(1.8, 0.3, 1.8))
	seat(b, "Passenger1", CFrame.new(1.3, 0.65, 0.1), false, Vector3.new(1.8, 0.3, 1.8))
	seat(b, "Passenger2", CFrame.new(-1.3, 0.65, 2.4), false, Vector3.new(1.8, 0.3, 1.8))
	seat(b, "Passenger3", CFrame.new(1.3, 0.65, 2.4), false, Vector3.new(1.8, 0.3, 1.8))
	return b.model
end

local function buildMotorcycle(def: Vehicles.VehicleDef): Model
	local b = newBuilder("Motorcycle", Vector3.new(0.9, 0.6, 3.8))
	local paint = PAINTS[rng:NextInteger(1, #PAINTS)]
	local metal = rgb(40, 40, 42)

	b.part("Frame", Vector3.new(0.5, 0.5, 2.8), CFrame.new(0, 0.5, 0), metal, M.Metal)
	b.part("Engine", Vector3.new(0.8, 0.7, 0.9), CFrame.new(0, 0.35, 0.1), rgb(56, 56, 58), M.Metal)
	b.part("Tank", Vector3.new(0.85, 0.6, 1.0), CFrame.new(0, 1.15, -0.55), paint, M.Metal)
	b.part("FenderFront", Vector3.new(0.4, 0.15, 1.1), CFrame.new(0, 0.85, -2.1), paint, M.Plastic)
	b.part("FenderRear", Vector3.new(0.4, 0.15, 1.2), CFrame.new(0, 0.95, 2.0), paint, M.Plastic)
	for _, x in { -0.22, 0.22 } do
		b.part(
			"Fork",
			Vector3.new(0.14, 1.7, 0.14),
			CFrame.new(x, 0.55, -1.85) * CFrame.Angles(math.rad(-20), 0, 0),
			metal,
			M.Metal
		)
	end
	b.part("Handlebar", Vector3.new(1.6, 0.12, 0.12), CFrame.new(0, 1.55, -1.5), metal, M.Metal)
	for _, x in { -0.75, 0.75 } do
		b.part("HandGrip", Vector3.new(0.3, 0.16, 0.16), CFrame.new(x, 1.55, -1.5), rgb(18, 18, 18), M.Rubber)
	end
	b.part(
		"Exhaust",
		Vector3.new(0.2, 0.2, 1.6),
		CFrame.new(0.42, 0.35, 1.0),
		rgb(70, 66, 60),
		M.CorrodedMetal
	)
	headlight(b, CFrame.new(0, 1.3, -1.8), Vector3.new(0.45, 0.4, 0.2))

	-- wheel visuals sit in the middle (the 4 suspension rays are spread a little for stability)
	local front = (def.wheels[1] + def.wheels[2]) / 2
	local back = (def.wheels[3] + def.wheels[4]) / 2
	wheel(b, 1, front - Vector3.new(0, def.suspension * 0.5, 0), def.wheelRadius, 0.35)
	wheel(b, 2, back - Vector3.new(0, def.suspension * 0.5, 0), def.wheelRadius, 0.4)

	seat(b, "DriverSeat", CFrame.new(0, 1.05, 0.55), true, Vector3.new(0.8, 0.3, 1.4))
	return b.model
end

-- Builds a vehicle standing on the ground at `groundCFrame` (position = ground under its centre).
function VehicleFactory.build(vehicleId: string, groundCFrame: CFrame): Model
	local def = Vehicles.get(vehicleId)
	assert(def, "Unknown vehicle " .. vehicleId)
	local model = if vehicleId == "Motorcycle" then buildMotorcycle(def) else buildSedan(def)
	model:SetAttribute("VehicleType", vehicleId)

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
