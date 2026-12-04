--[[
	Throwables
	Things you throw to make noise and pull zombies away from you. The SERVER simulates the throw and
	makes the noise where it lands (NoiseService); clients only draw it.

	noiseRadius  studs; zombies inside this radius go to check the noise out
	speed / lift velocity of the throw (lift = extra upward speed for a nice arc)
	gravity      studs/s^2 pulling it down
]]

export type ThrowableDef = {
	id: string,
	displayName: string,
	noiseRadius: number,
	speed: number,
	lift: number,
	gravity: number,
	maxCarry: number,
	breaks: boolean, -- shatters on impact (bottle) or stays (rock)
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	transparency: number,
	sounds: { throw: string, impact: string },
}

local Throwables: { [string]: ThrowableDef } = {
	Bottle = {
		id = "Bottle",
		displayName = "Glass Bottle",
		noiseRadius = 80,
		speed = 70,
		lift = 12,
		gravity = 70,
		maxCarry = 5,
		breaks = true,
		size = Vector3.new(0.35, 0.95, 0.35),
		color = Color3.fromRGB(62, 92, 66),
		material = Enum.Material.Glass,
		transparency = 0.35,
		sounds = { throw = "", impact = "" },
	},

	Rock = {
		id = "Rock",
		displayName = "Rock",
		noiseRadius = 50,
		speed = 68,
		lift = 10,
		gravity = 80,
		maxCarry = 5,
		breaks = false,
		size = Vector3.new(0.6, 0.45, 0.55),
		color = Color3.fromRGB(104, 102, 98),
		material = Enum.Material.Slate,
		transparency = 0,
		sounds = { throw = "", impact = "" },
	},
}

for _, def in Throwables do
	table.freeze(def.sounds)
	table.freeze(def)
end

local module = {}

function module.get(id: string): ThrowableDef?
	return Throwables[id]
end

return table.freeze(module)
