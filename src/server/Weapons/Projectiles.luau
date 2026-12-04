--[[
	Projectiles
	Simulates slow projectiles (crossbow bolts, later thrown bottles/rocks) on the SERVER.
	Every frame each projectile moves a small step; a ray checks the step for walls/bodies.
	Clients only draw a matching visual bolt; they never decide what it hits.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

export type LaunchOptions = {
	origin: Vector3,
	velocity: Vector3,
	gravity: number,
	maxLifetime: number,
	maxDistance: number,
	params: RaycastParams,
	onHit: (RaycastResult) -> (),
	onExpire: ((Vector3) -> ())?,
}

type Active = {
	position: Vector3,
	velocity: Vector3,
	age: number,
	travelled: number,
	options: LaunchOptions,
}

local active: { Active } = {}

local Projectiles = {}

function Projectiles.launch(options: LaunchOptions)
	table.insert(active, {
		position = options.origin,
		velocity = options.velocity,
		age = 0,
		travelled = 0,
		options = options,
	})
end

RunService.Heartbeat:Connect(function(dt)
	for index = #active, 1, -1 do
		local projectile = active[index]
		local options = projectile.options
		local step = projectile.velocity * dt

		local result = Workspace:Raycast(projectile.position, step, options.params)
		if result then
			table.remove(active, index)
			task.spawn(options.onHit, result)
		else
			projectile.position += step
			projectile.velocity += Vector3.new(0, -options.gravity * dt, 0)
			projectile.age += dt
			projectile.travelled += step.Magnitude
			if projectile.age > options.maxLifetime or projectile.travelled > options.maxDistance then
				table.remove(active, index)
				if options.onExpire then
					task.spawn(options.onExpire, projectile.position)
				end
			end
		end
	end
end)

return Projectiles
