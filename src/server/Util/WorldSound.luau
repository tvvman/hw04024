--[[
	WorldSound
	Plays a sound SLOT (Shared/Sound/SoundLibrary) at a part, heard by everyone nearby.
	  WorldSound.play("Door_Open", doorPart)
	  WorldSound.loop("Plane_Flyby", planeBody) -> the Sound (stops when the part is destroyed)
]]

local SoundLibrary = require(game:GetService("ReplicatedStorage").Shared.Sound.SoundLibrary)

local WorldSound = {}

local function make(slot: string, parent: Instance, volume: number?, range: number?): Sound?
	local id = SoundLibrary.id(slot)
	if id == "" then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = (volume or 0.8) * SoundLibrary.volume(slot)
	sound.RollOffMinDistance = 8
	sound.RollOffMaxDistance = range or 90
	sound.Parent = parent
	return sound
end

function WorldSound.play(slot: string, parent: Instance, volume: number?, range: number?)
	local sound = make(slot, parent, volume, range)
	if sound then
		sound:Play()
		sound.Ended:Once(function()
			sound:Destroy()
		end)
		task.delay(15, function()
			if sound.Parent then
				sound:Destroy()
			end
		end)
	end
end

function WorldSound.loop(slot: string, parent: Instance, volume: number?, range: number?): Sound?
	local sound = make(slot, parent, volume, range)
	if sound then
		sound.Looped = true
		sound:Play()
	end
	return sound
end

return WorldSound
