--[[
	LootTables
	What can be found where. A container or ground spawn names a table (attribute "LootTable");
	when it (re)fills, it rolls `rolls` times and picks entries by weight.

	weight     higher = more common (relative to the other entries)
	count      how many of the item (stackable items)
	condition  weapons only: chances for Pristine / Worn / Damaged / Broken (default below)
]]

export type Entry = {
	item: string,
	weight: number,
	countMin: number?,
	countMax: number?,
}

export type LootTable = {
	rollsMin: number,
	rollsMax: number,
	entries: { Entry },
}

local TABLES: { [string]: LootTable } = {
	-- houses, sheds, cars
	Residential = {
		rollsMin = 1,
		rollsMax = 3,
		entries = {
			{ item = "Bandage", weight = 30, countMin = 1, countMax = 3 },
			{ item = "Bottle", weight = 25, countMin = 1, countMax = 2 },
			{ item = "Rock", weight = 10, countMin = 1, countMax = 2 },
			{ item = "Ammo9mm", weight = 18, countMin = 6, countMax = 18 },
			{ item = "Ammo12ga", weight = 10, countMin = 3, countMax = 8 },
			{ item = "Pistol", weight = 6 },
			{ item = "Shotgun", weight = 3 },
			{ item = "Crossbow", weight = 2 },
			{ item = "JerryCan", weight = 6 },
		},
	},

	-- military crates, checkpoints
	Military = {
		rollsMin = 2,
		rollsMax = 4,
		entries = {
			{ item = "Ammo556", weight = 30, countMin = 15, countMax = 45 },
			{ item = "Ammo9mm", weight = 15, countMin = 12, countMax = 30 },
			{ item = "Rifle", weight = 10 },
			{ item = "Pistol", weight = 8 },
			{ item = "FirstAidKit", weight = 12 },
			{ item = "Bandage", weight = 15, countMin = 2, countMax = 4 },
			{ item = "Bolts", weight = 6, countMin = 3, countMax = 8 },
		},
	},

	-- hospital cabinets, first aid boxes
	Medical = {
		rollsMin = 1,
		rollsMax = 3,
		entries = {
			{ item = "Bandage", weight = 60, countMin = 1, countMax = 4 },
			{ item = "FirstAidKit", weight = 25 },
		},
	},

	-- what a dead zombie might still carry (mostly nothing)
	Zombie = {
		rollsMin = 0,
		rollsMax = 1,
		entries = {
			{ item = "Bandage", weight = 40, countMin = 1, countMax = 1 },
			{ item = "Ammo9mm", weight = 30, countMin = 2, countMax = 7 },
			{ item = "Bottle", weight = 30, countMin = 1, countMax = 1 },
		},
	},
}

-- Chances (%) of each weapon condition when a gun spawns as loot.
local CONDITION_WEIGHTS = { Pristine = 15, Worn = 45, Damaged = 30, Broken = 10 }

local module = {}

module.ConditionWeights = CONDITION_WEIGHTS

function module.get(name: string): LootTable?
	return TABLES[name]
end

return table.freeze(module)
