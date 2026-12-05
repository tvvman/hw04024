--[[
	Vehicles
	Stats for every vehicle type. Speeds are studs per second (players walk at 16; 1 stud ≈ 0.28 m,
	so 70 studs/s ≈ 70 km/h). The DRIVER's client simulates the suspension and engine; the server
	checks the result (speed / teleport limits) and owns fuel, the engine switch and seats.

	Chassis axes: -Z = front, +Y = up, +X = right. Wheel positions are where each wheel's
	suspension is attached (relative to the chassis centre).
]]

export type VehicleDef = {
	id: string,
	displayName: string,
	maxSpeed: number,
	reverseSpeed: number,
	acceleration: number, -- studs/s² at full throttle
	brake: number,
	steerAngle: number, -- degrees at low speed (less at high speed)
	grip: number, -- 0..1, how strongly sideways sliding is stopped
	fuelCapacity: number, -- litres
	fuelPerSecond: number, -- litres per second at full throttle
	wheelRadius: number,
	suspension: number, -- rest length of the springs (studs)
	wheels: { Vector3 },
	steerWheels: { number }, -- which wheels turn
	driveWheels: { number }, -- which wheels push
	noiseRadius: number, -- zombies hear a running engine this far
}

local VEHICLES: { [string]: VehicleDef } = {
	Sedan = {
		id = "Sedan",
		displayName = "Old Sedan",
		maxSpeed = 70,
		reverseSpeed = 20,
		acceleration = 28,
		brake = 60,
		steerAngle = 30,
		grip = 0.9,
		fuelCapacity = 50,
		fuelPerSecond = 0.18,
		wheelRadius = 1.1,
		suspension = 1.4,
		wheels = {
			Vector3.new(-2.6, -0.5, -3.7),
			Vector3.new(2.6, -0.5, -3.7),
			Vector3.new(-2.6, -0.5, 3.6),
			Vector3.new(2.6, -0.5, 3.6),
		},
		steerWheels = { 1, 2 },
		driveWheels = { 3, 4 },
		noiseRadius = 70,
	},

	Pickup = {
		id = "Pickup",
		displayName = "Pickup Truck",
		maxSpeed = 62,
		reverseSpeed = 18,
		acceleration = 24,
		brake = 55,
		steerAngle = 28,
		grip = 0.85,
		fuelCapacity = 70,
		fuelPerSecond = 0.24,
		wheelRadius = 1.3,
		suspension = 1.6,
		wheels = {
			Vector3.new(-2.8, -0.5, -4.2),
			Vector3.new(2.8, -0.5, -4.2),
			Vector3.new(-2.8, -0.5, 4.1),
			Vector3.new(2.8, -0.5, 4.1),
		},
		steerWheels = { 1, 2 },
		driveWheels = { 1, 2, 3, 4 }, -- 4x4
		noiseRadius = 85,
	},

	Motorcycle = {
		id = "Motorcycle",
		displayName = "Dirt Bike",
		maxSpeed = 85,
		reverseSpeed = 10,
		acceleration = 40,
		brake = 70,
		steerAngle = 26,
		grip = 0.95,
		fuelCapacity = 12,
		fuelPerSecond = 0.09,
		wheelRadius = 0.95,
		suspension = 1.1,
		-- two wheels, but four contact rays slightly apart so it stays upright
		wheels = {
			Vector3.new(-0.35, -0.3, -2.1),
			Vector3.new(0.35, -0.3, -2.1),
			Vector3.new(-0.35, -0.3, 2.0),
			Vector3.new(0.35, -0.3, 2.0),
		},
		steerWheels = { 1, 2 },
		driveWheels = { 3, 4 },
		noiseRadius = 60,
	},
}

for _, def in VEHICLES do
	table.freeze(def)
end

local module = {}

function module.get(id: string): VehicleDef?
	return VEHICLES[id]
end

return table.freeze(module)
