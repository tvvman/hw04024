--[[
	Items
	Every item that can exist in an inventory, container or on the ground.

	size       how many inventory slots it takes (Direct Storage has 20). Also its tile shape:
	           1 = 1x1, 2 = 2x1, 3 = 3x1, 4 = 2x2
	stack      how many fit in one stack (1 = no stacking)
	category   Weapon / Ammo / Throwable / Medical / Fuel decides what you can do with it:
	           Weapon + Throwable can go in the hotbar; Medical can be used (heals);
	           Ammo feeds guns of the same ammoType; Fuel refuels a vehicle next to you
	icon       optional Roblox image id for the tile ("" = text tile)
]]

export type Category = "Weapon" | "Ammo" | "Throwable" | "Medical" | "Fuel"

export type ItemDef = {
	id: string,
	name: string,
	description: string,
	category: Category,
	size: number,
	stack: number,
	icon: string,
	weaponId: string?, -- Weapon: id in Weapons.luau
	throwableId: string?, -- Throwable: id in Throwables.luau
	ammoType: string?, -- Ammo: matches Weapons.luau ammoType
	heal: number?, -- Medical: health restored per use
	fuelCapacity: number?, -- Fuel: litres when full
}

local ITEMS: { [string]: ItemDef } = {
	-- weapons (item id = weapon id)
	Pistol = {
		id = "Pistol",
		name = "Service Pistol",
		description = "Reliable semi-auto sidearm. Takes 9mm.",
		category = "Weapon",
		size = 2,
		stack = 1,
		icon = "",
		weaponId = "Pistol",
	},
	Rifle = {
		id = "Rifle",
		name = "Patrol Rifle",
		description = "Full-auto rifle. Loud. Takes 5.56mm.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "Rifle",
	},
	Shotgun = {
		id = "Shotgun",
		name = "Pump Shotgun",
		description = "Devastating up close, useless far away. Takes 12 gauge shells.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "Shotgun",
	},
	Crossbow = {
		id = "Crossbow",
		name = "Hunting Crossbow",
		description = "Almost silent. The Hollow won't hear it. Takes bolts.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "Crossbow",
	},

	-- ammo
	Ammo9mm = {
		id = "Ammo9mm",
		name = "9mm Rounds",
		description = "Pistol ammunition.",
		category = "Ammo",
		size = 1,
		stack = 60,
		icon = "",
		ammoType = "9mm",
	},
	Ammo556 = {
		id = "Ammo556",
		name = "5.56mm Rounds",
		description = "Rifle ammunition.",
		category = "Ammo",
		size = 1,
		stack = 60,
		icon = "",
		ammoType = "556",
	},
	Ammo12ga = {
		id = "Ammo12ga",
		name = "12 Gauge Shells",
		description = "Shotgun shells.",
		category = "Ammo",
		size = 1,
		stack = 24,
		icon = "",
		ammoType = "12ga",
	},
	Bolts = {
		id = "Bolts",
		name = "Crossbow Bolts",
		description = "Steel-tipped bolts.",
		category = "Ammo",
		size = 1,
		stack = 12,
		icon = "",
		ammoType = "Bolt",
	},

	-- throwables
	Bottle = {
		id = "Bottle",
		name = "Glass Bottle",
		description = "Throw it to make noise and pull the Hollow away from you.",
		category = "Throwable",
		size = 1,
		stack = 5,
		icon = "",
		throwableId = "Bottle",
	},
	Rock = {
		id = "Rock",
		name = "Rock",
		description = "A quieter distraction than a bottle.",
		category = "Throwable",
		size = 1,
		stack = 5,
		icon = "",
		throwableId = "Rock",
	},

	-- vehicles
	JerryCan = {
		id = "JerryCan",
		name = "Jerry Can",
		description = "Fuel for vehicles. Stand next to a vehicle and choose Refuel.",
		category = "Fuel",
		size = 3,
		stack = 1,
		icon = "",
		fuelCapacity = 20,
	},

	-- medical
	Bandage = {
		id = "Bandage",
		name = "Bandage",
		description = "Heals a little.",
		category = "Medical",
		size = 1,
		stack = 5,
		icon = "",
		heal = 15,
	},
	FirstAidKit = {
		id = "FirstAidKit",
		name = "First Aid Kit",
		description = "Heals a lot.",
		category = "Medical",
		size = 2,
		stack = 1,
		icon = "",
		heal = 50,
	},
}

for _, def in ITEMS do
	table.freeze(def)
end

-- Weapon condition (style guide section 6): worse condition = more jams.
local CONDITIONS = { "Pristine", "Worn", "Damaged", "Broken" }
local JAM_MULTIPLIER = { Pristine = 1, Worn = 2, Damaged = 4, Broken = 10 }

local module = {}

module.Conditions = CONDITIONS

function module.get(id: string): ItemDef?
	return ITEMS[id]
end

function module.all(): { [string]: ItemDef }
	return ITEMS
end

function module.jamMultiplier(condition: string?): number
	return JAM_MULTIPLIER[condition or "Pristine"] or 1
end

-- The ammo item that feeds guns with this ammoType.
function module.ammoItemFor(ammoType: string): string?
	for id, def in ITEMS do
		if def.ammoType == ammoType then
			return id
		end
	end
	return nil
end

-- Tile shape in the inventory grid (columns, rows).
function module.tileShape(size: number): Vector2
	if size >= 4 then
		return Vector2.new(2, 2)
	end
	return Vector2.new(math.max(size, 1), 1)
end

return table.freeze(module)
