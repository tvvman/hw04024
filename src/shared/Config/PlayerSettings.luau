--[[
	PlayerSettings
	The options on the Settings screen. Each player's choices are saved with their profile.
	The server checks every change against this list (a cheater can't save junk).
	To add one: add a row here, then read it on the client with Settings.get("Key").
]]

export type Def = {
	key: string,
	label: string,
	kind: "toggle" | "slider",
	default: any,
	min: number?,
	max: number?,
	step: number?,
}

local LIST: { Def } = {
	{ key = "CameraShake", label = "Camera shake", kind = "toggle", default = true },
	{
		key = "FieldOfView",
		label = "Field of view",
		kind = "slider",
		default = 70,
		min = 60,
		max = 90,
		step = 1,
	},
	{ key = "Blood", label = "Blood", kind = "toggle", default = true },
	{ key = "TallGrass", label = "Tall grass (turn off for more FPS)", kind = "toggle", default = true },
	{ key = "Snow", label = "Falling snow (turn off for more FPS)", kind = "toggle", default = true },
	{ key = "KeyHints", label = "Key hints under the hotbar", kind = "toggle", default = true },
}

local byKey: { [string]: Def } = {}
for _, def in LIST do
	byKey[def.key] = def
end

local PlayerSettings = {}
PlayerSettings.List = LIST

function PlayerSettings.get(key: string): Def?
	return byKey[key]
end

function PlayerSettings.isValid(key: any, value: any): boolean
	local def = type(key) == "string" and byKey[key]
	if not def then
		return false
	end
	if def.kind == "toggle" then
		return type(value) == "boolean"
	end
	return type(value) == "number"
		and value == value
		and value >= (def.min :: number)
		and value <= (def.max :: number)
end

-- Keeps only known keys with valid values (for loading saved data).
function PlayerSettings.clean(saved: any): { [string]: any }
	local result = {}
	if type(saved) == "table" then
		for key, value in saved do
			if PlayerSettings.isValid(key, value) then
				result[key] = value
			end
		end
	end
	return result
end

return PlayerSettings
