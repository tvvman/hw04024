--[[
	WeaponSkins
	Paint jobs for guns (Gunsmith tab). Saved on the gun item, so the gun keeps its paint everywhere.
	The SERVER paints the gun's parts (glass, lenses and wood stay as they are).
]]

export type Skin = { id: string, name: string, color: Color3?, material: Enum.Material? }

local rgb = Color3.fromRGB

local LIST: { Skin } = {
	{ id = "Factory", name = "Factory", color = nil },
	{ id = "Black", name = "Matte Black", color = rgb(24, 24, 26), material = Enum.Material.SmoothPlastic },
	{ id = "Tan", name = "Flat Dark Earth", color = rgb(140, 118, 86) },
	{ id = "Olive", name = "Olive Drab", color = rgb(76, 82, 56) },
	{ id = "Woodland", name = "Woodland Green", color = rgb(52, 74, 48) },
	{
		id = "Arctic",
		name = "Arctic White",
		color = rgb(210, 212, 208),
		material = Enum.Material.SmoothPlastic,
	},
	{ id = "Desert", name = "Desert", color = rgb(184, 158, 112) },
	{ id = "Gunmetal", name = "Gunmetal", color = rgb(64, 68, 74), material = Enum.Material.Metal },
	{ id = "Rust", name = "Rust", color = rgb(118, 64, 40), material = Enum.Material.CorrodedMetal },
	{ id = "Blood", name = "Blood Red", color = rgb(110, 26, 24) },
	{ id = "Navy", name = "Navy", color = rgb(40, 50, 72) },
	{ id = "Chrome", name = "Chrome", color = rgb(170, 172, 176), material = Enum.Material.Metal },
}

local byId: { [string]: Skin } = {}
for _, skin in LIST do
	byId[skin.id] = skin
end

local WeaponSkins = {}
WeaponSkins.List = LIST

function WeaponSkins.get(id: any): Skin?
	return if type(id) == "string" then byId[id] else nil
end

return WeaponSkins
