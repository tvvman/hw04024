--[[
	NoiseService
	One place where every loud thing in the world is announced: gunshots, thrown bottles,
	later car engines, explosions, footsteps... Zombies listen here.

	NoiseService.emit(position, radius, kind)
	  position  where the noise happens
	  radius    studs; anything that can hear and is closer than this notices it
	  kind      "Gunshot", "Throwable", ... (for later: different reactions per kind)
	Only the server makes noises, so a cheater can't lure zombies with fake sounds.
]]

export type Listener = (position: Vector3, radius: number, kind: string) -> ()

local listeners: { Listener } = {}

local NoiseService = {}

function NoiseService.emit(position: Vector3, radius: number, kind: string)
	if radius <= 0 then
		return
	end
	for _, listener in listeners do
		task.spawn(listener, position, radius, kind)
	end
end

function NoiseService.listen(listener: Listener)
	table.insert(listeners, listener)
end

return NoiseService
